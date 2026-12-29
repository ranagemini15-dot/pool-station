package sys

import (
	"context"
	"errors"
	"fmt"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

// Repository handles PostgreSQL operations for sys_ tables.
type Repository struct{}

// NewRepository creates a new sys Repository.
func NewRepository() *Repository {
	return &Repository{}
}

func defaultPolicy(tenantID uuid.UUID) TenantPolicy {
	return TenantPolicy{
		TenantID:                  tenantID,
		DefaultBufferMinutes:      30,
		NoShowAutoReleaseEnabled:  true,
		NoShowReleaseMinutes:      45,
		ApprovalSLAHours:          4,
		MaxDriverHoursPerDay:      10,
		MinDriverRestMinutes:      30,
		PoolCheckinRadiusMeters:   200,
		PIIPurgeEnabled:           true,
		PIIRetentionDays:          60,
		TelemetryRetentionDays:    180,
		AllowPersonalTripGlobal:   true,
		AllowExternalDriverGlobal: true,
		LiveTrackingEnabled:       true,
		GPSWatchdogMode:           "SHADOW_LOG_ONLY",
		TrackingInternalDriver:    true,
		TrackingSelfDrive:         false,
		TrackingExternalDriver:    false,
		GPSPingMovingSec:          30,
		GPSPingIdleSec:            180,
	}
}

// GetPolicy reads sys_tenant_policies for tenantID, returning schema defaults if absent.
func (r *Repository) GetPolicy(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID) (TenantPolicy, bool, error) {
	const query = `
		SELECT
			tenant_id,
			default_buffer_minutes,
			noshow_autorelease_enabled,
			noshow_release_minutes,
			approval_sla_hours,
			max_driver_hours_per_day,
			min_driver_rest_minutes,
			pool_checkin_radius_meters,
			pii_purge_enabled,
			pii_retention_days,
			telemetry_retention_days,
			allow_personal_trip_global,
			allow_external_driver_global,
			live_tracking_enabled,
			gps_watchdog_mode,
			tracking_internal_driver,
			tracking_self_drive,
			tracking_external_driver,
			gps_ping_moving_sec,
			gps_ping_idle_sec,
			updated_at
		FROM sys_tenant_policies
		WHERE tenant_id = $1
	`

	var p TenantPolicy
	err := tx.QueryRow(ctx, query, tenantID).Scan(
		&p.TenantID,
		&p.DefaultBufferMinutes,
		&p.NoShowAutoReleaseEnabled,
		&p.NoShowReleaseMinutes,
		&p.ApprovalSLAHours,
		&p.MaxDriverHoursPerDay,
		&p.MinDriverRestMinutes,
		&p.PoolCheckinRadiusMeters,
		&p.PIIPurgeEnabled,
		&p.PIIRetentionDays,
		&p.TelemetryRetentionDays,
		&p.AllowPersonalTripGlobal,
		&p.AllowExternalDriverGlobal,
		&p.LiveTrackingEnabled,
		&p.GPSWatchdogMode,
		&p.TrackingInternalDriver,
		&p.TrackingSelfDrive,
		&p.TrackingExternalDriver,
		&p.GPSPingMovingSec,
		&p.GPSPingIdleSec,
		&p.UpdatedAt,
	)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return defaultPolicy(tenantID), false, nil
		}
		return TenantPolicy{}, false, fmt.Errorf("get tenant policy: %w", err)
	}
	return p, true, nil
}

