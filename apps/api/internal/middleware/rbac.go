package middleware

import (
"encoding/json"
"errors"
"net/http"
"strings"

"github.com/google/uuid"
"github.com/jackc/pgx/v5"
"github.com/jackc/pgx/v5/pgxpool"

"pool-station/api/internal/pkg"
)

// LoadRBAC3D hydrates account status + perm_version (sys_user_accounts), active multi-roles
// and record-set scopes (sys_user_scopes), canonical role permissions (sys_roles + sys_role_permissions),
// explicit denies (denied_permissions_json), and 1-hop active approval delegations (sys_approval_delegations).
func LoadRBAC3D(pool *pgxpool.Pool) func(http.Handler) http.Handler {
return func(next http.Handler) http.Handler {
return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
meta, ok := GetRequestMeta(r.Context())
if !ok || meta.TenantID == uuid.Nil || meta.UserID == nil {
next.ServeHTTP(w, r)
return
}

err := pkg.WithTenantTx(r.Context(), pool, meta.TenantID, func(tx pgx.Tx) error {
// 1. Validate login account status & perm_version from sys_user_accounts.
var (
accessStatus string
permVersion  int
)
accErr := tx.QueryRow(
r.Context(),
`SELECT access_status, perm_version FROM sys_user_accounts WHERE tenant_id = $1 AND user_id = $2`,
meta.TenantID, *meta.UserID,
).Scan(&accessStatus, &permVersion)
if accErr == nil {
meta.PermVersion = permVersion
switch strings.ToUpper(strings.TrimSpace(accessStatus)) {
case "ACTIVE":
case "LOCKED":
return pkg.NewAppError(http.StatusForbidden, "ACCOUNT_LOCKED", "Akun sedang terkunci sementara")
case "SUSPENDED":
return pkg.NewAppError(http.StatusForbidden, "ACCOUNT_SUSPENDED", "Akses akun telah dinonaktifkan")
default:
return pkg.NewAppError(http.StatusForbidden, "USER_NOT_ACTIVE", "Akun belum aktif untuk mengakses sistem")
}
if meta.TokenPermVersion != nil && *meta.TokenPermVersion != permVersion {
return pkg.NewAppError(http.StatusUnauthorized, "TOKEN_STALE", "Hak akses telah berubah; silakan perbarui sesi login")
}
} else if !errors.Is(accErr, pgx.ErrNoRows) {
return accErr
}

// 2. Load active 3.5D scopes respecting temporal validity window.
const scopeQuery = `
SELECT id, role_code, role_id, scope_type, pool_id, department_code, ownership_type,
       permissions_json, scope_filter_json, denied_permissions_json, valid_from, valid_until
FROM sys_user_scopes
WHERE tenant_id = $1
  AND user_id = $2
  AND is_active = TRUE
  AND (valid_from IS NULL OR valid_from <= NOW())
  AND (valid_until IS NULL OR valid_until > NOW())
`
rows, err := tx.Query(r.Context(), scopeQuery, meta.TenantID, *meta.UserID)
if err != nil {
return err
}
defer rows.Close()

roleSet := make(map[string]struct{})
roleIDSet := make(map[uuid.UUID]struct{})
extraPermSet := make(map[string]struct{})
denyPermSet := make(map[string]struct{})

for _, role := range meta.Roles {
if rc := strings.ToUpper(strings.TrimSpace(role)); rc != "" {
roleSet[rc] = struct{}{}
}
}
if meta.UserRole != "" {
roleSet[strings.ToUpper(strings.TrimSpace(meta.UserRole))] = struct{}{}
}

for rows.Next() {
var (
sc        UserScope
rawPerms  []byte
rawFilter []byte
rawDenied []byte
)
if err := rows.Scan(
&sc.ID, &sc.RoleCode, &sc.RoleID, &sc.ScopeType, &sc.PoolID,
&sc.DepartmentCode, &sc.OwnershipType,
&rawPerms, &rawFilter, &rawDenied, &sc.ValidFrom, &sc.ValidUntil,
); err != nil {
return err
}
if len(rawPerms) > 0 {
_ = json.Unmarshal(rawPerms, &sc.Permissions)
}
if len(rawFilter) > 0 {
_ = json.Unmarshal(rawFilter, &sc.ScopeFilter)
}
if len(rawDenied) > 0 {
_ = json.Unmarshal(rawDenied, &sc.DeniedPermissions)
}
meta.Scopes = append(meta.Scopes, sc)

if rc := strings.ToUpper(strings.TrimSpace(sc.RoleCode)); rc != "" {
roleSet[rc] = struct{}{}
}
if sc.RoleID != nil && *sc.RoleID != uuid.Nil {
roleIDSet[*sc.RoleID] = struct{}{}
}
for _, p := range sc.Permissions {
if pl := strings.ToLower(strings.TrimSpace(p)); pl != "" {
extraPermSet[pl] = struct{}{}
}
}
for _, d := range sc.DeniedPermissions {
if dl := strings.ToLower(strings.TrimSpace(d)); dl != "" {
denyPermSet[dl] = struct{}{}
}
}
}
if err := rows.Err(); err != nil {
return err
}

// Fallback to primary role in emp_user if neither header/JWT nor active scopes exist yet.
if len(roleSet) == 0 {
var empRole string
err := tx.QueryRow(r.Context(), `SELECT role::text FROM emp_user WHERE tenant_id = $1 AND id = $2`, meta.TenantID, *meta.UserID).Scan(&empRole)
if err == nil && empRole != "" {
rc := strings.ToUpper(strings.TrimSpace(empRole))
roleSet[rc] = struct{}{}
if meta.UserRole == "" {
meta.UserRole = rc
}
}
}

roleCodes := make([]string, 0, len(roleSet))
for k := range roleSet {
roleCodes = append(roleCodes, k)
}
roleIDs := make([]uuid.UUID, 0, len(roleIDSet))
for id := range roleIDSet {
roleIDs = append(roleIDs, id)
}
meta.Roles = roleCodes
if meta.UserRole == "" && len(meta.Roles) > 0 {
meta.UserRole = meta.Roles[0]
}

// 3. Resolve canonical permissions: (rolePerms U extraPerms) \ denyPerms.
permSet := make(map[string]struct{}, len(extraPermSet))
for p := range extraPermSet {
permSet[p] = struct{}{}
}
if len(roleIDs) > 0 || len(roleCodes) > 0 {
const rolePermQuery = `
SELECT DISTINCT rp.permission_code
FROM sys_role_permissions rp
JOIN sys_roles r
  ON r.tenant_id = rp.tenant_id
 AND r.id = rp.role_id
WHERE rp.tenant_id = $1
  AND r.is_active = TRUE
  AND (r.id = ANY($2::uuid[]) OR UPPER(r.code) = ANY($3::text[]))
`
pRows, err := tx.Query(r.Context(), rolePermQuery, meta.TenantID, roleIDs, roleCodes)
if err != nil {
return err
}
defer pRows.Close()

for pRows.Next() {
var code string
if err := pRows.Scan(&code); err != nil {
return err
}
if cl := strings.ToLower(strings.TrimSpace(code)); cl != "" {
permSet[cl] = struct{}{}
}
}
if err := pRows.Err(); err != nil {
return err
}
}

// Explicit Deny > Allow (except SUPER_ADMIN bypass handled inside HasPermission).
if !HasRole(meta, "SUPER_ADMIN") {
for d := range denyPermSet {
delete(permSet, d)
}
}

meta.Permissions = make([]string, 0, len(permSet))
for p := range permSet {
meta.Permissions = append(meta.Permissions, p)
}
meta.DeniedPermissions = make([]string, 0, len(denyPermSet))
for d := range denyPermSet {
meta.DeniedPermissions = append(meta.DeniedPermissions, d)
}

// 4. Load active 1-hop approval delegations (half-open range [valid_from, valid_until)).
const delQuery = `
SELECT delegator_user_id, allowed_actions, scope_filter_json
FROM sys_approval_delegations
WHERE tenant_id = $1
  AND delegate_user_id = $2
  AND is_active = TRUE
  AND NOW() >= valid_from
  AND NOW() < valid_until
`
dRows, err := tx.Query(r.Context(), delQuery, meta.TenantID, *meta.UserID)
if err != nil {
return err
}
defer dRows.Close()

delegatorSeen := make(map[uuid.UUID]struct{})
for dRows.Next() {
var (
grant     DelegationGrant
rawFilter []byte
)
if err := dRows.Scan(&grant.DelegatorUserID, &grant.AllowedActions, &rawFilter); err != nil {
return err
}
if len(rawFilter) > 0 {
_ = json.Unmarshal(rawFilter, &grant.ScopeFilter)
}
meta.DelegationGrants = append(meta.DelegationGrants, grant)
if _, exists := delegatorSeen[grant.DelegatorUserID]; !exists {
delegatorSeen[grant.DelegatorUserID] = struct{}{}
meta.DelegatedFor = append(meta.DelegatedFor, grant.DelegatorUserID)
}
}
return dRows.Err()
})
if err != nil {
pkg.HandleError(w, err)
return
}

next.ServeHTTP(w, r.WithContext(WithRequestMeta(r.Context(), meta)))
})
}
}

