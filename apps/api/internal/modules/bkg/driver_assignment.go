package bkg

import (
	"context"
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"pool-station/api/internal/middleware"
	"pool-station/api/internal/modules/aud"
	"pool-station/api/internal/pkg"
)

// DriverAssignment represents a standalone driver-only assignment (non-pool / personal executive vehicle).
type DriverAssignment struct {
	ID                   uuid.UUID  `json:"id"`
	TenantID             uuid.UUID  `json:"tenant_id"`
	AssignmentCode       string     `json:"assignment_code"`
	DriverID             uuid.UUID  `json:"driver_id"`
	DriverName           string     `json:"driver_name"`
	DriverEmployeeID     string     `json:"driver_employee_id"`
	DriverUserID         uuid.UUID  `json:"driver_user_id"`
	RequesterID          uuid.UUID  `json:"requester_id"`
	RequesterName        string     `json:"requester_name"`
	RequesterDepartment  *string    `json:"requester_department,omitempty"`
	RequesterPhone       *string    `json:"requester_phone,omitempty"`
	AssignedBy           uuid.UUID  `json:"assigned_by"`
	AssignedByName       string     `json:"assigned_by_name"`
	AssignmentType       string     `json:"assignment_type"`
	VehicleNote          string     `json:"vehicle_note"`
	Destination          string     `json:"destination"`
	TripPurpose          string     `json:"trip_purpose"`
	StartTime            time.Time  `json:"start_time"`
	EndTime              time.Time  `json:"end_time"`
	BlockedRange         string     `json:"blocked_range"`
	Status               string     `json:"status"`
	Notes                *string    `json:"notes,omitempty"`
	CancelReason         *string    `json:"cancel_reason,omitempty"`
	DriverAckStatus      string     `json:"driver_ack_status"`
	DriverAckAt          *time.Time `json:"driver_ack_at,omitempty"`
	DriverAppealCategory *string    `json:"driver_appeal_category,omitempty"`
	DriverAppealReason   *string    `json:"driver_appeal_reason,omitempty"`
	GatePassQR           *string    `json:"gate_pass_qr,omitempty"`
	QRImageDataURL       string     `json:"qr_image_data_url,omitempty"`
	GateCheckoutAt       *time.Time `json:"gate_checkout_at,omitempty"`
	GateCheckoutByName   *string    `json:"gate_checkout_by_name,omitempty"`
	GateReturnedAt       *time.Time `json:"gate_returned_at,omitempty"`
	CreatedAt            time.Time  `json:"created_at"`
	UpdatedAt            time.Time  `json:"updated_at"`
}

// CreateDriverAssignmentRequest is the payload for POST /api/v1/driver-assignments.
type CreateDriverAssignmentRequest struct {
	DriverID       uuid.UUID `json:"driver_id"`
	RequesterID    uuid.UUID `json:"requester_id"`
	AssignmentType string    `json:"assignment_type,omitempty"`
	VehicleNote    string    `json:"vehicle_note,omitempty"`
	Destination    string    `json:"destination"`
	StartTime      time.Time `json:"start_time"`
	EndTime        time.Time `json:"end_time"`
	Notes          *string   `json:"notes,omitempty"`
}

// UpdateDriverAssignmentStatusRequest is the payload for PATCH /api/v1/driver-assignments/{id}/status.
type UpdateDriverAssignmentStatusRequest struct {
	Status                   string            `json:"status"`
	Reason                   string            `json:"reason,omitempty"`
	OdometerKM               *int              `json:"odometer_km,omitempty"`
	FuelLevelPct             *int              `json:"fuel_level_pct,omitempty"`
	Notes                    string            `json:"notes,omitempty"`
	DocumentChecklist        map[string]bool   `json:"document_checklist,omitempty"`
	PhotoURLs                []string          `json:"photo_urls,omitempty"`
	ReadyConfirmed           *bool             `json:"ready_confirmed,omitempty"`
	PreflightDurationSec     *int              `json:"preflight_duration_sec,omitempty"`
	PreflightDeclaration     *bool             `json:"preflight_declaration,omitempty"`
	AcknowledgedOpenIssueIDs []string          `json:"acknowledged_open_issue_ids,omitempty"`
	DriverClearanceStatus    string            `json:"driver_clearance_status,omitempty"`
	PreflightDamagePins      []json.RawMessage `json:"preflight_damage_pins,omitempty"`
	PostflightDamagePins     []json.RawMessage `json:"postflight_damage_pins,omitempty"`
	OdometerOverrideReason   string            `json:"odometer_override_reason,omitempty"`
}

// RescheduleDriverAssignmentRequest is the payload for PATCH /api/v1/driver-assignments/{id}/reschedule.
type RescheduleDriverAssignmentRequest struct {
	StartTime time.Time  `json:"start_time"`
	EndTime   time.Time  `json:"end_time"`
	DriverID  *uuid.UUID `json:"driver_id,omitempty"`
	Reason    *string    `json:"reason,omitempty"`
}

// ListDriverAssignmentsFilter holds query filters for GET /api/v1/driver-assignments.
type ListDriverAssignmentsFilter struct {
	DriverID     *uuid.UUID
	DriverUserID *uuid.UUID
	RequesterID  *uuid.UUID
	Status       string
	From         *time.Time
	To           *time.Time
	Page         int
	Limit        int
}

const driverAssignmentSelectColumns = `
	da.id,
	da.tenant_id,
	da.assignment_code,
	da.driver_id,
	du.full_name,
	du.employee_id,
	du.id,
	da.requester_id,
	ru.full_name,
	ru.department,
	ru.phone,
	da.assigned_by,
	au.full_name,
	da.assignment_type,
	da.vehicle_note,
	da.destination,
	da.trip_purpose,
	da.start_time,
	da.end_time,
	da.blocked_range::text,
	da.status,
	da.notes,
	da.cancel_reason,
	COALESCE(ack.ack_status, 'PENDING'),
	COALESCE(ack.confirmed_at, ack.appealed_at),
	ack.appeal_category,
	ack.appeal_reason,
	da.gate_pass_qr,
	da.gate_checkout_at,
	gc.full_name,
	da.gate_returned_at,
	da.created_at,
	da.updated_at
`