// UpsertPolicy inserts or updates sys_tenant_policies and returns the saved row.
func (r *Repository) UpsertPolicy(ctx context.Context, tx pgx.Tx, p TenantPolicy) (TenantPolicy, error) {
	const query = `
		INSERT INTO sys_tenant_policies (
			tenant_id,
			default_buffer_minutes,
			noshow_autorelease_enabled,
			noshow_release_minutes,
			approval_sla_hours,
			max_driver_hours_per_day,
			min_driver_rest_minutes,
			pool_checkin_radius_meters,
			pii_purge_enabled,
			pii_retention_days,
			telemetry_retention_days,
			allow_personal_trip_global,
			allow_external_driver_global,
			live_tracking_enabled,
			gps_watchdog_mode,
			tracking_internal_driver,
			tracking_self_drive,
			tracking_external_driver,
			gps_ping_moving_sec,
			gps_ping_idle_sec
		) VALUES (
			$1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13,
			$14, $15, $16, $17, $18, $19, $20
		)
		ON CONFLICT (tenant_id) DO UPDATE SET
			default_buffer_minutes = EXCLUDED.default_buffer_minutes,
			noshow_autorelease_enabled = EXCLUDED.noshow_autorelease_enabled,
			noshow_release_minutes = EXCLUDED.noshow_release_minutes,
			approval_sla_hours = EXCLUDED.approval_sla_hours,
			max_driver_hours_per_day = EXCLUDED.max_driver_hours_per_day,
			min_driver_rest_minutes = EXCLUDED.min_driver_rest_minutes,
			pool_checkin_radius_meters = EXCLUDED.pool_checkin_radius_meters,
			pii_purge_enabled = EXCLUDED.pii_purge_enabled,
			pii_retention_days = EXCLUDED.pii_retention_days,
			telemetry_retention_days = EXCLUDED.telemetry_retention_days,
			allow_personal_trip_global = EXCLUDED.allow_personal_trip_global,
			allow_external_driver_global = EXCLUDED.allow_external_driver_global,
			live_tracking_enabled = EXCLUDED.live_tracking_enabled,
			gps_watchdog_mode = EXCLUDED.gps_watchdog_mode,
			tracking_internal_driver = EXCLUDED.tracking_internal_driver,
			tracking_self_drive = EXCLUDED.tracking_self_drive,
			tracking_external_driver = EXCLUDED.tracking_external_driver,
			gps_ping_moving_sec = EXCLUDED.gps_ping_moving_sec,
			gps_ping_idle_sec = EXCLUDED.gps_ping_idle_sec
		RETURNING
			tenant_id,
			default_buffer_minutes,
			noshow_autorelease_enabled,
			noshow_release_minutes,
			approval_sla_hours,
			max_driver_hours_per_day,
			min_driver_rest_minutes,
			pool_checkin_radius_meters,
			pii_purge_enabled,
			pii_retention_days,
			telemetry_retention_days,
			allow_personal_trip_global,
			allow_external_driver_global,
			live_tracking_enabled,
			gps_watchdog_mode,
			tracking_internal_driver,
			tracking_self_drive,
			tracking_external_driver,
			gps_ping_moving_sec,
			gps_ping_idle_sec,
			updated_at
	`

	var saved TenantPolicy
	err := tx.QueryRow(
		ctx,
		query,
		p.TenantID,
		p.DefaultBufferMinutes,
		p.NoShowAutoReleaseEnabled,
		p.NoShowReleaseMinutes,
		p.ApprovalSLAHours,
		p.MaxDriverHoursPerDay,
		p.MinDriverRestMinutes,
		p.PoolCheckinRadiusMeters,
		p.PIIPurgeEnabled,
		p.PIIRetentionDays,
		p.TelemetryRetentionDays,
		p.AllowPersonalTripGlobal,
		p.AllowExternalDriverGlobal,
		p.LiveTrackingEnabled,
		p.GPSWatchdogMode,
		p.TrackingInternalDriver,
		p.TrackingSelfDrive,
		p.TrackingExternalDriver,
		p.GPSPingMovingSec,
		p.GPSPingIdleSec,
	).Scan(
		&saved.TenantID,
		&saved.DefaultBufferMinutes,
		&saved.NoShowAutoReleaseEnabled,
		&saved.NoShowReleaseMinutes,
		&saved.ApprovalSLAHours,
		&saved.MaxDriverHoursPerDay,
		&saved.MinDriverRestMinutes,
		&saved.PoolCheckinRadiusMeters,
		&saved.PIIPurgeEnabled,
		&saved.PIIRetentionDays,
		&saved.TelemetryRetentionDays,
		&saved.AllowPersonalTripGlobal,
		&saved.AllowExternalDriverGlobal,
		&saved.LiveTrackingEnabled,
		&saved.GPSWatchdogMode,
		&saved.TrackingInternalDriver,
		&saved.TrackingSelfDrive,
		&saved.TrackingExternalDriver,
		&saved.GPSPingMovingSec,
		&saved.GPSPingIdleSec,
		&saved.UpdatedAt,
	)
	if err != nil {
		return TenantPolicy{}, fmt.Errorf("upsert tenant policy: %w", err)
	}
	return saved, nil
}

