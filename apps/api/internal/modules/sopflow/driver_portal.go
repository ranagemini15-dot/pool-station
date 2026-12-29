package sopflow

import (
	"bytes"
	"context"
	"database/sql"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"pool-station/api/internal/pkg"
	"pool-station/api/internal/pkg/storage"
)

const (
	maxReceiptUploadBytes = 8 << 20 // 8 MB
	receiptURLPrefix      = "/pool/report/image/"
)

// DriverNotificationItem represents a row in sys_driver_notifications.
type DriverNotificationItem struct {
	ID          uuid.UUID  `json:"id"`
	NotifType   string     `json:"notif_type"`
	TaskKind    *string    `json:"task_kind,omitempty"`
	TaskID      *uuid.UUID `json:"task_id,omitempty"`
	Title       string     `json:"title"`
	Body        string     `json:"body"`
	RequiresAck bool       `json:"requires_ack"`
	IsRead      bool       `json:"is_read"`
	ReadAt      *time.Time `json:"read_at,omitempty"`
	CreatedAt   time.Time  `json:"created_at"`
}

// DriverHrisScheduleItem represents a row in emp_driver_schedules for the unified driver schedule.
type DriverHrisScheduleItem struct {
	ID           uuid.UUID `json:"id"`
	ScheduleType string    `json:"schedule_type"`
	StartTime    time.Time `json:"start_time"`
	EndTime      time.Time `json:"end_time"`
	Notes        string    `json:"notes,omitempty"`
	Source       string    `json:"source"`
}

// DriverAssignmentScheduleItem represents a non-pool driver assignment enriched with ack/appeal info.
type DriverAssignmentScheduleItem struct {
	ID                   uuid.UUID  `json:"id"`
	AssignmentCode       string     `json:"assignment_code"`
	DriverID             uuid.UUID  `json:"driver_id"`
	DriverName           string     `json:"driver_name"`
	RequesterName        string     `json:"requester_name"`
	RequesterDepartment  string     `json:"requester_department,omitempty"`
	RequesterPhone       string     `json:"requester_phone,omitempty"`
	AssignedByName       string     `json:"assigned_by_name,omitempty"`
	AssignmentType       string     `json:"assignment_type"`
	VehicleNote          string     `json:"vehicle_note"`
	Destination          string     `json:"destination"`
	TripPurpose          string     `json:"trip_purpose,omitempty"`
	StartTime            time.Time  `json:"start_time"`
	EndTime              time.Time  `json:"end_time"`
	Status               string     `json:"status"`
	Notes                string     `json:"notes,omitempty"`
	DriverAckStatus      string     `json:"driver_ack_status"`
	DriverAckAt          *time.Time `json:"driver_ack_at,omitempty"`
	DriverAppealCategory string     `json:"driver_appeal_category,omitempty"`
	DriverAppealReason   string     `json:"driver_appeal_reason,omitempty"`
	GatePassQR           string     `json:"gate_pass_qr,omitempty"`
	QRImageDataURL       string     `json:"qr_image_data_url,omitempty"`
	GateCheckoutAt       *time.Time `json:"gate_checkout_at,omitempty"`
	GateCheckoutByName   string     `json:"gate_checkout_by_name,omitempty"`
	GateReturnedAt       *time.Time `json:"gate_returned_at,omitempty"`
}

// DriverExpenseReportItem represents a row in ops_driver_expense_reports.
type DriverExpenseReportItem struct {
	ID                 uuid.UUID  `json:"id"`
	TaskKind           string     `json:"task_kind"`
	BookingID          *uuid.UUID `json:"booking_id,omitempty"`
	DriverAssignmentID *uuid.UUID `json:"driver_assignment_id,omitempty"`
	TripExpenseID      *uuid.UUID `json:"trip_expense_id,omitempty"`
	TaskCode           string     `json:"task_code"`
	TaskLabel          string     `json:"task_label"`
	ReporterName       string     `json:"reporter_name,omitempty"`
	ReporterRole       string     `json:"reporter_role,omitempty"`
	DriverName         string     `json:"driver_name,omitempty"`
	ExpenseCategory    string     `json:"expense_category"`
	Amount             float64    `json:"amount"`
	Liters             *float64   `json:"liters,omitempty"`
	FuelTypeCode       *string    `json:"fuel_type_code,omitempty"`
	UnitPricePerLiter  *float64   `json:"unit_price_per_liter,omitempty"`
	IsFullTank         bool       `json:"is_full_tank"`
	MerchantName       string     `json:"merchant_name,omitempty"`
	Description        string     `json:"description,omitempty"`
	ReceiptImageURL    string     `json:"receipt_image_url"`
	BilledTo           string     `json:"billed_to"`
	Status             string     `json:"status"`
	ExpenseDate        time.Time  `json:"expense_date"`
	CreatedAt          time.Time  `json:"created_at"`
	UpdatedAt          time.Time  `json:"updated_at"`
}

type AppealTaskRequest struct {
	Category string `json:"category"`
	Reason   string `json:"reason"`
}

type CreateDriverExpenseRequest struct {
	TaskKind           string     `json:"task_kind"`
	BookingID          *uuid.UUID `json:"booking_id,omitempty"`
	DriverAssignmentID *uuid.UUID `json:"driver_assignment_id,omitempty"`
	ExpenseCategory    string     `json:"expense_category"`
	Amount             float64    `json:"amount"`
	Liters             *float64   `json:"liters,omitempty"`
	FuelTypeCode       *string    `json:"fuel_type_code,omitempty"`
	UnitPricePerLiter  *float64   `json:"unit_price_per_liter,omitempty"`
	IsFullTank         bool       `json:"is_full_tank"`
	MerchantName       string     `json:"merchant_name,omitempty"`
	Description        string     `json:"description,omitempty"`
	ReceiptImageURL    string     `json:"receipt_image_url"`
	BilledTo           string     `json:"billed_to,omitempty"`
	ExpenseDate        *time.Time `json:"expense_date,omitempty"`
}

type UpdateDriverExpenseRequest struct {
	ExpenseCategory   *string    `json:"expense_category,omitempty"`
	Amount            *float64   `json:"amount,omitempty"`
	Liters            *float64   `json:"liters,omitempty"`
	FuelTypeCode      *string    `json:"fuel_type_code,omitempty"`
	UnitPricePerLiter *float64   `json:"unit_price_per_liter,omitempty"`
	IsFullTank        *bool      `json:"is_full_tank,omitempty"`
	MerchantName      *string    `json:"merchant_name,omitempty"`
	Description     *string    `json:"description,omitempty"`
	ReceiptImageURL *string    `json:"receipt_image_url,omitempty"`
	BilledTo        *string    `json:"billed_to,omitempty"`
	Status          *string    `json:"status,omitempty"`
	ExpenseDate     *time.Time `json:"expense_date,omitempty"`
}

func normalizeTaskKindParam(raw string) (string, bool) {
	switch strings.ToLower(strings.TrimSpace(raw)) {
	case "pool", "pool_booking", "booking":
		return "POOL_BOOKING", true
	case "assignment", "driver_assignment", "non_pool":
		return "DRIVER_ASSIGNMENT", true
	default:
		return "", false
	}
}

func isValidAppealCategory(cat string) bool {
	switch cat {
	case "LEAVE_PLAN", "OTHER_TASK", "HEALTH", "PERSONAL_URGENT", "OTHER":
		return true
	default:
		return false
	}
}

func isValidDriverExpenseCategory(cat string) bool {
	switch cat {
	case "FUEL", "ETOLL", "PARKING", "TIRE_REPAIR", "WASH", "MEAL", "FINE", "OTHER":
		return true
	default:
		return false
	}
}

func mapToCoreExpenseType(cat string) string {
	switch cat {
	case "FUEL", "ETOLL", "PARKING", "WASH", "FINE":
		return cat
	default:
		return "OTHER"
	}
}

// syncPendingDriverAcknowledgements ensures existing APPROVED pool bookings & SCHEDULED
// driver assignments for driverUserID have a PENDING row in ops_driver_acknowledgements.
func syncPendingDriverAcknowledgements(ctx context.Context, tx pgx.Tx, tenantID, driverUserID uuid.UUID) {
	_, _ = tx.Exec(ctx, `
		INSERT INTO ops_driver_acknowledgements (
			tenant_id, task_kind, task_id, driver_user_id, ack_status, is_emergency
		)
		SELECT b.tenant_id, 'POOL_BOOKING', b.id, d.user_id, 'PENDING', COALESCE(b.is_emergency, FALSE)
		FROM bkg_bookings b
		JOIN emp_driver d ON d.id = b.internal_driver_id AND d.tenant_id = b.tenant_id
		WHERE b.tenant_id = $1
		  AND d.user_id = $2
		  AND b.driver_mode = 'INTERNAL_DRIVER'
		  AND b.status IN ('APPROVED', 'CHECKED_OUT')
		ON CONFLICT (tenant_id, task_kind, task_id, driver_user_id) DO NOTHING
	`, tenantID, driverUserID)

	_, _ = tx.Exec(ctx, `
		INSERT INTO ops_driver_acknowledgements (
			tenant_id, task_kind, task_id, driver_user_id, ack_status, is_emergency
		)
		SELECT da.tenant_id, 'DRIVER_ASSIGNMENT', da.id, d.user_id, 'PENDING', FALSE
		FROM bkg_driver_assignments da
		JOIN emp_driver d ON d.id = da.driver_id AND d.tenant_id = da.tenant_id
		WHERE da.tenant_id = $1
		  AND d.user_id = $2
		  AND da.status IN ('SCHEDULED', 'IN_PROGRESS')
		ON CONFLICT (tenant_id, task_kind, task_id, driver_user_id) DO NOTHING
	`, tenantID, driverUserID)
}

