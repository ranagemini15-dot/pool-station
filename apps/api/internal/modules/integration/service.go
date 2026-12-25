package integration

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"net/url"
	"regexp"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"

	"pool-station/api/internal/middleware"
	"pool-station/api/internal/modules/aud"
	"pool-station/api/internal/pkg"
)

var validHTTPHeaderNameRe = regexp.MustCompile(`^[A-Za-z0-9-]+$`)

// Service implements Integration Hub Connectors, Inbound/Outbound Webhooks, and Delivery Log Replay.
type Service struct {
	pool       *pgxpool.Pool
	repo       *Repository
	dispatcher *Dispatcher
	encKey     []byte
}

func NewService(pool *pgxpool.Pool, repo *Repository, dispatcher *Dispatcher, rawEncKey string) *Service {
	return &Service{
		pool:       pool,
		repo:       repo,
		dispatcher: dispatcher,
		encKey:     pkg.DeriveAES256Key(rawEncKey),
	}
}

func (s *Service) hydrateConnectorSafeMeta(c *Connector) {
	if c == nil || c.AuthType != "API_KEY" || c.authConfigEncrypted == "" {
		return
	}
	if dec, err := pkg.DecryptAESGCM(s.encKey, c.authConfigEncrypted); err == nil {
		var m map[string]any
		if json.Unmarshal([]byte(dec), &m) == nil {
			if hn, ok := m["header_name"].(string); ok && strings.TrimSpace(hn) != "" {
				c.AuthHeaderName = strings.TrimSpace(hn)
				return
			}
		}
	}
	c.AuthHeaderName = "X-API-Key"
}

// ---------- Connectors ----------

func (s *Service) ListConnectors(ctx context.Context, connectorType string, isActive *bool) ([]Connector, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var out []Connector
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, err := s.repo.ListConnectors(ctx, tx, meta.TenantID, strings.ToUpper(strings.TrimSpace(connectorType)), isActive)
		if err != nil {
			return err
		}
		for i := range rows {
			s.hydrateConnectorSafeMeta(&rows[i])
		}
		out = rows
		return nil
	})
	return out, err
}

func (s *Service) GetConnector(ctx context.Context, id uuid.UUID) (*Connector, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var out *Connector
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		c, err := s.repo.GetConnectorByID(ctx, tx, meta.TenantID, id, false)
		if err != nil {
			return err
		}
		if c == nil {
			return pkg.NewAppError(http.StatusNotFound, "CONNECTOR_NOT_FOUND", "Konektor integrasi tidak ditemukan")
		}
		s.hydrateConnectorSafeMeta(c)
		out = c
		return nil
	})
	return out, err
}

func (s *Service) CreateConnector(ctx context.Context, req CreateConnectorRequest) (*Connector, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	req.Code = strings.ToUpper(strings.TrimSpace(req.Code))
	req.Name = strings.TrimSpace(req.Name)
	req.ConnectorType = strings.ToUpper(strings.TrimSpace(req.ConnectorType))
	req.AuthType = strings.ToUpper(strings.TrimSpace(req.AuthType))
	if req.Code == "" || req.Name == "" || strings.TrimSpace(req.BaseURL) == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "code, name, dan base_url wajib diisi")
	}
	cleanURL, err := normalizeConnectorBaseURL(req.BaseURL)
	if err != nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_BASE_URL", err.Error())
	}
	req.BaseURL = cleanURL

	if !isValidConnectorType(req.ConnectorType) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_CONNECTOR_TYPE", "connector_type harus HRIS, ERP, WHATSAPP, GPS_TRACKER, atau SSO_OIDC")
	}
	if !isValidAuthType(req.AuthType) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_AUTH_TYPE", "auth_type harus NONE, API_KEY, BEARER, BASIC, atau OAUTH2_CLIENT")
	}

	cleanAuth, err := validateAndNormalizeAuthConfig(req.AuthType, req.AuthConfig)
	if err != nil {
		return nil, err
	}
	authJSON, _ := json.Marshal(cleanAuth)
	authEnc, err := pkg.EncryptAESGCM(s.encKey, string(authJSON))
	if err != nil {
		return nil, err
	}
	isActive := true
	if req.IsActive != nil {
		isActive = *req.IsActive
	}

	var created *Connector
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		c, err := s.repo.CreateConnector(ctx, tx, meta.TenantID, req, authEnc, isActive)
		if err != nil {
			var pgErr *pgconn.PgError
			if errors.As(err, &pgErr) && pgErr.Code == "23505" {
				return pkg.WrapAppError(http.StatusConflict, "CONNECTOR_CODE_EXISTS", "Kode konektor sudah terdaftar pada tenant ini", err)
			}
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "integration", "CONNECTOR_CREATED", "sys_integration_connectors", c.ID.String(), nil, c, req.Name)); err != nil {
			return err
		}
		s.hydrateConnectorSafeMeta(c)
		created = c
		return nil
	})
	return created, err
}