func scanDriverAssignment(row pgx.Row) (*DriverAssignment, error) {
	var a DriverAssignment
	if err := row.Scan(
		&a.ID,
		&a.TenantID,
		&a.AssignmentCode,
		&a.DriverID,
		&a.DriverName,
		&a.DriverEmployeeID,
		&a.DriverUserID,
		&a.RequesterID,
		&a.RequesterName,
		&a.RequesterDepartment,
		&a.RequesterPhone,
		&a.AssignedBy,
		&a.AssignedByName,
		&a.AssignmentType,
		&a.VehicleNote,
		&a.Destination,
		&a.TripPurpose,
		&a.StartTime,
		&a.EndTime,
		&a.BlockedRange,
		&a.Status,
		&a.Notes,
		&a.CancelReason,
		&a.DriverAckStatus,
		&a.DriverAckAt,
		&a.DriverAppealCategory,
		&a.DriverAppealReason,
		&a.GatePassQR,
		&a.GateCheckoutAt,
		&a.GateCheckoutByName,
		&a.GateReturnedAt,
		&a.CreatedAt,
		&a.UpdatedAt,
	); err != nil {
		return nil, err
	}
	qrToken := ""
	if a.GatePassQR != nil && strings.TrimSpace(*a.GatePassQR) != "" {
		qrToken = strings.TrimSpace(*a.GatePassQR)
	} else if a.Status == "IN_PROGRESS" && strings.TrimSpace(a.AssignmentCode) != "" {
		qrToken = "GP-" + strings.TrimSpace(a.AssignmentCode)
		a.GatePassQR = &qrToken
	}
	if qrToken != "" {
		a.QRImageDataURL = pkg.MakeQRDataURL(qrToken)
	}
	return &a, nil
}

// ListDriverAssignments queries standalone driver assignments with joined metadata.
func (r *Repository) ListDriverAssignments(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, filter ListDriverAssignmentsFilter) ([]DriverAssignment, int, error) {
	conditions := []string{"da.tenant_id = $1"}
	args := []any{tenantID}
	idx := 2

	if filter.DriverID != nil {
		conditions = append(conditions, fmt.Sprintf("da.driver_id = $%d", idx))
		args = append(args, *filter.DriverID)
		idx++
	}
	if filter.DriverUserID != nil {
		conditions = append(conditions, fmt.Sprintf("d.user_id = $%d", idx))
		args = append(args, *filter.DriverUserID)
		idx++
	}
	if filter.RequesterID != nil {
		conditions = append(conditions, fmt.Sprintf("da.requester_id = $%d", idx))
		args = append(args, *filter.RequesterID)
		idx++
	}
	if filter.Status != "" {
		conditions = append(conditions, fmt.Sprintf("da.status = $%d", idx))
		args = append(args, filter.Status)
		idx++
	}
	if filter.From != nil {
		conditions = append(conditions, fmt.Sprintf("da.end_time >= $%d", idx))
		args = append(args, *filter.From)
		idx++
	}
	if filter.To != nil {
		conditions = append(conditions, fmt.Sprintf("da.start_time <= $%d", idx))
		args = append(args, *filter.To)
		idx++
	}

	whereClause := strings.Join(conditions, " AND ")

	var total int
	countJoin := ""
	if filter.DriverUserID != nil {
		countJoin = "INNER JOIN emp_driver d ON d.id = da.driver_id AND d.tenant_id = da.tenant_id"
	}
	if err := tx.QueryRow(ctx, fmt.Sprintf(`SELECT COUNT(*) FROM bkg_driver_assignments da %s WHERE %s`, countJoin, whereClause), args...).Scan(&total); err != nil {
		return nil, 0, fmt.Errorf("count driver assignments: %w", err)
	}

	offset := (filter.Page - 1) * filter.Limit
	query := fmt.Sprintf(`
		SELECT %s
		FROM bkg_driver_assignments da
		INNER JOIN emp_driver d ON d.id = da.driver_id AND d.tenant_id = da.tenant_id
		INNER JOIN emp_user du ON du.id = d.user_id AND du.tenant_id = d.tenant_id
		INNER JOIN emp_user ru ON ru.id = da.requester_id AND ru.tenant_id = da.tenant_id
		INNER JOIN emp_user au ON au.id = da.assigned_by AND au.tenant_id = da.tenant_id
		LEFT JOIN ops_driver_acknowledgements ack
			ON ack.tenant_id = da.tenant_id
			AND ack.task_kind = 'DRIVER_ASSIGNMENT'
			AND ack.task_id = da.id
			AND ack.driver_user_id = du.id
		LEFT JOIN emp_user gc
			ON gc.id = da.gate_checkout_by
			AND gc.tenant_id = da.tenant_id
		WHERE %s
		ORDER BY da.start_time DESC, da.created_at DESC
		LIMIT $%d OFFSET $%d
	`, driverAssignmentSelectColumns, whereClause, idx, idx+1)
	queryArgs := append(append([]any{}, args...), filter.Limit, offset)

	rows, err := tx.Query(ctx, query, queryArgs...)
	if err != nil {
		return nil, 0, fmt.Errorf("list driver assignments: %w", err)
	}
	defer rows.Close()

	items := make([]DriverAssignment, 0)
	for rows.Next() {
		item, err := scanDriverAssignment(rows)
		if err != nil {
			return nil, 0, fmt.Errorf("scan driver assignment: %w", err)
		}
		items = append(items, *item)
	}
	return items, total, rows.Err()
}

// GetDriverAssignmentForUpdate locks and returns a single enriched driver assignment.
func (r *Repository) GetDriverAssignmentForUpdate(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID) (*DriverAssignment, error) {
	query := fmt.Sprintf(`
		SELECT %s
		FROM bkg_driver_assignments da
		INNER JOIN emp_driver d ON d.id = da.driver_id AND d.tenant_id = da.tenant_id
		INNER JOIN emp_user du ON du.id = d.user_id AND du.tenant_id = d.tenant_id
		INNER JOIN emp_user ru ON ru.id = da.requester_id AND ru.tenant_id = da.tenant_id
		INNER JOIN emp_user au ON au.id = da.assigned_by AND au.tenant_id = da.tenant_id
		LEFT JOIN ops_driver_acknowledgements ack
			ON ack.tenant_id = da.tenant_id
			AND ack.task_kind = 'DRIVER_ASSIGNMENT'
			AND ack.task_id = da.id
			AND ack.driver_user_id = du.id
		LEFT JOIN emp_user gc
			ON gc.id = da.gate_checkout_by
			AND gc.tenant_id = da.tenant_id
		WHERE da.tenant_id = $1 AND da.id = $2
		FOR UPDATE OF da
	`, driverAssignmentSelectColumns)

	item, err := scanDriverAssignment(tx.QueryRow(ctx, query, tenantID, id))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, fmt.Errorf("get driver assignment: %w", err)
	}
	return item, nil
}

