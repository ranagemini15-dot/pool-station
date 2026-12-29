package sopflow

import (
	"context"
	"crypto/rand"
	"crypto/sha256"
	"database/sql"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"sort"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"

	"pool-station/api/internal/middleware"
	"pool-station/api/internal/pkg"
	"pool-station/api/internal/pkg/storage"
)

// AlertNotifier sends out-of-band WA/Telegram/CRM notifications for SOP watchdog events.
type AlertNotifier interface {
	NotifyGPSWatchdogAlert(ctx context.Context, tenantID uuid.UUID, bookingCode, subjectPhone, subjectName, plateNumber string, silenceMins int)
	NotifyKeyOverdueAlert(ctx context.Context, tenantID uuid.UUID, bookingCode, subjectPhone, subjectName, plateNumber string, overdueMins int)
}

type Handler struct {
	pool            *pgxpool.Pool
	reportImageDir  string
	storageResolver *storage.Resolver
	jwtSecret       string
	mediaSignKey    []byte
	notifier        AlertNotifier
	eventPublisher  func(tenantID uuid.UUID, eventName string, payload map[string]any)
}

func (h *Handler) SetMediaAuth(jwtSecret string, signKey []byte) {
	h.jwtSecret = jwtSecret
	h.mediaSignKey = signKey
}

func (h *Handler) signMediaURL(rawURL string, ttl time.Duration) string {
	return pkg.SignMediaProxyURL(h.mediaSignKey, rawURL, ttl)
}

func (h *Handler) SetNotifier(n AlertNotifier) {
	h.notifier = n
}

func (h *Handler) SetEventPublisher(fn func(tenantID uuid.UUID, eventName string, payload map[string]any)) {
	h.eventPublisher = fn
}

func (h *Handler) publishEvent(tenantID uuid.UUID, eventName string, payload map[string]any) {
	if h.eventPublisher == nil || tenantID == uuid.Nil || eventName == "" {
		return
	}
	h.eventPublisher(tenantID, eventName, payload)
}

func NewHandler(pool *pgxpool.Pool) *Handler {
	return &Handler{pool: pool, reportImageDir: "pool/report/image"}
}

func NewHandlerWithStorage(pool *pgxpool.Pool, reportImageDir string) *Handler {
	dir := strings.TrimSpace(reportImageDir)
	if dir == "" {
		dir = "pool/report/image"
	}
	return &Handler{pool: pool, reportImageDir: dir}
}

func NewHandlerWithStorageResolver(pool *pgxpool.Pool, reportImageDir string, resolver *storage.Resolver) *Handler {
	dir := strings.TrimSpace(reportImageDir)
	if dir == "" {
		dir = "pool/report/image"
	}
	return &Handler{pool: pool, reportImageDir: dir, storageResolver: resolver}
}

func (h *Handler) RegisterPublicRoutes(r chi.Router, prefix string) {
	p := strings.TrimRight(prefix, "/")
	r.Get(p+"/public/booking/bootstrap", h.PublicBootstrap)
	r.Post(p+"/public/booking/lookup-employee", h.PublicLookupEmployee)
	r.Post(p+"/public/booking/submit", h.PublicSubmitBooking)
	r.Get(p+"/public/booking/status", h.PublicBookingStatus)
	r.Post(p+"/public/booking/pre-checkout", h.PublicPreCheckout)
	r.Post(p+"/public/booking/post-checkin", h.PublicPostCheckin)
}

func (h *Handler) RegisterProtectedRoutes(r chi.Router) {
	r.Get("/sop/policies", h.GetPolicies)
	r.With(middleware.RequirePermission("master:manage")).Put("/sop/policies", h.UpdatePolicies)
	r.Get("/sop/driver/tasks", h.ListDriverTasks)
	r.Get("/driver/notifications", h.ListDriverNotifications)
	r.Post("/driver/notifications/read-all", h.MarkAllDriverNotificationsRead)
	r.Post("/driver/notifications/{id}/read", h.MarkDriverNotificationRead)
	r.Post("/driver/tasks/{kind}/{id}/acknowledge", h.AcknowledgeDriverTask)
	r.Post("/driver/tasks/{kind}/{id}/appeal", h.AppealDriverTask)
	r.With(middleware.RequireAnyPermission("booking:dispatch", "driver:manage", "booking:override")).Get("/driver/appeals", h.ListDriverAppeals)
	r.With(middleware.RequireAnyPermission("booking:dispatch", "driver:manage", "booking:override")).Post("/driver/appeals/{kind}/{id}/review", h.ReviewDriverAppeal)
	r.Get("/driver/history", h.ListDriverJobHistory)
	r.Get("/reports/trips", h.ListTripFlightReports)
	r.Get("/reports/trips/{kind}/{id}", h.GetTripFlightDossier)
	r.With(middleware.Idempotency).Post("/reports/trips/{kind}/{id}/fallback-close", h.FallbackCloseTrip)
	r.With(middleware.RequireAnyPermission("expense:view", "report:view", "fleet:view")).Get("/reports/fleet-efficiency", h.GetFleetEfficiencyReport)
	r.With(middleware.RequireAnyPermission("expense:view", "report:view", "fleet:view")).Get("/reports/fleet-efficiency/{vehicle_id}/drivers", h.GetVehicleDriverEfficiency)
	r.Get("/drivers/fatigue-summary", h.GetDriversFatigueSummary)
	r.Get("/sop/preflight-context", h.GetPreflightContext)
	r.Get("/driver/schedule", h.GetDriverUnifiedSchedule)
	r.Post("/driver/expenses/upload-receipt", h.UploadExpenseReceipt)
	r.Post("/media/upload", h.UploadMedia)
	r.Get("/media/presign", h.GetMediaPresignedURL)
	r.Get("/driver/expenses", h.ListDriverExpenses)
	r.Post("/driver/expenses", h.CreateDriverExpense)
	r.Patch("/driver/expenses/{id}", h.UpdateDriverExpense)
	r.Get("/sop/bookings/{id}/workflow", h.GetBookingWorkflow)
	r.With(middleware.Idempotency).Post("/sop/bookings/{id}/pre-checkout", h.PreCheckout)
	r.With(middleware.Idempotency, middleware.RequirePermission("handover:execute")).Post("/sop/gate/confirm-checkout", h.GateConfirmCheckout)
	r.With(middleware.Idempotency, middleware.RequirePermission("handover:execute")).Post("/sop/gate/scan-return", h.GateScanReturn)
	r.With(middleware.Idempotency).Post("/sop/bookings/{id}/post-checkin", h.PostCheckin)
	r.With(middleware.RequirePermission("handover:execute")).Post("/sop/bookings/{id}/confirm-key-return", h.ConfirmKeyReturn)
	r.With(middleware.Idempotency).Post("/sop/telemetry/heartbeat", h.TelemetryHeartbeat)
	r.Get("/sop/users/{id}/compliance", h.GetUserCompliance)
	r.Post("/sop/compliance/{id}/clarify", h.ClarifyCompliance)
	r.With(middleware.RequireAnyPermission("booking:override", "audit:view", "master:manage")).Post("/sop/compliance/{id}/review", h.ReviewCompliance)
	r.With(middleware.RequireAnyPermission("booking:create", "booking:dispatch", "handover:execute")).Post("/sop/magic-links", h.CreateMagicLink)
}

// ---- HTTP & DB Helpers (Self-Contained, Explicit RLS) ----

func writeOK(w http.ResponseWriter, status int, msg string, data any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(map[string]any{
		"success": true,
		"message": msg,
		"data":    data,
	})
}

func writeErr(w http.ResponseWriter, status int, code, msg string) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(map[string]any{
		"success": false,
		"error": map[string]any{
			"code":    code,
			"message": msg,
		},
	})
}

func (h *Handler) withTenantTx(ctx context.Context, tenantID uuid.UUID, fn func(tx pgx.Tx) error) error {
	tx, err := h.pool.Begin(ctx)
	if err != nil {
		return err
	}
	defer func() { _ = tx.Rollback(ctx) }()

	if _, err := tx.Exec(ctx, "SELECT set_config('app.current_tenant_id', $1, true)", tenantID.String()); err != nil {
		return err
	}
	if err := fn(tx); err != nil {
		return err
	}
	return tx.Commit(ctx)
}

func (h *Handler) resolveTenant(ctx context.Context, r *http.Request) (uuid.UUID, string, string, error) {
	if meta, ok := middleware.GetRequestMeta(ctx); ok && meta.TenantID != uuid.Nil {
		var code, name string
		err := h.pool.QueryRow(ctx, `SELECT code, name FROM sys_tenants WHERE id = $1 AND is_active = TRUE`, meta.TenantID).Scan(&code, &name)
		if err == nil {
			return meta.TenantID, code, name, nil
		}
	}

	hdr := strings.TrimSpace(r.Header.Get("X-Tenant-ID"))
	if id, err := uuid.Parse(hdr); err == nil {
		var code, name string
		err := h.pool.QueryRow(ctx, `SELECT code, name FROM sys_tenants WHERE id = $1 AND is_active = TRUE`, id).Scan(&code, &name)
		if err == nil {
			return id, code, name, nil
		}
	}

	tenantCode := strings.TrimSpace(r.URL.Query().Get("tenant"))
	var id uuid.UUID
	var code, name string
	if tenantCode != "" {
		err := h.pool.QueryRow(ctx,
			`SELECT id, code, name FROM sys_tenants WHERE UPPER(code) = UPPER($1) AND is_active = TRUE LIMIT 1`,
			tenantCode,
		).Scan(&id, &code, &name)
		if err == nil {
			return id, code, name, nil
		}
	}

	err := h.pool.QueryRow(ctx,
		`SELECT id, code, name FROM sys_tenants WHERE is_active = TRUE ORDER BY created_at ASC LIMIT 1`,
	).Scan(&id, &code, &name)
	return id, code, name, err
}

func actorFromReq(r *http.Request) (*uuid.UUID, string, string) {
	var (
		uid      *uuid.UUID
		role     string
		platform string
	)

	if meta, ok := middleware.GetRequestMeta(r.Context()); ok {
		if meta.UserID != nil && *meta.UserID != uuid.Nil {
			idCopy := *meta.UserID
			uid = &idCopy
		}
		for _, candidate := range meta.Roles {
			upper := strings.ToUpper(strings.TrimSpace(candidate))
			if upper == "SUPER_ADMIN" {
				role = "SUPER_ADMIN"
				break
			}
			if upper == "ADMIN_GA" && role != "SUPER_ADMIN" {
				role = "ADMIN_GA"
			}
		}
		if role == "" {
			role = strings.ToUpper(strings.TrimSpace(meta.UserRole))
		}
		if role == "" {
			for _, candidate := range meta.Roles {
				if upper := strings.ToUpper(strings.TrimSpace(candidate)); upper != "" {
					role = upper
					break
				}
			}
		}
		if meta.Platform != "" {
			platform = strings.ToUpper(strings.TrimSpace(meta.Platform))
		}
	}

	if uid == nil {
		if parsed, err := uuid.Parse(strings.TrimSpace(r.Header.Get("X-User-ID"))); err == nil {
			uid = &parsed
		}
	}
	if role == "" {
		role = strings.ToUpper(strings.TrimSpace(r.Header.Get("X-User-Role")))
	}
	if role == "" {
		role = "USER"
	}
	if platform == "" {
		platform = strings.ToUpper(strings.TrimSpace(r.Header.Get("X-Platform")))
	}
	if platform == "" {
		platform = "WEB"
	}
	return uid, role, platform
}

func writeAuditLog(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, actorType string, actorID *uuid.UUID, actorRole, module, action, entityType, entityID string, afterData any, reason, platform string) {
	raw, _ := json.Marshal(afterData)
	_, _ = tx.Exec(ctx, `
INSERT INTO aud_audit_logs (
tenant_id, actor_type, actor_id, actor_role,
module, action, entity_type, entity_id,
after_data, reason, platform
) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9::jsonb, $10, $11)
`, tenantID, actorType, actorID, actorRole, module, action, entityType, entityID, string(raw), reason, platform)
}

func loadSOPPolicy(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID) (SOPPolicy, error) {
	var p SOPPolicy
	err := tx.QueryRow(ctx, `
SELECT tenant_id, fast_track_max_hours, fast_track_in_town_only,
       require_pre_checkout_inspection,
       gps_tracking_required_internal_driver,
       gps_tracking_required_self_drive,
       gps_silence_alert_minutes,
       gps_violation_escalation_threshold,
       key_custody_location,
       key_return_timeout_minutes,
       COALESCE(pre_checkout_grace_minutes, 60),
       public_booking_enabled,
       updated_at
FROM sys_sop_policies
WHERE tenant_id = $1
`, tenantID).Scan(
		&p.TenantID, &p.FastTrackMaxHours, &p.FastTrackInTownOnly,
		&p.RequirePreCheckoutInspection,
		&p.GPSTrackingRequiredInternalDriver,
		&p.GPSTrackingRequiredSelfDrive,
		&p.GPSSilenceAlertMinutes,
		&p.GPSViolationEscalationThreshold,
		&p.KeyCustodyLocation,
		&p.KeyReturnTimeoutMinutes,
		&p.PreCheckoutGraceMinutes,
		&p.PublicBookingEnabled,
		&p.UpdatedAt,
	)
	if errors.Is(err, pgx.ErrNoRows) {
		_, _ = tx.Exec(ctx, `INSERT INTO sys_sop_policies (tenant_id) VALUES ($1) ON CONFLICT DO NOTHING`, tenantID)
		return SOPPolicy{
			TenantID:                          tenantID,
			FastTrackMaxHours:                 12,
			FastTrackInTownOnly:               true,
			RequirePreCheckoutInspection:      true,
			GPSTrackingRequiredInternalDriver: true,
			GPSTrackingRequiredSelfDrive:      false,
			GPSSilenceAlertMinutes:            10,
			GPSViolationEscalationThreshold:   2,
			KeyCustodyLocation:                "SECURITY_POST",
			KeyReturnTimeoutMinutes:           30,
			PreCheckoutGraceMinutes:           60,
			PublicBookingEnabled:              true,
			UpdatedAt:                         time.Now(),
		}, nil
	}
	return p, err
}

func loadComplianceSummary(ctx context.Context, tx pgx.Tx, tenantID, userID uuid.UUID, threshold int) (ComplianceSummary, error) {
	summary := ComplianceSummary{
		UserID:          userID,
		WindowDays:      90,
		RecentIncidents: make([]ComplianceLogRow, 0),
	}

	rows, err := tx.Query(ctx, `
SELECT id, booking_id, violation_type, severity, silence_minutes,
       detected_at, COALESCE(user_explanation, ''), audit_status, COALESCE(review_notes, '')
FROM aud_user_compliance_logs
WHERE tenant_id = $1
  AND user_id = $2
  AND detected_at >= NOW() - INTERVAL '90 days'
ORDER BY detected_at DESC
LIMIT 15
`, tenantID, userID)
	if err != nil {
		return summary, err
	}
	defer rows.Close()

	for rows.Next() {
		var r ComplianceLogRow
		var bkgID uuid.NullUUID
		if err := rows.Scan(
			&r.ID, &bkgID, &r.ViolationType, &r.Severity, &r.SilenceMinutes,
			&r.DetectedAt, &r.UserExplanation, &r.AuditStatus, &r.ReviewNotes,
		); err != nil {
			return summary, err
		}
		if bkgID.Valid {
			id := bkgID.UUID
			r.BookingID = &id
		}
		summary.RecentIncidents = append(summary.RecentIncidents, r)

		switch r.AuditStatus {
		case "AUTO_VERIFIED_BLANK_SPOT":
			summary.BlankSpotExcusedCount++
		case "OPEN":
			summary.OpenViolations++
			if r.ViolationType == "KEY_RETURN_OVERDUE" {
				summary.KeyOverdueCount++
			} else {
				summary.TotalGPSViolations++
			}
		case "VALID_VIOLATION":
			if r.ViolationType == "KEY_RETURN_OVERDUE" {
				summary.KeyOverdueCount++
			} else {
				summary.TotalGPSViolations++
			}
		}
	}

	if threshold <= 0 {
		threshold = 2
	}
	summary.RequiresTwoStepEscalate = summary.TotalGPSViolations >= threshold
	return summary, nil
}

