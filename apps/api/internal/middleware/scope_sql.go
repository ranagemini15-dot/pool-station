package middleware

import (
"fmt"
"strings"

"github.com/google/uuid"
)

func qualCol(alias, col string) string {
a := strings.TrimSpace(alias)
if a == "" {
return col
}
return a + "." + col
}

func extractFilterStrings(filter map[string]any, key string) []string {
if filter == nil {
return nil
}
raw, ok := filter[key].([]any)
if !ok {
return nil
}
out := make([]string, 0, len(raw))
for _, item := range raw {
if s, ok := item.(string); ok {
if st := strings.ToUpper(strings.TrimSpace(s)); st != "" {
out = append(out, st)
}
}
}
return out
}

func extractFilterUUIDs(filter map[string]any, key string) []uuid.UUID {
if filter == nil {
return nil
}
raw, ok := filter[key].([]any)
if !ok {
return nil
}
out := make([]uuid.UUID, 0, len(raw))
for _, item := range raw {
if s, ok := item.(string); ok {
if id, err := uuid.Parse(strings.TrimSpace(s)); err == nil && id != uuid.Nil {
out = append(out, id)
}
}
}
return out
}

// HasOwnershipAccess verifies whether meta may access records of ownershipType (OWNED/RENTED).
func HasOwnershipAccess(meta RequestMeta, ownershipType string) bool {
if HasRole(meta, "SUPER_ADMIN") || len(meta.Scopes) == 0 {
return true
}
target := strings.ToUpper(strings.TrimSpace(ownershipType))
for _, sc := range meta.Scopes {
switch strings.ToUpper(sc.ScopeType) {
case "ALL_TENANT", "DEPARTMENT":
return true
case "OWNERSHIP":
if sc.OwnershipType != nil && strings.ToUpper(strings.TrimSpace(*sc.OwnershipType)) == target {
return true
}
case "POOL":
allowed := extractFilterStrings(sc.ScopeFilter, "ownership_types")
if len(allowed) == 0 {
return true
}
for _, a := range allowed {
if a == target {
return true
}
}
}
}
return false
}

// HasDepartmentAccess verifies whether meta may access records belonging to departmentCode.
func HasDepartmentAccess(meta RequestMeta, departmentCode string) bool {
if HasRole(meta, "SUPER_ADMIN") || len(meta.Scopes) == 0 {
return true
}
target := strings.ToUpper(strings.TrimSpace(departmentCode))
for _, sc := range meta.Scopes {
switch strings.ToUpper(sc.ScopeType) {
case "ALL_TENANT", "POOL", "OWNERSHIP":
return true
case "DEPARTMENT":
if sc.DepartmentCode != nil && strings.ToUpper(strings.TrimSpace(*sc.DepartmentCode)) == target {
return true
}
}
}
return false
}

// VehicleScopeClause generates an anti-IDOR SQL predicate (without leading AND/WHERE)
// restricting flt_vehicles queries according to the actor's active 3.5D scopes or Kiosk pool binding.
func VehicleScopeClause(meta RequestMeta, vehicleAlias string, startArg int) (string, []any) {
poolCol := qualCol(vehicleAlias, "current_pool_id")
ownCol := qualCol(vehicleAlias, "ownership_type::text")

if meta.IsKiosk && meta.KioskPoolID != nil {
return fmt.Sprintf("%s = $%d", poolCol, startArg), []any{*meta.KioskPoolID}
}
if HasRole(meta, "SUPER_ADMIN") || len(meta.Scopes) == 0 {
return "", nil
}

var (
branches []string
args     []any
idx      = startArg
)
for _, sc := range meta.Scopes {
switch strings.ToUpper(sc.ScopeType) {
case "ALL_TENANT", "DEPARTMENT":
// Employees/Approvers scoped by DEPARTMENT still need visibility into shared pool vehicles.
return "", nil
case "POOL":
if sc.PoolID == nil {
continue
}
parts := []string{fmt.Sprintf("%s = $%d", poolCol, idx)}
args = append(args, *sc.PoolID)
idx++
if ots := extractFilterStrings(sc.ScopeFilter, "ownership_types"); len(ots) > 0 {
parts = append(parts, fmt.Sprintf("%s = ANY($%d::text[])", ownCol, idx))
args = append(args, ots)
idx++
}
branches = append(branches, "("+strings.Join(parts, " AND ")+")")
case "OWNERSHIP":
if sc.OwnershipType == nil || strings.TrimSpace(*sc.OwnershipType) == "" {
continue
}
parts := []string{fmt.Sprintf("%s = $%d", ownCol, idx)}
args = append(args, strings.ToUpper(strings.TrimSpace(*sc.OwnershipType)))
idx++
if pids := extractFilterUUIDs(sc.ScopeFilter, "pool_ids"); len(pids) > 0 {
parts = append(parts, fmt.Sprintf("%s = ANY($%d::uuid[])", poolCol, idx))
args = append(args, pids)
idx++
}
branches = append(branches, "("+strings.Join(parts, " AND ")+")")
}
}

if len(branches) == 0 {
return "FALSE", nil
}
return "(" + strings.Join(branches, " OR ") + ")", args
}

