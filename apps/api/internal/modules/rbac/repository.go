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

// Repository handles PostgreSQL operations for emp_user auth, sys_user_accounts,
// sys_permissions, sys_roles, sys_role_permissions, sys_user_scopes,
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

func (r *Repository) GetUserByIdentifier(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, identifier string) (*AuthUser, error) {
	const q = `
SELECT id, tenant_id, employee_id, full_name, email, department, cost_center_code, job_title, role::text, status::text
FROM emp_user
WHERE tenant_id = $1 AND (LOWER(email) = LOWER($2) OR LOWER(employee_id) = LOWER($2))
LIMIT 1
`
	var u AuthUser
	err := tx.QueryRow(ctx, q, tenantID, strings.TrimSpace(identifier)).Scan(
		&u.ID, &u.TenantID, &u.EmployeeID, &u.FullName, &u.Email,
		&u.Department, &u.CostCenterCode, &u.JobTitle, &u.Role, &u.Status,
	)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, fmt.Errorf("get user by identifier: %w", err)
	}
	return &u, nil
}

func (r *Repository) GetUserByEmail(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, email string) (*AuthUser, error) {
	return r.GetUserByIdentifier(ctx, tx, tenantID, email)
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

// ============================================================================
// sys_user_accounts (perm_version & access_status)
// ============================================================================

func (r *Repository) EnsureUserAccount(ctx context.Context, tx pgx.Tx, tenantID, userID uuid.UUID, userStatus string) (*UserAccount, error) {
	accessStatus := "ACTIVE"
	if strings.ToUpper(strings.TrimSpace(userStatus)) != "ACTIVE" {
		accessStatus = "SUSPENDED"
	}
	const q = `
INSERT INTO sys_user_accounts (tenant_id, user_id, auth_provider, access_status, perm_version, activated_at)
VALUES ($1, $2, 'LOCAL', $3::text, 1, CASE WHEN $3::text = 'ACTIVE' THEN NOW() ELSE NULL END)
ON CONFLICT (tenant_id, user_id) DO UPDATE
SET updated_at = sys_user_accounts.updated_at
RETURNING id, tenant_id, user_id, auth_provider, access_status, perm_version, mfa_enabled, password_hash, failed_login_count, locked_until, last_login_at
`
	var a UserAccount
	if err := tx.QueryRow(ctx, q, tenantID, userID, accessStatus).Scan(
		&a.ID, &a.TenantID, &a.UserID, &a.AuthProvider, &a.AccessStatus, &a.PermVersion, &a.MFAEnabled, &a.PasswordHash, &a.FailedLoginCount, &a.LockedUntil, &a.LastLoginAt,
	); err != nil {
		return nil, fmt.Errorf("ensure user account: %w", err)
	}
	return &a, nil
}

func (r *Repository) SetUserPasswordHash(ctx context.Context, tx pgx.Tx, tenantID, userID uuid.UUID, passwordHash string) error {
	_, err := tx.Exec(ctx, `
INSERT INTO sys_user_accounts (tenant_id, user_id, auth_provider, access_status, perm_version, password_hash, activated_at)
VALUES ($1, $2, 'LOCAL', 'ACTIVE', 2, $3, NOW())
ON CONFLICT (tenant_id, user_id) DO UPDATE
SET password_hash = EXCLUDED.password_hash,
    perm_version  = sys_user_accounts.perm_version + 1,
    updated_at    = NOW()
`, tenantID, userID, passwordHash)
	return err
}

func (r *Repository) TouchLastLogin(ctx context.Context, tx pgx.Tx, tenantID, userID uuid.UUID) error {
	_, err := tx.Exec(ctx, `
UPDATE sys_user_accounts
SET last_login_at = NOW(), failed_login_count = 0, locked_until = NULL, updated_at = NOW()
WHERE tenant_id = $1 AND user_id = $2
`, tenantID, userID)
	return err
}

func (r *Repository) RecordFailedLogin(ctx context.Context, tx pgx.Tx, tenantID, userID uuid.UUID) (int, error) {
	var count int
	err := tx.QueryRow(ctx, `
UPDATE sys_user_accounts
SET failed_login_count = failed_login_count + 1,
    locked_until = CASE
        WHEN failed_login_count + 1 >= 5 THEN NOW() + INTERVAL '15 minutes'
        ELSE locked_until
    END,
    updated_at = NOW()
WHERE tenant_id = $1 AND user_id = $2
RETURNING failed_login_count
`, tenantID, userID).Scan(&count)
	return count, err
}

func (r *Repository) BumpPermVersion(ctx context.Context, tx pgx.Tx, tenantID, userID uuid.UUID) error {
	_, err := tx.Exec(ctx, `
INSERT INTO sys_user_accounts (tenant_id, user_id, auth_provider, access_status, perm_version, activated_at)
VALUES ($1, $2, 'LOCAL', 'ACTIVE', 2, NOW())
ON CONFLICT (tenant_id, user_id) DO UPDATE
SET perm_version = sys_user_accounts.perm_version + 1,
    updated_at   = NOW()
`, tenantID, userID)
	return err
}

func (r *Repository) BumpPermVersionByRole(ctx context.Context, tx pgx.Tx, tenantID, roleID uuid.UUID, roleCode string) error {
	_, err := tx.Exec(ctx, `
UPDATE sys_user_accounts a
SET perm_version = a.perm_version + 1,
    updated_at   = NOW()
WHERE a.tenant_id = $1
  AND EXISTS (
      SELECT 1 FROM sys_user_scopes s
      WHERE s.tenant_id = a.tenant_id
        AND s.user_id = a.user_id
        AND s.is_active = TRUE
        AND (s.role_id = $2 OR UPPER(s.role_code) = UPPER($3))
  )
`, tenantID, roleID, roleCode)
	return err
}

// ============================================================================
// sys_permissions & sys_roles & sys_role_permissions
// ============================================================================

func (r *Repository) ListPermissions(ctx context.Context, tx pgx.Tx, module string) ([]PermissionItem, error) {
	q := `
SELECT code, module, label, description, is_sensitive, created_at
FROM sys_permissions
WHERE ($1 = '' OR LOWER(module) = LOWER($1))
ORDER BY module ASC, code ASC
`
	rows, err := tx.Query(ctx, q, strings.TrimSpace(module))
	if err != nil {
		return nil, fmt.Errorf("list permissions: %w", err)
	}
	defer rows.Close()

	out := make([]PermissionItem, 0)
	for rows.Next() {
		var p PermissionItem
		if err := rows.Scan(&p.Code, &p.Module, &p.Label, &p.Description, &p.IsSensitive, &p.CreatedAt); err != nil {
			return nil, err
		}
		out = append(out, p)
	}
	return out, rows.Err()
}

func (r *Repository) ListRoles(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID) ([]Role, error) {
	const q = `
SELECT id, tenant_id, code, name, description, is_system, is_active, created_at, updated_at
FROM sys_roles
WHERE tenant_id = $1
ORDER BY is_system DESC, code ASC
`
	rows, err := tx.Query(ctx, q, tenantID)
	if err != nil {
		return nil, fmt.Errorf("list roles: %w", err)
	}
	defer rows.Close()

	roles := make([]Role, 0)
	idxByID := make(map[uuid.UUID]int)
	for rows.Next() {
		var role Role
		if err := rows.Scan(
			&role.ID, &role.TenantID, &role.Code, &role.Name, &role.Description,
			&role.IsSystem, &role.IsActive, &role.CreatedAt, &role.UpdatedAt,
		); err != nil {
			return nil, err
		}
		role.Permissions = []string{}
		idxByID[role.ID] = len(roles)
		roles = append(roles, role)
	}
	if err := rows.Err(); err != nil {
		return nil, err
	}
	if len(roles) == 0 {
		return roles, nil
	}

	pRows, err := tx.Query(ctx, `
SELECT role_id, permission_code
FROM sys_role_permissions
WHERE tenant_id = $1
ORDER BY permission_code ASC
`, tenantID)
	if err != nil {
		return nil, fmt.Errorf("list role permissions: %w", err)
	}
	defer pRows.Close()

	for pRows.Next() {
		var (
			rid  uuid.UUID
			code string
		)
		if err := pRows.Scan(&rid, &code); err != nil {
			return nil, err
		}
		if idx, ok := idxByID[rid]; ok {
			roles[idx].Permissions = append(roles[idx].Permissions, code)
		}
	}
	if err := pRows.Err(); err != nil {
		return nil, err
	}

	// Count active users bound to each role (either via role_id or uppercase role_code).
	cRows, err := tx.Query(ctx, `
SELECT r.id, COUNT(DISTINCT s.user_id)::int
FROM sys_roles r
LEFT JOIN sys_user_scopes s
  ON s.tenant_id = r.tenant_id
 AND s.is_active = TRUE
 AND (s.role_id = r.id OR UPPER(s.role_code) = UPPER(r.code))
WHERE r.tenant_id = $1
GROUP BY r.id
`, tenantID)
	if err != nil {
		return nil, fmt.Errorf("count role users: %w", err)
	}
	defer cRows.Close()
	for cRows.Next() {
		var (
			rid   uuid.UUID
			count int
		)
		if err := cRows.Scan(&rid, &count); err != nil {
			return nil, err
		}
		if idx, ok := idxByID[rid]; ok {
			roles[idx].UserCount = count
		}
	}
	return roles, cRows.Err()
}

func (r *Repository) GetRoleByID(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID, forUpdate bool) (*Role, error) {
	lock := ""
	if forUpdate {
		lock = " FOR UPDATE"
	}
	q := fmt.Sprintf(`
SELECT id, tenant_id, code, name, description, is_system, is_active, created_at, updated_at
FROM sys_roles
WHERE tenant_id = $1 AND id = $2%s
`, lock)
	var role Role
	if err := tx.QueryRow(ctx, q, tenantID, id).Scan(
		&role.ID, &role.TenantID, &role.Code, &role.Name, &role.Description,
		&role.IsSystem, &role.IsActive, &role.CreatedAt, &role.UpdatedAt,
	); err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, err
	}
	perms, err := r.GetRolePermissionCodes(ctx, tx, tenantID, role.ID)
	if err != nil {
		return nil, err
	}
	role.Permissions = perms
	return &role, nil
}