func maskEmail(s string) string {
	parts := strings.Split(s, "@")
	if len(parts) != 2 || len(parts[0]) < 2 {
		return s
	}
	return parts[0][:2] + "***@" + parts[1]
}

func maskPhone(s string) string {
	s = strings.TrimSpace(s)
	if len(s) < 6 {
		return s
	}
	return s[:4] + "****" + s[len(s)-3:]
}

func normalizePhoneDigits(s string) string {
	var b strings.Builder
	for _, r := range s {
		if r >= '0' && r <= '9' {
			b.WriteRune(r)
		}
	}
	d := b.String()
	if strings.HasPrefix(d, "62") && len(d) > 8 {
		d = "0" + d[2:]
	}
	return d
}

func generateMagicToken() (rawToken string, hashHex string, err error) {
	buf := make([]byte, 24)
	if _, err = rand.Read(buf); err != nil {
		return "", "", err
	}
	rawToken = base64.RawURLEncoding.EncodeToString(buf)
	sum := sha256.Sum256([]byte(rawToken))
	return rawToken, hex.EncodeToString(sum[:]), nil
}

func makeQRDataURL(token string) string {
	return pkg.MakeQRDataURL(token)
}

func findEmployeeByIdentifier(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, identifier string) (
	id uuid.UUID, empCode, fullName, email, phone, dept, jobTitle, costCenter string,
	supID uuid.NullUUID, simNo sql.NullString, simExp sql.NullTime, err error,
) {
	ident := strings.TrimSpace(identifier)
	phoneNorm := normalizePhoneDigits(ident)
	err = tx.QueryRow(ctx, `
SELECT id, employee_id, full_name, email, COALESCE(phone, ''),
       COALESCE(department, '-'), COALESCE(job_title, '-'), COALESCE(cost_center_code, ''),
       supervisor_id, sim_number, sim_expiry_date
FROM emp_user
WHERE tenant_id = $1
  AND status = 'ACTIVE'
  AND (
      LOWER(employee_id) = LOWER($2)
      OR LOWER(email) = LOWER($2)
      OR regexp_replace(COALESCE(phone, ''), '[^0-9]', '', 'g') = $3
      OR ('0' || substring(regexp_replace(COALESCE(phone, ''), '[^0-9]', '', 'g') from 3)) = $3
  )
LIMIT 1
`, tenantID, ident, phoneNorm).Scan(
		&id, &empCode, &fullName, &email, &phone, &dept, &jobTitle, &costCenter,
		&supID, &simNo, &simExp,
	)
	return
}

func evaluateApprovalTrack(policy SOPPolicy, tripPurpose, driverMode string, isOutOfTown bool, startTime, endTime time.Time, compliance ComplianceSummary) (track string, reason string) {
	durationHours := endTime.Sub(startTime).Hours()
	loc, err := time.LoadLocation("Asia/Jakarta")
	if err != nil {
		loc = time.FixedZone("WIB", 7*3600)
	}
	st := startTime.In(loc)
	et := endTime.In(loc)

	sameDay := st.Year() == et.Year() && st.YearDay() == et.YearDay()
	isWeekend := st.Weekday() == time.Saturday || st.Weekday() == time.Sunday || et.Weekday() == time.Saturday || et.Weekday() == time.Sunday

	reasons := make([]string, 0)
	if strings.ToUpper(tripPurpose) == "PRIBADI" {
		reasons = append(reasons, "Perjalanan PRIBADI")
	}
	if strings.ToUpper(driverMode) == "EXTERNAL_DRIVER" {
		reasons = append(reasons, "Pengemudi Eksternal")
	}
	if isOutOfTown && policy.FastTrackInTownOnly {
		reasons = append(reasons, "Perjalanan Luar Kota")
	}
	if !sameDay || durationHours > float64(policy.FastTrackMaxHours) {
		reasons = append(reasons, fmt.Sprintf("Durasi > 1 hari kerja / > %d jam", policy.FastTrackMaxHours))
	}
	if isWeekend {
		reasons = append(reasons, "Akhir Pekan")
	}
	if compliance.RequiresTwoStepEscalate {
		reasons = append(reasons, fmt.Sprintf("Riwayat audit GPS (%dx dalam 90 hari)", compliance.TotalGPSViolations))
	}

	if len(reasons) > 0 {
		return "TWO_STEP_SUPERVISOR_GA", "2 Lapis (Atasan Langsung -> GA): " + strings.Join(reasons, ", ")
	}
	return "FAST_TRACK_GA", "Jalur Cepat (1 Lapis Langsung GA): Operasional dalam kota, hari kerja, <= 1 hari kerja & kepatuhan bersih"
}

func resolveEffectiveSOPStage(bookingStatus string, storedStage sql.NullString, preDone sql.NullTime, gateRet sql.NullTime, postDone sql.NullTime, keyRet sql.NullTime) string {
	switch strings.ToUpper(bookingStatus) {
	case "CANCELLED", "REJECTED", "AUTO_RELEASED":
		return "CANCELLED"
	case "COMPLETED":
		return "COMPLETED"
	case "PENDING_APPROVAL", "DRAFT":
		return "REQUESTED"
	case "APPROVED":
		if preDone.Valid {
			return "PRECHECK_READY_FOR_GATE"
		}
		return "APPROVED_AWAITING_PRECHECK"
	case "CHECKED_OUT":
		if keyRet.Valid {
			return "COMPLETED"
		}
		if postDone.Valid {
			return "POSTCHECK_DONE_AWAITING_KEY"
		}
		if gateRet.Valid {
			return "RETURNED_AT_GATE"
		}
		return "CHECKED_OUT_ON_TRIP"
	}
	if storedStage.Valid && storedStage.String != "" {
		return storedStage.String
	}
	return "REQUESTED"
}

// ============================================================================
// PUBLIC PORTAL / LANDING PAGE ENDPOINTS (/api/v1/public/booking/...)
// ============================================================================

func (h *Handler) PublicBootstrap(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, tenantCode, tenantName, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusNotFound, "TENANT_NOT_FOUND", "Tenant aktif tidak ditemukan.")
		return
	}

	var resp PublicBootstrapResponse
	resp.TenantID = tenantID
	resp.TenantCode = tenantCode
	resp.TenantName = tenantName
	resp.Pools = make([]PoolSummary, 0)
	resp.Vehicles = make([]VehicleOption, 0)

	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		pol, err := loadSOPPolicy(ctx, tx, tenantID)
		if err != nil {
			return err
		}
		resp.Policy = pol

		pRows, err := tx.Query(ctx, `
SELECT p.id, p.code, p.name, COALESCE(p.address, '-'),
       COUNT(v.id) FILTER (WHERE v.status = 'AVAILABLE' AND v.is_active = TRUE) AS avail_cnt
FROM sys_pools p
LEFT JOIN flt_vehicles v ON v.current_pool_id = p.id AND v.tenant_id = p.tenant_id
WHERE p.tenant_id = $1
GROUP BY p.id, p.code, p.name, p.address
ORDER BY p.name ASC
`, tenantID)
		if err != nil {
			return err
		}
		defer pRows.Close()
		for pRows.Next() {
			var ps PoolSummary
			if err := pRows.Scan(&ps.ID, &ps.Code, &ps.Name, &ps.Address, &ps.AvailableUnits); err != nil {
				return err
			}
			resp.Pools = append(resp.Pools, ps)
		}

		vRows, err := tx.Query(ctx, `
SELECT id, COALESCE(current_pool_id, '00000000-0000-0000-0000-000000000000'::uuid),
       plate_number, TRIM(brand || ' ' || model), category::text,
       COALESCE(transmission, 'AT'), seat_capacity, ownership_type::text,
       current_odometer_km, allow_personal_trip, allow_external_driver, status::text
FROM flt_vehicles
WHERE tenant_id = $1 AND is_active = TRUE AND status = 'AVAILABLE'
ORDER BY plate_number ASC
`, tenantID)
		if err != nil {
			return err
		}
		defer vRows.Close()
		for vRows.Next() {
			var vo VehicleOption
			if err := vRows.Scan(
				&vo.ID, &vo.PoolID, &vo.PlateNumber, &vo.BrandModel, &vo.Category,
				&vo.Transmission, &vo.SeatCapacity, &vo.OwnershipType,
				&vo.CurrentOdometerKM, &vo.AllowPersonalTrip, &vo.AllowExternalDriver, &vo.Status,
			); err != nil {
				return err
			}
			resp.Vehicles = append(resp.Vehicles, vo)
		}
		return nil
	})
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "BOOTSTRAP_FAILED", err.Error())
		return
	}

	writeOK(w, http.StatusOK, "Data landing page booking siap.", resp)
}

func (h *Handler) PublicLookupEmployee(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusNotFound, "TENANT_NOT_FOUND", "Tenant tidak ditemukan.")
		return
	}

	var req EmployeeLookupRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil || strings.TrimSpace(req.Identifier) == "" {
		writeErr(w, http.StatusBadRequest, "INVALID_INPUT", "Masukkan NIK, Email kantor, atau No. WhatsApp terdaftar.")
		return
	}

	var resp EmployeeLookupResponse
	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		pol, err := loadSOPPolicy(ctx, tx, tenantID)
		if err != nil {
			return err
		}
		id, empCode, fullName, email, phone, dept, jobTitle, _, supID, simNo, simExp, err := findEmployeeByIdentifier(ctx, tx, tenantID, req.Identifier)
		if err != nil {
			return err
		}
		comp, err := loadComplianceSummary(ctx, tx, tenantID, id, pol.GPSViolationEscalationThreshold)
		if err != nil {
			return err
		}

		hasValidSIM := simNo.Valid && strings.TrimSpace(simNo.String) != "" && (!simExp.Valid || simExp.Time.After(time.Now()))
		simExpStr := ""
		if simExp.Valid {
			simExpStr = simExp.Time.Format("2006-01-02")
		}

		resp = EmployeeLookupResponse{
			ID:            id,
			EmployeeID:    empCode,
			FullName:      fullName,
			Department:    dept,
			JobTitle:      jobTitle,
			EmailMasked:   maskEmail(email),
			PhoneMasked:   maskPhone(phone),
			HasValidSIM:   hasValidSIM,
			SIMExpiryDate: simExpStr,
			HasSupervisor: supID.Valid,
			Compliance:    comp,
		}
		return nil
	})
	if errors.Is(err, pgx.ErrNoRows) {
		writeErr(w, http.StatusNotFound, "EMPLOYEE_NOT_FOUND", "Data karyawan aktif tidak ditemukan di HRIS. Periksa NIK, Email, atau No. WA.")
		return
	}
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "LOOKUP_FAILED", err.Error())
		return
	}

	writeOK(w, http.StatusOK, "Karyawan terverifikasi.", resp)
}

