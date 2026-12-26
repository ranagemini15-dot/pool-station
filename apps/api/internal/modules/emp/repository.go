package emp

import (
	"context"
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

// Repository handles PostgreSQL operations for emp_ tables.
type Repository struct{}

// NewRepository creates a new emp Repository.
func NewRepository() *Repository {
	return &Repository{}
}

const employeeSelectColumns = `
	id,
	tenant_id,
	employee_id,
	full_name,
	email,
	phone,
	department,
	cost_center_code,
	job_title,
	role::text,
	status::text,
	supervisor_id,
	delegate_approver_id,
	sim_number,
	TO_CHAR(sim_expiry_date, 'YYYY-MM-DD'),
	hris_synced_at,
	created_at,
	updated_at
`

func scanEmployee(row pgx.Row) (*Employee, error) {
	var e Employee
	if err := row.Scan(
		&e.ID,
		&e.TenantID,
		&e.EmployeeID,
		&e.FullName,
		&e.Email,
		&e.Phone,
		&e.Department,
		&e.CostCenterCode,
		&e.JobTitle,
		&e.Role,
		&e.Status,
		&e.SupervisorID,
		&e.DelegateApproverID,
		&e.SimNumber,
		&e.SimExpiryDate,
		&e.HRISSyncedAt,
		&e.CreatedAt,
		&e.UpdatedAt,
	); err != nil {
		return nil, err
	}
	return &e, nil
}

// ResolveTenantIDByCode looks up an active tenant ID from sys_tenants by code (used by HRIS webhooks).
func (r *Repository) ResolveTenantIDByCode(ctx context.Context, pool *pgxpool.Pool, code string) (uuid.UUID, error) {
	const query = `
		SELECT id
		FROM sys_tenants
		WHERE UPPER(code) = UPPER($1) AND is_active = true
	`

	var tenantID uuid.UUID
	err := pool.QueryRow(ctx, query, code).Scan(&tenantID)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return uuid.Nil, nil
		}
		return uuid.Nil, fmt.Errorf("resolve tenant by code: %w", err)
	}
	return tenantID, nil
}

// ListEmployees lists employees with optional filters and pagination.
func (r *Repository) ListEmployees(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, filter ListEmployeesFilter) ([]Employee, int, error) {
	conditions := []string{"tenant_id = $1"}
	args := []any{tenantID}
	idx := 2

	if filter.OnlyUserID != nil {
		conditions = append(conditions, fmt.Sprintf("id = $%d", idx))
		args = append(args, *filter.OnlyUserID)
		idx++
	}
	if filter.Status != "" {
		conditions = append(conditions, fmt.Sprintf("status = $%d::public.employee_status", idx))
		args = append(args, filter.Status)
		idx++
	}
	if filter.Role != "" {
		conditions = append(conditions, fmt.Sprintf("role = $%d::public.user_role", idx))
		args = append(args, filter.Role)
		idx++
	}
	if filter.Department != "" {
		conditions = append(conditions, fmt.Sprintf("LOWER(department) = LOWER($%d)", idx))
		args = append(args, filter.Department)
		idx++
	}
	if filter.Search != "" {
		conditions = append(conditions, fmt.Sprintf(`(
			LOWER(full_name) LIKE LOWER($%d)
			OR LOWER(employee_id) LIKE LOWER($%d)
			OR LOWER(email) LIKE LOWER($%d)
			OR LOWER(COALESCE(department, '')) LIKE LOWER($%d)
			OR LOWER(COALESCE(job_title, '')) LIKE LOWER($%d)
		)`, idx, idx, idx, idx, idx))
		args = append(args, "%"+filter.Search+"%")
		idx++
	}

	whereClause := strings.Join(conditions, " AND ")

	var total int
	countQuery := fmt.Sprintf(`SELECT COUNT(*) FROM emp_user WHERE %s`, whereClause)
	if err := tx.QueryRow(ctx, countQuery, args...).Scan(&total); err != nil {
		return nil, 0, fmt.Errorf("count employees: %w", err)
	}

	offset := (filter.Page - 1) * filter.Limit
	query := fmt.Sprintf(`
		SELECT %s
		FROM emp_user
		WHERE %s
		ORDER BY full_name ASC
		LIMIT $%d OFFSET $%d
	`, employeeSelectColumns, whereClause, idx, idx+1)
	queryArgs := append(append([]any{}, args...), filter.Limit, offset)

	rows, err := tx.Query(ctx, query, queryArgs...)
	if err != nil {
		return nil, 0, fmt.Errorf("list employees: %w", err)
	}
	defer rows.Close()

	items := make([]Employee, 0)
	for rows.Next() {
		e, err := scanEmployee(rows)
		if err != nil {
			return nil, 0, fmt.Errorf("scan employee: %w", err)
		}
		items = append(items, *e)
	}
	if err := rows.Err(); err != nil {
		return nil, 0, fmt.Errorf("iterate employees: %w", err)
	}
	return items, total, nil
}