func (s *Service) UpdateConnector(ctx context.Context, id uuid.UUID, req UpdateConnectorRequest) (*Connector, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var updated *Connector
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetConnectorByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "CONNECTOR_NOT_FOUND", "Konektor integrasi tidak ditemukan")
		}
		next := *before
		if req.Code != nil {
			code := strings.ToUpper(strings.TrimSpace(*req.Code))
			if code == "" {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "code tidak boleh kosong")
			}
			next.Code = code
		}
		if req.ConnectorType != nil {
			ct := strings.ToUpper(strings.TrimSpace(*req.ConnectorType))
			if !isValidConnectorType(ct) {
				return pkg.NewAppError(http.StatusBadRequest, "INVALID_CONNECTOR_TYPE", "connector_type harus HRIS, ERP, WHATSAPP, GPS_TRACKER, atau SSO_OIDC")
			}
			next.ConnectorType = ct
		}
		if req.Name != nil {
			name := strings.TrimSpace(*req.Name)
			if name == "" {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "name tidak boleh kosong")
			}
			next.Name = name
		}
		if req.BaseURL != nil {
			cleanURL, err := normalizeConnectorBaseURL(*req.BaseURL)
			if err != nil {
				return pkg.NewAppError(http.StatusBadRequest, "INVALID_BASE_URL", err.Error())
			}
			next.BaseURL = cleanURL
		}
		if req.AuthType != nil {
			at := strings.ToUpper(strings.TrimSpace(*req.AuthType))
			if !isValidAuthType(at) {
				return pkg.NewAppError(http.StatusBadRequest, "INVALID_AUTH_TYPE", "auth_type tidak valid")
			}
			next.AuthType = at
			if at == "NONE" && req.AuthConfig == nil {
				enc, err := pkg.EncryptAESGCM(s.encKey, `{}`)
				if err != nil {
					return err
				}
				next.authConfigEncrypted = enc
			}
		}
		if hasAnyAuthConfigUpdate(req.AuthConfig) {
			mergedCfg := map[string]any{}
			if next.AuthType == before.AuthType && before.authConfigEncrypted != "" {
				if dec, decErr := pkg.DecryptAESGCM(s.encKey, before.authConfigEncrypted); decErr == nil {
					_ = json.Unmarshal([]byte(dec), &mergedCfg)
				}
			}
			for k, v := range req.AuthConfig {
				if str, ok := v.(string); ok {
					trimmed := strings.TrimSpace(str)
					// Jangan timpa secret lama bila kolom kosong atau berisi masker.
					if (k == "api_key" || k == "token" || k == "password" || k == "client_secret") && (trimmed == "" || trimmed == "********") {
						continue
					}
					mergedCfg[k] = trimmed
				} else if v != nil {
					mergedCfg[k] = v
				}
			}
			cleanAuth, vErr := validateAndNormalizeAuthConfig(next.AuthType, mergedCfg)
			if vErr != nil {
				return vErr
			}
			authJSON, _ := json.Marshal(cleanAuth)
			enc, err := pkg.EncryptAESGCM(s.encKey, string(authJSON))
			if err != nil {
				return err
			}
			next.authConfigEncrypted = enc
		}
		if len(req.EndpointsJSON) > 0 {
			next.EndpointsJSON = req.EndpointsJSON
		}
		if len(req.FieldMapping) > 0 {
			next.FieldMapping = req.FieldMapping
		}
		if req.SyncEnabled != nil {
			next.SyncEnabled = *req.SyncEnabled
		}
		if req.SyncCron != nil {
			cronVal := strings.TrimSpace(*req.SyncCron)
			if cronVal == "" {
				next.SyncCron = nil
			} else {
				next.SyncCron = &cronVal
			}
		}
		if req.IsActive != nil {
			next.IsActive = *req.IsActive
		}
		after, err := s.repo.UpdateConnector(ctx, tx, next)
		if err != nil {
			var pgErr *pgconn.PgError
			if errors.As(err, &pgErr) && pgErr.Code == "23505" {
				return pkg.WrapAppError(http.StatusConflict, "CONNECTOR_CODE_EXISTS", "Kode konektor sudah terdaftar pada tenant ini", err)
			}
			return err
		}
		auditReason := ""
		if req.IsActive != nil && before.IsActive != after.IsActive {
			if after.IsActive {
				auditReason = "Konektor diaktifkan"
			} else {
				auditReason = "Konektor dinonaktifkan"
			}
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "integration", "CONNECTOR_UPDATED", "sys_integration_connectors", id.String(), before, after, auditReason)); err != nil {
			return err
		}
		s.hydrateConnectorSafeMeta(after)
		updated = after
		return nil
	})
	return updated, err
}

func (s *Service) DeleteConnector(ctx context.Context, id uuid.UUID) error {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	return pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetConnectorByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "CONNECTOR_NOT_FOUND", "Konektor integrasi tidak ditemukan")
		}
		if err := s.repo.DeleteConnector(ctx, tx, meta.TenantID, id); err != nil {
			return err
		}
		return aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "integration", "CONNECTOR_DELETED", "sys_integration_connectors", id.String(), before, nil, ""))
	})
}

