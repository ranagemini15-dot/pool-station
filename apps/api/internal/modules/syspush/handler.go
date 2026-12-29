package syspush

import (
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"pool-station/api/internal/middleware"
	"pool-station/api/internal/modules/aud"
	"pool-station/api/internal/pkg"
)

// Handler exposes push device registration and admin FCM settings endpoints.
type Handler struct {
	svc *Service
}

// NewHandler creates a new syspush Handler.
func NewHandler(svc *Service) *Handler {
	return &Handler{svc: svc}
}

// RegisterProtectedRoutes mounts push routes on the authenticated router.
func (h *Handler) RegisterProtectedRoutes(r chi.Router) {
	r.Post("/push/devices/register", h.RegisterDevice)
	r.Post("/push/devices/unregister", h.UnregisterDevice)
	r.Get("/push/devices/me", h.ListMyDevices)

	r.With(middleware.RequireAnyPermission("integration:view", "master:view")).Get("/settings/push", h.GetSettings)
	r.With(middleware.RequireAnyPermission("integration:manage", "master:manage")).Put("/settings/push", h.UpdateSettings)
	r.With(middleware.RequireAnyPermission("integration:manage", "master:manage")).Post("/settings/push/test", h.TestSettings)
}

func (h *Handler) RegisterDevice(w http.ResponseWriter, r *http.Request) {
	meta, ok := middleware.GetRequestMeta(r.Context())
	if !ok || meta.TenantID == uuid.Nil || meta.UserID == nil {
		pkg.RespondError(w, http.StatusUnauthorized, "UNAUTHORIZED", "Sesi login tidak valid")
		return
	}
	var req RegisterDeviceRequest
	if err := json.NewDecoder(io.LimitReader(r.Body, 1<<16)).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_JSON", "Payload registrasi perangkat tidak valid")
		return
	}
	rec, err := h.svc.RegisterDevice(r.Context(), meta.TenantID, *meta.UserID, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Perangkat push notification terdaftar", rec, nil)
}

func (h *Handler) UnregisterDevice(w http.ResponseWriter, r *http.Request) {
	meta, ok := middleware.GetRequestMeta(r.Context())
	if !ok || meta.TenantID == uuid.Nil || meta.UserID == nil {
		pkg.RespondError(w, http.StatusUnauthorized, "UNAUTHORIZED", "Sesi login tidak valid")
		return
	}
	var req struct {
		FCMToken string `json:"fcm_token"`
	}
	if err := json.NewDecoder(io.LimitReader(r.Body, 1<<16)).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_JSON", "Payload tidak valid")
		return
	}
	if err := h.svc.UnregisterDevice(r.Context(), meta.TenantID, *meta.UserID, req.FCMToken); err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Perangkat push notification dinonaktifkan", map[string]any{"ok": true}, nil)
}

func (h *Handler) ListMyDevices(w http.ResponseWriter, r *http.Request) {
	meta, ok := middleware.GetRequestMeta(r.Context())
	if !ok || meta.TenantID == uuid.Nil || meta.UserID == nil {
		pkg.RespondError(w, http.StatusUnauthorized, "UNAUTHORIZED", "Sesi login tidak valid")
		return
	}
	items, err := h.svc.ListMyDevices(r.Context(), meta.TenantID, *meta.UserID)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar perangkat push notification", items, nil)
}

