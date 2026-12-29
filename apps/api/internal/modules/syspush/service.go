package syspush

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"log"
	"os"
	"strings"
	"sync"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"pool-station/api/internal/pkg"
)

// PushPayload represents a logical notification sent to one or more users.
type PushPayload struct {
	EventType string
	Title     string
	Body      string
	ChannelID string
	Urgent    bool
	Route     string
	Data      map[string]string
}

// DeviceRecord represents a registered device in sys_push_devices.
type DeviceRecord struct {
	ID         uuid.UUID `json:"id"`
	UserID     uuid.UUID `json:"user_id"`
	FCMToken   string    `json:"-"`
	TokenMask  string    `json:"token_mask"`
	Platform   string    `json:"platform"`
	DeviceName string    `json:"device_name"`
	AppVersion string    `json:"app_version"`
	IsActive   bool      `json:"is_active"`
	LastSeenAt time.Time `json:"last_seen_at"`
}

// DeliveryLogItem represents a row in sys_push_delivery_logs.
type DeliveryLogItem struct {
	ID           uuid.UUID       `json:"id"`
	UserID       *uuid.UUID      `json:"user_id,omitempty"`
	EventType    string          `json:"event_type"`
	Title        string          `json:"title"`
	Body         string          `json:"body"`
	DataJSON     json.RawMessage `json:"data_json"`
	Status       string          `json:"status"`
	FCMMessageID string          `json:"fcm_message_id,omitempty"`
	ErrorMessage string          `json:"error_message,omitempty"`
	CreatedAt    time.Time       `json:"created_at"`
}

// RegisteredDeviceSummary is a sanitized active device item shown in admin UI.
type RegisteredDeviceSummary struct {
	ID         uuid.UUID `json:"id"`
	UserID     uuid.UUID `json:"user_id"`
	FullName   string    `json:"full_name"`
	Email      string    `json:"email"`
	Role       string    `json:"role"`
	Platform   string    `json:"platform"`
	DeviceName string    `json:"device_name"`
	AppVersion string    `json:"app_version"`
	TokenMask  string    `json:"token_mask"`
	LastSeenAt time.Time `json:"last_seen_at"`
}

// PushSettingsView is the sanitized API response (never exposes private key).
type PushSettingsView struct {
	TenantID           uuid.UUID                 `json:"tenant_id"`
	Provider           string                    `json:"provider"`
	ProjectID          string                    `json:"project_id"`
	ClientEmail        string                    `json:"client_email"`
	HasServiceAccount  bool                      `json:"has_service_account"`
	IsActive           bool                      `json:"is_active"`
	ActiveDevicesCount int                       `json:"active_devices_count"`
	LastTestAt         *time.Time                `json:"last_test_at,omitempty"`
	LastTestStatus     *string                   `json:"last_test_status,omitempty"`
	LastTestMessage    string                    `json:"last_test_message"`
	UpdatedAt          *time.Time                `json:"updated_at,omitempty"`
	EnvFallbackActive  bool                      `json:"env_fallback_active"`
	RegisteredDevices  []RegisteredDeviceSummary `json:"registered_devices"`
	DeliveryLogs       []DeliveryLogItem         `json:"delivery_logs"`
}

// RegisterDeviceRequest is the payload for POST /api/v1/push/devices/register.
type RegisterDeviceRequest struct {
	FCMToken   string `json:"fcm_token"`
	Platform   string `json:"platform"`
	DeviceName string `json:"device_name"`
	AppVersion string `json:"app_version"`
}

// Service manages tenant FCM configuration, device tokens, and push dispatch.
type Service struct {
	pool      *pgxpool.Pool
	encKey    []byte
	fcmClient *FCMClient
}

// NewService creates a new syspush Service.
func NewService(pool *pgxpool.Pool, encKey []byte) *Service {
	return &Service{
		pool:      pool,
		encKey:    encKey,
		fcmClient: NewFCMClient(),
	}
}

func maskToken(tok string) string {
	t := strings.TrimSpace(tok)
	if len(t) <= 12 {
		return "****"
	}
	return t[:6] + "..." + t[len(t)-6:]
}

func (s *Service) loadEnvFallback() *ServiceAccountConfig {
	raw := strings.TrimSpace(os.Getenv("FCM_SERVICE_ACCOUNT_JSON"))
	if raw == "" {
		path := strings.TrimSpace(os.Getenv("FCM_SERVICE_ACCOUNT_FILE"))
		if path != "" {
			if data, err := os.ReadFile(path); err == nil {
				raw = string(data)
			}
		}
	}
	if raw == "" {
		return nil
	}
	cfg, err := ParseServiceAccountJSON(raw)
	if err != nil {
		return nil
	}
	return cfg
}