func (s *Service) TestConnector(ctx context.Context, id uuid.UUID) (*ConnectorTestResponse, error) {
	c, err := s.GetConnector(ctx, id)
	if err != nil {
		return nil, err
	}
	targetURL := strings.TrimSpace(c.BaseURL)
	hasCustomHealth := false
	if len(c.EndpointsJSON) > 0 {
		var ep map[string]any
		if json.Unmarshal(c.EndpointsJSON, &ep) == nil {
			if hp, ok := ep["health"].(string); ok && strings.TrimSpace(hp) != "" {
				targetURL = joinConnectorURL(targetURL, hp)
				hasCustomHealth = true
			}
		}
	}

	var authMap map[string]any
	if dec, decErr := pkg.DecryptAESGCM(s.encKey, c.authConfigEncrypted); decErr == nil {
		_ = json.Unmarshal([]byte(dec), &authMap)
	}
	if c.AuthType == "API_KEY" && authMap != nil {
		if rawHdr, _ := authMap["header_name"].(string); strings.TrimSpace(rawHdr) != "" && !isValidHTTPHeaderName(strings.TrimSpace(rawHdr)) {
			return &ConnectorTestResponse{
				Reachable: false,
				TestedURL: targetURL,
				Message:   fmt.Sprintf("Header Name tersimpan tidak valid (%q). Klik Edit, ubah Header Name menjadi X-API-Key, lalu klik Simpan Perubahan.", rawHdr),
			}, nil
		}
	}

	client := &http.Client{Timeout: 8 * time.Second}
	doProbe := func(probeURL string) (int, int64, error) {
		req, reqErr := http.NewRequestWithContext(ctx, http.MethodGet, probeURL, nil)
		if reqErr != nil {
			return 0, 0, reqErr
		}
		if authMap != nil {
			applyAuthHeaders(req, c.AuthType, authMap)
		}
		start := time.Now()
		resp, doErr := client.Do(req)
		latency := time.Since(start).Milliseconds()
		if doErr != nil {
			return 0, latency, doErr
		}
		defer resp.Body.Close()
		return resp.StatusCode, latency, nil
	}

	statusCode, latency, probeErr := doProbe(targetURL)
	if probeErr != nil {
		msg := "Gagal menghubungi endpoint: " + probeErr.Error()
		if strings.Contains(probeErr.Error(), "parse ") {
			msg = "URL tidak valid: " + probeErr.Error()
		}
		return &ConnectorTestResponse{
			Reachable: false,
			LatencyMS: latency,
			TestedURL: targetURL,
			Message:   msg,
		}, nil
	}

	// Fallback otomatis ke /health jika Base URL HRIS tidak melayani root path (HTTP 404).
	if statusCode == http.StatusNotFound && !hasCustomHealth && c.ConnectorType == "HRIS" && !strings.HasSuffix(strings.ToLower(targetURL), "/health") {
		healthURL := joinConnectorURL(targetURL, "/health")
		if hCode, hLat, hErr := doProbe(healthURL); hErr == nil && hCode >= 200 && hCode < 300 {
			statusCode = hCode
			latency = hLat
			targetURL = healthURL
		}
	}

	reachable := statusCode >= 200 && statusCode < 300
	msg := fmt.Sprintf("Endpoint merespons HTTP %d dalam %d ms (%s)", statusCode, latency, targetURL)
	switch statusCode {
	case http.StatusUnauthorized, http.StatusForbidden:
		msg = fmt.Sprintf("Autentikasi ditolak HTTP %d (%d ms) - periksa API Key/Token", statusCode, latency)
	case http.StatusNotFound:
		msg = fmt.Sprintf("Endpoint tidak ditemukan HTTP 404 (%d ms) pada %s - periksa Base URL", latency, targetURL)
	}
	return &ConnectorTestResponse{
		Reachable:  reachable,
		StatusCode: statusCode,
		LatencyMS:  latency,
		TestedURL:  targetURL,
		Message:    msg,
	}, nil
}

func (s *Service) DryRunConnector(ctx context.Context, id uuid.UUID, req DryRunRequest) ([]map[string]any, error) {
	c, err := s.GetConnector(ctx, id)
	if err != nil {
		return nil, err
	}
	mapping := req.FieldMapping
	if len(mapping) == 0 && len(c.FieldMapping) > 0 {
		_ = json.Unmarshal(c.FieldMapping, &mapping)
	}
	if len(mapping) == 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "MAPPING_EMPTY", "field_mapping_json belum dikonfigurasi")
	}
	samples := req.SamplePayload
	if len(samples) > 5 {
		samples = samples[:5]
	}
	preview := make([]map[string]any, 0, len(samples))
	for _, row := range samples {
		mapped := make(map[string]any, len(mapping))
		for targetField, sourcePath := range mapping {
			mapped[targetField] = lookupDotPath(row, sourcePath)
		}
		preview = append(preview, mapped)
	}
	return preview, nil
}