// CreateDriverAssignment inserts a standalone driver-only assignment row.
func (r *Repository) CreateDriverAssignment(
	ctx context.Context,
	tx pgx.Tx,
	tenantID uuid.UUID,
	code string,
	driverID, requesterID, assignedBy uuid.UUID,
	assignmentType, vehicleNote, destination string,
	startTime, endTime, blockedEnd time.Time,
	notes *string,
) (*DriverAssignment, error) {
	const insertQuery = `
		INSERT INTO bkg_driver_assignments (
			tenant_id,
			assignment_code,
			driver_id,
			requester_id,
			assigned_by,
			assignment_type,
			vehicle_note,
			destination,
			trip_purpose,
			start_time,
			end_time,
			blocked_range,
			status,
			notes
		) VALUES (
			$1, $2, $3, $4, $5, $6, $7, $8, 'OPERASIONAL', $9, $10, tstzrange($9, $11, '[)'), 'SCHEDULED', $12
		)
		RETURNING id
	`

	var id uuid.UUID
	if err := tx.QueryRow(
		ctx,
		insertQuery,
		tenantID,
		code,
		driverID,
		requesterID,
		assignedBy,
		assignmentType,
		vehicleNote,
		destination,
		startTime,
		endTime,
		blockedEnd,
		notes,
	).Scan(&id); err != nil {
		return nil, err
	}

	return r.GetDriverAssignmentForUpdate(ctx, tx, tenantID, id)
}

// AssignmentInspectionPayload holds optional Pre-Flight / Post-Flight inspection columns persisted on bkg_driver_assignments.
type AssignmentInspectionPayload struct {
	OdometerKM               *int
	FuelLevelPct             *int
	ChecklistJSON            string
	PhotoURLsJSON            string
	Notes                    *string
	ReadyConfirmed           bool
	PreflightDurationSec     *int
	PreflightDeclaration     bool
	AcknowledgedIssueIDsJSON string
	DriverClearanceStatus    *string
	DamagePinsJSON           string
}

// UpdateDriverAssignmentStatus updates the status (and optional cancel reason / inspection dossier) of a driver assignment.
func (r *Repository) UpdateDriverAssignmentStatus(
	ctx context.Context,
	tx pgx.Tx,
	tenantID, id uuid.UUID,
	status string,
	cancelReason *string,
	insp *AssignmentInspectionPayload,
) (*DriverAssignment, error) {
	switch status {
	case "IN_PROGRESS":
		var (
			odo, fuel, preDur *int
			notes             *string
			ready, preDecl    bool
		)
		chkJSON := "{}"
		photoJSON := "[]"
		ackJSON := "[]"
		pinsJSON := "[]"
		if insp != nil {
			odo = insp.OdometerKM
			fuel = insp.FuelLevelPct
			preDur = insp.PreflightDurationSec
			preDecl = insp.PreflightDeclaration
			if strings.TrimSpace(insp.ChecklistJSON) != "" {
				chkJSON = insp.ChecklistJSON
			}
			if strings.TrimSpace(insp.PhotoURLsJSON) != "" {
				photoJSON = insp.PhotoURLsJSON
			}
			if strings.TrimSpace(insp.AcknowledgedIssueIDsJSON) != "" {
				ackJSON = insp.AcknowledgedIssueIDsJSON
			}
			if strings.TrimSpace(insp.DamagePinsJSON) != "" {
				pinsJSON = insp.DamagePinsJSON
			}
			notes = insp.Notes
			ready = insp.ReadyConfirmed
		}
		const startQuery = `
			UPDATE bkg_driver_assignments
			SET
				status = 'IN_PROGRESS',
				gate_pass_qr = COALESCE(NULLIF(gate_pass_qr, ''), 'GP-' || assignment_code),
				actual_started_at = COALESCE(actual_started_at, NOW()),
				start_odometer_km = COALESCE($3, start_odometer_km),
				start_fuel_pct = COALESCE($4, start_fuel_pct),
				start_checklist_json = CASE WHEN $5::jsonb <> '{}'::jsonb THEN $5::jsonb ELSE start_checklist_json END,
				start_photo_urls = CASE WHEN jsonb_array_length($6::jsonb) > 0 THEN $6::jsonb ELSE start_photo_urls END,
				start_notes = COALESCE(NULLIF($7, ''), start_notes),
				start_ready_confirmed = start_ready_confirmed OR $8,
				preflight_duration_sec = COALESCE($9, preflight_duration_sec),
				preflight_declaration = preflight_declaration OR $10,
				preflight_declared_at = CASE WHEN $10 THEN COALESCE(preflight_declared_at, NOW()) ELSE preflight_declared_at END,
				acknowledged_open_issue_ids = CASE WHEN jsonb_array_length($11::jsonb) > 0 THEN $11::jsonb ELSE acknowledged_open_issue_ids END,
				preflight_damage_pins = CASE WHEN jsonb_array_length($12::jsonb) > 0 THEN $12::jsonb ELSE preflight_damage_pins END,
				updated_at = NOW()
			WHERE tenant_id = $1 AND id = $2
		`
		if _, err := tx.Exec(ctx, startQuery, tenantID, id, odo, fuel, chkJSON, photoJSON, notes, ready, preDur, preDecl, ackJSON, pinsJSON); err != nil {
			return nil, err
		}
	case "COMPLETED":
		var (
			odo, fuel *int
			notes     *string
			clearance *string
			ready     bool
		)
		photoJSON := "[]"
		pinsJSON := "[]"
		if insp != nil {
			odo = insp.OdometerKM
			fuel = insp.FuelLevelPct
			clearance = insp.DriverClearanceStatus
			if strings.TrimSpace(insp.PhotoURLsJSON) != "" {
				photoJSON = insp.PhotoURLsJSON
			}
			if strings.TrimSpace(insp.DamagePinsJSON) != "" {
				pinsJSON = insp.DamagePinsJSON
			}
			notes = insp.Notes
			ready = insp.ReadyConfirmed
		}
		const endQuery = `
			UPDATE bkg_driver_assignments
			SET
				status = 'COMPLETED',
				actual_completed_at = COALESCE(actual_completed_at, NOW()),
				end_odometer_km = COALESCE($3, end_odometer_km),
				end_fuel_pct = COALESCE($4, end_fuel_pct),
				end_photo_urls = CASE WHEN jsonb_array_length($5::jsonb) > 0 THEN $5::jsonb ELSE end_photo_urls END,
				end_notes = COALESCE(NULLIF($6, ''), end_notes),
				end_ready_confirmed = end_ready_confirmed OR $7,
				driver_clearance_status = COALESCE($8, driver_clearance_status),
				postflight_damage_pins = CASE WHEN jsonb_array_length($9::jsonb) > 0 THEN $9::jsonb ELSE postflight_damage_pins END,
				updated_at = NOW()
			WHERE tenant_id = $1 AND id = $2
		`
		if _, err := tx.Exec(ctx, endQuery, tenantID, id, odo, fuel, photoJSON, notes, ready, clearance, pinsJSON); err != nil {
			return nil, err
		}
	default:
		const cancelQuery = `
			UPDATE bkg_driver_assignments
			SET
				status = $3,
				cancel_reason = COALESCE($4, cancel_reason),
				updated_at = NOW()
			WHERE tenant_id = $1 AND id = $2
		`
		if _, err := tx.Exec(ctx, cancelQuery, tenantID, id, status, cancelReason); err != nil {
			return nil, err
		}
	}
	return r.GetDriverAssignmentForUpdate(ctx, tx, tenantID, id)
}

