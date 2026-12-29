package geo

import (
	"context"
	"database/sql"
	"encoding/json"
	"errors"
	"net/http"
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

// Service implements geofencing, telemetry ingestion, location history, and alerts.
type Service struct {
	pool *pgxpool.Pool
	repo *Repository
}

// NewService creates a new geo Service.
func NewService(pool *pgxpool.Pool, repo *Repository) *Service {
	return &Service{pool: pool, repo: repo}
}

func (s *Service) ListGeofences(ctx context.Context) ([]Geofence, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}

	var items []Geofence
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, err := s.repo.ListGeofences(ctx, tx, meta.TenantID)
		if err != nil {
			return err
		}
		items = rows
		return nil
	})
	if err != nil {
		return nil, err
	}
	return items, nil
}

func (s *Service) CreateGeofence(ctx context.Context, req CreateGeofenceRequest) (*Geofence, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi untuk menambah geofence")
	}

	req.Name = strings.TrimSpace(req.Name)
	req.FenceType = strings.ToUpper(strings.TrimSpace(req.FenceType))
	if req.Name == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "name geofence wajib diisi")
	}
	switch req.FenceType {
	case "POOL", "OPERATIONAL_ZONE", "WORKSHOP":
	default:
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_FENCE_TYPE", "fence_type harus POOL, OPERATIONAL_ZONE, atau WORKSHOP")
	}
	if len(req.Area) == 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_GEOFENCE_POLYGON", "area GeoJSON Polygon wajib diisi")
	}
	var geoHeader struct {
		Type string `json:"type"`
	}
	if err := json.Unmarshal(req.Area, &geoHeader); err != nil || !strings.EqualFold(geoHeader.Type, "Polygon") {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_GEOFENCE_POLYGON", "area harus berupa GeoJSON dengan type Polygon")
	}

	var created *Geofence
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		g, err := s.repo.CreateGeofence(ctx, tx, meta.TenantID, req.Name, req.FenceType, req.Area)
		if err != nil {
			var pgErr *pgconn.PgError
			if errors.As(err, &pgErr) && (pgErr.Code == "XX000" || pgErr.Code == "22023" || pgErr.Code == "22P02") {
				return pkg.WrapAppError(http.StatusBadRequest, "INVALID_GEOFENCE_POLYGON", "Format GeoJSON Polygon tidak valid untuk PostGIS", err)
			}
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "geo", "GEOFENCE_CREATED", "geo_geofences", g.ID.String(), nil, g, "")); err != nil {
			return err
		}
		created = g
		return nil
	})
	if err != nil {
		return nil, err
	}
	return created, nil
}

// GetTrackingConfig resolves the effective 3-layer GPS tracking config for a vehicle & driver mode.
func (s *Service) GetTrackingConfig(ctx context.Context, vehicleID *uuid.UUID, driverMode string) (*EffectiveTrackingConfig, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}

	var cfg EffectiveTrackingConfig
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		pol, err := LoadTrackingPolicy(ctx, tx, meta.TenantID)
		if err != nil {
			return err
		}
		ov := "DEFAULT"
		if vehicleID != nil && *vehicleID != uuid.Nil {
			ov = LoadVehicleTrackingOverride(ctx, tx, meta.TenantID, *vehicleID)
		}
		cfg = ResolveTrackingConfig(pol, ov, driverMode)
		return nil
	})
	if err != nil {
		return nil, err
	}
	return &cfg, nil
}