// GetBufferMinutes fetches default_buffer_minutes from sys_tenant_policies.
func (r *Repository) GetBufferMinutes(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID) (int, error) {
	const query = `SELECT default_buffer_minutes FROM sys_tenant_policies WHERE tenant_id = $1`
	var buf int
	err := tx.QueryRow(ctx, query, tenantID).Scan(&buf)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return 30, nil
		}
		return 0, fmt.Errorf("get buffer minutes: %w", err)
	}
	return buf, nil
}

const activeDriverRoleFilter = `
	u.status = 'ACTIVE'::public.employee_status
	AND EXISTS (
		SELECT 1
		FROM sys_user_scopes sc
		WHERE sc.tenant_id = u.tenant_id
		  AND sc.user_id = u.id
		  AND UPPER(sc.role_code) = 'DRIVER'
		  AND sc.is_active = TRUE
	)
`

// EnsureDriverProfile idempotently creates or re-enables an emp_driver row without overwriting sim_type or home_pool_id.
func (r *Repository) EnsureDriverProfile(ctx context.Context, tx pgx.Tx, tenantID, userID uuid.UUID) error {
	_, err := tx.Exec(ctx, `
		INSERT INTO emp_driver (tenant_id, user_id, is_available)
		VALUES ($1, $2, TRUE)
		ON CONFLICT (tenant_id, user_id) DO UPDATE
		SET is_available = TRUE
	`, tenantID, userID)
	if err != nil {
		return fmt.Errorf("ensure driver profile: %w", err)
	}
	return nil
}

// ListDrivers returns all active internal drivers registered for the tenant (single source of truth: role DRIVER).
func (r *Repository) ListDrivers(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, driverUserID *uuid.UUID) ([]AvailableDriver, error) {
	args := []any{tenantID}
	userClause := ""
	if driverUserID != nil {
		userClause = "\n\t\t  AND d.user_id = $2"
		args = append(args, *driverUserID)
	}
	query := `
		SELECT
			d.id AS driver_id,
			u.id AS user_id,
			u.employee_id,
			u.full_name,
			u.phone,
			d.home_pool_id,
			d.sim_type,
			u.sim_number,
			d.is_available
		FROM emp_driver d
		INNER JOIN emp_user u ON u.id = d.user_id AND u.tenant_id = d.tenant_id
		WHERE d.tenant_id = $1
		  AND ` + activeDriverRoleFilter + userClause + `
		ORDER BY u.full_name ASC
	`

	rows, err := tx.Query(ctx, query, args...)
	if err != nil {
		return nil, fmt.Errorf("list drivers: %w", err)
	}
	defer rows.Close()

	drivers := make([]AvailableDriver, 0)
	for rows.Next() {
		var d AvailableDriver
		if err := rows.Scan(
			&d.DriverID,
			&d.UserID,
			&d.EmployeeID,
			&d.FullName,
			&d.Phone,
			&d.HomePoolID,
			&d.SimType,
			&d.SimNumber,
			&d.IsAvailable,
		); err != nil {
			return nil, fmt.Errorf("scan driver: %w", err)
		}
		drivers = append(drivers, d)
	}
	if err := rows.Err(); err != nil {
		return nil, fmt.Errorf("iterate drivers: %w", err)
	}
	return drivers, nil
}