func (h *Handler) PublicSubmitBooking(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusNotFound, "TENANT_NOT_FOUND", "Tenant tidak ditemukan.")
		return
	}

	var req PublicBookingSubmitRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_JSON", "Format payload booking tidak valid.")
		return
	}
	if strings.TrimSpace(req.Identifier) == "" || strings.TrimSpace(req.Destination) == "" {
		writeErr(w, http.StatusBadRequest, "INVALID_INPUT", "Identitas karyawan dan tujuan perjalanan wajib diisi.")
		return
	}

	startTime, err := time.Parse(time.RFC3339, strings.TrimSpace(req.StartTime))
	if err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_START_TIME", "Format waktu mulai harus ISO-8601 (RFC3339).")
		return
	}
	endTime, err := time.Parse(time.RFC3339, strings.TrimSpace(req.EndTime))
	if err != nil || !endTime.After(startTime) {
		writeErr(w, http.StatusBadRequest, "INVALID_END_TIME", "Waktu selesai harus lebih besar dari waktu mulai.")
		return
	}

	tripPurpose := strings.ToUpper(strings.TrimSpace(req.TripPurpose))
	if tripPurpose != "PRIBADI" {
		tripPurpose = "OPERASIONAL"
	}
	driverMode := strings.ToUpper(strings.TrimSpace(req.DriverMode))
	if driverMode != "SELF" && driverMode != "EXTERNAL_DRIVER" {
		driverMode = "INTERNAL_DRIVER"
	}
	if req.PassengerCount <= 0 {
		req.PassengerCount = 1
	}

	var resp PublicBookingSubmitResponse
	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		pol, err := loadSOPPolicy(ctx, tx, tenantID)
		if err != nil {
			return err
		}
		if !pol.PublicBookingEnabled {
			return errors.New("FORBIDDEN:Portal booking publik sedang dinonaktifkan oleh Admin GA.")
		}

		empID, _, _, _, _, _, _, costCenter, supID, simNo, simExp, err := findEmployeeByIdentifier(ctx, tx, tenantID, req.Identifier)
		if errors.Is(err, pgx.ErrNoRows) {
			return errors.New("NOT_FOUND:Karyawan aktif tidak ditemukan di HRIS.")
		}
		if err != nil {
			return err
		}

		// Validasi SIM untuk lepas kunci SELF
		if driverMode == "SELF" {
			if !simNo.Valid || strings.TrimSpace(simNo.String) == "" {
				return errors.New("VALIDATION:Mode Lepas Kunci (SELF) memerlukan nomor SIM aktif di profil HRIS Anda.")
			}
			if simExp.Valid && simExp.Time.Before(time.Now()) {
				return errors.New("VALIDATION:SIM pada profil HRIS Anda sudah kedaluwarsa. Pilih Supir Kantor atau perbarui SIM di GA.")
			}
		}
		if driverMode == "EXTERNAL_DRIVER" {
			if strings.TrimSpace(req.ExternalDriverName) == "" || !req.WaiverAccepted {
				return errors.New("VALIDATION:Pengemudi eksternal wajib mengisi nama pengemudi dan menyetujui pernyataan tanggung jawab (Waiver).")
			}
		}

		comp, err := loadComplianceSummary(ctx, tx, tenantID, empID, pol.GPSViolationEscalationThreshold)
		if err != nil {
			return err
		}
		approvalTrack, trackReason := evaluateApprovalTrack(pol, tripPurpose, driverMode, req.IsOutOfTown, startTime, endTime, comp)

		var bufferMinutes int
		_ = tx.QueryRow(ctx, `SELECT COALESCE(default_buffer_minutes, 30) FROM sys_tenant_policies WHERE tenant_id = $1`, tenantID).Scan(&bufferMinutes)
		if bufferMinutes <= 0 {
			bufferMinutes = 30
		}

		// Resolve pool & vehicle (pilih pilihan user atau otomatis unit tersedia bebas bentrok)
		var poolID uuid.UUID
		if parsed, parseErr := uuid.Parse(strings.TrimSpace(req.PickupPoolID)); parseErr == nil {
			poolID = parsed
		} else {
			_ = tx.QueryRow(ctx, `SELECT id FROM sys_pools WHERE tenant_id = $1 ORDER BY name ASC LIMIT 1`, tenantID).Scan(&poolID)
		}

		var vehicleID uuid.UUID
		var plateNumber, vehicleName string
		var allowPersonal, allowExternal bool

		if parsedVeh, parseErr := uuid.Parse(strings.TrimSpace(req.VehicleID)); parseErr == nil {
			err = tx.QueryRow(ctx, `
SELECT id, plate_number, TRIM(brand || ' ' || model), allow_personal_trip, allow_external_driver
FROM flt_vehicles
WHERE tenant_id = $1 AND id = $2 AND is_active = TRUE AND status = 'AVAILABLE'
`, tenantID, parsedVeh).Scan(&vehicleID, &plateNumber, &vehicleName, &allowPersonal, &allowExternal)
			if err != nil {
				return errors.New("CONFLICT:Kendaraan pilihan sedang tidak tersedia. Pilih unit lain atau mode Otomatis.")
			}
		} else {
			err = tx.QueryRow(ctx, `
SELECT v.id, v.plate_number, TRIM(v.brand || ' ' || v.model), v.allow_personal_trip, v.allow_external_driver
FROM flt_vehicles v
WHERE v.tenant_id = $1
  AND v.is_active = TRUE
  AND v.status = 'AVAILABLE'
  AND ($2::uuid = '00000000-0000-0000-0000-000000000000'::uuid OR v.current_pool_id = $2)
  AND ($3 = FALSE OR v.allow_personal_trip = TRUE)
  AND ($4 = FALSE OR v.allow_external_driver = TRUE)
  AND NOT EXISTS (
      SELECT 1 FROM bkg_bookings b
      WHERE b.tenant_id = v.tenant_id
        AND b.vehicle_id = v.id
        AND b.status IN ('APPROVED', 'CHECKED_OUT')
        AND b.blocked_range && tstzrange($5::timestamptz, $6::timestamptz, '[)')
  )
ORDER BY v.ownership_type ASC, v.plate_number ASC
LIMIT 1
`, tenantID, poolID, tripPurpose == "PRIBADI", driverMode == "EXTERNAL_DRIVER",
				startTime.Add(-time.Duration(bufferMinutes)*time.Minute),
				endTime.Add(time.Duration(bufferMinutes)*time.Minute),
			).Scan(&vehicleID, &plateNumber, &vehicleName, &allowPersonal, &allowExternal)
			if err != nil {
				return errors.New("CONFLICT:Belum ada unit tersedia bebas bentrok pada jadwal tersebut. Silakan ubah jam atau hubungi Admin GA.")
			}
		}

		if tripPurpose == "PRIBADI" && !allowPersonal {
			return errors.New("VALIDATION:Unit yang dipilih tidak diizinkan untuk perjalanan PRIBADI (unit rental/khusus dinas).")
		}
		if driverMode == "EXTERNAL_DRIVER" && !allowExternal {
			return errors.New("VALIDATION:Unit yang dipilih tidak mengizinkan pengemudi eksternal.")
		}

		// Generate booking_code unik
		var seq int
		_ = tx.QueryRow(ctx, `SELECT COUNT(*) + 1 FROM bkg_bookings WHERE tenant_id = $1 AND created_at::date = CURRENT_DATE`, tenantID).Scan(&seq)
		bookingCode := fmt.Sprintf("BKG-%s-%04d", time.Now().Format("20060102"), seq)
		gateQR := "GP-" + bookingCode

		var waiverAt *time.Time
		if driverMode == "EXTERNAL_DRIVER" && req.WaiverAccepted {
			now := time.Now()
			waiverAt = &now
		}

		var bookingID uuid.UUID
		err = tx.QueryRow(ctx, `
INSERT INTO bkg_bookings (
tenant_id, booking_code, requester_id, vehicle_id,
driver_mode, trip_purpose, cost_center_code,
pickup_pool_id, return_pool_id, destination, passenger_count, notes,
start_time, end_time, blocked_range,
external_driver_name, external_driver_relation, external_driver_phone,
external_driver_license_no, waiver_accepted_at,
status, gate_pass_qr
) VALUES (
$1, $2, $3, $4,
$5, $6, NULLIF($7, ''),
NULLIF($8::uuid, '00000000-0000-0000-0000-000000000000'::uuid),
NULLIF($8::uuid, '00000000-0000-0000-0000-000000000000'::uuid),
$9, $10, NULLIF($11, ''),
$12, $13, tstzrange($14::timestamptz, $15::timestamptz, '[)'),
NULLIF($16, ''), NULLIF($17, ''), NULLIF($18, ''),
NULLIF($19, ''), $20,
'PENDING_APPROVAL', $21
)
RETURNING id
`,
			tenantID, bookingCode, empID, vehicleID,
			driverMode, tripPurpose, costCenter,
			poolID, req.Destination, req.PassengerCount, req.Notes,
			startTime, endTime,
			startTime.Add(-time.Duration(bufferMinutes)*time.Minute),
			endTime.Add(time.Duration(bufferMinutes)*time.Minute),
			req.ExternalDriverName, req.ExternalDriverRelation, req.ExternalDriverPhone,
			req.ExternalDriverLicense, waiverAt, gateQR,
		).Scan(&bookingID)
		if err != nil {
			var pgErr *pgconn.PgError
			if errors.As(err, &pgErr) && pgErr.Code == "23P01" {
				return errors.New("CONFLICT:Jadwal bentrok dengan peminjaman lain pada unit ini.")
			}
			return err
		}

		// Cek apakah unit sudah dipasangi hardware GPS
		var hasHwGPS bool
		_ = tx.QueryRow(ctx, `SELECT COALESCE(has_hardware_gps, FALSE) FROM flt_vehicle_tracker_config WHERE vehicle_id = $1`, vehicleID).Scan(&hasHwGPS)
		requiresGPS := hasHwGPS ||
			(driverMode == "INTERNAL_DRIVER" && pol.GPSTrackingRequiredInternalDriver) ||
			(driverMode != "INTERNAL_DRIVER" && pol.GPSTrackingRequiredSelfDrive)

		// Buat record bkg_sop_workflows
		_, err = tx.Exec(ctx, `
INSERT INTO bkg_sop_workflows (
tenant_id, booking_id, is_out_of_town, approval_track,
requires_gps_tracking, sop_stage
) VALUES ($1, $2, $3, $4, $5, 'REQUESTED')
`, tenantID, bookingID, req.IsOutOfTown, approvalTrack, requiresGPS)
		if err != nil {
			return err
		}

		// Buat antrean bkg_booking_approvals sesuai Risk-Based Routing
		var gaID uuid.UUID
		err = tx.QueryRow(ctx, `
SELECT id FROM emp_user
WHERE tenant_id = $1 AND status = 'ACTIVE' AND role IN ('ADMIN_GA', 'SUPER_ADMIN')
ORDER BY CASE WHEN role = 'ADMIN_GA' THEN 0 ELSE 1 END, created_at ASC
LIMIT 1
`, tenantID).Scan(&gaID)
		if err == nil {
			sla := time.Now().Add(4 * time.Hour)
			if approvalTrack == "TWO_STEP_SUPERVISOR_GA" && supID.Valid && supID.UUID != gaID {
				_, _ = tx.Exec(ctx, `
INSERT INTO bkg_booking_approvals (tenant_id, booking_id, step_order, approver_id, decision, sla_due_at)
VALUES ($1, $2, 1, $3, 'PENDING', $4), ($1, $2, 2, $5, 'PENDING', $6)
`, tenantID, bookingID, supID.UUID, sla, gaID, sla.Add(4*time.Hour))
			} else {
				_, _ = tx.Exec(ctx, `
INSERT INTO bkg_booking_approvals (tenant_id, booking_id, step_order, approver_id, decision, sla_due_at)
VALUES ($1, $2, 1, $3, 'PENDING', $4)
`, tenantID, bookingID, gaID, sla)
			}
		}

		// Terbitkan magic link status tracking
		rawTok, hashTok, tokErr := generateMagicToken()
		if tokErr == nil {
			_, _ = tx.Exec(ctx, `
INSERT INTO sys_magic_links (tenant_id, token_hash, purpose, user_id, booking_id, expires_at, created_by)
VALUES ($1, $2, 'STATUS_TRACKING', $3, $4, NOW() + INTERVAL '7 days', $3)
`, tenantID, hashTok, empID, bookingID)
		}

		writeAuditLog(ctx, tx, tenantID, "USER", &empID, "USER", "BOOKING", "PUBLIC_PORTAL_BOOKING_CREATED", "bkg_bookings", bookingID.String(), map[string]any{
			"booking_code":          bookingCode,
			"approval_track":        approvalTrack,
			"is_out_of_town":        req.IsOutOfTown,
			"requires_gps_tracking": requiresGPS,
			"plate_number":          plateNumber,
		}, "Pengajuan melalui Landing Page Web /book", "WEB")

		resp = PublicBookingSubmitResponse{
			BookingID:           bookingID,
			BookingCode:         bookingCode,
			Status:              "PENDING_APPROVAL",
			SOPStage:            "REQUESTED",
			ApprovalTrack:       approvalTrack,
			ApprovalTrackReason: trackReason,
			RequiresGPSTracking: requiresGPS,
			PlateNumber:         plateNumber,
			VehicleName:         vehicleName,
			TrackingURL:         "/book?tab=status&code=" + bookingCode,
			MagicToken:          rawTok,
		}
		return nil
	})
	if err != nil {
		msg := err.Error()
		switch {
		case strings.HasPrefix(msg, "FORBIDDEN:"):
			writeErr(w, http.StatusForbidden, "PORTAL_DISABLED", strings.TrimPrefix(msg, "FORBIDDEN:"))
		case strings.HasPrefix(msg, "NOT_FOUND:"):
			writeErr(w, http.StatusNotFound, "EMPLOYEE_NOT_FOUND", strings.TrimPrefix(msg, "NOT_FOUND:"))
		case strings.HasPrefix(msg, "VALIDATION:"):
			writeErr(w, http.StatusUnprocessableEntity, "VALIDATION_ERROR", strings.TrimPrefix(msg, "VALIDATION:"))
		case strings.HasPrefix(msg, "CONFLICT:"):
			writeErr(w, http.StatusConflict, "SCHEDULE_CONFLICT", strings.TrimPrefix(msg, "CONFLICT:"))
		default:
			writeErr(w, http.StatusInternalServerError, "SUBMIT_FAILED", msg)
		}
		return
	}

	writeOK(w, http.StatusCreated, "Pengajuan peminjaman berhasil dikirim.", resp)
}

func (h *Handler) queryWorkflowByFilter(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, whereSQL string, extraArgs ...any) ([]SOPWorkflowDetail, error) {
	pol, _ := loadSOPPolicy(ctx, tx, tenantID)
	keyTimeout := pol.KeyReturnTimeoutMinutes
	if keyTimeout <= 0 {
		keyTimeout = 30
	}

	args := make([]any, 0, 1+len(extraArgs))
	args = append(args, tenantID)
	args = append(args, extraArgs...)

	rows, err := tx.Query(ctx, `
SELECT b.id, b.booking_code, b.status::text,
       w.sop_stage, COALESCE(w.approval_track, 'FAST_TRACK_GA'),
       COALESCE(w.is_out_of_town, FALSE), COALESCE(w.requires_gps_tracking, FALSE),
       b.trip_purpose::text, b.driver_mode::text, b.destination,
       b.start_time, b.end_time,
       u.full_name, COALESCE(u.department, '-'), COALESCE(u.phone, ''),
       COALESCE(b.passenger_count, 1), COALESCE(pp.name, ''), COALESCE(rp.name, ''),
       COALESCE(b.notes, ''), COALESCE(b.override_reason, ''),
       COALESCE(du.full_name, ''),
       b.vehicle_id, v.plate_number, TRIM(v.brand || ' ' || v.model), v.qr_code, v.category::text, v.current_odometer_km,
       COALESCE(b.gate_pass_qr, b.booking_code),
       w.pre_checkout_completed_at, w.pre_checkout_odometer_km, w.pre_checkout_fuel_pct, w.pre_checkout_etoll_balance,
       w.gate_checkout_at, w.keys_handed_out_at,
       w.gate_returned_at, w.post_checkin_completed_at, w.post_checkin_odometer_km, w.post_checkin_fuel_pct, w.post_checkin_etoll_balance,
       w.keys_returned_at, w.last_telemetry_at, COALESCE(w.gps_offline_incidents_count, 0),
       COALESCE(b.is_emergency, FALSE), COALESCE(ack.ack_status, 'PENDING'),
       COALESCE(ack.confirmed_at, ack.appealed_at), COALESCE(ack.appeal_category, ''), COALESCE(ack.appeal_reason, '')
FROM bkg_bookings b
JOIN emp_user u ON u.id = b.requester_id
JOIN flt_vehicles v ON v.id = b.vehicle_id
LEFT JOIN sys_pools pp ON pp.id = b.pickup_pool_id AND pp.tenant_id = b.tenant_id
LEFT JOIN sys_pools rp ON rp.id = b.return_pool_id AND rp.tenant_id = b.tenant_id
LEFT JOIN emp_driver d ON d.id = b.internal_driver_id AND d.tenant_id = b.tenant_id
LEFT JOIN emp_user du ON du.id = d.user_id AND du.tenant_id = b.tenant_id
LEFT JOIN bkg_sop_workflows w ON w.booking_id = b.id AND w.tenant_id = b.tenant_id
LEFT JOIN ops_driver_acknowledgements ack
       ON ack.tenant_id = b.tenant_id
      AND ack.task_kind = 'POOL_BOOKING'
      AND ack.task_id = b.id
      AND ack.driver_user_id = d.user_id
WHERE b.tenant_id = $1 AND `+whereSQL+`
ORDER BY b.created_at DESC
LIMIT 50
`, args...)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	list := make([]SOPWorkflowDetail, 0)
	for rows.Next() {
		var d SOPWorkflowDetail
		var storedStage sql.NullString
		var preAt, gateOutAt, keysOutAt, gateRetAt, postAt, keysRetAt, lastTelAt sql.NullTime
		var preOdo, preFuel, postOdo, postFuel sql.NullInt32
		var preEtoll, postEtoll sql.NullFloat64
		var ackAt sql.NullTime

		if err := rows.Scan(
			&d.BookingID, &d.BookingCode, &d.BookingStatus,
			&storedStage, &d.ApprovalTrack,
			&d.IsOutOfTown, &d.RequiresGPSTracking,
			&d.TripPurpose, &d.DriverMode, &d.Destination,
			&d.StartTime, &d.EndTime,
			&d.RequesterName, &d.RequesterDepartment, &d.RequesterPhone,
			&d.PassengerCount, &d.PickupPoolName, &d.ReturnPoolName,
			&d.Notes, &d.OverrideReason,
			&d.InternalDriverName,
			&d.VehicleID, &d.PlateNumber, &d.VehicleName, &d.VehicleQRCode, &d.VehicleCategory, &d.LastOdometerKM,
			&d.GatePassQR,
			&preAt, &preOdo, &preFuel, &preEtoll,
			&gateOutAt, &keysOutAt,
			&gateRetAt, &postAt, &postOdo, &postFuel, &postEtoll,
			&keysRetAt, &lastTelAt, &d.GPSOfflineIncidentsCount,
			&d.IsEmergency, &d.DriverAckStatus, &ackAt, &d.DriverAppealCategory, &d.DriverAppealReason,
		); err != nil {
			return nil, err
		}
		if ackAt.Valid {
			t := ackAt.Time
			d.DriverAckAt = &t
		}

		d.KeyCustodyLocation = pol.KeyCustodyLocation
		d.KeyReturnTimeoutMinutes = keyTimeout
		d.SOPStage = resolveEffectiveSOPStage(d.BookingStatus, storedStage, preAt, gateRetAt, postAt, keysRetAt)

		if preAt.Valid {
			t := preAt.Time
			d.PreCheckoutCompletedAt = &t
		}
		if preOdo.Valid {
			v := int(preOdo.Int32)
			d.PreCheckoutOdometerKM = &v
		}
		if preFuel.Valid {
			v := int(preFuel.Int32)
			d.PreCheckoutFuelPct = &v
		}
		if preEtoll.Valid {
			v := preEtoll.Float64
			d.PreCheckoutEtollBalance = &v
		}
		if gateOutAt.Valid {
			t := gateOutAt.Time
			d.GateCheckoutAt = &t
		}
		if keysOutAt.Valid {
			t := keysOutAt.Time
			d.KeysHandedOutAt = &t
		}
		if gateRetAt.Valid {
			t := gateRetAt.Time
			d.GateReturnedAt = &t
		}
		if postAt.Valid {
			t := postAt.Time
			d.PostCheckinCompletedAt = &t
		}
		if postOdo.Valid {
			v := int(postOdo.Int32)
			d.PostCheckinOdometerKM = &v
		}
		if postFuel.Valid {
			v := int(postFuel.Int32)
			d.PostCheckinFuelPct = &v
		}
		if postEtoll.Valid {
			v := postEtoll.Float64
			d.PostCheckinEtollBalance = &v
		}
		if keysRetAt.Valid {
			t := keysRetAt.Time
			d.KeysReturnedAt = &t
		}
		if lastTelAt.Valid {
			t := lastTelAt.Time
			d.LastTelemetryAt = &t
		}

		// QR Gate Pass hanya tampil bila cek kondisi awal sudah tuntas (atau policy tidak mewajibkan)
		if (d.BookingStatus == "APPROVED" || d.BookingStatus == "CHECKED_OUT") && (preAt.Valid || !pol.RequirePreCheckoutInspection) {
			d.QRImageDataURL = makeQRDataURL(d.GatePassQR)
		}

		// Grace-time & Gate-return sequencing (SOP Enterprise)
		graceMin := pol.PreCheckoutGraceMinutes
		if graceMin < 0 {
			graceMin = 60
		}
		earliest := d.StartTime.Add(-time.Duration(graceMin) * time.Minute)
		wibLoc := time.FixedZone("WIB", 7*3600)
		d.PreCheckoutGraceMinutes = graceMin
		d.PreCheckoutEarliestAt = earliest
		if d.BookingStatus == "APPROVED" && !preAt.Valid {
			if d.IsEmergency {
				d.CanStartPreCheckout = true
			} else if d.DriverMode == "INTERNAL_DRIVER" && !strings.EqualFold(d.DriverAckStatus, "CONFIRMED") {
				d.CanStartPreCheckout = false
				d.PreCheckoutLockedReason = "Konfirmasi terima penugasan terlebih dahulu agar jadwal terkunci & masuk penjadwalan Anda."
			} else if isScheduledDayReached(d.StartTime, time.Now(), wibLoc) || !time.Now().Before(earliest) {
				d.CanStartPreCheckout = true
			} else {
				d.CanStartPreCheckout = false
				d.PreCheckoutLockedReason = fmt.Sprintf(
					"Terjadwalkan & terkunci — tombol Mulai Tugas aktif pada tanggal jadwal (%s).",
					d.StartTime.In(wibLoc).Format("02 Jan 2006"),
				)
			}
		}
		d.CanStartPostCheckin = d.BookingStatus == "CHECKED_OUT" && gateRetAt.Valid && !postAt.Valid

		// SOP Poin 1: Cek kondisi awal via Web hanya untuk SELF / EXTERNAL_DRIVER (INTERNAL_DRIVER via App Supir)
		d.CanDoPreCheckoutViaWeb = d.CanStartPreCheckout && d.DriverMode != "INTERNAL_DRIVER"
		d.CanDoPostCheckinViaWeb = d.CanStartPostCheckin && d.DriverMode != "INTERNAL_DRIVER"

		list = append(list, d)
	}

	// Optimasi N+1: muat seluruh template checklist tenant sekali saja lalu pasangkan di memori
	if len(list) > 0 {
		tmplByCat := make(map[string][]ChecklistItem)
		cRows, cErr := tx.Query(ctx, `
SELECT UPPER(vehicle_category::text), item_code, item_label, is_required
FROM ops_inspection_templates
WHERE tenant_id = $1
ORDER BY sort_order ASC
`, tenantID)
		if cErr == nil {
			for cRows.Next() {
				var cat string
				var ci ChecklistItem
				if scanErr := cRows.Scan(&cat, &ci.Code, &ci.Label, &ci.IsRequired); scanErr == nil {
					tmplByCat[cat] = append(tmplByCat[cat], ci)
				}
			}
			cRows.Close()
		}
		for i := range list {
			catKey := strings.ToUpper(list[i].VehicleCategory)
			if items, ok := tmplByCat[catKey]; ok {
				list[i].ChecklistItems = items
			} else {
				list[i].ChecklistItems = make([]ChecklistItem, 0)
			}
		}
	}

	return list, nil
}