func (s *Service) SyncConnector(ctx context.Context, id uuid.UUID, req SyncRequest) (*Connector, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}

	// Baca konfigurasi konektor lebih dulu di luar transaksi tulis panjang agar panggilan HTTP tidak mengunci DB.
	c, err := s.GetConnector(ctx, id)
	if err != nil {
		return nil, err
	}
	if !c.IsActive {
		return nil, pkg.NewAppError(http.StatusConflict, "CONNECTOR_INACTIVE", "Konektor sedang nonaktif. Aktifkan konektor terlebih dahulu sebelum menjalankan Sync Now.")
	}

	// Mode 1: Tarik data langsung dari HRIS Bridge (tombol Sync Now di UI mengirim records kosong).
	if c.ConnectorType == "HRIS" && len(req.Records) == 0 {
		var authMap map[string]any
		if dec, decErr := pkg.DecryptAESGCM(s.encKey, c.authConfigEncrypted); decErr == nil {
			_ = json.Unmarshal([]byte(dec), &authMap)
		}
		return s.syncHRISFromBridge(ctx, meta.TenantID, id, c, authMap, req)
	}

	// Mode 2: Push payload records manual (kompatibilitas mundur).
	var updated *Connector
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		locked, err := s.repo.GetConnectorByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if locked == nil {
			return pkg.NewAppError(http.StatusNotFound, "CONNECTOR_NOT_FOUND", "Konektor integrasi tidak ditemukan")
		}
		if !locked.IsActive {
			return pkg.NewAppError(http.StatusConflict, "CONNECTOR_INACTIVE", "Konektor sedang nonaktif")
		}

		mapping := map[string]string{}
		_ = json.Unmarshal(locked.FieldMapping, &mapping)
		createdCount, updatedCount, failedCount := 0, 0, 0

		if locked.ConnectorType == "HRIS" && len(req.Records) > 0 {
			for _, rec := range req.Records {
				empID := pickString(rec, mapping, "employee_id")
				fullName := pickString(rec, mapping, "full_name")
				email := pickString(rec, mapping, "email")
				phone := pickString(rec, mapping, "phone")
				dept := pickString(rec, mapping, "department")
				jobTitle := pickString(rec, mapping, "job_title")
				status := strings.ToUpper(pickString(rec, mapping, "status"))
				if empID == "" || fullName == "" {
					failedCount++
					continue
				}
				sp, spErr := tx.Begin(ctx)
				if spErr != nil {
					return spErr
				}
				_, isNew, uErr := s.repo.UpsertSyncedEmployeeFull(ctx, sp, meta.TenantID, empID, fullName, email, phone, dept, jobTitle, status, "")
				if uErr != nil {
					_ = sp.Rollback(ctx)
					failedCount++
					continue
				}
				if cErr := sp.Commit(ctx); cErr != nil {
					failedCount++
					continue
				}
				if isNew {
					createdCount++
				} else {
					updatedCount++
				}
			}
		}

		syncStatus := "SUCCESS"
		if failedCount > 0 && (createdCount > 0 || updatedCount > 0) {
			syncStatus = "PARTIAL"
		} else if failedCount > 0 {
			syncStatus = "FAILED"
		}
		summary := map[string]any{
			"mode":    "MANUAL_RECORDS",
			"created": createdCount,
			"updated": updatedCount,
			"failed":  failedCount,
			"total":   len(req.Records),
		}
		after, err := s.repo.UpdateConnectorSyncResult(ctx, tx, meta.TenantID, id, syncStatus, summary)
		if err != nil {
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "integration", "CONNECTOR_SYNC_EXECUTED", "sys_integration_connectors", id.String(), nil, summary, syncStatus)); err != nil {
			return err
		}
		s.hydrateConnectorSafeMeta(after)
		updated = after
		return nil
	})
	return updated, err
}

// ---------- Webhooks ----------

func (s *Service) ListWebhooks(ctx context.Context, direction string, isActive *bool) ([]Webhook, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var out []Webhook
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, err := s.repo.ListWebhooks(ctx, tx, meta.TenantID, strings.ToUpper(strings.TrimSpace(direction)), isActive)
		if err != nil {
			return err
		}
		out = rows
		return nil
	})
	return out, err
}

func (s *Service) GetWebhook(ctx context.Context, id uuid.UUID) (*Webhook, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var out *Webhook
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		w, err := s.repo.GetWebhookByID(ctx, tx, meta.TenantID, id, false)
		if err != nil {
			return err
		}
		if w == nil {
			return pkg.NewAppError(http.StatusNotFound, "WEBHOOK_NOT_FOUND", "Konfigurasi webhook tidak ditemukan")
		}
		out = w
		return nil
	})
	return out, err
}

