package bkg

import (
	"context"
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

// Repository handles PostgreSQL queries for the booking module.
type Repository struct{}

// NewRepository creates a new booking Repository.
func NewRepository() *Repository {
	return &Repository{}
}

const bookingSelectColumns = `
	id,
	tenant_id,
	booking_code,
	requester_id,
	vehicle_id,
	driver_mode::text,
	internal_driver_id,
	trip_purpose::text,
	cost_center_code,
	pickup_pool_id,
	return_pool_id,
	destination,
	passenger_count,
	notes,
	start_time,
	end_time,
	blocked_range::text,
	is_overtime,
	overtime_minutes,
	overtime_synced_to_hris,
	parent_booking_id,
	recurrence_rule,
	is_emergency,
	override_reason,
	override_by,
	external_driver_name,
	external_driver_relation,
	external_driver_phone,
	external_driver_license_no,
	TO_CHAR(external_driver_license_expiry, 'YYYY-MM-DD'),
	external_driver_ktp_url,
	external_driver_sim_url,
	pii_expires_at,
	waiver_accepted_at,
	status::text,
	gate_pass_qr,
	created_at,
	updated_at
`

func scanBooking(row pgx.Row) (*Booking, error) {
	var b Booking
	err := row.Scan(
		&b.ID,
		&b.TenantID,
		&b.BookingCode,
		&b.RequesterID,
		&b.VehicleID,
		&b.DriverMode,
		&b.InternalDriverID,
		&b.TripPurpose,
		&b.CostCenterCode,
		&b.PickupPoolID,
		&b.ReturnPoolID,
		&b.Destination,
		&b.PassengerCount,
		&b.Notes,
		&b.StartTime,
		&b.EndTime,
		&b.BlockedRange,
		&b.IsOvertime,
		&b.OvertimeMinutes,
		&b.OvertimeSyncedToHRIS,
		&b.ParentBookingID,
		&b.RecurrenceRule,
		&b.IsEmergency,
		&b.OverrideReason,
		&b.OverrideBy,
		&b.ExternalDriverName,
		&b.ExternalDriverRelation,
		&b.ExternalDriverPhone,
		&b.ExternalDriverLicenseNo,
		&b.ExternalDriverLicenseExpiry,
		&b.ExternalDriverKTPURL,
		&b.ExternalDriverSIMURL,
		&b.PIIExpiresAt,
		&b.WaiverAcceptedAt,
		&b.Status,
		&b.GatePassQR,
		&b.CreatedAt,
		&b.UpdatedAt,
	)
	if err != nil {
		return nil, err
	}
	return &b, nil
}

// GetTenantPolicy returns sys_tenant_policies for tenantID, falling back to safe defaults if no row exists.
func (r *Repository) GetTenantPolicy(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID) (TenantPolicy, error) {
	policy := TenantPolicy{
		TenantID:                  tenantID,
		DefaultBufferMinutes:      30,
		ApprovalSLAHours:          4,
		PIIPurgeEnabled:           true,
		PIIRetentionDays:          60,
		AllowPersonalTripGlobal:   true,
		AllowExternalDriverGlobal: true,
	}

	const query = `
		SELECT
			default_buffer_minutes,
			approval_sla_hours,
			pii_purge_enabled,
			pii_retention_days,
			allow_personal_trip_global,
			allow_external_driver_global
		FROM sys_tenant_policies
		WHERE tenant_id = $1
	`

	err := tx.QueryRow(ctx, query, tenantID).Scan(
		&policy.DefaultBufferMinutes,
		&policy.ApprovalSLAHours,
		&policy.PIIPurgeEnabled,
		&policy.PIIRetentionDays,
		&policy.AllowPersonalTripGlobal,
		&policy.AllowExternalDriverGlobal,
	)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return policy, nil
		}
		return policy, fmt.Errorf("get tenant policy: %w", err)
	}

	return policy, nil
}

