package rbac

import (
	"context"
	"errors"
	"fmt"
	"net/http"
	"regexp"
	"sort"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"

	"pool-station/api/internal/middleware"
	"pool-station/api/internal/modules/aud"
	"pool-station/api/internal/pkg"
)

const (
	accessTokenTTL     = 2 * time.Hour
	refreshTokenTTL    = 7 * 24 * time.Hour
	defaultInitialPass = "poolstation123"
)

func verifyAccountPassword(account *UserAccount, user *AuthUser, plain string) bool {
	if account.PasswordHash != nil && strings.TrimSpace(*account.PasswordHash) != "" {
		return pkg.VerifyPassword(*account.PasswordHash, plain)
	}
	// Akun HRIS baru yang belum set password: terima NIK karyawan atau password awal default.
	return plain == user.EmployeeID || plain == defaultInitialPass
}

var roleCodeRegex = regexp.MustCompile(`^[A-Z0-9_]{2,40}$`)

// Service implements Auth (with perm_version & refresh rotation family),
// Custom Roles & Canonical Permissions, RBAC 3.5D Scopes, Delegations, Sessions, and Kiosk Tokens.
type Service struct {
	pool      *pgxpool.Pool
	repo      *Repository
	jwtSecret string
}

// NewService creates a new rbac Service.
func NewService(pool *pgxpool.Pool, repo *Repository, jwtSecret string) *Service {
	return &Service{pool: pool, repo: repo, jwtSecret: jwtSecret}
}