func (r *Repository) GetRoleByCode(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, code string) (*Role, error) {
	const q = `
SELECT id, tenant_id, code, name, description, is_system, is_active, created_at, updated_at
FROM sys_roles
WHERE tenant_id = $1 AND UPPER(code) = UPPER($2)
`
	var role Role
	if err := tx.QueryRow(ctx, q, tenantID, strings.TrimSpace(code)).Scan(
		&role.ID, &role.TenantID, &role.Code, &role.Name, &role.Description,
		&role.IsSystem, &role.IsActive, &role.CreatedAt, &role.UpdatedAt,
	); err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, err
	}
	role.Permissions = []string{}
	return &role, nil
}

func (r *Repository) GetRolePermissionCodes(ctx context.Context, tx pgx.Tx, tenantID, roleID uuid.UUID) ([]string, error) {
	rows, err := tx.Query(ctx, `
SELECT permission_code FROM sys_role_permissions
WHERE tenant_id = $1 AND role_id = $2
ORDER BY permission_code ASC
`, tenantID, roleID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	out := make([]string, 0)
	for rows.Next() {
		var code string
		if err := rows.Scan(&code); err != nil {
			return nil, err
		}
		out = append(out, code)
	}
	return out, rows.Err()
}

func (r *Repository) CreateRole(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, req CreateRoleRequest) (*Role, error) {
	const q = `
INSERT INTO sys_roles (tenant_id, code, name, description, is_system, is_active)
VALUES ($1, $2, $3, $4, FALSE, TRUE)
RETURNING id, tenant_id, code, name, description, is_system, is_active, created_at, updated_at
`
	var role Role
	if err := tx.QueryRow(ctx, q, tenantID, req.Code, req.Name, req.Description).Scan(
		&role.ID, &role.TenantID, &role.Code, &role.Name, &role.Description,
		&role.IsSystem, &role.IsActive, &role.CreatedAt, &role.UpdatedAt,
	); err != nil {
		return nil, err
	}
	role.Permissions = []string{}
	return &role, nil
}

func (r *Repository) UpdateRole(ctx context.Context, tx pgx.Tx, role Role) (*Role, error) {
	const q = `
UPDATE sys_roles
SET name = $3, description = $4, is_active = $5, updated_at = NOW()
WHERE tenant_id = $1 AND id = $2
RETURNING id, tenant_id, code, name, description, is_system, is_active, created_at, updated_at
`
	var updated Role
	if err := tx.QueryRow(ctx, q, role.TenantID, role.ID, role.Name, role.Description, role.IsActive).Scan(
		&updated.ID, &updated.TenantID, &updated.Code, &updated.Name, &updated.Description,
		&updated.IsSystem, &updated.IsActive, &updated.CreatedAt, &updated.UpdatedAt,
	); err != nil {
		return nil, err
	}
	updated.Permissions = role.Permissions
	return &updated, nil
}

func (r *Repository) CountActiveUsersForRole(ctx context.Context, tx pgx.Tx, tenantID, roleID uuid.UUID, roleCode string) (int, error) {
	var count int
	err := tx.QueryRow(ctx, `
SELECT COUNT(DISTINCT user_id)::int
FROM sys_user_scopes
WHERE tenant_id = $1
  AND is_active = TRUE
  AND (role_id = $2 OR UPPER(role_code) = UPPER($3))
`, tenantID, roleID, roleCode).Scan(&count)
	return count, err
}

func (r *Repository) DeleteRole(ctx context.Context, tx pgx.Tx, tenantID, roleID uuid.UUID) error {
	if _, err := tx.Exec(ctx, `DELETE FROM sys_role_permissions WHERE tenant_id = $1 AND role_id = $2`, tenantID, roleID); err != nil {
		return err
	}
	_, err := tx.Exec(ctx, `DELETE FROM sys_roles WHERE tenant_id = $1 AND id = $2 AND is_system = FALSE`, tenantID, roleID)
	return err
}

func (r *Repository) ReplaceRolePermissions(ctx context.Context, tx pgx.Tx, tenantID, roleID uuid.UUID, perms []string) error {
	if _, err := tx.Exec(ctx, `DELETE FROM sys_role_permissions WHERE tenant_id = $1 AND role_id = $2`, tenantID, roleID); err != nil {
		return err
	}
	for _, code := range perms {
		cl := strings.ToLower(strings.TrimSpace(code))
		if cl == "" {
			continue
		}
		if _, err := tx.Exec(ctx, `
INSERT INTO sys_role_permissions (tenant_id, role_id, permission_code)
VALUES ($1, $2, $3)
ON CONFLICT (tenant_id, role_id, permission_code) DO NOTHING
`, tenantID, roleID, cl); err != nil {
			return err
		}
	}
	return nil
}

func (r *Repository) ResolvePermissionsForRoles(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, roleIDs []uuid.UUID, roleCodes []string) ([]string, error) {
	if len(roleIDs) == 0 && len(roleCodes) == 0 {
		return []string{}, nil
	}
	const q = `
SELECT DISTINCT rp.permission_code
FROM sys_role_permissions rp
JOIN sys_roles r
  ON r.tenant_id = rp.tenant_id
 AND r.id = rp.role_id
WHERE rp.tenant_id = $1
  AND r.is_active = TRUE
  AND (r.id = ANY($2::uuid[]) OR UPPER(r.code) = ANY($3::text[]))
ORDER BY rp.permission_code ASC
`
	rows, err := tx.Query(ctx, q, tenantID, roleIDs, roleCodes)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	out := make([]string, 0)
	for rows.Next() {
		var code string
		if err := rows.Scan(&code); err != nil {
			return nil, err
		}
		out = append(out, code)
	}
	return out, rows.Err()
}

// ============================================================================
// sys_user_scopes (RBAC 3.5D)
// ============================================================================

const scopeSelectCols = `
s.id, s.tenant_id, s.user_id, s.role_code, s.role_id, s.scope_type, s.pool_id,
s.department_code, s.ownership_type, s.permissions_json, s.scope_filter_json,
s.denied_permissions_json, s.valid_from, s.valid_until, s.is_active,
COALESCE(NULLIF(TRIM(a.password_hash), '') IS NOT NULL, FALSE) AS has_password,
s.created_at, s.updated_at
`

const scopeReturningCols = `
id, tenant_id, user_id, role_code, role_id, scope_type, pool_id,
department_code, ownership_type, permissions_json, scope_filter_json,
denied_permissions_json, valid_from, valid_until, is_active,
COALESCE((SELECT NULLIF(TRIM(a.password_hash), '') IS NOT NULL FROM sys_user_accounts a WHERE a.tenant_id = sys_user_scopes.tenant_id AND a.user_id = sys_user_scopes.user_id), FALSE) AS has_password,
created_at, updated_at
`

// EnsureDriverProfile idempotently creates or re-enables an emp_driver row without overwriting sim_type or home_pool_id.
func (r *Repository) EnsureDriverProfile(ctx context.Context, tx pgx.Tx, tenantID, userID uuid.UUID) error {
	_, err := tx.Exec(ctx, `
INSERT INTO emp_driver (tenant_id, user_id, is_available)
VALUES ($1, $2, TRUE)
ON CONFLICT (tenant_id, user_id) DO UPDATE
SET is_available = TRUE
`, tenantID, userID)
	return err
}

// SetDriverUnavailable marks an existing emp_driver profile unavailable when the user no longer holds an active DRIVER scope.
func (r *Repository) SetDriverUnavailable(ctx context.Context, tx pgx.Tx, tenantID, userID uuid.UUID) error {
	_, err := tx.Exec(ctx, `
UPDATE emp_driver
SET is_available = FALSE
WHERE tenant_id = $1 AND user_id = $2
`, tenantID, userID)
	return err
}

// UpdateUserPrimaryRole synchronizes emp_user.role with the highest-precedence active built-in scope role.
func (r *Repository) UpdateUserPrimaryRole(ctx context.Context, tx pgx.Tx, tenantID, userID uuid.UUID, roleCode string) error {
	_, err := tx.Exec(ctx, `
UPDATE emp_user
SET role = $3::user_role, updated_at = NOW()
WHERE tenant_id = $1 AND id = $2
`, tenantID, userID, strings.ToUpper(strings.TrimSpace(roleCode)))
	return err
}

func scanScope(row pgx.Row) (*UserScope, error) {
	var (
		s         UserScope
		rawPerms  []byte
		rawFilter []byte
		rawDenied []byte
	)
	if err := row.Scan(
		&s.ID, &s.TenantID, &s.UserID, &s.RoleCode, &s.RoleID, &s.ScopeType, &s.PoolID,
		&s.DepartmentCode, &s.OwnershipType, &rawPerms, &rawFilter, &rawDenied,
		&s.ValidFrom, &s.ValidUntil, &s.IsActive, &s.HasPassword, &s.CreatedAt, &s.UpdatedAt,
	); err != nil {
		return nil, err
	}
	s.PermissionsJSON = []string{}
	if len(rawPerms) > 0 {
		_ = json.Unmarshal(rawPerms, &s.PermissionsJSON)
	}
	s.ScopeFilterJSON = map[string]any{}
	if len(rawFilter) > 0 {
		_ = json.Unmarshal(rawFilter, &s.ScopeFilterJSON)
	}
	s.DeniedPermissionsJSON = []string{}
	if len(rawDenied) > 0 {
		_ = json.Unmarshal(rawDenied, &s.DeniedPermissionsJSON)
	}
	return &s, nil
}

func (r *Repository) ListScopes(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, f UserScopeFilter) ([]UserScope, error) {
	conds := []string{"s.tenant_id = $1"}
	args := []any{tenantID}
	idx := 2
	if f.UserID != nil {
		conds = append(conds, fmt.Sprintf("s.user_id = $%d", idx))
		args = append(args, *f.UserID)
		idx++
	}
	if f.RoleCode != "" {
		conds = append(conds, fmt.Sprintf("s.role_code = $%d", idx))
		args = append(args, f.RoleCode)
		idx++
	}
	if f.ScopeType != "" {
		conds = append(conds, fmt.Sprintf("s.scope_type = $%d", idx))
		args = append(args, f.ScopeType)
		idx++
	}
	if f.IsActive != nil {
		conds = append(conds, fmt.Sprintf("s.is_active = $%d", idx))
		args = append(args, *f.IsActive)
	}

	q := fmt.Sprintf(`
SELECT %s
FROM sys_user_scopes s
LEFT JOIN sys_user_accounts a ON a.tenant_id = s.tenant_id AND a.user_id = s.user_id
WHERE %s
ORDER BY s.created_at DESC
`, scopeSelectCols, strings.Join(conds, " AND "))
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
		lock = " FOR UPDATE OF s"
	}
	q := fmt.Sprintf(`
SELECT %s
FROM sys_user_scopes s
LEFT JOIN sys_user_accounts a ON a.tenant_id = s.tenant_id AND a.user_id = s.user_id
WHERE s.tenant_id = $1 AND s.id = $2%s
`, scopeSelectCols, lock)
	sc, err := scanScope(tx.QueryRow(ctx, q, tenantID, id))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, fmt.Errorf("get user scope: %w", err)
	}
	return sc, nil
}