// HasActiveDriverScheduleConflictForAssignment checks overlap against APPROVED/CHECKED_OUT pool bookings
// AND active driver-only assignments excluding the target assignment itself.
func (r *Repository) HasActiveDriverScheduleConflictForAssignment(
	ctx context.Context,
	tx pgx.Tx,
	tenantID, driverID uuid.UUID,
	start, blockedEnd time.Time,
	excludeAssignmentID uuid.UUID,
) (bool, error) {
	const query = `
SELECT (
	EXISTS (
		SELECT 1
		FROM bkg_bookings
		WHERE tenant_id = $1
		  AND internal_driver_id = $2
		  AND status IN ('APPROVED'::public.booking_status, 'CHECKED_OUT'::public.booking_status)
		  AND blocked_range && tstzrange($3, $4, '[)')
	)
	OR EXISTS (
		SELECT 1
		FROM bkg_driver_assignments
		WHERE tenant_id = $1
		  AND driver_id = $2
		  AND id <> $5::uuid
		  AND status IN ('SCHEDULED', 'IN_PROGRESS')
		  AND blocked_range && tstzrange($3, $4, '[)')
	)
)
`
	var conflict bool
	if err := tx.QueryRow(ctx, query, tenantID, driverID, start, blockedEnd, excludeAssignmentID).Scan(&conflict); err != nil {
		return false, fmt.Errorf("check driver assignment schedule conflict: %w", err)
	}
	return conflict, nil
}

// UpdateDriverAssignmentSchedule updates driver_id, start_time, end_time, and blocked_range of a driver assignment.
func (r *Repository) UpdateDriverAssignmentSchedule(
	ctx context.Context,
	tx pgx.Tx,
	tenantID, id, driverID uuid.UUID,
	startTime, endTime, blockedEnd time.Time,
) (*DriverAssignment, error) {
	const updateQuery = `
		UPDATE bkg_driver_assignments
		SET
			driver_id = $3,
			start_time = $4,
			end_time = $5,
			blocked_range = tstzrange($4, $6, '[)'),
			updated_at = NOW()
		WHERE tenant_id = $1 AND id = $2
	`
	if _, err := tx.Exec(ctx, updateQuery, tenantID, id, driverID, startTime, endTime, blockedEnd); err != nil {
		return nil, err
	}
	return r.GetDriverAssignmentForUpdate(ctx, tx, tenantID, id)
}

