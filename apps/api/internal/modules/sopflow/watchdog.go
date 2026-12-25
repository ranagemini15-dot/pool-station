package sopflow

import (
	"context"
	"fmt"
	"log"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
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
		_ = h.withTenantTx(ctx, tid, func(tx pgx.Tx) error {
			pol, err := loadSOPPolicy(ctx, tx, tid)
			if err != nil {
				return err
			}
			h.checkGPSSilenceTenant(ctx, tx, tid, pol.GPSSilenceAlertMinutes)
			h.checkKeyReturnOverdueTenant(ctx, tx, tid, pol.KeyReturnTimeoutMinutes)
			return nil
		})
	}
}

func (h *Handler) checkGPSSilenceTenant(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, silenceMin int) {
	if silenceMin <= 0 {
		silenceMin = 10
	}

	rows, err := tx.Query(ctx, `
SELECT w.booking_id, b.booking_code, b.vehicle_id, b.requester_id, d.user_id,
       EXTRACT(EPOCH FROM (NOW() - COALESCE(w.last_telemetry_at, w.gate_checkout_at, w.updated_at))) / 60.0 AS silent_mins
FROM bkg_sop_workflows w
JOIN bkg_bookings b ON b.id = w.booking_id AND b.tenant_id = w.tenant_id
LEFT JOIN emp_driver d ON d.id = b.internal_driver_id AND d.tenant_id = b.tenant_id
WHERE w.tenant_id = $1
  AND w.sop_stage = 'CHECKED_OUT_ON_TRIP'
  AND w.requires_gps_tracking = TRUE
  AND b.status = 'CHECKED_OUT'
  AND NOW() - COALESCE(w.last_telemetry_at, w.gate_checkout_at, w.updated_at) >= make_interval(mins => $2)
  AND (w.gps_alert_last_sent_at IS NULL OR w.gps_alert_last_sent_at <= NOW() - INTERVAL '30 minutes')
`, tenantID, silenceMin)
	if err != nil {
		return
	}

	type alertTarget struct {
		bookingID   uuid.UUID
		bookingCode string
		vehicleID   uuid.UUID
		subjectUID  uuid.UUID
		silentMins  int
	}
	targets := make([]alertTarget, 0)
	for rows.Next() {
		var bkgID, vehID, reqID uuid.UUID
		var drvUID uuid.NullUUID
		var bkgCode string
		var mins float64
		if err := rows.Scan(&bkgID, &bkgCode, &vehID, &reqID, &drvUID, &mins); err == nil {
			subj := reqID
			if drvUID.Valid {
				subj = drvUID.UUID
			}
			targets = append(targets, alertTarget{
				bookingID:   bkgID,
				bookingCode: bkgCode,
				vehicleID:   vehID,
				subjectUID:  subj,
				silentMins:  int(mins),
			})
		}
	}
	rows.Close()

	for _, t := range targets {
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
		}, fmt.Sprintf("Sinyal GPS tidak terdeteksi selama %d menit saat perjalanan aktif", t.silentMins), "API")
	}
}

func (h *Handler) checkKeyReturnOverdueTenant(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, timeoutMin int) {
	if timeoutMin <= 0 {
		timeoutMin = 30
	}

	rows, err := tx.Query(ctx, `
SELECT w.booking_id, b.booking_code, b.vehicle_id, b.requester_id, d.user_id,
       EXTRACT(EPOCH FROM (NOW() - w.gate_returned_at)) / 60.0 AS overdue_mins
FROM bkg_sop_workflows w
JOIN bkg_bookings b ON b.id = w.booking_id AND b.tenant_id = w.tenant_id
LEFT JOIN emp_driver d ON d.id = b.internal_driver_id AND d.tenant_id = b.tenant_id
WHERE w.tenant_id = $1
  AND w.sop_stage IN ('RETURNED_AT_GATE', 'POSTCHECK_DONE_AWAITING_KEY')
  AND w.gate_returned_at IS NOT NULL
  AND w.keys_returned_at IS NULL
  AND NOW() - w.gate_returned_at >= make_interval(mins => $2)
  AND (w.key_timeout_alert_sent_at IS NULL OR w.key_timeout_alert_sent_at <= NOW() - INTERVAL '30 minutes')
`, tenantID, timeoutMin)
	if err != nil {
		return
	}

	type keyTarget struct {
		bookingID   uuid.UUID
		bookingCode string
		vehicleID   uuid.UUID
		subjectUID  uuid.UUID
		overdueMins int
	}
	targets := make([]keyTarget, 0)
	for rows.Next() {
		var bkgID, vehID, reqID uuid.UUID
		var drvUID uuid.NullUUID
		var bkgCode string
		var mins float64
		if err := rows.Scan(&bkgID, &bkgCode, &vehID, &reqID, &drvUID, &mins); err == nil {
			subj := reqID
			if drvUID.Valid {
				subj = drvUID.UUID
			}
			targets = append(targets, keyTarget{
				bookingID:   bkgID,
				bookingCode: bkgCode,
				vehicleID:   vehID,
				subjectUID:  subj,
				overdueMins: int(mins),
			})
		}
	}
	rows.Close()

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
	}
}