// Login issues an HS256 JWT access token (with pv = perm_version) and a refresh session row.
func (s *Service) Login(ctx context.Context, tenantHint *uuid.UUID, ipAddr, userAgent string, req LoginRequest) (*AuthTokenResponse, error) {
	identifier := strings.TrimSpace(req.Identifier)
	if identifier == "" {
		identifier = strings.TrimSpace(req.Email)
	}
	if identifier == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "Email atau NIK wajib diisi")
	}
	if strings.TrimSpace(req.Password) == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "Password wajib diisi")
	}

	sessionType := strings.ToUpper(strings.TrimSpace(req.SessionType))
	if sessionType == "" {
		sessionType = "WEB"
	}
	switch sessionType {
	case "WEB", "MOBILE", "API_TOKEN":
	default:
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_SESSION_TYPE", "session_type harus WEB, MOBILE, atau API_TOKEN")
	}
	deviceName := strings.TrimSpace(req.DeviceName)
	if deviceName == "" {
		deviceName = sessionType + " Client"
	}

	var tenantID uuid.UUID
	if tenantHint != nil && *tenantHint != uuid.Nil {
		tenantID = *tenantHint
	} else {
		tx, err := s.pool.Begin(ctx)
		if err != nil {
			return nil, err
		}
		defer func() { _ = tx.Rollback(ctx) }()
		resolved, err := s.repo.ResolveTenantID(ctx, tx, req.TenantCode)
		if err != nil {
			return nil, err
		}
		if resolved == uuid.Nil {
			return nil, pkg.NewAppError(http.StatusUnauthorized, "TENANT_NOT_FOUND", "Tenant aktif tidak ditemukan")
		}
		tenantID = resolved
		_ = tx.Commit(ctx)
	}

	var resp *AuthTokenResponse
	err := pkg.WithTenantTx(ctx, s.pool, tenantID, func(tx pgx.Tx) error {
		user, err := s.repo.GetUserByIdentifier(ctx, tx, tenantID, identifier)
		if err != nil {
			return err
		}
		if user == nil {
			return pkg.NewAppError(http.StatusUnauthorized, "INVALID_CREDENTIALS", "Email/NIK atau password salah")
		}
		if user.Status != "ACTIVE" {
			return pkg.NewAppError(http.StatusForbidden, "USER_NOT_ACTIVE", "Akun tidak aktif dan tidak dapat login")
		}

		account, err := s.repo.EnsureUserAccount(ctx, tx, tenantID, user.ID, user.Status)
		if err != nil {
			return err
		}
		if account.AccessStatus != "ACTIVE" {
			return pkg.NewAppError(http.StatusForbidden, "ACCOUNT_"+account.AccessStatus, "Status akses akun tidak mengizinkan login")
		}
		if account.LockedUntil != nil && account.LockedUntil.After(time.Now().UTC()) {
			return pkg.NewAppError(http.StatusLocked, "ACCOUNT_LOCKED", "Akun terkunci sementara karena terlalu banyak percobaan gagal. Silakan coba lagi dalam beberapa menit.")
		}
		if !verifyAccountPassword(account, user, req.Password) {
			failedCount, _ := s.repo.RecordFailedLogin(ctx, tx, tenantID, user.ID)
			if failedCount >= 5 {
				return pkg.NewAppError(http.StatusLocked, "ACCOUNT_LOCKED", "Terlalu banyak percobaan gagal. Akun dikunci selama 15 menit.")
			}
			if account.PasswordHash == nil || strings.TrimSpace(*account.PasswordHash) == "" {
				return pkg.NewAppError(http.StatusUnauthorized, "INVALID_CREDENTIALS", "Password salah. Untuk login pertama kali gunakan NIK Anda atau password awal poolstation123.")
			}
			return pkg.NewAppError(http.StatusUnauthorized, "INVALID_CREDENTIALS", "Email/NIK atau password salah")
		}
		_ = s.repo.TouchLastLogin(ctx, tx, tenantID, user.ID)

		activeOnly := true
		scopes, err := s.repo.ListScopes(ctx, tx, tenantID, UserScopeFilter{UserID: &user.ID, IsActive: &activeOnly})
		if err != nil {
			return err
		}
		roles := collectRoles(user.Role, scopes)
		roleIDs := collectRoleIDs(scopes)
		rolePerms, err := s.repo.ResolvePermissionsForRoles(ctx, tx, tenantID, roleIDs, roles)
		if err != nil {
			return err
		}
		effPerms, _ := computeEffectivePermissions(roles, rolePerms, scopes)

		refreshToken, err := pkg.GenerateRandomToken("rt_", 32)
		if err != nil {
			return err
		}
		session, err := s.repo.CreateSession(
			ctx, tx, tenantID, &user.ID, sessionType, deviceName, nil,
			uuid.New(), []string{},
			pkg.HashTokenSHA256(refreshToken), ipAddr, userAgent,
			time.Now().UTC().Add(refreshTokenTTL),
		)
		if err != nil {
			return err
		}

		accessToken, err := s.signAccessToken(tenantID, user.ID, session.ID, user.Role, roles, account.PermVersion)
		if err != nil {
			return err
		}

		_ = aud.WriteLog(ctx, tx, aud.AuditEntry{
			TenantID:   tenantID,
			ActorType:  "USER",
			ActorID:    &user.ID,
			ActorRole:  user.Role,
			Module:     "rbac",
			Action:     "AUTH_LOGIN",
			EntityType: "sys_user_sessions",
			EntityID:   session.ID.String(),
			AfterData: map[string]any{
				"session_type": sessionType,
				"device_name":  deviceName,
				"perm_version": account.PermVersion,
			},
			IPAddress: ipAddr,
			UserAgent: userAgent,
			Platform:  sessionType,
		})

		resp = &AuthTokenResponse{
			AccessToken:  accessToken,
			RefreshToken: refreshToken,
			TokenType:    "Bearer",
			ExpiresInSec: int(accessTokenTTL.Seconds()),
			PermVersion:  account.PermVersion,
			SessionID:    session.ID,
			User:         user,
			Roles:        roles,
			Permissions:  effPerms,
			Scopes:       scopes,
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return resp, nil
}

// Refresh rotates a refresh token inside its token_family_id and revokes the entire family on reuse attack.
func (s *Service) Refresh(ctx context.Context, tenantHint *uuid.UUID, req RefreshRequest) (*AuthTokenResponse, error) {
	rawRT := strings.TrimSpace(req.RefreshToken)
	if rawRT == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "refresh_token wajib diisi")
	}
	if tenantHint == nil || *tenantHint == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi untuk refresh token")
	}

	var resp *AuthTokenResponse
	err := pkg.WithTenantTx(ctx, s.pool, *tenantHint, func(tx pgx.Tx) error {
		session, err := s.repo.GetSessionByTokenHashAny(ctx, tx, pkg.HashTokenSHA256(rawRT))
		if err != nil {
			return err
		}
		if session == nil || session.UserID == nil || session.SessionType == "KIOSK_DEVICE" {
			return pkg.NewAppError(http.StatusUnauthorized, "INVALID_REFRESH_TOKEN", "Refresh token tidak valid atau telah dicabut")
		}

		// Reuse detection: if an already-rotated/revoked token is replayed, revoke its entire family.
		if session.RevokedAt != nil {
			if session.ReplacedBySessionID != nil {
				_ = s.repo.RevokeSessionFamily(ctx, tx, session.TenantID, session.TokenFamilyID, "REFRESH_REUSE_DETECTED")
				_ = aud.WriteLog(ctx, tx, aud.AuditEntry{
					TenantID:   session.TenantID,
					ActorType:  "SYSTEM",
					ActorID:    session.UserID,
					Module:     "rbac",
					Action:     "AUTH_REFRESH_REUSE_DETECTED",
					EntityType: "sys_user_sessions",
					EntityID:   session.ID.String(),
					Reason:     "Token keluarga dicabut karena indikasi pemakaian ulang refresh token",
				})
			}
			return pkg.NewAppError(http.StatusUnauthorized, "INVALID_REFRESH_TOKEN", "Refresh token telah dicabut; silakan login ulang")
		}
		if !session.ExpiresAt.After(time.Now().UTC()) {
			return pkg.NewAppError(http.StatusUnauthorized, "REFRESH_TOKEN_EXPIRED", "Refresh token telah kedaluwarsa")
		}

		user, err := s.repo.GetUserByID(ctx, tx, session.TenantID, *session.UserID)
		if err != nil {
			return err
		}
		if user == nil || user.Status != "ACTIVE" {
			return pkg.NewAppError(http.StatusUnauthorized, "USER_NOT_ACTIVE", "Akun pengguna tidak aktif")
		}

		account, err := s.repo.EnsureUserAccount(ctx, tx, session.TenantID, user.ID, user.Status)
		if err != nil {
			return err
		}
		if account.AccessStatus != "ACTIVE" {
			return pkg.NewAppError(http.StatusForbidden, "ACCOUNT_"+account.AccessStatus, "Status akses akun tidak aktif")
		}

		activeOnly := true
		scopes, err := s.repo.ListScopes(ctx, tx, session.TenantID, UserScopeFilter{UserID: &user.ID, IsActive: &activeOnly})
		if err != nil {
			return err
		}
		roles := collectRoles(user.Role, scopes)
		roleIDs := collectRoleIDs(scopes)
		rolePerms, err := s.repo.ResolvePermissionsForRoles(ctx, tx, session.TenantID, roleIDs, roles)
		if err != nil {
			return err
		}
		effPerms, _ := computeEffectivePermissions(roles, rolePerms, scopes)

		newRT, err := pkg.GenerateRandomToken("rt_", 32)
		if err != nil {
			return err
		}
		ipAddr := ""
		if session.IPAddress != nil {
			ipAddr = *session.IPAddress
		}
		ua := ""
		if session.UserAgent != nil {
			ua = *session.UserAgent
		}
		nextSess, err := s.repo.CreateSession(
			ctx, tx, session.TenantID, &user.ID, session.SessionType, session.DeviceName, session.PoolID,
			session.TokenFamilyID, session.AllowedScopes,
			pkg.HashTokenSHA256(newRT), ipAddr, ua,
			time.Now().UTC().Add(refreshTokenTTL),
		)
		if err != nil {
			return err
		}
		if err := s.repo.MarkSessionReplaced(ctx, tx, session.TenantID, session.ID, nextSess.ID); err != nil {
			return err
		}

		accessToken, err := s.signAccessToken(session.TenantID, user.ID, nextSess.ID, user.Role, roles, account.PermVersion)
		if err != nil {
			return err
		}

		resp = &AuthTokenResponse{
			AccessToken:  accessToken,
			RefreshToken: newRT,
			TokenType:    "Bearer",
			ExpiresInSec: int(accessTokenTTL.Seconds()),
			PermVersion:  account.PermVersion,
			SessionID:    nextSess.ID,
			User:         user,
			Roles:        roles,
			Permissions:  effPerms,
			Scopes:       scopes,
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return resp, nil
}

// Logout revokes the active session stored on RequestMeta.
func (s *Service) Logout(ctx context.Context) error {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.SessionID == nil {
		return nil
	}
	return pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		after, err := s.repo.RevokeSession(ctx, tx, meta.TenantID, *meta.SessionID, "User logout")
		if err != nil {
			return err
		}
		return aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "rbac", "AUTH_LOGOUT", "sys_user_sessions", meta.SessionID.String(), nil, after, "User logout"))
	})
}