// ListDriverAssignments returns paginated standalone driver-only assignments for the tenant.
func (s *Service) ListDriverAssignments(ctx context.Context, filter ListDriverAssignmentsFilter) ([]DriverAssignment, pkg.ApiMeta, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.ApiMeta{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}

	if filter.Status != "" {
		filter.Status = strings.ToUpper(strings.TrimSpace(filter.Status))
		switch filter.Status {
		case "SCHEDULED", "IN_PROGRESS", "COMPLETED", "CANCELLED":
		default:
			return nil, pkg.ApiMeta{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_STATUS", "Status penugasan supir harus SCHEDULED, IN_PROGRESS, COMPLETED, atau CANCELLED")
		}
	}
	if middleware.IsDriverOnly(meta) {
		if meta.UserID == nil {
			return []DriverAssignment{}, pkg.ApiMeta{Page: 1, Limit: 50, Total: 0}, nil
		}
		filter.DriverUserID = meta.UserID
		filter.DriverID = nil
	}
	if filter.Page <= 0 {
		filter.Page = 1
	}
	if filter.Limit <= 0 {
		filter.Limit = 50
	} else if filter.Limit > 200 {
		filter.Limit = 200
	}

	var (
		items []DriverAssignment
		total int
	)
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, count, err := s.repo.ListDriverAssignments(ctx, tx, meta.TenantID, filter)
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

// CreateDriverAssignment assigns an internal driver separately (non-pool / personal executive vehicle).
func (s *Service) CreateDriverAssignment(ctx context.Context, req CreateDriverAssignmentRequest) (*DriverAssignment, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi")
	}
	if !middleware.HasRole(meta, "SUPER_ADMIN", "ADMIN_GA") {
		return nil, pkg.NewAppError(http.StatusForbidden, "FORBIDDEN", "Hanya SUPER_ADMIN atau ADMIN_GA (SPV Supir) yang dapat menugaskan supir terpisah")
	}

	if req.DriverID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_DRIVER_ID", "driver_id wajib diisi")
	}
	if req.RequesterID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_REQUESTER_ID", "requester_id (pejabat/karyawan didampingi) wajib diisi")
	}
	req.Destination = strings.TrimSpace(req.Destination)
	if req.Destination == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_DESTINATION", "destination wajib diisi")
	}
	if req.StartTime.IsZero() || req.EndTime.IsZero() || !req.EndTime.After(req.StartTime) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TIME_RANGE", "end_time harus lebih besar dari start_time")
	}

	assignmentType := strings.ToUpper(strings.TrimSpace(req.AssignmentType))
	if assignmentType == "" {
		assignmentType = "DRIVER_ONLY"
	}
	if assignmentType != "DRIVER_ONLY" && assignmentType != "STANDBY_EVENT" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_ASSIGNMENT_TYPE", "assignment_type harus DRIVER_ONLY atau STANDBY_EVENT")
	}

	vehicleNote := strings.TrimSpace(req.VehicleNote)
	if vehicleNote == "" {
		vehicleNote = "Kendaraan Pribadi / Non-Pool"
	}

	var created *DriverAssignment
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		policy, err := s.repo.GetTenantPolicy(ctx, tx, meta.TenantID)
		if err != nil {
			return err
		}
		blockedEnd := req.EndTime.Add(time.Duration(policy.DefaultBufferMinutes) * time.Minute)

		actor, err := s.repo.GetUser(ctx, tx, meta.TenantID, *meta.UserID)
		if err != nil {
			return err
		}
		if actor == nil {
			return pkg.NewAppError(http.StatusNotFound, "USER_NOT_FOUND", "User penugas tidak ditemukan")
		}

		requester, err := s.repo.GetUser(ctx, tx, meta.TenantID, req.RequesterID)
		if err != nil {
			return err
		}
		if requester == nil {
			return pkg.NewAppError(http.StatusNotFound, "REQUESTER_NOT_FOUND", "Pejabat/karyawan didampingi tidak ditemukan")
		}
		if requester.Status != "ACTIVE" {
			return pkg.NewAppError(http.StatusForbidden, "USER_NOT_ACTIVE", "Akun pejabat/karyawan tidak aktif")
		}

		exists, available, err := s.repo.DriverExistsAndAvailable(ctx, tx, meta.TenantID, req.DriverID)
		if err != nil {
			return err
		}
		if !exists {
			return pkg.NewAppError(http.StatusNotFound, "DRIVER_NOT_FOUND", "Supir internal tidak ditemukan")
		}
		if !available {
			return pkg.NewAppError(http.StatusConflict, "DRIVER_UNAVAILABLE", "Supir internal sedang tidak tersedia")
		}

		_, hasAbsence, err := s.repo.CheckDriverSchedule(ctx, tx, meta.TenantID, req.DriverID, req.StartTime, req.EndTime)
		if err != nil {
			return err
		}
		if hasAbsence {
			return pkg.NewAppError(
				http.StatusConflict,
				"BOOKING_CONFLICT_DRIVER_SCHEDULE",
				"Supir internal sedang tidak masuk (CUTI/SAKIT/IZIN/ALPA) pada rentang waktu tersebut",
			)
		}

		conflict, err := s.repo.HasActiveDriverBookingConflict(ctx, tx, meta.TenantID, req.DriverID, req.StartTime, blockedEnd, nil)
		if err != nil {
			return err
		}
		if conflict {
			return pkg.NewAppError(
				http.StatusConflict,
				"DRIVER_ASSIGNMENT_CONFLICT",
				fmt.Sprintf("Supir internal sudah memiliki booking mobil pool atau penugasan lain yang bentrok pada rentang waktu tersebut (termasuk buffer %d menit).", policy.DefaultBufferMinutes),
			)
		}

		code := generateDriverAssignmentCode(req.StartTime)
		item, err := s.repo.CreateDriverAssignment(
			ctx,
			tx,
			meta.TenantID,
			code,
			req.DriverID,
			req.RequesterID,
			*meta.UserID,
			assignmentType,
			vehicleNote,
			req.Destination,
			req.StartTime,
			req.EndTime,
			blockedEnd,
			trimPtr(req.Notes),
		)
		if err != nil {
			return mapPgError(err)
		}

		reason := fmt.Sprintf("Penugasan supir terpisah (%s) untuk %s — %s", vehicleNote, requester.FullName, req.Destination)
		if err := upsertDriverTaskAckAndNotify(
			ctx, tx, meta.TenantID,
			"DRIVER_ASSIGNMENT", item.ID, req.DriverID,
			false, "NEW_DRIVER_ASSIGNMENT",
			"Penugasan Non-Pool Direksi — Mohon Konfirmasi",
			fmt.Sprintf("Mendampingi %s (%s) tujuan %s. Kode %s — mohon konfirmasi penerimaan.", requester.FullName, vehicleNote, req.Destination, item.AssignmentCode),
			true,
		); err != nil {
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(
			ctx,
			"bkg",
			"DRIVER_ASSIGNMENT_CREATED",
			"bkg_driver_assignments",
			item.ID.String(),
			nil,
			item,
			reason,
		)); err != nil {
			return err
		}

		created = item
		return nil
	})
	if err != nil {
		return nil, err
	}
	if created != nil {
		s.emitEvent(meta.TenantID, "driver_assignment.created", map[string]any{
			"assignment_id":   created.ID,
			"assignment_code": created.AssignmentCode,
			"driver_id":       created.DriverID,
			"driver_user_id":  created.DriverUserID,
			"requester_id":    created.RequesterID,
			"status":          created.Status,
		})
	}
	return created, nil
}

