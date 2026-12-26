package sysstorage

import (
	"bytes"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"pool-station/api/internal/middleware"
	"pool-station/api/internal/modules/aud"
	"pool-station/api/internal/pkg"
	"pool-station/api/internal/pkg/storage"
)

// Handler exposes tenant-scoped dynamic Object Storage settings endpoints.
type Handler struct {
	pool     *pgxpool.Pool
	encKey   []byte
	resolver *storage.Resolver
}

// NewHandler creates a new sysstorage Handler.
func NewHandler(pool *pgxpool.Pool, encKey []byte, resolver *storage.Resolver) *Handler {
	return &Handler{
		pool:     pool,
		encKey:   encKey,
		resolver: resolver,
	}
}

// RegisterProtectedRoutes mounts /settings/storage routes on the protected router.
func (h *Handler) RegisterProtectedRoutes(r chi.Router) {
	r.With(middleware.RequireAnyPermission("integration:view", "master:view")).Get("/settings/storage", h.GetSettings)
	r.With(middleware.RequireAnyPermission("integration:manage", "master:manage")).Put("/settings/storage", h.UpdateSettings)
	r.With(middleware.RequireAnyPermission("integration:manage", "master:manage")).Post("/settings/storage/test", h.TestSettings)
}

// StorageSettingsView is the sanitized API representation (secrets are never returned in plaintext).
type StorageSettingsView struct {
	TenantID              uuid.UUID  `json:"tenant_id"`
	Provider              string     `json:"provider"`
	Endpoint              string     `json:"endpoint"`
	Bucket                string     `json:"bucket"`
	Region                string     `json:"region"`
	AccessKeyMasked       string     `json:"access_key_masked"`
	HasAccessKey          bool       `json:"has_access_key"`
	HasSecretKey          bool       `json:"has_secret_key"`
	UsePathStyle          bool       `json:"use_path_style"`
	PublicBaseURL         string     `json:"public_base_url"`
	PresignTTLMinutes     int        `json:"presign_ttl_minutes"`
	FallbackLocalRead     bool       `json:"fallback_local_read"`
	IsActive              bool       `json:"is_active"`
	LastTestAt            *time.Time `json:"last_test_at,omitempty"`
	LastTestStatus        *string    `json:"last_test_status,omitempty"`
	LastTestMessage       string     `json:"last_test_message"`
	UpdatedAt             *time.Time `json:"updated_at,omitempty"`
	ActiveRuntimeDriver   string     `json:"active_runtime_driver"`
	ActiveRuntimeProvider string     `json:"active_runtime_provider"`
	ActiveRuntimeBucket   string     `json:"active_runtime_bucket"`
}

// UpdateStorageSettingsRequest is the payload for PUT /api/v1/settings/storage.
type UpdateStorageSettingsRequest struct {
	Provider          string `json:"provider"`
	Endpoint          string `json:"endpoint"`
	Bucket            string `json:"bucket"`
	Region            string `json:"region"`
	AccessKey         string `json:"access_key,omitempty"`
	SecretKey         string `json:"secret_key,omitempty"`
	UsePathStyle      bool   `json:"use_path_style"`
	PublicBaseURL     string `json:"public_base_url"`
	PresignTTLMinutes int    `json:"presign_ttl_minutes"`
	FallbackLocalRead bool   `json:"fallback_local_read"`
	IsActive          bool   `json:"is_active"`
}

// TestStorageResult summarizes the live probe against the selected storage provider.
type TestStorageResult struct {
	Reachable bool   `json:"reachable"`
	CanWrite  bool   `json:"can_write"`
	LatencyMS int64  `json:"latency_ms"`
	Provider  string `json:"provider"`
	Endpoint  string `json:"endpoint"`
	Bucket    string `json:"bucket"`
	Message   string `json:"message"`
}

func isValidProvider(p string) bool {
	switch p {
	case "LOCAL", "MINIO", "RUSTFS", "GCS_S3", "AWS_S3", "CLOUDFLARE_R2", "S3_CUSTOM":
		return true
	default:
		return false
	}
}

func maskKey(s string) string {
	t := strings.TrimSpace(s)
	if t == "" {
		return ""
	}
	if len(t) <= 6 {
		return "****"
	}
	return t[:4] + "****" + t[len(t)-3:]
}

func sanitizeEndpoint(raw string) string {
	s := strings.TrimSpace(raw)
	s = strings.TrimRight(s, "/")
	return s
}

