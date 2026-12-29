package sys

import (
	"context"
	"errors"
	"net/http"
	"strings"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"

	"pool-station/api/internal/middleware"
	"pool-station/api/internal/modules/aud"
	"pool-station/api/internal/pkg"
)

// Service implements business rules for tenant policies and pools.
type Service struct {
	pool *pgxpool.Pool
	repo *Repository
}

// NewService creates a new sys Service.
func NewService(pool *pgxpool.Pool, repo *Repository) *Service {
	return &Service{pool: pool, repo: repo}
}

// GetPolicy returns tenant policy configuration.
func (s *Service) GetPolicy(ctx context.Context) (*TenantPolicy, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}

	var policy TenantPolicy
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		p, _, err := s.repo.GetPolicy(ctx, tx, meta.TenantID)
		if err != nil {
			return err
		}
		policy = p
		return nil
	})
	if err != nil {
		return nil, err
	}
	return &policy, nil
}

// UpdatePolicy updates tenant policy configuration and logs an append-only audit entry.
func (s *Service) UpdatePolicy(ctx context.Context, req UpdateTenantPolicyRequest) (*TenantPolicy, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi untuk mengubah kebijakan tenant")
	}
	if meta.UserRole != "" && meta.UserRole != "SUPER_ADMIN" && meta.UserRole != "ADMIN_GA" {
		return nil, pkg.NewAppError(http.StatusForbidden, "FORBIDDEN", "Hanya SUPER_ADMIN atau ADMIN_GA yang dapat mengubah kebijakan tenant")
	}

	var saved TenantPolicy
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, existed, err := s.repo.GetPolicy(ctx, tx, meta.TenantID)
		if err != nil {
			return err
		}

		next := before
		if req.DefaultBufferMinutes != nil {
			if *req.DefaultBufferMinutes < 0 {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "default_buffer_minutes harus >= 0")
			}
			next.DefaultBufferMinutes = *req.DefaultBufferMinutes
		}
		if req.NoShowAutoReleaseEnabled != nil {
			next.NoShowAutoReleaseEnabled = *req.NoShowAutoReleaseEnabled
		}
		if req.NoShowReleaseMinutes != nil {
			if *req.NoShowReleaseMinutes <= 0 {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "noshow_release_minutes harus > 0")
			}
			next.NoShowReleaseMinutes = *req.NoShowReleaseMinutes
		}
		if req.ApprovalSLAHours != nil {
			if *req.ApprovalSLAHours <= 0 {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "approval_sla_hours harus > 0")
			}
			next.ApprovalSLAHours = *req.ApprovalSLAHours
		}
		if req.MaxDriverHoursPerDay != nil {
			if *req.MaxDriverHoursPerDay <= 0 {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "max_driver_hours_per_day harus > 0")
			}
			next.MaxDriverHoursPerDay = *req.MaxDriverHoursPerDay
		}
		if req.MinDriverRestMinutes != nil {
			if *req.MinDriverRestMinutes < 0 {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "min_driver_rest_minutes harus >= 0")
			}
			next.MinDriverRestMinutes = *req.MinDriverRestMinutes
		}
		if req.PoolCheckinRadiusMeters != nil {
			if *req.PoolCheckinRadiusMeters <= 0 {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "pool_checkin_radius_meters harus > 0")
			}
			next.PoolCheckinRadiusMeters = *req.PoolCheckinRadiusMeters
		}
		if req.PIIPurgeEnabled != nil {
			next.PIIPurgeEnabled = *req.PIIPurgeEnabled
		}
		if req.PIIRetentionDays != nil {
			if *req.PIIRetentionDays < 0 {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "pii_retention_days harus >= 0")
			}
			next.PIIRetentionDays = *req.PIIRetentionDays
		}
		if req.TelemetryRetentionDays != nil {
			if *req.TelemetryRetentionDays < 0 {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "telemetry_retention_days harus >= 0")
			}
			next.TelemetryRetentionDays = *req.TelemetryRetentionDays
		}
		if req.AllowPersonalTripGlobal != nil {
			next.AllowPersonalTripGlobal = *req.AllowPersonalTripGlobal
		}
		if req.AllowExternalDriverGlobal != nil {
			next.AllowExternalDriverGlobal = *req.AllowExternalDriverGlobal
		}
		if req.LiveTrackingEnabled != nil {
			if before.LiveTrackingEnabled && !*req.LiveTrackingEnabled && strings.TrimSpace(req.Reason) == "" {
				return pkg.NewAppError(http.StatusBadRequest, "TRACKING_DISABLE_REASON_REQUIRED", "Alasan wajib diisi saat mematikan pelacakan GPS global")
			}
			next.LiveTrackingEnabled = *req.LiveTrackingEnabled
		}
		if req.GPSWatchdogMode != nil {
			mode := strings.ToUpper(strings.TrimSpace(*req.GPSWatchdogMode))
			switch mode {
			case "OFF", "SHADOW_LOG_ONLY", "STRICT_ALERT":
				next.GPSWatchdogMode = mode
			default:
				return pkg.NewAppError(http.StatusBadRequest, "INVALID_WATCHDOG_MODE", "gps_watchdog_mode harus OFF, SHADOW_LOG_ONLY, atau STRICT_ALERT")
			}
		}
		if req.TrackingInternalDriver != nil {
			next.TrackingInternalDriver = *req.TrackingInternalDriver
		}
		if req.TrackingSelfDrive != nil {
			next.TrackingSelfDrive = *req.TrackingSelfDrive
		}
		if req.TrackingExternalDriver != nil {
			next.TrackingExternalDriver = *req.TrackingExternalDriver
		}
		if req.GPSPingMovingSec != nil {
			if *req.GPSPingMovingSec < 5 || *req.GPSPingMovingSec > 600 {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "gps_ping_moving_sec harus di antara 5 dan 600 detik")
			}
			next.GPSPingMovingSec = *req.GPSPingMovingSec
		}
		if req.GPSPingIdleSec != nil {
			if *req.GPSPingIdleSec < 15 || *req.GPSPingIdleSec > 3600 {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "gps_ping_idle_sec harus di antara 15 dan 3600 detik")
			}
			next.GPSPingIdleSec = *req.GPSPingIdleSec
		}

		updated, err := s.repo.UpsertPolicy(ctx, tx, next)
		if err != nil {
			return err
		}

		var beforeData any
		if existed {
			beforeData = before
		}
		auditAction := "TENANT_POLICY_UPDATED"
		if before.LiveTrackingEnabled != updated.LiveTrackingEnabled ||
			before.GPSWatchdogMode != updated.GPSWatchdogMode ||
			before.TrackingInternalDriver != updated.TrackingInternalDriver ||
			before.TrackingSelfDrive != updated.TrackingSelfDrive ||
			before.TrackingExternalDriver != updated.TrackingExternalDriver {
			auditAction = "TRACKING_POLICY_UPDATED"
		}
		entry := aud.NewEntryFromContext(
			ctx,
			"sys",
			auditAction,
			"sys_tenant_policies",
			meta.TenantID.String(),
			beforeData,
			updated,
			strings.TrimSpace(req.Reason),
		)
		if err := aud.WriteLog(ctx, tx, entry); err != nil {
			return err
		}

		saved = updated
		return nil
	})
	if err != nil {
		return nil, err
	}
	return &saved, nil
}