func (h *Handler) GetSettings(w http.ResponseWriter, r *http.Request) {
	meta, ok := middleware.GetRequestMeta(r.Context())
	if !ok || meta.TenantID == uuid.Nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
		return
	}
	view := PushSettingsView{
		TenantID:          meta.TenantID,
		Provider:          "FCM_V1",
		EnvFallbackActive: h.svc.loadEnvFallback() != nil,
		RegisteredDevices: make([]RegisteredDeviceSummary, 0),
		DeliveryLogs:      make([]DeliveryLogItem, 0),
	}

	err := pkg.WithTenantTx(r.Context(), h.svc.pool, meta.TenantID, func(tx pgx.Tx) error {
		var encJSON string
		err := tx.QueryRow(r.Context(), `
			SELECT provider, project_id, client_email, service_account_json_enc, is_active,
			       last_test_at, last_test_status, last_test_message, updated_at
			FROM sys_push_settings
			WHERE tenant_id = $1
		`, meta.TenantID).Scan(
			&view.Provider, &view.ProjectID, &view.ClientEmail, &encJSON, &view.IsActive,
			&view.LastTestAt, &view.LastTestStatus, &view.LastTestMessage, &view.UpdatedAt,
		)
		if err != nil && !errors.Is(err, pgx.ErrNoRows) {
			return err
		}
		view.HasServiceAccount = strings.TrimSpace(encJSON) != ""

		_ = tx.QueryRow(r.Context(), `
			SELECT COUNT(*) FROM sys_push_devices WHERE tenant_id = $1 AND is_active = TRUE
		`, meta.TenantID).Scan(&view.ActiveDevicesCount)

		devRows, dErr := tx.Query(r.Context(), `
			SELECT d.id, d.user_id, COALESCE(u.full_name, ''), COALESCE(u.email, ''), COALESCE(u.role::text, ''),
			       d.platform, d.device_name, d.app_version, d.fcm_token, d.last_seen_at
			FROM sys_push_devices d
			LEFT JOIN emp_user u ON u.id = d.user_id
			WHERE d.tenant_id = $1 AND d.is_active = TRUE
			ORDER BY d.last_seen_at DESC
			LIMIT 50
		`, meta.TenantID)
		if dErr != nil {
			return dErr
		}
		defer devRows.Close()
		for devRows.Next() {
			var dev RegisteredDeviceSummary
			var tok string
			if sErr := devRows.Scan(&dev.ID, &dev.UserID, &dev.FullName, &dev.Email, &dev.Role,
				&dev.Platform, &dev.DeviceName, &dev.AppVersion, &tok, &dev.LastSeenAt); sErr == nil {
				dev.TokenMask = maskToken(tok)
				view.RegisteredDevices = append(view.RegisteredDevices, dev)
			}
		}
		devRows.Close()

		rows, qErr := tx.Query(r.Context(), `
			SELECT id, user_id, event_type, title, body, data_json, status, fcm_message_id, error_message, created_at
			FROM sys_push_delivery_logs
			WHERE tenant_id = $1
			ORDER BY created_at DESC
			LIMIT 25
		`, meta.TenantID)
		if qErr != nil {
			return qErr
		}
		defer rows.Close()
		for rows.Next() {
			var it DeliveryLogItem
			var uid uuid.NullUUID
			if sErr := rows.Scan(&it.ID, &uid, &it.EventType, &it.Title, &it.Body, &it.DataJSON, &it.Status, &it.FCMMessageID, &it.ErrorMessage, &it.CreatedAt); sErr == nil {
				if uid.Valid {
					u := uid.UUID
					it.UserID = &u
				}
				view.DeliveryLogs = append(view.DeliveryLogs, it)
			}
		}
		return nil
	})
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Pengaturan Push Notification FCM berhasil dimuat", view, nil)
}

func (h *Handler) UpdateSettings(w http.ResponseWriter, r *http.Request) {
	meta, ok := middleware.GetRequestMeta(r.Context())
	if !ok || meta.TenantID == uuid.Nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
		return
	}
	var req struct {
		Provider           string `json:"provider"`
		ServiceAccountJSON string `json:"service_account_json,omitempty"`
		IsActive           bool   `json:"is_active"`
	}
	if err := json.NewDecoder(io.LimitReader(r.Body, 1<<20)).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_JSON", "Payload pengaturan Push Notification tidak valid")
		return
	}
	provider := strings.ToUpper(strings.TrimSpace(req.Provider))
	if provider != "FCM_V1" && provider != "DISABLED" {
		provider = "FCM_V1"
	}

	var (
		projectID   string
		clientEmail string
		encJSON     string
		parsedNew   bool
	)
	if trimmed := strings.TrimSpace(req.ServiceAccountJSON); trimmed != "" {
		cfg, err := ParseServiceAccountJSON(trimmed)
		if err != nil {
			pkg.RespondError(w, http.StatusUnprocessableEntity, "INVALID_SERVICE_ACCOUNT", err.Error())
			return
		}
		enc, err := pkg.EncryptAESGCM(h.svc.encKey, trimmed)
		if err != nil {
			pkg.HandleError(w, err)
			return
		}
		projectID = cfg.ProjectID
		clientEmail = cfg.ClientEmail
		encJSON = enc
		parsedNew = true
	}

	err := pkg.WithTenantTx(r.Context(), h.svc.pool, meta.TenantID, func(tx pgx.Tx) error {
		var existingProj, existingEmail, existingEnc string
		_ = tx.QueryRow(r.Context(), `
			SELECT project_id, client_email, service_account_json_enc
			FROM sys_push_settings WHERE tenant_id = $1
		`, meta.TenantID).Scan(&existingProj, &existingEmail, &existingEnc)

		if !parsedNew {
			projectID = existingProj
			clientEmail = existingEmail
			encJSON = existingEnc
		}

		if _, err := tx.Exec(r.Context(), `
			INSERT INTO sys_push_settings (
				tenant_id, provider, project_id, client_email, service_account_json_enc, is_active, updated_by, updated_at
			) VALUES ($1, $2, $3, $4, $5, $6, $7, NOW())
			ON CONFLICT (tenant_id) DO UPDATE SET
				provider = EXCLUDED.provider,
				project_id = EXCLUDED.project_id,
				client_email = EXCLUDED.client_email,
				service_account_json_enc = EXCLUDED.service_account_json_enc,
				is_active = EXCLUDED.is_active,
				updated_by = EXCLUDED.updated_by,
				updated_at = NOW()
		`, meta.TenantID, provider, projectID, clientEmail, encJSON, req.IsActive, meta.UserID); err != nil {
			return err
		}

		auditData := map[string]any{
			"provider":             provider,
			"project_id":           projectID,
			"client_email":         clientEmail,
			"service_account_json": "[REDACTED]",
			"is_active":            req.IsActive,
		}
		entry := aud.NewEntryFromContext(r.Context(), "sys", "PUSH_SETTINGS_UPDATED", "sys_push_settings", meta.TenantID.String(), nil, auditData, "Pembaruan konfigurasi FCM Push Notification")
		return aud.WriteLog(r.Context(), tx, entry)
	})
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	h.svc.fcmClient.InvalidateCache(meta.TenantID)
	h.GetSettings(w, r)
}