// ListAvailableDrivers returns internal drivers available 24/7.
// Regular SHIFT and normal weekend/holiday OFF rows do NOT block availability;
// only LEAVE/SICK/PERMIT, ALPA/mangkir OFF rows, active pool bookings, or active driver-only assignments block.
func (r *Repository) ListAvailableDrivers(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, start, end, blockedEnd time.Time, driverUserID *uuid.UUID) ([]AvailableDriver, error) {
	args := []any{tenantID, start, end, blockedEnd}
	userClause := ""
	if driverUserID != nil {
		userClause = "\n\t\t  AND d.user_id = $5"
		args = append(args, *driverUserID)
	}
	query := `
		SELECT
			d.id AS driver_id,
			u.id AS user_id,
			u.employee_id,
			u.full_name,
			u.phone,
			d.home_pool_id,
			d.sim_type,
			u.sim_number,
			d.is_available,
			EXISTS (
				SELECT 1
				FROM emp_driver_schedules s
				WHERE s.tenant_id = $1
				  AND s.driver_id = d.id
				  AND s.schedule_type = 'OFF'::public.driver_schedule_type
				  AND NOT (LOWER(COALESCE(s.notes, '')) ~ '(alpa|alpha|mangkir|tanpa keterangan)')
				  AND s.time_range && tstzrange($2, $3, '[)')
			) AS is_holiday_overtime,
			(
				SELECT NULLIF(TRIM(SPLIT_PART(REPLACE(COALESCE(s.notes, 'Hari Libur / Akhir Pekan'), E'\r', ''), E'\n', 1)), '')
				FROM emp_driver_schedules s
				WHERE s.tenant_id = $1
				  AND s.driver_id = d.id
				  AND s.schedule_type = 'OFF'::public.driver_schedule_type
				  AND NOT (LOWER(COALESCE(s.notes, '')) ~ '(alpa|alpha|mangkir|tanpa keterangan)')
				  AND s.time_range && tstzrange($2, $3, '[)')
				ORDER BY lower(s.time_range) ASC
				LIMIT 1
			) AS holiday_note
		FROM emp_driver d
		INNER JOIN emp_user u ON u.id = d.user_id AND u.tenant_id = d.tenant_id
		WHERE d.tenant_id = $1
		  AND d.is_available = true
		  AND ` + activeDriverRoleFilter + userClause + `
		  AND NOT EXISTS (
			SELECT 1
			FROM emp_driver_schedules s
			WHERE s.tenant_id = $1
			  AND s.driver_id = d.id
			  AND (
				s.schedule_type IN (
					'LEAVE'::public.driver_schedule_type,
					'SICK'::public.driver_schedule_type,
					'PERMIT'::public.driver_schedule_type
				)
				OR (
					s.schedule_type = 'OFF'::public.driver_schedule_type
					AND LOWER(COALESCE(s.notes, '')) ~ '(alpa|alpha|mangkir|tanpa keterangan)'
				)
			  )
			  AND s.time_range && tstzrange($2, $3, '[)')
		  )
		  AND NOT EXISTS (
			SELECT 1
			FROM bkg_bookings b
			WHERE b.tenant_id = $1
			  AND b.internal_driver_id = d.id
			  AND b.status IN ('APPROVED'::public.booking_status, 'CHECKED_OUT'::public.booking_status)
			  AND b.blocked_range && tstzrange($2, $4, '[)')
		  )
		  AND NOT EXISTS (
			SELECT 1
			FROM bkg_driver_assignments da
			WHERE da.tenant_id = $1
			  AND da.driver_id = d.id
			  AND da.status IN ('SCHEDULED', 'IN_PROGRESS')
			  AND da.blocked_range && tstzrange($2, $4, '[)')
		  )
		ORDER BY u.full_name ASC
	`

	rows, err := tx.Query(ctx, query, args...)
	if err != nil {
		return nil, fmt.Errorf("list available drivers: %w", err)
	}
	defer rows.Close()

	drivers := make([]AvailableDriver, 0)
	for rows.Next() {
		var d AvailableDriver
		if err := rows.Scan(
			&d.DriverID,
			&d.UserID,
			&d.EmployeeID,
			&d.FullName,
			&d.Phone,
			&d.HomePoolID,
			&d.SimType,
			&d.SimNumber,
			&d.IsAvailable,
			&d.IsHolidayOvertime,
			&d.HolidayNote,
		); err != nil {
			return nil, fmt.Errorf("scan available driver: %w", err)
		}
		drivers = append(drivers, d)
	}
	if err := rows.Err(); err != nil {
		return nil, fmt.Errorf("iterate available drivers: %w", err)
	}
	return drivers, nil
}

