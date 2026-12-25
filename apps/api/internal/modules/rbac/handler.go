package rbac

import (
	"encoding/json"
	"net"
	"net/http"
	"strings"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"pool-station/api/internal/pkg"
)

// Handler exposes HTTP endpoints for Auth, Roles/Permissions, RBAC 3.5D Scopes,
// Delegations, Sessions, and Kiosk Tokens.
type Handler struct {
	svc *Service
}

// NewHandler creates a new rbac Handler.
func NewHandler(svc *Service) *Handler {
	return &Handler{svc: svc}
}

func (h *Handler) Login(w http.ResponseWriter, r *http.Request) {
	var req LoginRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	var tenantHint *uuid.UUID
	if raw := strings.TrimSpace(r.Header.Get("X-Tenant-ID")); raw != "" {
		parsed, err := uuid.Parse(raw)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID harus berupa UUID valid")
			return
		}
		tenantHint = &parsed
	}
	ipAddr := strings.TrimSpace(r.RemoteAddr)
	if host, _, err := net.SplitHostPort(ipAddr); err == nil {
		ipAddr = host
	}
	resp, err := h.svc.Login(r.Context(), tenantHint, ipAddr, r.UserAgent(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Login berhasil", resp, nil)
}

func (h *Handler) Refresh(w http.ResponseWriter, r *http.Request) {
	var req RefreshRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	var tenantHint *uuid.UUID
	if raw := strings.TrimSpace(r.Header.Get("X-Tenant-ID")); raw != "" {
		parsed, err := uuid.Parse(raw)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID harus berupa UUID valid")
			return
		}
		tenantHint = &parsed
	}
	resp, err := h.svc.Refresh(r.Context(), tenantHint, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Token berhasil diperbarui", resp, nil)
}

func (h *Handler) Logout(w http.ResponseWriter, r *http.Request) {
	if err := h.svc.Logout(r.Context()); err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Logout berhasil", nil, nil)
}

func (h *Handler) ChangePassword(w http.ResponseWriter, r *http.Request) {
	var req ChangePasswordRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	if err := h.svc.ChangePassword(r.Context(), req); err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Password berhasil diperbarui", nil, nil)
}

func (h *Handler) AdminSetUserPassword(w http.ResponseWriter, r *http.Request) {
	targetID, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_USER_ID", "Parameter id user harus berupa UUID valid")
		return
	}
	var req AdminSetPasswordRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	if err := h.svc.AdminSetUserPassword(r.Context(), targetID, req); err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Password pengguna berhasil diatur ulang", nil, nil)
}

func (h *Handler) Me(w http.ResponseWriter, r *http.Request) {
	resp, err := h.svc.Me(r.Context())
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Profil user aktif berhasil diambil", resp, nil)
}

func (h *Handler) ListPermissions(w http.ResponseWriter, r *http.Request) {
	items, err := h.svc.ListPermissions(r.Context(), r.URL.Query().Get("module"))
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Katalog permission berhasil diambil", items, nil)
}

func (h *Handler) ListRoles(w http.ResponseWriter, r *http.Request) {
	items, err := h.svc.ListRoles(r.Context())
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar role berhasil diambil", items, nil)
}

func (h *Handler) CreateRole(w http.ResponseWriter, r *http.Request) {
	var req CreateRoleRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.CreateRole(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Role berhasil dibuat", item, nil)
}

func (h *Handler) UpdateRole(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus berupa UUID valid")
		return
	}
	var req UpdateRoleRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.UpdateRole(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Role berhasil diperbarui", item, nil)
}

func (h *Handler) ReplaceRolePermissions(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus berupa UUID valid")
		return
	}
	var req UpdateRolePermissionsRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.ReplaceRolePermissions(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Permission role berhasil diperbarui", item, nil)
}

func (h *Handler) DeleteRole(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus berupa UUID valid")
		return
	}
	if err := h.svc.DeleteRole(r.Context(), id); err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Custom role berhasil dihapus", nil, nil)
}

func (h *Handler) ListScopes(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	f := UserScopeFilter{
		RoleCode:  strings.ToUpper(strings.TrimSpace(q.Get("role_code"))),
		ScopeType: strings.ToUpper(strings.TrimSpace(q.Get("scope_type"))),
	}
	if raw := strings.TrimSpace(q.Get("user_id")); raw != "" {
		id, err := uuid.Parse(raw)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_USER_ID", "Query user_id harus berupa UUID valid")
			return
		}
		f.UserID = &id
	}
	if raw := strings.TrimSpace(q.Get("is_active")); raw != "" {
		b := strings.EqualFold(raw, "true")
		f.IsActive = &b
	}
	items, err := h.svc.ListScopes(r.Context(), f)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar scope RBAC 3.5D berhasil diambil", items, nil)
}

