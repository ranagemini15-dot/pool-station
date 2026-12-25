package opsworker

import (
	"context"
	"fmt"
	"log"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"pool-station/api/internal/modules/aud"
	"pool-station/api/internal/pkg"
)

const defaultPollInterval = 5 * time.Minute

// EventDispatcher publishes outbound webhook events.
type EventDispatcher interface {
	DispatchEvent(ctx context.Context, tenantID uuid.UUID, eventName string, payload map[string]any)
}

// HRISSyncRunner triggers due scheduled HRIS Bridge pull syncs.
type HRISSyncRunner interface {
	RunDueHRISSyncs(ctx context.Context)
}

// Scheduler runs Fase A background automation jobs safely per tenant under RLS:
// 1. No-Show Auto-Release (APPROVED -> AUTO_RELEASED)
// 2. Approval SLA Breach Monitor (PENDING -> APPROVAL_SLA_BREACHED audit + webhook)
// 3. UU PDP PII Auto-Purge (clears expired external driver KTP/SIM/phone/license)
// 4. Telemetry Retention Cleanup (bounded batch delete)
// 5. Scheduled HRIS Bridge Pull Syncs
type Scheduler struct {
	pool       *pgxpool.Pool
	dispatcher EventDispatcher
	hrisRunner HRISSyncRunner
	interval   time.Duration
}

// NewScheduler constructs a Fase A operations Scheduler.
func NewScheduler(pool *pgxpool.Pool, dispatcher EventDispatcher, hrisRunner HRISSyncRunner) *Scheduler {
	return &Scheduler{
		pool:       pool,
		dispatcher: dispatcher,
		hrisRunner: hrisRunner,
		interval:   defaultPollInterval,
	}
}

// Start runs the scheduler loop until ctx is cancelled.
func (s *Scheduler) Start(ctx context.Context) {
	log.Printf("[opsworker] Fase A scheduler started (interval=%s)", s.interval)
	ticker := time.NewTicker(s.interval)
	defer ticker.Stop()

	// Brief initial delay so HTTP server boots cleanly first.
	initTimer := time.NewTimer(15 * time.Second)
	select {
	case <-ctx.Done():
		initTimer.Stop()
		return
	case <-initTimer.C:
		s.runCycle(ctx)
	}

	for {
		select {
		case <-ctx.Done():
			log.Println("[opsworker] Fase A scheduler stopped")
			return
		case <-ticker.C:
			s.runCycle(ctx)
		}
	}
}

func (s *Scheduler) runCycle(ctx context.Context) {
	defer func() {
		if r := recover(); r != nil {
			log.Printf("[opsworker] panic recovered: %v", r)
		}
	}()

	tenantIDs, err := s.listActiveTenants(ctx)
	if err != nil {
		log.Printf("[opsworker] list tenants error: %v", err)
		return
	}

	for _, tid := range tenantIDs {
		if ctx.Err() != nil {
			return
		}
		if err := s.processTenant(ctx, tid); err != nil {
			log.Printf("[opsworker] tenant %s error: %v", tid, err)
		}
	}

	if s.hrisRunner != nil && ctx.Err() == nil {
		s.hrisRunner.RunDueHRISSyncs(ctx)
	}
}

func (s *Scheduler) listActiveTenants(ctx context.Context) ([]uuid.UUID, error) {
	rows, err := s.pool.Query(ctx, `SELECT id FROM sys_tenants WHERE is_active = TRUE`)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	out := make([]uuid.UUID, 0)
	for rows.Next() {
		var id uuid.UUID
		if err := rows.Scan(&id); err == nil {
			out = append(out, id)
		}
	}
	return out, rows.Err()
}

type tenantPolicyRow struct {
	noShowEnabled          bool
	noShowMinutes          int
	piiPurgeEnabled        bool
	telemetryRetentionDays int
}

type emittedEvent struct {
	tenantID uuid.UUID
	name     string
	payload  map[string]any
}