// loadTenantFCMConfig returns (cfg, active, error).
func (s *Service) loadTenantFCMConfig(ctx context.Context, tenantID uuid.UUID) (*ServiceAccountConfig, bool, error) {
	var (
		provider string
		encJSON  string
		isActive bool
	)
	err := pkg.WithTenantTx(ctx, s.pool, tenantID, func(tx pgx.Tx) error {
		return tx.QueryRow(ctx, `
			SELECT provider, service_account_json_enc, is_active
			FROM sys_push_settings
			WHERE tenant_id = $1
		`, tenantID).Scan(&provider, &encJSON, &isActive)
	})
	if err != nil && !errors.Is(err, pgx.ErrNoRows) {
		return nil, false, err
	}
	if provider == "DISABLED" {
		return nil, false, nil
	}
	if isActive && strings.TrimSpace(encJSON) != "" {
		plain, decErr := pkg.DecryptAESGCM(s.encKey, encJSON)
		if decErr != nil {
			return nil, false, fmt.Errorf("gagal mendekripsi Service Account JSON: %w", decErr)
		}
		cfg, parseErr := ParseServiceAccountJSON(plain)
		if parseErr != nil {
			return nil, false, parseErr
		}
		return cfg, true, nil
	}
	if fallback := s.loadEnvFallback(); fallback != nil {
		return fallback, true, nil
	}
	return nil, false, nil
}

// RegisterDevice upserts a user's FCM device token.
func (s *Service) RegisterDevice(ctx context.Context, tenantID, userID uuid.UUID, req RegisterDeviceRequest) (*DeviceRecord, error) {
	tok := strings.TrimSpace(req.FCMToken)
	if len(tok) < 16 {
		return nil, pkg.NewAppError(400, "INVALID_FCM_TOKEN", "fcm_token tidak valid atau terlalu pendek")
	}
	platform := strings.ToUpper(strings.TrimSpace(req.Platform))
	switch platform {
	case "ANDROID", "IOS", "WEB":
	default:
		platform = "ANDROID"
	}
	deviceName := strings.TrimSpace(req.DeviceName)
	if len(deviceName) > 120 {
		deviceName = deviceName[:120]
	}
	appVersion := strings.TrimSpace(req.AppVersion)
	if len(appVersion) > 40 {
		appVersion = appVersion[:40]
	}

	var rec DeviceRecord
	err := pkg.WithTenantTx(ctx, s.pool, tenantID, func(tx pgx.Tx) error {
		return tx.QueryRow(ctx, `
			INSERT INTO sys_push_devices (
				tenant_id, user_id, fcm_token, platform, device_name, app_version, is_active, last_seen_at, updated_at
			) VALUES ($1, $2, $3, $4, $5, $6, TRUE, NOW(), NOW())
			ON CONFLICT (tenant_id, fcm_token) DO UPDATE SET
				user_id = EXCLUDED.user_id,
				platform = EXCLUDED.platform,
				device_name = EXCLUDED.device_name,
				app_version = EXCLUDED.app_version,
				is_active = TRUE,
				last_seen_at = NOW(),
				updated_at = NOW()
			RETURNING id, user_id, platform, device_name, app_version, is_active, last_seen_at
		`, tenantID, userID, tok, platform, deviceName, appVersion).Scan(
			&rec.ID, &rec.UserID, &rec.Platform, &rec.DeviceName, &rec.AppVersion, &rec.IsActive, &rec.LastSeenAt,
		)
	})
	if err != nil {
		return nil, err
	}
	rec.TokenMask = maskToken(tok)
	return &rec, nil
}

// UnregisterDevice marks a device token inactive.
func (s *Service) UnregisterDevice(ctx context.Context, tenantID, userID uuid.UUID, fcmToken string) error {
	tok := strings.TrimSpace(fcmToken)
	if tok == "" {
		return nil
	}
	return pkg.WithTenantTx(ctx, s.pool, tenantID, func(tx pgx.Tx) error {
		_, err := tx.Exec(ctx, `
			UPDATE sys_push_devices
			SET is_active = FALSE, updated_at = NOW()
			WHERE tenant_id = $1 AND user_id = $2 AND fcm_token = $3
		`, tenantID, userID, tok)
		return err
	})
}