// KioskAuth authenticates strictly bound, read-only Kiosk requests via X-Tenant-ID + X-Kiosk-Token.
func KioskAuth(pool *pgxpool.Pool) func(http.Handler) http.Handler {
return func(next http.Handler) http.Handler {
return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
rawTenantID := strings.TrimSpace(r.Header.Get("X-Tenant-ID"))
if rawTenantID == "" {
pkg.RespondError(w, http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
return
}
tenantID, err := uuid.Parse(rawTenantID)
if err != nil {
pkg.RespondError(w, http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID harus berupa UUID yang valid")
return
}

rawToken := strings.TrimSpace(r.Header.Get("X-Kiosk-Token"))
if rawToken == "" {
pkg.RespondError(w, http.StatusUnauthorized, "KIOSK_TOKEN_REQUIRED", "Header X-Kiosk-Token wajib diisi")
return
}
tokenHash := pkg.HashTokenSHA256(rawToken)

var (
sessionID     uuid.UUID
poolID        *uuid.UUID
rawAllowed    []byte
allowedScopes []string
)
err = pkg.WithTenantTx(r.Context(), pool, tenantID, func(tx pgx.Tx) error {
const q = `
SELECT id, pool_id, allowed_scopes
FROM sys_user_sessions
WHERE tenant_id = $1
  AND token_hash = $2
  AND session_type = 'KIOSK_DEVICE'
  AND user_id IS NULL
  AND pool_id IS NOT NULL
  AND revoked_at IS NULL
  AND expires_at > NOW()
`
if err := tx.QueryRow(r.Context(), q, tenantID, tokenHash).Scan(&sessionID, &poolID, &rawAllowed); err != nil {
if errors.Is(err, pgx.ErrNoRows) {
return pkg.NewAppError(http.StatusUnauthorized, "INVALID_KIOSK_TOKEN", "Kiosk Device Token tidak valid, dicabut, atau telah kedaluwarsa")
}
return err
}
if len(rawAllowed) > 0 {
_ = json.Unmarshal(rawAllowed, &allowedScopes)
}
_, _ = tx.Exec(r.Context(), `UPDATE sys_user_sessions SET last_used_at = NOW() WHERE tenant_id = $1 AND id = $2`, tenantID, sessionID)
return nil
})
if err != nil {
pkg.HandleError(w, err)
return
}

if len(allowedScopes) == 0 {
allowedScopes = []string{"board:kiosk"}
}
perms := make([]string, 0, len(allowedScopes))
for _, sc := range allowedScopes {
if sl := strings.ToLower(strings.TrimSpace(sc)); sl != "" {
perms = append(perms, sl)
}
}

meta := RequestMeta{
TenantID:      tenantID,
UserRole:      "SECURITY",
Roles:         []string{"SECURITY"},
Permissions:   perms,
AllowedScopes: allowedScopes,
IsKiosk:       true,
KioskPoolID:   poolID,
SessionID:     &sessionID,
Platform:      "WEB",
IPAddress:     extractClientIP(r),
UserAgent:     r.UserAgent(),
}
next.ServeHTTP(w, r.WithContext(WithRequestMeta(r.Context(), meta)))
})
}
}