// ListDriverNotifications handles GET /api/v1/driver/notifications.
func (h *Handler) ListDriverNotifications(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	actorID, _, _ := actorFromReq(r)
	if actorID == nil {
		writeErr(w, http.StatusUnauthorized, "UNAUTHORIZED", "Identitas supir wajib diisi.")
		return
	}
	unreadOnly := strings.EqualFold(r.URL.Query().Get("unread_only"), "true")

	var (
		items           []DriverNotificationItem
		unreadCount     int
		pendingAckCount int
	)

	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		syncPendingDriverAcknowledgements(ctx, tx, tenantID, *actorID)

		_ = tx.QueryRow(ctx, `
			SELECT COUNT(*)
			FROM sys_driver_notifications
			WHERE tenant_id = $1 AND driver_user_id = $2 AND is_read = FALSE
		`, tenantID, *actorID).Scan(&unreadCount)

		_ = tx.QueryRow(ctx, `
			SELECT COUNT(*)
			FROM ops_driver_acknowledgements ack
			WHERE ack.tenant_id = $1
			  AND ack.driver_user_id = $2
			  AND ack.ack_status = 'PENDING'
			  AND (
				(ack.task_kind = 'POOL_BOOKING' AND EXISTS (
					SELECT 1 FROM bkg_bookings b
					WHERE b.tenant_id = $1 AND b.id = ack.task_id AND b.status IN ('APPROVED', 'CHECKED_OUT')
				))
				OR
				(ack.task_kind = 'DRIVER_ASSIGNMENT' AND EXISTS (
					SELECT 1 FROM bkg_driver_assignments da
					WHERE da.tenant_id = $1 AND da.id = ack.task_id AND da.status IN ('SCHEDULED', 'IN_PROGRESS')
				))
			  )
		`, tenantID, *actorID).Scan(&pendingAckCount)

		query := `
			SELECT id, notif_type, task_kind, task_id, title, body, requires_ack, is_read, read_at, created_at
			FROM sys_driver_notifications
			WHERE tenant_id = $1 AND driver_user_id = $2
		`
		if unreadOnly {
			query += ` AND is_read = FALSE`
		}
		query += ` ORDER BY created_at DESC LIMIT 50`

		rows, qErr := tx.Query(ctx, query, tenantID, *actorID)
		if qErr != nil {
			return qErr
		}
		defer rows.Close()

		items = make([]DriverNotificationItem, 0)
		for rows.Next() {
			var it DriverNotificationItem
			var tKind sql.NullString
			var tID uuid.NullUUID
			var readAt sql.NullTime
			if err := rows.Scan(
				&it.ID, &it.NotifType, &tKind, &tID,
				&it.Title, &it.Body, &it.RequiresAck, &it.IsRead, &readAt, &it.CreatedAt,
			); err != nil {
				return err
			}
			if tKind.Valid {
				s := tKind.String
				it.TaskKind = &s
			}
			if tID.Valid {
				id := tID.UUID
				it.TaskID = &id
			}
			if readAt.Valid {
				t := readAt.Time
				it.ReadAt = &t
			}
			items = append(items, it)
		}
		return rows.Err()
	})
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "NOTIFICATIONS_FAILED", err.Error())
		return
	}

	writeOK(w, http.StatusOK, "Notifikasi supir berhasil dimuat.", map[string]any{
		"unread_count":      unreadCount,
		"pending_ack_count": pendingAckCount,
		"items":             items,
	})
}

// MarkDriverNotificationRead handles POST /api/v1/driver/notifications/{id}/read.
func (h *Handler) MarkDriverNotificationRead(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	actorID, _, _ := actorFromReq(r)
	if actorID == nil {
		writeErr(w, http.StatusUnauthorized, "UNAUTHORIZED", "Identitas supir wajib diisi.")
		return
	}
	notifID, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_NOTIFICATION_ID", "UUID notifikasi tidak valid.")
		return
	}

	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		_, e := tx.Exec(ctx, `
			UPDATE sys_driver_notifications
			SET is_read = TRUE, read_at = COALESCE(read_at, NOW())
			WHERE tenant_id = $1 AND id = $2 AND driver_user_id = $3
		`, tenantID, notifID, *actorID)
		return e
	})
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "MARK_READ_FAILED", err.Error())
		return
	}
	writeOK(w, http.StatusOK, "Notifikasi ditandai sudah dibaca.", map[string]any{"id": notifID})
}

// MarkAllDriverNotificationsRead handles POST /api/v1/driver/notifications/read-all.
func (h *Handler) MarkAllDriverNotificationsRead(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	actorID, _, _ := actorFromReq(r)
	if actorID == nil {
		writeErr(w, http.StatusUnauthorized, "UNAUTHORIZED", "Identitas supir wajib diisi.")
		return
	}

	var count int64
	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		tag, e := tx.Exec(ctx, `
			UPDATE sys_driver_notifications
			SET is_read = TRUE, read_at = COALESCE(read_at, NOW())
			WHERE tenant_id = $1 AND driver_user_id = $2 AND is_read = FALSE
		`, tenantID, *actorID)
		if e == nil {
			count = tag.RowsAffected()
		}
		return e
	})
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "MARK_ALL_READ_FAILED", err.Error())
		return
	}
	writeOK(w, http.StatusOK, "Seluruh notifikasi ditandai sudah dibaca.", map[string]any{"updated": count})
}

// AcknowledgeDriverTask handles POST /api/v1/driver/tasks/{kind}/{id}/acknowledge (ala Ojol).
func (h *Handler) AcknowledgeDriverTask(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	actorID, role, platform := actorFromReq(r)
	if actorID == nil {
		writeErr(w, http.StatusUnauthorized, "UNAUTHORIZED", "Identitas supir wajib diisi.")
		return
	}
	taskKind, ok := normalizeTaskKindParam(chi.URLParam(r, "kind"))
	if !ok {
		writeErr(w, http.StatusBadRequest, "INVALID_TASK_KIND", "kind harus 'pool' atau 'assignment'.")
		return
	}
	taskID, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_TASK_ID", "UUID tugas tidak valid.")
		return
	}
	isAdmin := strings.EqualFold(role, "ADMIN_GA") || strings.EqualFold(role, "SUPER_ADMIN")

	var (
		confirmedAt  time.Time
		driverUserID uuid.UUID
		taskCode     string
	)
	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		var status string
		var isEmergency bool
		if taskKind == "POOL_BOOKING" {
			err := tx.QueryRow(ctx, `
				SELECT b.booking_code, b.status::text, COALESCE(b.is_emergency, FALSE), d.user_id
				FROM bkg_bookings b
				JOIN emp_driver d ON d.id = b.internal_driver_id AND d.tenant_id = b.tenant_id
				WHERE b.tenant_id = $1 AND b.id = $2
			`, tenantID, taskID).Scan(&taskCode, &status, &isEmergency, &driverUserID)
			if err != nil {
				return errors.New("NOT_FOUND:Booking pool dengan supir internal tidak ditemukan.")
			}
			if status == "CANCELLED" || status == "REJECTED" || status == "COMPLETED" {
				return fmt.Errorf("CONFLICT:Penugasan berstatus %s tidak memerlukan konfirmasi lagi.", status)
			}
		} else {
			err := tx.QueryRow(ctx, `
				SELECT da.assignment_code, da.status, d.user_id
				FROM bkg_driver_assignments da
				JOIN emp_driver d ON d.id = da.driver_id AND d.tenant_id = da.tenant_id
				WHERE da.tenant_id = $1 AND da.id = $2
			`, tenantID, taskID).Scan(&taskCode, &status, &driverUserID)
			if err != nil {
				return errors.New("NOT_FOUND:Penugasan supir non-pool tidak ditemukan.")
			}
			if status == "CANCELLED" || status == "COMPLETED" {
				return fmt.Errorf("CONFLICT:Penugasan berstatus %s tidak memerlukan konfirmasi lagi.", status)
			}
		}

		if !isAdmin && driverUserID != *actorID {
			return errors.New("FORBIDDEN:Penugasan ini bukan milik akun supir Anda.")
		}

		if err := tx.QueryRow(ctx, `
			INSERT INTO ops_driver_acknowledgements (
				tenant_id, task_kind, task_id, driver_user_id, ack_status, is_emergency, confirmed_at, updated_at
			) VALUES ($1, $2, $3, $4, 'CONFIRMED', $5, NOW(), NOW())
			ON CONFLICT (tenant_id, task_kind, task_id, driver_user_id) DO UPDATE SET
				ack_status = 'CONFIRMED',
				confirmed_at = NOW(),
				updated_at = NOW()
			RETURNING confirmed_at
		`, tenantID, taskKind, taskID, driverUserID, isEmergency).Scan(&confirmedAt); err != nil {
			return err
		}

		_, _ = tx.Exec(ctx, `
			UPDATE sys_driver_notifications
			SET is_read = TRUE, read_at = COALESCE(read_at, NOW())
			WHERE tenant_id = $1 AND driver_user_id = $2 AND task_kind = $3 AND task_id = $4 AND is_read = FALSE
		`, tenantID, driverUserID, taskKind, taskID)

		writeAuditLog(ctx, tx, tenantID, "USER", actorID, role, "DRIVER", "DRIVER_TASK_CONFIRMED", "ops_driver_acknowledgements", taskID.String(), map[string]any{
			"task_kind":      taskKind,
			"task_code":      taskCode,
			"driver_user_id": driverUserID,
			"ack_status":     "CONFIRMED",
			"confirmed_at":   confirmedAt,
		}, "Supir mengonfirmasi telah menerima penugasan", platform)
		return nil
	})
	if err != nil {
		msg := err.Error()
		switch {
		case strings.HasPrefix(msg, "NOT_FOUND:"):
			writeErr(w, http.StatusNotFound, "TASK_NOT_FOUND", strings.TrimPrefix(msg, "NOT_FOUND:"))
		case strings.HasPrefix(msg, "FORBIDDEN:"):
			writeErr(w, http.StatusForbidden, "FORBIDDEN", strings.TrimPrefix(msg, "FORBIDDEN:"))
		case strings.HasPrefix(msg, "CONFLICT:"):
			writeErr(w, http.StatusConflict, "INVALID_TASK_STATUS", strings.TrimPrefix(msg, "CONFLICT:"))
		default:
			writeErr(w, http.StatusInternalServerError, "ACK_FAILED", msg)
		}
		return
	}

	h.publishEvent(tenantID, "driver.task_confirmed", map[string]any{
		"task_kind":      taskKind,
		"task_id":        taskID,
		"task_code":      taskCode,
		"driver_user_id": driverUserID,
	})
	writeOK(w, http.StatusOK, "Penugasan berhasil dikonfirmasi. Selamat bertugas!", map[string]any{
		"task_kind":    taskKind,
		"task_id":      taskID,
		"task_code":    taskCode,
		"ack_status":   "CONFIRMED",
		"confirmed_at": confirmedAt,
	})
}

