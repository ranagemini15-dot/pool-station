package rbac

import (
	"context"
	"errors"
	"net/http"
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
	accessTokenTTL  = 2 * time.Hour
	refreshTokenTTL = 7 * 24 * time.Hour
)

// Service implements Auth, RBAC 3D Scopes, Approval Delegations, Sessions, and Kiosk Tokens.
type Service struct {
	pool      *pgxpool.Pool
	repo      *Repository
	jwtSecret string
}

// NewService creates a new rbac Service.
func NewService(pool *pgxpool.Pool, repo *Repository, jwtSecret string) *Service {
	return &Service{pool: pool, repo: repo, jwtSecret: jwtSecret}
}

// Login issues an HS256 JWT access token and rotates a refresh session row in sys_user_sessions.
// Note: In v2.6 core schema (000001), emp_user has no password_hash column; authentication matches
// active user email in the resolved tenant until SSO/OIDC password verification is enabled.
func (s *Service) Login(ctx context.Context, tenantHint *uuid.UUID, ipAddr, userAgent string, req LoginRequest) (*AuthTokenResponse, error) {
	req.Email = strings.TrimSpace(req.Email)
	if req.Email == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "email wajib diisi")
	}
	if strings.TrimSpace(req.Password) == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "password wajib diisi")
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

	// Resolve tenant ID cleanly if not passed via X-Tenant-ID header.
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
		user, err := s.repo.GetUserByEmail(ctx, tx, tenantID, req.Email)
		if err != nil {
			return err
		}
		if user == nil {
			return pkg.NewAppError(http.StatusUnauthorized, "INVALID_CREDENTIALS", "Email tidak ditemukan atau kredensial tidak valid")
		}
		if user.Status != "ACTIVE" {
			return pkg.NewAppError(http.StatusForbidden, "USER_NOT_ACTIVE", "Akun tidak aktif dan tidak dapat login")
		}

		activeOnly := true
		scopes, err := s.repo.ListScopes(ctx, tx, tenantID, UserScopeFilter{UserID: &user.ID, IsActive: &activeOnly})
		if err != nil {
			return err
		}
		roles := collectRoles(user.Role, scopes)

		refreshToken, err := pkg.GenerateRandomToken("rt_", 32)
		if err != nil {
			return err
		}
		session, err := s.repo.CreateSession(
			ctx, tx, tenantID, &user.ID, sessionType, deviceName, nil,
			pkg.HashTokenSHA256(refreshToken), ipAddr, userAgent,
			time.Now().UTC().Add(refreshTokenTTL),
		)
		if err != nil {
			return err
		}

		accessToken, err := s.signAccessToken(tenantID, user.ID, session.ID, user.Role, roles)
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
			AfterData:  map[string]any{"session_type": sessionType, "device_name": deviceName},
			IPAddress:  ipAddr,
			UserAgent:  userAgent,
			Platform:   sessionType,
		})

		resp = &AuthTokenResponse{
			AccessToken:  accessToken,
			RefreshToken: refreshToken,
			TokenType:    "Bearer",
			ExpiresInSec: int(accessTokenTTL.Seconds()),
			SessionID:    session.ID,
			User:         user,
			Roles:        roles,
			Scopes:       scopes,
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return resp, nil
}