func (r *Repository) CreateScope(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, roleID *uuid.UUID, req CreateUserScopeRequest, isActive bool) (*UserScope, error) {
	perms := req.PermissionsJSON
	if perms == nil {
		perms = []string{}
	}
	filter := req.ScopeFilterJSON
	if filter == nil {
		filter = map[string]any{}
	}
	denied := req.DeniedPermissionsJSON
	if denied == nil {
		denied = []string{}
	}
	permsJSON, _ := json.Marshal(perms)
	filterJSON, _ := json.Marshal(filter)
	deniedJSON, _ := json.Marshal(denied)

	q := fmt.Sprintf(`
INSERT INTO sys_user_scopes (
tenant_id, user_id, role_code, role_id, scope_type, pool_id,
department_code, ownership_type, permissions_json, scope_filter_json,
denied_permissions_json, valid_from, valid_until, is_active
) VALUES (
$1, $2, $3, $4, $5, $6,
$7, $8, $9::jsonb, $10::jsonb,
$11::jsonb, $12, $13, $14
)
RETURNING %s
`, scopeReturningCols)
	return scanScope(tx.QueryRow(
		ctx, q, tenantID, req.UserID, req.RoleCode, roleID, req.ScopeType, req.PoolID,
		req.DepartmentCode, req.OwnershipType, permsJSON, filterJSON, deniedJSON,
		req.ValidFrom, req.ValidUntil, isActive,
	))
}