func isScheduledDayReached(startTime, now time.Time, loc *time.Location) bool {
	s := startTime.In(loc)
	n := now.In(loc)
	startDay := s.Year()*10000 + int(s.Month())*100 + s.Day()
	nowDay := n.Year()*10000 + int(n.Month())*100 + n.Day()
	return nowDay >= startDay
}

// ListDriverTasks mengembalikan daftar tugas perjalanan INTERNAL_DRIVER aktif dalam 1 query (tanpa N+1).
func (h *Handler) ListDriverTasks(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	actorID, role, _ := actorFromReq(r)
	upperRole := strings.ToUpper(strings.TrimSpace(role))
	isAdmin := upperRole == "ADMIN_GA" || upperRole == "SUPER_ADMIN"
	scopeAll := isAdmin && (strings.EqualFold(r.URL.Query().Get("scope"), "all") || strings.EqualFold(r.URL.Query().Get("all"), "true") || actorID == nil)

	if actorID == nil && !isAdmin {
		writeErr(w, http.StatusUnauthorized, "UNAUTHORIZED", "Identitas supir (X-User-ID atau Bearer token) wajib diisi.")
		return
	}

	whereSQL := `b.driver_mode = 'INTERNAL_DRIVER' AND b.status IN ('APPROVED', 'CHECKED_OUT')`
	var extraArgs []any
	if !scopeAll && actorID != nil {
		whereSQL += ` AND d.user_id = $2`
		extraArgs = append(extraArgs, *actorID)
	}

	var items []SOPWorkflowDetail
	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		var qErr error
		items, qErr = h.queryWorkflowByFilter(ctx, tx, tenantID, whereSQL, extraArgs...)
		return qErr
	})
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "DRIVER_TASKS_FAILED", err.Error())
		return
	}

	// Urutkan CHECKED_OUT (aktif / menunggu inspeksi akhir) di atas, lalu start_time terdekat.
	sort.SliceStable(items, func(i, j int) bool {
		ri, rj := 1, 1
		if items[i].BookingStatus == "CHECKED_OUT" {
			ri = 0
		}
		if items[j].BookingStatus == "CHECKED_OUT" {
			rj = 0
		}
		if ri != rj {
			return ri < rj
		}
		return items[i].StartTime.Before(items[j].StartTime)
	})

	writeOK(w, http.StatusOK, "Daftar tugas perjalanan supir aktif.", items)
}

func (h *Handler) PublicBookingStatus(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusNotFound, "TENANT_NOT_FOUND", "Tenant tidak ditemukan.")
		return
	}

	q := strings.TrimSpace(r.URL.Query().Get("q"))
	if q == "" {
		q = strings.TrimSpace(r.URL.Query().Get("code"))
	}
	if q == "" {
		writeErr(w, http.StatusBadRequest, "QUERY_REQUIRED", "Masukkan Kode Booking, NIK, Email, atau No. WA.")
		return
	}

	var items []SOPWorkflowDetail
	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		// Coba cari persis berdasarkan booking_code atau gate_pass_qr dulu
		list, err := h.queryWorkflowByFilter(ctx, tx, tenantID, `(UPPER(b.booking_code) = UPPER($2) OR UPPER(COALESCE(b.gate_pass_qr, '')) = UPPER($2))`, q)
		if err != nil {
			return err
		}
		if len(list) > 0 {
			items = list
			return nil
		}

		// Jika tidak cocok kode booking, cari berdasarkan identitas karyawan HRIS
		empID, _, _, _, _, _, _, _, _, _, _, empErr := findEmployeeByIdentifier(ctx, tx, tenantID, q)
		if empErr != nil {
			items = make([]SOPWorkflowDetail, 0)
			return nil
		}
		items, err = h.queryWorkflowByFilter(ctx, tx, tenantID, `b.requester_id = $2`, empID)
		return err
	})
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "STATUS_LOOKUP_FAILED", err.Error())
		return
	}

	writeOK(w, http.StatusOK, "Status peminjaman berhasil dimuat.", items)
}

func (h *Handler) PublicPreCheckout(w http.ResponseWriter, r *http.Request) {
	var req PreCheckoutRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_JSON", "Payload tidak valid.")
		return
	}
	if strings.TrimSpace(req.BookingCode) == "" {
		writeErr(w, http.StatusBadRequest, "BOOKING_CODE_REQUIRED", "Kode booking wajib diisi.")
		return
	}
	if req.Channel == "" {
		req.Channel = "WEB_MAGIC_LINK"
	}

	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusNotFound, "TENANT_NOT_FOUND", "Tenant tidak ditemukan.")
		return
	}

	var bookingID uuid.UUID
	var requesterID uuid.UUID
	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		return tx.QueryRow(ctx, `
SELECT id, requester_id FROM bkg_bookings
WHERE tenant_id = $1 AND UPPER(booking_code) = UPPER($2)
`, tenantID, strings.TrimSpace(req.BookingCode)).Scan(&bookingID, &requesterID)
	})
	if err != nil {
		writeErr(w, http.StatusNotFound, "BOOKING_NOT_FOUND", "Kode booking tidak ditemukan.")
		return
	}

	h.executePreCheckout(w, r, tenantID, bookingID, &requesterID, "USER", "WEB", req)
}

func (h *Handler) PublicPostCheckin(w http.ResponseWriter, r *http.Request) {
	var req PostCheckinRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_JSON", "Payload tidak valid.")
		return
	}
	if strings.TrimSpace(req.BookingCode) == "" {
		writeErr(w, http.StatusBadRequest, "BOOKING_CODE_REQUIRED", "Kode booking wajib diisi.")
		return
	}

	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusNotFound, "TENANT_NOT_FOUND", "Tenant tidak ditemukan.")
		return
	}

	var bookingID uuid.UUID
	var requesterID uuid.UUID
	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		return tx.QueryRow(ctx, `
SELECT id, requester_id FROM bkg_bookings
WHERE tenant_id = $1 AND UPPER(booking_code) = UPPER($2)
`, tenantID, strings.TrimSpace(req.BookingCode)).Scan(&bookingID, &requesterID)
	})
	if err != nil {
		writeErr(w, http.StatusNotFound, "BOOKING_NOT_FOUND", "Kode booking tidak ditemukan.")
		return
	}

	h.executePostCheckin(w, r, tenantID, bookingID, &requesterID, "USER", "WEB", req)
}

// ============================================================================
// PROTECTED SOP WORKFLOW, SECURITY GATE & WATCHDOG ENDPOINTS (/api/v1/sop/...)
// ============================================================================

func (h *Handler) GetPolicies(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "X-Tenant-ID tidak valid.")
		return
	}
	var pol SOPPolicy
	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		pol, err = loadSOPPolicy(ctx, tx, tenantID)
		return err
	})
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "LOAD_POLICY_FAILED", err.Error())
		return
	}
	writeOK(w, http.StatusOK, "Kebijakan SOP v2.7 berhasil dimuat.", pol)
}

func (h *Handler) UpdatePolicies(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "X-Tenant-ID tidak valid.")
		return
	}
	actorID, role, platform := actorFromReq(r)
	if role != "SUPER_ADMIN" && role != "ADMIN_GA" {
		writeErr(w, http.StatusForbidden, "FORBIDDEN", "Hanya ADMIN_GA atau SUPER_ADMIN yang dapat mengubah kebijakan SOP.")
		return
	}

	var req SOPPolicy
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_JSON", "Payload kebijakan tidak valid.")
		return
	}
	if req.FastTrackMaxHours <= 0 {
		req.FastTrackMaxHours = 12
	}
	if req.GPSSilenceAlertMinutes <= 0 {
		req.GPSSilenceAlertMinutes = 10
	}
	if req.GPSViolationEscalationThreshold <= 0 {
		req.GPSViolationEscalationThreshold = 2
	}
	if req.KeyReturnTimeoutMinutes <= 0 {
		req.KeyReturnTimeoutMinutes = 30
	}
	if req.PreCheckoutGraceMinutes < 0 || req.PreCheckoutGraceMinutes > 720 {
		req.PreCheckoutGraceMinutes = 60
	}
	if req.KeyCustodyLocation == "" {
		req.KeyCustodyLocation = "SECURITY_POST"
	}

	var updated SOPPolicy
	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		_, err := tx.Exec(ctx, `
INSERT INTO sys_sop_policies (
tenant_id, fast_track_max_hours, fast_track_in_town_only,
require_pre_checkout_inspection,
gps_tracking_required_internal_driver,
gps_tracking_required_self_drive,
gps_silence_alert_minutes,
gps_violation_escalation_threshold,
key_custody_location,
key_return_timeout_minutes,
pre_checkout_grace_minutes,
public_booking_enabled,
updated_at
) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,NOW())
ON CONFLICT (tenant_id) DO UPDATE SET
fast_track_max_hours = EXCLUDED.fast_track_max_hours,
fast_track_in_town_only = EXCLUDED.fast_track_in_town_only,
require_pre_checkout_inspection = EXCLUDED.require_pre_checkout_inspection,
gps_tracking_required_internal_driver = EXCLUDED.gps_tracking_required_internal_driver,
gps_tracking_required_self_drive = EXCLUDED.gps_tracking_required_self_drive,
gps_silence_alert_minutes = EXCLUDED.gps_silence_alert_minutes,
gps_violation_escalation_threshold = EXCLUDED.gps_violation_escalation_threshold,
key_custody_location = EXCLUDED.key_custody_location,
key_return_timeout_minutes = EXCLUDED.key_return_timeout_minutes,
pre_checkout_grace_minutes = EXCLUDED.pre_checkout_grace_minutes,
public_booking_enabled = EXCLUDED.public_booking_enabled,
updated_at = NOW()
`, tenantID, req.FastTrackMaxHours, req.FastTrackInTownOnly,
			req.RequirePreCheckoutInspection, req.GPSTrackingRequiredInternalDriver,
			req.GPSTrackingRequiredSelfDrive, req.GPSSilenceAlertMinutes,
			req.GPSViolationEscalationThreshold, req.KeyCustodyLocation,
			req.KeyReturnTimeoutMinutes, req.PreCheckoutGraceMinutes,
			req.PublicBookingEnabled)
		if err != nil {
			return err
		}
		updated, err = loadSOPPolicy(ctx, tx, tenantID)
		if err == nil {
			writeAuditLog(ctx, tx, tenantID, "USER", actorID, role, "SYSTEM", "SOP_POLICY_UPDATED", "sys_sop_policies", tenantID.String(), updated, "Pembaruan kebijakan SOP v2.7", platform)
		}
		return err
	})
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "UPDATE_POLICY_FAILED", err.Error())
		return
	}
	writeOK(w, http.StatusOK, "Kebijakan SOP v2.7 diperbarui.", updated)
}

func (h *Handler) GetBookingWorkflow(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	bookingID, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_BOOKING_ID", "UUID booking tidak valid.")
		return
	}

	whereSQL := `b.id = $2`
	args := []any{bookingID}
	if meta, hasMeta := middleware.GetRequestMeta(ctx); hasMeta && middleware.IsDriverOnly(meta) {
		if meta.UserID == nil {
			writeErr(w, http.StatusForbidden, "FORBIDDEN", "Identitas supir wajib diisi untuk mengakses workflow ini.")
			return
		}
		whereSQL = `b.id = $2 AND (b.requester_id = $3 OR d.user_id = $3)`
		args = append(args, *meta.UserID)
	}

	var items []SOPWorkflowDetail
	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		items, err = h.queryWorkflowByFilter(ctx, tx, tenantID, whereSQL, args...)
		return err
	})
	if err != nil || len(items) == 0 {
		writeErr(w, http.StatusNotFound, "BOOKING_NOT_FOUND", "Workflow booking tidak ditemukan.")
		return
	}
	writeOK(w, http.StatusOK, "Detail workflow SOP booking.", items[0])
}

func (h *Handler) PreCheckout(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	bookingID, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_BOOKING_ID", "UUID booking tidak valid.")
		return
	}
	var req PreCheckoutRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_JSON", "Payload cek kondisi awal tidak valid.")
		return
	}
	actorID, role, platform := actorFromReq(r)
	if req.Channel == "" {
		if platform == "MOBILE" {
			req.Channel = "DRIVER_APP"
		} else {
			req.Channel = "WEB_PORTAL"
		}
	}
	h.executePreCheckout(w, r, tenantID, bookingID, actorID, role, platform, req)
}

