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

// GetUser fetches actor/requester metadata including SIM details from emp_user.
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
cost_center_code,
sim_number,
TO_CHAR(sim_expiry_date, 'YYYY-MM-DD')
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
		&u.SimNumber,
		&u.SimExpiryDate,
	)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, fmt.Errorf("get user: %w", err)
	}

	return &u, nil
}

// FindDefaultDispatcherID finds an active ADMIN_GA (preferred) or SUPER_ADMIN user for Step 2 GA Dispatch.
func (r *Repository) FindDefaultDispatcherID(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID) (*uuid.UUID, error) {
	const query = `
SELECT id
FROM emp_user
WHERE tenant_id = $1
  AND status::text = 'ACTIVE'
  AND role::text IN ('ADMIN_GA', 'SUPER_ADMIN')
ORDER BY CASE WHEN role::text = 'ADMIN_GA' THEN 0 ELSE 1 END, created_at ASC, id ASC
LIMIT 1
`

	var id uuid.UUID
	if err := tx.QueryRow(ctx, query, tenantID).Scan(&id); err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, fmt.Errorf("find default dispatcher: %w", err)
	}
	return &id, nil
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

// CheckDriverSchedule checks whether an internal driver has a blocking absence (LEAVE/SICK/PERMIT or ALPA OFF).
// Regular SHIFT and normal weekend/holiday OFF rows do not block availability.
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
  AND (
    schedule_type IN (
      'LEAVE'::public.driver_schedule_type,
      'SICK'::public.driver_schedule_type,
      'PERMIT'::public.driver_schedule_type
    )
    OR (
      schedule_type = 'OFF'::public.driver_schedule_type
      AND LOWER(COALESCE(notes, '')) ~ '(alpa|alpha|mangkir|tanpa keterangan)'
    )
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

// HasActiveDriverBookingConflict checks overlap against APPROVED/CHECKED_OUT pool bookings
// AND active driver-only assignments (bkg_driver_assignments).
func (r *Repository) HasActiveDriverBookingConflict(
	ctx context.Context,
	tx pgx.Tx,
	tenantID, driverID uuid.UUID,
	start, blockedEnd time.Time,
	excludeBookingID *uuid.UUID,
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
		  AND ($5::uuid IS NULL OR id <> $5::uuid)
	)
	OR EXISTS (
		SELECT 1
		FROM bkg_driver_assignments
		WHERE tenant_id = $1
		  AND driver_id = $2
		  AND status IN ('SCHEDULED', 'IN_PROGRESS')
		  AND blocked_range && tstzrange($3, $4, '[)')
	)
)
`

	var conflict bool
	if err := tx.QueryRow(ctx, query, tenantID, driverID, start, blockedEnd, excludeBookingID).Scan(&conflict); err != nil {
		return false, fmt.Errorf("check driver booking conflict: %w", err)
	}
	return conflict, nil
}

// HasActiveDriverBookingConflictByRange checks internal driver overlap against pool bookings
// AND active driver-only assignments using an existing tstzrange text.
func (r *Repository) HasActiveDriverBookingConflictByRange(
	ctx context.Context,
	tx pgx.Tx,
	tenantID, driverID uuid.UUID,
	blockedRangeText string,
	excludeBookingID *uuid.UUID,
) (bool, error) {
	const query = `