// ListPools retrieves all pools for tenantID with PostGIS Point lat/lon.
func (r *Repository) ListPools(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID) ([]Pool, error) {
	const query = `
		SELECT
			id,
			tenant_id,
			code,
			name,
			address,
			ST_Y(location::geometry) AS latitude,
			ST_X(location::geometry) AS longitude,
			radius_meters,
			is_active,
			created_at,
			updated_at
		FROM sys_pools
		WHERE tenant_id = $1
		ORDER BY code ASC
	`

	rows, err := tx.Query(ctx, query, tenantID)
	if err != nil {
		return nil, fmt.Errorf("list pools: %w", err)
	}
	defer rows.Close()

	pools := make([]Pool, 0)
	for rows.Next() {
		var p Pool
		if err := rows.Scan(
			&p.ID,
			&p.TenantID,
			&p.Code,
			&p.Name,
			&p.Address,
			&p.Latitude,
			&p.Longitude,
			&p.RadiusMeters,
			&p.IsActive,
			&p.CreatedAt,
			&p.UpdatedAt,
		); err != nil {
			return nil, fmt.Errorf("scan pool: %w", err)
		}
		pools = append(pools, p)
	}
	if err := rows.Err(); err != nil {
		return nil, fmt.Errorf("iterate pools: %w", err)
	}
	return pools, nil
}

// CreatePool inserts a new pool with PostGIS geography Point SRID 4326 (lon, lat).
func (r *Repository) CreatePool(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, req CreatePoolRequest) (*Pool, error) {
	const query = `
		INSERT INTO sys_pools (
			tenant_id,
			code,
			name,
			address,
			location,
			radius_meters
		) VALUES (
			$1,
			$2,
			$3,
			$4,
			ST_SetSRID(ST_MakePoint($6, $5), 4326)::geography,
			$7
		)
		RETURNING
			id,
			tenant_id,
			code,
			name,
			address,
			ST_Y(location::geometry) AS latitude,
			ST_X(location::geometry) AS longitude,
			radius_meters,
			is_active,
			created_at,
			updated_at
	`

	var p Pool
	err := tx.QueryRow(ctx, query, tenantID, req.Code, req.Name, req.Address, req.Latitude, req.Longitude, req.RadiusMeters).Scan(
		&p.ID,
		&p.TenantID,
		&p.Code,
		&p.Name,
		&p.Address,
		&p.Latitude,
		&p.Longitude,
		&p.RadiusMeters,
		&p.IsActive,
		&p.CreatedAt,
		&p.UpdatedAt,
	)
	if err != nil {
		return nil, err
	}
	return &p, nil
}

// GetPoolByID retrieves a single pool by tenant and ID.
func (r *Repository) GetPoolByID(ctx context.Context, tx pgx.Tx, tenantID, poolID uuid.UUID, forUpdate bool) (*Pool, error) {
	lock := ""
	if forUpdate {
		lock = " FOR UPDATE"
	}
	query := fmt.Sprintf(`
		SELECT
			id,
			tenant_id,
			code,
			name,
			address,
			ST_Y(location::geometry) AS latitude,
			ST_X(location::geometry) AS longitude,
			radius_meters,
			is_active,
			created_at,
			updated_at
		FROM sys_pools
		WHERE tenant_id = $1 AND id = $2%s
	`, lock)

	var p Pool
	err := tx.QueryRow(ctx, query, tenantID, poolID).Scan(
		&p.ID, &p.TenantID, &p.Code, &p.Name, &p.Address,
		&p.Latitude, &p.Longitude, &p.RadiusMeters, &p.IsActive,
		&p.CreatedAt, &p.UpdatedAt,
	)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, fmt.Errorf("get pool: %w", err)
	}
	return &p, nil
}

// UpdatePool persists updated pool details including PostGIS Point SRID 4326.
func (r *Repository) UpdatePool(ctx context.Context, tx pgx.Tx, p Pool) (*Pool, error) {
	const query = `
		UPDATE sys_pools
		SET
			name = $3,
			address = $4,
			location = ST_SetSRID(ST_MakePoint($6, $5), 4326)::geography,
			radius_meters = $7,
			is_active = $8
		WHERE tenant_id = $1 AND id = $2
		RETURNING
			id,
			tenant_id,
			code,
			name,
			address,
			ST_Y(location::geometry) AS latitude,
			ST_X(location::geometry) AS longitude,
			radius_meters,
			is_active,
			created_at,
			updated_at
	`
	var updated Pool
	err := tx.QueryRow(
		ctx, query,
		p.TenantID, p.ID, p.Name, p.Address, p.Latitude, p.Longitude, p.RadiusMeters, p.IsActive,
	).Scan(
		&updated.ID, &updated.TenantID, &updated.Code, &updated.Name, &updated.Address,
		&updated.Latitude, &updated.Longitude, &updated.RadiusMeters, &updated.IsActive,
		&updated.CreatedAt, &updated.UpdatedAt,
	)
	if err != nil {
		return nil, fmt.Errorf("update pool: %w", err)
	}
	return &updated, nil
}