// GetVehicle fetches validation-relevant fields from flt_vehicles.
func (r *Repository) GetVehicle(ctx context.Context, tx pgx.Tx, tenantID, vehicleID uuid.UUID) (*VehicleInfo, error) {
	const query = `
		SELECT
			id,
			current_pool_id,
			plate_number,
			status::text,
			seat_capacity,
			allow_personal_trip,
			allow_external_driver,
			includes_vendor_driver,
			is_active
		FROM flt_vehicles
		WHERE tenant_id = $1 AND id = $2
	`

	var v VehicleInfo
	err := tx.QueryRow(ctx, query, tenantID, vehicleID).Scan(
		&v.ID,
		&v.CurrentPoolID,
		&v.PlateNumber,
		&v.Status,
		&v.SeatCapacity,
		&v.AllowPersonalTrip,
		&v.AllowExternalDriver,
		&v.IncludesVendorDriver,
		&v.IsActive,
	)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, fmt.Errorf("get vehicle: %w", err)
	}

	return &v, nil
}

// GetUser fetches actor metadata from emp_user.
func (r *Repository) GetUser(ctx context.Context, tx pgx.Tx, tenantID, userID uuid.UUID) (*UserInfo, error) {
	const query = `
		SELECT
			id,
			employee_id,
			full_name,
			role::text,
			status::text,
			supervisor_id,
			delegate_approver_id,
			cost_center_code
		FROM emp_user
		WHERE tenant_id = $1 AND id = $2
	`

	var u UserInfo
	err := tx.QueryRow(ctx, query, tenantID, userID).Scan(
		&u.ID,
		&u.EmployeeID,
		&u.FullName,
		&u.Role,
		&u.Status,
		&u.SupervisorID,
		&u.DelegateApproverID,
		&u.CostCenterCode,
	)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, fmt.Errorf("get user: %w", err)
	}

	return &u, nil
}

// DriverExistsAndAvailable checks emp_driver existence and is_available flag.
func (r *Repository) DriverExistsAndAvailable(ctx context.Context, tx pgx.Tx, tenantID, driverID uuid.UUID) (bool, bool, error) {
	const query = `
		SELECT is_available
		FROM emp_driver
		WHERE tenant_id = $1 AND id = $2
	`

	var available bool
	err := tx.QueryRow(ctx, query, tenantID, driverID).Scan(&available)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return false, false, nil
		}
		return false, false, fmt.Errorf("get driver: %w", err)
	}

	return true, available, nil
}

// HasWorkOrderConflict returns true if any active work order overlaps [start, blockedEnd).
func (r *Repository) HasWorkOrderConflict(ctx context.Context, tx pgx.Tx, tenantID, vehicleID uuid.UUID, start, blockedEnd time.Time) (bool, error) {
	const query = `
		SELECT EXISTS (
			SELECT 1
			FROM ops_work_orders
			WHERE tenant_id = $1
			  AND vehicle_id = $2
			  AND status IN ('OPEN'::public.work_order_status, 'IN_PROGRESS'::public.work_order_status, 'WAITING_PARTS'::public.work_order_status)
			  AND blocked_range IS NOT NULL
			  AND blocked_range && tstzrange($3, $4, '[)')
		)
	`

	var conflict bool
	if err := tx.QueryRow(ctx, query, tenantID, vehicleID, start, blockedEnd).Scan(&conflict); err != nil {
		return false, fmt.Errorf("check work order conflict: %w", err)
	}
	return conflict, nil
}