// UpdateDriverAssignmentStatus transitions a driver assignment's lifecycle state.
func (s *Service) UpdateDriverAssignmentStatus(ctx context.Context, id uuid.UUID, req UpdateDriverAssignmentStatusRequest) (*DriverAssignment, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi")
	}

	nextStatus := strings.ToUpper(strings.TrimSpace(req.Status))
	switch nextStatus {
	case "IN_PROGRESS", "COMPLETED", "CANCELLED":
	default:
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_STATUS", "status harus IN_PROGRESS, COMPLETED, atau CANCELLED")
	}

	reason := strings.TrimSpace(req.Reason)
	if nextStatus == "CANCELLED" && reason == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "REASON_REQUIRED", "reason wajib diisi saat membatalkan penugasan supir")
	}

	var updated *DriverAssignment
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetDriverAssignmentForUpdate(ctx, tx, meta.TenantID, id)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "ASSIGNMENT_NOT_FOUND", "Penugasan supir tidak ditemukan")
		}

		isAdmin := middleware.HasRole(meta, "SUPER_ADMIN", "ADMIN_GA")
		isAssignedDriver := before.DriverUserID == *meta.UserID
		if !isAdmin && !isAssignedDriver {
			return pkg.NewAppError(http.StatusForbidden, "FORBIDDEN", "Hanya SUPER_ADMIN, ADMIN_GA, atau supir yang ditugaskan yang dapat memperbarui status ini")
		}

		valid := false
		switch before.Status {
		case "SCHEDULED":
			valid = nextStatus == "IN_PROGRESS" || nextStatus == "COMPLETED" || nextStatus == "CANCELLED"
		case "IN_PROGRESS":
			valid = nextStatus == "COMPLETED" || nextStatus == "CANCELLED"
		}
		if !valid {
			return pkg.NewAppError(
				http.StatusConflict,
				"INVALID_STATUS_TRANSITION",
				fmt.Sprintf("Penugasan berstatus %s tidak dapat diubah menjadi %s", before.Status, nextStatus),
			)
		}

		if before.Status == "SCHEDULED" && nextStatus == "IN_PROGRESS" && !isAdmin {
			if !strings.EqualFold(before.DriverAckStatus, "CONFIRMED") {
				return pkg.NewAppError(
					http.StatusConflict,
					"DRIVER_ACK_REQUIRED",
					"Konfirmasi terima penugasan terlebih dahulu agar status menjadi Terjadwalkan sebelum memulai tugas.",
				)
			}
			wibLoc := time.FixedZone("WIB", 7*3600)
			nowLocal := time.Now().In(wibLoc)
			startLocal := before.StartTime.In(wibLoc)
			todayNum := nowLocal.Year()*10000 + int(nowLocal.Month())*100 + nowLocal.Day()
			startNum := startLocal.Year()*10000 + int(startLocal.Month())*100 + startLocal.Day()
			if todayNum < startNum {
				return pkg.NewAppError(
					http.StatusConflict,
					"SCHEDULED_FUTURE_DATE",
					fmt.Sprintf("Penugasan berstatus Terjadwalkan dan baru dapat dimulai pada tanggal jadwal (%s).", startLocal.Format("02 Jan 2006")),
				)
			}
		}

		if err := pkg.ValidateNoLocalDeviceMediaPath(req.PhotoURLs); err != nil {
			return err
		}
		cleanPhotos := make([]string, 0, len(req.PhotoURLs))
		for _, u := range req.PhotoURLs {
			if s := pkg.StripMediaSignature(strings.TrimSpace(u)); s != "" {
				cleanPhotos = append(cleanPhotos, s)
			}
		}
		// Validate & strip signatures on damage pin photos too.
		sanitizePins := func(rawPins []json.RawMessage) (string, error) {
			if len(rawPins) == 0 {
				return "[]", nil
			}
			out := make([]map[string]any, 0, len(rawPins))
			urls := make([]string, 0, len(rawPins))
			for _, rp := range rawPins {
				var m map[string]any
				if json.Unmarshal(rp, &m) != nil || m == nil {
					continue
				}
				if pu, ok := m["photo_url"].(string); ok && strings.TrimSpace(pu) != "" {
					urls = append(urls, pu)
					m["photo_url"] = pkg.StripMediaSignature(strings.TrimSpace(pu))
				}
				out = append(out, m)
			}
			if err := pkg.ValidateNoLocalDeviceMediaPath(urls); err != nil {
				return "", err
			}
			b, _ := json.Marshal(out)
			return string(b), nil
		}
		prePinsJSON, err := sanitizePins(req.PreflightDamagePins)
		if err != nil {
			return err
		}
		postPinsJSON, err := sanitizePins(req.PostflightDamagePins)
		if err != nil {
			return err
		}
		trimmedNotes := strings.TrimSpace(req.Notes)
		clearance := strings.ToUpper(strings.TrimSpace(req.DriverClearanceStatus))
		if nextStatus == "COMPLETED" {
			if clearance == "" {
				clearance = "GO"
			}
			switch clearance {
			case "GO", "GO_WITH_DEFECT", "NO_GO":
			default:
				return pkg.NewAppError(http.StatusUnprocessableEntity, "INVALID_CLEARANCE_STATUS", "driver_clearance_status harus GO, GO_WITH_DEFECT, atau NO_GO.")
			}
		}

		if !isAdmin && (nextStatus == "IN_PROGRESS" || nextStatus == "COMPLETED") {
			if req.OdometerKM == nil || *req.OdometerKM <= 0 {
				return pkg.NewAppError(
					http.StatusUnprocessableEntity,
					"ODOMETER_REQUIRED",
					"Odometer wajib diisi (> 0 km).",
				)
			}
			if len(cleanPhotos) < 5 {
				return pkg.NewAppError(
					http.StatusUnprocessableEntity,
					"PHOTOS_5_REQUIRED",
					"Wajib melampirkan 5 foto (Depan+Plat, Samping Kiri, Belakang+Plat, Samping Kanan, serta Odo & BBM Bar).",
				)
			}
			if len(trimmedNotes) < 3 {
				return pkg.NewAppError(
					http.StatusUnprocessableEntity,
					"NOTES_REQUIRED",
					"Catatan kondisi kendaraan / kejadian di jalan wajib diisi minimal 3 karakter.",
				)
			}
			if nextStatus == "IN_PROGRESS" && len(req.DocumentChecklist) > 0 {
				for _, ok := range req.DocumentChecklist {
					if !ok {
						return pkg.NewAppError(
							http.StatusUnprocessableEntity,
							"DOCUMENTS_INCOMPLETE",
							"Semua checklist kesiapan dokumen wajib dipastikan siap sebelum memulai tugas.",
						)
					}
				}
			}
			if nextStatus == "IN_PROGRESS" && req.PreflightDeclaration != nil && !*req.PreflightDeclaration {
				return pkg.NewAppError(
					http.StatusUnprocessableEntity,
					"PREFLIGHT_DECLARATION_REQUIRED",
					"Pernyataan kelayakan jalan Pre-Flight wajib disetujui sebelum memulai tugas.",
				)
			}
			if req.ReadyConfirmed != nil && !*req.ReadyConfirmed {
				return pkg.NewAppError(
					http.StatusUnprocessableEntity,
					"READY_CONFIRM_REQUIRED",
					"Centang konfirmasi kesiapan terlebih dahulu.",
				)
			}
		}

		var cancelReason *string
		if nextStatus == "CANCELLED" {
			cancelReason = &reason
		}
		var inspPayload *AssignmentInspectionPayload
		if nextStatus == "IN_PROGRESS" || nextStatus == "COMPLETED" {
			chkJSON := "{}"
			if len(req.DocumentChecklist) > 0 {
				if raw, mErr := json.Marshal(req.DocumentChecklist); mErr == nil {
					chkJSON = string(raw)
				}
			}
			photoJSON := "[]"
			if len(cleanPhotos) > 0 {
				if raw, mErr := json.Marshal(cleanPhotos); mErr == nil {
					photoJSON = string(raw)
				}
			}
			ackJSON := "[]"
			if len(req.AcknowledgedOpenIssueIDs) > 0 {
				if raw, mErr := json.Marshal(req.AcknowledgedOpenIssueIDs); mErr == nil {
					ackJSON = string(raw)
				}
			}
			var notesPtr *string
			if trimmedNotes != "" {
				n := trimmedNotes
				notesPtr = &n
			}
			preDecl := false
			if req.PreflightDeclaration != nil {
				preDecl = *req.PreflightDeclaration
			} else if req.ReadyConfirmed == nil || *req.ReadyConfirmed {
				preDecl = true
			}
			var clearancePtr *string
			pinsJSON := prePinsJSON
			if nextStatus == "COMPLETED" {
				c := clearance
				clearancePtr = &c
				pinsJSON = postPinsJSON
			}
			inspPayload = &AssignmentInspectionPayload{
				OdometerKM:               req.OdometerKM,
				FuelLevelPct:             req.FuelLevelPct,
				ChecklistJSON:            chkJSON,
				PhotoURLsJSON:            photoJSON,
				Notes:                    notesPtr,
				ReadyConfirmed:           req.ReadyConfirmed == nil || *req.ReadyConfirmed,
				PreflightDurationSec:     req.PreflightDurationSec,
				PreflightDeclaration:     preDecl,
				AcknowledgedIssueIDsJSON: ackJSON,
				DriverClearanceStatus:    clearancePtr,
				DamagePinsJSON:           pinsJSON,
			}
		}
		after, err := s.repo.UpdateDriverAssignmentStatus(ctx, tx, meta.TenantID, id, nextStatus, cancelReason, inspPayload)
		if err != nil {
			return err
		}

		auditReason := reason
		if auditReason == "" {
			if trimmedNotes != "" {
				auditReason = trimmedNotes
			} else {
				auditReason = fmt.Sprintf("Status penugasan supir diubah: %s -> %s", before.Status, nextStatus)
			}
		}
		var auditAfter any = after
		if nextStatus == "IN_PROGRESS" || nextStatus == "COMPLETED" {
			phase := "START"
			if nextStatus == "COMPLETED" {
				phase = "END"
			}
			auditAfter = map[string]any{
				"assignment": after,
				"inspection": map[string]any{
					"phase":              phase,
					"odometer_km":        req.OdometerKM,
					"fuel_level_pct":     req.FuelLevelPct,
					"document_checklist": req.DocumentChecklist,
					"photo_urls":         cleanPhotos,
					"notes":              trimmedNotes,
					"ready_confirmed":    req.ReadyConfirmed == nil || *req.ReadyConfirmed,
				},
			}
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(
			ctx,
			"bkg",
			"DRIVER_ASSIGNMENT_STATUS_UPDATED",
			"bkg_driver_assignments",
			after.ID.String(),
			before,
			auditAfter,
			auditReason,
		)); err != nil {
			return err
		}

		updated = after
		return nil
	})
	if err != nil {
		return nil, err
	}
	if updated != nil {
		s.emitEvent(meta.TenantID, "driver_assignment.status_updated", map[string]any{
			"assignment_id":           updated.ID,
			"assignment_code":         updated.AssignmentCode,
			"driver_id":               updated.DriverID,
			"driver_user_id":          updated.DriverUserID,
			"requester_id":            updated.RequesterID,
			"status":                  updated.Status,
			"driver_clearance_status": strings.ToUpper(strings.TrimSpace(req.DriverClearanceStatus)),
		})
	}
	return updated, nil
}