// ChangePassword lets the authenticated user update their own password.
func (s *Service) ChangePassword(ctx context.Context, req ChangePasswordRequest) error {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil || meta.UserID == nil {
		return pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Autentikasi diperlukan")
	}
	if len(strings.TrimSpace(req.NewPassword)) < 8 {
		return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "Password baru minimal 8 karakter")
	}

	return pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		user, err := s.repo.GetUserByID(ctx, tx, meta.TenantID, *meta.UserID)
		if err != nil {
			return err
		}
		if user == nil {
			return pkg.NewAppError(http.StatusNotFound, "USER_NOT_FOUND", "Pengguna tidak ditemukan")
		}
		account, err := s.repo.EnsureUserAccount(ctx, tx, meta.TenantID, user.ID, user.Status)
		if err != nil {
			return err
		}
		if !verifyAccountPassword(account, user, req.CurrentPassword) {
			return pkg.NewAppError(http.StatusUnauthorized, "INVALID_CREDENTIALS", "Password saat ini salah")
		}

		hashed, err := pkg.HashPassword(req.NewPassword)
		if err != nil {
			return err
		}
		if err := s.repo.SetUserPasswordHash(ctx, tx, meta.TenantID, user.ID, hashed); err != nil {
			return err
		}
		return aud.WriteLog(ctx, tx, aud.NewEntryFromContext(
			ctx, "rbac", "AUTH_PASSWORD_CHANGED", "sys_user_accounts", user.ID.String(),
			nil, map[string]any{"password": "[REDACTED]"}, "Pengguna mengganti password sendiri",
		))
	})
}

// AdminSetUserPassword allows SUPER_ADMIN / ADMIN_GA (users:manage) to set or reset an employee's password.
func (s *Service) AdminSetUserPassword(ctx context.Context, targetUserID uuid.UUID, req AdminSetPasswordRequest) error {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if len(strings.TrimSpace(req.NewPassword)) < 8 {
		return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "Password baru minimal 8 karakter")
	}

	return pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		user, err := s.repo.GetUserByID(ctx, tx, meta.TenantID, targetUserID)
		if err != nil {
			return err
		}
		if user == nil {
			return pkg.NewAppError(http.StatusNotFound, "USER_NOT_FOUND", "Karyawan tidak ditemukan pada tenant ini")
		}
		hashed, err := pkg.HashPassword(req.NewPassword)
		if err != nil {
			return err
		}
		if err := s.repo.SetUserPasswordHash(ctx, tx, meta.TenantID, targetUserID, hashed); err != nil {
			return err
		}
		return aud.WriteLog(ctx, tx, aud.NewEntryFromContext(
			ctx, "rbac", "USER_PASSWORD_RESET", "sys_user_accounts", targetUserID.String(),
			nil, map[string]any{"password": "[REDACTED]", "employee_id": user.EmployeeID}, "Admin mengatur ulang password pengguna",
		))
	})
}

// Me returns the active user's profile, roles, resolved permissions, denied permissions, perm_version, scopes, delegations, and menus.
func (s *Service) Me(ctx context.Context) (*MeResponse, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header Authorization atau X-User-ID wajib diisi")
	}

	var resp *MeResponse
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		user, err := s.repo.GetUserByID(ctx, tx, meta.TenantID, *meta.UserID)
		if err != nil {
			return err
		}
		if user == nil {
			return pkg.NewAppError(http.StatusNotFound, "USER_NOT_FOUND", "User tidak ditemukan")
		}

		activeOnly := true
		scopes, err := s.repo.ListScopes(ctx, tx, meta.TenantID, UserScopeFilter{UserID: &user.ID, IsActive: &activeOnly})
		if err != nil {
			return err
		}
		dels, err := s.repo.ListDelegations(ctx, tx, meta.TenantID, DelegationFilter{DelegateUserID: &user.ID, ActiveOnly: true})
		if err != nil {
			return err
		}
		roles := collectRoles(user.Role, scopes)
		roleIDs := collectRoleIDs(scopes)
		rolePerms, err := s.repo.ResolvePermissionsForRoles(ctx, tx, meta.TenantID, roleIDs, roles)
		if err != nil {
			return err
		}
		effPerms, deniedPerms := computeEffectivePermissions(roles, rolePerms, scopes)

		permVersion := meta.PermVersion
		if permVersion == 0 {
			permVersion = 1
		}

		resp = &MeResponse{
			User:              user,
			Roles:             roles,
			Permissions:       effPerms,
			DeniedPermissions: deniedPerms,
			PermVersion:       permVersion,
			Scopes:            scopes,
			Delegations:       dels,
			Menus:             deriveMenusForPermissions(roles, effPerms),
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return resp, nil
}

// ============================================================================
// Permissions & Roles (System + Custom Roles)
// ============================================================================

func (s *Service) ListPermissions(ctx context.Context, module string) ([]PermissionItem, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var out []PermissionItem
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, err := s.repo.ListPermissions(ctx, tx, module)
		if err != nil {
			return err
		}
		out = rows
		return nil
	})
	return out, err
}