// AppealDriverTask handles POST /api/v1/driver/tasks/{kind}/{id}/appeal.
func (h *Handler) AppealDriverTask(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	actorID, role, platform := actorFromReq(r)
	if actorID == nil {
		writeErr(w, http.StatusUnauthorized, "UNAUTHORIZED", "Identitas supir wajib diisi.")
		return
	}
	taskKind, ok := normalizeTaskKindParam(chi.URLParam(r, "kind"))
	if !ok {
		writeErr(w, http.StatusBadRequest, "INVALID_TASK_KIND", "kind harus 'pool' atau 'assignment'.")
		return
	}
	taskID, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_TASK_ID", "UUID tugas tidak valid.")
		return
	}

	var req AppealTaskRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_JSON", "Payload banding tidak valid.")
		return
	}
	cat := strings.ToUpper(strings.TrimSpace(req.Category))
	if !isValidAppealCategory(cat) {
		writeErr(w, http.StatusUnprocessableEntity, "INVALID_APPEAL_CATEGORY", "Kategori banding harus LEAVE_PLAN, OTHER_TASK, HEALTH, PERSONAL_URGENT, atau OTHER.")
		return
	}
	reason := strings.TrimSpace(req.Reason)
	if len(reason) < 5 {
		writeErr(w, http.StatusUnprocessableEntity, "APPEAL_REASON_REQUIRED", "Alasan banding wajib diisi minimal 5 karakter.")
		return
	}

	isAdmin := strings.EqualFold(role, "ADMIN_GA") || strings.EqualFold(role, "SUPER_ADMIN")
	var (
		appealedAt   time.Time
		driverUserID uuid.UUID
		taskCode     string
	)
	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		var status string
		var isEmergency bool
		if taskKind == "POOL_BOOKING" {
			err := tx.QueryRow(ctx, `
				SELECT b.booking_code, b.status::text, COALESCE(b.is_emergency, FALSE), d.user_id
				FROM bkg_bookings b
				JOIN emp_driver d ON d.id = b.internal_driver_id AND d.tenant_id = b.tenant_id
				WHERE b.tenant_id = $1 AND b.id = $2
			`, tenantID, taskID).Scan(&taskCode, &status, &isEmergency, &driverUserID)
			if err != nil {
				return errors.New("NOT_FOUND:Booking pool tidak ditemukan.")
			}
			if status == "CHECKED_OUT" || status == "COMPLETED" || status == "CANCELLED" {
				return fmt.Errorf("CONFLICT:Banding hanya dapat diajukan sebelum perjalanan dimulai (status saat ini: %s).", status)
			}
		} else {
			err := tx.QueryRow(ctx, `
				SELECT da.assignment_code, da.status, d.user_id
				FROM bkg_driver_assignments da
				JOIN emp_driver d ON d.id = da.driver_id AND d.tenant_id = da.tenant_id
				WHERE da.tenant_id = $1 AND da.id = $2
			`, tenantID, taskID).Scan(&taskCode, &status, &driverUserID)
			if err != nil {
				return errors.New("NOT_FOUND:Penugasan supir non-pool tidak ditemukan.")
			}
			if status == "IN_PROGRESS" || status == "COMPLETED" || status == "CANCELLED" {
				return fmt.Errorf("CONFLICT:Banding hanya dapat diajukan sebelum penugasan berjalan (status saat ini: %s).", status)
			}
		}

		if !isAdmin && driverUserID != *actorID {
			return errors.New("FORBIDDEN:Penugasan ini bukan milik akun supir Anda.")
		}

		if err := tx.QueryRow(ctx, `
			INSERT INTO ops_driver_acknowledgements (
				tenant_id, task_kind, task_id, driver_user_id, ack_status, is_emergency,
				appeal_category, appeal_reason, appealed_at, updated_at
			) VALUES ($1, $2, $3, $4, 'APPEALED', $5, $6, $7, NOW(), NOW())
			ON CONFLICT (tenant_id, task_kind, task_id, driver_user_id) DO UPDATE SET
				ack_status = 'APPEALED',
				appeal_category = EXCLUDED.appeal_category,
				appeal_reason = EXCLUDED.appeal_reason,
				appealed_at = NOW(),
				updated_at = NOW()
			RETURNING appealed_at
		`, tenantID, taskKind, taskID, driverUserID, isEmergency, cat, reason).Scan(&appealedAt); err != nil {
			return err
		}

		_, _ = tx.Exec(ctx, `
			UPDATE sys_driver_notifications
			SET is_read = TRUE, read_at = COALESCE(read_at, NOW())
			WHERE tenant_id = $1 AND driver_user_id = $2 AND task_kind = $3 AND task_id = $4 AND is_read = FALSE
		`, tenantID, driverUserID, taskKind, taskID)

		writeAuditLog(ctx, tx, tenantID, "USER", actorID, role, "DRIVER", "DRIVER_TASK_APPEALED", "ops_driver_acknowledgements", taskID.String(), map[string]any{
			"task_kind":       taskKind,
			"task_code":       taskCode,
			"driver_user_id":  driverUserID,
			"ack_status":      "APPEALED",
			"appeal_category": cat,
			"appeal_reason":   reason,
			"appealed_at":     appealedAt,
		}, reason, platform)
		return nil
	})
	if err != nil {
		msg := err.Error()
		switch {
		case strings.HasPrefix(msg, "NOT_FOUND:"):
			writeErr(w, http.StatusNotFound, "TASK_NOT_FOUND", strings.TrimPrefix(msg, "NOT_FOUND:"))
		case strings.HasPrefix(msg, "FORBIDDEN:"):
			writeErr(w, http.StatusForbidden, "FORBIDDEN", strings.TrimPrefix(msg, "FORBIDDEN:"))
		case strings.HasPrefix(msg, "CONFLICT:"):
			writeErr(w, http.StatusConflict, "TASK_ALREADY_ONGOING", strings.TrimPrefix(msg, "CONFLICT:"))
		default:
			writeErr(w, http.StatusInternalServerError, "APPEAL_FAILED", msg)
		}
		return
	}

	h.publishEvent(tenantID, "driver.appeal_created", map[string]any{
		"task_kind":       taskKind,
		"task_id":         taskID,
		"task_code":       taskCode,
		"appeal_category": cat,
		"driver_user_id":  driverUserID,
	})
	writeOK(w, http.StatusOK, "Banding penolakan penugasan berhasil diajukan ke Admin GA.", map[string]any{
		"task_kind":       taskKind,
		"task_id":         taskID,
		"task_code":       taskCode,
		"ack_status":      "APPEALED",
		"appeal_category": cat,
		"appeal_reason":   reason,
		"appealed_at":     appealedAt,
	})
}

// GetDriverUnifiedSchedule handles GET /api/v1/driver/schedule.
func (h *Handler) GetDriverUnifiedSchedule(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	actorID, _, _ := actorFromReq(r)
	if actorID == nil {
		writeErr(w, http.StatusUnauthorized, "UNAUTHORIZED", "Identitas supir wajib diisi.")
		return
	}

	now := time.Now().UTC()
	fromTime := now.AddDate(0, 0, -3)
	toTime := now.AddDate(0, 0, 30)
	if raw := strings.TrimSpace(r.URL.Query().Get("from")); raw != "" {
		if t, e := time.Parse(time.RFC3339, raw); e == nil {
			fromTime = t
		}
	}
	if raw := strings.TrimSpace(r.URL.Query().Get("to")); raw != "" {
		if t, e := time.Parse(time.RFC3339, raw); e == nil {
			toTime = t
		}
	}

	var (
		poolBookings []SOPWorkflowDetail
		assignments  []DriverAssignmentScheduleItem
		hrisItems    []DriverHrisScheduleItem
	)
	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		syncPendingDriverAcknowledgements(ctx, tx, tenantID, *actorID)

		var qErr error
		poolBookings, qErr = h.queryWorkflowByFilter(
			ctx, tx, tenantID,
			`b.driver_mode = 'INTERNAL_DRIVER' AND d.user_id = $2 AND b.status IN ('APPROVED', 'CHECKED_OUT', 'COMPLETED') AND b.end_time >= $3 AND b.start_time <= $4`,
			*actorID, fromTime, toTime,
		)
		if qErr != nil {
			return qErr
		}

		assignments = make([]DriverAssignmentScheduleItem, 0)
		aRows, aErr := tx.Query(ctx, `
			SELECT da.id, da.assignment_code, da.driver_id, du.full_name,
			       ru.full_name, COALESCE(ru.department, ''), COALESCE(ru.phone, ''),
			       COALESCE(au.full_name, ''),
			       da.assignment_type, da.vehicle_note, da.destination, COALESCE(da.trip_purpose, 'OPERASIONAL'),
			       da.start_time, da.end_time, da.status, COALESCE(da.notes, ''),
			       COALESCE(ack.ack_status, 'PENDING'), COALESCE(ack.confirmed_at, ack.appealed_at),
			       COALESCE(ack.appeal_category, ''), COALESCE(ack.appeal_reason, ''),
			       COALESCE(da.gate_pass_qr, ''), da.gate_checkout_at, COALESCE(gc.full_name, ''), da.gate_returned_at
			FROM bkg_driver_assignments da
			JOIN emp_driver d ON d.id = da.driver_id AND d.tenant_id = da.tenant_id
			JOIN emp_user du ON du.id = d.user_id AND du.tenant_id = d.tenant_id
			JOIN emp_user ru ON ru.id = da.requester_id AND ru.tenant_id = da.tenant_id
			LEFT JOIN emp_user au ON au.id = da.assigned_by AND au.tenant_id = da.tenant_id
			LEFT JOIN emp_user gc ON gc.id = da.gate_checkout_by AND gc.tenant_id = da.tenant_id
			LEFT JOIN ops_driver_acknowledgements ack
				ON ack.tenant_id = da.tenant_id
			   AND ack.task_kind = 'DRIVER_ASSIGNMENT'
			   AND ack.task_id = da.id
			   AND ack.driver_user_id = d.user_id
			WHERE da.tenant_id = $1
			  AND d.user_id = $2
			  AND da.status IN ('SCHEDULED', 'IN_PROGRESS', 'COMPLETED')
			  AND da.end_time >= $3 AND da.start_time <= $4
			ORDER BY da.start_time ASC
		`, tenantID, *actorID, fromTime, toTime)
		if aErr != nil {
			return aErr
		}
		defer aRows.Close()
		for aRows.Next() {
			var it DriverAssignmentScheduleItem
			var ackAt, gateCheckoutAt, gateReturnedAt sql.NullTime
			if err := aRows.Scan(
				&it.ID, &it.AssignmentCode, &it.DriverID, &it.DriverName,
				&it.RequesterName, &it.RequesterDepartment, &it.RequesterPhone,
				&it.AssignedByName,
				&it.AssignmentType, &it.VehicleNote, &it.Destination, &it.TripPurpose,
				&it.StartTime, &it.EndTime, &it.Status, &it.Notes,
				&it.DriverAckStatus, &ackAt, &it.DriverAppealCategory, &it.DriverAppealReason,
				&it.GatePassQR, &gateCheckoutAt, &it.GateCheckoutByName, &gateReturnedAt,
			); err != nil {
				return err
			}
			if ackAt.Valid {
				t := ackAt.Time
				it.DriverAckAt = &t
			}
			if gateCheckoutAt.Valid {
				t := gateCheckoutAt.Time
				it.GateCheckoutAt = &t
			}
			if gateReturnedAt.Valid {
				t := gateReturnedAt.Time
				it.GateReturnedAt = &t
			}
			if it.GatePassQR == "" && it.Status == "IN_PROGRESS" && it.AssignmentCode != "" {
				it.GatePassQR = "GP-" + it.AssignmentCode
			}
			if it.GatePassQR != "" {
				it.QRImageDataURL = pkg.MakeQRDataURL(it.GatePassQR)
			}
			assignments = append(assignments, it)
		}

		hrisItems = make([]DriverHrisScheduleItem, 0)
		sRows, sErr := tx.Query(ctx, `
			SELECT s.id, s.schedule_type::text, lower(s.time_range), upper(s.time_range),
			       COALESCE(s.notes, ''),
			       CASE WHEN COALESCE(s.hris_ref_id, '') <> '' THEN 'HRIS' ELSE 'MANUAL' END
			FROM emp_driver_schedules s
			JOIN emp_driver d ON d.id = s.driver_id AND d.tenant_id = s.tenant_id
			WHERE s.tenant_id = $1
			  AND d.user_id = $2
			  AND s.time_range && tstzrange($3, $4, '[)')
			ORDER BY lower(s.time_range) ASC
		`, tenantID, *actorID, fromTime, toTime)
		if sErr != nil {
			return sErr
		}
		defer sRows.Close()
		for sRows.Next() {
			var hs DriverHrisScheduleItem
			if err := sRows.Scan(&hs.ID, &hs.ScheduleType, &hs.StartTime, &hs.EndTime, &hs.Notes, &hs.Source); err != nil {
				return err
			}
			hrisItems = append(hrisItems, hs)
		}
		return sRows.Err()
	})
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "SCHEDULE_FAILED", err.Error())
		return
	}

	writeOK(w, http.StatusOK, "Jadwal lengkap supir berhasil dimuat.", map[string]any{
		"from":               fromTime,
		"to":                 toTime,
		"pool_bookings":      poolBookings,
		"driver_assignments": assignments,
		"hris_schedules":     hrisItems,
	})
}