// RescheduleDriverAssignment moves or resizes a standalone driver assignment with HRIS/conflict checks and audit logging.
func (s *Service) RescheduleDriverAssignment(ctx context.Context, id uuid.UUID, req RescheduleDriverAssignmentRequest) (*DriverAssignment, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi")
	}
	if !middleware.HasRole(meta, "SUPER_ADMIN", "ADMIN_GA") {
		return nil, pkg.NewAppError(http.StatusForbidden, "FORBIDDEN", "Hanya SUPER_ADMIN atau ADMIN_GA yang dapat menjadwal ulang penugasan supir")
	}
	if req.StartTime.IsZero() || req.EndTime.IsZero() || !req.EndTime.After(req.StartTime) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TIME_RANGE", "end_time harus lebih besar dari start_time")
	}
	if req.EndTime.Sub(req.StartTime) < 15*time.Minute {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TIME_RANGE", "Durasi penugasan supir minimal 15 menit")
	}

	var updated *DriverAssignment
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetDriverAssignmentForUpdate(ctx, tx, meta.TenantID, id)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "ASSIGNMENT_NOT_FOUND", "Penugasan supir tidak ditemukan")
		}

		switch before.Status {
		case "SCHEDULED", "IN_PROGRESS":
		default:
			return pkg.NewAppError(
				http.StatusConflict,
				"INVALID_STATUS",
				fmt.Sprintf("Penugasan berstatus %s tidak dapat dijadwal ulang", before.Status),
			)
		}

		targetDriverID := before.DriverID
		if req.DriverID != nil && *req.DriverID != uuid.Nil {
			targetDriverID = *req.DriverID
		}
		effectiveStart := req.StartTime
		if before.Status == "IN_PROGRESS" {
			if targetDriverID != before.DriverID {
				return pkg.NewAppError(
					http.StatusConflict,
					"IN_PROGRESS_EXTEND_ONLY",
					"Penugasan yang sedang berjalan tidak dapat dipindahkan ke supir lain",
				)
			}
			effectiveStart = before.StartTime
		}
		if !req.EndTime.After(effectiveStart) || req.EndTime.Sub(effectiveStart) < 15*time.Minute {
			return pkg.NewAppError(http.StatusBadRequest, "INVALID_TIME_RANGE", "Waktu selesai minimal 15 menit setelah waktu mulai")
		}

		policy, err := s.repo.GetTenantPolicy(ctx, tx, meta.TenantID)
		if err != nil {
			return err
		}
		blockedEnd := req.EndTime.Add(time.Duration(policy.DefaultBufferMinutes) * time.Minute)

		if targetDriverID != before.DriverID {
			exists, available, err := s.repo.DriverExistsAndAvailable(ctx, tx, meta.TenantID, targetDriverID)
			if err != nil {
				return err
			}
			if !exists {
				return pkg.NewAppError(http.StatusNotFound, "DRIVER_NOT_FOUND", "Supir pengganti tidak ditemukan")
			}
			if !available {
				return pkg.NewAppError(http.StatusConflict, "DRIVER_UNAVAILABLE", "Supir pengganti sedang tidak tersedia")
			}
		}

		_, hasAbsence, err := s.repo.CheckDriverSchedule(ctx, tx, meta.TenantID, targetDriverID, effectiveStart, req.EndTime)
		if err != nil {
			return err
		}
		if hasAbsence {
			return pkg.NewAppError(
				http.StatusConflict,
				"BOOKING_CONFLICT_DRIVER_SCHEDULE",
				"Supir sedang tidak masuk (CUTI/SAKIT/IZIN/ALPA) pada rentang waktu tujuan",
			)
		}

		conflict, err := s.repo.HasActiveDriverScheduleConflictForAssignment(ctx, tx, meta.TenantID, targetDriverID, effectiveStart, blockedEnd, id)
		if err != nil {
			return err
		}
		if conflict {
			return pkg.NewAppError(
				http.StatusConflict,
				"DRIVER_ASSIGNMENT_CONFLICT",
				fmt.Sprintf("Supir sudah memiliki booking atau penugasan lain yang bentrok pada rentang waktu tersebut (termasuk buffer %d menit).", policy.DefaultBufferMinutes),
			)
		}

		after, err := s.repo.UpdateDriverAssignmentSchedule(ctx, tx, meta.TenantID, id, targetDriverID, effectiveStart, req.EndTime, blockedEnd)
		if err != nil {
			return mapPgError(err)
		}

		auditReason := ""
		if req.Reason != nil {
			auditReason = strings.TrimSpace(*req.Reason)
		}
		if auditReason == "" {
			auditReason = fmt.Sprintf("Reschedule penugasan supir via kalender (%s - %s)", effectiveStart.Format("02/01 15:04"), req.EndTime.Format("02/01 15:04"))
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(
			ctx,
			"bkg",
			"DRIVER_ASSIGNMENT_RESCHEDULED",
			"bkg_driver_assignments",
			after.ID.String(),
			before,
			after,
			auditReason,
		)); err != nil {
			return err
		}

		updated = after
		return nil
	})
	if err != nil {
		return nil, err
	}
	if updated != nil {
		s.emitEvent(meta.TenantID, "driver_assignment.rescheduled", map[string]any{
			"assignment_id":   updated.ID,
			"assignment_code": updated.AssignmentCode,
			"driver_id":       updated.DriverID,
			"driver_user_id":  updated.DriverUserID,
			"requester_id":    updated.RequesterID,
			"start_time":      updated.StartTime,
			"end_time":        updated.EndTime,
		})
	}
	return updated, nil
}