func (h *Handler) TestSettings(w http.ResponseWriter, r *http.Request) {
	meta, ok := middleware.GetRequestMeta(r.Context())
	if !ok || meta.TenantID == uuid.Nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
		return
	}
	var req struct {
		SendTestPush bool   `json:"send_test_push"`
		TargetUserID string `json:"target_user_id,omitempty"`
		Title        string `json:"title"`
		Body         string `json:"body"`
	}
	_ = json.NewDecoder(io.LimitReader(r.Body, 1<<16)).Decode(&req)

	var targetUserIDs []uuid.UUID
	trimmedTarget := strings.TrimSpace(req.TargetUserID)
	if req.SendTestPush {
		switch {
		case trimmedTarget == "":
			if meta.UserID != nil {
				targetUserIDs = []uuid.UUID{*meta.UserID}
			}
		case strings.EqualFold(trimmedTarget, "ALL"):
			_ = pkg.WithTenantTx(r.Context(), h.svc.pool, meta.TenantID, func(tx pgx.Tx) error {
				rows, qErr := tx.Query(r.Context(), `
					SELECT DISTINCT user_id FROM sys_push_devices
					WHERE tenant_id = $1 AND is_active = TRUE
				`, meta.TenantID)
				if qErr != nil {
					return qErr
				}
				defer rows.Close()
				for rows.Next() {
					var uid uuid.UUID
					if sErr := rows.Scan(&uid); sErr == nil && uid != uuid.Nil {
						targetUserIDs = append(targetUserIDs, uid)
					}
				}
				return nil
			})
		default:
			parsedUID, parseErr := uuid.Parse(trimmedTarget)
			if parseErr != nil {
				pkg.RespondError(w, http.StatusBadRequest, "INVALID_TARGET_USER", "target_user_id harus berupa UUID valid atau ALL")
				return
			}
			targetUserIDs = []uuid.UUID{parsedUID}
		}
	}

	cfg, active, err := h.svc.loadTenantFCMConfig(r.Context(), meta.TenantID)
	statusStr := "FAILED"
	msg := ""
	sent := 0
	failed := 0

	if err != nil {
		msg = err.Error()
	} else if !active || cfg == nil {
		msg = "FCM belum aktif atau Service Account JSON belum disimpan."
	} else {
		if valErr := h.svc.fcmClient.ValidateCredentials(r.Context(), meta.TenantID, cfg); valErr != nil {
			msg = "Validasi kredensial Google gagal: " + valErr.Error()
		} else {
			statusStr = "OK"
			msg = "Kredensial Firebase Service Account valid & OAuth2 token berhasil diperoleh."
			if req.SendTestPush {
				if len(targetUserIDs) == 0 {
					msg += " Tidak ada perangkat aktif terdaftar untuk target tersebut."
				} else {
					title := strings.TrimSpace(req.Title)
					if title == "" {
						title = "Uji Notifikasi Pool Station"
					}
					body := strings.TrimSpace(req.Body)
					if body == "" {
						body = "Push Notification FCM HTTP v1 terhubung normal (" + time.Now().Format("15:04 WIB") + ")."
					}
					sent, failed = h.svc.SendToUsers(r.Context(), meta.TenantID, targetUserIDs, PushPayload{
						EventType: "system.test_push",
						Title:     title,
						Body:      body,
						Urgent:    true,
						Route:     "/driver",
					})
					msg += " Pengiriman test push: " + jsonInt(sent) + " terkirim, " + jsonInt(failed) + " gagal."
				}
			}
		}
	}

	_ = pkg.WithTenantTx(r.Context(), h.svc.pool, meta.TenantID, func(tx pgx.Tx) error {
		_, e := tx.Exec(r.Context(), `
			UPDATE sys_push_settings
			SET last_test_at = NOW(), last_test_status = $2, last_test_message = $3, updated_at = NOW()
			WHERE tenant_id = $1
		`, meta.TenantID, statusStr, msg)
		return e
	})

	pkg.RespondOK(w, http.StatusOK, msg, map[string]any{
		"status":  statusStr,
		"message": msg,
		"sent":    sent,
		"failed":  failed,
	}, nil)
}

func jsonInt(v int) string {
	b, _ := json.Marshal(v)
	return string(b)
}