// ListPools returns all pools for the current tenant.
func (s *Service) ListPools(ctx context.Context) ([]Pool, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}

	var pools []Pool
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		items, err := s.repo.ListPools(ctx, tx, meta.TenantID)
		if err != nil {
			return err
		}
		pools = items
		return nil
	})
	if err != nil {
		return nil, err
	}
	return pools, nil
}

// CreatePool creates a new pool location using PostGIS Point SRID 4326 and writes an audit log.
func (s *Service) CreatePool(ctx context.Context, req CreatePoolRequest) (*Pool, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi untuk menambah lokasi pool")
	}

	req.Code = strings.ToUpper(strings.TrimSpace(req.Code))
	req.Name = strings.TrimSpace(req.Name)
	if req.Code == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "code wajib diisi")
	}
	if req.Name == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "name wajib diisi")
	}
	if req.Latitude < -90 || req.Latitude > 90 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_COORDINATES", "latitude harus berada di antara -90 dan 90")
	}
	if req.Longitude < -180 || req.Longitude > 180 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_COORDINATES", "longitude harus berada di antara -180 dan 180")
	}
	if req.RadiusMeters == 0 {
		req.RadiusMeters = 150
	}
	if req.RadiusMeters < 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "radius_meters harus > 0")
	}
	if req.Address != nil {
		trimmed := strings.TrimSpace(*req.Address)
		if trimmed == "" {
			req.Address = nil
		} else {
			req.Address = &trimmed
		}
	}

	var created *Pool
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		poolItem, err := s.repo.CreatePool(ctx, tx, meta.TenantID, req)
		if err != nil {
			var pgErr *pgconn.PgError
			if errors.As(err, &pgErr) && pgErr.Code == "23505" {
				return pkg.WrapAppError(http.StatusConflict, "POOL_CODE_EXISTS", "Kode pool sudah terdaftar pada tenant ini", err)
			}
			return err
		}

		entry := aud.NewEntryFromContext(
			ctx,
			"sys",
			"POOL_CREATED",
			"sys_pools",
			poolItem.ID.String(),
			nil,
			poolItem,
			"",
		)
		if err := aud.WriteLog(ctx, tx, entry); err != nil {
			return err
		}

		created = poolItem
		return nil
	})
	if err != nil {
		return nil, err
	}
	return created, nil
}

