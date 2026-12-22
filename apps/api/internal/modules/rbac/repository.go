package rbac

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

// Repository handles PostgreSQL operations for emp_user auth, sys_user_scopes,
// sys_approval_delegations, sys_user_sessions, and kiosk board reads.
type Repository struct{}

// NewRepository creates a new rbac Repository.
func NewRepository() *Repository {
	return &Repository{}
}

func (r *Repository) ResolveTenantID(ctx context.Context, tx pgx.Tx, tenantCode string) (uuid.UUID, error) {
	if strings.TrimSpace(tenantCode) != "" {
		var id uuid.UUID
		err := tx.QueryRow(ctx, `SELECT id FROM sys_tenants WHERE UPPER(code) = UPPER($1) AND is_active = TRUE LIMIT 1`, strings.TrimSpace(tenantCode)).Scan(&id)
		if err != nil {
			if errors.Is(err, pgx.ErrNoRows) {
				return uuid.Nil, nil
			}
			return uuid.Nil, err
		}
		return id, nil
	}
	var id uuid.UUID
	err := tx.QueryRow(ctx, `SELECT id FROM sys_tenants WHERE is_active = TRUE ORDER BY created_at ASC LIMIT 1`).Scan(&id)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return uuid.Nil, nil
		}
		return uuid.Nil, err
	}
	return id, nil
}

func (r *Repository) GetUserByEmail(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, email string) (*AuthUser, error) {
	const q = `
		SELECT id, tenant_id, employee_id, full_name, email, department, cost_center_code, job_title, role::text, status::text
		FROM emp_user
		WHERE tenant_id = $1 AND LOWER(email) = LOWER($2)
	`
	var u AuthUser
	err := tx.QueryRow(ctx, q, tenantID, strings.TrimSpace(email)).Scan(
		&u.ID, &u.TenantID, &u.EmployeeID, &u.FullName, &u.Email,
		&u.Department, &u.CostCenterCode, &u.JobTitle, &u.Role, &u.Status,
	)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, fmt.Errorf("get user by email: %w", err)
	}
	return &u, nil
}

func (r *Repository) GetUserByID(ctx context.Context, tx pgx.Tx, tenantID, userID uuid.UUID) (*AuthUser, error) {
	const q = `
		SELECT id, tenant_id, employee_id, full_name, email, department, cost_center_code, job_title, role::text, status::text
		FROM emp_user
		WHERE tenant_id = $1 AND id = $2
	`
	var u AuthUser
	err := tx.QueryRow(ctx, q, tenantID, userID).Scan(
		&u.ID, &u.TenantID, &u.EmployeeID, &u.FullName, &u.Email,
		&u.Department, &u.CostCenterCode, &u.JobTitle, &u.Role, &u.Status,
	)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, fmt.Errorf("get user by id: %w", err)
	}
	return &u, nil
}

const scopeSelectCols = `
	id, tenant_id, user_id, role_code, scope_type, pool_id,
	department_code, ownership_type, permissions_json, is_active, created_at, updated_at
`

func scanScope(row pgx.Row) (*UserScope, error) {
	var (
		s        UserScope
		rawPerms []byte
	)
	if err := row.Scan(
		&s.ID, &s.TenantID, &s.UserID, &s.RoleCode, &s.ScopeType, &s.PoolID,
		&s.DepartmentCode, &s.OwnershipType, &rawPerms, &s.IsActive, &s.CreatedAt, &s.UpdatedAt,
	); err != nil {
		return nil, err
	}
	s.PermissionsJSON = []string{}
	if len(rawPerms) > 0 {
		_ = json.Unmarshal(rawPerms, &s.PermissionsJSON)
	}
	return &s, nil
}