func (s *Scheduler) processTenant(ctx context.Context, tenantID uuid.UUID) error {
	var events []emittedEvent
	err := pkg.WithTenantTx(ctx, s.pool, tenantID, func(tx pgx.Tx) error {
		pol := loadTenantPolicy(ctx, tx, tenantID)

		if pol.noShowEnabled && pol.noShowMinutes > 0 {
			ev, err := s.processNoShowAutoRelease(ctx, tx, tenantID, pol.noShowMinutes)
			if err != nil {
				log.Printf("[opsworker] no-show error tenant=%s: %v", tenantID, err)
			} else {
				events = append(events, ev...)
			}
		}

		if ev, err := s.processApprovalSLABreaches(ctx, tx, tenantID); err != nil {
			log.Printf("[opsworker] sla error tenant=%s: %v", tenantID, err)
		} else {
			events = append(events, ev...)
		}

		if pol.piiPurgeEnabled {
			if err := s.processPIIAutoPurge(ctx, tx, tenantID); err != nil {
				log.Printf("[opsworker] pii-purge error tenant=%s: %v", tenantID, err)
			}
		}

		if err := s.processTelemetryRetention(ctx, tx, tenantID, pol.telemetryRetentionDays); err != nil {
			log.Printf("[opsworker] telemetry-cleanup error tenant=%s: %v", tenantID, err)
		}

		if ev, err := s.processOverdueAndAfterHoursAlerts(ctx, tx, tenantID); err != nil {
			log.Printf("[opsworker] geo-alerts error tenant=%s: %v", tenantID, err)
		} else {
			events = append(events, ev...)
		}

		if ev, err := s.processExpiryAndPMReminders(ctx, tx, tenantID); err != nil {
			log.Printf("[opsworker] reminders error tenant=%s: %v", tenantID, err)
		} else {
			events = append(events, ev...)
		}
		return nil
	})
	if err != nil {
		return err
	}

	if s.dispatcher != nil && len(events) > 0 {
		for _, ev := range events {
			go func(e emittedEvent) {
				ectx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
				defer cancel()
				s.dispatcher.DispatchEvent(ectx, e.tenantID, e.name, e.payload)
			}(ev)
		}
	}
	return nil
}

func loadTenantPolicy(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID) tenantPolicyRow {
	pol := tenantPolicyRow{
		noShowEnabled:          true,
		noShowMinutes:          45,
		piiPurgeEnabled:        true,
		telemetryRetentionDays: 180,
	}
	_ = tx.QueryRow(ctx, `
SELECT noshow_autorelease_enabled, noshow_release_minutes, pii_purge_enabled, telemetry_retention_days
FROM sys_tenant_policies
WHERE tenant_id = $1
`, tenantID).Scan(&pol.noShowEnabled, &pol.noShowMinutes, &pol.piiPurgeEnabled, &pol.telemetryRetentionDays)
	if pol.telemetryRetentionDays < 30 {
		pol.telemetryRetentionDays = 30
	}
	return pol
}

func (s *Scheduler) processNoShowAutoRelease(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, releaseMinutes int) ([]emittedEvent, error) {
	rows, err := tx.Query(ctx, `
UPDATE bkg_bookings b
SET status = 'AUTO_RELEASED',
    updated_at = NOW()
WHERE b.tenant_id = $1
  AND b.status = 'APPROVED'
  AND b.start_time + make_interval(mins => $2) <= NOW()
  AND NOT EXISTS (
      SELECT 1 FROM ops_vehicle_handovers h
      WHERE h.tenant_id = b.tenant_id AND h.booking_id = b.id AND h.handover_type = 'CHECK_OUT'
  )
RETURNING b.id, b.booking_code, b.vehicle_id
`, tenantID, releaseMinutes)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	events := make([]emittedEvent, 0)
	type releasedRow struct {
		id        uuid.UUID
		code      string
		vehicleID uuid.UUID
	}
	released := make([]releasedRow, 0)
	for rows.Next() {
		var r releasedRow
		if scanErr := rows.Scan(&r.id, &r.code, &r.vehicleID); scanErr == nil {
			released = append(released, r)
		}
	}
	if err := rows.Err(); err != nil {
		return nil, err
	}

	for _, r := range released {
		reason := fmt.Sprintf("No-Show melewati toleransi %d menit sejak jam mulai", releaseMinutes)
		_ = aud.WriteLog(ctx, tx, aud.AuditEntry{
			TenantID:   tenantID,
			ActorType:  "SYSTEM",
			ActorRole:  "SYSTEM",
			Module:     "bkg",
			Action:     "AUTO_RELEASED",
			EntityType: "bkg_bookings",
			EntityID:   r.id.String(),
			AfterData:  map[string]any{"booking_code": r.code, "status": "AUTO_RELEASED"},
			Reason:     reason,
			Platform:   "API",
		})
		events = append(events, emittedEvent{
			tenantID: tenantID,
			name:     "booking.auto_released",
			payload: map[string]any{
				"booking_id":   r.id,
				"booking_code": r.code,
				"vehicle_id":   r.vehicleID,
				"reason":       reason,
			},
		})
	}
	return events, nil
}