func (h *Handler) executePreCheckout(w http.ResponseWriter, r *http.Request, tenantID, bookingID uuid.UUID, actorID *uuid.UUID, role, platform string, req PreCheckoutRequest) {
	if req.OdometerKM <= 0 {
		writeErr(w, http.StatusUnprocessableEntity, "ODOMETER_REQUIRED", "Odometer awal wajib diisi (> 0 km).")
		return
	}
	if req.FuelLevelPct < 0 || req.FuelLevelPct > 100 {
		writeErr(w, http.StatusUnprocessableEntity, "INVALID_FUEL", "Level BBM harus di antara 0–100%.")
		return
	}

	ctx := r.Context()
	var result SOPWorkflowDetail
	err := h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		var status, driverMode, bookingCode, overrideReason string
		var vehicleID uuid.UUID
		var startTime time.Time
		var isEmergency bool
		err := tx.QueryRow(ctx, `
SELECT status::text, driver_mode::text, booking_code, vehicle_id, start_time,
       COALESCE(is_emergency, FALSE), COALESCE(override_reason, '')
FROM bkg_bookings
WHERE tenant_id = $1 AND id = $2
`, tenantID, bookingID).Scan(&status, &driverMode, &bookingCode, &vehicleID, &startTime, &isEmergency, &overrideReason)
		if err != nil {
			return errors.New("NOT_FOUND:Booking tidak ditemukan.")
		}
		if status != "APPROVED" {
			return fmt.Errorf("CONFLICT:Cek kondisi awal hanya dapat dilakukan saat status APPROVED (saat ini: %s).", status)
		}

		// Poin 1 SOP: INTERNAL_DRIVER wajib dilakukan oleh Supir (DRIVER) / Admin GA / Super Admin
		if driverMode == "INTERNAL_DRIVER" && req.Channel == "WEB_MAGIC_LINK" && role == "USER" {
			return errors.New("FORBIDDEN:Untuk peminjaman dengan Supir Kantor, cek kondisi awal wajib diisi oleh Supir Aktual melalui Aplikasi Supir.")
		}

		pol, _ := loadSOPPolicy(ctx, tx, tenantID)
		graceMin := pol.PreCheckoutGraceMinutes
		if graceMin < 0 {
			graceMin = 60
		}
		earliest := startTime.Add(-time.Duration(graceMin) * time.Minute)
		wibLoc := time.FixedZone("WIB", 7*3600)

		if err := pkg.ValidateNoLocalDeviceMediaPath(req.PhotoURLs); err != nil {
			return fmt.Errorf("LOCAL_MEDIA:%s", err.Error())
		}
		prePinsJSON, pinErr := validateAndStripDamagePins(req.PreflightDamagePins)
		if pinErr != nil {
			return fmt.Errorf("LOCAL_MEDIA:%s", pinErr.Error())
		}

		trimmedNotes := strings.TrimSpace(req.Notes)
		isAdminActor := strings.EqualFold(role, "ADMIN_GA") || strings.EqualFold(role, "SUPER_ADMIN")
		if !isEmergency {
			if driverMode == "INTERNAL_DRIVER" && strings.EqualFold(role, "DRIVER") {
				var ackStatus string
				_ = tx.QueryRow(ctx, `
					SELECT COALESCE(ack.ack_status, 'PENDING')
					FROM bkg_bookings b
					LEFT JOIN emp_driver d ON d.id = b.internal_driver_id AND d.tenant_id = b.tenant_id
					LEFT JOIN ops_driver_acknowledgements ack
						ON ack.tenant_id = b.tenant_id
						AND ack.task_kind = 'POOL_BOOKING'
						AND ack.task_id = b.id
						AND ack.driver_user_id = d.user_id
					WHERE b.tenant_id = $1 AND b.id = $2
				`, tenantID, bookingID).Scan(&ackStatus)
				if !strings.EqualFold(ackStatus, "CONFIRMED") {
					return errors.New("CONFLICT:Konfirmasi terima penugasan terlebih dahulu agar status menjadi Terjadwalkan sebelum memulai tugas.")
				}
			}
			if !isScheduledDayReached(startTime, time.Now(), wibLoc) && time.Now().Before(earliest) {
				return fmt.Errorf("TOO_EARLY:Terjadwalkan — tugas baru dapat dimulai pada tanggal jadwal (%s).", startTime.In(wibLoc).Format("02 Jan 2006"))
			}
			if len(req.DocumentChecklist) > 0 {
				for _, ok := range req.DocumentChecklist {
					if !ok {
						return errors.New("DOCS_INCOMPLETE:Semua checklist kesiapan dokumen wajib dipastikan siap sebelum memulai perjalanan.")
					}
				}
			}
			if len(req.PhotoURLs) < 5 {
				return errors.New("PHOTOS_5_REQUIRED:Wajib melampirkan 5 foto kondisi kendaraan (Depan+Plat, Samping Kiri, Belakang+Plat, Samping Kanan, serta Odometer & BBM Bar) sebelum memulai perjalanan.")
			}
			if len(trimmedNotes) < 3 {
				return errors.New("NOTES_REQUIRED:Catatan tambahan kondisi kendaraan wajib diisi minimal 3 karakter sebelum memulai perjalanan.")
			}
			if req.PreflightDeclaration != nil && !*req.PreflightDeclaration {
				return errors.New("DECLARATION_REQUIRED:Pernyataan kelayakan jalan Pre-Flight wajib disetujui sebelum memulai perjalanan.")
			}
			if req.ReadyConfirmed != nil && !*req.ReadyConfirmed {
				return errors.New("READY_CONFIRM_REQUIRED:Centang konfirmasi memulai perjalanan setelah dokumen dan kondisi kendaraan lengkap.")
			}
			// Closed-loop open defects acknowledgement (required for non-admin drivers when open issues exist)
			if !isAdminActor && req.PreflightDeclaration != nil {
				openRows, oErr := tx.Query(ctx, `
					SELECT id::text, issue_number
					FROM ops_issues
					WHERE tenant_id = $1 AND vehicle_id = $2 AND status IN ('OPEN', 'TRIAGED', 'IN_WORK_ORDER')
				`, tenantID, vehicleID)
				if oErr == nil {
					ackSet := make(map[string]bool, len(req.AcknowledgedOpenIssueIDs))
					for _, id := range req.AcknowledgedOpenIssueIDs {
						ackSet[strings.ToLower(strings.TrimSpace(id))] = true
					}
					missing := make([]string, 0)
					for openRows.Next() {
						var oID, oNum string
						if sErr := openRows.Scan(&oID, &oNum); sErr == nil {
							if !ackSet[strings.ToLower(oID)] {
								missing = append(missing, oNum)
							}
						}
					}
					openRows.Close()
					if len(missing) > 0 {
						return fmt.Errorf("OPEN_DEFECTS_ACK:Wajib membaca & mencentang Acknowledge atas temuan aktif unit: %s", strings.Join(missing, ", "))
					}
				}
			}
		} else if len(req.PhotoURLs) < 1 {
			return errors.New("PHOTOS_1:Mode Break-Glass membutuhkan minimal 1 foto kondisi kendaraan.")
		}

		preDecl := false
		if req.PreflightDeclaration != nil {
			preDecl = *req.PreflightDeclaration
		} else if req.ReadyConfirmed == nil || *req.ReadyConfirmed {
			preDecl = true
		}
		ackJSON, _ := json.Marshal(func() []string {
			if req.AcknowledgedOpenIssueIDs == nil {
				return []string{}
			}
			return req.AcknowledgedOpenIssueIDs
		}())
		pencilSuspected := req.PreflightDurationSec != nil && *req.PreflightDurationSec > 0 && *req.PreflightDurationSec < 20

		storedPhotoURLs, pErr := h.persistInspectionPhotoURLs(ctx, tenantID, bookingCode, req.PhotoURLs, "PRE")
		if pErr != nil {
			return pErr
		}

		var hasHwGPS bool
		_ = tx.QueryRow(ctx, `SELECT COALESCE(has_hardware_gps, FALSE) FROM flt_vehicle_tracker_config WHERE vehicle_id = $1`, vehicleID).Scan(&hasHwGPS)
		requiresGPS := hasHwGPS ||
			(driverMode == "INTERNAL_DRIVER" && pol.GPSTrackingRequiredInternalDriver) ||
			(driverMode != "INTERNAL_DRIVER" && pol.GPSTrackingRequiredSelfDrive)

		mergedChecklist := make(map[string]any, len(req.Checklist)+len(req.DocumentChecklist)+3)
		for k, v := range req.Checklist {
			mergedChecklist[k] = v
		}
		for k, v := range req.DocumentChecklist {
			key := strings.ToUpper(strings.TrimSpace(k))
			if !strings.HasPrefix(key, "DOC_") {
				key = "DOC_" + key
			}
			mergedChecklist[key] = v
		}
		if trimmedNotes != "" {
			mergedChecklist["_notes"] = trimmedNotes
		}
		if len(req.DocumentChecklist) > 0 {
			mergedChecklist["_documents"] = req.DocumentChecklist
		}
		mergedChecklist["_ready_confirmed"] = req.ReadyConfirmed == nil || *req.ReadyConfirmed

		chkJSON, _ := json.Marshal(mergedChecklist)
		photoJSON, _ := json.Marshal(storedPhotoURLs)

		_, err = tx.Exec(ctx, `
INSERT INTO bkg_sop_workflows (
tenant_id, booking_id, requires_gps_tracking, sop_stage,
pre_checkout_by, pre_checkout_channel, pre_checkout_completed_at,
pre_checkout_odometer_km, pre_checkout_fuel_pct, pre_checkout_etoll_balance,
pre_checkout_checklist_json, pre_checkout_photo_urls,
preflight_duration_sec, preflight_declaration, preflight_declared_at,
acknowledged_open_issue_ids, preflight_damage_pins, updated_at
) VALUES ($1, $2, $3, 'PRECHECK_READY_FOR_GATE', $4, $5, NOW(), $6, $7, $8, $9::jsonb, $10::jsonb, $11, $12, CASE WHEN $12 THEN NOW() ELSE NULL END, $13::jsonb, $14::jsonb, NOW())
ON CONFLICT (tenant_id, booking_id) DO UPDATE SET
sop_stage = 'PRECHECK_READY_FOR_GATE',
pre_checkout_by = EXCLUDED.pre_checkout_by,
pre_checkout_channel = EXCLUDED.pre_checkout_channel,
pre_checkout_completed_at = NOW(),
pre_checkout_odometer_km = EXCLUDED.pre_checkout_odometer_km,
pre_checkout_fuel_pct = EXCLUDED.pre_checkout_fuel_pct,
pre_checkout_etoll_balance = EXCLUDED.pre_checkout_etoll_balance,
pre_checkout_checklist_json = EXCLUDED.pre_checkout_checklist_json,
pre_checkout_photo_urls = EXCLUDED.pre_checkout_photo_urls,
preflight_duration_sec = EXCLUDED.preflight_duration_sec,
preflight_declaration = EXCLUDED.preflight_declaration,
preflight_declared_at = EXCLUDED.preflight_declared_at,
acknowledged_open_issue_ids = EXCLUDED.acknowledged_open_issue_ids,
preflight_damage_pins = EXCLUDED.preflight_damage_pins,
updated_at = NOW()
`, tenantID, bookingID, requiresGPS, actorID, req.Channel,
			req.OdometerKM, req.FuelLevelPct, req.EtollBalance,
			string(chkJSON), string(photoJSON),
			req.PreflightDurationSec, preDecl, string(ackJSON), prePinsJSON)
		if err != nil {
			return err
		}

		// Pastikan gate_pass_qr terisi
		_, _ = tx.Exec(ctx, `
UPDATE bkg_bookings
SET gate_pass_qr = COALESCE(NULLIF(gate_pass_qr, ''), 'GP-' || booking_code), updated_at = NOW()
WHERE tenant_id = $1 AND id = $2
`, tenantID, bookingID)

		auditAction := "PRE_CHECKOUT_COMPLETED"
		auditReason := "Cek kondisi awal selesai; QR Gate Pass aktif"
		if isEmergency {
			auditAction = "BREAK_GLASS_PRE_CHECKOUT_COMPLETED"
			if strings.TrimSpace(overrideReason) != "" {
				auditReason = "Persiapan cepat Break-Glass: " + overrideReason
			} else {
				auditReason = "Persiapan cepat Break-Glass (bypass grace time)"
			}
		}

		writeAuditLog(ctx, tx, tenantID, "USER", actorID, role, "BOOKING", auditAction, "bkg_bookings", bookingID.String(), map[string]any{
			"booking_code":              bookingCode,
			"odometer_km":               req.OdometerKM,
			"fuel_pct":                  req.FuelLevelPct,
			"photos_count":              len(storedPhotoURLs),
			"documents_count":           len(req.DocumentChecklist),
			"notes":                     trimmedNotes,
			"ready_confirmed":           req.ReadyConfirmed == nil || *req.ReadyConfirmed,
			"preflight_duration_sec":    req.PreflightDurationSec,
			"preflight_declaration":     preDecl,
			"pencil_whipping_suspected": pencilSuspected,
			"channel":                   req.Channel,
			"is_emergency":              isEmergency,
		}, auditReason, platform)

		items, err := h.queryWorkflowByFilter(ctx, tx, tenantID, `b.id = $2`, bookingID)
		if err != nil || len(items) == 0 {
			return errors.New("gagal memuat ulang workflow booking")
		}
		result = items[0]
		result.PreflightDurationSec = req.PreflightDurationSec
		result.PreflightDeclaration = preDecl
		result.PencilWhippingSuspected = pencilSuspected
		return nil
	})
	if err != nil {
		msg := err.Error()
		switch {
		case strings.HasPrefix(msg, "NOT_FOUND:"):
			writeErr(w, http.StatusNotFound, "BOOKING_NOT_FOUND", strings.TrimPrefix(msg, "NOT_FOUND:"))
		case strings.HasPrefix(msg, "CONFLICT:"):
			writeErr(w, http.StatusConflict, "INVALID_BOOKING_STATUS", strings.TrimPrefix(msg, "CONFLICT:"))
		case strings.HasPrefix(msg, "FORBIDDEN:"):
			writeErr(w, http.StatusForbidden, "DRIVER_ONLY_PRECHECK", strings.TrimPrefix(msg, "FORBIDDEN:"))
		case strings.HasPrefix(msg, "TOO_EARLY:"):
			writeErr(w, http.StatusUnprocessableEntity, "PRE_CHECKOUT_TOO_EARLY", strings.TrimPrefix(msg, "TOO_EARLY:"))
		case strings.HasPrefix(msg, "DOCS_INCOMPLETE:"):
			writeErr(w, http.StatusUnprocessableEntity, "DOCUMENTS_INCOMPLETE", strings.TrimPrefix(msg, "DOCS_INCOMPLETE:"))
		case strings.HasPrefix(msg, "PHOTOS_5_REQUIRED:"):
			writeErr(w, http.StatusUnprocessableEntity, "PHOTOS_5_REQUIRED", strings.TrimPrefix(msg, "PHOTOS_5_REQUIRED:"))
		case strings.HasPrefix(msg, "NOTES_REQUIRED:"):
			writeErr(w, http.StatusUnprocessableEntity, "NOTES_REQUIRED", strings.TrimPrefix(msg, "NOTES_REQUIRED:"))
		case strings.HasPrefix(msg, "LOCAL_MEDIA:"):
			writeErr(w, http.StatusUnprocessableEntity, "LOCAL_MEDIA_PATH_FORBIDDEN", strings.TrimPrefix(msg, "LOCAL_MEDIA:"))
		case strings.HasPrefix(msg, "DECLARATION_REQUIRED:"):
			writeErr(w, http.StatusUnprocessableEntity, "PREFLIGHT_DECLARATION_REQUIRED", strings.TrimPrefix(msg, "DECLARATION_REQUIRED:"))
		case strings.HasPrefix(msg, "OPEN_DEFECTS_ACK:"):
			writeErr(w, http.StatusUnprocessableEntity, "OPEN_DEFECTS_ACK_REQUIRED", strings.TrimPrefix(msg, "OPEN_DEFECTS_ACK:"))
		case strings.HasPrefix(msg, "READY_CONFIRM_REQUIRED:"):
			writeErr(w, http.StatusUnprocessableEntity, "READY_CONFIRM_REQUIRED", strings.TrimPrefix(msg, "READY_CONFIRM_REQUIRED:"))
		case strings.HasPrefix(msg, "STORAGE_ERROR:"):
			writeErr(w, http.StatusBadGateway, "STORAGE_ERROR", strings.TrimPrefix(msg, "STORAGE_ERROR:"))
		case strings.HasPrefix(msg, "PHOTOS_1:"):
			writeErr(w, http.StatusUnprocessableEntity, "PHOTOS_REQUIRED", strings.TrimPrefix(msg, "PHOTOS_1:"))
		default:
			writeErr(w, http.StatusInternalServerError, "PRECHECK_FAILED", msg)
		}
		return
	}

	h.publishEvent(tenantID, "handover.pre_checkout", map[string]any{
		"booking_id":   result.BookingID,
		"booking_code": result.BookingCode,
		"plate_number": result.PlateNumber,
	})
	writeOK(w, http.StatusOK, "Cek kondisi awal tersimpan. QR Gate Pass siap dipindai di Pos Security.", result)
}

