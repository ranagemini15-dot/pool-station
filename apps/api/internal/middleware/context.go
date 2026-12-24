package middleware

import (
"context"
"net"
"net/http"
"regexp"
"strings"
"time"

"github.com/google/uuid"

"pool-station/api/internal/pkg"
)

type contextKey string

const requestMetaKey contextKey = "request_meta"

var roleCodePattern = regexp.MustCompile(`^[A-Z0-9_]{2,40}$`)

// UserScope represents a single RBAC 3.5D record set row from sys_user_scopes.
type UserScope struct {
ID                uuid.UUID      `json:"id"`
RoleCode          string         `json:"role_code"`
RoleID            *uuid.UUID     `json:"role_id,omitempty"`
ScopeType         string         `json:"scope_type"`
PoolID            *uuid.UUID     `json:"pool_id,omitempty"`
DepartmentCode    *string        `json:"department_code,omitempty"`
OwnershipType     *string        `json:"ownership_type,omitempty"`
Permissions       []string       `json:"permissions_json"`
ScopeFilter       map[string]any `json:"scope_filter_json,omitempty"`
DeniedPermissions []string       `json:"denied_permissions_json,omitempty"`
ValidFrom         *time.Time     `json:"valid_from,omitempty"`
ValidUntil        *time.Time     `json:"valid_until,omitempty"`
}

// DelegationGrant represents a single active 1-hop Plt/Acting approval delegation.
type DelegationGrant struct {
DelegatorUserID uuid.UUID      `json:"delegator_user_id"`
AllowedActions  []string       `json:"allowed_actions"`
ScopeFilter     map[string]any `json:"scope_filter_json,omitempty"`
}

// RequestMeta holds tenant, actor, RBAC 3.5D, kiosk, and client metadata extracted from HTTP headers/JWT.
type RequestMeta struct {
TenantID          uuid.UUID
UserID            *uuid.UUID
UserRole          string
Roles             []string
Permissions       []string
DeniedPermissions []string
Scopes            []UserScope
DelegatedFor      []uuid.UUID
DelegationGrants  []DelegationGrant
PermVersion       int
TokenPermVersion  *int
IsKiosk           bool
KioskPoolID       *uuid.UUID
AllowedScopes     []string
SessionID         *uuid.UUID
Platform          string
IPAddress         string
UserAgent         string
DeviceID          string
}

// WithRequestMeta attaches RequestMeta to ctx.
func WithRequestMeta(ctx context.Context, meta RequestMeta) context.Context {
return context.WithValue(ctx, requestMetaKey, meta)
}

// GetRequestMeta retrieves RequestMeta from ctx.
func GetRequestMeta(ctx context.Context) (RequestMeta, bool) {
meta, ok := ctx.Value(requestMetaKey).(RequestMeta)
return meta, ok
}

// TenantContext validates tenant and metadata headers in development header mode.
func TenantContext(next http.Handler) http.Handler {
return TenantContextWithConfig("", "development")(next)
}

// TenantContextWithJWT keeps backward compatibility for callers passing only jwtSecret.
// Use TenantContextWithConfig(jwtSecret, cfg.AppEnv) to enforce JWT-only mode in staging/production.
func TenantContextWithJWT(jwtSecret string) func(http.Handler) http.Handler {
return TenantContextWithConfig(jwtSecret, "development")
}

