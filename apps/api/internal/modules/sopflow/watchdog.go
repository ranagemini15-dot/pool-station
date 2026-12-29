package sopflow

import (
	"context"
	"fmt"
	"log"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"pool-station/api/internal/modules/geo"
)

// StartWatchdogWorkers runs GPS 10-minute silence & 30-minute key-return watchdogs every 60s.
func (h *Handler) StartWatchdogWorkers(ctx context.Context) {
	ticker := time.NewTicker(60 * time.Second)
	defer ticker.Stop()

	log.Println("[sopflow] Watchdog workers started (GPS 10m silence & Key return 30m overdue)")

	for {
		select {
		case <-ctx.Done():
			log.Println("[sopflow] Watchdog workers stopped")
			return
		case <-ticker.C:
			h.runWatchdogCycle(ctx)
		}
	}
}

type watchdogNotification struct {
	kind         string
	tenantID     uuid.UUID
	bookingCode  string
	subjectPhone string
	subjectName  string
	plateNumber  string
	minutes      int
}

func (h *Handler) runWatchdogCycle(ctx context.Context) {
	rows, err := h.pool.Query(ctx, `SELECT id FROM sys_tenants WHERE is_active = TRUE`)
	if err != nil {
		return
	}
	tenantIDs := make([]uuid.UUID, 0)
	for rows.Next() {
		var id uuid.UUID
		if err := rows.Scan(&id); err == nil {
			tenantIDs = append(tenantIDs, id)
		}
	}
	rows.Close()

	for _, tid := range tenantIDs {
		pending := make([]watchdogNotification, 0)
		_ = h.withTenantTx(ctx, tid, func(tx pgx.Tx) error {
			pol, err := loadSOPPolicy(ctx, tx, tid)
			if err != nil {
				return err
			}
			pending = append(pending, h.checkGPSSilenceTenant(ctx, tx, tid, pol.GPSSilenceAlertMinutes)...)
			pending = append(pending, h.checkKeyReturnOverdueTenant(ctx, tx, tid, pol.KeyReturnTimeoutMinutes)...)
			return nil
		})
		if h.notifier != nil && len(pending) > 0 {
			for _, n := range pending {
				go func(ev watchdogNotification) {
					nctx, cancel := context.WithTimeout(context.Background(), 15*time.Second)
					defer cancel()
					if ev.kind == "GPS" {
						h.notifier.NotifyGPSWatchdogAlert(nctx, ev.tenantID, ev.bookingCode, ev.subjectPhone, ev.subjectName, ev.plateNumber, ev.minutes)
					} else {
						h.notifier.NotifyKeyOverdueAlert(nctx, ev.tenantID, ev.bookingCode, ev.subjectPhone, ev.subjectName, ev.plateNumber, ev.minutes)
					}
				}(n)
			}
		}
	}
}