// ListMyDevices lists registered devices for the current user.
func (s *Service) ListMyDevices(ctx context.Context, tenantID, userID uuid.UUID) ([]DeviceRecord, error) {
	out := make([]DeviceRecord, 0)
	err := pkg.WithTenantTx(ctx, s.pool, tenantID, func(tx pgx.Tx) error {
		rows, err := tx.Query(ctx, `
			SELECT id, user_id, fcm_token, platform, device_name, app_version, is_active, last_seen_at
			FROM sys_push_devices
			WHERE tenant_id = $1 AND user_id = $2 AND is_active = TRUE
			ORDER BY last_seen_at DESC
		`, tenantID, userID)
		if err != nil {
			return err
		}
		defer rows.Close()
		for rows.Next() {
			var r DeviceRecord
			if sErr := rows.Scan(&r.ID, &r.UserID, &r.FCMToken, &r.Platform, &r.DeviceName, &r.AppVersion, &r.IsActive, &r.LastSeenAt); sErr == nil {
				r.TokenMask = maskToken(r.FCMToken)
				out = append(out, r)
			}
		}
		return nil
	})
	return out, err
}

func dedupeUUIDs(ids []uuid.UUID) []uuid.UUID {
	seen := make(map[uuid.UUID]struct{}, len(ids))
	out := make([]uuid.UUID, 0, len(ids))
	for _, id := range ids {
		if id == uuid.Nil {
			continue
		}
		if _, ok := seen[id]; ok {
			continue
		}
		seen[id] = struct{}{}
		out = append(out, id)
	}
	return out
}

// SendToUsers dispatches a push notification to all active devices of the given users.
// Returns (sentCount, failedCount).
func (s *Service) SendToUsers(ctx context.Context, tenantID uuid.UUID, userIDs []uuid.UUID, payload PushPayload) (int, int) {
	targets := dedupeUUIDs(userIDs)
	if tenantID == uuid.Nil || len(targets) == 0 {
		return 0, 0
	}

	data := make(map[string]string, len(payload.Data)+2)
	for k, v := range payload.Data {
		data[k] = v
	}
	if payload.EventType != "" {
		data["event_type"] = payload.EventType
	}
	if payload.Route != "" {
		data["route"] = payload.Route
	}
	dataJSON, _ := json.Marshal(data)

	cfg, active, cfgErr := s.loadTenantFCMConfig(ctx, tenantID)
	if cfgErr != nil {
		log.Printf("[syspush] load config error tenant=%s: %v", tenantID, cfgErr)
		s.writeDeliveryLog(ctx, tenantID, nil, nil, payload, dataJSON, "FAILED", "", cfgErr.Error())
		return 0, len(targets)
	}
	if !active || cfg == nil {
		s.writeDeliveryLog(ctx, tenantID, &targets[0], nil, payload, dataJSON, "SKIPPED", "", "FCM belum aktif / Service Account belum diatur")
		return 0, 0
	}

	type deviceTarget struct {
		id     uuid.UUID
		userID uuid.UUID
		token  string
	}
	devices := make([]deviceTarget, 0)
	err := pkg.WithTenantTx(ctx, s.pool, tenantID, func(tx pgx.Tx) error {
		rows, qErr := tx.Query(ctx, `
			SELECT id, user_id, fcm_token
			FROM sys_push_devices
			WHERE tenant_id = $1 AND user_id = ANY($2) AND is_active = TRUE
		`, tenantID, targets)
		if qErr != nil {
			return qErr
		}
		defer rows.Close()
		for rows.Next() {
			var dt deviceTarget
			if sErr := rows.Scan(&dt.id, &dt.userID, &dt.token); sErr == nil {
				devices = append(devices, dt)
			}
		}
		return nil
	})
	if err != nil {
		log.Printf("[syspush] query devices error: %v", err)
		return 0, 0
	}
	if len(devices) == 0 {
		s.writeDeliveryLog(ctx, tenantID, &targets[0], nil, payload, dataJSON, "SKIPPED", "", "Tidak ada perangkat aktif terdaftar untuk penerima")
		return 0, 0
	}

	var (
		mu        sync.Mutex
		wg        sync.WaitGroup
		sem       = make(chan struct{}, 8)
		sentCount int
		failCount int
	)

	for _, d := range devices {
		wg.Add(1)
		sem <- struct{}{}
		go func(dev deviceTarget) {
			defer wg.Done()
			defer func() { <-sem }()

			sendCtx, cancel := context.WithTimeout(ctx, 10*time.Second)
			defer cancel()

			msgID, isUnreg, sendErr := s.fcmClient.SendMessage(sendCtx, tenantID, cfg, FCMMessage{
				Token:     dev.token,
				Title:     payload.Title,
				Body:      payload.Body,
				ChannelID: payload.ChannelID,
				Urgent:    payload.Urgent,
				Data:      data,
			})
			if isUnreg {
				_ = pkg.WithTenantTx(context.Background(), s.pool, tenantID, func(tx pgx.Tx) error {
					_, e := tx.Exec(context.Background(), `UPDATE sys_push_devices SET is_active = FALSE, updated_at = NOW() WHERE tenant_id = $1 AND id = $2`, tenantID, dev.id)
					return e
				})
			}

			uid := dev.userID
			did := dev.id
			if sendErr != nil {
				mu.Lock()
				failCount++
				mu.Unlock()
				s.writeDeliveryLog(context.Background(), tenantID, &uid, &did, payload, dataJSON, "FAILED", "", sendErr.Error())
			} else {
				mu.Lock()
				sentCount++
				mu.Unlock()
				s.writeDeliveryLog(context.Background(), tenantID, &uid, &did, payload, dataJSON, "SENT", msgID, "")
			}
		}(d)
	}
	wg.Wait()
	return sentCount, failCount
}