func (r *Repository) UpdateScope(ctx context.Context, tx pgx.Tx, s UserScope) (*UserScope, error) {
	perms := s.PermissionsJSON
	if perms == nil {
		perms = []string{}
	}
	filter := s.ScopeFilterJSON
	if filter == nil {
		filter = map[string]any{}
	}
	denied := s.DeniedPermissionsJSON
	if denied == nil {
		denied = []string{}
	}
	permsJSON, _ := json.Marshal(perms)
	filterJSON, _ := json.Marshal(filter)
	deniedJSON, _ := json.Marshal(denied)

	q := fmt.Sprintf(`
UPDATE sys_user_scopes
SET role_code = $3, role_id = $4, scope_type = $5, pool_id = $6,
    department_code = $7, ownership_type = $8,
    permissions_json = $9::jsonb, scope_filter_json = $10::jsonb,
    denied_permissions_json = $11::jsonb,
    valid_from = $12, valid_until = $13, is_active = $14, updated_at = NOW()
WHERE tenant_id = $1 AND id = $2
RETURNING %s
`, scopeReturningCols)
	return scanScope(tx.QueryRow(
		ctx, q, s.TenantID, s.ID, s.RoleCode, s.RoleID, s.ScopeType, s.PoolID,
		s.DepartmentCode, s.OwnershipType, permsJSON, filterJSON, deniedJSON,
		s.ValidFrom, s.ValidUntil, s.IsActive,
	))
}