func (s *Service) IngestTelemetry(ctx context.Context, req TelemetryIngestRequest) (*TelemetryLocation, *GeofenceAlert, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if req.VehicleID == uuid.Nil {
		return nil, nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_VEHICLE_ID", "vehicle_id wajib diisi")
	}
	req.Source = strings.ToUpper(strings.TrimSpace(req.Source))
	if req.Source != "MOBILE_GPS" && req.Source != "HARDWARE_GPS" {
		return nil, nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_SOURCE", "source harus MOBILE_GPS atau HARDWARE_GPS")
	}
	if req.Latitude < -90 || req.Latitude > 90 || req.Longitude < -180 || req.Longitude > 180 {
		return nil, nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_COORDINATES", "latitude (-90..90) atau longitude (-180..180) tidak valid")
	}
	if req.RecordedAt.IsZero() {
		return nil, nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "recorded_at wajib diisi")
	}

	var (
		saved *TelemetryLocation
		alert *GeofenceAlert
	)
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		exists, err := s.repo.VehicleExists(ctx, tx, meta.TenantID, req.VehicleID)
		if err != nil {
			return err
		}
		if !exists {
			return pkg.NewAppError(http.StatusNotFound, "VEHICLE_NOT_FOUND", "Kendaraan tidak ditemukan")
		}

		loc, err := s.repo.InsertTelemetry(ctx, tx, meta.TenantID, req)
		if err != nil {
			var pgErr *pgconn.PgError
			if errors.As(err, &pgErr) && pgErr.Code == "23503" {
				return pkg.WrapAppError(http.StatusBadRequest, "INVALID_REFERENCE", "Referensi booking_id tidak valid", err)
			}
			return err
		}

		// Evaluasi kebijakan tracking 3 lapis sebelum membuat alert geofence/penalti
		pol, _ := LoadTrackingPolicy(ctx, tx, meta.TenantID)
		ov := LoadVehicleTrackingOverride(ctx, tx, meta.TenantID, req.VehicleID)
		driverMode := ""
		if req.BookingID != nil && *req.BookingID != uuid.Nil {
			var dm sql.NullString
			_ = tx.QueryRow(ctx, `SELECT driver_mode::text FROM bkg_bookings WHERE tenant_id = $1 AND id = $2`, meta.TenantID, *req.BookingID).Scan(&dm)
			if dm.Valid {
				driverMode = dm.String
			}
		}
		eff := ResolveTrackingConfig(pol, ov, driverMode)

		var a *GeofenceAlert
		if eff.TrackingActive && eff.WatchdogMode == "STRICT_ALERT" {
			a, err = s.repo.CheckOperationalZoneAlert(ctx, tx, meta.TenantID, req)
			if err != nil {
				return err
			}
		}
		s.updateTripTelemetryMetrics(ctx, tx, meta.TenantID, req.BookingID, req.DriverAssignmentID, req.SpeedKMH, req.BatteryLevel, req.IsCharging, req.IsMockLocation, req.RecordedAt)
		saved = loc
		alert = a
		return nil
	})
	if err != nil {
		return nil, nil, err
	}
	return saved, alert, nil
}