func (s *Service) CreateWebhook(ctx context.Context, req CreateWebhookRequest) (*CreateWebhookResponse, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	req.Direction = strings.ToUpper(strings.TrimSpace(req.Direction))
	req.Name = strings.TrimSpace(req.Name)
	if req.Direction != "INBOUND" && req.Direction != "OUTBOUND" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_DIRECTION", "direction harus INBOUND atau OUTBOUND")
	}
	if req.Name == "" || len(req.Events) == 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "name dan minimal 1 events wajib diisi")
	}
	if req.Direction == "OUTBOUND" && (req.TargetURL == nil || strings.TrimSpace(*req.TargetURL) == "") {
		return nil, pkg.NewAppError(http.StatusBadRequest, "TARGET_URL_REQUIRED", "target_url wajib diisi untuk webhook OUTBOUND")
	}

	plainSecret, err := pkg.GenerateRandomToken("whsec_", 24)
	if err != nil {
		return nil, err
	}
	secretEnc, err := pkg.EncryptAESGCM(s.encKey, plainSecret)
	if err != nil {
		return nil, err
	}

	var customHdrEnc *string
	if len(req.CustomHeaders) > 0 {
		for k := range req.CustomHeaders {
			if !isValidHTTPHeaderName(strings.TrimSpace(k)) {
				return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_HEADER_NAME", fmt.Sprintf("Nama custom header tidak valid: %q", k))
			}
		}
		rawHdr, _ := json.Marshal(req.CustomHeaders)
		enc, err := pkg.EncryptAESGCM(s.encKey, string(rawHdr))
		if err != nil {
			return nil, err
		}
		customHdrEnc = &enc
	}

	var endpointToken *string
	if req.Direction == "INBOUND" {
		tenantHex := strings.ReplaceAll(meta.TenantID.String(), "-", "")
		tok, err := pkg.GenerateRandomToken("whin_"+tenantHex+"_", 12)
		if err != nil {
			return nil, err
		}
		endpointToken = &tok
	}

	timeoutMS := req.TimeoutMS
	if timeoutMS <= 0 {
		timeoutMS = 10000
	}
	maxRetries := req.MaxRetries
	if maxRetries <= 0 {
		maxRetries = 5
	}
	isActive := true
	if req.IsActive != nil {
		isActive = *req.IsActive
	}

	var resp *CreateWebhookResponse
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		w, err := s.repo.CreateWebhook(ctx, tx, meta.TenantID, req, endpointToken, customHdrEnc, secretEnc, timeoutMS, maxRetries, isActive)
		if err != nil {
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "integration", "WEBHOOK_CREATED", "sys_webhooks", w.ID.String(), nil, w, req.Name)); err != nil {
			return err
		}
		resp = &CreateWebhookResponse{
			Webhook:       w,
			SigningSecret: plainSecret,
		}
		return nil
	})
	return resp, err
}

func (s *Service) UpdateWebhook(ctx context.Context, id uuid.UUID, req UpdateWebhookRequest) (*Webhook, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var updated *Webhook
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetWebhookByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "WEBHOOK_NOT_FOUND", "Konfigurasi webhook tidak ditemukan")
		}
		next := *before
		if req.Name != nil {
			next.Name = strings.TrimSpace(*req.Name)
		}
		if req.TargetURL != nil {
			next.TargetURL = req.TargetURL
		}
		if req.Events != nil {
			next.Events = req.Events
		}
		if len(req.ScopeFilterJSON) > 0 {
			next.ScopeFilterJSON = req.ScopeFilterJSON
		}
		if req.CustomHeaders != nil {
			for k := range req.CustomHeaders {
				if !isValidHTTPHeaderName(strings.TrimSpace(k)) {
					return pkg.NewAppError(http.StatusBadRequest, "INVALID_HEADER_NAME", fmt.Sprintf("Nama custom header tidak valid: %q", k))
				}
			}
			rawHdr, _ := json.Marshal(req.CustomHeaders)
			enc, err := pkg.EncryptAESGCM(s.encKey, string(rawHdr))
			if err != nil {
				return err
			}
			next.customHeadersEncrypted = &enc
		}
		if req.TimeoutMS != nil && *req.TimeoutMS > 0 {
			next.TimeoutMS = *req.TimeoutMS
		}
		if req.MaxRetries != nil && *req.MaxRetries > 0 {
			next.MaxRetries = *req.MaxRetries
		}
		if req.IsActive != nil {
			next.IsActive = *req.IsActive
		}
		after, err := s.repo.UpdateWebhook(ctx, tx, next)
		if err != nil {
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "integration", "WEBHOOK_UPDATED", "sys_webhooks", id.String(), before, after, "")); err != nil {
			return err
		}
		updated = after
		return nil
	})
	return updated, err
}

func (s *Service) DeleteWebhook(ctx context.Context, id uuid.UUID) error {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	return pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetWebhookByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "WEBHOOK_NOT_FOUND", "Konfigurasi webhook tidak ditemukan")
		}
		if err := s.repo.DeleteWebhook(ctx, tx, meta.TenantID, id); err != nil {
			return err
		}
		return aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "integration", "WEBHOOK_DELETED", "sys_webhooks", id.String(), before, nil, ""))
	})
}