func (s *Service) ListRoles(ctx context.Context) ([]Role, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var out []Role
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, err := s.repo.ListRoles(ctx, tx, meta.TenantID)
		if err != nil {
			return err
		}
		out = rows
		return nil
	})
	return out, err
}

func (s *Service) CreateRole(ctx context.Context, req CreateRoleRequest) (*Role, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	req.Code = strings.ToUpper(strings.TrimSpace(req.Code))
	req.Name = strings.TrimSpace(req.Name)
	if !roleCodeRegex.MatchString(req.Code) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_ROLE_CODE", "Kode role harus huruf kapital/angka/underscore (2-40 karakter)")
	}
	if req.Name == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "Nama role wajib diisi")
	}

	var created *Role
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		role, err := s.repo.CreateRole(ctx, tx, meta.TenantID, req)
		if err != nil {
			return mapPgConstraintError(err)
		}
		if len(req.Permissions) > 0 {
			if err := s.repo.ReplaceRolePermissions(ctx, tx, meta.TenantID, role.ID, req.Permissions); err != nil {
				return mapPgConstraintError(err)
			}
			perms, err := s.repo.GetRolePermissionCodes(ctx, tx, meta.TenantID, role.ID)
			if err != nil {
				return err
			}
			role.Permissions = perms
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "rbac", "ROLE_CREATED", "sys_roles", role.ID.String(), nil, role, "")); err != nil {
			return err
		}
		created = role
		return nil
	})
	return created, err
}

func (s *Service) UpdateRole(ctx context.Context, id uuid.UUID, req UpdateRoleRequest) (*Role, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}

	var updated *Role
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetRoleByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "ROLE_NOT_FOUND", "Role tidak ditemukan")
		}
		next := *before
		if req.Name != nil {
			name := strings.TrimSpace(*req.Name)
			if name == "" {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "Nama role tidak boleh kosong")
			}
			next.Name = name
		}
		if req.Description != nil {
			next.Description = req.Description
		}
		if req.IsActive != nil {
			if before.IsSystem && !*req.IsActive {
				return pkg.NewAppError(http.StatusBadRequest, "SYSTEM_ROLE_LOCKED", "System role inti tidak dapat dinonaktifkan")
			}
			next.IsActive = *req.IsActive
		}
		after, err := s.repo.UpdateRole(ctx, tx, next)
		if err != nil {
			return err
		}
		if req.IsActive != nil && *req.IsActive != before.IsActive {
			_ = s.repo.BumpPermVersionByRole(ctx, tx, meta.TenantID, after.ID, after.Code)
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "rbac", "ROLE_UPDATED", "sys_roles", id.String(), before, after, "")); err != nil {
			return err
		}
		updated = after
		return nil
	})
	return updated, err
}

func (s *Service) ReplaceRolePermissions(ctx context.Context, id uuid.UUID, req UpdateRolePermissionsRequest) (*Role, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}

	var updated *Role
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetRoleByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "ROLE_NOT_FOUND", "Role tidak ditemukan")
		}
		if err := s.repo.ReplaceRolePermissions(ctx, tx, meta.TenantID, id, req.Permissions); err != nil {
			return mapPgConstraintError(err)
		}
		perms, err := s.repo.GetRolePermissionCodes(ctx, tx, meta.TenantID, id)
		if err != nil {
			return err
		}
		after := *before
		after.Permissions = perms
		_ = s.repo.BumpPermVersionByRole(ctx, tx, meta.TenantID, id, before.Code)
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "rbac", "ROLE_PERMISSIONS_UPDATED", "sys_role_permissions", id.String(), before, after, "")); err != nil {
			return err
		}
		updated = &after
		return nil
	})
	return updated, err
}

func (s *Service) DeleteRole(ctx context.Context, id uuid.UUID) error {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	return pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetRoleByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "ROLE_NOT_FOUND", "Role tidak ditemukan")
		}
		if before.IsSystem {
			return pkg.NewAppError(http.StatusBadRequest, "SYSTEM_ROLE_LOCKED", "System role inti tidak dapat dihapus")
		}
		activeCount, err := s.repo.CountActiveUsersForRole(ctx, tx, meta.TenantID, before.ID, before.Code)
		if err != nil {
			return err
		}
		if activeCount > 0 {
			return pkg.NewAppError(http.StatusConflict, "ROLE_IN_USE", fmt.Sprintf("Role masih dipakai oleh %d pengguna; pindahkan atau hapus akses pengguna terlebih dahulu", activeCount))
		}
		if err := s.repo.DeleteRole(ctx, tx, meta.TenantID, id); err != nil {
			return err
		}
		return aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "rbac", "ROLE_DELETED", "sys_roles", id.String(), before, nil, ""))
	})
}

// ============================================================================
// Scopes CRUD (RBAC 3.5D)
// ============================================================================

func (s *Service) ListScopes(ctx context.Context, f UserScopeFilter) ([]UserScope, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var out []UserScope
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, err := s.repo.ListScopes(ctx, tx, meta.TenantID, f)
		if err != nil {
			return err
		}
		out = rows
		return nil
	})
	return out, err
}