func (h *Handler) GateConfirmCheckout(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	actorID, role, platform := actorFromReq(r)
	if role != "SECURITY" && role != "ADMIN_GA" && role != "SUPER_ADMIN" {
		writeErr(w, http.StatusForbidden, "FORBIDDEN", "Hanya Pos Security / Admin GA yang berhak mengonfirmasi keluar gerbang.")
		return
	}

	var req GateConfirmCheckoutRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil || strings.TrimSpace(req.QRToken) == "" {
		writeErr(w, http.StatusBadRequest, "QR_REQUIRED", "Token QR Gate Pass wajib dipindai.")
		return
	}
	if !req.KeysHandedOver {
		writeErr(w, http.StatusUnprocessableEntity, "KEYS_NOT_CONFIRMED", "Centang konfirmasi serah terima Kunci + STNK + Kartu E-Toll sebelum membuka portal.")
		return
	}

	var result SOPWorkflowDetail
	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		pol, _ := loadSOPPolicy(ctx, tx, tenantID)
		token := strings.TrimSpace(req.QRToken)

		var bookingID, vehicleID uuid.UUID
		var status, bookingCode, driverMode string
		var preDone sql.NullTime
		err := tx.QueryRow(ctx, `
SELECT b.id, b.vehicle_id, b.status::text, b.booking_code, b.driver_mode::text, w.pre_checkout_completed_at
FROM bkg_bookings b
LEFT JOIN bkg_sop_workflows w ON w.booking_id = b.id AND w.tenant_id = b.tenant_id
WHERE b.tenant_id = $1
  AND (UPPER(COALESCE(b.gate_pass_qr, '')) = UPPER($2) OR UPPER(b.booking_code) = UPPER($2))
LIMIT 1
`, tenantID, token).Scan(&bookingID, &vehicleID, &status, &bookingCode, &driverMode, &preDone)
		if err != nil {
			if !errors.Is(err, pgx.ErrNoRows) {
				return err
			}
			// Fallback: penugasan supir non-pool (GP-DRV-... / DRV-...)
			var (
				daID, reqUserID                     uuid.UUID
				daCode, daStatus, vehicleNote       string
				dest, tripPurpose, driverName       string
				reqName, reqDept, reqPhone, daNotes string
				existingQR                          sql.NullString
				existingCheckoutAt                  sql.NullTime
				daStart, daEnd                      time.Time
			)
			daErr := tx.QueryRow(ctx, `
SELECT da.id, da.assignment_code, da.status, da.vehicle_note,
       da.destination, COALESCE(da.trip_purpose, 'OPERASIONAL'),
       da.start_time, da.end_time, COALESCE(da.notes, ''),
       da.gate_pass_qr, da.gate_checkout_at,
       du.full_name, da.requester_id, ru.full_name, COALESCE(ru.department, '-'), COALESCE(ru.phone, '')
FROM bkg_driver_assignments da
JOIN emp_driver d ON d.id = da.driver_id AND d.tenant_id = da.tenant_id
JOIN emp_user du ON du.id = d.user_id AND du.tenant_id = d.tenant_id
JOIN emp_user ru ON ru.id = da.requester_id AND ru.tenant_id = da.tenant_id
WHERE da.tenant_id = $1
  AND (UPPER(COALESCE(da.gate_pass_qr, '')) = UPPER($2) OR UPPER(da.assignment_code) = UPPER($2))
LIMIT 1
FOR UPDATE OF da
`, tenantID, token).Scan(
				&daID, &daCode, &daStatus, &vehicleNote,
				&dest, &tripPurpose,
				&daStart, &daEnd, &daNotes,
				&existingQR, &existingCheckoutAt,
				&driverName, &reqUserID, &reqName, &reqDept, &reqPhone,
			)
			if daErr != nil {
				return errors.New("NOT_FOUND:QR Gate Pass tidak ditemukan (pastikan kode GP-BKG-... atau GP-DRV-... benar).")
			}
			_ = reqUserID
			if daStatus == "SCHEDULED" {
				return errors.New("PRECHECK_REQUIRED:Supir belum menyelesaikan preflight & foto kendaraan serta memulai tugas. Tolak keluar hingga status IN_PROGRESS.")
			}
			if daStatus != "IN_PROGRESS" {
				return fmt.Errorf("CONFLICT:Status penugasan tidak sah untuk Check-Out (status saat ini: %s).", daStatus)
			}
			if existingCheckoutAt.Valid {
				wib := time.FixedZone("WIB", 7*3600)
				return fmt.Errorf("CONFLICT:Penugasan %s sudah Check-Out keluar pool pada %s WIB.", daCode, existingCheckoutAt.Time.In(wib).Format("02 Jan 2006 15:04"))
			}

			var gateQR string
			var checkoutAt time.Time
			if err := tx.QueryRow(ctx, `
UPDATE bkg_driver_assignments
SET gate_pass_qr = COALESCE(NULLIF(gate_pass_qr, ''), 'GP-' || assignment_code),
    gate_checkout_at = NOW(),
    gate_checkout_by = $3,
    gate_checkout_notes = NULLIF($4, ''),
    updated_at = NOW()
WHERE tenant_id = $1 AND id = $2
RETURNING gate_pass_qr, gate_checkout_at
`, tenantID, daID, actorID, strings.TrimSpace(req.Notes)).Scan(&gateQR, &checkoutAt); err != nil {
				return err
			}
			_ = existingQR

			writeAuditLog(ctx, tx, tenantID, "USER", actorID, role, "BOOKING", "GATE_CHECKOUT_CONFIRMED", "bkg_driver_assignments", daID.String(), map[string]any{
				"assignment_code":  daCode,
				"gate_pass_qr":     gateQR,
				"gate_checkout_at": checkoutAt,
				"vehicle_note":     vehicleNote,
				"driver_name":      driverName,
				"keys_handed_over": req.KeysHandedOver,
			}, req.Notes, platform)

			result = SOPWorkflowDetail{
				BookingID:           daID,
				BookingCode:         daCode,
				BookingStatus:       daStatus,
				SOPStage:            "CHECKED_OUT_ON_TRIP",
				TripPurpose:         tripPurpose,
				DriverMode:          "DRIVER_ASSIGNMENT",
				Destination:         dest,
				StartTime:           daStart,
				EndTime:             daEnd,
				RequesterName:       reqName,
				RequesterDepartment: reqDept,
				RequesterPhone:      reqPhone,
				Notes:               daNotes,
				InternalDriverName:  driverName,
				PlateNumber:         vehicleNote,
				VehicleName:         "Penugasan Non-Pool / Direksi",
				VehicleCategory:     "NON_POOL",
				GatePassQR:          gateQR,
				QRImageDataURL:      pkg.MakeQRDataURL(gateQR),
				GateCheckoutAt:      &checkoutAt,
				KeysHandedOutAt:     &checkoutAt,
			}
			return nil
		}
		if status != "APPROVED" {
			return fmt.Errorf("CONFLICT:Status booking tidak sah untuk Check-Out (status saat ini: %s).", status)
		}
		if pol.RequirePreCheckoutInspection && !preDone.Valid {
			return errors.New("PRECHECK_REQUIRED:Pengemudi belum menyelesaikan cek kondisi awal & foto kendaraan. Tolak keluar hingga cek kondisi selesai.")
		}

		// Ubah booking -> CHECKED_OUT dan unit -> IN_USE
		if _, err := tx.Exec(ctx, `UPDATE bkg_bookings SET status = 'CHECKED_OUT', updated_at = NOW() WHERE tenant_id = $1 AND id = $2`, tenantID, bookingID); err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, `UPDATE flt_vehicles SET status = 'IN_USE', updated_at = NOW() WHERE tenant_id = $1 AND id = $2`, tenantID, vehicleID); err != nil {
			return err
		}

		var hasHwGPS bool
		_ = tx.QueryRow(ctx, `SELECT COALESCE(has_hardware_gps, FALSE) FROM flt_vehicle_tracker_config WHERE vehicle_id = $1`, vehicleID).Scan(&hasHwGPS)
		requiresGPS := hasHwGPS ||
			(driverMode == "INTERNAL_DRIVER" && pol.GPSTrackingRequiredInternalDriver) ||
			(driverMode != "INTERNAL_DRIVER" && pol.GPSTrackingRequiredSelfDrive)

		_, err = tx.Exec(ctx, `
INSERT INTO bkg_sop_workflows (
tenant_id, booking_id, requires_gps_tracking, sop_stage,
gate_checkout_at, gate_checkout_by, keys_handed_out_at, last_telemetry_at, updated_at
) VALUES ($1, $2, $3, 'CHECKED_OUT_ON_TRIP', NOW(), $4, NOW(), NOW(), NOW())
ON CONFLICT (tenant_id, booking_id) DO UPDATE SET
requires_gps_tracking = EXCLUDED.requires_gps_tracking,
sop_stage = 'CHECKED_OUT_ON_TRIP',
gate_checkout_at = NOW(),
gate_checkout_by = EXCLUDED.gate_checkout_by,
keys_handed_out_at = NOW(),
last_telemetry_at = NOW(),
updated_at = NOW()
`, tenantID, bookingID, requiresGPS, actorID)
		if err != nil {
			return err
		}

		writeAuditLog(ctx, tx, tenantID, "USER", actorID, role, "BOOKING", "GATE_CHECKOUT_CONFIRMED", "bkg_bookings", bookingID.String(), map[string]any{
			"booking_code":          bookingCode,
			"keys_handed_over":      true,
			"requires_gps_tracking": requiresGPS,
		}, req.Notes, platform)

		items, err := h.queryWorkflowByFilter(ctx, tx, tenantID, `b.id = $2`, bookingID)
		if err != nil || len(items) == 0 {
			return errors.New("gagal memuat status akhir")
		}
		result = items[0]
		return nil
	})
	if err != nil {
		msg := err.Error()
		switch {
		case strings.HasPrefix(msg, "NOT_FOUND:"):
			writeErr(w, http.StatusNotFound, "QR_NOT_FOUND", strings.TrimPrefix(msg, "NOT_FOUND:"))
		case strings.HasPrefix(msg, "PRECHECK_REQUIRED:"):
			writeErr(w, http.StatusConflict, "PRECHECK_REQUIRED", strings.TrimPrefix(msg, "PRECHECK_REQUIRED:"))
		case strings.HasPrefix(msg, "CONFLICT:"):
			writeErr(w, http.StatusConflict, "INVALID_STATUS", strings.TrimPrefix(msg, "CONFLICT:"))
		case strings.HasPrefix(msg, "LOCAL_MEDIA:"):
			writeErr(w, http.StatusUnprocessableEntity, "LOCAL_MEDIA_PATH_FORBIDDEN", strings.TrimPrefix(msg, "LOCAL_MEDIA:"))
		case strings.HasPrefix(msg, "INVALID_CLEARANCE:"):
			writeErr(w, http.StatusUnprocessableEntity, "INVALID_CLEARANCE_STATUS", strings.TrimPrefix(msg, "INVALID_CLEARANCE:"))
		case strings.HasPrefix(msg, "GATE_RETURN_REQUIRED:"):
			writeErr(w, http.StatusConflict, "GATE_RETURN_REQUIRED", strings.TrimPrefix(msg, "GATE_RETURN_REQUIRED:"))
		case strings.HasPrefix(msg, "PHOTOS_5_REQUIRED:"):
			writeErr(w, http.StatusUnprocessableEntity, "PHOTOS_5_REQUIRED", strings.TrimPrefix(msg, "PHOTOS_5_REQUIRED:"))
		case strings.HasPrefix(msg, "NOTES_REQUIRED:"):
			writeErr(w, http.StatusUnprocessableEntity, "NOTES_REQUIRED", strings.TrimPrefix(msg, "NOTES_REQUIRED:"))
		case strings.HasPrefix(msg, "STORAGE_ERROR:"):
			writeErr(w, http.StatusBadGateway, "STORAGE_ERROR", strings.TrimPrefix(msg, "STORAGE_ERROR:"))
		default:
			writeErr(w, http.StatusInternalServerError, "CHECKOUT_FAILED", msg)
		}
		return
	}

	h.publishEvent(tenantID, "handover.checked_out", map[string]any{
		"booking_id":   result.BookingID,
		"booking_code": result.BookingCode,
		"plate_number": result.PlateNumber,
	})
	writeOK(w, http.StatusOK, "Check-Out gerbang & serah kunci berhasil dikonfirmasi. Kendaraan resmi keluar pool.", result)
}

func (h *Handler) GateScanReturn(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	actorID, role, platform := actorFromReq(r)
	if role != "SECURITY" && role != "ADMIN_GA" && role != "SUPER_ADMIN" {
		writeErr(w, http.StatusForbidden, "FORBIDDEN", "Hanya Pos Security / Admin GA yang dapat memindai kendaraan masuk gerbang.")
		return
	}

	var req GateScanReturnRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil || strings.TrimSpace(req.VehicleQRCode) == "" {
		writeErr(w, http.StatusBadRequest, "VEHICLE_QR_REQUIRED", "Pindai stiker QR permanen mobil (atau ketik plat nomor).")
		return
	}

	var result SOPWorkflowDetail
	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		code := strings.TrimSpace(req.VehicleQRCode)
		var bookingID uuid.UUID
		var bookingCode, plateNumber string
		err := tx.QueryRow(ctx, `
SELECT b.id, b.booking_code, v.plate_number
FROM bkg_bookings b
JOIN flt_vehicles v ON v.id = b.vehicle_id AND v.tenant_id = b.tenant_id
WHERE b.tenant_id = $1
  AND b.status = 'CHECKED_OUT'
  AND (
      UPPER(v.qr_code) = UPPER($2)
      OR UPPER(REPLACE(v.plate_number, ' ', '')) = UPPER(REPLACE($2, ' ', ''))
      OR UPPER(b.booking_code) = UPPER($2)
      OR UPPER(COALESCE(b.gate_pass_qr, '')) = UPPER($2)
  )
ORDER BY b.updated_at DESC
LIMIT 1
`, tenantID, code).Scan(&bookingID, &bookingCode, &plateNumber)
		if err != nil {
			return errors.New("NOT_FOUND:Tidak ditemukan perjalanan aktif (CHECKED_OUT) untuk stiker QR/plat kendaraan tersebut.")
		}

		_, err = tx.Exec(ctx, `
INSERT INTO bkg_sop_workflows (
tenant_id, booking_id, sop_stage, gate_returned_at, gate_returned_by, gate_return_qr_scanned, updated_at
) VALUES ($1, $2, 'RETURNED_AT_GATE', NOW(), $3, $4, NOW())
ON CONFLICT (tenant_id, booking_id) DO UPDATE SET
sop_stage = CASE
WHEN bkg_sop_workflows.post_checkin_completed_at IS NOT NULL THEN 'POSTCHECK_DONE_AWAITING_KEY'
ELSE 'RETURNED_AT_GATE'
END,
gate_returned_at = COALESCE(bkg_sop_workflows.gate_returned_at, NOW()),
gate_returned_by = EXCLUDED.gate_returned_by,
gate_return_qr_scanned = EXCLUDED.gate_return_qr_scanned,
updated_at = NOW()
`, tenantID, bookingID, actorID, code)
		if err != nil {
			return err
		}

		writeAuditLog(ctx, tx, tenantID, "USER", actorID, role, "BOOKING", "GATE_RETURN_SCANNED", "bkg_bookings", bookingID.String(), map[string]any{
			"booking_code": bookingCode,
			"plate_number": plateNumber,
			"scanned_code": code,
			"gps_stopped":  true,
		}, req.Notes, platform)

		items, err := h.queryWorkflowByFilter(ctx, tx, tenantID, `b.id = $2`, bookingID)
		if err != nil || len(items) == 0 {
			return errors.New("gagal memuat workflow setelah scan kembali")
		}
		result = items[0]
		return nil
	})
	if err != nil {
		if strings.HasPrefix(err.Error(), "NOT_FOUND:") {
			writeErr(w, http.StatusNotFound, "ACTIVE_TRIP_NOT_FOUND", strings.TrimPrefix(err.Error(), "NOT_FOUND:"))
			return
		}
		writeErr(w, http.StatusInternalServerError, "SCAN_RETURN_FAILED", err.Error())
		return
	}

	h.publishEvent(tenantID, "handover.returned_at_gate", map[string]any{
		"booking_id":   result.BookingID,
		"booking_code": result.BookingCode,
		"plate_number": result.PlateNumber,
	})
	writeOK(w, http.StatusOK, "Mobil tercatat masuk gerbang pool (GPS supir otomatis berhenti). Arahkan pengemudi isi inspeksi akhir di parkiran lalu serahkan kunci ke Pos Security.", result)
}