// HasWorkOrderConflictByRange returns true if any active work order overlaps the provided tstzrange text.
func (r *Repository) HasWorkOrderConflictByRange(ctx context.Context, tx pgx.Tx, tenantID, vehicleID uuid.UUID, blockedRangeText string) (bool, error) {
	const query = `
		SELECT EXISTS (
			SELECT 1
			FROM ops_work_orders
			WHERE tenant_id = $1
			  AND vehicle_id = $2
			  AND status IN ('OPEN'::public.work_order_status, 'IN_PROGRESS'::public.work_order_status, 'WAITING_PARTS'::public.work_order_status)
			  AND blocked_range IS NOT NULL
			  AND blocked_range && $3::tstzrange
		)
	`

	var conflict bool
	if err := tx.QueryRow(ctx, query, tenantID, vehicleID, blockedRangeText).Scan(&conflict); err != nil {
		return false, fmt.Errorf("check work order conflict by range: %w", err)
	}
	return conflict, nil
}

// CheckDriverSchedule verifies an HRIS SHIFT covers [start, end) and no LEAVE/SICK/PERMIT/OFF overlaps it.
func (r *Repository) CheckDriverSchedule(ctx context.Context, tx pgx.Tx, tenantID, driverID uuid.UUID, start, end time.Time) (bool, bool, error) {
	const query = `
		SELECT
			EXISTS (
				SELECT 1
				FROM emp_driver_schedules
				WHERE tenant_id = $1
				  AND driver_id = $2
				  AND schedule_type = 'SHIFT'::public.driver_schedule_type
				  AND time_range @> tstzrange($3, $4, '[)')
			) AS has_shift,
			EXISTS (
				SELECT 1
				FROM emp_driver_schedules
				WHERE tenant_id = $1
				  AND driver_id = $2
				  AND schedule_type IN (
					'LEAVE'::public.driver_schedule_type,
					'SICK'::public.driver_schedule_type,
					'PERMIT'::public.driver_schedule_type,
					'OFF'::public.driver_schedule_type
				  )
				  AND time_range && tstzrange($3, $4, '[)')
			) AS has_absence
	`

	var hasShift, hasAbsence bool
	if err := tx.QueryRow(ctx, query, tenantID, driverID, start, end).Scan(&hasShift, &hasAbsence); err != nil {
		return false, false, fmt.Errorf("check driver schedule: %w", err)
	}
	return hasShift, hasAbsence, nil
}

// HasActiveVehicleBookingConflict checks overlap against APPROVED/CHECKED_OUT bookings for a vehicle.
func (r *Repository) HasActiveVehicleBookingConflict(
	ctx context.Context,
	tx pgx.Tx,
	tenantID, vehicleID uuid.UUID,
	start, blockedEnd time.Time,
	excludeBookingID *uuid.UUID,
) (bool, error) {
	const query = `
		SELECT EXISTS (
			SELECT 1
			FROM bkg_bookings
			WHERE tenant_id = $1
			  AND vehicle_id = $2
			  AND status IN ('APPROVED'::public.booking_status, 'CHECKED_OUT'::public.booking_status)
			  AND blocked_range && tstzrange($3, $4, '[)')
			  AND ($5::uuid IS NULL OR id <> $5::uuid)
		)
	`

	var conflict bool
	if err := tx.QueryRow(ctx, query, tenantID, vehicleID, start, blockedEnd, excludeBookingID).Scan(&conflict); err != nil {
		return false, fmt.Errorf("check vehicle booking conflict: %w", err)
	}
	return conflict, nil
}

// HasActiveVehicleBookingConflictByRange checks overlap using an existing tstzrange text representation.
func (r *Repository) HasActiveVehicleBookingConflictByRange(
	ctx context.Context,
	tx pgx.Tx,
	tenantID, vehicleID uuid.UUID,
	blockedRangeText string,
	excludeBookingID *uuid.UUID,
) (bool, error) {
	const query = `
		SELECT EXISTS (
			SELECT 1
			FROM bkg_bookings
			WHERE tenant_id = $1
			  AND vehicle_id = $2
			  AND status IN ('APPROVED'::public.booking_status, 'CHECKED_OUT'::public.booking_status)
			  AND blocked_range && $3::tstzrange
			  AND ($4::uuid IS NULL OR id <> $4::uuid)
		)
	`

	var conflict bool
	if err := tx.QueryRow(ctx, query, tenantID, vehicleID, blockedRangeText, excludeBookingID).Scan(&conflict); err != nil {
		return false, fmt.Errorf("check vehicle booking conflict by range: %w", err)
	}
	return conflict, nil
}