func (s *Service) CreateScope(ctx context.Context, req CreateUserScopeRequest) (*UserScope, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if req.UserID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "user_id wajib diisi")
	}
	req.RoleCode = strings.ToUpper(strings.TrimSpace(req.RoleCode))
	req.ScopeType = strings.ToUpper(strings.TrimSpace(req.ScopeType))
	if req.OwnershipType != nil {
		ot := strings.ToUpper(strings.TrimSpace(*req.OwnershipType))
		req.OwnershipType = &ot
	}
	if err := validateScopeInput(req.RoleCode, req.ScopeType, req.PoolID, req.DepartmentCode, req.OwnershipType, req.ValidFrom, req.ValidUntil); err != nil {
		return nil, err
	}
	isActive := true
	if req.IsActive != nil {
		isActive = *req.IsActive
	}

	if req.Password != nil && strings.TrimSpace(*req.Password) != "" && len(strings.TrimSpace(*req.Password)) < 8 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "Password awal minimal 8 karakter")
	}

	var created *UserScope
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		var roleID *uuid.UUID
		if role, err := s.repo.GetRoleByCode(ctx, tx, meta.TenantID, req.RoleCode); err != nil {
			return err
		} else if role != nil {
			rid := role.ID
			roleID = &rid
		}
		if req.Password != nil && strings.TrimSpace(*req.Password) != "" {
			hashed, err := pkg.HashPassword(strings.TrimSpace(*req.Password))
			if err != nil {
				return err
			}
			if err := s.repo.SetUserPasswordHash(ctx, tx, meta.TenantID, req.UserID, hashed); err != nil {
				return err
			}
			_ = aud.WriteLog(ctx, tx, aud.NewEntryFromContext(
				ctx, "rbac", "USER_PASSWORD_SET", "sys_user_accounts", req.UserID.String(),
				nil, map[string]any{"password": "[REDACTED]"}, "Set password awal saat tambah akses & role",
			))
		}
		sc, err := s.repo.CreateScope(ctx, tx, meta.TenantID, roleID, req, isActive)
		if err != nil {
			return mapPgConstraintError(err)
		}
		if err := s.syncUserPrimaryRoleAndDriverProfile(ctx, tx, meta.TenantID, req.UserID); err != nil {
			return err
		}
		_ = s.repo.BumpPermVersion(ctx, tx, meta.TenantID, req.UserID)
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "rbac", "USER_SCOPE_CREATED", "sys_user_scopes", sc.ID.String(), nil, sc, "")); err != nil {
			return err
		}
		created = sc
		return nil
	})
	return created, err
}

func (s *Service) UpdateScope(ctx context.Context, id uuid.UUID, req UpdateUserScopeRequest) (*UserScope, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}

	var updated *UserScope
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetScopeByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "SCOPE_NOT_FOUND", "Data scope pengguna tidak ditemukan")
		}
		next := *before
		if req.RoleCode != nil {
			next.RoleCode = strings.ToUpper(strings.TrimSpace(*req.RoleCode))
			if role, err := s.repo.GetRoleByCode(ctx, tx, meta.TenantID, next.RoleCode); err != nil {
				return err
			} else if role != nil {
				rid := role.ID
				next.RoleID = &rid
			} else {
				next.RoleID = nil
			}
		}
		if req.ScopeType != nil {
			next.ScopeType = strings.ToUpper(strings.TrimSpace(*req.ScopeType))
		}
		if req.PoolID != nil {
			next.PoolID = req.PoolID
		}
		if req.DepartmentCode != nil {
			next.DepartmentCode = req.DepartmentCode
		}
		if req.OwnershipType != nil {
			ot := strings.ToUpper(strings.TrimSpace(*req.OwnershipType))
			next.OwnershipType = &ot
		}
		if req.PermissionsJSON != nil {
			next.PermissionsJSON = req.PermissionsJSON
		}
		if req.ScopeFilterJSON != nil {
			next.ScopeFilterJSON = req.ScopeFilterJSON
		}
		if req.DeniedPermissionsJSON != nil {
			next.DeniedPermissionsJSON = req.DeniedPermissionsJSON
		}
		if req.ClearValidity {
			next.ValidFrom = nil
			next.ValidUntil = nil
		} else {
			if req.ValidFrom != nil {
				next.ValidFrom = req.ValidFrom
			}
			if req.ValidUntil != nil {
				next.ValidUntil = req.ValidUntil
			}
		}
		// Bersihkan field scope yang tidak relevan dengan scope_type terbaru.
		switch next.ScopeType {
		case "ALL_TENANT":
			next.PoolID = nil
			next.DepartmentCode = nil
			next.OwnershipType = nil
		case "POOL":
			next.DepartmentCode = nil
			next.OwnershipType = nil
		case "DEPARTMENT":
			next.PoolID = nil
			next.OwnershipType = nil
		case "OWNERSHIP":
			next.PoolID = nil
			next.DepartmentCode = nil
		}
		if req.IsActive != nil {
			next.IsActive = *req.IsActive
		}
		if err := validateScopeInput(next.RoleCode, next.ScopeType, next.PoolID, next.DepartmentCode, next.OwnershipType, next.ValidFrom, next.ValidUntil); err != nil {
			return err
		}
		if req.Password != nil && strings.TrimSpace(*req.Password) != "" {
			plain := strings.TrimSpace(*req.Password)
			if len(plain) < 8 {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "Password baru minimal 8 karakter")
			}
			hashed, err := pkg.HashPassword(plain)
			if err != nil {
				return err
			}
			if err := s.repo.SetUserPasswordHash(ctx, tx, meta.TenantID, next.UserID, hashed); err != nil {
				return err
			}
			_ = aud.WriteLog(ctx, tx, aud.NewEntryFromContext(
				ctx, "rbac", "USER_PASSWORD_RESET", "sys_user_accounts", next.UserID.String(),
				nil, map[string]any{"password": "[REDACTED]"}, "Update password saat ubah akses & role",
			))
		}

		after, err := s.repo.UpdateScope(ctx, tx, next)
		if err != nil {
			return mapPgConstraintError(err)
		}
		if err := s.syncUserPrimaryRoleAndDriverProfile(ctx, tx, meta.TenantID, after.UserID); err != nil {
			return err
		}
		_ = s.repo.BumpPermVersion(ctx, tx, meta.TenantID, after.UserID)
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "rbac", "USER_SCOPE_UPDATED", "sys_user_scopes", id.String(), before, after, "")); err != nil {
			return err
		}
		updated = after
		return nil
	})
	return updated, err
}

func (s *Service) DeleteScope(ctx context.Context, id uuid.UUID) error {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	return pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetScopeByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "SCOPE_NOT_FOUND", "Data scope pengguna tidak ditemukan")
		}
		if err := s.repo.DeleteScope(ctx, tx, meta.TenantID, id); err != nil {
			return err
		}
		if err := s.syncUserPrimaryRoleAndDriverProfile(ctx, tx, meta.TenantID, before.UserID); err != nil {
			return err
		}
		_ = s.repo.BumpPermVersion(ctx, tx, meta.TenantID, before.UserID)
		return aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "rbac", "USER_SCOPE_DELETED", "sys_user_scopes", id.String(), before, nil, ""))
	})
}