func (s *Service) RotateWebhookSecret(ctx context.Context, id uuid.UUID, graceHours int) (*RotateSecretResponse, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if graceHours <= 0 {
		graceHours = 24
	}
	if graceHours > 168 {
		graceHours = 168
	}
	newSecret, err := pkg.GenerateRandomToken("whsec_", 24)
	if err != nil {
		return nil, err
	}
	newEnc, err := pkg.EncryptAESGCM(s.encKey, newSecret)
	if err != nil {
		return nil, err
	}
	graceUntil := time.Now().UTC().Add(time.Duration(graceHours) * time.Hour)

	var resp *RotateSecretResponse
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetWebhookByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "WEBHOOK_NOT_FOUND", "Konfigurasi webhook tidak ditemukan")
		}
		after, err := s.repo.RotateWebhookSecret(ctx, tx, meta.TenantID, id, before.signingSecretEncrypted, newEnc, graceUntil)
		if err != nil {
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "integration", "WEBHOOK_SECRET_ROTATED", "sys_webhooks", id.String(), before, after, fmt.Sprintf("Grace period %d jam", graceHours))); err != nil {
			return err
		}
		resp = &RotateSecretResponse{
			Webhook:          after,
			SigningSecret:    newSecret,
			SecretGraceUntil: graceUntil,
		}
		return nil
	})
	return resp, err
}

func (s *Service) TestWebhook(ctx context.Context, id uuid.UUID, req TestWebhookRequest) (*WebhookDelivery, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	eventName := strings.TrimSpace(req.EventName)
	if eventName == "" {
		eventName = "system.ping"
	}
	payload := req.Payload
	if payload == nil {
		payload = map[string]any{"event": eventName, "timestamp": time.Now().UTC().Format(time.RFC3339), "tenant_id": meta.TenantID.String()}
	}
	rawPayload, _ := json.Marshal(payload)

	var delID uuid.UUID
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		w, err := s.repo.GetWebhookByID(ctx, tx, meta.TenantID, id, false)
		if err != nil {
			return err
		}
		if w == nil {
			return pkg.NewAppError(http.StatusNotFound, "WEBHOOK_NOT_FOUND", "Konfigurasi webhook tidak ditemukan")
		}
		if w.Direction != "OUTBOUND" {
			return pkg.NewAppError(http.StatusBadRequest, "INVALID_DIRECTION", "Test event hanya berlaku untuk webhook OUTBOUND")
		}
		idemKey, _ := pkg.GenerateRandomToken("test_", 12)
		del, _, err := s.repo.CreateDelivery(ctx, tx, meta.TenantID, id, "OUTBOUND", eventName, idemKey, json.RawMessage(`{}`), rawPayload, "PENDING")
		if err != nil {
			return err
		}
		delID = del.ID
		return nil
	})
	if err != nil {
		return nil, err
	}
	return s.dispatcher.DeliverByID(ctx, meta.TenantID, delID)
}

// HandleInbound processes dynamic inbound webhook calls with HMAC verification & idempotency.
func (s *Service) HandleInbound(ctx context.Context, endpointToken, signatureHeader, idempotencyKey string, tenantHeader *uuid.UUID, body []byte) (map[string]any, error) {
	tenantID := uuid.Nil
	if strings.HasPrefix(endpointToken, "whin_") && len(endpointToken) >= 37 {
		hexID := endpointToken[5:37]
		formatted := fmt.Sprintf("%s-%s-%s-%s-%s", hexID[0:8], hexID[8:12], hexID[12:16], hexID[16:20], hexID[20:32])
		if parsed, err := uuid.Parse(formatted); err == nil {
			tenantID = parsed
		}
	}
	if tenantID == uuid.Nil && tenantHeader != nil {
		tenantID = *tenantHeader
	}
	if tenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_WEBHOOK_TOKEN", "Token webhook inbound tidak valid atau header X-Tenant-ID diperlukan")
	}

	if strings.TrimSpace(idempotencyKey) == "" {
		idempotencyKey = pkg.HashTokenSHA256(string(body))
	}

	var result map[string]any
	err := pkg.WithTenantTx(ctx, s.pool, tenantID, func(tx pgx.Tx) error {
		hook, err := s.repo.GetWebhookByEndpointToken(ctx, tx, tenantID, endpointToken)
		if err != nil {
			return err
		}
		if hook == nil || !hook.IsActive {
			return pkg.NewAppError(http.StatusNotFound, "WEBHOOK_NOT_FOUND", "Endpoint webhook inbound tidak ditemukan atau nonaktif")
		}

		activeSecret, err := pkg.DecryptAESGCM(s.encKey, hook.signingSecretEncrypted)
		if err != nil {
			return err
		}
		valid := pkg.VerifyHMACSHA256(activeSecret, signatureHeader, body)
		if !valid && hook.previousSecretEncrypted != nil && hook.SecretGraceUntil != nil && time.Now().UTC().Before(*hook.SecretGraceUntil) {
			if prevSecret, pErr := pkg.DecryptAESGCM(s.encKey, *hook.previousSecretEncrypted); pErr == nil {
				valid = pkg.VerifyHMACSHA256(prevSecret, signatureHeader, body)
			}
		}
		if !valid {
			return pkg.NewAppError(http.StatusUnauthorized, "INVALID_SIGNATURE", "Signature HMAC-SHA256 webhook tidak valid")
		}

		var eventName = "inbound.event"
		var payloadMap map[string]any
		if json.Unmarshal(body, &payloadMap) == nil {
			if e, ok := payloadMap["event"].(string); ok && e != "" {
				eventName = e
			}
		}

		del, isDup, err := s.repo.CreateDelivery(ctx, tx, tenantID, hook.ID, "INBOUND", eventName, idempotencyKey, json.RawMessage(`{"X-Webhook-Signature":"[REDACTED]"}`), body, "DELIVERED")
		if err != nil {
			return err
		}
		if isDup {
			result = map[string]any{"status": "duplicate_ignored", "idempotency_key": idempotencyKey}
			return nil
		}
		code := 200
		msg := "ACCEPTED"
		_, _ = s.repo.UpdateDeliveryAttempt(ctx, tx, tenantID, del.ID, &code, &msg, 0, 1, "DELIVERED", nil, nil, true)
		result = map[string]any{"status": "accepted", "delivery_id": del.ID, "idempotency_key": idempotencyKey}
		return nil
	})
	return result, err
}