// IngestTelemetryBatch persists up to 100 buffered GPS points (resolving vehicle_id from booking_id when omitted).
func (s *Service) IngestTelemetryBatch(ctx context.Context, points []TelemetryBatchPoint) (int, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return 0, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if len(points) == 0 {
		return 0, nil
	}
	if len(points) > 100 {
		return 0, pkg.NewAppError(http.StatusBadRequest, "BATCH_TOO_LARGE", "Maksimal 100 titik GPS per batch ingest")
	}

	ingested := 0
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		vehicleCache := make(map[uuid.UUID]uuid.UUID)
		for _, pt := range points {
			evType := strings.ToUpper(strings.TrimSpace(pt.EventType))
			if evType != "" && evType != "PING" {
				// Event non-koordinat (GPS_DISABLED / PERMISSION_REVOKED) tanpa koordinat valid tidak perlu gagal batch.
				if pt.Latitude == 0 && pt.Longitude == 0 {
					ingested++
					continue
				}
			}
			if pt.Latitude < -90 || pt.Latitude > 90 || pt.Longitude < -180 || pt.Longitude > 180 {
				continue
			}

			var vehicleID uuid.UUID
			if pt.VehicleID != nil && *pt.VehicleID != uuid.Nil {
				vehicleID = *pt.VehicleID
			} else if pt.BookingID != nil && *pt.BookingID != uuid.Nil {
				if cached, found := vehicleCache[*pt.BookingID]; found {
					vehicleID = cached
				} else {
					var resolved uuid.UUID
					qErr := tx.QueryRow(ctx, `
						SELECT vehicle_id
						FROM bkg_bookings
						WHERE tenant_id = $1 AND id = $2
					`, meta.TenantID, *pt.BookingID).Scan(&resolved)
					if qErr != nil {
						continue
					}
					vehicleCache[*pt.BookingID] = resolved
					vehicleID = resolved
				}
			} else {
				continue
			}

			recAt := pt.RecordedAt
			if recAt.IsZero() {
				recAt = time.Now().UTC()
			}
			src := strings.ToUpper(strings.TrimSpace(pt.Source))
			if src != "MOBILE_GPS" && src != "HARDWARE_GPS" {
				src = "MOBILE_GPS"
			}

			single := TelemetryIngestRequest{
				VehicleID:          vehicleID,
				BookingID:          pt.BookingID,
				DriverAssignmentID: pt.DriverAssignmentID,
				Source:             src,
				Latitude:           pt.Latitude,
				Longitude:          pt.Longitude,
				SpeedKMH:           pt.SpeedKMH,
				Heading:            pt.Heading,
				AccuracyM:          pt.AccuracyM,
				BatteryLevel:       pt.BatteryLevel,
				IsCharging:         pt.IsCharging,
				IsMockLocation:     pt.IsMockLocation,
				RecordedAt:         recAt,
			}
			if _, err := s.repo.InsertTelemetry(ctx, tx, meta.TenantID, single); err != nil {
				return err
			}
			s.updateTripTelemetryMetrics(ctx, tx, meta.TenantID, pt.BookingID, pt.DriverAssignmentID, pt.SpeedKMH, pt.BatteryLevel, pt.IsCharging, pt.IsMockLocation, recAt)
			ingested++
		}
		return nil
	})
	if err != nil {
		return 0, err
	}
	return ingested, nil
}

func (s *Service) GetVehicleLocation(ctx context.Context, vehicleID uuid.UUID, from, to *time.Time, limit int) (*VehicleLocationResponse, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if limit <= 0 {
		limit = 100
	} else if limit > 500 {
		limit = 500
	}

	var resp *VehicleLocationResponse
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		exists, err := s.repo.VehicleExists(ctx, tx, meta.TenantID, vehicleID)
		if err != nil {
			return err
		}
		if !exists {
			return pkg.NewAppError(http.StatusNotFound, "VEHICLE_NOT_FOUND", "Kendaraan tidak ditemukan")
		}

		latest, history, err := s.repo.GetVehicleLocations(ctx, tx, meta.TenantID, vehicleID, from, to, limit)
		if err != nil {
			return err
		}
		resp = &VehicleLocationResponse{
			VehicleID: vehicleID,
			Latest:    latest,
			History:   history,
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return resp, nil
}

func (s *Service) ListAlerts(ctx context.Context, filter ListAlertsFilter) ([]GeofenceAlert, pkg.ApiMeta, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.ApiMeta{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if filter.AlertType != "" {
		filter.AlertType = strings.ToUpper(strings.TrimSpace(filter.AlertType))
		switch filter.AlertType {
		case "EXIT_ZONE", "AFTER_HOURS", "OVERDUE":
		default:
			return nil, pkg.ApiMeta{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_ALERT_TYPE", "alert_type harus EXIT_ZONE, AFTER_HOURS, atau OVERDUE")
		}
	}
	if filter.Page <= 0 {
		filter.Page = 1
	}
	if filter.Limit <= 0 {
		filter.Limit = 20
	} else if filter.Limit > 200 {
		filter.Limit = 200
	}

	var (
		items []GeofenceAlert
		total int
	)
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, count, err := s.repo.ListAlerts(ctx, tx, meta.TenantID, filter)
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
	return items, pkg.ApiMeta{Page: filter.Page, Limit: filter.Limit, Total: total}, nil
}

// AcknowledgeAlert marks a geofence alert as acknowledged and logs an immutable audit entry.
func (s *Service) AcknowledgeAlert(ctx context.Context, alertID uuid.UUID) (*GeofenceAlert, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Autentikasi pengguna wajib")
	}

	var updated *GeofenceAlert
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		a, err := s.repo.AcknowledgeAlert(ctx, tx, meta.TenantID, alertID, *meta.UserID)
		if err != nil {
			return err
		}
		if a == nil {
			return pkg.NewAppError(http.StatusNotFound, "ALERT_NOT_FOUND", "Alert geofence tidak ditemukan")
		}
		_ = aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "geo", "GEOFENCE_ALERT_ACKNOWLEDGED", "geo_geofence_alerts", a.ID.String(), nil, a, "Alert dikonfirmasi"))
		updated = a
		return nil
	})
	if err != nil {
		return nil, err
	}
	return updated, nil
}