// TenantContextWithConfig authenticates via Bearer HS256 JWT when provided.
// Header fallback (X-Tenant-ID / X-User-ID / X-User-Role) is strictly restricted to development environments.
func TenantContextWithConfig(jwtSecret, appEnv string) func(http.Handler) http.Handler {
env := strings.ToLower(strings.TrimSpace(appEnv))
allowDevHeaders := env == "development" || env == "dev" || env == "local"

return func(next http.Handler) http.Handler {
return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
var (
tenantID         uuid.UUID
userID           *uuid.UUID
sessionID        *uuid.UUID
tokenPermVersion *int
userRole         string
roles            []string
)

authHeader := strings.TrimSpace(r.Header.Get("Authorization"))
if strings.HasPrefix(strings.ToLower(authHeader), "bearer ") {
rawToken := strings.TrimSpace(authHeader[7:])
if jwtSecret == "" {
pkg.RespondError(w, http.StatusUnauthorized, "UNAUTHORIZED", "JWT belum dikonfigurasi pada server")
return
}
claims, err := pkg.VerifyHS256JWT(jwtSecret, rawToken)
if err != nil {
pkg.RespondError(w, http.StatusUnauthorized, "INVALID_TOKEN", "Token JWT tidak valid atau telah kedaluwarsa")
return
}
tidStr, _ := claims["tenant_id"].(string)
parsedTID, err := uuid.Parse(strings.TrimSpace(tidStr))
if err != nil {
pkg.RespondError(w, http.StatusUnauthorized, "INVALID_TOKEN", "Claim tenant_id pada JWT tidak valid")
return
}
tenantID = parsedTID

if subStr, ok := claims["sub"].(string); ok && strings.TrimSpace(subStr) != "" {
if parsedUID, err := uuid.Parse(strings.TrimSpace(subStr)); err == nil {
userID = &parsedUID
}
}
if sidStr, ok := claims["sid"].(string); ok && strings.TrimSpace(sidStr) != "" {
if parsedSID, err := uuid.Parse(strings.TrimSpace(sidStr)); err == nil {
sessionID = &parsedSID
}
}
if rStr, ok := claims["role"].(string); ok {
userRole = strings.ToUpper(strings.TrimSpace(rStr))
}
if rawRoles, ok := claims["roles"].([]any); ok {
for _, item := range rawRoles {
if rs, ok := item.(string); ok && strings.TrimSpace(rs) != "" {
roles = append(roles, strings.ToUpper(strings.TrimSpace(rs)))
}
}
}
if rawPV, ok := claims["pv"]; ok {
switch v := rawPV.(type) {
case float64:
pv := int(v)
tokenPermVersion = &pv
case int:
pv := v
tokenPermVersion = &pv
}
}
} else {
if !allowDevHeaders {
pkg.RespondError(w, http.StatusUnauthorized, "UNAUTHORIZED", "Header Authorization Bearer JWT wajib diisi pada environment ini")
return
}

rawTenantID := strings.TrimSpace(r.Header.Get("X-Tenant-ID"))
if rawTenantID == "" {
pkg.RespondError(w, http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
return
}
parsedTID, err := uuid.Parse(rawTenantID)
if err != nil {
pkg.RespondError(w, http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID harus berupa UUID yang valid")
return
}
tenantID = parsedTID

if rawUserID := strings.TrimSpace(r.Header.Get("X-User-ID")); rawUserID != "" {
parsed, err := uuid.Parse(rawUserID)
if err != nil {
pkg.RespondError(w, http.StatusBadRequest, "INVALID_USER_ID", "Header X-User-ID harus berupa UUID yang valid")
return
}
userID = &parsed
}

userRole = strings.ToUpper(strings.TrimSpace(r.Header.Get("X-User-Role")))
if userRole != "" {
if !isValidRole(userRole) {
pkg.RespondError(w, http.StatusBadRequest, "INVALID_USER_ROLE", "Header X-User-Role harus berformat huruf kapital/angka/underscore (2-40 karakter)")
return
}
roles = append(roles, userRole)
}
}

platform := strings.ToUpper(strings.TrimSpace(r.Header.Get("X-Platform")))
if platform == "" {
platform = "API"
}
switch platform {
case "WEB", "MOBILE", "API":
default:
pkg.RespondError(w, http.StatusBadRequest, "INVALID_PLATFORM", "Header X-Platform harus salah satu dari WEB, MOBILE, atau API")
return
}

meta := RequestMeta{
TenantID:         tenantID,
UserID:           userID,
UserRole:         userRole,
Roles:            roles,
TokenPermVersion: tokenPermVersion,
SessionID:        sessionID,
Platform:         platform,
IPAddress:        extractClientIP(r),
UserAgent:        r.UserAgent(),
DeviceID:         strings.TrimSpace(r.Header.Get("X-Device-ID")),
}

next.ServeHTTP(w, r.WithContext(WithRequestMeta(r.Context(), meta)))
})
}
}

func isValidRole(role string) bool {
return roleCodePattern.MatchString(strings.ToUpper(strings.TrimSpace(role)))
}

func extractClientIP(r *http.Request) string {
candidates := []string{}
if xff := r.Header.Get("X-Forwarded-For"); xff != "" {
first := strings.TrimSpace(strings.Split(xff, ",")[0])
if first != "" {
candidates = append(candidates, first)
}
}
if xrip := strings.TrimSpace(r.Header.Get("X-Real-IP")); xrip != "" {
candidates = append(candidates, xrip)
}
if r.RemoteAddr != "" {
candidates = append(candidates, r.RemoteAddr)
}

for _, c := range candidates {
host := c
if h, _, err := net.SplitHostPort(c); err == nil {
host = h
}
host = strings.Trim(host, "[]")
if ip := net.ParseIP(host); ip != nil {
return ip.String()
}
}

return ""
}
