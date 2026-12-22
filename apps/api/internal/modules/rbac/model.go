package rbac

import (
	"time"

	"github.com/google/uuid"
)

// AuthUser represents basic user identity from emp_user.
type AuthUser struct {
	ID             uuid.UUID  `json:"id"`
	TenantID       uuid.UUID  `json:"tenant_id"`
	EmployeeID     string     `json:"employee_id"`
	FullName       string     `json:"full_name"`
	Email          string     `json:"email"`
	Department     *string    `json:"department,omitempty"`
	CostCenterCode *string    `json:"cost_center_code,omitempty"`
	JobTitle       *string    `json:"job_title,omitempty"`
	Role           string     `json:"role"`
	Status         string     `json:"status"`
}

// LoginRequest is the JSON payload for POST /api/v1/auth/login.
type LoginRequest struct {
	Email       string `json:"email"`
	Password    string `json:"password"`
	TenantCode  string `json:"tenant_code,omitempty"`
	DeviceName  string `json:"device_name,omitempty"`
	SessionType string `json:"session_type,omitempty"`
}

// RefreshRequest is the JSON payload for POST /api/v1/auth/refresh.
type RefreshRequest struct {
	RefreshToken string `json:"refresh_token"`
}

// AuthTokenResponse is returned by login and refresh endpoints.
type AuthTokenResponse struct {
	AccessToken  string       `json:"access_token"`
	RefreshToken string       `json:"refresh_token"`
	TokenType    string       `json:"token_type"`
	ExpiresInSec int          `json:"expires_in_sec"`
	SessionID    uuid.UUID    `json:"session_id"`
	User         *AuthUser    `json:"user,omitempty"`
	Roles        []string     `json:"roles,omitempty"`
	Scopes       []UserScope  `json:"scopes,omitempty"`
}

// MeResponse is returned by GET /api/v1/auth/me.
type MeResponse struct {
	User        *AuthUser            `json:"user"`
	Roles       []string             `json:"roles"`
	Permissions []string             `json:"permissions"`
	Scopes      []UserScope          `json:"scopes"`
	Delegations []ApprovalDelegation `json:"active_delegations"`
	Menus       []string             `json:"menus"`
}

// UserScope represents a row in sys_user_scopes.
type UserScope struct {
	ID              uuid.UUID  `json:"id"`
	TenantID        uuid.UUID  `json:"tenant_id"`
	UserID          uuid.UUID  `json:"user_id"`
	RoleCode        string     `json:"role_code"`
	ScopeType       string     `json:"scope_type"`
	PoolID          *uuid.UUID `json:"pool_id,omitempty"`
	DepartmentCode  *string    `json:"department_code,omitempty"`
	OwnershipType   *string    `json:"ownership_type,omitempty"`
	PermissionsJSON []string   `json:"permissions_json"`
	IsActive        bool       `json:"is_active"`
	CreatedAt       time.Time  `json:"created_at"`
	UpdatedAt       time.Time  `json:"updated_at"`
}

// CreateUserScopeRequest is the payload for POST /api/v1/users/scopes.
type CreateUserScopeRequest struct {
	UserID          uuid.UUID  `json:"user_id"`
	RoleCode        string     `json:"role_code"`
	ScopeType       string     `json:"scope_type"`
	PoolID          *uuid.UUID `json:"pool_id,omitempty"`
	DepartmentCode  *string    `json:"department_code,omitempty"`
	OwnershipType   *string    `json:"ownership_type,omitempty"`
	PermissionsJSON []string   `json:"permissions_json,omitempty"`
	IsActive        *bool      `json:"is_active,omitempty"`
}

// UpdateUserScopeRequest is the payload for PATCH /api/v1/users/scopes/{id}.
type UpdateUserScopeRequest struct {
	RoleCode        *string    `json:"role_code,omitempty"`
	ScopeType       *string    `json:"scope_type,omitempty"`
	PoolID          *uuid.UUID `json:"pool_id,omitempty"`
	DepartmentCode  *string    `json:"department_code,omitempty"`
	OwnershipType   *string    `json:"ownership_type,omitempty"`
	PermissionsJSON []string   `json:"permissions_json,omitempty"`
	IsActive        *bool      `json:"is_active,omitempty"`
}

// UserScopeFilter holds filters for GET /api/v1/users/scopes.
type UserScopeFilter struct {
	UserID    *uuid.UUID
	RoleCode  string
	ScopeType string
	IsActive  *bool
}