func (h *Handler) requireTenant(r *http.Request) (uuid.UUID, bool) {
	meta, ok := middleware.GetRequestMeta(r.Context())
	if !ok || meta.TenantID == uuid.Nil {
		return uuid.Nil, false
	}
	return meta.TenantID, true
}

// GetSettings handles GET /api/v1/settings/storage.
func (h *Handler) GetSettings(w http.ResponseWriter, r *http.Request) {
	tenantID, ok := h.requireTenant(r)
	if !ok {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
		return
	}

	view := StorageSettingsView{
		TenantID:          tenantID,
		Provider:          "LOCAL",
		Endpoint:          "http://192.168.1.6:9000",
		Bucket:            "pool-station-media",
		Region:            "us-east-1",
		UsePathStyle:      true,
		PresignTTLMinutes: 15,
		FallbackLocalRead: true,
		IsActive:          true,
	}

	err := pkg.WithTenantTx(r.Context(), h.pool, tenantID, func(tx pgx.Tx) error {
		var accessEnc, secretEnc string
		var lastTestAt, updatedAt *time.Time
		var lastTestStatus *string
		err := tx.QueryRow(r.Context(), `
			SELECT provider, endpoint, bucket, region,
			       access_key_enc, secret_key_enc,
			       use_path_style, public_base_url,
			       presign_ttl_minutes, fallback_local_read, is_active,
			       last_test_at, last_test_status, last_test_message, updated_at
			FROM sys_storage_settings
			WHERE tenant_id = $1
		`, tenantID).Scan(
			&view.Provider, &view.Endpoint, &view.Bucket, &view.Region,
			&accessEnc, &secretEnc,
			&view.UsePathStyle, &view.PublicBaseURL,
			&view.PresignTTLMinutes, &view.FallbackLocalRead, &view.IsActive,
			&lastTestAt, &lastTestStatus, &view.LastTestMessage, &updatedAt,
		)
		if errors.Is(err, pgx.ErrNoRows) {
			return nil
		}
		if err != nil {
			return err
		}
		view.LastTestAt = lastTestAt
		view.LastTestStatus = lastTestStatus
		view.UpdatedAt = updatedAt
		view.HasAccessKey = strings.TrimSpace(accessEnc) != ""
		view.HasSecretKey = strings.TrimSpace(secretEnc) != ""
		if view.HasAccessKey {
			if plain, decErr := pkg.DecryptAESGCM(h.encKey, accessEnc); decErr == nil {
				view.AccessKeyMasked = maskKey(plain)
			} else {
				view.AccessKeyMasked = "****"
			}
		}
		return nil
	})
	if err != nil {
		pkg.HandleError(w, err)
		return
	}

	if h.resolver != nil {
		resolved := h.resolver.ForTenant(r.Context(), tenantID)
		if resolved.Store != nil {
			view.ActiveRuntimeDriver = resolved.Store.Driver()
			view.ActiveRuntimeProvider = resolved.Store.Provider()
			view.ActiveRuntimeBucket = resolved.Store.Bucket()
		}
	}

	pkg.RespondOK(w, http.StatusOK, "Pengaturan Object Storage berhasil dimuat", view, nil)
}

