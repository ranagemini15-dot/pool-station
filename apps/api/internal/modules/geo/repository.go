package geo

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

// Repository handles PostgreSQL + PostGIS operations for geo_ tables.
type Repository struct{}

// NewRepository creates a new geo Repository.
func NewRepository() *Repository {
	return &Repository{}
}

// ListGeofences returns geofence polygons encoded as GeoJSON.
func (r *Repository) ListGeofences(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID) ([]Geofence, error) {
	const query = `
		SELECT
			id, tenant_id, name, fence_type::text,
			ST_AsGeoJSON(area)::jsonb AS area,
			is_active, created_at, updated_at
		FROM geo_geofences
		WHERE tenant_id = $1
		ORDER BY name ASC
	`
	rows, err := tx.Query(ctx, query, tenantID)
	if err != nil {
		return nil, fmt.Errorf("list geofences: %w", err)
	}
	defer rows.Close()

	items := make([]Geofence, 0)
	for rows.Next() {
		var g Geofence
		if err := rows.Scan(&g.ID, &g.TenantID, &g.Name, &g.FenceType, &g.Area, &g.IsActive, &g.CreatedAt, &g.UpdatedAt); err != nil {
			return nil, fmt.Errorf("scan geofence: %w", err)
		}
		items = append(items, g)
	}
	return items, rows.Err()
}

// CreateGeofence inserts a GeoJSON Polygon into geo_geofences (geography Polygon SRID 4326).
func (r *Repository) CreateGeofence(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, name, fenceType string, areaGeoJSON json.RawMessage) (*Geofence, error) {
	const query = `
		INSERT INTO geo_geofences (tenant_id, name, fence_type, area)
		VALUES (
			$1,
			$2,
			$3::public.geofence_type,
			ST_SetSRID(ST_GeomFromGeoJSON($4), 4326)::geography
		)
		RETURNING
			id, tenant_id, name, fence_type::text,
			ST_AsGeoJSON(area)::jsonb AS area,
			is_active, created_at, updated_at
	`
	var g Geofence
	err := tx.QueryRow(ctx, query, tenantID, name, fenceType, string(areaGeoJSON)).Scan(
		&g.ID, &g.TenantID, &g.Name, &g.FenceType, &g.Area, &g.IsActive, &g.CreatedAt, &g.UpdatedAt,
	)
	if err != nil {
		return nil, err
	}
	return &g, nil
}

// VehicleExists verifies vehicleID belongs to tenantID.
func (r *Repository) VehicleExists(ctx context.Context, tx pgx.Tx, tenantID, vehicleID uuid.UUID) (bool, error) {
	var exists bool
	if err := tx.QueryRow(ctx, `SELECT EXISTS (SELECT 1 FROM flt_vehicles WHERE tenant_id = $1 AND id = $2)`, tenantID, vehicleID).Scan(&exists); err != nil {
		return false, fmt.Errorf("check vehicle exists: %w", err)
	}
	return exists, nil
}

// InsertTelemetry persists a GPS point in geo_telemetry_locations.
func (r *Repository) InsertTelemetry(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, req TelemetryIngestRequest) (*TelemetryLocation, error) {
	const query = `
		INSERT INTO geo_telemetry_locations (
			tenant_id, vehicle_id, booking_id, source, "position",
			speed_kmh, heading, accuracy_m, ignition_on, odometer_km, recorded_at
		) VALUES (
			$1, $2, $3, $4::public.telemetry_source,
			ST_SetSRID(ST_MakePoint($6, $5), 4326)::geography,
			$7, $8, $9, $10, $11, $12
		)
		RETURNING
			id, tenant_id, vehicle_id, booking_id, source::text,
			ST_Y("position"::geometry), ST_X("position"::geometry),
			speed_kmh::double precision, heading::double precision, accuracy_m::double precision,
			ignition_on, odometer_km, recorded_at, received_at
	`
	var t TelemetryLocation
	err := tx.QueryRow(
		ctx, query,
		tenantID, req.VehicleID, req.BookingID, req.Source,
		req.Latitude, req.Longitude,
		req.SpeedKMH, req.Heading, req.AccuracyM, req.IgnitionOn, req.OdometerKM, req.RecordedAt,
	).Scan(
		&t.ID, &t.TenantID, &t.VehicleID, &t.BookingID, &t.Source,
		&t.Latitude, &t.Longitude,
		&t.SpeedKMH, &t.Heading, &t.AccuracyM,
		&t.IgnitionOn, &t.OdometerKM, &t.RecordedAt, &t.ReceivedAt,
	)
	if err != nil {
		return nil, err
	}
	return &t, nil
}