// HasActiveDriverBookingConflict checks overlap against APPROVED/CHECKED_OUT bookings for an internal driver.
func (r *Repository) HasActiveDriverBookingConflict(
	ctx context.Context,
	tx pgx.Tx,
	tenantID, driverID uuid.UUID,
	start, blockedEnd time.Time,
	excludeBookingID *uuid.UUID,
) (bool, error) {
	const query = `
		SELECT EXISTS (
			SELECT 1
			FROM bkg_bookings
			WHERE tenant_id = $1
			  AND internal_driver_id = $2
			  AND status IN ('APPROVED'::public.booking_status, 'CHECKED_OUT'::public.booking_status)
			  AND blocked_range && tstzrange($3, $4, '[)')
			  AND ($5::uuid IS NULL OR id <> $5::uuid)
		)
	`

	var conflict bool
	if err := tx.QueryRow(ctx, query, tenantID, driverID, start, blockedEnd, excludeBookingID).Scan(&conflict); err != nil {
		return false, fmt.Errorf("check driver booking conflict: %w", err)
	}
	return conflict, nil
}

// CreateBookingParams carries validated values to persist a new bkg_bookings row.
type CreateBookingParams struct {
	TenantID                    uuid.UUID
	BookingCode                 string
	RequesterID                 uuid.UUID
	VehicleID                   uuid.UUID
	DriverMode                  string
	InternalDriverID            *uuid.UUID
	TripPurpose                 string
	CostCenterCode              *string
	PickupPoolID                *uuid.UUID
	ReturnPoolID                *uuid.UUID
	Destination                 string
	PassengerCount              int
	Notes                       *string
	StartTime                   time.Time
	EndTime                     time.Time
	BlockedEnd                  time.Time
	ParentBookingID             *uuid.UUID
	RecurrenceRule              *string
	IsEmergency                 bool
	OverrideReason              *string
	OverrideBy                  *uuid.UUID
	GatePassQR                  *string
	ExternalDriverName          *string
	ExternalDriverRelation      *string
	ExternalDriverPhone         *string
	ExternalDriverLicenseNo     *string
	ExternalDriverLicenseExpiry *string
	ExternalDriverKTPURL        *string
	ExternalDriverSIMURL        *string
	PIIExpiresAt                *time.Time
	WaiverAcceptedAt            *time.Time
	Status                      string
}