func (s *Service) updateTripTelemetryMetrics(
	ctx context.Context,
	tx pgx.Tx,
	tenantID uuid.UUID,
	bookingID *uuid.UUID,
	assignmentID *uuid.UUID,
	speedKMH *float64,
	batteryPct *int,
	isCharging *bool,
	isMock *bool,
	recordedAt time.Time,
) {
	if recordedAt.IsZero() {
		recordedAt = time.Now().UTC()
	}

	if bookingID != nil && *bookingID != uuid.Nil {
		var (
			prevPointAt   sql.NullTime
			prevBat       sql.NullInt32
			prevChg       sql.NullBool
			prevMove      int
			prevStandby   int
			prevLoss      bool
			tripStartTime sql.NullTime
		)
		if qErr := tx.QueryRow(ctx, `
			SELECT w.last_telemetry_point_at, w.last_device_battery_pct, w.last_device_is_charging,
			       COALESCE(w.moving_duration_sec, 0), COALESCE(w.standby_duration_sec, 0),
			       COALESCE(w.battery_loss_detected, FALSE),
			       COALESCE(w.gate_checkout_at, w.pre_checkout_completed_at, b.start_time)
			FROM bkg_bookings b
			LEFT JOIN bkg_sop_workflows w ON w.booking_id = b.id AND w.tenant_id = b.tenant_id
			WHERE b.tenant_id = $1 AND b.id = $2
		`, tenantID, *bookingID).Scan(&prevPointAt, &prevBat, &prevChg, &prevMove, &prevStandby, &prevLoss, &tripStartTime); qErr == nil {
			var pAt *time.Time
			if prevPointAt.Valid {
				t := prevPointAt.Time
				pAt = &t
			}
			var pBat *int
			if prevBat.Valid {
				v := int(prevBat.Int32)
				pBat = &v
			}
			var pChg *bool
			if prevChg.Valid {
				b := prevChg.Bool
				pChg = &b
			}
			start := recordedAt
			if tripStartTime.Valid {
				start = tripStartTime.Time
			}
			step := pkg.ComputeTelemetryStep(pkg.TelemetryStepInput{
				TripStartAt:     start,
				PrevPointAt:     pAt,
				PrevBatteryPct:  pBat,
				PrevIsCharging:  pChg,
				PrevMovingSec:   prevMove,
				PrevStandbySec:  prevStandby,
				PrevBatteryLoss: prevLoss,
				RecordedAt:      recordedAt,
				SpeedKMH:        speedKMH,
				NewBatteryPct:   batteryPct,
				NewIsCharging:   isCharging,
			})
			_, _ = tx.Exec(ctx, `
				UPDATE bkg_sop_workflows
				SET moving_duration_sec = $3,
				    standby_duration_sec = $4,
				    telemetry_coverage_pct = $5,
				    last_device_battery_pct = $6,
				    last_device_is_charging = $7,
				    battery_loss_detected = $8,
				    last_telemetry_point_at = $9,
				    last_telemetry_at = NOW(),
				    updated_at = NOW()
				WHERE tenant_id = $1 AND booking_id = $2
			`, tenantID, *bookingID, step.MovingDurationSec, step.StandbyDurationSec, step.TelemetryCoveragePct,
				step.LastBatteryPct, step.LastIsCharging, step.BatteryLossDetected, step.LastPointAt)
			if isMock != nil && *isMock {
				_ = aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "geo", "MOCK_LOCATION_DETECTED", "bkg_bookings", bookingID.String(), nil, map[string]any{
					"speed_kmh":     speedKMH,
					"battery_level": batteryPct,
					"recorded_at":   recordedAt,
				}, "Deteksi indikasi fake/mock GPS dari perangkat supir"))
			}
		}
	}

	if assignmentID != nil && *assignmentID != uuid.Nil {
		var (
			prevPointAt   sql.NullTime
			prevBat       sql.NullInt32
			prevChg       sql.NullBool
			prevMove      int
			prevStandby   int
			prevLoss      bool
			tripStartTime sql.NullTime
		)
		if qErr := tx.QueryRow(ctx, `
			SELECT last_telemetry_point_at, last_device_battery_pct, last_device_is_charging,
			       COALESCE(moving_duration_sec, 0), COALESCE(standby_duration_sec, 0),
			       COALESCE(battery_loss_detected, FALSE),
			       COALESCE(gate_checkout_at, actual_started_at, start_time)
			FROM bkg_driver_assignments
			WHERE tenant_id = $1 AND id = $2
		`, tenantID, *assignmentID).Scan(&prevPointAt, &prevBat, &prevChg, &prevMove, &prevStandby, &prevLoss, &tripStartTime); qErr == nil {
			var pAt *time.Time
			if prevPointAt.Valid {
				t := prevPointAt.Time
				pAt = &t
			}
			var pBat *int
			if prevBat.Valid {
				v := int(prevBat.Int32)
				pBat = &v
			}
			var pChg *bool
			if prevChg.Valid {
				b := prevChg.Bool
				pChg = &b
			}
			start := recordedAt
			if tripStartTime.Valid {
				start = tripStartTime.Time
			}
			step := pkg.ComputeTelemetryStep(pkg.TelemetryStepInput{
				TripStartAt:     start,
				PrevPointAt:     pAt,
				PrevBatteryPct:  pBat,
				PrevIsCharging:  pChg,
				PrevMovingSec:   prevMove,
				PrevStandbySec:  prevStandby,
				PrevBatteryLoss: prevLoss,
				RecordedAt:      recordedAt,
				SpeedKMH:        speedKMH,
				NewBatteryPct:   batteryPct,
				NewIsCharging:   isCharging,
			})
			_, _ = tx.Exec(ctx, `
				UPDATE bkg_driver_assignments
				SET moving_duration_sec = $3,
				    standby_duration_sec = $4,
				    telemetry_coverage_pct = $5,
				    last_device_battery_pct = $6,
				    last_device_is_charging = $7,
				    battery_loss_detected = $8,
				    last_telemetry_point_at = $9,
				    updated_at = NOW()
				WHERE tenant_id = $1 AND id = $2
			`, tenantID, *assignmentID, step.MovingDurationSec, step.StandbyDurationSec, step.TelemetryCoveragePct,
				step.LastBatteryPct, step.LastIsCharging, step.BatteryLossDetected, step.LastPointAt)
			if isMock != nil && *isMock {
				_ = aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "geo", "MOCK_LOCATION_DETECTED", "bkg_driver_assignments", assignmentID.String(), nil, map[string]any{
					"speed_kmh":     speedKMH,
					"battery_level": batteryPct,
					"recorded_at":   recordedAt,
				}, "Deteksi indikasi fake/mock GPS dari perangkat supir"))
			}
		}
	}
}