func (r *Repository) ListScopes(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, f UserScopeFilter) ([]UserScope, error) {
	conds := []string{"tenant_id = $1"}
	args := []any{tenantID}
	idx := 2
	if f.UserID != nil {
		conds = append(conds, fmt.Sprintf("user_id = $%d", idx))
		args = append(args, *f.UserID)
		idx++
	}
	if f.RoleCode != "" {
		conds = append(conds, fmt.Sprintf("role_code = $%d", idx))
		args = append(args, f.RoleCode)
		idx++
	}
	if f.ScopeType != "" {
		conds = append(conds, fmt.Sprintf("scope_type = $%d", idx))
		args = append(args, f.ScopeType)
		idx++
	}
	if f.IsActive != nil {
		conds = append(conds, fmt.Sprintf("is_active = $%d", idx))
		args = append(args, *f.IsActive)
	}

	q := fmt.Sprintf(`SELECT %s FROM sys_user_scopes WHERE %s ORDER BY created_at DESC`, scopeSelectCols, strings.Join(conds, " AND "))
	rows, err := tx.Query(ctx, q, args...)
	if err != nil {
		return nil, fmt.Errorf("list user scopes: %w", err)
	}
	defer rows.Close()

	out := make([]UserScope, 0)
	for rows.Next() {
		sc, err := scanScope(rows)
		if err != nil {
			return nil, fmt.Errorf("scan user scope: %w", err)
		}
		out = append(out, *sc)
	}
	return out, rows.Err()
}

func (r *Repository) GetScopeByID(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID, forUpdate bool) (*UserScope, error) {
	lock := ""
	if forUpdate {
		lock = " FOR UPDATE"
	}
	q := fmt.Sprintf(`SELECT %s FROM sys_user_scopes WHERE tenant_id = $1 AND id = $2%s`, scopeSelectCols, lock)
	sc, err := scanScope(tx.QueryRow(ctx, q, tenantID, id))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, fmt.Errorf("get user scope: %w", err)
	}
	return sc, nil
}

func (r *Repository) CreateScope(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, req CreateUserScopeRequest, isActive bool) (*UserScope, error) {
	perms := req.PermissionsJSON
	if perms == nil {
		perms = []string{}
	}
	permsJSON, _ := json.Marshal(perms)
	q := fmt.Sprintf(`
		INSERT INTO sys_user_scopes (
			tenant_id, user_id, role_code, scope_type, pool_id,
			department_code, ownership_type, permissions_json, is_active
		) VALUES ($1, $2, $3, $4, $5, $6, $7, $8::jsonb, $9)
		RETURNING %s
	`, scopeSelectCols)
	return scanScope(tx.QueryRow(ctx, q, tenantID, req.UserID, req.RoleCode, req.ScopeType, req.PoolID, req.DepartmentCode, req.OwnershipType, permsJSON, isActive))
}

func (r *Repository) UpdateScope(ctx context.Context, tx pgx.Tx, s UserScope) (*UserScope, error) {
	perms := s.PermissionsJSON
	if perms == nil {
		perms = []string{}
	}
	permsJSON, _ := json.Marshal(perms)
	q := fmt.Sprintf(`
		UPDATE sys_user_scopes
		SET role_code = $3, scope_type = $4, pool_id = $5,
		    department_code = $6, ownership_type = $7, permissions_json = $8::jsonb,
		    is_active = $9, updated_at = NOW()
		WHERE tenant_id = $1 AND id = $2
		RETURNING %s
	`, scopeSelectCols)
	return scanScope(tx.QueryRow(ctx, q, s.TenantID, s.ID, s.RoleCode, s.ScopeType, s.PoolID, s.DepartmentCode, s.OwnershipType, permsJSON, s.IsActive))
}

func (r *Repository) DeleteScope(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID) error {
	_, err := tx.Exec(ctx, `DELETE FROM sys_user_scopes WHERE tenant_id = $1 AND id = $2`, tenantID, id)
	return err
}

const delSelectCols = `
	id, tenant_id, delegator_user_id, delegate_user_id, valid_from, valid_until,
	reason, is_active, created_by, created_at
`

func scanDelegation(row pgx.Row) (*ApprovalDelegation, error) {
	var d ApprovalDelegation
	if err := row.Scan(&d.ID, &d.TenantID, &d.DelegatorUserID, &d.DelegateUserID, &d.ValidFrom, &d.ValidUntil, &d.Reason, &d.IsActive, &d.CreatedBy, &d.CreatedAt); err != nil {
		return nil, err
	}
	return &d, nil
}