// UpdateSettings handles PUT /api/v1/settings/storage.
func (h *Handler) UpdateSettings(w http.ResponseWriter, r *http.Request) {
	tenantID, ok := h.requireTenant(r)
	if !ok {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
		return
	}

	var req UpdateStorageSettingsRequest
	if err := json.NewDecoder(io.LimitReader(r.Body, 1<<20)).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_JSON", "Payload pengaturan Object Storage tidak valid")
		return
	}

	provider := strings.ToUpper(strings.TrimSpace(req.Provider))
	if !isValidProvider(provider) {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_PROVIDER", "Provider harus LOCAL, MINIO, RUSTFS, GCS_S3, AWS_S3, CLOUDFLARE_R2, atau S3_CUSTOM")
		return
	}

	endpoint := sanitizeEndpoint(req.Endpoint)
	bucket := strings.Trim(strings.TrimSpace(req.Bucket), "/")
	region := strings.TrimSpace(req.Region)
	if region == "" {
		region = "us-east-1"
	}
	publicBase := sanitizeEndpoint(req.PublicBaseURL)
	ttl := req.PresignTTLMinutes
	if ttl < 1 || ttl > 10080 {
		ttl = 15
	}

	var savedAccessMask string
	var hasAccess, hasSecret bool

	err := pkg.WithTenantTx(r.Context(), h.pool, tenantID, func(tx pgx.Tx) error {
		var existingAccessEnc, existingSecretEnc string
		_ = tx.QueryRow(r.Context(),
			`SELECT access_key_enc, secret_key_enc FROM sys_storage_settings WHERE tenant_id = $1`,
			tenantID,
		).Scan(&existingAccessEnc, &existingSecretEnc)

		newAccessEnc := existingAccessEnc
		newSecretEnc := existingSecretEnc

		if trimmed := strings.TrimSpace(req.AccessKey); trimmed != "" {
			enc, encErr := pkg.EncryptAESGCM(h.encKey, trimmed)
			if encErr != nil {
				return encErr
			}
			newAccessEnc = enc
		}
		if trimmed := strings.TrimSpace(req.SecretKey); trimmed != "" {
			enc, encErr := pkg.EncryptAESGCM(h.encKey, trimmed)
			if encErr != nil {
				return encErr
			}
			newSecretEnc = enc
		}

		if provider != "LOCAL" && req.IsActive {
			if endpoint == "" {
				return pkg.NewAppError(http.StatusBadRequest, "ENDPOINT_REQUIRED", "Endpoint S3 wajib diisi untuk provider "+provider)
			}
			if bucket == "" {
				return pkg.NewAppError(http.StatusBadRequest, "BUCKET_REQUIRED", "Nama bucket wajib diisi untuk provider "+provider)
			}
			if strings.TrimSpace(newAccessEnc) == "" || strings.TrimSpace(newSecretEnc) == "" {
				return pkg.NewAppError(http.StatusBadRequest, "CREDENTIALS_REQUIRED", "Access Key dan Secret Key wajib diisi untuk provider "+provider)
			}
		}

		var actorID *uuid.UUID
		if meta, hasMeta := middleware.GetRequestMeta(r.Context()); hasMeta {
			actorID = meta.UserID
		}

		_, err := tx.Exec(r.Context(), `
			INSERT INTO sys_storage_settings (
				tenant_id, provider, endpoint, bucket, region,
				access_key_enc, secret_key_enc,
				use_path_style, public_base_url,
				presign_ttl_minutes, fallback_local_read, is_active,
				updated_by, updated_at
			) VALUES (
				$1, $2, $3, $4, $5,
				$6, $7,
				$8, $9,
				$10, $11, $12,
				$13, NOW()
			)
			ON CONFLICT (tenant_id) DO UPDATE SET
				provider = EXCLUDED.provider,
				endpoint = EXCLUDED.endpoint,
				bucket = EXCLUDED.bucket,
				region = EXCLUDED.region,
				access_key_enc = EXCLUDED.access_key_enc,
				secret_key_enc = EXCLUDED.secret_key_enc,
				use_path_style = EXCLUDED.use_path_style,
				public_base_url = EXCLUDED.public_base_url,
				presign_ttl_minutes = EXCLUDED.presign_ttl_minutes,
				fallback_local_read = EXCLUDED.fallback_local_read,
				is_active = EXCLUDED.is_active,
				updated_by = EXCLUDED.updated_by,
				updated_at = NOW()
		`, tenantID, provider, endpoint, bucket, region,
			newAccessEnc, newSecretEnc,
			req.UsePathStyle, publicBase,
			ttl, req.FallbackLocalRead, req.IsActive,
			actorID,
		)
		if err != nil {
			return err
		}

		hasAccess = strings.TrimSpace(newAccessEnc) != ""
		hasSecret = strings.TrimSpace(newSecretEnc) != ""
		if hasAccess {
			if plain, decErr := pkg.DecryptAESGCM(h.encKey, newAccessEnc); decErr == nil {
				savedAccessMask = maskKey(plain)
			} else {
				savedAccessMask = "****"
			}
		}

		return aud.WriteLog(r.Context(), tx, aud.NewEntryFromContext(
			r.Context(),
			"sysstorage",
			"STORAGE_SETTINGS_UPDATED",
			"sys_storage_settings",
			tenantID.String(),
			nil,
			map[string]any{
				"provider":            provider,
				"endpoint":            endpoint,
				"bucket":              bucket,
				"region":              region,
				"use_path_style":      req.UsePathStyle,
				"public_base_url":     publicBase,
				"presign_ttl_minutes": ttl,
				"fallback_local_read": req.FallbackLocalRead,
				"is_active":           req.IsActive,
				"access_key":          "[REDACTED]",
				"secret_key":          "[REDACTED]",
			},
			fmt.Sprintf("Pengaturan Object Storage diubah ke %s (%s)", provider, bucket),
		))
	})
	if err != nil {
		pkg.HandleError(w, err)
		return
	}

	if h.resolver != nil {
		h.resolver.Invalidate(tenantID)
	}

	activeDriver, activeProvider, activeBucket := "local", "LOCAL", ""
	if h.resolver != nil {
		resolved := h.resolver.ForTenant(r.Context(), tenantID)
		if resolved.Store != nil {
			activeDriver = resolved.Store.Driver()
			activeProvider = resolved.Store.Provider()
			activeBucket = resolved.Store.Bucket()
		}
	}

	pkg.RespondOK(w, http.StatusOK, "Pengaturan Object Storage disimpan dan langsung aktif tanpa restart server", StorageSettingsView{
		TenantID:              tenantID,
		Provider:              provider,
		Endpoint:              endpoint,
		Bucket:                bucket,
		Region:                region,
		AccessKeyMasked:       savedAccessMask,
		HasAccessKey:          hasAccess,
		HasSecretKey:          hasSecret,
		UsePathStyle:          req.UsePathStyle,
		PublicBaseURL:         publicBase,
		PresignTTLMinutes:     ttl,
		FallbackLocalRead:     req.FallbackLocalRead,
		IsActive:              req.IsActive,
		ActiveRuntimeDriver:   activeDriver,
		ActiveRuntimeProvider: activeProvider,
		ActiveRuntimeBucket:   activeBucket,
	}, nil)
}