func (h *Handler) checkGPSSilenceTenant(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, silenceMin int) []watchdogNotification {
	if silenceMin <= 0 {
		silenceMin = 10
	}

	trackingPol, _ := geo.LoadTrackingPolicy(ctx, tx, tenantID)
	if !trackingPol.LiveTrackingEnabled || trackingPol.GPSWatchdogMode == "OFF" {
		return nil
	}

	rows, err := tx.Query(ctx, `
SELECT w.booking_id, b.booking_code, b.vehicle_id, b.requester_id, d.user_id,
       COALESCE(v.plate_number, ''), COALESCE(v.tracking_override, 'DEFAULT'),
       COALESCE(b.driver_mode::text, 'INTERNAL_DRIVER'),
       COALESCE(u.full_name, ''), COALESCE(u.phone, ''),
       EXTRACT(EPOCH FROM (NOW() - COALESCE(w.last_telemetry_at, w.gate_checkout_at, w.updated_at))) / 60.0 AS silent_mins
FROM bkg_sop_workflows w
JOIN bkg_bookings b ON b.id = w.booking_id AND b.tenant_id = w.tenant_id
LEFT JOIN flt_vehicles v ON v.id = b.vehicle_id AND v.tenant_id = b.tenant_id
LEFT JOIN emp_driver d ON d.id = b.internal_driver_id AND d.tenant_id = b.tenant_id
LEFT JOIN emp_user u ON u.id = COALESCE(d.user_id, b.requester_id) AND u.tenant_id = b.tenant_id
WHERE w.tenant_id = $1
  AND w.sop_stage = 'CHECKED_OUT_ON_TRIP'
  AND w.requires_gps_tracking = TRUE
  AND b.status = 'CHECKED_OUT'
  AND NOW() - COALESCE(w.last_telemetry_at, w.gate_checkout_at, w.updated_at) >= make_interval(mins => $2)
  AND (w.gps_alert_last_sent_at IS NULL OR w.gps_alert_last_sent_at <= NOW() - INTERVAL '30 minutes')
`, tenantID, silenceMin)
	if err != nil {
		return nil
	}

	type alertTarget struct {
		bookingID    uuid.UUID
		bookingCode  string
		vehicleID    uuid.UUID
		subjectUID   uuid.UUID
		plateNumber  string
		subjectName  string
		subjectPhone string
		silentMins   int
		watchdogMode string
	}
	targets := make([]alertTarget, 0)
	for rows.Next() {
		var bkgID, vehID, reqID uuid.UUID
		var drvUID uuid.NullUUID
		var bkgCode, plate, vehOverride, driverMode, name, phone string
		var mins float64
		if err := rows.Scan(&bkgID, &bkgCode, &vehID, &reqID, &drvUID, &plate, &vehOverride, &driverMode, &name, &phone, &mins); err == nil {
			eff := geo.ResolveTrackingConfig(trackingPol, vehOverride, driverMode)
			if !eff.TrackingActive || eff.WatchdogMode == "OFF" {
				continue
			}
			subj := reqID
			if drvUID.Valid {
				subj = drvUID.UUID
			}
			targets = append(targets, alertTarget{
				bookingID:    bkgID,
				bookingCode:  bkgCode,
				vehicleID:    vehID,
				subjectUID:   subj,
				plateNumber:  plate,
				subjectName:  name,
				subjectPhone: phone,
				silentMins:   int(mins),
				watchdogMode: eff.WatchdogMode,
			})
		}
	}
	rows.Close()

	notifications := make([]watchdogNotification, 0, len(targets))
	for _, t := range targets {
		if t.watchdogMode == "SHADOW_LOG_ONLY" {
			// Mode uji coba: catat observasi audit log saja TANPA penalti skor kepatuhan / notifikasi.
			_, _ = tx.Exec(ctx, `
UPDATE bkg_sop_workflows
SET gps_alert_last_sent_at = NOW(),
    updated_at = NOW()
WHERE tenant_id = $1 AND booking_id = $2
`, tenantID, t.bookingID)

			writeAuditLog(ctx, tx, tenantID, "SYSTEM", nil, "SYSTEM", "GEOFENCE", "GPS_WATCHDOG_SHADOW_LOG", "bkg_bookings", t.bookingID.String(), map[string]any{
				"booking_code":    t.bookingCode,
				"subject_user_id": t.subjectUID,
				"silence_minutes": t.silentMins,
				"watchdog_mode":   "SHADOW_LOG_ONLY",
			}, fmt.Sprintf("[SHADOW] Sinyal GPS tidak terdeteksi selama %d menit (tanpa penalti)", t.silentMins), "API")
			continue
		}

		_, _ = tx.Exec(ctx, `
INSERT INTO aud_user_compliance_logs (
tenant_id, user_id, booking_id, vehicle_id,
violation_type, severity, silence_minutes, audit_status
) VALUES ($1, $2, $3, $4, 'GPS_SIGNAL_LOST_10M', 'HIGH', $5, 'OPEN')
`, tenantID, t.subjectUID, t.bookingID, t.vehicleID, t.silentMins)

		_, _ = tx.Exec(ctx, `
UPDATE bkg_sop_workflows
SET gps_offline_incidents_count = gps_offline_incidents_count + 1,
    gps_alert_last_sent_at = NOW(),
    updated_at = NOW()
WHERE tenant_id = $1 AND booking_id = $2
`, tenantID, t.bookingID)

		writeAuditLog(ctx, tx, tenantID, "SYSTEM", nil, "SYSTEM", "GEOFENCE", "GPS_WATCHDOG_ALERT_10M", "bkg_bookings", t.bookingID.String(), map[string]any{
			"booking_code":    t.bookingCode,
			"subject_user_id": t.subjectUID,
			"silence_minutes": t.silentMins,
			"watchdog_mode":   "STRICT_ALERT",
		}, fmt.Sprintf("Sinyal GPS tidak terdeteksi selama %d menit saat perjalanan aktif", t.silentMins), "API")

		notifications = append(notifications, watchdogNotification{
			kind:         "GPS",
			tenantID:     tenantID,
			bookingCode:  t.bookingCode,
			subjectPhone: t.subjectPhone,
			subjectName:  t.subjectName,
			plateNumber:  t.plateNumber,
			minutes:      t.silentMins,
		})
	}
	return notifications
}

