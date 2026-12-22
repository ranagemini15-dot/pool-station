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

// LoadRBAC3D hydrates multi-roles, permissions, record-set scopes (sys_user_scopes),
// and active Plt/Acting approval delegations (sys_approval_delegations) onto RequestMeta.
func LoadRBAC3D(pool *pgxpool.Pool) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			meta, ok := GetRequestMeta(r.Context())
			if !ok || meta.TenantID == uuid.Nil || meta.UserID == nil {
				next.ServeHTTP(w, r)
				return
			}

			err := pkg.WithTenantTx(r.Context(), pool, meta.TenantID, func(tx pgx.Tx) error {
				// 1. Load active 3D scopes.
				const scopeQuery = `
					SELECT id, role_code, scope_type, pool_id, department_code, ownership_type, permissions_json
					FROM sys_user_scopes
					WHERE tenant_id = $1 AND user_id = $2 AND is_active = TRUE
				`
				rows, err := tx.Query(r.Context(), scopeQuery, meta.TenantID, *meta.UserID)
				if err != nil {
					return err
				}
				defer rows.Close()

				roleSet := make(map[string]struct{})
				permSet := make(map[string]struct{})
				for _, r := range meta.Roles {
					roleSet[strings.ToUpper(strings.TrimSpace(r))] = struct{}{}
				}
				if meta.UserRole != "" {
					roleSet[strings.ToUpper(strings.TrimSpace(meta.UserRole))] = struct{}{}
				}

				for rows.Next() {
					var (
						sc       UserScope
						rawPerms []byte
					)
					if err := rows.Scan(&sc.ID, &sc.RoleCode, &sc.ScopeType, &sc.PoolID, &sc.DepartmentCode, &sc.OwnershipType, &rawPerms); err != nil {
						return err
					}
					if len(rawPerms) > 0 {
						_ = json.Unmarshal(rawPerms, &sc.Permissions)
					}
					meta.Scopes = append(meta.Scopes, sc)
					roleSet[strings.ToUpper(sc.RoleCode)] = struct{}{}
					for _, p := range sc.Permissions {
						if p = strings.TrimSpace(p); p != "" {
							permSet[strings.ToLower(p)] = struct{}{}
						}
					}
				}
				if err := rows.Err(); err != nil {
					return err
				}

				// Fallback to primary role in emp_user if no header role and no scopes exist yet.
				if len(roleSet) == 0 {
					var empRole string
					err := tx.QueryRow(r.Context(), `SELECT role::text FROM emp_user WHERE tenant_id = $1 AND id = $2`, meta.TenantID, *meta.UserID).Scan(&empRole)
					if err == nil && empRole != "" {
						roleSet[strings.ToUpper(empRole)] = struct{}{}
						if meta.UserRole == "" {
							meta.UserRole = strings.ToUpper(empRole)
						}
					}
				}

				meta.Roles = make([]string, 0, len(roleSet))
				for k := range roleSet {
					meta.Roles = append(meta.Roles, k)
				}
				if meta.UserRole == "" && len(meta.Roles) > 0 {
					meta.UserRole = meta.Roles[0]
				}
				meta.Permissions = make([]string, 0, len(permSet))
				for k := range permSet {
					meta.Permissions = append(meta.Permissions, k)
				}

				// 2. Load active approval delegations where this user is the acting delegate.
				const delQuery = `
					SELECT DISTINCT delegator_user_id
					FROM sys_approval_delegations
					WHERE tenant_id = $1
					  AND delegate_user_id = $2
					  AND is_active = TRUE
					  AND NOW() BETWEEN valid_from AND valid_until
				`
				dRows, err := tx.Query(r.Context(), delQuery, meta.TenantID, *meta.UserID)
				if err != nil {
					return err
				}
				defer dRows.Close()

				for dRows.Next() {
					var delegatorID uuid.UUID
					if err := dRows.Scan(&delegatorID); err != nil {
						return err
					}
					meta.DelegatedFor = append(meta.DelegatedFor, delegatorID)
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

// KioskAuth authenticates read-only Kiosk requests via X-Tenant-ID + X-Kiosk-Token against sys_user_sessions.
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
				sessionID uuid.UUID
				poolID    *uuid.UUID
			)
			err = pkg.WithTenantTx(r.Context(), pool, tenantID, func(tx pgx.Tx) error {
				const q = `
					SELECT id, pool_id
					FROM sys_user_sessions
					WHERE tenant_id = $1
					  AND token_hash = $2
					  AND session_type = 'KIOSK_DEVICE'
					  AND revoked_at IS NULL
					  AND expires_at > NOW()
				`
				if err := tx.QueryRow(r.Context(), q, tenantID, tokenHash).Scan(&sessionID, &poolID); err != nil {
					if errors.Is(err, pgx.ErrNoRows) {
						return pkg.NewAppError(http.StatusUnauthorized, "INVALID_KIOSK_TOKEN", "Kiosk Device Token tidak valid, dicabut, atau telah kedaluwarsa")
					}
					return err
				}
				_, _ = tx.Exec(r.Context(), `UPDATE sys_user_sessions SET last_used_at = NOW() WHERE tenant_id = $1 AND id = $2`, tenantID, sessionID)
				return nil
			})
			if err != nil {
				pkg.HandleError(w, err)
				return
			}

			meta := RequestMeta{
				TenantID:    tenantID,
				UserRole:    "SECURITY",
				Roles:       []string{"SECURITY"},
				IsKiosk:     true,
				KioskPoolID: poolID,
				SessionID:   &sessionID,
				Platform:    "WEB",
				IPAddress:   extractClientIP(r),
				UserAgent:   r.UserAgent(),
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

// HasPermission returns true if user is SUPER_ADMIN or explicitly holds permission (or "*").
func HasPermission(meta RequestMeta, permission string) bool {
	if HasRole(meta, "SUPER_ADMIN") {
		return true
	}
	target := strings.ToLower(strings.TrimSpace(permission))
	for _, p := range meta.Permissions {
		pl := strings.ToLower(p)
		if pl == "*" || pl == target {
			return true
		}
	}
	return false
}

// HasPoolAccess checks whether the actor's 3D record set grants access to poolID.
// If the user has no explicit sys_user_scopes rows yet, access defaults to allowed for compatibility.
func HasPoolAccess(meta RequestMeta, poolID uuid.UUID) bool {
	if HasRole(meta, "SUPER_ADMIN") || len(meta.Scopes) == 0 {
		return true
	}
	for _, sc := range meta.Scopes {
		if sc.ScopeType == "ALL_TENANT" {
			return true
		}
		if sc.ScopeType == "POOL" && sc.PoolID != nil && *sc.PoolID == poolID {
			return true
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

// RequireRoles rejects requests where the actor does not possess at least one of the listed roles.
// If no roles are set in dev mode with X-User-ID missing, returns 401.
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

// RequirePermission checks RBAC 3D permission grants while allowing SUPER_ADMIN unconditionally.
func RequirePermission(permission string) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			meta, ok := GetRequestMeta(r.Context())
			if !ok || meta.UserID == nil {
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