func detectReceiptImageFormat(data []byte) (ext string, contentType string, ok bool) {
	if len(data) < 12 {
		return "", "", false
	}
	if bytes.HasPrefix(data, []byte{0xFF, 0xD8, 0xFF}) {
		return ".jpg", "image/jpeg", true
	}
	if bytes.HasPrefix(data, []byte{0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A}) {
		return ".png", "image/png", true
	}
	if bytes.HasPrefix(data, []byte("RIFF")) && bytes.Equal(data[8:12], []byte("WEBP")) {
		return ".webp", "image/webp", true
	}
	return "", "", false
}

func sanitizeMediaCategory(raw, fallback string) string {
	switch strings.ToLower(strings.TrimSpace(raw)) {
	case "receipts", "receipt", "expense", "expenses":
		return "receipts"
	case "inspections", "inspection", "handover", "pre_checkout", "post_checkin":
		return "inspections"
	case "incidents", "incident", "damage":
		return "incidents"
	case "documents", "document", "smart_upload", "ocr":
		return "documents"
	case "general":
		return "general"
	default:
		return fallback
	}
}

func sanitizeTripCodeSegment(raw string) string {
	s := strings.ToUpper(strings.TrimSpace(raw))
	if s == "" {
		return ""
	}
	var b strings.Builder
	for _, r := range s {
		if (r >= 'A' && r <= 'Z') || (r >= '0' && r <= '9') || r == '-' || r == '_' {
			b.WriteRune(r)
		}
		if b.Len() >= 48 {
			break
		}
	}
	return strings.Trim(b.String(), "-_")
}

func sanitizeMediaPrefix(raw string) string {
	s := sanitizeTripCodeSegment(raw)
	if len(s) > 24 {
		s = strings.Trim(s[:24], "-_")
	}
	return s
}

func (h *Handler) handleMediaUpload(w http.ResponseWriter, r *http.Request, defaultCategory, okMessage string) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	if actorID, _, _ := actorFromReq(r); actorID == nil {
		writeErr(w, http.StatusUnauthorized, "UNAUTHORIZED", "Autentikasi pengguna diperlukan.")
		return
	}

	var (
		data               []byte
		category           = sanitizeMediaCategory(r.URL.Query().Get("category"), defaultCategory)
		bookingIDRaw       = strings.TrimSpace(r.URL.Query().Get("booking_id"))
		assignmentIDRaw    = strings.TrimSpace(r.URL.Query().Get("driver_assignment_id"))
		tripCodeRaw        = strings.TrimSpace(r.URL.Query().Get("trip_code"))
		expenseCategoryRaw = strings.TrimSpace(r.URL.Query().Get("expense_category"))
	)
	ct := strings.ToLower(r.Header.Get("Content-Type"))
	if strings.HasPrefix(ct, "multipart/form-data") {
		if err := r.ParseMultipartForm(maxReceiptUploadBytes + (1 << 20)); err != nil {
			writeErr(w, http.StatusBadRequest, "INVALID_MULTIPART", "Gagal membaca upload file gambar.")
			return
		}
		if fc := strings.TrimSpace(r.FormValue("category")); fc != "" {
			category = sanitizeMediaCategory(fc, category)
		}
		if v := strings.TrimSpace(r.FormValue("booking_id")); v != "" {
			bookingIDRaw = v
		}
		if v := strings.TrimSpace(r.FormValue("driver_assignment_id")); v != "" {
			assignmentIDRaw = v
		}
		if v := strings.TrimSpace(r.FormValue("trip_code")); v != "" {
			tripCodeRaw = v
		}
		if v := strings.TrimSpace(r.FormValue("expense_category")); v != "" {
			expenseCategoryRaw = v
		}
		file, _, err := r.FormFile("file")
		if err != nil {
			writeErr(w, http.StatusBadRequest, "FILE_REQUIRED", "Field file gambar wajib dikirim.")
			return
		}
		defer file.Close()
		data, err = io.ReadAll(io.LimitReader(file, maxReceiptUploadBytes+1))
		if err != nil {
			writeErr(w, http.StatusBadRequest, "READ_FAILED", "Gagal membaca isi file gambar.")
			return
		}
	} else {
		var body struct {
			ImageBase64        string `json:"image_base64"`
			Category           string `json:"category"`
			BookingID          string `json:"booking_id"`
			DriverAssignmentID string `json:"driver_assignment_id"`
			TripCode           string `json:"trip_code"`
			ExpenseCategory    string `json:"expense_category"`
		}
		if err := json.NewDecoder(io.LimitReader(r.Body, 12<<20)).Decode(&body); err != nil {
			writeErr(w, http.StatusBadRequest, "INVALID_JSON", "Payload upload gambar tidak valid.")
			return
		}
		if strings.TrimSpace(body.Category) != "" {
			category = sanitizeMediaCategory(body.Category, category)
		}
		if v := strings.TrimSpace(body.BookingID); v != "" {
			bookingIDRaw = v
		}
		if v := strings.TrimSpace(body.DriverAssignmentID); v != "" {
			assignmentIDRaw = v
		}
		if v := strings.TrimSpace(body.TripCode); v != "" {
			tripCodeRaw = v
		}
		if v := strings.TrimSpace(body.ExpenseCategory); v != "" {
			expenseCategoryRaw = v
		}
		raw := strings.TrimSpace(body.ImageBase64)
		if raw == "" {
			writeErr(w, http.StatusBadRequest, "FILE_REQUIRED", "image_base64 wajib diisi.")
			return
		}
		if idx := strings.Index(raw, ","); idx >= 0 {
			raw = raw[idx+1:]
		}
		var decErr error
		data, decErr = base64.StdEncoding.DecodeString(raw)
		if decErr != nil {
			writeErr(w, http.StatusBadRequest, "INVALID_BASE64", "Format base64 gambar tidak valid.")
			return
		}
	}

	if len(data) == 0 {
		writeErr(w, http.StatusBadRequest, "EMPTY_FILE", "File gambar kosong.")
		return
	}
	if len(data) > maxReceiptUploadBytes {
		writeErr(w, http.StatusRequestEntityTooLarge, "FILE_TOO_LARGE", "Ukuran file gambar maksimal 8 MB.")
		return
	}

	ext, contentType, ok := detectReceiptImageFormat(data)
	if !ok {
		writeErr(w, http.StatusUnprocessableEntity, "UNSUPPORTED_IMAGE", "Format gambar harus JPG, PNG, atau WEBP.")
		return
	}

	resolvedTripCode := ""
	if bookingID, pErr := uuid.Parse(bookingIDRaw); pErr == nil && bookingID != uuid.Nil {
		_ = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
			var code string
			if qErr := tx.QueryRow(ctx, `SELECT booking_code FROM bkg_bookings WHERE tenant_id = $1 AND id = $2`, tenantID, bookingID).Scan(&code); qErr == nil {
				resolvedTripCode = sanitizeTripCodeSegment(code)
			}
			return nil
		})
	} else if assignmentID, pErr := uuid.Parse(assignmentIDRaw); pErr == nil && assignmentID != uuid.Nil {
		_ = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
			var code string
			if qErr := tx.QueryRow(ctx, `SELECT assignment_code FROM bkg_driver_assignments WHERE tenant_id = $1 AND id = $2`, tenantID, assignmentID).Scan(&code); qErr == nil {
				resolvedTripCode = sanitizeTripCodeSegment(code)
			}
			return nil
		})
	}
	if resolvedTripCode == "" && tripCodeRaw != "" {
		resolvedTripCode = sanitizeTripCodeSegment(tripCodeRaw)
	}

	monthFolder := time.Now().Format("200601")
	expensePrefix := sanitizeMediaPrefix(expenseCategoryRaw)
	filename := uuid.NewString() + ext
	if expensePrefix != "" {
		filename = expensePrefix + "_" + uuid.NewString() + ext
	}
	objectKey := tenantID.String() + "/" + category + "/" + monthFolder + "/" + filename
	if resolvedTripCode != "" {
		objectKey = tenantID.String() + "/trips/" + resolvedTripCode + "/" + category + "/" + monthFolder + "/" + filename
	}

	var (
		driverName   = "local"
		providerName = "LOCAL"
		bucketName   = ""
		presignedURL = ""
	)

	if h.storageResolver != nil {
		resolved := h.storageResolver.ForTenant(ctx, tenantID)
		if resolved.Store != nil {
			if err := resolved.Store.Put(ctx, objectKey, data, contentType); err != nil {
				writeErr(w, http.StatusBadGateway, "STORAGE_ERROR", "Gagal menyimpan file ke object storage ("+resolved.Store.Provider()+"): "+err.Error())
				return
			}
			driverName = resolved.Store.Driver()
			providerName = resolved.Store.Provider()
			bucketName = resolved.Store.Bucket()
			if u, pErr := resolved.Store.PresignGetURL(objectKey, resolved.PresignTTL); pErr == nil {
				presignedURL = u
			}
		} else {
			writeErr(w, http.StatusInternalServerError, "STORAGE_ERROR", "Object storage belum dikonfigurasi.")
			return
		}
	} else {
		relDir := monthFolder
		if resolvedTripCode != "" {
			relDir = filepath.Join("trips", resolvedTripCode, category, monthFolder)
			objectKey = "trips/" + resolvedTripCode + "/" + category + "/" + monthFolder + "/" + filename
		} else {
			objectKey = monthFolder + "/" + filename
		}
		targetDir := filepath.Join(h.reportImageDir, relDir)
		if err := os.MkdirAll(targetDir, 0o755); err != nil {
			writeErr(w, http.StatusInternalServerError, "STORAGE_ERROR", "Gagal menyiapkan direktori penyimpanan gambar.")
			return
		}
		if err := os.WriteFile(filepath.Join(targetDir, filename), data, 0o644); err != nil {
			writeErr(w, http.StatusInternalServerError, "STORAGE_ERROR", "Gagal menyimpan file gambar di server.")
			return
		}
	}

	proxyURL := h.signMediaURL(receiptURLPrefix+objectKey, 2*time.Hour)
	respData := map[string]any{
		"receipt_image_url": proxyURL,
		"media_url":         proxyURL,
		"object_key":        objectKey,
		"category":          category,
		"storage_driver":    driverName,
		"storage_provider":  providerName,
		"bucket":            bucketName,
		"file_size_bytes":   len(data),
		"content_type":      contentType,
	}
	if resolvedTripCode != "" {
		respData["trip_code"] = resolvedTripCode
	}
	if bookingIDRaw != "" {
		respData["booking_id"] = bookingIDRaw
	}
	if assignmentIDRaw != "" {
		respData["driver_assignment_id"] = assignmentIDRaw
	}
	if presignedURL != "" {
		respData["presigned_url"] = presignedURL
	}
	writeOK(w, http.StatusCreated, okMessage, respData)
}