// CreateBooking inserts a new row into bkg_bookings and returns the persisted record.
func (r *Repository) CreateBooking(ctx context.Context, tx pgx.Tx, p CreateBookingParams) (*Booking, error) {
	query := fmt.Sprintf(`
		INSERT INTO bkg_bookings (
			tenant_id,
			booking_code,
			requester_id,
			vehicle_id,
			driver_mode,
			internal_driver_id,
			trip_purpose,
			cost_center_code,
			pickup_pool_id,
			return_pool_id,
			destination,
			passenger_count,
			notes,
			start_time,
			end_time,
			blocked_range,
			parent_booking_id,
			recurrence_rule,
			is_emergency,
			override_reason,
			override_by,
			external_driver_name,
			external_driver_relation,
			external_driver_phone,
			external_driver_license_no,
			external_driver_license_expiry,
			external_driver_ktp_url,
			external_driver_sim_url,
			pii_expires_at,
			waiver_accepted_at,
			status,
			gate_pass_qr
		) VALUES (
			$1, $2, $3, $4,
			$5::public.driver_mode, $6,
			$7::public.trip_purpose, $8,
			$9, $10,
			$11, $12, $13,
			$14, $15, tstzrange($14, $16, '[)'),
			$17, $18,
			$19, $20, $21,
			$22, $23, $24, $25, NULLIF($26, '')::date, $27, $28,
			$29, $30,
			$31::public.booking_status,
			$32
		)
		RETURNING %s
	`, bookingSelectColumns)

	var licenseExpiry string
	if p.ExternalDriverLicenseExpiry != nil {
		licenseExpiry = strings.TrimSpace(*p.ExternalDriverLicenseExpiry)
	}

	b, err := scanBooking(tx.QueryRow(
		ctx,
		query,
		p.TenantID,
		p.BookingCode,
		p.RequesterID,
		p.VehicleID,
		p.DriverMode,
		p.InternalDriverID,
		p.TripPurpose,
		p.CostCenterCode,
		p.PickupPoolID,
		p.ReturnPoolID,
		p.Destination,
		p.PassengerCount,
		p.Notes,
		p.StartTime,
		p.EndTime,
		p.BlockedEnd,
		p.ParentBookingID,
		p.RecurrenceRule,
		p.IsEmergency,
		p.OverrideReason,
		p.OverrideBy,
		p.ExternalDriverName,
		p.ExternalDriverRelation,
		p.ExternalDriverPhone,
		p.ExternalDriverLicenseNo,
		licenseExpiry,
		p.ExternalDriverKTPURL,
		p.ExternalDriverSIMURL,
		p.PIIExpiresAt,
		p.WaiverAcceptedAt,
		p.Status,
		p.GatePassQR,
	))
	if err != nil {
		return nil, err
	}
	return b, nil
}

// CreateInitialApproval inserts the first PENDING approval step for a newly created booking.
func (r *Repository) CreateInitialApproval(ctx context.Context, tx pgx.Tx, tenantID, bookingID, approverID uuid.UUID, slaDueAt time.Time) error {
	const query = `
		INSERT INTO bkg_booking_approvals (
			tenant_id,
			booking_id,
			step_order,
			approver_id,
			decision,
			sla_due_at
		) VALUES ($1, $2, 1, $3, 'PENDING'::public.approval_decision, $4)
	`

	_, err := tx.Exec(ctx, query, tenantID, bookingID, approverID, slaDueAt)
	if err != nil {
		return fmt.Errorf("create initial approval: %w", err)
	}
	return nil
}

// ListBookings queries bkg_bookings with optional filters and returns items plus total count.
func (r *Repository) ListBookings(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, filter ListBookingsFilter) ([]Booking, int, error) {
	conditions := []string{"tenant_id = $1"}
	args := []any{tenantID}
	idx := 2

	if filter.Status != "" {
		conditions = append(conditions, fmt.Sprintf("status = $%d::public.booking_status", idx))
		args = append(args, filter.Status)
		idx++
	}
	if filter.VehicleID != nil {
		conditions = append(conditions, fmt.Sprintf("vehicle_id = $%d", idx))
		args = append(args, *filter.VehicleID)
		idx++
	}
	if filter.From != nil {
		conditions = append(conditions, fmt.Sprintf("end_time >= $%d", idx))
		args = append(args, *filter.From)
		idx++
	}
	if filter.To != nil {
		conditions = append(conditions, fmt.Sprintf("start_time <= $%d", idx))
		args = append(args, *filter.To)
		idx++
	}

	whereClause := strings.Join(conditions, " AND ")

	var total int
	countQuery := fmt.Sprintf(`SELECT COUNT(*) FROM bkg_bookings WHERE %s`, whereClause)
	if err := tx.QueryRow(ctx, countQuery, args...).Scan(&total); err != nil {
		return nil, 0, fmt.Errorf("count bookings: %w", err)
	}

	page := filter.Page
	if page <= 0 {
		page = 1
	}
	limit := filter.Limit
	if limit <= 0 {
		limit = 20
	} else if limit > 200 {
		limit = 200
	}
	offset := (page - 1) * limit

	query := fmt.Sprintf(`
		SELECT %s
		FROM bkg_bookings
		WHERE %s
		ORDER BY start_time DESC, created_at DESC
		LIMIT $%d OFFSET $%d
	`, bookingSelectColumns, whereClause, idx, idx+1)
	queryArgs := append(append([]any{}, args...), limit, offset)

	rows, err := tx.Query(ctx, query, queryArgs...)
	if err != nil {
		return nil, 0, fmt.Errorf("list bookings: %w", err)
	}
	defer rows.Close()

	results := make([]Booking, 0)
	for rows.Next() {
		b, err := scanBooking(rows)
		if err != nil {
			return nil, 0, fmt.Errorf("scan booking: %w", err)
		}
		results = append(results, *b)
	}
	if err := rows.Err(); err != nil {
		return nil, 0, fmt.Errorf("iterate bookings: %w", err)
	}

	return results, total, nil
}