// TestSettings handles POST /api/v1/settings/storage/test.
func (h *Handler) TestSettings(w http.ResponseWriter, r *http.Request) {
	tenantID, ok := h.requireTenant(r)
	if !ok {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
		return
	}

	var req UpdateStorageSettingsRequest
	if r.Body != nil {
		_ = json.NewDecoder(io.LimitReader(r.Body, 1<<20)).Decode(&req)
	}

	var (
		dbProvider, dbEndpoint, dbBucket, dbRegion, dbPublic string
		dbAccessEnc, dbSecretEnc                             string
		dbPathStyle                                          bool
	)
	_ = pkg.WithTenantTx(r.Context(), h.pool, tenantID, func(tx pgx.Tx) error {
		return tx.QueryRow(r.Context(), `
			SELECT provider, endpoint, bucket, region,
			       access_key_enc, secret_key_enc, use_path_style, public_base_url
			FROM sys_storage_settings
			WHERE tenant_id = $1
		`, tenantID).Scan(&dbProvider, &dbEndpoint, &dbBucket, &dbRegion, &dbAccessEnc, &dbSecretEnc, &dbPathStyle, &dbPublic)
	})

	provider := strings.ToUpper(strings.TrimSpace(req.Provider))
	if provider == "" {
		provider = strings.ToUpper(strings.TrimSpace(dbProvider))
	}
	if provider == "" {
		provider = "LOCAL"
	}

	endpoint := sanitizeEndpoint(req.Endpoint)
	if endpoint == "" {
		endpoint = sanitizeEndpoint(dbEndpoint)
	}
	bucket := strings.Trim(strings.TrimSpace(req.Bucket), "/")
	if bucket == "" {
		bucket = strings.Trim(strings.TrimSpace(dbBucket), "/")
	}
	region := strings.TrimSpace(req.Region)
	if region == "" {
		region = strings.TrimSpace(dbRegion)
	}
	if region == "" {
		region = "us-east-1"
	}
	usePathStyle := req.UsePathStyle
	if strings.TrimSpace(req.Provider) == "" {
		usePathStyle = dbPathStyle
	}
	publicBase := sanitizeEndpoint(req.PublicBaseURL)
	if publicBase == "" {
		publicBase = sanitizeEndpoint(dbPublic)
	}

	start := time.Now()
	result := TestStorageResult{
		Provider: provider,
		Endpoint: endpoint,
		Bucket:   bucket,
	}

	if provider == "LOCAL" {
		if h.resolver != nil && h.resolver.LocalStore() != nil {
			result.Endpoint = h.resolver.LocalStore().Endpoint()
			if err := h.resolver.LocalStore().HealthCheck(r.Context()); err != nil {
				result.Message = err.Error()
			} else {
				result.Reachable = true
				result.CanWrite = true
				result.Message = "Direktori penyimpanan lokal server siap digunakan."
			}
		} else {
			result.Message = "LocalStore belum diinisialisasi."
		}
		result.LatencyMS = time.Since(start).Milliseconds()
		h.recordTestResult(r, tenantID, result)
		pkg.RespondOK(w, http.StatusOK, result.Message, result, nil)
		return
	}

	accessKey := strings.TrimSpace(req.AccessKey)
	if accessKey == "" && strings.TrimSpace(dbAccessEnc) != "" {
		if plain, decErr := pkg.DecryptAESGCM(h.encKey, dbAccessEnc); decErr == nil {
			accessKey = plain
		}
	}
	secretKey := strings.TrimSpace(req.SecretKey)
	if secretKey == "" && strings.TrimSpace(dbSecretEnc) != "" {
		if plain, decErr := pkg.DecryptAESGCM(h.encKey, dbSecretEnc); decErr == nil {
			secretKey = plain
		}
	}

	store, err := storage.NewS3Store(storage.S3Config{
		Provider:      provider,
		Endpoint:      endpoint,
		Bucket:        bucket,
		Region:        region,
		AccessKey:     accessKey,
		SecretKey:     secretKey,
		UsePathStyle:  usePathStyle,
		PublicBaseURL: publicBase,
	})
	if err != nil {
		result.Message = err.Error()
		result.LatencyMS = time.Since(start).Milliseconds()
		h.recordTestResult(r, tenantID, result)
		pkg.RespondOK(w, http.StatusOK, result.Message, result, nil)
		return
	}

	if err := store.HealthCheck(r.Context()); err != nil {
		result.Message = err.Error()
		if strings.Contains(endpoint, ":9001") || strings.Contains(strings.ToLower(endpoint), "/browser") {
			result.Message += " (Tips: Gunakan port S3 API MinIO :9000 tanpa /browser, bukan port Web Console :9001.)"
		}
		result.LatencyMS = time.Since(start).Milliseconds()
		h.recordTestResult(r, tenantID, result)
		pkg.RespondOK(w, http.StatusOK, result.Message, result, nil)
		return
	}
	result.Reachable = true

	// Uji tulis, baca & hapus probe kecil untuk memastikan izin Read/Write bucket aktif.
	probeKey := fmt.Sprintf("%s/_healthcheck/probe-%s.txt", tenantID.String(), uuid.NewString())
	probeData := []byte("pool-station-storage-probe")
	if err := store.Put(r.Context(), probeKey, probeData, "text/plain"); err != nil {
		result.Message = "Bucket terjangkau, namun gagal menulis file uji: " + err.Error()
		result.LatencyMS = time.Since(start).Milliseconds()
		h.recordTestResult(r, tenantID, result)
		pkg.RespondOK(w, http.StatusOK, result.Message, result, nil)
		return
	}
	obj, getErr := store.Get(r.Context(), probeKey)
	if getErr != nil {
		_ = store.Delete(r.Context(), probeKey)
		result.Message = "File uji berhasil ditulis, namun gagal dibaca kembali: " + getErr.Error()
		result.LatencyMS = time.Since(start).Milliseconds()
		h.recordTestResult(r, tenantID, result)
		pkg.RespondOK(w, http.StatusOK, result.Message, result, nil)
		return
	}
	got, _ := io.ReadAll(io.LimitReader(obj.Body, 128))
	_ = obj.Body.Close()
	_ = store.Delete(r.Context(), probeKey)

	if !bytes.Equal(got, probeData) {
		result.Message = "Isi file uji tidak cocok saat dibaca kembali."
	} else {
		result.CanWrite = true
		result.Message = fmt.Sprintf("Koneksi %s ke bucket '%s' berhasil (Read/Write OK).", provider, bucket)
	}
	result.LatencyMS = time.Since(start).Milliseconds()
	h.recordTestResult(r, tenantID, result)
	pkg.RespondOK(w, http.StatusOK, result.Message, result, nil)
}

func (h *Handler) recordTestResult(r *http.Request, tenantID uuid.UUID, res TestStorageResult) {
	status := "FAILED"
	if res.Reachable && res.CanWrite {
		status = "OK"
	}
	_ = pkg.WithTenantTx(r.Context(), h.pool, tenantID, func(tx pgx.Tx) error {
		_, err := tx.Exec(r.Context(), `
			UPDATE sys_storage_settings
			SET last_test_at = NOW(), last_test_status = $2, last_test_message = $3
			WHERE tenant_id = $1
		`, tenantID, status, res.Message)
		return err
	})
}