func (r *Repository) ListDelegations(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, f DelegationFilter) ([]ApprovalDelegation, error) {
	conds := []string{"tenant_id = $1"}
	args := []any{tenantID}
	idx := 2
	if f.DelegatorUserID != nil {
		conds = append(conds, fmt.Sprintf("delegator_user_id = $%d", idx))
		args = append(args, *f.DelegatorUserID)
		idx++
	}
	if f.DelegateUserID != nil {
		conds = append(conds, fmt.Sprintf("delegate_user_id = $%d", idx))
		args = append(args, *f.DelegateUserID)
		idx++
	}
	if f.ActiveOnly {
		conds = append(conds, "is_active = TRUE AND valid_until > NOW()")
	}
	q := fmt.Sprintf(`SELECT %s FROM sys_approval_delegations WHERE %s ORDER BY created_at DESC`, delSelectCols, strings.Join(conds, " AND "))
	rows, err := tx.Query(ctx, q, args...)
	if err != nil {
		return nil, fmt.Errorf("list delegations: %w", err)
	}
	defer rows.Close()

	out := make([]ApprovalDelegation, 0)
	for rows.Next() {
		d, err := scanDelegation(rows)
		if err != nil {
			return nil, fmt.Errorf("scan delegation: %w", err)
		}
		out = append(out, *d)
	}
	return out, rows.Err()
}

func (r *Repository) GetDelegationByID(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID, forUpdate bool) (*ApprovalDelegation, error) {
	lock := ""
	if forUpdate {
		lock = " FOR UPDATE"
	}
	q := fmt.Sprintf(`SELECT %s FROM sys_approval_delegations WHERE tenant_id = $1 AND id = $2%s`, delSelectCols, lock)
	d, err := scanDelegation(tx.QueryRow(ctx, q, tenantID, id))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, err
	}
	return d, nil
}

func (r *Repository) CreateDelegation(ctx context.Context, tx pgx.Tx, tenantID, createdBy uuid.UUID, req CreateApprovalDelegationRequest) (*ApprovalDelegation, error) {
	q := fmt.Sprintf(`
		INSERT INTO sys_approval_delegations (
			tenant_id, delegator_user_id, delegate_user_id, valid_from, valid_until, reason, created_by
		) VALUES ($1, $2, $3, $4, $5, $6, $7)
		RETURNING %s
	`, delSelectCols)
	return scanDelegation(tx.QueryRow(ctx, q, tenantID, req.DelegatorUserID, req.DelegateUserID, req.ValidFrom, req.ValidUntil, req.Reason, createdBy))
}

func (r *Repository) RevokeDelegation(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID) (*ApprovalDelegation, error) {
	q := fmt.Sprintf(`
		UPDATE sys_approval_delegations
		SET is_active = FALSE
		WHERE tenant_id = $1 AND id = $2
		RETURNING %s
	`, delSelectCols)
	return scanDelegation(tx.QueryRow(ctx, q, tenantID, id))
}

const sessionSelectCols = `
	id, tenant_id, user_id, session_type, device_name, pool_id,
	HOST(ip_address), user_agent, last_used_at, expires_at, revoked_at, revoked_reason, created_at
`

func scanSession(row pgx.Row) (*UserSession, error) {
	var s UserSession
	if err := row.Scan(
		&s.ID, &s.TenantID, &s.UserID, &s.SessionType, &s.DeviceName, &s.PoolID,
		&s.IPAddress, &s.UserAgent, &s.LastUsedAt, &s.ExpiresAt, &s.RevokedAt, &s.RevokedReason, &s.CreatedAt,
	); err != nil {
		return nil, err
	}
	return &s, nil
}

func (r *Repository) CreateSession(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, userID *uuid.UUID, sessionType, deviceName string, poolID *uuid.UUID, tokenHash, ipAddress, userAgent string, expiresAt time.Time) (*UserSession, error) {
	q := fmt.Sprintf(`
		INSERT INTO sys_user_sessions (
			tenant_id, user_id, session_type, device_name, pool_id,
			token_hash, ip_address, user_agent, last_used_at, expires_at
		) VALUES (
			$1, $2, $3, $4, $5,
			$6, NULLIF($7, '')::inet, NULLIF($8, ''), NOW(), $9
		)
		RETURNING %s
	`, sessionSelectCols)
	return scanSession(tx.QueryRow(ctx, q, tenantID, userID, sessionType, deviceName, poolID, tokenHash, ipAddress, userAgent, expiresAt))
}

func (r *Repository) GetSessionByTokenHash(ctx context.Context, tx pgx.Tx, tokenHash string) (*UserSession, error) {
	q := fmt.Sprintf(`
		SELECT %s
		FROM sys_user_sessions
		WHERE token_hash = $1 AND revoked_at IS NULL AND expires_at > NOW()
		FOR UPDATE
	`, sessionSelectCols)
	s, err := scanSession(tx.QueryRow(ctx, q, tokenHash))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, err
	}
	return s, nil
}