// GetEmployeeByCode fetches an employee by tenant and employee_id.
func (r *Repository) GetEmployeeByCode(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, employeeID string) (*Employee, error) {
	query := fmt.Sprintf(`
		SELECT %s
		FROM emp_user
		WHERE tenant_id = $1 AND employee_id = $2
		FOR UPDATE
	`, employeeSelectColumns)

	e, err := scanEmployee(tx.QueryRow(ctx, query, tenantID, employeeID))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, fmt.Errorf("get employee by code: %w", err)
	}
	return e, nil
}

// UpdateEmployeeFromHRIS updates an existing emp_user row from HRIS webhook data.
func (r *Repository) UpdateEmployeeFromHRIS(ctx context.Context, tx pgx.Tx, id uuid.UUID, p HrisEmployeeWebhookPayload) (*Employee, error) {
	query := fmt.Sprintf(`
		UPDATE emp_user
		SET
			full_name = COALESCE($2, full_name),
			email = COALESCE($3, email),
			phone = COALESCE($4, phone),
			department = COALESCE($5, department),
			job_title = COALESCE($6, job_title),
			status = $7::public.employee_status,
			hris_synced_at = NOW()
		WHERE id = $1
		RETURNING %s
	`, employeeSelectColumns)

	e, err := scanEmployee(tx.QueryRow(
		ctx,
		query,
		id,
		p.FullName,
		p.Email,
		p.Phone,
		p.Department,
		p.JobTitle,
		p.Status,
	))
	if err != nil {
		return nil, err
	}
	return e, nil
}

// InsertEmployeeFromHRIS creates a new emp_user row from HRIS webhook data.
func (r *Repository) InsertEmployeeFromHRIS(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, p HrisEmployeeWebhookPayload) (*Employee, error) {
	query := fmt.Sprintf(`
		INSERT INTO emp_user (
			tenant_id,
			employee_id,
			full_name,
			email,
			phone,
			department,
			job_title,
			status,
			hris_synced_at
		) VALUES (
			$1, $2, $3, $4, $5, $6, $7, $8::public.employee_status, NOW()
		)
		RETURNING %s
	`, employeeSelectColumns)

	e, err := scanEmployee(tx.QueryRow(
		ctx,
		query,
		tenantID,
		p.EmployeeID,
		*p.FullName,
		*p.Email,
		p.Phone,
		p.Department,
		p.JobTitle,
		p.Status,
	))
	if err != nil {
		return nil, err
	}
	return e, nil
}

// AutoOffboardEmployee cancels future unstarted bookings and marks driver unavailable if applicable.
func (r *Repository) AutoOffboardEmployee(ctx context.Context, tx pgx.Tx, tenantID, userID uuid.UUID) (int64, bool, error) {
	const cancelQuery = `
		UPDATE bkg_bookings
		SET status = 'CANCELLED'::public.booking_status
		WHERE tenant_id = $1
		  AND requester_id = $2
		  AND status IN ('DRAFT'::public.booking_status, 'PENDING_APPROVAL'::public.booking_status, 'APPROVED'::public.booking_status)
		  AND start_time > NOW()
	`
	tag, err := tx.Exec(ctx, cancelQuery, tenantID, userID)
	if err != nil {
		return 0, false, fmt.Errorf("auto-offboard cancel bookings: %w", err)
	}

	const disableDriverQuery = `
		UPDATE emp_driver
		SET is_available = false
		WHERE tenant_id = $1 AND user_id = $2
	`
	drvTag, err := tx.Exec(ctx, disableDriverQuery, tenantID, userID)
	if err != nil {
		return 0, false, fmt.Errorf("auto-offboard disable driver: %w", err)
	}

	return tag.RowsAffected(), drvTag.RowsAffected() > 0, nil
}