func (h *Handler) checkKeyReturnOverdueTenant(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, timeoutMin int) []watchdogNotification {
	if timeoutMin <= 0 {
		timeoutMin = 30
	}

	rows, err := tx.Query(ctx, `
SELECT w.booking_id, b.booking_code, b.vehicle_id, b.requester_id, d.user_id,
       COALESCE(v.plate_number, ''), COALESCE(u.full_name, ''), COALESCE(u.phone, ''),
       EXTRACT(EPOCH FROM (NOW() - w.gate_returned_at)) / 60.0 AS overdue_mins
FROM bkg_sop_workflows w
JOIN bkg_bookings b ON b.id = w.booking_id AND b.tenant_id = w.tenant_id
LEFT JOIN flt_vehicles v ON v.id = b.vehicle_id AND v.tenant_id = b.tenant_id
LEFT JOIN emp_driver d ON d.id = b.internal_driver_id AND d.tenant_id = b.tenant_id
LEFT JOIN emp_user u ON u.id = COALESCE(d.user_id, b.requester_id) AND u.tenant_id = b.tenant_id
WHERE w.tenant_id = $1
  AND w.sop_stage IN ('RETURNED_AT_GATE', 'POSTCHECK_DONE_AWAITING_KEY')
  AND w.gate_returned_at IS NOT NULL
  AND w.keys_returned_at IS NULL
  AND NOW() - w.gate_returned_at >= make_interval(mins => $2)
  AND (w.key_timeout_alert_sent_at IS NULL OR w.key_timeout_alert_sent_at <= NOW() - INTERVAL '30 minutes')
`, tenantID, timeoutMin)
	if err != nil {
		return nil
	}

	type keyTarget struct {
		bookingID    uuid.UUID
		bookingCode  string
		vehicleID    uuid.UUID
		subjectUID   uuid.UUID
		plateNumber  string
		subjectName  string
		subjectPhone string
		overdueMins  int
	}
	targets := make([]keyTarget, 0)
	for rows.Next() {
		var bkgID, vehID, reqID uuid.UUID
		var drvUID uuid.NullUUID
		var bkgCode, plate, name, phone string
		var mins float64
		if err := rows.Scan(&bkgID, &bkgCode, &vehID, &reqID, &drvUID, &plate, &name, &phone, &mins); err == nil {
			subj := reqID
			if drvUID.Valid {
				subj = drvUID.UUID
			}
			targets = append(targets, keyTarget{
				bookingID:    bkgID,
				bookingCode:  bkgCode,
				vehicleID:    vehID,
				subjectUID:   subj,
				plateNumber:  plate,
				subjectName:  name,
				subjectPhone: phone,
				overdueMins:  int(mins),
			})
		}
	}
	rows.Close()

	notifications := make([]watchdogNotification, 0, len(targets))
	for _, t := range targets {
		_, _ = tx.Exec(ctx, `
INSERT INTO aud_user_compliance_logs (
tenant_id, user_id, booking_id, vehicle_id,
violation_type, severity, silence_minutes, audit_status
) VALUES ($1, $2, $3, $4, 'KEY_RETURN_OVERDUE', 'MEDIUM', $5, 'OPEN')
`, tenantID, t.subjectUID, t.bookingID, t.vehicleID, t.overdueMins)

		_, _ = tx.Exec(ctx, `
UPDATE bkg_sop_workflows
SET key_timeout_alert_sent_at = NOW(), updated_at = NOW()
WHERE tenant_id = $1 AND booking_id = $2
`, tenantID, t.bookingID)

		writeAuditLog(ctx, tx, tenantID, "SYSTEM", nil, "SYSTEM", "BOOKING", "KEY_RETURN_OVERDUE_ALERT", "bkg_bookings", t.bookingID.String(), map[string]any{
			"booking_code":    t.bookingCode,
			"subject_user_id": t.subjectUID,
			"overdue_minutes": t.overdueMins,
		}, fmt.Sprintf("Kunci/STNK/E-Toll belum diserahkan ke Pos Security setelah %d menit masuk gerbang", t.overdueMins), "API")

		notifications = append(notifications, watchdogNotification{
			kind:         "KEY",
			tenantID:     tenantID,
			bookingCode:  t.bookingCode,
			subjectPhone: t.subjectPhone,
			subjectName:  t.subjectName,
			plateNumber:  t.plateNumber,
			minutes:      t.overdueMins,
		})
	}
	return notifications
}