// ============================================================================
// Delegations (Anti-Overlap & Action-Scoped 1-Hop)
// ============================================================================

func (s *Service) ListDelegations(ctx context.Context, f DelegationFilter) ([]ApprovalDelegation, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var out []ApprovalDelegation
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, err := s.repo.ListDelegations(ctx, tx, meta.TenantID, f)
		if err != nil {
			return err
		}
		out = rows
		return nil
	})
	return out, err
}

func (s *Service) CreateDelegation(ctx context.Context, req CreateApprovalDelegationRequest) (*ApprovalDelegation, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header Authorization atau X-User-ID wajib diisi")
	}
	if req.DelegatorUserID == uuid.Nil || req.DelegateUserID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "delegator_user_id dan delegate_user_id wajib diisi")
	}
	if req.DelegatorUserID == req.DelegateUserID {
		return nil, pkg.NewAppError(http.StatusBadRequest, "SELF_DELEGATION_FORBIDDEN", "Delegasi approval tidak boleh ditujukan ke diri sendiri")
	}
	if req.ValidFrom.IsZero() || req.ValidUntil.IsZero() || !req.ValidUntil.After(req.ValidFrom) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TIME_RANGE", "valid_until harus lebih besar dari valid_from")
	}
	req.Reason = strings.TrimSpace(req.Reason)
	if req.Reason == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "REASON_REQUIRED", "reason wajib diisi untuk delegasi approval")
	}

	var created *ApprovalDelegation
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		d, err := s.repo.CreateDelegation(ctx, tx, meta.TenantID, *meta.UserID, req)
		if err != nil {
			return mapPgConstraintError(err)
		}
		_ = s.repo.BumpPermVersion(ctx, tx, meta.TenantID, req.DelegateUserID)
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "rbac", "APPROVAL_DELEGATION_CREATED", "sys_approval_delegations", d.ID.String(), nil, d, req.Reason)); err != nil {
			return err
		}
		created = d
		return nil
	})
	return created, err
}

func (s *Service) RevokeDelegation(ctx context.Context, id uuid.UUID, reason string) (*ApprovalDelegation, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	reason = strings.TrimSpace(reason)
	if reason == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "REASON_REQUIRED", "reason wajib diisi saat mencabut delegasi")
	}

	var updated *ApprovalDelegation
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetDelegationByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "DELEGATION_NOT_FOUND", "Delegasi approval tidak ditemukan")
		}
		after, err := s.repo.RevokeDelegation(ctx, tx, meta.TenantID, id)
		if err != nil {
			return err
		}
		_ = s.repo.BumpPermVersion(ctx, tx, meta.TenantID, before.DelegateUserID)
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "rbac", "APPROVAL_DELEGATION_REVOKED", "sys_approval_delegations", id.String(), before, after, reason)); err != nil {
			return err
		}
		updated = after
		return nil
	})
	return updated, err
}

// ============================================================================
// Sessions & Kiosk Tokens
// ============================================================================

func (s *Service) ListSessions(ctx context.Context, f SessionFilter) ([]UserSession, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var out []UserSession
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, err := s.repo.ListSessions(ctx, tx, meta.TenantID, f)
		if err != nil {
			return err
		}
		out = rows
		return nil
	})
	return out, err
}

func (s *Service) RevokeSession(ctx context.Context, id uuid.UUID, reason string, action string) (*UserSession, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	reason = strings.TrimSpace(reason)
	if reason == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "REASON_REQUIRED", "reason wajib diisi saat mencabut sesi atau token kiosk")
	}

	var updated *UserSession
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetSessionByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "SESSION_NOT_FOUND", "Sesi atau Kiosk Device Token tidak ditemukan")
		}
		after, err := s.repo.RevokeSession(ctx, tx, meta.TenantID, id, reason)
		if err != nil {
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "rbac", action, "sys_user_sessions", id.String(), before, after, reason)); err != nil {
			return err
		}
		updated = after
		return nil
	})
	return updated, err
}

func (s *Service) CreateKioskToken(ctx context.Context, req CreateKioskTokenRequest) (*CreateKioskTokenResponse, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	req.DeviceName = strings.TrimSpace(req.DeviceName)
	if req.DeviceName == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "device_name wajib diisi")
	}
	if req.PoolID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "pool_id wajib diisi")
	}
	if req.ExpiresAt.IsZero() || !req.ExpiresAt.After(time.Now().UTC()) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_EXPIRES_AT", "expires_at harus berada di masa depan")
	}

	allowed := req.AllowedScopes
	if len(allowed) == 0 {
		allowed = []string{"board:kiosk"}
	}

	plainToken, err := pkg.GenerateRandomToken("kiosk_", 24)
	if err != nil {
		return nil, err
	}

	var resp *CreateKioskTokenResponse
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		poolID := req.PoolID
		sess, err := s.repo.CreateSession(
			ctx, tx, meta.TenantID, nil, "KIOSK_DEVICE", req.DeviceName, &poolID,
			uuid.New(), allowed,
			pkg.HashTokenSHA256(plainToken), meta.IPAddress, meta.UserAgent, req.ExpiresAt,
		)
		if err != nil {
			return mapPgConstraintError(err)
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "rbac", "KIOSK_TOKEN_CREATED", "sys_user_sessions", sess.ID.String(), nil, sess, req.DeviceName)); err != nil {
			return err
		}
		resp = &CreateKioskTokenResponse{
			Session:    sess,
			KioskToken: plainToken,
		}
		return nil
	})
	return resp, err
}