// UploadExpenseReceipt handles POST /api/v1/driver/expenses/upload-receipt.
func (h *Handler) UploadExpenseReceipt(w http.ResponseWriter, r *http.Request) {
	h.handleMediaUpload(w, r, "receipts", "Foto nota berhasil diunggah.")
}

// UploadMedia handles POST /api/v1/media/upload for web/mobile general images.
func (h *Handler) UploadMedia(w http.ResponseWriter, r *http.Request) {
	h.handleMediaUpload(w, r, "general", "File gambar berhasil diunggah.")
}

func (h *Handler) persistInspectionPhotoURLs(ctx context.Context, tenantID uuid.UUID, tripCode string, rawURLs []string, prefix string) ([]string, error) {
	safeTrip := sanitizeTripCodeSegment(tripCode)
	monthFolder := time.Now().Format("200601")
	stored := make([]string, 0, len(rawURLs))

	for idx, raw := range rawURLs {
		trimmed := strings.TrimSpace(raw)
		if trimmed == "" {
			continue
		}
		if strings.HasPrefix(strings.ToLower(trimmed), "data:image/") {
			b64 := trimmed
			if comma := strings.Index(b64, ","); comma >= 0 {
				b64 = b64[comma+1:]
			}
			data, decErr := base64.StdEncoding.DecodeString(b64)
			if decErr != nil || len(data) == 0 {
				return nil, fmt.Errorf("STORAGE_ERROR:Format foto inspeksi ke-%d tidak valid.", idx+1)
			}
			if len(data) > maxReceiptUploadBytes {
				return nil, fmt.Errorf("STORAGE_ERROR:Ukuran foto inspeksi ke-%d melebihi 8 MB.", idx+1)
			}
			ext, contentType, ok := detectReceiptImageFormat(data)
			if !ok {
				return nil, fmt.Errorf("STORAGE_ERROR:Foto inspeksi ke-%d harus berformat JPG, PNG, atau WEBP.", idx+1)
			}
			filename := fmt.Sprintf("%s_%d_%s%s", sanitizeMediaPrefix(prefix), idx+1, uuid.NewString(), ext)
			objectKey := tenantID.String() + "/inspections/" + monthFolder + "/" + filename
			if safeTrip != "" {
				objectKey = tenantID.String() + "/trips/" + safeTrip + "/inspections/" + monthFolder + "/" + filename
			}
			if h.storageResolver != nil {
				resolved := h.storageResolver.ForTenant(ctx, tenantID)
				if resolved.Store == nil {
					return nil, errors.New("STORAGE_ERROR:Object storage belum dikonfigurasi.")
				}
				if err := resolved.Store.Put(ctx, objectKey, data, contentType); err != nil {
					return nil, fmt.Errorf("STORAGE_ERROR:Gagal menyimpan foto inspeksi ke %s: %v", resolved.Store.Provider(), err)
				}
			} else {
				relDir := monthFolder
				if safeTrip != "" {
					relDir = filepath.Join("trips", safeTrip, "inspections", monthFolder)
					objectKey = "trips/" + safeTrip + "/inspections/" + monthFolder + "/" + filename
				} else {
					objectKey = monthFolder + "/" + filename
				}
				targetDir := filepath.Join(h.reportImageDir, relDir)
				if err := os.MkdirAll(targetDir, 0o755); err != nil {
					return nil, errors.New("STORAGE_ERROR:Gagal menyiapkan direktori penyimpanan foto inspeksi.")
				}
				if err := os.WriteFile(filepath.Join(targetDir, filename), data, 0o644); err != nil {
					return nil, errors.New("STORAGE_ERROR:Gagal menulis foto inspeksi ke disk server.")
				}
			}
			stored = append(stored, receiptURLPrefix+objectKey)
			continue
		}
		stored = append(stored, pkg.StripMediaSignature(trimmed))
	}
	return stored, nil
}

// GetMediaPresignedURL handles GET /api/v1/media/presign?key=<tenant_id>/...
func (h *Handler) GetMediaPresignedURL(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	rawKey := strings.TrimPrefix(strings.TrimSpace(r.URL.Query().Get("key")), "/")
	key, ok := storage.CleanObjectKey(rawKey)
	if !ok {
		writeErr(w, http.StatusBadRequest, "INVALID_OBJECT_KEY", "Parameter key objek tidak valid.")
		return
	}
	if !strings.HasPrefix(key, tenantID.String()+"/") {
		writeErr(w, http.StatusForbidden, "FORBIDDEN", "Akses presigned URL lintas tenant ditolak.")
		return
	}

	proxyURL := h.signMediaURL(receiptURLPrefix+key, 15*time.Minute)
	if h.storageResolver == nil {
		writeOK(w, http.StatusOK, "URL media lokal.", map[string]any{
			"object_key":       key,
			"storage_driver":   "local",
			"storage_provider": "LOCAL",
			"bucket":           "",
			"presigned_url":    "",
			"proxy_url":        proxyURL,
		})
		return
	}

	resolved := h.storageResolver.ForTenant(ctx, tenantID)
	proxyURL = h.signMediaURL(receiptURLPrefix+key, resolved.PresignTTL)
	presigned := ""
	driverName, providerName, bucketName := "local", "LOCAL", ""
	if resolved.Store != nil {
		driverName = resolved.Store.Driver()
		providerName = resolved.Store.Provider()
		bucketName = resolved.Store.Bucket()
		if driverName == "s3" {
			u, pErr := resolved.Store.PresignGetURL(key, resolved.PresignTTL)
			if pErr != nil {
				writeErr(w, http.StatusInternalServerError, "PRESIGN_FAILED", pErr.Error())
				return
			}
			presigned = u
		}
	}

	writeOK(w, http.StatusOK, "URL akses media berhasil dibuat.", map[string]any{
		"object_key":         key,
		"storage_driver":     driverName,
		"storage_provider":   providerName,
		"bucket":             bucketName,
		"presigned_url":      presigned,
		"proxy_url":          proxyURL,
		"expires_in_seconds": int64(resolved.PresignTTL.Seconds()),
	})
}

// ServeReportImage securely serves uploaded images from the active ObjectStorage (S3/MinIO/RustFS/GCS)
// with graceful fallback to local disk for pre-migration files.
func (h *Handler) ServeReportImage(w http.ResponseWriter, r *http.Request) {
	rel := strings.TrimPrefix(chi.URLParam(r, "*"), "/")
	cleanKey, ok := storage.CleanObjectKey(rel)
	if !ok {
		writeErr(w, http.StatusBadRequest, "INVALID_IMAGE_PATH", "Path foto tidak valid.")
		return
	}
	ext := strings.ToLower(filepath.Ext(cleanKey))
	if ext != ".jpg" && ext != ".jpeg" && ext != ".png" && ext != ".webp" {
		writeErr(w, http.StatusForbidden, "FORBIDDEN_FILE_TYPE", "Hanya file gambar yang dapat diakses.")
		return
	}

	// Authorize access via valid Bearer JWT (tenant-checked) OR valid short-lived HMAC signed URL (?exp=&sig=).
	authorized := false
	if len(h.mediaSignKey) > 0 {
		expStr := r.URL.Query().Get("exp")
		sigHex := r.URL.Query().Get("sig")
		if expStr != "" && sigHex != "" && pkg.VerifyMediaProxySignature(h.mediaSignKey, cleanKey, expStr, sigHex) {
			authorized = true
		}
	}
	if !authorized {
		authHdr := strings.TrimSpace(r.Header.Get("Authorization"))
		if strings.HasPrefix(strings.ToLower(authHdr), "bearer ") && strings.TrimSpace(h.jwtSecret) != "" {
			claims, vErr := pkg.VerifyHS256JWT(h.jwtSecret, strings.TrimSpace(authHdr[7:]))
			if vErr == nil {
				jwtTID, _ := claims["tenant_id"].(string)
				firstSeg := strings.SplitN(cleanKey, "/", 2)[0]
				if _, isUUID := uuid.Parse(firstSeg); isUUID == nil {
					if strings.EqualFold(strings.TrimSpace(jwtTID), firstSeg) {
						authorized = true
					}
				} else if strings.TrimSpace(jwtTID) != "" {
					authorized = true
				}
			}
		}
	}
	if !authorized {
		writeErr(w, http.StatusUnauthorized, "MEDIA_AUTH_REQUIRED", "Akses foto memerlukan token login JWT atau URL bertanda tangan yang valid.")
		return
	}

	fallbackLocal := true
	if h.storageResolver != nil {
		var tenantID uuid.UUID
		firstSeg := strings.SplitN(cleanKey, "/", 2)[0]
		if parsed, pErr := uuid.Parse(firstSeg); pErr == nil {
			tenantID = parsed
		} else {
			tenantID, _, _, _ = h.resolveTenant(r.Context(), r)
		}

		resolved := h.storageResolver.ForTenant(r.Context(), tenantID)
		fallbackLocal = resolved.FallbackLocalRead

		if resolved.Store != nil && resolved.Store.Driver() == "s3" {
			obj, gErr := resolved.Store.Get(r.Context(), cleanKey)
			if gErr == nil {
				defer obj.Body.Close()
				w.Header().Set("Content-Type", obj.ContentType)
				if obj.ContentLength > 0 {
					w.Header().Set("Content-Length", fmt.Sprintf("%d", obj.ContentLength))
				}
				w.Header().Set("Cache-Control", "private, max-age=3600")
				w.Header().Set("X-Storage-Driver", "s3")
				w.Header().Set("X-Storage-Provider", resolved.Store.Provider())
				_, _ = io.Copy(w, obj.Body)
				return
			}
			if !errors.Is(gErr, storage.ErrNotFound) {
				writeErr(w, http.StatusBadGateway, "STORAGE_READ_ERROR", "Gagal membaca foto dari object storage: "+gErr.Error())
				return
			}
		}
	}

	if !fallbackLocal {
		writeErr(w, http.StatusNotFound, "IMAGE_NOT_FOUND", "Foto tidak ditemukan di object storage.")
		return
	}

	cleanBase, err := filepath.Abs(h.reportImageDir)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "STORAGE_ERROR", "Konfigurasi storage tidak valid.")
		return
	}
	fullPath, err := filepath.Abs(filepath.Join(cleanBase, filepath.FromSlash(cleanKey)))
	if err != nil || !strings.HasPrefix(strings.ToLower(fullPath), strings.ToLower(cleanBase+string(os.PathSeparator))) {
		writeErr(w, http.StatusForbidden, "INVALID_IMAGE_PATH", "Akses path di luar direktori foto ditolak.")
		return
	}

	if _, err := os.Stat(fullPath); err != nil {
		writeErr(w, http.StatusNotFound, "IMAGE_NOT_FOUND", "Foto tidak ditemukan.")
		return
	}
	w.Header().Set("Cache-Control", "public, max-age=86400")
	w.Header().Set("X-Storage-Driver", "local")
	http.ServeFile(w, r, fullPath)
}