// CheckOperationalZoneAlert inserts an EXIT_ZONE alert when active OPERATIONAL_ZONE fences exist
// and the point is outside all of them.
func (r *Repository) CheckOperationalZoneAlert(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, req TelemetryIngestRequest) (*GeofenceAlert, error) {
	const checkQuery = `
		SELECT
			EXISTS (
				SELECT 1 FROM geo_geofences
				WHERE tenant_id = $1 AND is_active = true AND fence_type = 'OPERATIONAL_ZONE'::public.geofence_type
			) AS has_zones,
			EXISTS (
				SELECT 1 FROM geo_geofences
				WHERE tenant_id = $1 AND is_active = true AND fence_type = 'OPERATIONAL_ZONE'::public.geofence_type
				  AND ST_Covers(area, ST_SetSRID(ST_MakePoint($3, $2), 4326)::geography)
			) AS inside_any
	`
	var hasZones, insideAny bool
	if err := tx.QueryRow(ctx, checkQuery, tenantID, req.Latitude, req.Longitude).Scan(&hasZones, &insideAny); err != nil {
		return nil, fmt.Errorf("check operational zones: %w", err)
	}
	if !hasZones || insideAny {
		return nil, nil
	}

	const insertAlert = `
		INSERT INTO geo_geofence_alerts (
			tenant_id, vehicle_id, booking_id, alert_type, message, "position"
		) VALUES (
			$1, $2, $3, 'EXIT_ZONE'::public.geofence_alert_type,
			'Kendaraan terdeteksi di luar zona operasional aktif',
			ST_SetSRID(ST_MakePoint($5, $4), 4326)::geography
		)
		RETURNING
			id, tenant_id, vehicle_id, booking_id, geofence_id, alert_type::text, message,
			ST_Y("position"::geometry), ST_X("position"::geometry),
			acknowledged_by, acknowledged_at, created_at
	`
	var a GeofenceAlert
	if err := tx.QueryRow(ctx, insertAlert, tenantID, req.VehicleID, req.BookingID, req.Latitude, req.Longitude).Scan(
		&a.ID, &a.TenantID, &a.VehicleID, &a.BookingID, &a.GeofenceID, &a.AlertType, &a.Message,
		&a.Latitude, &a.Longitude, &a.AcknowledgedBy, &a.AcknowledgedAt, &a.CreatedAt,
	); err != nil {
		return nil, fmt.Errorf("insert geofence alert: %w", err)
	}
	return &a, nil
}

// GetVehicleLocations returns latest telemetry point and filtered route history.
func (r *Repository) GetVehicleLocations(ctx context.Context, tx pgx.Tx, tenantID, vehicleID uuid.UUID, from, to *time.Time, limit int) (*TelemetryLocation, []TelemetryLocation, error) {
	const latestQuery = `
		SELECT
			id, tenant_id, vehicle_id, booking_id, source::text,
			ST_Y("position"::geometry), ST_X("position"::geometry),
			speed_kmh::double precision, heading::double precision, accuracy_m::double precision,
			ignition_on, odometer_km, recorded_at, received_at
		FROM geo_telemetry_locations
		WHERE tenant_id = $1 AND vehicle_id = $2
		ORDER BY recorded_at DESC
		LIMIT 1
	`
	var latest TelemetryLocation
	err := tx.QueryRow(ctx, latestQuery, tenantID, vehicleID).Scan(
		&latest.ID, &latest.TenantID, &latest.VehicleID, &latest.BookingID, &latest.Source,
		&latest.Latitude, &latest.Longitude,
		&latest.SpeedKMH, &latest.Heading, &latest.AccuracyM,
		&latest.IgnitionOn, &latest.OdometerKM, &latest.RecordedAt, &latest.ReceivedAt,
	)
	var latestPtr *TelemetryLocation
	if err == nil {
		latestPtr = &latest
	} else if !errors.Is(err, pgx.ErrNoRows) {
		return nil, nil, fmt.Errorf("get latest vehicle location: %w", err)
	}

	conditions := []string{"tenant_id = $1", "vehicle_id = $2"}
	args := []any{tenantID, vehicleID}
	idx := 3
	if from != nil {
		conditions = append(conditions, fmt.Sprintf("recorded_at >= $%d", idx))
		args = append(args, *from)
		idx++
	}
	if to != nil {
		conditions = append(conditions, fmt.Sprintf("recorded_at <= $%d", idx))
		args = append(args, *to)
		idx++
	}

	histQuery := fmt.Sprintf(`
		SELECT
			id, tenant_id, vehicle_id, booking_id, source::text,
			ST_Y("position"::geometry), ST_X("position"::geometry),
			speed_kmh::double precision, heading::double precision, accuracy_m::double precision,
			ignition_on, odometer_km, recorded_at, received_at
		FROM geo_telemetry_locations
		WHERE %s
		ORDER BY recorded_at DESC
		LIMIT $%d
	`, strings.Join(conditions, " AND "), idx)
	args = append(args, limit)

	rows, err := tx.Query(ctx, histQuery, args...)
	if err != nil {
		return nil, nil, fmt.Errorf("list telemetry history: %w", err)
	}
	defer rows.Close()

	history := make([]TelemetryLocation, 0)
	for rows.Next() {
		var t TelemetryLocation
		if err := rows.Scan(
			&t.ID, &t.TenantID, &t.VehicleID, &t.BookingID, &t.Source,
			&t.Latitude, &t.Longitude,
			&t.SpeedKMH, &t.Heading, &t.AccuracyM,
			&t.IgnitionOn, &t.OdometerKM, &t.RecordedAt, &t.ReceivedAt,
		); err != nil {
			return nil, nil, fmt.Errorf("scan telemetry row: %w", err)
		}
		history = append(history, t)
	}
	return latestPtr, history, rows.Err()
}