SELECT (
	EXISTS (
		SELECT 1
		FROM bkg_bookings
		WHERE tenant_id = $1
		  AND internal_driver_id = $2
		  AND status IN ('APPROVED'::public.booking_status, 'CHECKED_OUT'::public.booking_status)
		  AND blocked_range && $3::tstzrange
		  AND ($4::uuid IS NULL OR id <> $4::uuid)
	)
	OR EXISTS (
		SELECT 1
		FROM bkg_driver_assignments
		WHERE tenant_id = $1
		  AND driver_id = $2
		  AND status IN ('SCHEDULED', 'IN_PROGRESS')
		  AND blocked_range && $3::tstzrange
	)
)
`

	var conflict bool
	if err := tx.QueryRow(ctx, query, tenantID, driverID, blockedRangeText, excludeBookingID).Scan(&conflict); err != nil {
		return false, fmt.Errorf("check driver booking conflict by range: %w", err)
	}
	return conflict, nil
}

// HasCheckedOutVehicleConflict returns true if vehicleID is physically on the road (CHECKED_OUT)
// during [start, blockedEnd) OR already started and not yet returned (overdue).
func (r *Repository) HasCheckedOutVehicleConflict(ctx context.Context, tx pgx.Tx, tenantID, vehicleID uuid.UUID, start, blockedEnd time.Time) (bool, error) {
	const query = `
		SELECT EXISTS (
			SELECT 1
			FROM bkg_bookings
			WHERE tenant_id = $1
			  AND vehicle_id = $2
			  AND status = 'CHECKED_OUT'::public.booking_status
			  AND (blocked_range && tstzrange($3, $4, '[)') OR start_time <= $4)
		)
	`
	var conflict bool
	if err := tx.QueryRow(ctx, query, tenantID, vehicleID, start, blockedEnd).Scan(&conflict); err != nil {
		return false, fmt.Errorf("check checked-out vehicle conflict: %w", err)
	}
	return conflict, nil
}

// HasInProgressDriverConflict returns true if driverID is physically On-Going
// (CHECKED_OUT pool booking or IN_PROGRESS driver assignment, including overdue trips not yet completed).
// Break-Glass Emergency MUST ignore On-Going drivers and only preempt Available / Scheduled drivers.
func (r *Repository) HasInProgressDriverConflict(ctx context.Context, tx pgx.Tx, tenantID, driverID uuid.UUID, start, blockedEnd time.Time) (bool, error) {
	const query = `
		SELECT (
			EXISTS (
				SELECT 1
				FROM bkg_bookings
				WHERE tenant_id = $1
				  AND internal_driver_id = $2
				  AND status = 'CHECKED_OUT'::public.booking_status
				  AND (blocked_range && tstzrange($3, $4, '[)') OR start_time <= $4)
			)
			OR EXISTS (
				SELECT 1
				FROM bkg_driver_assignments
				WHERE tenant_id = $1
				  AND driver_id = $2
				  AND status = 'IN_PROGRESS'
				  AND (blocked_range && tstzrange($3, $4, '[)') OR start_time <= $4)
			)
		)
	`
	var conflict bool
	if err := tx.QueryRow(ctx, query, tenantID, driverID, start, blockedEnd).Scan(&conflict); err != nil {
		return false, fmt.Errorf("check in-progress driver conflict: %w", err)
	}
	return conflict, nil
}

// PreemptConflictingBookings locks and cancels pre-checkout bookings overlapping [start, blockedEnd).
// When cancelAllInRange is true, cancels ALL pre-checkout bookings across the tenant in that time window;
// otherwise cancels those matching vehicleID or internalDriverID.
// Returns the BEFORE snapshots plus a requester_id -> full_name lookup map.
func (r *Repository) PreemptConflictingBookings(
	ctx context.Context,
	tx pgx.Tx,
	tenantID, vehicleID uuid.UUID,
	internalDriverID *uuid.UUID,
	start, blockedEnd time.Time,
	cancelAllInRange bool,
) ([]Booking, map[uuid.UUID]string, error) {
	selectQuery := fmt.Sprintf(`
		SELECT %s
		FROM bkg_bookings
		WHERE tenant_id = $1
		  AND status IN (
			'DRAFT'::public.booking_status,
			'PENDING_APPROVAL'::public.booking_status,
			'APPROVED'::public.booking_status
		  )
		  AND blocked_range && tstzrange($2, $3, '[)')
		  AND ($4::boolean = true OR vehicle_id = $5 OR ($6::uuid IS NOT NULL AND internal_driver_id = $6::uuid))
		ORDER BY start_time ASC
		FOR UPDATE
	`, bookingSelectColumns)

	rows, err := tx.Query(ctx, selectQuery, tenantID, start, blockedEnd, cancelAllInRange, vehicleID, internalDriverID)
	if err != nil {
		return nil, nil, fmt.Errorf("lock conflicting bookings: %w", err)
	}
	defer rows.Close()

	beforeList := make([]Booking, 0)
	ids := make([]uuid.UUID, 0)
	reqIDs := make([]uuid.UUID, 0)
	reqSeen := make(map[uuid.UUID]struct{})
	for rows.Next() {
		b, err := scanBooking(rows)
		if err != nil {
			return nil, nil, fmt.Errorf("scan conflicting booking: %w", err)
		}
		beforeList = append(beforeList, *b)
		ids = append(ids, b.ID)
		if _, ok := reqSeen[b.RequesterID]; !ok {
			reqSeen[b.RequesterID] = struct{}{}
			reqIDs = append(reqIDs, b.RequesterID)
		}
	}
	if err := rows.Err(); err != nil {
		return nil, nil, fmt.Errorf("iterate conflicting bookings: %w", err)
	}
	rows.Close()

	names := make(map[uuid.UUID]string, len(reqIDs))
	if len(ids) == 0 {
		return beforeList, names, nil
	}

	const cancelQuery = `
		UPDATE bkg_bookings
		SET status = 'CANCELLED'::public.booking_status
		WHERE tenant_id = $1 AND id = ANY($2)
	`
	if _, err := tx.Exec(ctx, cancelQuery, tenantID, ids); err != nil {
		return nil, nil, fmt.Errorf("cancel conflicting bookings: %w", err)
	}

	if len(reqIDs) > 0 {
		nRows, err := tx.Query(ctx, `SELECT id, full_name FROM emp_user WHERE tenant_id = $1 AND id = ANY($2)`, tenantID, reqIDs)
		if err == nil {
			defer nRows.Close()
			for nRows.Next() {
				var uid uuid.UUID
				var fullName string
				if scanErr := nRows.Scan(&uid, &fullName); scanErr == nil {
					names[uid] = fullName
				}
			}
		}
	}

	return beforeList, names, nil
}

// PreemptConflictingDriverAssignments locks and cancels SCHEDULED driver-only assignments overlapping [start, blockedEnd).
// Returns BEFORE snapshots for append-only audit logging.
func (r *Repository) PreemptConflictingDriverAssignments(
	ctx context.Context,
	tx pgx.Tx,
	tenantID uuid.UUID,
	driverID *uuid.UUID,
	start, blockedEnd time.Time,
	cancelAllInRange bool,
	cancelReason string,
) ([]DriverAssignment, error) {
	if !cancelAllInRange && driverID == nil {
		return nil, nil
	}

	selectQuery := fmt.Sprintf(`
		SELECT %s
		FROM bkg_driver_assignments da
		INNER JOIN emp_driver d ON d.id = da.driver_id AND d.tenant_id = da.tenant_id
		INNER JOIN emp_user du ON du.id = d.user_id AND du.tenant_id = d.tenant_id
		INNER JOIN emp_user ru ON ru.id = da.requester_id AND ru.tenant_id = da.tenant_id
		INNER JOIN emp_user au ON au.id = da.assigned_by AND au.tenant_id = da.tenant_id
		WHERE da.tenant_id = $1
		  AND da.status = 'SCHEDULED'
		  AND da.blocked_range && tstzrange($2, $3, '[)')
		  AND ($4::boolean = true OR ($5::uuid IS NOT NULL AND da.driver_id = $5::uuid))
		ORDER BY da.start_time ASC
		FOR UPDATE OF da
	`, driverAssignmentSelectColumns)

	rows, err := tx.Query(ctx, selectQuery, tenantID, start, blockedEnd, cancelAllInRange, driverID)
	if err != nil {
		return nil, fmt.Errorf("lock conflicting driver assignments: %w", err)
	}
	defer rows.Close()

	beforeList := make([]DriverAssignment, 0)
	ids := make([]uuid.UUID, 0)
	for rows.Next() {
		a, err := scanDriverAssignment(rows)
		if err != nil {
			return nil, fmt.Errorf("scan conflicting driver assignment: %w", err)
		}
		beforeList = append(beforeList, *a)
		ids = append(ids, a.ID)
	}
	if err := rows.Err(); err != nil {
		return nil, fmt.Errorf("iterate conflicting driver assignments: %w", err)
	}
	rows.Close()

	if len(ids) == 0 {
		return beforeList, nil
	}

	const cancelQuery = `
		UPDATE bkg_driver_assignments
		SET
			status = 'CANCELLED',
			cancel_reason = $3
		WHERE tenant_id = $1 AND id = ANY($2)
	`
	if _, err := tx.Exec(ctx, cancelQuery, tenantID, ids, cancelReason); err != nil {
		return nil, fmt.Errorf("cancel conflicting driver assignments: %w", err)
	}

	return beforeList, nil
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

// CreateApprovalStep inserts an explicit step_order row in bkg_booking_approvals.
func (r *Repository) CreateApprovalStep(
	ctx context.Context,
	tx pgx.Tx,
	tenantID, bookingID uuid.UUID,
	stepOrder int,
	approverID uuid.UUID,
	decision, comment string,
	decided bool,
	slaDueAt *time.Time,
) (*BookingApproval, error) {
	const query = `