// ListDriverExpenses handles GET /api/v1/driver/expenses.
func (h *Handler) ListDriverExpenses(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	actorID, role, _ := actorFromReq(r)
	if actorID == nil {
		writeErr(w, http.StatusUnauthorized, "UNAUTHORIZED", "Identitas supir wajib diisi.")
		return
	}
	isAdmin := strings.EqualFold(role, "ADMIN_GA") || strings.EqualFold(role, "SUPER_ADMIN")
	scopeAll := isAdmin && strings.EqualFold(r.URL.Query().Get("scope"), "all")
	catFilter := strings.ToUpper(strings.TrimSpace(r.URL.Query().Get("category")))
	statusFilter := strings.ToUpper(strings.TrimSpace(r.URL.Query().Get("status")))
	bookingIDFilter := strings.TrimSpace(r.URL.Query().Get("booking_id"))
	assignmentIDFilter := strings.TrimSpace(r.URL.Query().Get("driver_assignment_id"))
	taskCodeFilter := strings.TrimSpace(r.URL.Query().Get("task_code"))

	var (
		items          []DriverExpenseReportItem
		totalAmount    float64
		submittedCount int
		verifiedCount  int
	)
	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		conds := []string{"e.tenant_id = $1"}
		args := []any{tenantID}
		idx := 2
		if !scopeAll {
			conds = append(conds, fmt.Sprintf("(e.driver_user_id = $%d OR bd.user_id = $%d OR dad.user_id = $%d)", idx, idx, idx))
			args = append(args, *actorID)
			idx++
		}
		if catFilter != "" && isValidDriverExpenseCategory(catFilter) {
			conds = append(conds, fmt.Sprintf("e.expense_category = $%d", idx))
			args = append(args, catFilter)
			idx++
		}
		if statusFilter == "SUBMITTED" || statusFilter == "VERIFIED" || statusFilter == "REJECTED" {
			conds = append(conds, fmt.Sprintf("e.status = $%d", idx))
			args = append(args, statusFilter)
			idx++
		}
		if bookingUUID, pErr := uuid.Parse(bookingIDFilter); pErr == nil && bookingUUID != uuid.Nil {
			conds = append(conds, fmt.Sprintf("e.booking_id = $%d", idx))
			args = append(args, bookingUUID)
			idx++
		}
		if assignUUID, pErr := uuid.Parse(assignmentIDFilter); pErr == nil && assignUUID != uuid.Nil {
			conds = append(conds, fmt.Sprintf("e.driver_assignment_id = $%d", idx))
			args = append(args, assignUUID)
			idx++
		}
		if taskCodeFilter != "" {
			conds = append(conds, fmt.Sprintf("COALESCE(b.booking_code, da.assignment_code, '') ILIKE $%d", idx))
			args = append(args, "%"+taskCodeFilter+"%")
			idx++
		}

		query := `
			SELECT e.id, e.task_kind, e.booking_id, e.driver_assignment_id, e.trip_expense_id,
			       COALESCE(b.booking_code, da.assignment_code, '-') AS task_code,
			       CASE
			           WHEN e.task_kind = 'POOL_BOOKING' THEN COALESCE(v.plate_number || ' · ' || b.destination, 'Mobil Pool')
			           ELSE COALESCE(da.vehicle_note || ' · ' || da.destination, 'Non-Pool Direksi')
			       END AS task_label,
			       COALESCE(rep.full_name, '-') AS reporter_name,
			       COALESCE(rep.role::text, '') AS reporter_role,
			       COALESCE(bdu.full_name, dadu.full_name, rep.full_name, '-') AS driver_name,
			       e.expense_category, e.amount::double precision, e.liters::double precision,
			       COALESCE(e.merchant_name, ''), COALESCE(e.description, ''),
			       e.receipt_image_url, e.billed_to, e.status, e.expense_date, e.created_at, e.updated_at
			FROM ops_driver_expense_reports e
			LEFT JOIN bkg_bookings b ON b.id = e.booking_id AND b.tenant_id = e.tenant_id
			LEFT JOIN flt_vehicles v ON v.id = b.vehicle_id AND v.tenant_id = b.tenant_id
			LEFT JOIN emp_driver bd ON bd.id = b.internal_driver_id AND bd.tenant_id = b.tenant_id
			LEFT JOIN emp_user bdu ON bdu.id = bd.user_id AND bdu.tenant_id = b.tenant_id
			LEFT JOIN bkg_driver_assignments da ON da.id = e.driver_assignment_id AND da.tenant_id = e.tenant_id
			LEFT JOIN emp_driver dad ON dad.id = da.driver_id AND dad.tenant_id = da.tenant_id
			LEFT JOIN emp_user dadu ON dadu.id = dad.user_id AND dadu.tenant_id = da.tenant_id
			LEFT JOIN emp_user rep ON rep.id = e.driver_user_id AND rep.tenant_id = e.tenant_id
			WHERE ` + strings.Join(conds, " AND ") + `
			ORDER BY e.expense_date DESC, e.created_at DESC
			LIMIT 150
		`
		rows, qErr := tx.Query(ctx, query, args...)
		if qErr != nil {
			return qErr
		}
		defer rows.Close()

		items = make([]DriverExpenseReportItem, 0)
		for rows.Next() {
			var it DriverExpenseReportItem
			var bkgID, daID, teID uuid.NullUUID
			var liters sql.NullFloat64
			if err := rows.Scan(
				&it.ID, &it.TaskKind, &bkgID, &daID, &teID,
				&it.TaskCode, &it.TaskLabel,
				&it.ReporterName, &it.ReporterRole, &it.DriverName,
				&it.ExpenseCategory, &it.Amount, &liters,
				&it.MerchantName, &it.Description,
				&it.ReceiptImageURL, &it.BilledTo, &it.Status,
				&it.ExpenseDate, &it.CreatedAt, &it.UpdatedAt,
			); err != nil {
				return err
			}
			if bkgID.Valid {
				id := bkgID.UUID
				it.BookingID = &id
			}
			if daID.Valid {
				id := daID.UUID
				it.DriverAssignmentID = &id
			}
			if teID.Valid {
				id := teID.UUID
				it.TripExpenseID = &id
			}
			if liters.Valid {
				v := liters.Float64
				it.Liters = &v
			}
			it.ReceiptImageURL = h.signMediaURL(it.ReceiptImageURL, 2*time.Hour)
			totalAmount += it.Amount
			if it.Status == "SUBMITTED" {
				submittedCount++
			} else if it.Status == "VERIFIED" {
				verifiedCount++
			}
			items = append(items, it)
		}
		return rows.Err()
	})
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "LIST_EXPENSES_FAILED", err.Error())
		return
	}

	writeOK(w, http.StatusOK, "Daftar laporan biaya supir berhasil dimuat.", map[string]any{
		"total_amount":    totalAmount,
		"total_count":     len(items),
		"submitted_count": submittedCount,
		"verified_count":  verifiedCount,
		"items":           items,
	})
}