// ListDriverAssignments handles GET /api/v1/driver-assignments.
func (h *Handler) ListDriverAssignments(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	filter := ListDriverAssignmentsFilter{
		Status: strings.TrimSpace(q.Get("status")),
		Page:   1,
		Limit:  50,
	}

	if rawDriverID := strings.TrimSpace(q.Get("driver_id")); rawDriverID != "" {
		parsed, err := uuid.Parse(rawDriverID)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_DRIVER_ID", "Query parameter driver_id harus berupa UUID valid")
			return
		}
		filter.DriverID = &parsed
	}
	if rawReqID := strings.TrimSpace(q.Get("requester_id")); rawReqID != "" {
		parsed, err := uuid.Parse(rawReqID)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUESTER_ID", "Query parameter requester_id harus berupa UUID valid")
			return
		}
		filter.RequesterID = &parsed
	}
	if strings.EqualFold(strings.TrimSpace(q.Get("mine")), "true") {
		if meta, ok := middleware.GetRequestMeta(r.Context()); ok && meta.UserID != nil {
			filter.DriverUserID = meta.UserID
		}
	}
	if rawFrom := strings.TrimSpace(q.Get("from")); rawFrom != "" {
		parsed, err := time.Parse(time.RFC3339, rawFrom)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_FROM_TIME", "Query parameter from harus berformat RFC3339")
			return
		}
		filter.From = &parsed
	}
	if rawTo := strings.TrimSpace(q.Get("to")); rawTo != "" {
		parsed, err := time.Parse(time.RFC3339, rawTo)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_TO_TIME", "Query parameter to harus berformat RFC3339")
			return
		}
		filter.To = &parsed
	}
	if p, err := strconv.Atoi(strings.TrimSpace(q.Get("page"))); err == nil && p > 0 {
		filter.Page = p
	}
	if l, err := strconv.Atoi(strings.TrimSpace(q.Get("limit"))); err == nil && l > 0 {
		filter.Limit = l
	}

	items, meta, err := h.svc.ListDriverAssignments(r.Context(), filter)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar penugasan supir berhasil diambil", items, meta)
}

// CreateDriverAssignment handles POST /api/v1/driver-assignments.
func (h *Handler) CreateDriverAssignment(w http.ResponseWriter, r *http.Request) {
	var req CreateDriverAssignmentRequest
	if err := decodeJSONBody(r, &req, false); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}

	item, err := h.svc.CreateDriverAssignment(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Penugasan supir terpisah berhasil dibuat", item, nil)
}

// UpdateDriverAssignmentStatus handles PATCH /api/v1/driver-assignments/{id}/status.
func (h *Handler) UpdateDriverAssignmentStatus(w http.ResponseWriter, r *http.Request) {
	id, err := parseUUIDParam(r, "id")
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ASSIGNMENT_ID", "Parameter id penugasan harus berupa UUID valid")
		return
	}

	var req UpdateDriverAssignmentStatusRequest
	if err := decodeJSONBody(r, &req, false); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}

	item, err := h.svc.UpdateDriverAssignmentStatus(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Status penugasan supir berhasil diperbarui", item, nil)
}

// RescheduleDriverAssignment handles PATCH /api/v1/driver-assignments/{id}/reschedule.
func (h *Handler) RescheduleDriverAssignment(w http.ResponseWriter, r *http.Request) {
	id, err := parseUUIDParam(r, "id")
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ASSIGNMENT_ID", "Parameter id penugasan harus berupa UUID valid")
		return
	}

	var req RescheduleDriverAssignmentRequest
	if err := decodeJSONBody(r, &req, false); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}

	item, err := h.svc.RescheduleDriverAssignment(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Penugasan supir berhasil dijadwal ulang", item, nil)
}

func generateDriverAssignmentCode(startTime time.Time) string {
	b := make([]byte, 3)
	if _, err := rand.Read(b); err != nil {
		return fmt.Sprintf("DRV-%s-%06d", startTime.Format("20060102"), time.Now().UnixNano()%1000000)
	}
	return fmt.Sprintf("DRV-%s-%s", startTime.Format("20060102"), strings.ToUpper(hex.EncodeToString(b)))
}