// UpdatePool updates pool metadata, coordinates, radius, and active flag with audit logging.
func (s *Service) UpdatePool(ctx context.Context, poolID uuid.UUID, req UpdatePoolRequest) (*Pool, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi untuk mengubah lokasi pool")
	}

	var saved *Pool
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetPoolByID(ctx, tx, meta.TenantID, poolID, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "POOL_NOT_FOUND", "Lokasi pool tidak ditemukan")
		}

		next := *before
		if req.Name != nil {
			name := strings.TrimSpace(*req.Name)
			if name == "" {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "name pool tidak boleh kosong")
			}
			next.Name = name
		}
		if req.Address != nil {
			addr := strings.TrimSpace(*req.Address)
			if addr == "" {
				next.Address = nil
			} else {
				next.Address = &addr
			}
		}
		if req.Latitude != nil {
			if *req.Latitude < -90 || *req.Latitude > 90 {
				return pkg.NewAppError(http.StatusBadRequest, "INVALID_COORDINATES", "latitude harus berada di antara -90 dan 90")
			}
			next.Latitude = *req.Latitude
		}
		if req.Longitude != nil {
			if *req.Longitude < -180 || *req.Longitude > 180 {
				return pkg.NewAppError(http.StatusBadRequest, "INVALID_COORDINATES", "longitude harus berada di antara -180 dan 180")
			}
			next.Longitude = *req.Longitude
		}
		if req.RadiusMeters != nil {
			if *req.RadiusMeters <= 0 {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "radius_meters harus > 0")
			}
			next.RadiusMeters = *req.RadiusMeters
		}
		if req.IsActive != nil {
			next.IsActive = *req.IsActive
		}

		after, err := s.repo.UpdatePool(ctx, tx, next)
		if err != nil {
			return err
		}

		entry := aud.NewEntryFromContext(ctx, "sys", "POOL_UPDATED", "sys_pools", after.ID.String(), before, after, "")
		if err := aud.WriteLog(ctx, tx, entry); err != nil {
			return err
		}

		saved = after
		return nil
	})
	if err != nil {
		return nil, err
	}
	return saved, nil
}