func (h *Handler) PostCheckin(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	bookingID, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_BOOKING_ID", "UUID booking tidak valid.")
		return
	}
	var req PostCheckinRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_JSON", "Payload inspeksi akhir tidak valid.")
		return
	}
	actorID, role, platform := actorFromReq(r)
	h.executePostCheckin(w, r, tenantID, bookingID, actorID, role, platform, req)
}

func (h *Handler) executePostCheckin(w http.ResponseWriter, r *http.Request, tenantID, bookingID uuid.UUID, actorID *uuid.UUID, role, platform string, req PostCheckinRequest) {
	if req.OdometerKM <= 0 {
		writeErr(w, http.StatusUnprocessableEntity, "ODOMETER_REQUIRED", "Odometer akhir wajib diisi.")
		return
	}
	if req.FuelLevelPct < 0 || req.FuelLevelPct > 100 {
		writeErr(w, http.StatusUnprocessableEntity, "INVALID_FUEL", "Level BBM akhir harus 0–100%.")
		return
	}

	ctx := r.Context()
	var result SOPWorkflowDetail
	err := h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		var status, bookingCode, plateNumber string
		var vehicleID uuid.UUID
		var preOdo sql.NullInt32
		var gateReturnedAt sql.NullTime
		err := tx.QueryRow(ctx, `
SELECT b.status::text, b.booking_code, b.vehicle_id, v.plate_number, w.pre_checkout_odometer_km, w.gate_returned_at
FROM bkg_bookings b
JOIN flt_vehicles v ON v.id = b.vehicle_id AND v.tenant_id = b.tenant_id
LEFT JOIN bkg_sop_workflows w ON w.booking_id = b.id AND w.tenant_id = b.tenant_id
WHERE b.tenant_id = $1 AND b.id = $2
`, tenantID, bookingID).Scan(&status, &bookingCode, &vehicleID, &plateNumber, &preOdo, &gateReturnedAt)
		if err != nil {
			return errors.New("NOT_FOUND:Booking tidak ditemukan.")
		}
		if status != "CHECKED_OUT" {
			return fmt.Errorf("CONFLICT:Inspeksi akhir hanya untuk perjalanan CHECKED_OUT (status saat ini: %s).", status)
		}
		if !gateReturnedAt.Valid {
			return errors.New("GATE_RETURN_REQUIRED:Inspeksi akhir hanya dapat diisi setelah Pos Security memindai kendaraan masuk gerbang pool.")
		}
		if preOdo.Valid && req.OdometerKM < int(preOdo.Int32) && strings.TrimSpace(req.OdometerOverrideReason) == "" {
			return fmt.Errorf("VALIDATION:Odometer akhir (%d km) tidak boleh lebih kecil dari odometer awal (%d km).", req.OdometerKM, preOdo.Int32)
		}
		clearance := strings.ToUpper(strings.TrimSpace(req.DriverClearanceStatus))
		if clearance == "" {
			clearance = "GO"
		}
		switch clearance {
		case "GO", "GO_WITH_DEFECT", "NO_GO":
		default:
			return errors.New("INVALID_CLEARANCE:driver_clearance_status harus GO, GO_WITH_DEFECT, atau NO_GO.")
		}
		if err := pkg.ValidateNoLocalDeviceMediaPath(req.PhotoURLs); err != nil {
			return fmt.Errorf("LOCAL_MEDIA:%s", err.Error())
		}
		postPinsJSON, pinErr := validateAndStripDamagePins(req.PostflightDamagePins)
		if pinErr != nil {
			return fmt.Errorf("LOCAL_MEDIA:%s", pinErr.Error())
		}

		trimmedNotes := strings.TrimSpace(req.Notes)
		if len(req.PhotoURLs) < 5 {
			return errors.New("PHOTOS_5_REQUIRED:Wajib melampirkan 5 foto kondisi akhir (Depan+Plat, Samping Kiri, Belakang+Plat, Samping Kanan, serta Odo & BBM Bar) saat menutup perjalanan.")
		}
		if len(trimmedNotes) < 3 {
			return errors.New("NOTES_REQUIRED:Catatan kondisi akhir / kejadian di jalan wajib diisi minimal 3 karakter sebelum menutup tugas.")
		}
		storedPhotoURLs, pErr := h.persistInspectionPhotoURLs(ctx, tenantID, bookingCode, req.PhotoURLs, "POST")
		if pErr != nil {
			return pErr
		}

		photoJSON, _ := json.Marshal(storedPhotoURLs)
		_, err = tx.Exec(ctx, `
INSERT INTO bkg_sop_workflows (
tenant_id, booking_id, sop_stage,
post_checkin_by, post_checkin_completed_at,
post_checkin_odometer_km, post_checkin_fuel_pct,
post_checkin_etoll_balance, post_checkin_photo_urls, post_checkin_notes,
driver_clearance_status, postflight_damage_pins, updated_at
) VALUES ($1, $2, 'POSTCHECK_DONE_AWAITING_KEY', $3, NOW(), $4, $5, $6, $7::jsonb, NULLIF($8, ''), $9, $10::jsonb, NOW())
ON CONFLICT (tenant_id, booking_id) DO UPDATE SET
sop_stage = 'POSTCHECK_DONE_AWAITING_KEY',
post_checkin_by = EXCLUDED.post_checkin_by,
post_checkin_completed_at = NOW(),
post_checkin_odometer_km = EXCLUDED.post_checkin_odometer_km,
post_checkin_fuel_pct = EXCLUDED.post_checkin_fuel_pct,
post_checkin_etoll_balance = EXCLUDED.post_checkin_etoll_balance,
post_checkin_photo_urls = EXCLUDED.post_checkin_photo_urls,
post_checkin_notes = EXCLUDED.post_checkin_notes,
driver_clearance_status = EXCLUDED.driver_clearance_status,
postflight_damage_pins = EXCLUDED.postflight_damage_pins,
updated_at = NOW()
`, tenantID, bookingID, actorID, req.OdometerKM, req.FuelLevelPct, req.EtollBalance, string(photoJSON), trimmedNotes, clearance, postPinsJSON)
		if err != nil {
			return err
		}

		melOut := &MELOutcome{
			ClearanceStatus:  clearance,
			ImpactedBookings: []ImpactedBookingSummary{},
			ActiveWarranties: []VehicleWarrantyInfo{},
		}
		if clearance == "GO_WITH_DEFECT" || clearance == "NO_GO" {
			odoVal := req.OdometerKM
			issID, issNo, _ := h.createIssueForPostFlightMEL(ctx, tx, tenantID, vehicleID, &bookingID, actorID, plateNumber, clearance, trimmedNotes, "", &odoVal, storedPhotoURLs)
			melOut.CreatedIssueID = issID
			melOut.CreatedIssueNumber = issNo
			melOut.ActiveWarranties = h.loadActiveWarrantiesForVehicle(ctx, tx, tenantID, vehicleID)
			if clearance == "NO_GO" {
				_, _ = tx.Exec(ctx, `UPDATE flt_vehicles SET status = 'MAINTENANCE', updated_at = NOW() WHERE tenant_id = $1 AND id = $2`, tenantID, vehicleID)
				melOut.VehicleLocked = true
				melOut.ImpactedBookings = loadImpactedBookings48h(ctx, tx, tenantID, vehicleID, bookingID)
				writeAuditLog(ctx, tx, tenantID, "USER", actorID, role, "BOOKING", "MEL_NO_GO_LOCKED", "flt_vehicles", vehicleID.String(), map[string]any{
					"booking_code":      bookingCode,
					"issue_number":      issNo,
					"impacted_count":    len(melOut.ImpactedBookings),
					"active_warranties": len(melOut.ActiveWarranties),
				}, trimmedNotes, platform)
			}
		}

		writeAuditLog(ctx, tx, tenantID, "USER", actorID, role, "BOOKING", "POST_CHECKIN_SUBMITTED", "bkg_bookings", bookingID.String(), map[string]any{
			"booking_code":            bookingCode,
			"odometer_km":             req.OdometerKM,
			"fuel_pct":                req.FuelLevelPct,
			"photos_count":            len(storedPhotoURLs),
			"driver_clearance_status": clearance,
			"created_issue_number":    melOut.CreatedIssueNumber,
			"notes":                   trimmedNotes,
		}, trimmedNotes, platform)

		items, err := h.queryWorkflowByFilter(ctx, tx, tenantID, `b.id = $2`, bookingID)
		if err != nil || len(items) == 0 {
			return errors.New("gagal memuat workflow setelah inspeksi akhir")
		}
		result = items[0]
		result.DriverClearanceStatus = clearance
		result.MELOutcome = melOut
		return nil
	})
	if err != nil {
		msg := err.Error()
		switch {
		case strings.HasPrefix(msg, "NOT_FOUND:"):
			writeErr(w, http.StatusNotFound, "BOOKING_NOT_FOUND", strings.TrimPrefix(msg, "NOT_FOUND:"))
		case strings.HasPrefix(msg, "VALIDATION:"):
			writeErr(w, http.StatusUnprocessableEntity, "INVALID_ODOMETER", strings.TrimPrefix(msg, "VALIDATION:"))
		case strings.HasPrefix(msg, "CONFLICT:"):
			writeErr(w, http.StatusConflict, "INVALID_STATUS", strings.TrimPrefix(msg, "CONFLICT:"))
		case strings.HasPrefix(msg, "LOCAL_MEDIA:"):
			writeErr(w, http.StatusUnprocessableEntity, "LOCAL_MEDIA_PATH_FORBIDDEN", strings.TrimPrefix(msg, "LOCAL_MEDIA:"))
		case strings.HasPrefix(msg, "INVALID_CLEARANCE:"):
			writeErr(w, http.StatusUnprocessableEntity, "INVALID_CLEARANCE_STATUS", strings.TrimPrefix(msg, "INVALID_CLEARANCE:"))
		case strings.HasPrefix(msg, "GATE_RETURN_REQUIRED:"):
			writeErr(w, http.StatusConflict, "GATE_RETURN_REQUIRED", strings.TrimPrefix(msg, "GATE_RETURN_REQUIRED:"))
		case strings.HasPrefix(msg, "PHOTOS_5_REQUIRED:"):
			writeErr(w, http.StatusUnprocessableEntity, "PHOTOS_5_REQUIRED", strings.TrimPrefix(msg, "PHOTOS_5_REQUIRED:"))
		case strings.HasPrefix(msg, "NOTES_REQUIRED:"):
			writeErr(w, http.StatusUnprocessableEntity, "NOTES_REQUIRED", strings.TrimPrefix(msg, "NOTES_REQUIRED:"))
		case strings.HasPrefix(msg, "STORAGE_ERROR:"):
			writeErr(w, http.StatusBadGateway, "STORAGE_ERROR", strings.TrimPrefix(msg, "STORAGE_ERROR:"))
		default:
			writeErr(w, http.StatusInternalServerError, "POSTCHECK_FAILED", msg)
		}
		return
	}

	h.publishEvent(tenantID, "handover.post_checkin", map[string]any{
		"booking_id":              result.BookingID,
		"booking_code":            result.BookingCode,
		"plate_number":            result.PlateNumber,
		"driver_clearance_status": result.DriverClearanceStatus,
	})
	writeOK(w, http.StatusOK, "Inspeksi akhir di parkiran tersimpan. Silakan serahkan Kunci, STNK & Kartu E-Toll ke Pos Security.", result)
}

func (h *Handler) ConfirmKeyReturn(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	actorID, role, platform := actorFromReq(r)
	if role != "SECURITY" && role != "ADMIN_GA" && role != "SUPER_ADMIN" {
		writeErr(w, http.StatusForbidden, "FORBIDDEN", "Hanya Pos Security / Admin GA yang berhak mengonfirmasi penerimaan kunci fisik.")
		return
	}
	bookingID, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_BOOKING_ID", "UUID booking tidak valid.")
		return
	}

	var req ConfirmKeyReturnRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_JSON", "Payload konfirmasi kunci tidak valid.")
		return
	}
	if !req.KeysReceived || !req.STNKReceived {
		writeErr(w, http.StatusUnprocessableEntity, "ITEMS_INCOMPLETE", "Konfirmasi penerimaan Kunci Utama dan STNK wajib dicentang sebelum menyelesaikan peminjaman.")
		return
	}

	var result SOPWorkflowDetail
	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		var vehicleID uuid.UUID
		var status, bookingCode, clearance string
		var postOdo sql.NullInt32
		err := tx.QueryRow(ctx, `
SELECT b.vehicle_id, b.status::text, b.booking_code, w.post_checkin_odometer_km, COALESCE(w.driver_clearance_status, 'GO')
FROM bkg_bookings b
LEFT JOIN bkg_sop_workflows w ON w.booking_id = b.id AND w.tenant_id = b.tenant_id
WHERE b.tenant_id = $1 AND b.id = $2
`, tenantID, bookingID).Scan(&vehicleID, &status, &bookingCode, &postOdo, &clearance)
		if err != nil {
			return errors.New("NOT_FOUND:Booking tidak ditemukan.")
		}
		if status != "CHECKED_OUT" && status != "CHECKED_IN" {
			return fmt.Errorf("CONFLICT:Status booking tidak sah untuk penutupan kunci (status saat ini: %s).", status)
		}

		// Tutup booking -> COMPLETED & kembalikan unit -> AVAILABLE (KADANG tetap MAINTENANCE jika MEL NO_GO)
		if _, err := tx.Exec(ctx, `UPDATE bkg_bookings SET status = 'COMPLETED', updated_at = NOW() WHERE tenant_id = $1 AND id = $2`, tenantID, bookingID); err != nil {
			return err
		}
		nextVehStatus := "AVAILABLE"
		if strings.EqualFold(clearance, "NO_GO") {
			nextVehStatus = "MAINTENANCE"
		}
		if postOdo.Valid && postOdo.Int32 > 0 {
			_, _ = tx.Exec(ctx, `
UPDATE flt_vehicles
SET status = $4, current_odometer_km = GREATEST(current_odometer_km, $3), updated_at = NOW()
WHERE tenant_id = $1 AND id = $2
`, tenantID, vehicleID, int(postOdo.Int32), nextVehStatus)
		} else {
			_, _ = tx.Exec(ctx, `
UPDATE flt_vehicles SET status = $3, updated_at = NOW()
WHERE tenant_id = $1 AND id = $2
`, tenantID, vehicleID, nextVehStatus)
		}

		_, err = tx.Exec(ctx, `
INSERT INTO bkg_sop_workflows (
tenant_id, booking_id, sop_stage, keys_returned_at, keys_received_by, updated_at
) VALUES ($1, $2, 'COMPLETED', NOW(), $3, NOW())
ON CONFLICT (tenant_id, booking_id) DO UPDATE SET
sop_stage = 'COMPLETED',
keys_returned_at = NOW(),
keys_received_by = EXCLUDED.keys_received_by,
updated_at = NOW()
`, tenantID, bookingID, actorID)
		if err != nil {
			return err
		}

		writeAuditLog(ctx, tx, tenantID, "USER", actorID, role, "BOOKING", "KEYS_RETURN_CONFIRMED_COMPLETED", "bkg_bookings", bookingID.String(), map[string]any{
			"booking_code":   bookingCode,
			"keys_received":  req.KeysReceived,
			"stnk_received":  req.STNKReceived,
			"etoll_received": req.EtollReceived,
		}, req.Notes, platform)

		items, err := h.queryWorkflowByFilter(ctx, tx, tenantID, `b.id = $2`, bookingID)
		if err != nil || len(items) == 0 {
			return errors.New("gagal memuat status akhir booking")
		}
		result = items[0]
		return nil
	})
	if err != nil {
		msg := err.Error()
		if strings.HasPrefix(msg, "NOT_FOUND:") {
			writeErr(w, http.StatusNotFound, "BOOKING_NOT_FOUND", strings.TrimPrefix(msg, "NOT_FOUND:"))
			return
		}
		if strings.HasPrefix(msg, "CONFLICT:") {
			writeErr(w, http.StatusConflict, "INVALID_STATUS", strings.TrimPrefix(msg, "CONFLICT:"))
			return
		}
		writeErr(w, http.StatusInternalServerError, "CONFIRM_KEY_FAILED", msg)
		return
	}

	h.publishEvent(tenantID, "handover.completed", map[string]any{
		"booking_id":   result.BookingID,
		"booking_code": result.BookingCode,
		"plate_number": result.PlateNumber,
	})
	writeOK(w, http.StatusOK, "Kunci, STNK & E-Toll diterima di Pos Security. Peminjaman selesai (COMPLETED) dan unit kembali AVAILABLE.", result)
}