// GetBookingForUpdate fetches a single booking row with a FOR UPDATE lock.
func (r *Repository) GetBookingForUpdate(ctx context.Context, tx pgx.Tx, tenantID, bookingID uuid.UUID) (*Booking, error) {
	query := fmt.Sprintf(`
		SELECT %s
		FROM bkg_bookings
		WHERE tenant_id = $1 AND id = $2
		FOR UPDATE
	`, bookingSelectColumns)

	b, err := scanBooking(tx.QueryRow(ctx, query, tenantID, bookingID))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, fmt.Errorf("get booking for update: %w", err)
	}
	return b, nil
}

// UpdateBookingStatus updates a booking's status (and optionally gate_pass_qr).
func (r *Repository) UpdateBookingStatus(ctx context.Context, tx pgx.Tx, tenantID, bookingID uuid.UUID, status string, gatePassQR *string) (*Booking, error) {
	query := fmt.Sprintf(`
		UPDATE bkg_bookings
		SET
			status = $3::public.booking_status,
			gate_pass_qr = COALESCE($4, gate_pass_qr)
		WHERE tenant_id = $1 AND id = $2
		RETURNING %s
	`, bookingSelectColumns)

	b, err := scanBooking(tx.QueryRow(ctx, query, tenantID, bookingID, status, gatePassQR))
	if err != nil {
		return nil, err
	}
	return b, nil
}

// GetPendingApproverID returns the approver_id of the earliest PENDING approval step, if any.
func (r *Repository) GetPendingApproverID(ctx context.Context, tx pgx.Tx, tenantID, bookingID uuid.UUID) (*uuid.UUID, error) {
	const query = `
		SELECT approver_id
		FROM bkg_booking_approvals
		WHERE tenant_id = $1 AND booking_id = $2 AND decision = 'PENDING'::public.approval_decision
		ORDER BY step_order ASC
		LIMIT 1
	`
	var approverID uuid.UUID
	if err := tx.QueryRow(ctx, query, tenantID, bookingID).Scan(&approverID); err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, fmt.Errorf("get pending approver: %w", err)
	}
	return &approverID, nil
}