INSERT INTO bkg_booking_approvals (
tenant_id,
booking_id,
step_order,
approver_id,
decision,
comment,
decided_at,
sla_due_at
) VALUES (
$1,
$2,
$3,
$4,
$5::public.approval_decision,
NULLIF($6, ''),
CASE WHEN $7 THEN NOW() ELSE NULL END,
$8
)
RETURNING id, tenant_id, booking_id, step_order, approver_id, decision::text, comment, decided_at, sla_due_at, created_at
`

	var a BookingApproval
	err := tx.QueryRow(
		ctx,
		query,
		tenantID,
		bookingID,
		stepOrder,
		approverID,
		decision,
		strings.TrimSpace(comment),
		decided,
		slaDueAt,
	).Scan(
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
		return nil, fmt.Errorf("create approval step %d: %w", stepOrder, err)
	}
	return &a, nil
}

// CreateInitialApproval inserts the first PENDING approval step for a newly created booking.
func (r *Repository) CreateInitialApproval(ctx context.Context, tx pgx.Tx, tenantID, bookingID, approverID uuid.UUID, slaDueAt time.Time) error {
	_, err := r.CreateApprovalStep(ctx, tx, tenantID, bookingID, 1, approverID, "PENDING", "", false, &slaDueAt)
	return err
}

// ListApprovalsByBooking returns all approval steps for a single booking joined with approver metadata.
func (r *Repository) ListApprovalsByBooking(ctx context.Context, tx pgx.Tx, tenantID, bookingID uuid.UUID) ([]BookingApproval, error) {
	return r.ListApprovalsByBookings(ctx, tx, tenantID, []uuid.UUID{bookingID})
}

// ListApprovalsByBookings batch-loads approval steps for multiple bookings.
func (r *Repository) ListApprovalsByBookings(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, bookingIDs []uuid.UUID) ([]BookingApproval, error) {
	if len(bookingIDs) == 0 {
		return []BookingApproval{}, nil
	}
	const query = `