// Refresh rotates a refresh token inside sys_user_sessions and issues a fresh JWT access token.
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
		session, err := s.repo.GetSessionByTokenHash(ctx, tx, pkg.HashTokenSHA256(rawRT))
		if err != nil {
			return err
		}
		if session == nil || session.UserID == nil || session.SessionType == "KIOSK_DEVICE" {
			return pkg.NewAppError(http.StatusUnauthorized, "INVALID_REFRESH_TOKEN", "Refresh token tidak valid atau telah dicabut")
		}

		user, err := s.repo.GetUserByID(ctx, tx, session.TenantID, *session.UserID)
		if err != nil {
			return err
		}
		if user == nil || user.Status != "ACTIVE" {
			return pkg.NewAppError(http.StatusUnauthorized, "USER_NOT_ACTIVE", "Akun pengguna tidak aktif")
		}

		activeOnly := true
		scopes, err := s.repo.ListScopes(ctx, tx, session.TenantID, UserScopeFilter{UserID: &user.ID, IsActive: &activeOnly})
		if err != nil {
			return err
		}
		roles := collectRoles(user.Role, scopes)

		newRT, err := pkg.GenerateRandomToken("rt_", 32)
		if err != nil {
			return err
		}
		if err := s.repo.RotateSessionTokenHash(ctx, tx, session.TenantID, session.ID, pkg.HashTokenSHA256(newRT), time.Now().UTC().Add(refreshTokenTTL)); err != nil {
			return err
		}

		accessToken, err := s.signAccessToken(session.TenantID, user.ID, session.ID, user.Role, roles)
		if err != nil {
			return err
		}

		resp = &AuthTokenResponse{
			AccessToken:  accessToken,
			RefreshToken: newRT,
			TokenType:    "Bearer",
			ExpiresInSec: int(accessTokenTTL.Seconds()),
			SessionID:    session.ID,
			User:         user,
			Roles:        roles,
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

// Me returns the active user's profile, roles, 3D scopes, active delegations, and derived menu access.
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
		resp = &MeResponse{
			User:        user,
			Roles:       roles,
			Permissions: meta.Permissions,
			Scopes:      scopes,
			Delegations: dels,
			Menus:       deriveMenusForRoles(roles),
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return resp, nil
}

// Scopes CRUD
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
	if err := validateScopeEnums(req.RoleCode, req.ScopeType, req.OwnershipType); err != nil {
		return nil, err
	}
	isActive := true
	if req.IsActive != nil {
		isActive = *req.IsActive
	}

	var created *UserScope
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		sc, err := s.repo.CreateScope(ctx, tx, meta.TenantID, req, isActive)
		if err != nil {
			return mapFKError(err, "Referensi user_id atau pool_id tidak valid")
		}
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
		if req.IsActive != nil {
			next.IsActive = *req.IsActive
		}
		if err := validateScopeEnums(next.RoleCode, next.ScopeType, next.OwnershipType); err != nil {
			return err
		}

		after, err := s.repo.UpdateScope(ctx, tx, next)
		if err != nil {
			return mapFKError(err, "Referensi pool_id tidak valid")
		}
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
		return aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "rbac", "USER_SCOPE_DELETED", "sys_user_scopes", id.String(), before, nil, ""))
	})
}

// Delegations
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
			return err
		}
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
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "rbac", "APPROVAL_DELEGATION_REVOKED", "sys_approval_delegations", id.String(), before, after, reason)); err != nil {
			return err
		}
		updated = after
		return nil
	})
	return updated, err
}