// RecordApprovalDecision updates the earliest PENDING approval row for bookingID, or inserts a new step.
func (r *Repository) RecordApprovalDecision(
	ctx context.Context,
	tx pgx.Tx,
	tenantID, bookingID, approverID uuid.UUID,
	decision, comment string,
) (*BookingApproval, error) {
	const findPending = `
		SELECT id
		FROM bkg_booking_approvals
		WHERE tenant_id = $1 AND booking_id = $2 AND decision = 'PENDING'::public.approval_decision
		ORDER BY step_order ASC
		LIMIT 1
		FOR UPDATE
	`

	var approvalID uuid.UUID
	err := tx.QueryRow(ctx, findPending, tenantID, bookingID).Scan(&approvalID)

	var a BookingApproval
	if err == nil {
		const updateQuery = `
			UPDATE bkg_booking_approvals
			SET
				approver_id = $2,
				decision = $3::public.approval_decision,
				comment = NULLIF($4, ''),
				decided_at = NOW()
			WHERE id = $1
			RETURNING id, tenant_id, booking_id, step_order, approver_id, decision::text, comment, decided_at, sla_due_at, created_at
		`
		err = tx.QueryRow(ctx, updateQuery, approvalID, approverID, decision, strings.TrimSpace(comment)).Scan(
			&a.ID,
			&a.TenantID,
			&a.BookingID,
			&a.StepOrder,
			&a.ApproverID,
			&a.Decision,
			&a.Comment,
			&a.DecidedAt,
			&a.SLADueAt,
			&a.CreatedAt,
		)
		if err != nil {
			return nil, fmt.Errorf("update booking approval: %w", err)
		}
		return &a, nil
	}

	if !errors.Is(err, pgx.ErrNoRows) {
		return nil, fmt.Errorf("find pending approval: %w", err)
	}

	const insertQuery = `
		INSERT INTO bkg_booking_approvals (
			tenant_id,
			booking_id,
			step_order,
			approver_id,
			decision,
			comment,
			decided_at
		) VALUES (
			$1,
			$2,
			COALESCE((SELECT MAX(step_order) FROM bkg_booking_approvals WHERE booking_id = $2), 0) + 1,
			$3,
			$4::public.approval_decision,
			NULLIF($5, ''),
			NOW()
		)
		RETURNING id, tenant_id, booking_id, step_order, approver_id, decision::text, comment, decided_at, sla_due_at, created_at
	`
	err = tx.QueryRow(ctx, insertQuery, tenantID, bookingID, approverID, decision, strings.TrimSpace(comment)).Scan(
		&a.ID,
		&a.TenantID,
		&a.BookingID,
		&a.StepOrder,
		&a.ApproverID,
		&a.Decision,
		&a.Comment,
		&a.DecidedAt,
		&a.SLADueAt,
		&a.CreatedAt,
	)
	if err != nil {
		return nil, fmt.Errorf("insert booking approval: %w", err)
	}
	return &a, nil
}

// UpdateBookingVehicle changes vehicle_id on bkg_bookings.
func (r *Repository) UpdateBookingVehicle(ctx context.Context, tx pgx.Tx, tenantID, bookingID, newVehicleID uuid.UUID) (*Booking, error) {
	query := fmt.Sprintf(`
		UPDATE bkg_bookings
		SET vehicle_id = $3
		WHERE tenant_id = $1 AND id = $2
		RETURNING %s
	`, bookingSelectColumns)

	b, err := scanBooking(tx.QueryRow(ctx, query, tenantID, bookingID, newVehicleID))
	if err != nil {
		return nil, err
	}
	return b, nil
}

// InsertVehicleHistory inserts an audit trail row in bkg_booking_vehicle_history.
func (r *Repository) InsertVehicleHistory(
	ctx context.Context,
	tx pgx.Tx,
	tenantID, bookingID, oldVehicleID, newVehicleID uuid.UUID,
	reason string,
	changedBy uuid.UUID,
) (*BookingVehicleHistory, error) {
	const query = `
		INSERT INTO bkg_booking_vehicle_history (
			tenant_id,
			booking_id,
			old_vehicle_id,
			new_vehicle_id,
			reason,
			changed_by
		) VALUES ($1, $2, $3, $4, $5, $6)
		RETURNING id, tenant_id, booking_id, old_vehicle_id, new_vehicle_id, reason, changed_by, changed_at
	`

	var h BookingVehicleHistory
	err := tx.QueryRow(ctx, query, tenantID, bookingID, oldVehicleID, newVehicleID, reason, changedBy).Scan(
		&h.ID,
		&h.TenantID,
		&h.BookingID,
		&h.OldVehicleID,
		&h.NewVehicleID,
		&h.Reason,
		&h.ChangedBy,
		&h.ChangedAt,
	)
	if err != nil {
		return nil, fmt.Errorf("insert vehicle history: %w", err)
	}
	return &h, nil
}