SELECT
a.id,
a.tenant_id,
a.booking_id,
a.step_order,
a.approver_id,
u.full_name,
u.role::text,
a.decision::text,
a.comment,
a.decided_at,
a.sla_due_at,
a.created_at
FROM bkg_booking_approvals a
LEFT JOIN emp_user u ON u.tenant_id = a.tenant_id AND u.id = a.approver_id
WHERE a.tenant_id = $1 AND a.booking_id = ANY($2::uuid[])
ORDER BY a.booking_id, a.step_order ASC, a.created_at ASC
`

	rows, err := tx.Query(ctx, query, tenantID, bookingIDs)
	if err != nil {
		return nil, fmt.Errorf("list approvals by bookings: %w", err)
	}
	defer rows.Close()

	items := make([]BookingApproval, 0)
	for rows.Next() {
		var a BookingApproval
		if err := rows.Scan(
			&a.ID,
			&a.TenantID,
			&a.BookingID,
			&a.StepOrder,
			&a.ApproverID,
			&a.ApproverName,
			&a.ApproverRole,
			&a.Decision,
			&a.Comment,
			&a.DecidedAt,
			&a.SLADueAt,
			&a.CreatedAt,
		); err != nil {
			return nil, fmt.Errorf("scan booking approval: %w", err)
		}
		items = append(items, a)
	}
	return items, rows.Err()
}

// GetPendingApprovalForUpdate locks and returns the earliest PENDING approval row for bookingID.
func (r *Repository) GetPendingApprovalForUpdate(ctx context.Context, tx pgx.Tx, tenantID, bookingID uuid.UUID) (*BookingApproval, error) {
	const query = `
SELECT
a.id,
a.tenant_id,
a.booking_id,
a.step_order,
a.approver_id,
u.full_name,
u.role::text,
a.decision::text,
a.comment,
a.decided_at,
a.sla_due_at,
a.created_at
FROM bkg_booking_approvals a
LEFT JOIN emp_user u ON u.tenant_id = a.tenant_id AND u.id = a.approver_id
WHERE a.tenant_id = $1
  AND a.booking_id = $2
  AND a.decision = 'PENDING'::public.approval_decision