// FindDriverIDByEmployeeCode looks up emp_driver.id via emp_user.employee_id for active DRIVER role users.
func (r *Repository) FindDriverIDByEmployeeCode(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, employeeID string) (uuid.UUID, bool, error) {
	query := `
		SELECT d.id
		FROM emp_driver d
		INNER JOIN emp_user u ON u.id = d.user_id AND u.tenant_id = d.tenant_id
		WHERE d.tenant_id = $1
		  AND u.employee_id = $2
		  AND ` + activeDriverRoleFilter
	var driverID uuid.UUID
	err := tx.QueryRow(ctx, query, tenantID, employeeID).Scan(&driverID)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return uuid.Nil, false, nil
		}
		return uuid.Nil, false, fmt.Errorf("find driver by employee code: %w", err)
	}
	return driverID, true, nil
}

// UpsertDriverSchedule updates an existing schedule matching (tenant_id, driver_id, hris_ref_id) or inserts a new one.
func (r *Repository) UpsertDriverSchedule(ctx context.Context, tx pgx.Tx, tenantID, driverID uuid.UUID, item HrisScheduleItem) (DriverSchedule, error) {
	const findQuery = `
		SELECT id
		FROM emp_driver_schedules
		WHERE tenant_id = $1 AND driver_id = $2 AND hris_ref_id = $3
		ORDER BY synced_at DESC
		LIMIT 1
	`

	var existingID uuid.UUID
	err := tx.QueryRow(ctx, findQuery, tenantID, driverID, item.HRISRefID).Scan(&existingID)

	var ds DriverSchedule
	if err == nil {
		const updateQuery = `
			UPDATE emp_driver_schedules
			SET
				schedule_type = $2::public.driver_schedule_type,
				time_range = tstzrange($3, $4, '[)'),
				notes = $5,
				synced_at = NOW()
			WHERE id = $1
			RETURNING id, tenant_id, driver_id, schedule_type::text, time_range::text, hris_ref_id, notes, synced_at
		`
		err = tx.QueryRow(ctx, updateQuery, existingID, item.ScheduleType, item.StartTime, item.EndTime, item.Notes).Scan(
			&ds.ID, &ds.TenantID, &ds.DriverID, &ds.ScheduleType, &ds.TimeRange, &ds.HRISRefID, &ds.Notes, &ds.SyncedAt,
		)
		if err != nil {
			return DriverSchedule{}, fmt.Errorf("update driver schedule: %w", err)
		}
		return ds, nil
	}

	if !errors.Is(err, pgx.ErrNoRows) {
		return DriverSchedule{}, fmt.Errorf("find driver schedule: %w", err)
	}

	const insertQuery = `
		INSERT INTO emp_driver_schedules (
			tenant_id,
			driver_id,
			schedule_type,
			time_range,
			hris_ref_id,
			notes
		) VALUES (
			$1, $2, $3::public.driver_schedule_type, tstzrange($4, $5, '[)'), $6, $7
		)
		RETURNING id, tenant_id, driver_id, schedule_type::text, time_range::text, hris_ref_id, notes, synced_at
	`
	err = tx.QueryRow(ctx, insertQuery, tenantID, driverID, item.ScheduleType, item.StartTime, item.EndTime, item.HRISRefID, item.Notes).Scan(
		&ds.ID, &ds.TenantID, &ds.DriverID, &ds.ScheduleType, &ds.TimeRange, &ds.HRISRefID, &ds.Notes, &ds.SyncedAt,
	)
	if err != nil {
		return DriverSchedule{}, fmt.Errorf("insert driver schedule: %w", err)
	}
	return ds, nil
}