// HasRole returns true if RequestMeta contains any of the allowed roles.
func HasRole(meta RequestMeta, allowed ...string) bool {
if len(allowed) == 0 {
return true
}
allowSet := make(map[string]struct{}, len(allowed))
for _, a := range allowed {
allowSet[strings.ToUpper(strings.TrimSpace(a))] = struct{}{}
}
if meta.UserRole != "" {
if _, ok := allowSet[strings.ToUpper(meta.UserRole)]; ok {
return true
}
}
for _, r := range meta.Roles {
if _, ok := allowSet[strings.ToUpper(r)]; ok {
return true
}
}
return false
}

// IsDriverOnly returns true when the actor holds DRIVER without cross-driver operational roles.
func IsDriverOnly(meta RequestMeta) bool {
return HasRole(meta, "DRIVER") && !HasRole(meta, "SUPER_ADMIN", "ADMIN_GA", "APPROVER", "SECURITY")
}

// IsUserOnly returns true when the actor holds only the basic employee requester role (USER).
func IsUserOnly(meta RequestMeta) bool {
return HasRole(meta, "USER") && !HasRole(meta, "SUPER_ADMIN", "ADMIN_GA", "APPROVER", "SECURITY", "DRIVER")
}

// HasPermission returns true if user is SUPER_ADMIN, or holds the permission (or "*")
// without an explicit deny in DeniedPermissions.
func HasPermission(meta RequestMeta, permission string) bool {
if HasRole(meta, "SUPER_ADMIN") {
return true
}
target := strings.ToLower(strings.TrimSpace(permission))
for _, d := range meta.DeniedPermissions {
if strings.ToLower(strings.TrimSpace(d)) == target {
return false
}
}
for _, p := range meta.Permissions {
pl := strings.ToLower(strings.TrimSpace(p))
if pl == "*" || pl == target {
return true
}
}
return false
}