func (s *Service) ListDeliveries(ctx context.Context, webhookID uuid.UUID, f DeliveryFilter) ([]WebhookDelivery, pkg.ApiMeta, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.ApiMeta{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if f.Page <= 0 {
		f.Page = 1
	}
	if f.Limit <= 0 {
		f.Limit = 20
	} else if f.Limit > 200 {
		f.Limit = 200
	}
	var (
		items []WebhookDelivery
		total int
	)
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, count, err := s.repo.ListDeliveries(ctx, tx, meta.TenantID, webhookID, f)
		if err != nil {
			return err
		}
		items = rows
		total = count
		return nil
	})
	if err != nil {
		return nil, pkg.ApiMeta{}, err
	}
	return items, pkg.ApiMeta{Page: f.Page, Limit: f.Limit, Total: total}, nil
}

func (s *Service) GetDelivery(ctx context.Context, deliveryID uuid.UUID) (*WebhookDelivery, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var out *WebhookDelivery
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		d, err := s.repo.GetDeliveryByID(ctx, tx, meta.TenantID, deliveryID)
		if err != nil {
			return err
		}
		if d == nil {
			return pkg.NewAppError(http.StatusNotFound, "DELIVERY_NOT_FOUND", "Log pengiriman webhook tidak ditemukan")
		}
		out = d
		return nil
	})
	return out, err
}

func (s *Service) ReplayDelivery(ctx context.Context, deliveryID uuid.UUID) (*WebhookDelivery, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	updated, err := s.dispatcher.DeliverByID(ctx, meta.TenantID, deliveryID)
	if err != nil {
		return nil, err
	}
	_ = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		return aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "integration", "WEBHOOK_DELIVERY_REPLAYED", "sys_webhook_deliveries", deliveryID.String(), nil, updated, "Manual replay"))
	})
	return updated, nil
}

// ---------- Helpers ----------

func isValidHTTPHeaderName(name string) bool {
	if len(name) == 0 || len(name) > 64 {
		return false
	}
	return validHTTPHeaderNameRe.MatchString(name)
}

func containsControlChars(s string) bool {
	return strings.ContainsAny(s, "\r\n\x00")
}

func validateAndNormalizeAuthConfig(authType string, cfg map[string]any) (map[string]any, error) {
	out := map[string]any{}
	for k, v := range cfg {
		if str, ok := v.(string); ok {
			trimmed := strings.TrimSpace(str)
			if containsControlChars(trimmed) {
				return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_AUTH_CONFIG", fmt.Sprintf("Nilai %s mengandung karakter baris baru yang tidak diizinkan", k))
			}
			out[k] = trimmed
		} else if v != nil {
			out[k] = v
		}
	}

	switch authType {
	case "NONE":
		return map[string]any{}, nil
	case "API_KEY":
		hdr, _ := out["header_name"].(string)
		hdr = strings.TrimSpace(hdr)
		if hdr == "" {
			hdr = "X-API-Key"
		}
		if !isValidHTTPHeaderName(hdr) {
			return nil, pkg.NewAppError(
				http.StatusBadRequest,
				"INVALID_HEADER_NAME",
				fmt.Sprintf("Header Name %q tidak valid. Gunakan huruf, angka, dan tanda '-' saja (contoh: X-API-Key).", hdr),
			)
		}
		out["header_name"] = hdr
	case "BEARER":
		if tok, ok := out["token"].(string); ok {
			out["token"] = strings.TrimSpace(tok)
		}
	case "BASIC":
		if u, ok := out["username"].(string); ok {
			out["username"] = strings.TrimSpace(u)
		}
	}
	return out, nil
}