// BookingScopeClause generates an anti-IDOR SQL predicate (without leading AND/WHERE)
// restricting bkg_bookings queries. Always includes requester_id = current user when UserID is present.
func BookingScopeClause(meta RequestMeta, bookingAlias, vehicleAlias, requesterAlias string, startArg int) (string, []any) {
reqCol := qualCol(bookingAlias, "requester_id")
pickupCol := qualCol(bookingAlias, "pickup_pool_id")
returnCol := qualCol(bookingAlias, "return_pool_id")
vehPoolCol := qualCol(vehicleAlias, "current_pool_id")
vehOwnCol := qualCol(vehicleAlias, "ownership_type::text")
deptCol := fmt.Sprintf("UPPER(TRIM(COALESCE(%s, '')))", qualCol(requesterAlias, "department"))

if meta.IsKiosk && meta.KioskPoolID != nil {
return fmt.Sprintf("(%s = $%d OR %s = $%d OR %s = $%d)", pickupCol, startArg, returnCol, startArg, vehPoolCol, startArg), []any{*meta.KioskPoolID}
}
if HasRole(meta, "SUPER_ADMIN") {
return "", nil
}
if IsDriverOnly(meta) {
if meta.UserID == nil {
return "FALSE", nil
}
tenantCol := qualCol(bookingAlias, "tenant_id")
intDriverCol := qualCol(bookingAlias, "internal_driver_id")
return fmt.Sprintf(
"(%s = $%d OR EXISTS (SELECT 1 FROM emp_driver ed WHERE ed.tenant_id = %s AND ed.id = %s AND ed.user_id = $%d))",
reqCol, startArg, tenantCol, intDriverCol, startArg,
), []any{*meta.UserID}
}
if IsUserOnly(meta) {
if meta.UserID == nil {
return "FALSE", nil
}
return fmt.Sprintf("%s = $%d", reqCol, startArg), []any{*meta.UserID}
}
if len(meta.Scopes) == 0 {
if HasRole(meta, "USER") && !HasRole(meta, "ADMIN_GA", "APPROVER", "SECURITY") && meta.UserID != nil {
return fmt.Sprintf("%s = $%d", reqCol, startArg), []any{*meta.UserID}
}
return "", nil
}

var (
branches []string
args     []any
idx      = startArg
)
if meta.UserID != nil {
branches = append(branches, fmt.Sprintf("%s = $%d", reqCol, idx))
args = append(args, *meta.UserID)
idx++
}

for _, sc := range meta.Scopes {
switch strings.ToUpper(sc.ScopeType) {
case "ALL_TENANT":
return "", nil
case "POOL":
if sc.PoolID == nil {
continue
}
parts := []string{fmt.Sprintf("(%s = $%d OR %s = $%d OR %s = $%d)", pickupCol, idx, returnCol, idx, vehPoolCol, idx)}
args = append(args, *sc.PoolID)
idx++
if ots := extractFilterStrings(sc.ScopeFilter, "ownership_types"); len(ots) > 0 {
parts = append(parts, fmt.Sprintf("%s = ANY($%d::text[])", vehOwnCol, idx))
args = append(args, ots)
idx++
}
branches = append(branches, "("+strings.Join(parts, " AND ")+")")
case "OWNERSHIP":
if sc.OwnershipType == nil || strings.TrimSpace(*sc.OwnershipType) == "" {
continue
}
parts := []string{fmt.Sprintf("%s = $%d", vehOwnCol, idx)}
args = append(args, strings.ToUpper(strings.TrimSpace(*sc.OwnershipType)))
idx++
if pids := extractFilterUUIDs(sc.ScopeFilter, "pool_ids"); len(pids) > 0 {
parts = append(parts, fmt.Sprintf("(%s = ANY($%d::uuid[]) OR %s = ANY($%d::uuid[]))", pickupCol, idx, vehPoolCol, idx))
args = append(args, pids)
idx++
}
branches = append(branches, "("+strings.Join(parts, " AND ")+")")
case "DEPARTMENT":
if sc.DepartmentCode == nil || strings.TrimSpace(*sc.DepartmentCode) == "" {
continue
}
branches = append(branches, fmt.Sprintf("%s = $%d", deptCol, idx))
args = append(args, strings.ToUpper(strings.TrimSpace(*sc.DepartmentCode)))
idx++
}
}

if len(branches) == 0 {
return "FALSE", nil
}
return "(" + strings.Join(branches, " OR ") + ")", args
}