func (s *Service) writeDeliveryLog(ctx context.Context, tenantID uuid.UUID, userID, deviceID *uuid.UUID, payload PushPayload, dataJSON []byte, status, msgID, errMsg string) {
	if len(dataJSON) == 0 {
		dataJSON = []byte("{}")
	}
	title := payload.Title
	if len(title) > 200 {
		title = title[:200]
	}
	_ = pkg.WithTenantTx(ctx, s.pool, tenantID, func(tx pgx.Tx) error {
		_, err := tx.Exec(ctx, `
			INSERT INTO sys_push_delivery_logs (
				tenant_id, user_id, device_id, event_type, title, body, data_json, status, fcm_message_id, error_message
			) VALUES ($1, $2, $3, $4, $5, $6, $7::jsonb, $8, $9, $10)
		`, tenantID, userID, deviceID, payload.EventType, title, payload.Body, string(dataJSON), status, msgID, errMsg)
		return err
	})
}

func (s *Service) resolveRoleUserIDs(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, roles ...string) []uuid.UUID {
	out := make([]uuid.UUID, 0)
	if len(roles) == 0 {
		return out
	}
	upper := make([]string, len(roles))
	for i, r := range roles {
		upper[i] = strings.ToUpper(strings.TrimSpace(r))
	}
	rows, err := tx.Query(ctx, `
		SELECT DISTINCT u.id
		FROM emp_user u
		LEFT JOIN sys_user_scopes sc
			ON sc.tenant_id = u.tenant_id AND sc.user_id = u.id AND sc.is_active = TRUE
		WHERE u.tenant_id = $1
		  AND u.status = 'ACTIVE'
		  AND (UPPER(u.role) = ANY($2) OR UPPER(COALESCE(sc.role_code, '')) = ANY($2))
	`, tenantID, upper)
	if err != nil {
		return out
	}
	defer rows.Close()
	for rows.Next() {
		var id uuid.UUID
		if sErr := rows.Scan(&id); sErr == nil {
			out = append(out, id)
		}
	}
	return out
}

func (s *Service) resolveDriverUserID(ctx context.Context, tx pgx.Tx, tenantID, driverID uuid.UUID) uuid.UUID {
	var uid uuid.UUID
	if err := tx.QueryRow(ctx, `SELECT user_id FROM emp_driver WHERE tenant_id = $1 AND id = $2`, tenantID, driverID).Scan(&uid); err != nil {
		return uuid.Nil
	}
	return uid
}

func (s *Service) resolveSupervisorAndDelegates(ctx context.Context, tx pgx.Tx, tenantID, requesterID uuid.UUID) []uuid.UUID {
	out := make([]uuid.UUID, 0)
	var supID, legacyDelID uuid.NullUUID
	if err := tx.QueryRow(ctx, `
		SELECT supervisor_id, delegate_approver_id
		FROM emp_user
		WHERE tenant_id = $1 AND id = $2
	`, tenantID, requesterID).Scan(&supID, &legacyDelID); err != nil {
		return out
	}
	if legacyDelID.Valid {
		out = append(out, legacyDelID.UUID)
	}
	if !supID.Valid {
		return out
	}
	out = append(out, supID.UUID)
	rows, err := tx.Query(ctx, `
		SELECT delegate_user_id
		FROM sys_approval_delegations
		WHERE tenant_id = $1 AND delegator_user_id = $2 AND is_active = TRUE
		  AND NOW() BETWEEN valid_from AND valid_until
	`, tenantID, supID.UUID)
	if err == nil {
		defer rows.Close()
		for rows.Next() {
			var did uuid.UUID
			if sErr := rows.Scan(&did); sErr == nil {
				out = append(out, did)
			}
		}
	}
	return out
}