func (s *Service) GetKioskBoard(ctx context.Context, requestedPoolID *uuid.UUID) (*KioskBoardResponse, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	poolID := requestedPoolID
	if meta.KioskPoolID != nil {
		poolID = meta.KioskPoolID
	}

	res := &KioskBoardResponse{
		PoolID:        poolID,
		GeneratedAt:   time.Now().UTC(),
		InPool:        []KioskVehicleCard{},
		OnTrip:        []KioskVehicleCard{},
		InMaintenance: []KioskVehicleCard{},
	}

	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		cards, err := s.repo.ListKioskBoardCards(ctx, tx, meta.TenantID, poolID)
		if err != nil {
			return err
		}
		for _, c := range cards {
			switch c.Status {
			case "IN_USE", "OVERDUE":
				res.OnTrip = append(res.OnTrip, c)
			case "MAINTENANCE", "OUT_OF_SERVICE":
				res.InMaintenance = append(res.InMaintenance, c)
			default:
				res.InPool = append(res.InPool, c)
			}
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return res, nil
}

// ============================================================================
// Helpers
// ============================================================================

func (s *Service) signAccessToken(tenantID, userID, sessionID uuid.UUID, primaryRole string, roles []string, permVersion int) (string, error) {
	now := time.Now().UTC()
	return pkg.SignHS256JWT(s.jwtSecret, map[string]any{
		"sub":       userID.String(),
		"tenant_id": tenantID.String(),
		"sid":       sessionID.String(),
		"role":      primaryRole,
		"roles":     roles,
		"pv":        permVersion,
		"iat":       now.Unix(),
		"exp":       now.Add(accessTokenTTL).Unix(),
	})
}

func validateScopeInput(roleCode, scopeType string, poolID *uuid.UUID, dept *string, ownership *string, validFrom, validUntil *time.Time) error {
	if !roleCodeRegex.MatchString(roleCode) {
		return pkg.NewAppError(http.StatusBadRequest, "INVALID_ROLE_CODE", "role_code harus huruf kapital/angka/underscore (2-40 karakter)")
	}
	switch scopeType {
	case "ALL_TENANT":
		if poolID != nil || (dept != nil && strings.TrimSpace(*dept) != "") || (ownership != nil && strings.TrimSpace(*ownership) != "") {
			return pkg.NewAppError(http.StatusBadRequest, "INVALID_SCOPE_TARGET", "Scope ALL_TENANT tidak boleh diisi pool_id, department_code, atau ownership_type")
		}
	case "POOL":
		if poolID == nil || *poolID == uuid.Nil {
			return pkg.NewAppError(http.StatusBadRequest, "INVALID_SCOPE_TARGET", "Scope POOL wajib menyertakan pool_id")
		}
	case "DEPARTMENT":
		if dept == nil || strings.TrimSpace(*dept) == "" {
			return pkg.NewAppError(http.StatusBadRequest, "INVALID_SCOPE_TARGET", "Scope DEPARTMENT wajib menyertakan department_code")
		}
	case "OWNERSHIP":
		if ownership == nil || strings.TrimSpace(*ownership) == "" {
			return pkg.NewAppError(http.StatusBadRequest, "INVALID_SCOPE_TARGET", "Scope OWNERSHIP wajib menyertakan ownership_type (OWNED/RENTED)")
		}
		ot := strings.ToUpper(strings.TrimSpace(*ownership))
		if ot != "OWNED" && ot != "RENTED" {
			return pkg.NewAppError(http.StatusBadRequest, "INVALID_OWNERSHIP_TYPE", "ownership_type harus OWNED atau RENTED")
		}
	default:
		return pkg.NewAppError(http.StatusBadRequest, "INVALID_SCOPE_TYPE", "scope_type harus ALL_TENANT, POOL, DEPARTMENT, atau OWNERSHIP")
	}
	if validFrom != nil && validUntil != nil && !validUntil.After(*validFrom) {
		return pkg.NewAppError(http.StatusBadRequest, "INVALID_TIME_RANGE", "valid_until harus lebih besar dari valid_from")
	}
	return nil
}

func rolePrecedence(role string) int {
	switch strings.ToUpper(strings.TrimSpace(role)) {
	case "SUPER_ADMIN":
		return 0
	case "ADMIN_GA":
		return 1
	case "APPROVER":
		return 2
	case "SECURITY":
		return 3
	case "DRIVER":
		return 4
	case "USER":
		return 6
	default:
		return 5
	}
}

func isBuiltInUserRole(role string) bool {
	switch strings.ToUpper(strings.TrimSpace(role)) {
	case "SUPER_ADMIN", "ADMIN_GA", "APPROVER", "SECURITY", "DRIVER", "USER":
		return true
	default:
		return false
	}
}

func selectBuiltInPrimaryRole(scopes []UserScope) string {
	bestRole := "USER"
	bestRank := rolePrecedence("USER")
	for _, sc := range scopes {
		if !sc.IsActive {
			continue
		}
		code := strings.ToUpper(strings.TrimSpace(sc.RoleCode))
		if !isBuiltInUserRole(code) {
			continue
		}
		rank := rolePrecedence(code)
		if rank < bestRank {
			bestRank = rank
			bestRole = code
		}
	}
	return bestRole
}

func hasActiveDriverScope(scopes []UserScope) bool {
	for _, sc := range scopes {
		if sc.IsActive && strings.EqualFold(strings.TrimSpace(sc.RoleCode), "DRIVER") {
			return true
		}
	}
	return false
}

func (s *Service) syncUserPrimaryRoleAndDriverProfile(ctx context.Context, tx pgx.Tx, tenantID, userID uuid.UUID) error {
	activeOnly := true
	activeScopes, err := s.repo.ListScopes(ctx, tx, tenantID, UserScopeFilter{UserID: &userID, IsActive: &activeOnly})
	if err != nil {
		return err
	}
	primaryRole := selectBuiltInPrimaryRole(activeScopes)
	if err := s.repo.UpdateUserPrimaryRole(ctx, tx, tenantID, userID, primaryRole); err != nil {
		return err
	}
	if hasActiveDriverScope(activeScopes) {
		return s.repo.EnsureDriverProfile(ctx, tx, tenantID, userID)
	}
	return s.repo.SetDriverUnavailable(ctx, tx, tenantID, userID)
}

func collectRoles(primary string, scopes []UserScope) []string {
	seen := make(map[string]struct{})
	if primary != "" {
		seen[strings.ToUpper(primary)] = struct{}{}
	}
	for _, sc := range scopes {
		if sc.IsActive && sc.RoleCode != "" {
			seen[strings.ToUpper(sc.RoleCode)] = struct{}{}
		}
	}
	out := make([]string, 0, len(seen))
	for r := range seen {
		out = append(out, r)
	}
	sort.Slice(out, func(i, j int) bool {
		pi, pj := rolePrecedence(out[i]), rolePrecedence(out[j])
		if pi != pj {
			return pi < pj
		}
		return out[i] < out[j]
	})
	return out
}

func collectRoleIDs(scopes []UserScope) []uuid.UUID {
	seen := make(map[uuid.UUID]struct{})
	for _, sc := range scopes {
		if sc.IsActive && sc.RoleID != nil && *sc.RoleID != uuid.Nil {
			seen[*sc.RoleID] = struct{}{}
		}
	}
	out := make([]uuid.UUID, 0, len(seen))
	for id := range seen {
		out = append(out, id)
	}
	return out
}

func computeEffectivePermissions(roles []string, rolePerms []string, scopes []UserScope) ([]string, []string) {
	isSuperAdmin := false
	for _, r := range roles {
		if strings.EqualFold(r, "SUPER_ADMIN") {
			isSuperAdmin = true
			break
		}
	}

	permSet := make(map[string]struct{}, len(rolePerms))
	for _, p := range rolePerms {
		if pl := strings.ToLower(strings.TrimSpace(p)); pl != "" {
			permSet[pl] = struct{}{}
		}
	}
	denySet := make(map[string]struct{})
	for _, sc := range scopes {
		if !sc.IsActive {
			continue
		}
		for _, p := range sc.PermissionsJSON {
			if pl := strings.ToLower(strings.TrimSpace(p)); pl != "" {
				permSet[pl] = struct{}{}
			}
		}
		for _, d := range sc.DeniedPermissionsJSON {
			if dl := strings.ToLower(strings.TrimSpace(d)); dl != "" {
				denySet[dl] = struct{}{}
			}
		}
	}
	if !isSuperAdmin {
		for d := range denySet {
			delete(permSet, d)
		}
	}

	eff := make([]string, 0, len(permSet))
	for p := range permSet {
		eff = append(eff, p)
	}
	sort.Strings(eff)

	denied := make([]string, 0, len(denySet))
	for d := range denySet {
		denied = append(denied, d)
	}
	sort.Strings(denied)
	return eff, denied
}

func deriveMenusForPermissions(roles []string, perms []string) []string {
	hasDriver := false
	hasCrossDriverRole := false
	for _, r := range roles {
		ur := strings.ToUpper(strings.TrimSpace(r))
		if ur == "SUPER_ADMIN" {
			return []string{
				"/dashboard", "/board", "/map", "/bookings", "/approvals", "/handover",
				"/drivers/schedule", "/fleet", "/vendors", "/issues", "/maintenance",
				"/incidents", "/fuel", "/expenses", "/master/pools", "/master/employees",
				"/master/policies", "/master/inspection-templates", "/master/references",
				"/settings/users", "/settings/rbac", "/settings/integrations",
				"/settings/webhooks", "/settings/custom-fields", "/audit",
			}
		}
		if ur == "DRIVER" {
			hasDriver = true
		}
		if ur == "ADMIN_GA" || ur == "APPROVER" || ur == "SECURITY" {
			hasCrossDriverRole = true
		}
	}
	if hasDriver && !hasCrossDriverRole {
		return []string{"/drivers/schedule"}
	}

	has := make(map[string]bool, len(perms))
	for _, p := range perms {
		has[strings.ToLower(p)] = true
	}

	mapping := []struct {
		perm string
		path string
	}{
		{"dashboard:view", "/dashboard"},
		{"board:view", "/board"},
		{"map:view", "/map"},
		{"booking:view", "/bookings"},
		{"booking:approve", "/approvals"},
		{"handover:view", "/handover"},
		{"driver:view", "/drivers/schedule"},
		{"fleet:view", "/fleet"},
		{"vendor:view", "/vendors"},
		{"issue:view", "/issues"},
		{"maintenance:view", "/maintenance"},
		{"incident:view", "/incidents"},
		{"fuel:view", "/fuel"},
		{"expense:view", "/expenses"},
		{"master:view", "/master/pools"},
		{"master:view", "/master/employees"},
		{"master:view", "/master/policies"},
		{"master:view", "/master/inspection-templates"},
		{"master:view", "/master/references"},
		{"users:view", "/settings/users"},
		{"rbac:manage", "/settings/rbac"},
		{"integration:view", "/settings/integrations"},
		{"webhook:view", "/settings/webhooks"},
		{"custom_field:view", "/settings/custom-fields"},
		{"audit:view", "/audit"},
	}

	seen := make(map[string]struct{})
	out := make([]string, 0)
	for _, m := range mapping {
		if has[m.perm] || has["*"] {
			if _, ok := seen[m.path]; !ok {
				seen[m.path] = struct{}{}
				out = append(out, m.path)
			}
		}
	}
	return out
}

func mapPgConstraintError(err error) error {
	var pgErr *pgconn.PgError
	if !errors.As(err, &pgErr) {
		return err
	}
	switch pgErr.Code {
	case "23505":
		return pkg.WrapAppError(http.StatusConflict, "DUPLICATE_ENTRY", "Data sudah terdaftar (duplikat kode role atau scope aktif)", err)
	case "23503":
		return pkg.WrapAppError(http.StatusBadRequest, "INVALID_REFERENCE", "Referensi foreign key tidak valid (cek user_id, pool_id, atau kode permission)", err)
	case "23P01":
		return pkg.WrapAppError(http.StatusConflict, "DELEGATION_OVERLAP", "Rentang waktu delegasi Plt bertabrakan dengan delegasi aktif lain milik atasan yang sama", err)
	case "23514":
		return pkg.WrapAppError(http.StatusBadRequest, "CONSTRAINT_VIOLATION", "Input melanggar aturan integritas RBAC: "+pgErr.ConstraintName, err)
	default:
		return err
	}
}