// CreateDriverExpense handles POST /api/v1/driver/expenses.
func (h *Handler) CreateDriverExpense(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	actorID, role, platform := actorFromReq(r)
	if actorID == nil {
		writeErr(w, http.StatusUnauthorized, "UNAUTHORIZED", "Identitas supir wajib diisi.")
		return
	}

	var req CreateDriverExpenseRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_JSON", "Payload laporan biaya tidak valid.")
		return
	}
	taskKind, ok := normalizeTaskKindParam(req.TaskKind)
	if !ok {
		writeErr(w, http.StatusUnprocessableEntity, "INVALID_TASK_KIND", "task_kind harus POOL_BOOKING atau DRIVER_ASSIGNMENT.")
		return
	}
	cat := strings.ToUpper(strings.TrimSpace(req.ExpenseCategory))
	if !isValidDriverExpenseCategory(cat) {
		writeErr(w, http.StatusUnprocessableEntity, "INVALID_EXPENSE_CATEGORY", "Kategori biaya tidak valid.")
		return
	}
	if req.Amount <= 0 {
		writeErr(w, http.StatusUnprocessableEntity, "INVALID_AMOUNT", "Nominal biaya wajib lebih besar dari 0.")
		return
	}
	receiptURL := pkg.StripMediaSignature(strings.TrimSpace(req.ReceiptImageURL))
	if !strings.HasPrefix(receiptURL, receiptURLPrefix) || strings.Contains(receiptURL, "..") {
		writeErr(w, http.StatusUnprocessableEntity, "RECEIPT_IMAGE_REQUIRED", "Foto nota wajib diunggah terlebih dahulu ke /pool/report/image.")
		return
	}
	billedTo := strings.ToUpper(strings.TrimSpace(req.BilledTo))
	if billedTo == "" {
		billedTo = "COMPANY"
	}
	if billedTo != "COMPANY" && billedTo != "PERSONAL" {
		writeErr(w, http.StatusUnprocessableEntity, "INVALID_BILLED_TO", "billed_to harus COMPANY atau PERSONAL.")
		return
	}
	if taskKind == "POOL_BOOKING" && (req.BookingID == nil || *req.BookingID == uuid.Nil) {
		writeErr(w, http.StatusUnprocessableEntity, "BOOKING_ID_REQUIRED", "booking_id wajib diisi untuk POOL_BOOKING.")
		return
	}
	if taskKind == "DRIVER_ASSIGNMENT" && (req.DriverAssignmentID == nil || *req.DriverAssignmentID == uuid.Nil) {
		writeErr(w, http.StatusUnprocessableEntity, "ASSIGNMENT_ID_REQUIRED", "driver_assignment_id wajib diisi untuk DRIVER_ASSIGNMENT.")
		return
	}
	expDate := time.Now()
	if req.ExpenseDate != nil && !req.ExpenseDate.IsZero() {
		expDate = *req.ExpenseDate
	}

	isAdminActor := strings.EqualFold(role, "ADMIN_GA") || strings.EqualFold(role, "SUPER_ADMIN")
	initialStatus := "SUBMITTED"
	if isAdminActor {
		initialStatus = "VERIFIED"
	}

	var created DriverExpenseReportItem
	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		var tripExpenseID *uuid.UUID
		var resolvedTaskCode, resolvedTaskLabel string
		var vehIDPtr *uuid.UUID
		if taskKind == "POOL_BOOKING" {
			var vehicleID uuid.UUID
			var costCenter sql.NullString
			var plate, dest string
			if err := tx.QueryRow(ctx, `
				SELECT b.vehicle_id, b.cost_center_code, b.booking_code, COALESCE(v.plate_number, ''), COALESCE(b.destination, '')
				FROM bkg_bookings b
				LEFT JOIN flt_vehicles v ON v.id = b.vehicle_id AND v.tenant_id = b.tenant_id
				WHERE b.tenant_id = $1 AND b.id = $2
			`, tenantID, *req.BookingID).Scan(&vehicleID, &costCenter, &resolvedTaskCode, &plate, &dest); err != nil {
				return errors.New("NOT_FOUND:Booking pool tidak ditemukan.")
			}
			vehIDPtr = &vehicleID
			if plate != "" {
				resolvedTaskLabel = plate + " · " + dest
			} else {
				resolvedTaskLabel = dest
			}
		}

		resFuelCode, resUnitPrice, resLiters := resolveFuelPriceAndLiters(
			ctx, tx, tenantID, cat, req.Amount, vehIDPtr, req.FuelTypeCode, req.UnitPricePerLiter, req.Liters,
		)
		fuelCodeStr := ""
		if resFuelCode != nil {
			fuelCodeStr = *resFuelCode
		}

		if taskKind == "POOL_BOOKING" && vehIDPtr != nil {
			var costCenter sql.NullString
			_ = tx.QueryRow(ctx, `SELECT cost_center_code FROM bkg_bookings WHERE tenant_id = $1 AND id = $2`, tenantID, *req.BookingID).Scan(&costCenter)
			var teID uuid.UUID
			coreType := mapToCoreExpenseType(cat)
			if err := tx.QueryRow(ctx, `
				INSERT INTO ops_trip_expenses (
					tenant_id, booking_id, vehicle_id, expense_type,
					amount, liters, fuel_type_code, unit_price_per_liter, is_full_tank,
					cost_center_code, receipt_url, billed_to, submitted_by
				) VALUES (
					$1, $2, $3, $4::public.expense_type,
					$5, $6, NULLIF($7, ''), $8, $9,
					NULLIF($10, ''), $11, $12::public.cost_bearer_type, $13
				) RETURNING id
			`, tenantID, *req.BookingID, *vehIDPtr, coreType, req.Amount, resLiters, fuelCodeStr, resUnitPrice, req.IsFullTank, costCenter.String, receiptURL, billedTo, *actorID).Scan(&teID); err == nil {
				tripExpenseID = &teID
			}
		} else {
			var vehicleNote, dest string
			if err := tx.QueryRow(ctx, `
				SELECT assignment_code, COALESCE(vehicle_note, ''), COALESCE(destination, '')
				FROM bkg_driver_assignments WHERE tenant_id = $1 AND id = $2
			`, tenantID, *req.DriverAssignmentID).Scan(&resolvedTaskCode, &vehicleNote, &dest); err != nil {
				return errors.New("NOT_FOUND:Penugasan supir non-pool tidak ditemukan.")
			}
			if vehicleNote != "" {
				resolvedTaskLabel = vehicleNote + " · " + dest
			} else {
				resolvedTaskLabel = dest
			}
		}

		var reporterName string
		_ = tx.QueryRow(ctx, `SELECT COALESCE(full_name, '-') FROM emp_user WHERE tenant_id = $1 AND id = $2`, tenantID, *actorID).Scan(&reporterName)

		var litersVal sql.NullFloat64
		var unitPriceVal sql.NullFloat64
		var fuelCodeVal sql.NullString
		var bkgID, daID, teID uuid.NullUUID
		err := tx.QueryRow(ctx, `
			INSERT INTO ops_driver_expense_reports (
				tenant_id, task_kind, booking_id, driver_assignment_id, trip_expense_id,
				driver_user_id, expense_category, amount, liters,
				fuel_type_code, unit_price_per_liter, is_full_tank,
				merchant_name, description,
				receipt_image_url, billed_to, status, expense_date
			) VALUES (
				$1, $2, $3, $4, $5,
				$6, $7, $8, $9,
				NULLIF($10, ''), $11, $12,
				NULLIF($13, ''), NULLIF($14, ''),
				$15, $16, $17, $18
			)
			RETURNING id, task_kind, booking_id, driver_assignment_id, trip_expense_id,
			          expense_category, amount::double precision, liters::double precision,
			          fuel_type_code, unit_price_per_liter::double precision, COALESCE(is_full_tank, FALSE),
			          COALESCE(merchant_name, ''), COALESCE(description, ''),
			          receipt_image_url, billed_to, status, expense_date, created_at, updated_at
		`,
			tenantID, taskKind, req.BookingID, req.DriverAssignmentID, tripExpenseID,
			*actorID, cat, req.Amount, resLiters,
			fuelCodeStr, resUnitPrice, req.IsFullTank,
			strings.TrimSpace(req.MerchantName), strings.TrimSpace(req.Description),
			receiptURL, billedTo, initialStatus, expDate,
		).Scan(
			&created.ID, &created.TaskKind, &bkgID, &daID, &teID,
			&created.ExpenseCategory, &created.Amount, &litersVal,
			&fuelCodeVal, &unitPriceVal, &created.IsFullTank,
			&created.MerchantName, &created.Description,
			&created.ReceiptImageURL, &created.BilledTo, &created.Status,
			&created.ExpenseDate, &created.CreatedAt, &created.UpdatedAt,
		)
		if err != nil {
			return err
		}
		if fuelCodeVal.Valid {
			c := fuelCodeVal.String
			created.FuelTypeCode = &c
		}
		if unitPriceVal.Valid {
			p := unitPriceVal.Float64
			created.UnitPricePerLiter = &p
		}
		created.TaskCode = resolvedTaskCode
		created.TaskLabel = resolvedTaskLabel
		created.ReporterName = reporterName
		created.ReporterRole = role
		created.ReceiptImageURL = h.signMediaURL(created.ReceiptImageURL, 2*time.Hour)
		if bkgID.Valid {
			id := bkgID.UUID
			created.BookingID = &id
		}
		if daID.Valid {
			id := daID.UUID
			created.DriverAssignmentID = &id
		}
		if teID.Valid {
			id := teID.UUID
			created.TripExpenseID = &id
		}
		if litersVal.Valid {
			v := litersVal.Float64
			created.Liters = &v
		}

		writeAuditLog(ctx, tx, tenantID, "USER", actorID, role, "EXPENSE", "DRIVER_EXPENSE_REPORTED", "ops_driver_expense_reports", created.ID.String(), map[string]any{
			"task_kind":         taskKind,
			"task_code":         resolvedTaskCode,
			"expense_category":  cat,
			"amount":            req.Amount,
			"receipt_image_url": receiptURL,
			"billed_to":         billedTo,
			"status":            initialStatus,
		}, strings.TrimSpace(req.Description), platform)
		return nil
	})
	if err != nil {
		if strings.HasPrefix(err.Error(), "NOT_FOUND:") {
			writeErr(w, http.StatusNotFound, "TASK_NOT_FOUND", strings.TrimPrefix(err.Error(), "NOT_FOUND:"))
			return
		}
		writeErr(w, http.StatusInternalServerError, "CREATE_EXPENSE_FAILED", err.Error())
		return
	}

	writeOK(w, http.StatusCreated, "Laporan biaya dan foto nota berhasil disimpan.", created)
}