// Sessions & Kiosk Tokens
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

	plainToken, err := pkg.GenerateRandomToken("kiosk_", 24)
	if err != nil {
		return nil, err
	}

	var resp *CreateKioskTokenResponse
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		poolID := req.PoolID
		sess, err := s.repo.CreateSession(
			ctx, tx, meta.TenantID, nil, "KIOSK_DEVICE", req.DeviceName, &poolID,
			pkg.HashTokenSHA256(plainToken), meta.IPAddress, meta.UserAgent, req.ExpiresAt,
		)
		if err != nil {
			return mapFKError(err, "Referensi pool_id tidak ditemukan")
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

// GetKioskBoard returns a read-only 3-column snapshot for /board?kiosk=true.
func (s *Service) GetKioskBoard(ctx context.Context, requestedPoolID *uuid.UUID) (*KioskBoardResponse, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	// If the kiosk device token is bound to a specific pool, enforce that pool.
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

func (s *Service) signAccessToken(tenantID, userID, sessionID uuid.UUID, primaryRole string, roles []string) (string, error) {
	now := time.Now().UTC()
	return pkg.SignHS256JWT(s.jwtSecret, map[string]any{
		"sub":       userID.String(),
		"tenant_id": tenantID.String(),
		"sid":       sessionID.String(),
		"role":      primaryRole,
		"roles":     roles,
		"iat":       now.Unix(),
		"exp":       now.Add(accessTokenTTL).Unix(),
	})
}

func validateScopeEnums(roleCode, scopeType string, ownershipType *string) error {
	switch roleCode {
	case "SUPER_ADMIN", "ADMIN_GA", "APPROVER", "SECURITY", "DRIVER", "USER":
	default:
		return pkg.NewAppError(http.StatusBadRequest, "INVALID_ROLE_CODE", "role_code tidak valid")
	}
	switch scopeType {
	case "ALL_TENANT", "POOL", "DEPARTMENT", "OWNERSHIP":
	default:
		return pkg.NewAppError(http.StatusBadRequest, "INVALID_SCOPE_TYPE", "scope_type harus ALL_TENANT, POOL, DEPARTMENT, atau OWNERSHIP")
	}
	if ownershipType != nil && strings.TrimSpace(*ownershipType) != "" {
		ot := strings.ToUpper(strings.TrimSpace(*ownershipType))
		if ot != "OWNED" && ot != "RENTED" {
			return pkg.NewAppError(http.StatusBadRequest, "INVALID_OWNERSHIP_TYPE", "ownership_type harus OWNED atau RENTED")
		}
	}
	return nil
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
	return out
}

func deriveMenusForRoles(roles []string) []string {
	menuSet := map[string]bool{"/dashboard": true, "/board": true}
	for _, r := range roles {
		switch r {
		case "SUPER_ADMIN":
			for _, m := range []string{"/map", "/bookings", "/approvals", "/handover", "/drivers/schedule", "/fleet", "/tires", "/equipment", "/vendors", "/issues", "/maintenance", "/parts", "/incidents", "/fuel", "/expenses", "/smart-uploads", "/reports", "/master/pools", "/master/employees", "/master/policies", "/master/inspection-templates", "/master/references", "/settings/users", "/settings/automations", "/settings/integrations", "/settings/webhooks", "/settings/custom-fields", "/audit"} {
				menuSet[m] = true
			}
		case "ADMIN_GA":
			for _, m := range []string{"/map", "/bookings", "/approvals", "/handover", "/drivers/schedule", "/fleet", "/tires", "/equipment", "/vendors", "/issues", "/maintenance", "/parts", "/incidents", "/fuel", "/expenses", "/smart-uploads", "/reports", "/master/pools", "/master/employees", "/master/policies", "/master/inspection-templates", "/master/references", "/settings/users", "/settings/integrations", "/settings/webhooks", "/audit"} {
				menuSet[m] = true
			}
		case "APPROVER":
			for _, m := range []string{"/map", "/bookings", "/approvals", "/fleet", "/issues", "/maintenance", "/expenses", "/reports", "/audit"} {
				menuSet[m] = true
			}
		case "SECURITY":
			for _, m := range []string{"/handover", "/fleet", "/issues", "/incidents"} {
				menuSet[m] = true
			}
		case "DRIVER":
			for _, m := range []string{"/handover", "/issues", "/fuel", "/expenses", "/incidents"} {
				menuSet[m] = true
			}
		case "USER":
			for _, m := range []string{"/bookings", "/issues", "/incidents"} {
				menuSet[m] = true
			}
		}
	}
	out := make([]string, 0, len(menuSet))
	for m := range menuSet {
		out = append(out, m)
	}
	return out
}

func mapFKError(err error, msg string) error {
	var pgErr *pgconn.PgError
	if errors.As(err, &pgErr) && pgErr.Code == "23503" {
		return pkg.WrapAppError(http.StatusBadRequest, "INVALID_REFERENCE", msg, err)
	}
	return err
}