// HasAnyPermission returns true if the actor holds at least one of the specified permissions.
func HasAnyPermission(meta RequestMeta, permissions ...string) bool {
for _, p := range permissions {
if HasPermission(meta, p) {
return true
}
}
return false
}

// HasPoolAccess checks whether the actor's 3.5D record set grants access to poolID.
// For Kiosk sessions, access is strictly bound to KioskPoolID.
func HasPoolAccess(meta RequestMeta, poolID uuid.UUID) bool {
if meta.IsKiosk && meta.KioskPoolID != nil {
return *meta.KioskPoolID == poolID
}
if HasRole(meta, "SUPER_ADMIN") || len(meta.Scopes) == 0 {
return true
}
for _, sc := range meta.Scopes {
switch strings.ToUpper(sc.ScopeType) {
case "ALL_TENANT":
return true
case "POOL":
if sc.PoolID != nil && *sc.PoolID == poolID {
return true
}
case "OWNERSHIP":
// Composable ownership scope optionally narrowed by scope_filter_json.pool_ids.
ids := extractFilterUUIDs(sc.ScopeFilter, "pool_ids")
if len(ids) == 0 {
return true
}
for _, id := range ids {
if id == poolID {
return true
}
}
}
}
return false
}

// CanApproveFor returns true if the actor is targetApproverID or holds an active Plt delegation for them.
func CanApproveFor(meta RequestMeta, targetApproverID uuid.UUID) bool {
if meta.UserID != nil && *meta.UserID == targetApproverID {
return true
}
for _, d := range meta.DelegatedFor {
if d == targetApproverID {
return true
}
}
return false
}

// CanApproveForAction enforces action-scoped 1-hop delegation (e.g. "booking:approve", "booking:reject").
// Delegates never inherit sensitive actions such as "booking:override" unless explicitly listed.
func CanApproveForAction(meta RequestMeta, targetApproverID uuid.UUID, action string) bool {
if meta.UserID != nil && *meta.UserID == targetApproverID {
return true
}
targetAction := strings.ToLower(strings.TrimSpace(action))
for _, grant := range meta.DelegationGrants {
if grant.DelegatorUserID != targetApproverID {
continue
}
for _, a := range grant.AllowedActions {
if strings.ToLower(strings.TrimSpace(a)) == targetAction {
return true
}
}
}
return false
}

// RequireRoles rejects requests where the actor does not possess at least one of the listed roles.
func RequireRoles(allowed ...string) func(http.Handler) http.Handler {
return func(next http.Handler) http.Handler {
return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
meta, ok := GetRequestMeta(r.Context())
if !ok || meta.TenantID == uuid.Nil {
pkg.RespondError(w, http.StatusUnauthorized, "UNAUTHORIZED", "Konteks tenant tidak ditemukan")
return
}
if meta.UserID == nil && !meta.IsKiosk {
pkg.RespondError(w, http.StatusUnauthorized, "UNAUTHORIZED", "Header Authorization atau X-User-ID wajib diisi")
return
}
if !HasRole(meta, allowed...) {
pkg.RespondError(w, http.StatusForbidden, "FORBIDDEN", "Akses ditolak: role Anda tidak memiliki izin untuk aksi ini")
return
}
next.ServeHTTP(w, r)
})
}
}

// RequirePermission checks RBAC 3.5D canonical permission grants (with Explicit Deny > Allow).
func RequirePermission(permission string) func(http.Handler) http.Handler {
return func(next http.Handler) http.Handler {
return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
meta, ok := GetRequestMeta(r.Context())
if !ok || (meta.UserID == nil && !meta.IsKiosk) {
pkg.RespondError(w, http.StatusUnauthorized, "UNAUTHORIZED", "Autentikasi diperlukan")
return
}
if !HasPermission(meta, permission) {
pkg.RespondError(w, http.StatusForbidden, "FORBIDDEN", "Akses ditolak: permission "+permission+" diperlukan")
return
}
next.ServeHTTP(w, r)
})
}
}

// RequireAnyPermission passes if the actor holds at least one of the given permissions.
func RequireAnyPermission(permissions ...string) func(http.Handler) http.Handler {
return func(next http.Handler) http.Handler {
return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
meta, ok := GetRequestMeta(r.Context())
if !ok || (meta.UserID == nil && !meta.IsKiosk) {
pkg.RespondError(w, http.StatusUnauthorized, "UNAUTHORIZED", "Autentikasi diperlukan")
return
}
if !HasAnyPermission(meta, permissions...) {
pkg.RespondError(w, http.StatusForbidden, "FORBIDDEN", "Akses ditolak: izin tidak mencukupi")
return
}
next.ServeHTTP(w, r)
})
}
}