ORDER BY a.step_order ASC, a.created_at ASC
LIMIT 1
FOR UPDATE OF a
`

	var a BookingApproval
	err := tx.QueryRow(ctx, query, tenantID, bookingID).Scan(
		&a.ID,
		&a.TenantID,
		&a.BookingID,
		&a.StepOrder,
		&a.ApproverID,
		&a.ApproverName,
		&a.ApproverRole,
		&a.Decision,
		&a.Comment,
		&a.DecidedAt,
		&a.SLADueAt,
		&a.CreatedAt,
	)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, fmt.Errorf("get pending approval for update: %w", err)
	}
	return &a, nil
}

// DecideApprovalStep updates decision/comment/decided_at while preserving the original assigned approver_id.
func (r *Repository) DecideApprovalStep(ctx context.Context, tx pgx.Tx, approvalID uuid.UUID, decision, comment string) (*BookingApproval, error) {
	const query = `
UPDATE bkg_booking_approvals
SET
decision = $2::public.approval_decision,
comment = NULLIF($3, ''),
decided_at = NOW()
WHERE id = $1
RETURNING id, tenant_id, booking_id, step_order, approver_id, decision::text, comment, decided_at, sla_due_at, created_at
`

	var a BookingApproval
	err := tx.QueryRow(ctx, query, approvalID, decision, strings.TrimSpace(comment)).Scan(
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
		return nil, fmt.Errorf("decide approval step: %w", err)
	}
	return &a, nil
}

// DecideAllPendingApprovals resolves every remaining PENDING approval step for bookingID (used on explicit override).
func (r *Repository) DecideAllPendingApprovals(ctx context.Context, tx pgx.Tx, tenantID, bookingID uuid.UUID, decision, comment string) error {
	const query = `
UPDATE bkg_booking_approvals
SET
decision = $3::public.approval_decision,
comment = NULLIF($4, ''),
decided_at = NOW()
WHERE tenant_id = $1
  AND booking_id = $2
  AND decision = 'PENDING'::public.approval_decision
`
	_, err := tx.Exec(ctx, query, tenantID, bookingID, decision, strings.TrimSpace(comment))
	if err != nil {
		return fmt.Errorf("decide all pending approvals: %w", err)
	}
	return nil
}

// InsertNextApprovalDecision inserts a decided approval step when a booking had no pending rows.
func (r *Repository) InsertNextApprovalDecision(
	ctx context.Context,
	tx pgx.Tx,
	tenantID, bookingID, approverID uuid.UUID,
	decision, comment string,
) (*BookingApproval, error) {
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
COALESCE((SELECT MAX(step_order) FROM bkg_booking_approvals WHERE tenant_id = $1 AND booking_id = $2), 0) + 1,
$3,
$4::public.approval_decision,
NULLIF($5, ''),
NOW()
)
RETURNING id, tenant_id, booking_id, step_order, approver_id, decision::text, comment, decided_at, sla_due_at, created_at
`
	var a BookingApproval
	err := tx.QueryRow(ctx, insertQuery, tenantID, bookingID, approverID, decision, strings.TrimSpace(comment)).Scan(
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
		return nil, fmt.Errorf("insert next approval decision: %w", err)
	}
	return &a, nil
}

// CountPendingApprovals returns the number of remaining PENDING approval steps for bookingID.
func (r *Repository) CountPendingApprovals(ctx context.Context, tx pgx.Tx, tenantID, bookingID uuid.UUID) (int, error) {
	const query = `
SELECT COUNT(*)
FROM bkg_booking_approvals
WHERE tenant_id = $1
  AND booking_id = $2
  AND decision = 'PENDING'::public.approval_decision
`
	var cnt int
	if err := tx.QueryRow(ctx, query, tenantID, bookingID).Scan(&cnt); err != nil {
		return 0, fmt.Errorf("count pending approvals: %w", err)
	}
	return cnt, nil
}