func (h *Handler) CreateScope(w http.ResponseWriter, r *http.Request) {
	var req CreateUserScopeRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.CreateScope(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Scope pengguna berhasil dibuat", item, nil)
}

func (h *Handler) UpdateScope(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus berupa UUID valid")
		return
	}
	var req UpdateUserScopeRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.UpdateScope(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Scope pengguna berhasil diperbarui", item, nil)
}

func (h *Handler) DeleteScope(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus berupa UUID valid")
		return
	}
	if err := h.svc.DeleteScope(r.Context(), id); err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Scope pengguna berhasil dihapus", nil, nil)
}

func (h *Handler) ListDelegations(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	f := DelegationFilter{ActiveOnly: true}
	if raw := strings.TrimSpace(q.Get("active_only")); raw != "" {
		f.ActiveOnly = strings.EqualFold(raw, "true")
	}
	if raw := strings.TrimSpace(q.Get("delegator_user_id")); raw != "" {
		id, err := uuid.Parse(raw)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_USER_ID", "delegator_user_id harus UUID valid")
			return
		}
		f.DelegatorUserID = &id
	}
	if raw := strings.TrimSpace(q.Get("delegate_user_id")); raw != "" {
		id, err := uuid.Parse(raw)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_USER_ID", "delegate_user_id harus UUID valid")
			return
		}
		f.DelegateUserID = &id
	}
	items, err := h.svc.ListDelegations(r.Context(), f)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar delegasi approval berhasil diambil", items, nil)
}

func (h *Handler) CreateDelegation(w http.ResponseWriter, r *http.Request) {
	var req CreateApprovalDelegationRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.CreateDelegation(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Delegasi approval berhasil dibuat", item, nil)
}

func (h *Handler) RevokeDelegation(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus berupa UUID valid")
		return
	}
	var req ReasonRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.RevokeDelegation(r.Context(), id, req.Reason)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Delegasi approval berhasil dinonaktifkan", item, nil)
}

func (h *Handler) ListSessions(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	f := SessionFilter{
		SessionType: strings.ToUpper(strings.TrimSpace(q.Get("session_type"))),
		ActiveOnly:  true,
	}
	if raw := strings.TrimSpace(q.Get("active_only")); raw != "" {
		f.ActiveOnly = strings.EqualFold(raw, "true")
	}
	if raw := strings.TrimSpace(q.Get("user_id")); raw != "" {
		id, err := uuid.Parse(raw)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_USER_ID", "user_id harus UUID valid")
			return
		}
		f.UserID = &id
	}
	items, err := h.svc.ListSessions(r.Context(), f)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar sesi aktif berhasil diambil", items, nil)
}

func (h *Handler) RevokeSession(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus berupa UUID valid")
		return
	}
	var req ReasonRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.RevokeSession(r.Context(), id, req.Reason, "SESSION_REVOKED")
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Sesi berhasil dicabut", item, nil)
}

func (h *Handler) ListKioskTokens(w http.ResponseWriter, r *http.Request) {
	f := SessionFilter{
		SessionType: "KIOSK_DEVICE",
		ActiveOnly:  false,
	}
	if raw := strings.TrimSpace(r.URL.Query().Get("pool_id")); raw != "" {
		id, err := uuid.Parse(raw)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_POOL_ID", "pool_id harus UUID valid")
			return
		}
		f.PoolID = &id
	}
	items, err := h.svc.ListSessions(r.Context(), f)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar perangkat kiosk berhasil diambil", items, nil)
}

func (h *Handler) CreateKioskToken(w http.ResponseWriter, r *http.Request) {
	var req CreateKioskTokenRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	resp, err := h.svc.CreateKioskToken(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Kiosk Device Token berhasil dibuat (simpan token sekarang, hanya tampil 1x)", resp, nil)
}

func (h *Handler) RevokeKioskToken(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus berupa UUID valid")
		return
	}
	var req ReasonRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.RevokeSession(r.Context(), id, req.Reason, "KIOSK_TOKEN_REVOKED")
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Kiosk Device Token berhasil dicabut", item, nil)
}

func (h *Handler) GetKioskBoard(w http.ResponseWriter, r *http.Request) {
	var poolID *uuid.UUID
	if raw := strings.TrimSpace(r.URL.Query().Get("pool_id")); raw != "" {
		id, err := uuid.Parse(raw)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_POOL_ID", "pool_id harus UUID valid")
			return
		}
		poolID = &id
	}
	resp, err := h.svc.GetKioskBoard(r.Context(), poolID)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Snapshot board mode kiosk berhasil diambil", resp, nil)
}