func (s *Scheduler) processApprovalSLABreaches(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID) ([]emittedEvent, error) {
	rows, err := tx.Query(ctx, `
SELECT a.id, a.booking_id, b.booking_code, a.approver_id, a.step_order, a.sla_due_at
FROM bkg_booking_approvals a
JOIN bkg_bookings b ON b.id = a.booking_id AND b.tenant_id = a.tenant_id
WHERE a.tenant_id = $1
  AND a.decision = 'PENDING'
  AND b.status = 'PENDING_APPROVAL'
  AND a.sla_due_at IS NOT NULL
  AND a.sla_due_at <= NOW()
  AND NOT EXISTS (
      SELECT 1 FROM aud_audit_logs l
      WHERE l.tenant_id = a.tenant_id
        AND l.action = 'APPROVAL_SLA_BREACHED'
        AND l.entity_type = 'bkg_booking_approvals'
        AND l.entity_id = a.id::text
  )
LIMIT 50
`, tenantID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	type slaItem struct {
		id         uuid.UUID
		bookingID  uuid.UUID
		code       string
		approverID uuid.UUID
		stepOrder  int
		dueAt      time.Time
	}
	items := make([]slaItem, 0)
	for rows.Next() {
		var it slaItem
		if scanErr := rows.Scan(&it.id, &it.bookingID, &it.code, &it.approverID, &it.stepOrder, &it.dueAt); scanErr == nil {
			items = append(items, it)
		}
	}
	if err := rows.Err(); err != nil {
		return nil, err
	}

	events := make([]emittedEvent, 0, len(items))
	for _, it := range items {
		_ = aud.WriteLog(ctx, tx, aud.AuditEntry{
			TenantID:   tenantID,
			ActorType:  "SYSTEM",
			ActorRole:  "SYSTEM",
			Module:     "bkg",
			Action:     "APPROVAL_SLA_BREACHED",
			EntityType: "bkg_booking_approvals",
			EntityID:   it.id.String(),
			AfterData: map[string]any{
				"booking_id":   it.bookingID,
				"booking_code": it.code,
				"approver_id":  it.approverID,
				"step_order":   it.stepOrder,
				"sla_due_at":   it.dueAt,
			},
			Reason:   "Batas waktu SLA approval terlewati",
			Platform: "API",
		})
		events = append(events, emittedEvent{
			tenantID: tenantID,
			name:     "booking.approval_sla_breached",
			payload: map[string]any{
				"approval_id":  it.id,
				"booking_id":   it.bookingID,
				"booking_code": it.code,
				"approver_id":  it.approverID,
				"step_order":   it.stepOrder,
				"sla_due_at":   it.dueAt,
			},
		})
	}
	return events, nil
}

func (s *Scheduler) processPIIAutoPurge(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID) error {
	rows, err := tx.Query(ctx, `
UPDATE bkg_bookings b
SET external_driver_ktp_url = NULL,
    external_driver_sim_url = NULL,
    external_driver_license_no = NULL,
    external_driver_phone = NULL,
    updated_at = NOW()
WHERE b.tenant_id = $1
  AND b.pii_expires_at IS NOT NULL
  AND b.pii_expires_at <= NOW()
  AND b.status IN ('COMPLETED', 'CANCELLED', 'REJECTED', 'AUTO_RELEASED')
  AND (
      b.external_driver_ktp_url IS NOT NULL OR
      b.external_driver_sim_url IS NOT NULL OR
      b.external_driver_license_no IS NOT NULL OR
      b.external_driver_phone IS NOT NULL
  )
  AND NOT EXISTS (
      SELECT 1 FROM ops_incident_reports i
      WHERE i.tenant_id = b.tenant_id AND i.booking_id = b.id
  )
  AND NOT EXISTS (
      SELECT 1 FROM ops_traffic_fines f
      WHERE f.tenant_id = b.tenant_id AND f.booking_id = b.id
        AND f.status::text = 'UNPAID'
  )
RETURNING b.id, b.booking_code
`, tenantID)
	if err != nil {
		return err
	}
	defer rows.Close()

	type purgedRow struct {
		id   uuid.UUID
		code string
	}
	purged := make([]purgedRow, 0)
	for rows.Next() {
		var p purgedRow
		if scanErr := rows.Scan(&p.id, &p.code); scanErr == nil {
			purged = append(purged, p)
		}
	}
	if err := rows.Err(); err != nil {
		return err
	}

	for _, p := range purged {
		_ = aud.WriteLog(ctx, tx, aud.AuditEntry{
			TenantID:   tenantID,
			ActorType:  "SYSTEM",
			ActorRole:  "SYSTEM",
			Module:     "aud",
			Action:     "PII_AUTO_PURGED",
			EntityType: "bkg_bookings",
			EntityID:   p.id.String(),
			AfterData:  map[string]any{"booking_code": p.code, "purged": true},
			Reason:     "Auto-purge PII EXTERNAL_DRIVER sesuai masa retensi UU PDP",
			Platform:   "API",
		})
	}
	return nil
}

func (s *Scheduler) processTelemetryRetention(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, retentionDays int) error {
	_, err := tx.Exec(ctx, `
DELETE FROM geo_telemetry_locations
WHERE ctid IN (
    SELECT ctid FROM geo_telemetry_locations
    WHERE tenant_id = $1
      AND recorded_at < NOW() - make_interval(days => $2)
    LIMIT 5000
)
`, tenantID, retentionDays)
	return err
}

func (s *Scheduler) processOverdueAndAfterHoursAlerts(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID) ([]emittedEvent, error) {
	events := make([]emittedEvent, 0)

	// 1. OVERDUE alerts for CHECKED_OUT bookings past end_time (deduped per 6 hours)
	ovRows, err := tx.Query(ctx, `
SELECT b.id, b.booking_code, b.vehicle_id, v.plate_number
FROM bkg_bookings b
JOIN flt_vehicles v ON v.id = b.vehicle_id AND v.tenant_id = b.tenant_id
WHERE b.tenant_id = $1
  AND b.status = 'CHECKED_OUT'
  AND b.end_time < NOW()
  AND NOT EXISTS (
      SELECT 1 FROM geo_geofence_alerts a
      WHERE a.tenant_id = b.tenant_id
        AND a.booking_id = b.id
        AND a.alert_type::text = 'OVERDUE'
        AND a.created_at >= NOW() - INTERVAL '6 hours'
  )
LIMIT 50
`, tenantID)
	if err == nil {
		type ovTarget struct {
			bookingID uuid.UUID
			code      string
			vehicleID uuid.UUID
			plate     string
		}
		targets := make([]ovTarget, 0)
		for ovRows.Next() {
			var t ovTarget
			if ovRows.Scan(&t.bookingID, &t.code, &t.vehicleID, &t.plate) == nil {
				targets = append(targets, t)
			}
		}
		ovRows.Close()

		for _, t := range targets {
			msg := fmt.Sprintf("Booking %s (%s) melewati batas waktu pengembalian.", t.code, t.plate)
			_, _ = tx.Exec(ctx, `
INSERT INTO geo_geofence_alerts (tenant_id, vehicle_id, booking_id, alert_type, message)
VALUES ($1, $2, $3, 'OVERDUE'::public.geofence_alert_type, $4)
`, tenantID, t.vehicleID, t.bookingID, msg)
			events = append(events, emittedEvent{
				tenantID: tenantID,
				name:     "booking.overdue",
				payload:  map[string]any{"booking_id": t.bookingID, "booking_code": t.code, "vehicle_id": t.vehicleID, "plate_number": t.plate},
			})
		}
	}

	// 2. AFTER_HOURS alerts (22:00-05:00 WIB) for vehicles transmitting without an active CHECKED_OUT booking
	wibHour := time.Now().UTC().Add(7 * time.Hour).Hour()
	if wibHour >= 22 || wibHour < 5 {
		ahRows, err := tx.Query(ctx, `
SELECT DISTINCT t.vehicle_id, v.plate_number
FROM geo_telemetry_locations t
JOIN flt_vehicles v ON v.id = t.vehicle_id AND v.tenant_id = t.tenant_id
WHERE t.tenant_id = $1
  AND t.recorded_at >= NOW() - INTERVAL '10 minutes'
  AND NOT EXISTS (
      SELECT 1 FROM bkg_bookings b
      WHERE b.tenant_id = t.tenant_id AND b.vehicle_id = t.vehicle_id AND b.status = 'CHECKED_OUT'
  )
  AND NOT EXISTS (
      SELECT 1 FROM geo_geofence_alerts a
      WHERE a.tenant_id = t.tenant_id AND a.vehicle_id = t.vehicle_id
        AND a.alert_type::text = 'AFTER_HOURS'
        AND a.created_at >= NOW() - INTERVAL '6 hours'
  )
LIMIT 30
`, tenantID)
		if err == nil {
			type ahTarget struct {
				vehicleID uuid.UUID
				plate     string
			}
			ahTargets := make([]ahTarget, 0)
			for ahRows.Next() {
				var t ahTarget
				if ahRows.Scan(&t.vehicleID, &t.plate) == nil {
					ahTargets = append(ahTargets, t)
				}
			}
			ahRows.Close()

			for _, t := range ahTargets {
				msg := fmt.Sprintf("Pergerakan unit %s terdeteksi di luar jam kerja tanpa booking aktif.", t.plate)
				_, _ = tx.Exec(ctx, `
INSERT INTO geo_geofence_alerts (tenant_id, vehicle_id, alert_type, message)
VALUES ($1, $2, 'AFTER_HOURS'::public.geofence_alert_type, $3)
`, tenantID, t.vehicleID, msg)
				events = append(events, emittedEvent{
					tenantID: tenantID,
					name:     "geofence.after_hours",
					payload:  map[string]any{"vehicle_id": t.vehicleID, "plate_number": t.plate},
				})
			}
		}
	}

	return events, nil
}

func (s *Scheduler) processExpiryAndPMReminders(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID) ([]emittedEvent, error) {
	events := make([]emittedEvent, 0)

	// 1. Vehicle legal documents expiring <= 30 days (STNK/KIR/Insurance/Tax)
	docRows, err := tx.Query(ctx, `
SELECT d.id, d.vehicle_id, v.plate_number, d.doc_type::text, (d.expiry_date - CURRENT_DATE)::int AS days_left
FROM flt_vehicle_documents d
JOIN flt_vehicles v ON v.id = d.vehicle_id AND v.tenant_id = d.tenant_id
WHERE d.tenant_id = $1
  AND d.expiry_date <= CURRENT_DATE + 30
  AND NOT EXISTS (
      SELECT 1 FROM aud_audit_logs l
      WHERE l.tenant_id = d.tenant_id
        AND l.action = 'DOC_EXPIRY_REMINDER'
        AND l.entity_id = d.id::text
        AND l.created_at::date = CURRENT_DATE
  )
LIMIT 50
`, tenantID)
	if err == nil {
		type docItem struct {
			id       uuid.UUID
			vehID    uuid.UUID
			plate    string
			docType  string
			daysLeft int
		}
		docs := make([]docItem, 0)
		for docRows.Next() {
			var it docItem
			if docRows.Scan(&it.id, &it.vehID, &it.plate, &it.docType, &it.daysLeft) == nil {
				docs = append(docs, it)
			}
		}
		docRows.Close()

		for _, it := range docs {
			_ = aud.WriteLog(ctx, tx, aud.AuditEntry{
				TenantID:   tenantID,
				ActorType:  "SYSTEM",
				ActorRole:  "SYSTEM",
				Module:     "flt",
				Action:     "DOC_EXPIRY_REMINDER",
				EntityType: "flt_vehicle_documents",
				EntityID:   it.id.String(),
				AfterData:  map[string]any{"plate_number": it.plate, "doc_type": it.docType, "days_left": it.daysLeft},
				Reason:     fmt.Sprintf("Pengingat dokumen %s unit %s (H-%d)", it.docType, it.plate, it.daysLeft),
				Platform:   "API",
			})
			events = append(events, emittedEvent{
				tenantID: tenantID,
				name:     "compliance.document_expiring",
				payload:  map[string]any{"document_id": it.id, "vehicle_id": it.vehID, "plate_number": it.plate, "doc_type": it.docType, "days_left": it.daysLeft},
			})
		}
	}

	// 2. Rented vehicle contracts expiring <= 30 days
	ctRows, err := tx.Query(ctx, `
SELECT v.id, v.plate_number, (v.contract_end_date - CURRENT_DATE)::int AS days_left
FROM flt_vehicles v
WHERE v.tenant_id = $1
  AND v.ownership_type::text = 'RENTED'
  AND v.is_active = TRUE
  AND v.contract_end_date IS NOT NULL
  AND v.contract_end_date <= CURRENT_DATE + 30
  AND NOT EXISTS (
      SELECT 1 FROM aud_audit_logs l
      WHERE l.tenant_id = v.tenant_id
        AND l.action = 'CONTRACT_EXPIRY_REMINDER'
        AND l.entity_id = v.id::text
        AND l.created_at::date = CURRENT_DATE
  )
LIMIT 30
`, tenantID)
	if err == nil {
		type ctItem struct {
			id       uuid.UUID
			plate    string
			daysLeft int
		}
		cts := make([]ctItem, 0)
		for ctRows.Next() {
			var it ctItem
			if ctRows.Scan(&it.id, &it.plate, &it.daysLeft) == nil {
				cts = append(cts, it)
			}
		}
		ctRows.Close()

		for _, it := range cts {
			_ = aud.WriteLog(ctx, tx, aud.AuditEntry{
				TenantID:   tenantID,
				ActorType:  "SYSTEM",
				ActorRole:  "SYSTEM",
				Module:     "flt",
				Action:     "CONTRACT_EXPIRY_REMINDER",
				EntityType: "flt_vehicles",
				EntityID:   it.id.String(),
				AfterData:  map[string]any{"plate_number": it.plate, "days_left": it.daysLeft},
				Reason:     fmt.Sprintf("Pengingat kontrak sewa unit %s berakhir H-%d", it.plate, it.daysLeft),
				Platform:   "API",
			})
			events = append(events, emittedEvent{
				tenantID: tenantID,
				name:     "fleet.contract_expiring",
				payload:  map[string]any{"vehicle_id": it.id, "plate_number": it.plate, "days_left": it.daysLeft},
			})
		}
	}

	// 3. Preventive Maintenance programs due soon (<= 7 days or <= 500 km)
	pmRows, err := tx.Query(ctx, `
SELECT p.id, p.vehicle_id, v.plate_number, p.title
FROM flt_maintenance_programs p
JOIN flt_vehicles v ON v.id = p.vehicle_id AND v.tenant_id = p.tenant_id
WHERE p.tenant_id = $1
  AND p.is_active = TRUE
  AND (
      (p.next_due_date IS NOT NULL AND p.next_due_date <= CURRENT_DATE + 7)
      OR (p.next_due_km IS NOT NULL AND p.next_due_km <= v.current_odometer_km + 500)
  )
  AND NOT EXISTS (
      SELECT 1 FROM aud_audit_logs l
      WHERE l.tenant_id = p.tenant_id
        AND l.action = 'PM_DUE_REMINDER'
        AND l.entity_id = p.id::text
        AND l.created_at::date = CURRENT_DATE
  )
LIMIT 50
`, tenantID)
	if err == nil {
		type pmItem struct {
			id    uuid.UUID
			vehID uuid.UUID
			plate string
			title string
		}
		pms := make([]pmItem, 0)
		for pmRows.Next() {
			var it pmItem
			if pmRows.Scan(&it.id, &it.vehID, &it.plate, &it.title) == nil {
				pms = append(pms, it)
			}
		}
		pmRows.Close()

		for _, it := range pms {
			_ = aud.WriteLog(ctx, tx, aud.AuditEntry{
				TenantID:   tenantID,
				ActorType:  "SYSTEM",
				ActorRole:  "SYSTEM",
				Module:     "flt",
				Action:     "PM_DUE_REMINDER",
				EntityType: "flt_maintenance_programs",
				EntityID:   it.id.String(),
				AfterData:  map[string]any{"plate_number": it.plate, "title": it.title},
				Reason:     fmt.Sprintf("Jadwal PM jatuh tempo: %s (%s)", it.title, it.plate),
				Platform:   "API",
			})
			events = append(events, emittedEvent{
				tenantID: tenantID,
				name:     "maintenance.pm_due",
				payload:  map[string]any{"program_id": it.id, "vehicle_id": it.vehID, "plate_number": it.plate, "title": it.title},
			})
		}
	}

	return events, nil
}