func (r *Repository) RotateSessionTokenHash(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID, newHash string, newExpiresAt time.Time) error {
	_, err := tx.Exec(ctx, `
		UPDATE sys_user_sessions
		SET token_hash = $3, last_used_at = NOW(), expires_at = $4
		WHERE tenant_id = $1 AND id = $2
	`, tenantID, id, newHash, newExpiresAt)
	return err
}

func (r *Repository) ListSessions(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, f SessionFilter) ([]UserSession, error) {
	conds := []string{"tenant_id = $1"}
	args := []any{tenantID}
	idx := 2
	if f.UserID != nil {
		conds = append(conds, fmt.Sprintf("user_id = $%d", idx))
		args = append(args, *f.UserID)
		idx++
	}
	if f.SessionType != "" {
		conds = append(conds, fmt.Sprintf("session_type = $%d", idx))
		args = append(args, f.SessionType)
		idx++
	}
	if f.PoolID != nil {
		conds = append(conds, fmt.Sprintf("pool_id = $%d", idx))
		args = append(args, *f.PoolID)
		idx++
	}
	if f.ActiveOnly {
		conds = append(conds, "revoked_at IS NULL AND expires_at > NOW()")
	}
	q := fmt.Sprintf(`SELECT %s FROM sys_user_sessions WHERE %s ORDER BY created_at DESC`, sessionSelectCols, strings.Join(conds, " AND "))
	rows, err := tx.Query(ctx, q, args...)
	if err != nil {
		return nil, fmt.Errorf("list sessions: %w", err)
	}
	defer rows.Close()

	out := make([]UserSession, 0)
	for rows.Next() {
		s, err := scanSession(rows)
		if err != nil {
			return nil, fmt.Errorf("scan session: %w", err)
		}
		out = append(out, *s)
	}
	return out, rows.Err()
}

func (r *Repository) GetSessionByID(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID, forUpdate bool) (*UserSession, error) {
	lock := ""
	if forUpdate {
		lock = " FOR UPDATE"
	}
	q := fmt.Sprintf(`SELECT %s FROM sys_user_sessions WHERE tenant_id = $1 AND id = $2%s`, sessionSelectCols, lock)
	s, err := scanSession(tx.QueryRow(ctx, q, tenantID, id))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, err
	}
	return s, nil
}

func (r *Repository) RevokeSession(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID, reason string) (*UserSession, error) {
	q := fmt.Sprintf(`
		UPDATE sys_user_sessions
		SET revoked_at = NOW(), revoked_reason = $3
		WHERE tenant_id = $1 AND id = $2
		RETURNING %s
	`, sessionSelectCols)
	return scanSession(tx.QueryRow(ctx, q, tenantID, id, reason))
}

func (r *Repository) ListKioskBoardCards(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, poolID *uuid.UUID) ([]KioskVehicleCard, error) {
	const q = `
		SELECT
			v.id,
			v.plate_number,
			v.brand,
			v.model,
			v.ownership_type::text,
			v.status::text,
			v.current_pool_id,
			p.name,
			b.destination,
			b.end_time
		FROM flt_vehicles v
		LEFT JOIN sys_pools p ON p.id = v.current_pool_id AND p.tenant_id = v.tenant_id
		LEFT JOIN LATERAL (
			SELECT destination, end_time
			FROM bkg_bookings bk
			WHERE bk.tenant_id = v.tenant_id
			  AND bk.vehicle_id = v.id
			  AND bk.status = 'CHECKED_OUT'::public.booking_status
			ORDER BY bk.end_time ASC
			LIMIT 1
		) b ON TRUE
		WHERE v.tenant_id = $1
		  AND v.is_active = TRUE
		  AND ($2::uuid IS NULL OR v.current_pool_id = $2::uuid)
		ORDER BY v.plate_number ASC
	`
	rows, err := tx.Query(ctx, q, tenantID, poolID)
	if err != nil {
		return nil, fmt.Errorf("list kiosk board cards: %w", err)
	}
	defer rows.Close()

	cards := make([]KioskVehicleCard, 0)
	for rows.Next() {
		var c KioskVehicleCard
		if err := rows.Scan(&c.ID, &c.PlateNumber, &c.Brand, &c.Model, &c.OwnershipType, &c.Status, &c.PoolID, &c.PoolName, &c.Destination, &c.ReturnTime); err != nil {
			return nil, err
		}
		cards = append(cards, c)
	}
	return cards, rows.Err()
}