// UpdateDriverExpense handles PATCH /api/v1/driver/expenses/{id}.
func (h *Handler) UpdateDriverExpense(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	actorID, role, platform := actorFromReq(r)
	if actorID == nil {
		writeErr(w, http.StatusUnauthorized, "UNAUTHORIZED", "Identitas supir wajib diisi.")
		return
	}
	expenseID, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_EXPENSE_ID", "UUID laporan biaya tidak valid.")
		return
	}

	var req UpdateDriverExpenseRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_JSON", "Payload update biaya tidak valid.")
		return
	}
	isAdmin := strings.EqualFold(role, "ADMIN_GA") || strings.EqualFold(role, "SUPER_ADMIN")

	var updated DriverExpenseReportItem
	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		var ownerID uuid.UUID
		var curStatus, curCat, curReceipt, curBilled, curMerchant, curDesc string
		var curAmount float64
		var curLiters sql.NullFloat64
		var curDate time.Time
		var teID uuid.NullUUID

		if err := tx.QueryRow(ctx, `
			SELECT driver_user_id, status, expense_category, amount::double precision, liters::double precision,
			       COALESCE(merchant_name, ''), COALESCE(description, ''), receipt_image_url, billed_to, expense_date, trip_expense_id
			FROM ops_driver_expense_reports
			WHERE tenant_id = $1 AND id = $2
			FOR UPDATE
		`, tenantID, expenseID).Scan(
			&ownerID, &curStatus, &curCat, &curAmount, &curLiters,
			&curMerchant, &curDesc, &curReceipt, &curBilled, &curDate, &teID,
		); err != nil {
			return errors.New("NOT_FOUND:Laporan biaya tidak ditemukan.")
		}
		if !isAdmin && ownerID != *actorID {
			return errors.New("FORBIDDEN:Anda hanya dapat memperbarui laporan biaya milik Anda sendiri.")
		}
		if curStatus != "SUBMITTED" && !isAdmin {
			return fmt.Errorf("CONFLICT:Laporan biaya berstatus %s tidak dapat diubah lagi.", curStatus)
		}

		nextCat := curCat
		if req.ExpenseCategory != nil {
			c := strings.ToUpper(strings.TrimSpace(*req.ExpenseCategory))
			if !isValidDriverExpenseCategory(c) {
				return errors.New("VALIDATION:Kategori biaya tidak valid.")
			}
			nextCat = c
		}
		nextAmount := curAmount
		if req.Amount != nil {
			if *req.Amount <= 0 {
				return errors.New("VALIDATION:Nominal biaya wajib > 0.")
			}
			nextAmount = *req.Amount
		}
		nextLiters := curLiters
		if req.Liters != nil {
			if *req.Liters > 0 {
				nextLiters = sql.NullFloat64{Float64: *req.Liters, Valid: true}
			} else {
				nextLiters = sql.NullFloat64{Valid: false}
			}
		}
		nextMerchant := curMerchant
		if req.MerchantName != nil {
			nextMerchant = strings.TrimSpace(*req.MerchantName)
		}
		nextDesc := curDesc
		if req.Description != nil {
			nextDesc = strings.TrimSpace(*req.Description)
		}
		nextReceipt := curReceipt
		if req.ReceiptImageURL != nil {
			u := pkg.StripMediaSignature(strings.TrimSpace(*req.ReceiptImageURL))
			if !strings.HasPrefix(u, receiptURLPrefix) || strings.Contains(u, "..") {
				return errors.New("VALIDATION:URL foto nota harus valid di bawah /pool/report/image/.")
			}
			nextReceipt = u
		}
		nextBilled := curBilled
		if req.BilledTo != nil {
			b := strings.ToUpper(strings.TrimSpace(*req.BilledTo))
			if b != "COMPANY" && b != "PERSONAL" {
				return errors.New("VALIDATION:billed_to harus COMPANY atau PERSONAL.")
			}
			nextBilled = b
		}
		nextStatus := curStatus
		auditAction := "DRIVER_EXPENSE_UPDATED"
		if req.Status != nil {
			if !isAdmin {
				return errors.New("FORBIDDEN:Hanya Admin GA atau Super Admin yang dapat memverifikasi atau menolak laporan biaya.")
			}
			st := strings.ToUpper(strings.TrimSpace(*req.Status))
			if st != "SUBMITTED" && st != "VERIFIED" && st != "REJECTED" {
				return errors.New("VALIDATION:status harus SUBMITTED, VERIFIED, atau REJECTED.")
			}
			if st != curStatus {
				auditAction = "DRIVER_EXPENSE_REVIEWED"
			}
			nextStatus = st
		}
		nextDate := curDate
		if req.ExpenseDate != nil && !req.ExpenseDate.IsZero() {
			nextDate = *req.ExpenseDate
		}

		var litersArg any
		if nextLiters.Valid {
			litersArg = nextLiters.Float64
		}

		// Muat & update metadata BBM bila dikirim
		var curFuelCode sql.NullString
		var curUnitPrice sql.NullFloat64
		var curIsFull bool
		var curBkgID uuid.NullUUID
		_ = tx.QueryRow(ctx, `
			SELECT fuel_type_code, unit_price_per_liter::double precision, COALESCE(is_full_tank, FALSE), booking_id
			FROM ops_driver_expense_reports WHERE tenant_id = $1 AND id = $2
		`, tenantID, expenseID).Scan(&curFuelCode, &curUnitPrice, &curIsFull, &curBkgID)

		var inFuelCode *string
		if curFuelCode.Valid {
			s := curFuelCode.String
			inFuelCode = &s
		}
		if req.FuelTypeCode != nil {
			s := strings.ToUpper(strings.TrimSpace(*req.FuelTypeCode))
			if s == "" {
				inFuelCode = nil
			} else {
				inFuelCode = &s
			}
		}
		var inUnitPrice *float64
		if curUnitPrice.Valid {
			v := curUnitPrice.Float64
			inUnitPrice = &v
		}
		if req.UnitPricePerLiter != nil {
			if *req.UnitPricePerLiter > 0 {
				v := *req.UnitPricePerLiter
				inUnitPrice = &v
			} else {
				inUnitPrice = nil
			}
		}
		var inLiters *float64
		if nextLiters.Valid {
			v := nextLiters.Float64
			inLiters = &v
		}
		var vehPtr *uuid.UUID
		if curBkgID.Valid {
			var vid uuid.UUID
			if qErr := tx.QueryRow(ctx, `SELECT vehicle_id FROM bkg_bookings WHERE tenant_id = $1 AND id = $2`, tenantID, curBkgID.UUID).Scan(&vid); qErr == nil {
				vehPtr = &vid
			}
		}
		resFuelCode, resUnitPrice, resLiters := resolveFuelPriceAndLiters(
			ctx, tx, tenantID, nextCat, nextAmount, vehPtr, inFuelCode, inUnitPrice, inLiters,
		)
		if resLiters != nil {
			litersArg = *resLiters
		}
		fuelCodeStr := ""
		if resFuelCode != nil {
			fuelCodeStr = *resFuelCode
		}
		nextIsFull := curIsFull
		if req.IsFullTank != nil {
			nextIsFull = *req.IsFullTank
		}

		var bkgID, daID, outTeID uuid.NullUUID
		var outLiters, outUnitPrice sql.NullFloat64
		var outFuelCode sql.NullString
		if err := tx.QueryRow(ctx, `
			UPDATE ops_driver_expense_reports
			SET expense_category = $3,
			    amount = $4,
			    liters = $5,
			    fuel_type_code = NULLIF($12, ''),
			    unit_price_per_liter = $13,
			    is_full_tank = $14,
			    merchant_name = NULLIF($6, ''),
			    description = NULLIF($7, ''),
			    receipt_image_url = $8,
			    billed_to = $9,
			    status = $10,
			    expense_date = $11,
			    updated_at = NOW()
			WHERE tenant_id = $1 AND id = $2
			RETURNING id, task_kind, booking_id, driver_assignment_id, trip_expense_id,
			          expense_category, amount::double precision, liters::double precision,
			          fuel_type_code, unit_price_per_liter::double precision, COALESCE(is_full_tank, FALSE),
			          COALESCE(merchant_name, ''), COALESCE(description, ''),
			          receipt_image_url, billed_to, status, expense_date, created_at, updated_at
		`, tenantID, expenseID, nextCat, nextAmount, litersArg, nextMerchant, nextDesc, nextReceipt, nextBilled, nextStatus, nextDate, fuelCodeStr, resUnitPrice, nextIsFull).Scan(
			&updated.ID, &updated.TaskKind, &bkgID, &daID, &outTeID,
			&updated.ExpenseCategory, &updated.Amount, &outLiters,
			&outFuelCode, &outUnitPrice, &updated.IsFullTank,
			&updated.MerchantName, &updated.Description,
			&updated.ReceiptImageURL, &updated.BilledTo, &updated.Status,
			&updated.ExpenseDate, &updated.CreatedAt, &updated.UpdatedAt,
		); err != nil {
			return err
		}
		if outFuelCode.Valid {
			c := outFuelCode.String
			updated.FuelTypeCode = &c
		}
		if outUnitPrice.Valid {
			p := outUnitPrice.Float64
			updated.UnitPricePerLiter = &p
		}
		updated.ReceiptImageURL = h.signMediaURL(updated.ReceiptImageURL, 2*time.Hour)
		if bkgID.Valid {
			id := bkgID.UUID
			updated.BookingID = &id
		}
		if daID.Valid {
			id := daID.UUID
			updated.DriverAssignmentID = &id
		}
		if outTeID.Valid {
			id := outTeID.UUID
			updated.TripExpenseID = &id
		}
		if outLiters.Valid {
			v := outLiters.Float64
			updated.Liters = &v
		}

		// Sinkronkan perubahan ke ops_trip_expenses bila terhubung.
		if teID.Valid {
			coreType := mapToCoreExpenseType(nextCat)
			_, _ = tx.Exec(ctx, `
				UPDATE ops_trip_expenses
				SET expense_type = $3::public.expense_type,
				    amount = $4,
				    liters = $5,
				    fuel_type_code = NULLIF($8, ''),
				    unit_price_per_liter = $9,
				    is_full_tank = $10,
				    receipt_url = $6,
				    billed_to = $7::public.cost_bearer_type
				WHERE tenant_id = $1 AND id = $2
			`, tenantID, teID.UUID, coreType, nextAmount, litersArg, nextReceipt, nextBilled, fuelCodeStr, resUnitPrice, nextIsFull)
		}

		writeAuditLog(ctx, tx, tenantID, "USER", actorID, role, "EXPENSE", auditAction, "ops_driver_expense_reports", expenseID.String(), map[string]any{
			"expense_category":  nextCat,
			"amount":            nextAmount,
			"receipt_image_url": nextReceipt,
			"billed_to":         nextBilled,
			"status":            nextStatus,
		}, nextDesc, platform)
		return nil
	})
	if err != nil {
		msg := err.Error()
		switch {
		case strings.HasPrefix(msg, "NOT_FOUND:"):
			writeErr(w, http.StatusNotFound, "EXPENSE_NOT_FOUND", strings.TrimPrefix(msg, "NOT_FOUND:"))
		case strings.HasPrefix(msg, "FORBIDDEN:"):
			writeErr(w, http.StatusForbidden, "FORBIDDEN", strings.TrimPrefix(msg, "FORBIDDEN:"))
		case strings.HasPrefix(msg, "CONFLICT:"):
			writeErr(w, http.StatusConflict, "EXPENSE_LOCKED", strings.TrimPrefix(msg, "CONFLICT:"))
		case strings.HasPrefix(msg, "VALIDATION:"):
			writeErr(w, http.StatusUnprocessableEntity, "VALIDATION_ERROR", strings.TrimPrefix(msg, "VALIDATION:"))
		default:
			writeErr(w, http.StatusInternalServerError, "UPDATE_EXPENSE_FAILED", msg)
		}
		return
	}

	writeOK(w, http.StatusOK, "Laporan biaya berhasil diperbarui.", updated)
}