// ListBookings queries bkg_bookings with optional filters and an optional anti-IDOR scope clause,
// returning items plus total count.
func (r *Repository) ListBookings(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, filter ListBookingsFilter, scopeClause string, scopeArgs []any) ([]Booking, int, error) {
	hasScope := strings.TrimSpace(scopeClause) != ""
	prefix := ""
	if hasScope {
		prefix = "b."
	}

	conditions := []string{prefix + "tenant_id = $1"}
	args := []any{tenantID}
	idx := 2

	if filter.Status != "" {
		conditions = append(conditions, fmt.Sprintf("%sstatus = $%d::public.booking_status", prefix, idx))
		args = append(args, filter.Status)
		idx++
	}
	if filter.VehicleID != nil {
		conditions = append(conditions, fmt.Sprintf("%svehicle_id = $%d", prefix, idx))
		args = append(args, *filter.VehicleID)
		idx++
	}
	if filter.From != nil {
		conditions = append(conditions, fmt.Sprintf("%send_time >= $%d", prefix, idx))
		args = append(args, *filter.From)
		idx++
	}
	if filter.To != nil {
		conditions = append(conditions, fmt.Sprintf("%sstart_time <= $%d", prefix, idx))
		args = append(args, *filter.To)
		idx++
	}
	if hasScope {
		conditions = append(conditions, scopeClause)
		args = append(args, scopeArgs...)
		idx += len(scopeArgs)
	}

	whereClause := strings.Join(conditions, " AND ")

	var total int
	var countQuery string
	if hasScope {
		countQuery = fmt.Sprintf(`
SELECT COUNT(*)
FROM bkg_bookings b
LEFT JOIN flt_vehicles v ON v.id = b.vehicle_id AND v.tenant_id = b.tenant_id
LEFT JOIN emp_user u ON u.id = b.requester_id AND u.tenant_id = b.tenant_id
WHERE %s`, whereClause)
	} else {
		countQuery = fmt.Sprintf(`SELECT COUNT(*) FROM bkg_bookings WHERE %s`, whereClause)
	}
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

	var query string
	if hasScope {
		query = fmt.Sprintf(`
SELECT %s
FROM bkg_bookings
WHERE tenant_id = $1
  AND id IN (
    SELECT b.id
    FROM bkg_bookings b
    LEFT JOIN flt_vehicles v ON v.id = b.vehicle_id AND v.tenant_id = b.tenant_id
    LEFT JOIN emp_user u ON u.id = b.requester_id AND u.tenant_id = b.tenant_id
    WHERE %s
    ORDER BY b.start_time DESC, b.created_at DESC
    LIMIT $%d OFFSET $%d
  )
ORDER BY start_time DESC, created_at DESC
`, bookingSelectColumns, whereClause, idx, idx+1)
	} else {
		query = fmt.Sprintf(`
SELECT %s
FROM bkg_bookings
WHERE %s
ORDER BY start_time DESC, created_at DESC
LIMIT $%d OFFSET $%d
`, bookingSelectColumns, whereClause, idx, idx+1)
	}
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
gate_pass_qr = COALESCE($4, gate_pass_qr),
updated_at = NOW()
WHERE tenant_id = $1 AND id = $2
RETURNING %s
`, bookingSelectColumns)

	b, err := scanBooking(tx.QueryRow(ctx, query, tenantID, bookingID, status, gatePassQR))
	if err != nil {
		return nil, err
	}
	return b, nil
}

// UpdateBookingOverride records override_by and override_reason on bkg_bookings.
func (r *Repository) UpdateBookingOverride(ctx context.Context, tx pgx.Tx, tenantID, bookingID, overrideBy uuid.UUID, overrideReason string) error {
	const query = `
UPDATE bkg_bookings
SET
override_by = $3,
override_reason = NULLIF($4, ''),
updated_at = NOW()
WHERE tenant_id = $1 AND id = $2
`
	_, err := tx.Exec(ctx, query, tenantID, bookingID, overrideBy, strings.TrimSpace(overrideReason))
	if err != nil {
		return fmt.Errorf("update booking override: %w", err)
	}
	return nil
}

// UpdateBookingDispatch updates vehicle_id, driver_mode, and internal_driver_id on bkg_bookings.
func (r *Repository) UpdateBookingDispatch(
	ctx context.Context,
	tx pgx.Tx,
	tenantID, bookingID, vehicleID uuid.UUID,
	driverMode string,
	internalDriverID *uuid.UUID,
) (*Booking, error) {
	query := fmt.Sprintf(`
UPDATE bkg_bookings
SET
vehicle_id = $3,
driver_mode = $4::public.driver_mode,
internal_driver_id = $5,
updated_at = NOW()
WHERE tenant_id = $1 AND id = $2
RETURNING %s
`, bookingSelectColumns)

	b, err := scanBooking(tx.QueryRow(ctx, query, tenantID, bookingID, vehicleID, driverMode, internalDriverID))
	if err != nil {
		return nil, err
	}
	return b, nil
}

// UpdateBookingVehicle changes vehicle_id on bkg_bookings.
func (r *Repository) UpdateBookingVehicle(ctx context.Context, tx pgx.Tx, tenantID, bookingID, newVehicleID uuid.UUID) (*Booking, error) {
	query := fmt.Sprintf(`
UPDATE bkg_bookings
SET
vehicle_id = $3,
updated_at = NOW()
WHERE tenant_id = $1 AND id = $2
RETURNING %s
`, bookingSelectColumns)

	b, err := scanBooking(tx.QueryRow(ctx, query, tenantID, bookingID, newVehicleID))
	if err != nil {
		return nil, err
	}
	return b, nil
}

// DriverAckSummary captures driver acknowledgement status for a pool booking.
type DriverAckSummary struct {
	AckStatus   string
	ConfirmedAt *time.Time
}

// ListDriverAcksByBookings batch-loads acknowledgement status for POOL_BOOKING rows (no N+1).
func (r *Repository) ListDriverAcksByBookings(
	ctx context.Context,
	tx pgx.Tx,
	tenantID uuid.UUID,
	bookingIDs []uuid.UUID,
) (map[uuid.UUID]DriverAckSummary, error) {
	out := make(map[uuid.UUID]DriverAckSummary, len(bookingIDs))
	if len(bookingIDs) == 0 {
		return out, nil
	}
	const query = `
SELECT task_id, ack_status, COALESCE(confirmed_at, appealed_at)
FROM ops_driver_acknowledgements
WHERE tenant_id = $1
  AND task_kind = 'POOL_BOOKING'
  AND task_id = ANY($2::uuid[])
`
	rows, err := tx.Query(ctx, query, tenantID, bookingIDs)
	if err != nil {
		return out, fmt.Errorf("list driver acks by bookings: %w", err)
	}
	defer rows.Close()

	for rows.Next() {
		var taskID uuid.UUID
		var status string
		var ackAt *time.Time
		if err := rows.Scan(&taskID, &status, &ackAt); err != nil {
			return out, fmt.Errorf("scan driver ack summary: %w", err)
		}
		out[taskID] = DriverAckSummary{
			AckStatus:   strings.ToUpper(strings.TrimSpace(status)),
			ConfirmedAt: ackAt,
		}
	}
	return out, rows.Err()
}

// GetBookingDriverAck returns the driver acknowledgement summary for a single pool booking.
func (r *Repository) GetBookingDriverAck(
	ctx context.Context,
	tx pgx.Tx,
	tenantID, bookingID uuid.UUID,
) (*DriverAckSummary, error) {
	const query = `
SELECT ack_status, COALESCE(confirmed_at, appealed_at)
FROM ops_driver_acknowledgements
WHERE tenant_id = $1
  AND task_kind = 'POOL_BOOKING'
  AND task_id = $2
LIMIT 1
`
	var summary DriverAckSummary
	err := tx.QueryRow(ctx, query, tenantID, bookingID).Scan(&summary.AckStatus, &summary.ConfirmedAt)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, fmt.Errorf("get booking driver ack: %w", err)
	}
	summary.AckStatus = strings.ToUpper(strings.TrimSpace(summary.AckStatus))
	return &summary, nil
}

// UpdateBookingSchedule updates vehicle_id, start_time, end_time, and blocked_range on bkg_bookings.
func (r *Repository) UpdateBookingSchedule(
	ctx context.Context,
	tx pgx.Tx,
	tenantID, bookingID, vehicleID uuid.UUID,
	startTime, endTime, blockedEnd time.Time,
) (*Booking, error) {
	query := fmt.Sprintf(`
UPDATE bkg_bookings
SET
vehicle_id = $3,
start_time = $4,
end_time = $5,
blocked_range = tstzrange($4, $6, '[)'),
updated_at = NOW()
WHERE tenant_id = $1 AND id = $2
RETURNING %s
`, bookingSelectColumns)

	b, err := scanBooking(tx.QueryRow(ctx, query, tenantID, bookingID, vehicleID, startTime, endTime, blockedEnd))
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