// ListAlerts returns paginated geofence alerts.
func (r *Repository) ListAlerts(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, filter ListAlertsFilter) ([]GeofenceAlert, int, error) {
	conditions := []string{"tenant_id = $1"}
	args := []any{tenantID}
	idx := 2

	if filter.VehicleID != nil {
		conditions = append(conditions, fmt.Sprintf("vehicle_id = $%d", idx))
		args = append(args, *filter.VehicleID)
		idx++
	}
	if filter.AlertType != "" {
		conditions = append(conditions, fmt.Sprintf("alert_type = $%d::public.geofence_alert_type", idx))
		args = append(args, filter.AlertType)
		idx++
	}
	if filter.Unacknowledged != nil {
		if *filter.Unacknowledged {
			conditions = append(conditions, "acknowledged_by IS NULL")
		} else {
			conditions = append(conditions, "acknowledged_by IS NOT NULL")
		}
	}

	whereClause := strings.Join(conditions, " AND ")
	var total int
	if err := tx.QueryRow(ctx, fmt.Sprintf(`SELECT COUNT(*) FROM geo_geofence_alerts WHERE %s`, whereClause), args...).Scan(&total); err != nil {
		return nil, 0, fmt.Errorf("count geofence alerts: %w", err)
	}

	offset := (filter.Page - 1) * filter.Limit
	query := fmt.Sprintf(`
		SELECT
			id, tenant_id, vehicle_id, booking_id, geofence_id, alert_type::text, message,
			ST_Y("position"::geometry), ST_X("position"::geometry),
			acknowledged_by, acknowledged_at, created_at
		FROM geo_geofence_alerts
		WHERE %s
		ORDER BY created_at DESC
		LIMIT $%d OFFSET $%d
	`, whereClause, idx, idx+1)
	queryArgs := append(append([]any{}, args...), filter.Limit, offset)

	rows, err := tx.Query(ctx, query, queryArgs...)
	if err != nil {
		return nil, 0, fmt.Errorf("list geofence alerts: %w", err)
	}
	defer rows.Close()

	alerts := make([]GeofenceAlert, 0)
	for rows.Next() {
		var a GeofenceAlert
		if err := rows.Scan(
			&a.ID, &a.TenantID, &a.VehicleID, &a.BookingID, &a.GeofenceID, &a.AlertType, &a.Message,
			&a.Latitude, &a.Longitude, &a.AcknowledgedBy, &a.AcknowledgedAt, &a.CreatedAt,
		); err != nil {
			return nil, 0, fmt.Errorf("scan geofence alert: %w", err)
		}
		alerts = append(alerts, a)
	}
	return alerts, total, rows.Err()
}

// AcknowledgeAlert marks a geofence alert as acknowledged by actorID.
func (r *Repository) AcknowledgeAlert(ctx context.Context, tx pgx.Tx, tenantID, alertID, actorID uuid.UUID) (*GeofenceAlert, error) {
	const q = `
		UPDATE geo_geofence_alerts
		SET acknowledged_by = $3,
		    acknowledged_at = NOW()
		WHERE tenant_id = $1 AND id = $2
		RETURNING
			id, tenant_id, vehicle_id, booking_id, geofence_id, alert_type::text, message,
			ST_Y("position"::geometry), ST_X("position"::geometry),
			acknowledged_by, acknowledged_at, created_at
	`
	var a GeofenceAlert
	err := tx.QueryRow(ctx, q, tenantID, alertID, actorID).Scan(
		&a.ID, &a.TenantID, &a.VehicleID, &a.BookingID, &a.GeofenceID, &a.AlertType, &a.Message,
		&a.Latitude, &a.Longitude, &a.AcknowledgedBy, &a.AcknowledgedAt, &a.CreatedAt,
	)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, fmt.Errorf("acknowledge geofence alert: %w", err)
	}
	return &a, nil
}