func (r *Repository) DeleteScope(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID) error {
	_, err := tx.Exec(ctx, `DELETE FROM sys_user_scopes WHERE tenant_id = $1 AND id = $2`, tenantID, id)
	return err
}

// ============================================================================
// sys_approval_delegations (Anti-Overlap & Action-Scoped)
// ============================================================================

const delSelectCols = `
id, tenant_id, delegator_user_id, delegate_user_id, valid_from, valid_until,
reason, allowed_actions, scope_filter_json, is_active, created_by, created_at
`

func scanDelegation(row pgx.Row) (*ApprovalDelegation, error) {
	var (
		d         ApprovalDelegation
		rawFilter []byte
	)
	if err := row.Scan(
		&d.ID, &d.TenantID, &d.DelegatorUserID, &d.DelegateUserID, &d.ValidFrom, &d.ValidUntil,
		&d.Reason, &d.AllowedActions, &rawFilter, &d.IsActive, &d.CreatedBy, &d.CreatedAt,
	); err != nil {
		return nil, err
	}
	if d.AllowedActions == nil {
		d.AllowedActions = []string{}
	}
	d.ScopeFilterJSON = map[string]any{}
	if len(rawFilter) > 0 {
		_ = json.Unmarshal(rawFilter, &d.ScopeFilterJSON)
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
	actions := req.AllowedActions
	if len(actions) == 0 {
		actions = []string{"booking:approve", "booking:reject"}
	}
	filter := req.ScopeFilterJSON
	if filter == nil {
		filter = map[string]any{}
	}
	filterJSON, _ := json.Marshal(filter)

	q := fmt.Sprintf(`
INSERT INTO sys_approval_delegations (
tenant_id, delegator_user_id, delegate_user_id, valid_from, valid_until,
reason, allowed_actions, scope_filter_json, created_by
) VALUES ($1, $2, $3, $4, $5, $6, $7::text[], $8::jsonb, $9)
RETURNING %s
`, delSelectCols)
	return scanDelegation(tx.QueryRow(
		ctx, q, tenantID, req.DelegatorUserID, req.DelegateUserID,
		req.ValidFrom, req.ValidUntil, req.Reason, actions, filterJSON, createdBy,
	))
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

// ============================================================================
// sys_user_sessions (Refresh Token Rotation Family & Kiosk Binding)
// ============================================================================

const sessionSelectCols = `
id, tenant_id, user_id, session_type, device_name, pool_id,
token_family_id, replaced_by_session_id, allowed_scopes,
HOST(ip_address), user_agent, last_used_at, expires_at, revoked_at, revoked_reason, created_at
`

func scanSession(row pgx.Row) (*UserSession, error) {
	var (
		s          UserSession
		rawAllowed []byte
	)
	if err := row.Scan(
		&s.ID, &s.TenantID, &s.UserID, &s.SessionType, &s.DeviceName, &s.PoolID,
		&s.TokenFamilyID, &s.ReplacedBySessionID, &rawAllowed,
		&s.IPAddress, &s.UserAgent, &s.LastUsedAt, &s.ExpiresAt, &s.RevokedAt, &s.RevokedReason, &s.CreatedAt,
	); err != nil {
		return nil, err
	}
	s.AllowedScopes = []string{}
	if len(rawAllowed) > 0 {
		_ = json.Unmarshal(rawAllowed, &s.AllowedScopes)
	}
	return &s, nil
}

func (r *Repository) CreateSession(
	ctx context.Context,
	tx pgx.Tx,
	tenantID uuid.UUID,
	userID *uuid.UUID,
	sessionType, deviceName string,
	poolID *uuid.UUID,
	tokenFamilyID uuid.UUID,
	allowedScopes []string,
	tokenHash, ipAddress, userAgent string,
	expiresAt time.Time,
) (*UserSession, error) {
	if tokenFamilyID == uuid.Nil {
		tokenFamilyID = uuid.New()
	}
	if allowedScopes == nil {
		allowedScopes = []string{}
	}
	allowedJSON, _ := json.Marshal(allowedScopes)

	q := fmt.Sprintf(`
INSERT INTO sys_user_sessions (
tenant_id, user_id, session_type, device_name, pool_id,
token_family_id, allowed_scopes,
token_hash, ip_address, user_agent, last_used_at, expires_at
) VALUES (
$1, $2, $3, $4, $5,
$6, $7::jsonb,
$8, NULLIF($9, '')::inet, NULLIF($10, ''), NOW(), $11
)
RETURNING %s
`, sessionSelectCols)
	return scanSession(tx.QueryRow(
		ctx, q, tenantID, userID, sessionType, deviceName, poolID,
		tokenFamilyID, allowedJSON, tokenHash, ipAddress, userAgent, expiresAt,
	))
}

func (r *Repository) GetSessionByTokenHashAny(ctx context.Context, tx pgx.Tx, tokenHash string) (*UserSession, error) {
	q := fmt.Sprintf(`
SELECT %s
FROM sys_user_sessions
WHERE token_hash = $1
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

func (r *Repository) MarkSessionReplaced(ctx context.Context, tx pgx.Tx, tenantID, oldID, newID uuid.UUID) error {
	_, err := tx.Exec(ctx, `
UPDATE sys_user_sessions
SET revoked_at = NOW(),
    revoked_reason = 'REFRESH_ROTATED',
    replaced_by_session_id = $3,
    last_used_at = NOW()
WHERE tenant_id = $1 AND id = $2
`, tenantID, oldID, newID)
	return err
}

func (r *Repository) RevokeSessionFamily(ctx context.Context, tx pgx.Tx, tenantID, familyID uuid.UUID, reason string) error {
	_, err := tx.Exec(ctx, `
UPDATE sys_user_sessions
SET revoked_at = NOW(), revoked_reason = $3
WHERE tenant_id = $1 AND token_family_id = $2 AND revoked_at IS NULL
`, tenantID, familyID, reason)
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