// ListDriverSchedules returns HRIS driver schedules joined with employee metadata.
func (r *Repository) ListDriverSchedules(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, filter ListDriverSchedulesFilter) ([]DriverScheduleView, int, error) {
	conditions := []string{"s.tenant_id = $1", activeDriverRoleFilter}
	args := []any{tenantID}
	idx := 2

	if filter.DriverID != nil {
		conditions = append(conditions, fmt.Sprintf("s.driver_id = $%d", idx))
		args = append(args, *filter.DriverID)
		idx++
	}
	if filter.DriverUserID != nil {
		conditions = append(conditions, fmt.Sprintf("d.user_id = $%d", idx))
		args = append(args, *filter.DriverUserID)
		idx++
	}
	if filter.ScheduleType != "" {
		conditions = append(conditions, fmt.Sprintf("s.schedule_type = $%d::public.driver_schedule_type", idx))
		args = append(args, filter.ScheduleType)
		idx++
	}
	if filter.From != nil && filter.To != nil {
		conditions = append(conditions, fmt.Sprintf("s.time_range && tstzrange($%d, $%d, '[)')", idx, idx+1))
		args = append(args, *filter.From, *filter.To)
		idx += 2
	} else if filter.From != nil {
		conditions = append(conditions, fmt.Sprintf("upper(s.time_range) >= $%d", idx))
		args = append(args, *filter.From)
		idx++
	} else if filter.To != nil {
		conditions = append(conditions, fmt.Sprintf("lower(s.time_range) <= $%d", idx))
		args = append(args, *filter.To)
		idx++
	}

	whereClause := strings.Join(conditions, " AND ")
	var total int
	countSQL := fmt.Sprintf(`
		SELECT COUNT(*)
		FROM emp_driver_schedules s
		INNER JOIN emp_driver d ON d.id = s.driver_id AND d.tenant_id = s.tenant_id
		INNER JOIN emp_user u ON u.id = d.user_id AND u.tenant_id = d.tenant_id
		WHERE %s
	`, whereClause)
	if err := tx.QueryRow(ctx, countSQL, args...).Scan(&total); err != nil {
		return nil, 0, fmt.Errorf("count driver schedules: %w", err)
	}

	offset := (filter.Page - 1) * filter.Limit
	query := fmt.Sprintf(`
		SELECT
			s.id,
			s.tenant_id,
			s.driver_id,
			u.employee_id,
			u.full_name,
			d.sim_type,
			s.schedule_type::text,
			s.time_range::text,
			lower(s.time_range) AS start_time,
			upper(s.time_range) AS end_time,
			s.hris_ref_id,
			s.notes,
			s.synced_at
		FROM emp_driver_schedules s
		INNER JOIN emp_driver d ON d.id = s.driver_id AND d.tenant_id = s.tenant_id
		INNER JOIN emp_user u ON u.id = d.user_id AND u.tenant_id = d.tenant_id
		WHERE %s
		ORDER BY lower(s.time_range) DESC, u.full_name ASC
		LIMIT $%d OFFSET $%d
	`, whereClause, idx, idx+1)
	queryArgs := append(append([]any{}, args...), filter.Limit, offset)

	rows, err := tx.Query(ctx, query, queryArgs...)
	if err != nil {
		return nil, 0, fmt.Errorf("list driver schedules: %w", err)
	}
	defer rows.Close()

	items := make([]DriverScheduleView, 0)
	for rows.Next() {
		var item DriverScheduleView
		if err := rows.Scan(
			&item.ID, &item.TenantID, &item.DriverID, &item.EmployeeID, &item.DriverName,
			&item.SimType, &item.ScheduleType, &item.TimeRange, &item.StartTime, &item.EndTime,
			&item.HRISRefID, &item.Notes, &item.SyncedAt,
		); err != nil {
			return nil, 0, fmt.Errorf("scan driver schedule view: %w", err)
		}
		items = append(items, item)
	}
	return items, total, rows.Err()
}