func normalizeConnectorBaseURL(raw string) (string, error) {
	s := strings.TrimSpace(raw)
	s = strings.Trim(s, `"'`)
	if strings.HasPrefix(s, "[") && strings.HasSuffix(s, "]") {
		inner := strings.TrimSpace(s[1 : len(s)-1])
		lowerInner := strings.ToLower(inner)
		if strings.HasPrefix(lowerInner, "http://") || strings.HasPrefix(lowerInner, "https://") {
			s = inner
		}
	}

	for _, prefix := range []string{"https://", "http://"} {
		if strings.HasPrefix(strings.ToLower(s), prefix) {
			rest := strings.TrimSpace(s[len(prefix):])
			if strings.HasPrefix(rest, "[") && strings.HasSuffix(rest, "]") {
				candidate := strings.TrimSpace(rest[1 : len(rest)-1])
				lowerCand := strings.ToLower(candidate)
				if strings.HasPrefix(lowerCand, "http://") || strings.HasPrefix(lowerCand, "https://") {
					s = candidate
					break
				}
			}
			lowerRest := strings.ToLower(rest)
			if strings.HasPrefix(lowerRest, "http://") || strings.HasPrefix(lowerRest, "https://") {
				s = rest
				break
			}
		}
	}

	u, err := url.Parse(s)
	if err != nil {
		return "", fmt.Errorf("URL tidak valid: %w", err)
	}
	scheme := strings.ToLower(u.Scheme)
	if scheme != "http" && scheme != "https" {
		return "", fmt.Errorf("Base URL wajib diawali http:// atau https://")
	}
	if strings.TrimSpace(u.Host) == "" {
		return "", fmt.Errorf("Base URL wajib memiliki host yang valid (contoh: http://127.0.0.1:8081/api/v1/hris)")
	}
	return strings.TrimRight(u.String(), "/"), nil
}

func joinConnectorURL(baseURL, suffix string) string {
	b := strings.TrimRight(strings.TrimSpace(baseURL), "/")
	p := strings.TrimSpace(suffix)
	if p == "" {
		return b
	}
	lowerP := strings.ToLower(p)
	if strings.HasPrefix(lowerP, "http://") || strings.HasPrefix(lowerP, "https://") {
		return p
	}
	if !strings.HasPrefix(p, "/") {
		p = "/" + p
	}
	return b + p
}

func hasAnyAuthConfigUpdate(cfg map[string]any) bool {
	if len(cfg) == 0 {
		return false
	}
	for k, v := range cfg {
		if v == nil {
			continue
		}
		if str, ok := v.(string); ok {
			trimmed := strings.TrimSpace(str)
			if k == "header_name" && trimmed != "" {
				return true
			}
			if trimmed == "" || trimmed == "********" {
				continue
			}
			return true
		}
		return true
	}
	return false
}

func isValidConnectorType(s string) bool {
	switch s {
	case "HRIS", "ERP", "WHATSAPP", "GPS_TRACKER", "SSO_OIDC":
		return true
	default:
		return false
	}
}

func isValidAuthType(s string) bool {
	switch s {
	case "NONE", "API_KEY", "BEARER", "BASIC", "OAUTH2_CLIENT":
		return true
	default:
		return false
	}
}

func applyAuthHeaders(req *http.Request, authType string, cfg map[string]any) {
	switch authType {
	case "API_KEY":
		headerName, _ := cfg["header_name"].(string)
		headerName = strings.TrimSpace(headerName)
		if !isValidHTTPHeaderName(headerName) {
			headerName = "X-API-Key"
		}
		if key, _ := cfg["api_key"].(string); strings.TrimSpace(key) != "" {
			req.Header.Set(headerName, strings.TrimSpace(key))
		}
	case "BEARER":
		if tok, _ := cfg["token"].(string); strings.TrimSpace(tok) != "" {
			req.Header.Set("Authorization", "Bearer "+strings.TrimSpace(tok))
		}
	case "BASIC":
		user, _ := cfg["username"].(string)
		pass, _ := cfg["password"].(string)
		if strings.TrimSpace(user) != "" {
			req.SetBasicAuth(strings.TrimSpace(user), pass)
		}
	}
}

func lookupDotPath(data map[string]any, path string) any {
	parts := strings.Split(strings.TrimSpace(path), ".")
	var cur any = data
	for _, p := range parts {
		m, ok := cur.(map[string]any)
		if !ok {
			return nil
		}
		cur, ok = m[p]
		if !ok {
			return nil
		}
	}
	return cur
}

func pickString(row map[string]any, mapping map[string]string, target string) string {
	path := target
	if mapped, ok := mapping[target]; ok && strings.TrimSpace(mapped) != "" {
		path = mapped
	}
	if val := lookupDotPath(row, path); val != nil {
		return strings.TrimSpace(fmt.Sprint(val))
	}
	return ""
}