// ApprovalDelegation represents a row in sys_approval_delegations.
type ApprovalDelegation struct {
	ID              uuid.UUID `json:"id"`
	TenantID        uuid.UUID `json:"tenant_id"`
	DelegatorUserID uuid.UUID `json:"delegator_user_id"`
	DelegateUserID  uuid.UUID `json:"delegate_user_id"`
	ValidFrom       time.Time `json:"valid_from"`
	ValidUntil      time.Time `json:"valid_until"`
	Reason          string    `json:"reason"`
	IsActive        bool      `json:"is_active"`
	CreatedBy       uuid.UUID `json:"created_by"`
	CreatedAt       time.Time `json:"created_at"`
}

// CreateApprovalDelegationRequest is the payload for POST /api/v1/approval-delegations.
type CreateApprovalDelegationRequest struct {
	DelegatorUserID uuid.UUID `json:"delegator_user_id"`
	DelegateUserID  uuid.UUID `json:"delegate_user_id"`
	ValidFrom       time.Time `json:"valid_from"`
	ValidUntil      time.Time `json:"valid_until"`
	Reason          string    `json:"reason"`
}

// DelegationFilter holds filters for GET /api/v1/approval-delegations.
type DelegationFilter struct {
	DelegatorUserID *uuid.UUID
	DelegateUserID  *uuid.UUID
	ActiveOnly      bool
}

// UserSession represents a sanitized row in sys_user_sessions (never exposes token_hash).
type UserSession struct {
	ID            uuid.UUID  `json:"id"`
	TenantID      uuid.UUID  `json:"tenant_id"`
	UserID        *uuid.UUID `json:"user_id,omitempty"`
	SessionType   string     `json:"session_type"`
	DeviceName    string     `json:"device_name"`
	PoolID        *uuid.UUID `json:"pool_id,omitempty"`
	IPAddress     *string    `json:"ip_address,omitempty"`
	UserAgent     *string    `json:"user_agent,omitempty"`
	LastUsedAt    *time.Time `json:"last_used_at,omitempty"`
	ExpiresAt     time.Time  `json:"expires_at"`
	RevokedAt     *time.Time `json:"revoked_at,omitempty"`
	RevokedReason *string    `json:"revoked_reason,omitempty"`
	CreatedAt     time.Time  `json:"created_at"`
}

// SessionFilter holds filters for GET /api/v1/sessions.
type SessionFilter struct {
	UserID      *uuid.UUID
	SessionType string
	PoolID      *uuid.UUID
	ActiveOnly  bool
}

// ReasonRequest carries a mandatory reason for revoke actions.
type ReasonRequest struct {
	Reason string `json:"reason"`
}

// CreateKioskTokenRequest is the payload for POST /api/v1/kiosk-tokens.
type CreateKioskTokenRequest struct {
	DeviceName string    `json:"device_name"`
	PoolID     uuid.UUID `json:"pool_id"`
	ExpiresAt  time.Time `json:"expires_at"`
}

// CreateKioskTokenResponse returns the plaintext token once at creation time.
type CreateKioskTokenResponse struct {
	Session    *UserSession `json:"session"`
	KioskToken string       `json:"kiosk_token"`
}

// KioskVehicleCard represents a single unit displayed on /board?kiosk=true.
type KioskVehicleCard struct {
	ID            uuid.UUID  `json:"id"`
	PlateNumber   string     `json:"plate_number"`
	Brand         string     `json:"brand"`
	Model         string     `json:"model"`
	OwnershipType string     `json:"ownership_type"`
	Status        string     `json:"status"`
	PoolID        *uuid.UUID `json:"pool_id,omitempty"`
	PoolName      *string    `json:"pool_name,omitempty"`
	Destination   *string    `json:"destination,omitempty"`
	ReturnTime    *time.Time `json:"return_time,omitempty"`
}

// KioskBoardResponse groups units into the 3 Kiosk columns.
type KioskBoardResponse struct {
	PoolID        *uuid.UUID         `json:"pool_id,omitempty"`
	GeneratedAt   time.Time          `json:"generated_at"`
	InPool        []KioskVehicleCard `json:"in_pool"`
	OnTrip        []KioskVehicleCard `json:"on_trip"`
	InMaintenance []KioskVehicleCard `json:"in_maintenance"`
}