func (h *Handler) TelemetryHeartbeat(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	actorID, role, platform := actorFromReq(r)

	var req TelemetryHeartbeatRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_JSON", "Payload telemetri tidak valid.")
		return
	}
	bookingID, err := uuid.Parse(strings.TrimSpace(req.BookingID))
	if err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_BOOKING_ID", "booking_id tidak valid.")
		return
	}
	evType := strings.ToUpper(strings.TrimSpace(req.EventType))
	if evType == "" {
		evType = "PING"
	}

	excusedCount := 0
	ingested := 0
	shouldStopGPS := false
	sopStage := ""
	bookingStatus := ""
	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		var vehicleID, requesterID uuid.UUID
		var internalDriverUserID uuid.NullUUID
		var rawStage sql.NullString
		var preAt, gateRetAt, postAt, keysRetAt sql.NullTime
		err := tx.QueryRow(ctx, `
SELECT b.vehicle_id, b.requester_id, d.user_id,
       b.status::text, w.sop_stage,
       w.pre_checkout_completed_at, w.gate_returned_at, w.post_checkin_completed_at, w.keys_returned_at
FROM bkg_bookings b
LEFT JOIN emp_driver d ON d.id = b.internal_driver_id AND d.tenant_id = b.tenant_id
LEFT JOIN bkg_sop_workflows w ON w.booking_id = b.id AND w.tenant_id = b.tenant_id
WHERE b.tenant_id = $1 AND b.id = $2
`, tenantID, bookingID).Scan(
			&vehicleID, &requesterID, &internalDriverUserID,
			&bookingStatus, &rawStage,
			&preAt, &gateRetAt, &postAt, &keysRetAt,
		)
		if err != nil {
			return errors.New("NOT_FOUND:Booking tidak ditemukan.")
		}

		sopStage = resolveEffectiveSOPStage(bookingStatus, rawStage, preAt, gateRetAt, postAt, keysRetAt)
		if bookingStatus != "CHECKED_OUT" ||
			gateRetAt.Valid ||
			keysRetAt.Valid ||
			sopStage == "RETURNED_AT_GATE" ||
			sopStage == "POSTCHECK_DONE_AWAITING_KEY" ||
			sopStage == "COMPLETED" {
			// SOP Poin 5 & 6 + Privasi UU PDP: berhenti catat telemetri/pelanggaran segera setelah mobil masuk gerbang.
			shouldStopGPS = true
			return nil
		}

		subjectUserID := requesterID
		if internalDriverUserID.Valid {
			subjectUserID = internalDriverUserID.UUID
		}

		// Jika perangkat mengirim sinyal GPS dimatikan / izin dicabut -> catat pelanggaran instan
		if evType == "GPS_DISABLED" || evType == "PERMISSION_REVOKED" {
			vType := "GPS_DISABLED_BY_USER"
			if evType == "PERMISSION_REVOKED" {
				vType = "PERMISSION_REVOKED"
			}
			_, _ = tx.Exec(ctx, `
INSERT INTO aud_user_compliance_logs (
tenant_id, user_id, booking_id, vehicle_id,
violation_type, severity, silence_minutes, last_lat, last_lon, audit_status
) VALUES ($1, $2, $3, $4, $5, 'HIGH', 0, $6, $7, 'OPEN')
`, tenantID, subjectUserID, bookingID, vehicleID, vType, req.Latitude, req.Longitude)

			_, _ = tx.Exec(ctx, `
UPDATE bkg_sop_workflows
SET gps_offline_incidents_count = gps_offline_incidents_count + 1, updated_at = NOW()
WHERE tenant_id = $1 AND booking_id = $2
`, tenantID, bookingID)

			writeAuditLog(ctx, tx, tenantID, "USER", actorID, role, "GEOFENCE", vType, "bkg_bookings", bookingID.String(), map[string]any{
				"subject_user_id": subjectUserID,
				"latitude":        req.Latitude,
				"longitude":       req.Longitude,
			}, "Perangkat pengemudi menonaktifkan GPS/izin lokasi selama perjalanan aktif", platform)
			return nil
		}

		// Ingest titik tunggal atau batch backfill
		points := req.Points
		if len(points) == 0 && (req.Latitude != 0 || req.Longitude != 0) {
			points = []TelemetryPoint{{
				Latitude:   req.Latitude,
				Longitude:  req.Longitude,
				SpeedKMH:   req.SpeedKMH,
				Heading:    req.Heading,
				RecordedAt: time.Now(),
			}}
		}

		for _, pt := range points {
			recAt := pt.RecordedAt
			if recAt.IsZero() {
				recAt = time.Now()
			}
			_, insErr := tx.Exec(ctx, `
INSERT INTO geo_telemetry_locations (
tenant_id, vehicle_id, booking_id, source,
position, speed_kmh, heading, recorded_at
) VALUES (
$1, $2, $3, 'MOBILE_GPS',
ST_SetSRID(ST_MakePoint($4, $5), 4326)::geography,
$6, $7, $8
)
`, tenantID, vehicleID, bookingID, pt.Longitude, pt.Latitude, pt.SpeedKMH, pt.Heading, recAt)
			if insErr == nil {
				ingested++
			}
			bat := pt.BatteryLevel
			if bat == nil {
				bat = req.BatteryLevel
			}
			chg := pt.IsCharging
			if chg == nil {
				chg = req.IsCharging
			}
			mock := pt.IsMockLocation
			if mock == nil {
				mock = req.IsMockLocation
			}
			h.updateWorkflowTelemetryStep(ctx, tx, tenantID, bookingID, pt.SpeedKMH, bat, chg, mock, recAt, actorID, role, platform)
		}

		_, _ = tx.Exec(ctx, `
UPDATE bkg_sop_workflows
SET last_telemetry_at = NOW(), updated_at = NOW()
WHERE tenant_id = $1 AND booking_id = $2
`, tenantID, bookingID)

		// Jika ini BACKFILL dari offline queue (area blank spot), ubah OPEN GPS_SIGNAL_LOST_10M -> AUTO_VERIFIED_BLANK_SPOT
		if evType == "BACKFILL" && ingested > 0 {
			tag, upErr := tx.Exec(ctx, `
UPDATE aud_user_compliance_logs
SET audit_status = 'AUTO_VERIFIED_BLANK_SPOT',
    resolved_at = NOW(),
    review_notes = 'Otomatis diverifikasi sebagai area blank spot berdasarkan backfill antrean GPS offline.'
WHERE tenant_id = $1
  AND booking_id = $2
  AND violation_type = 'GPS_SIGNAL_LOST_10M'
  AND audit_status = 'OPEN'
`, tenantID, bookingID)
			if upErr == nil {
				excusedCount = int(tag.RowsAffected())
			}
		}
		return nil
	})
	if err != nil {
		if strings.HasPrefix(err.Error(), "NOT_FOUND:") {
			writeErr(w, http.StatusNotFound, "BOOKING_NOT_FOUND", strings.TrimPrefix(err.Error(), "NOT_FOUND:"))
			return
		}
		writeErr(w, http.StatusInternalServerError, "TELEMETRY_FAILED", err.Error())
		return
	}

	msg := "Heartbeat telemetri diproses."
	if shouldStopGPS {
		msg = "Perjalanan telah masuk gerbang atau selesai. Hentikan pelacakan GPS perangkat segera."
	}
	writeOK(w, http.StatusOK, msg, map[string]any{
		"event_type":         evType,
		"points_ingested":    ingested,
		"blank_spot_excused": excusedCount,
		"should_stop_gps":    shouldStopGPS,
		"sop_stage":          sopStage,
		"booking_status":     bookingStatus,
	})
}

func (h *Handler) GetUserCompliance(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	userID, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_USER_ID", "UUID user tidak valid.")
		return
	}

	var summary ComplianceSummary
	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		pol, _ := loadSOPPolicy(ctx, tx, tenantID)
		summary, err = loadComplianceSummary(ctx, tx, tenantID, userID, pol.GPSViolationEscalationThreshold)
		return err
	})
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "COMPLIANCE_FAILED", err.Error())
		return
	}
	writeOK(w, http.StatusOK, "Ringkasan kepatuhan 90 hari berhasil dimuat.", summary)
}

func (h *Handler) ClarifyCompliance(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	logID, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_ID", "UUID log kepatuhan tidak valid.")
		return
	}
	var req ClarifyComplianceRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil || strings.TrimSpace(req.Explanation) == "" {
		writeErr(w, http.StatusBadRequest, "EXPLANATION_REQUIRED", "Klarifikasi/alasan wajib diisi.")
		return
	}
	actorID, role, platform := actorFromReq(r)

	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		tag, err := tx.Exec(ctx, `
UPDATE aud_user_compliance_logs
SET user_explanation = $3
WHERE tenant_id = $1 AND id = $2
`, tenantID, logID, strings.TrimSpace(req.Explanation))
		if err != nil {
			return err
		}
		if tag.RowsAffected() == 0 {
			return pgx.ErrNoRows
		}
		writeAuditLog(ctx, tx, tenantID, "USER", actorID, role, "GEOFENCE", "COMPLIANCE_CLARIFICATION_SUBMITTED", "aud_user_compliance_logs", logID.String(), map[string]any{
			"explanation": req.Explanation,
		}, req.Explanation, platform)
		return nil
	})
	if errors.Is(err, pgx.ErrNoRows) {
		writeErr(w, http.StatusNotFound, "LOG_NOT_FOUND", "Catatan kepatuhan tidak ditemukan.")
		return
	}
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "CLARIFY_FAILED", err.Error())
		return
	}
	writeOK(w, http.StatusOK, "Klarifikasi berhasil dikirim untuk ditinjau Admin GA.", nil)
}

func (h *Handler) ReviewCompliance(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	actorID, role, platform := actorFromReq(r)
	if role != "ADMIN_GA" && role != "SUPER_ADMIN" {
		writeErr(w, http.StatusForbidden, "FORBIDDEN", "Hanya ADMIN_GA atau SUPER_ADMIN yang dapat memutus status audit kepatuhan.")
		return
	}
	logID, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_ID", "UUID log kepatuhan tidak valid.")
		return
	}
	var req ReviewComplianceRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_JSON", "Payload review tidak valid.")
		return
	}
	st := strings.ToUpper(strings.TrimSpace(req.AuditStatus))
	if st != "VALID_VIOLATION" && st != "EXCUSED" {
		writeErr(w, http.StatusBadRequest, "INVALID_STATUS", "audit_status harus VALID_VIOLATION atau EXCUSED.")
		return
	}

	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		tag, err := tx.Exec(ctx, `
UPDATE aud_user_compliance_logs
SET audit_status = $3,
    reviewed_by = $4,
    reviewed_at = NOW(),
    review_notes = NULLIF($5, '')
WHERE tenant_id = $1 AND id = $2
`, tenantID, logID, st, actorID, strings.TrimSpace(req.ReviewNotes))
		if err != nil {
			return err
		}
		if tag.RowsAffected() == 0 {
			return pgx.ErrNoRows
		}
		writeAuditLog(ctx, tx, tenantID, "USER", actorID, role, "GEOFENCE", "COMPLIANCE_REVIEWED", "aud_user_compliance_logs", logID.String(), map[string]any{
			"audit_status": st,
			"review_notes": req.ReviewNotes,
		}, req.ReviewNotes, platform)
		return nil
	})
	if errors.Is(err, pgx.ErrNoRows) {
		writeErr(w, http.StatusNotFound, "LOG_NOT_FOUND", "Catatan kepatuhan tidak ditemukan.")
		return
	}
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "REVIEW_FAILED", err.Error())
		return
	}
	writeOK(w, http.StatusOK, "Keputusan review kepatuhan berhasil disimpan.", map[string]any{"audit_status": st})
}

func (h *Handler) CreateMagicLink(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	actorID, _, _ := actorFromReq(r)

	var req CreateMagicLinkRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_JSON", "Payload magic link tidak valid.")
		return
	}
	purpose := strings.ToUpper(strings.TrimSpace(req.Purpose))
	if purpose == "" {
		purpose = "PUBLIC_BOOKING"
	}
	expMin := req.ExpiresMinutes
	if expMin <= 0 {
		expMin = 60
	}

	rawTok, hashTok, err := generateMagicToken()
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "TOKEN_GEN_FAILED", err.Error())
		return
	}

	var bkgID *uuid.UUID
	if parsed, err := uuid.Parse(strings.TrimSpace(req.BookingID)); err == nil {
		bkgID = &parsed
	}
	var targetUID *uuid.UUID
	if parsed, err := uuid.Parse(strings.TrimSpace(req.UserID)); err == nil {
		targetUID = &parsed
	}

	expAt := time.Now().Add(time.Duration(expMin) * time.Minute)
	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		_, err := tx.Exec(ctx, `
INSERT INTO sys_magic_links (tenant_id, token_hash, purpose, user_id, booking_id, expires_at, created_by)
VALUES ($1, $2, $3, $4, $5, $6, $7)
`, tenantID, hashTok, purpose, targetUID, bkgID, expAt, actorID)
		return err
	})
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "MAGIC_LINK_FAILED", err.Error())
		return
	}

	urlPath := "/book?token=" + rawTok
	if purpose == "PRE_CHECKOUT" || purpose == "POST_CHECKIN" || purpose == "STATUS_TRACKING" {
		urlPath = "/book?tab=status&token=" + rawTok
	}
	writeOK(w, http.StatusCreated, "Magic link berhasil dibuat.", map[string]any{
		"token":      rawTok,
		"purpose":    purpose,
		"url_path":   urlPath,
		"expires_at": expAt,
	})
}
