package sys

import (
	"encoding/json"
	"net/http"
	"strings"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"pool-station/api/internal/pkg"
)

// Handler exposes HTTP endpoints for the sys module.
type Handler struct {
	svc *Service
}

// NewHandler creates a new sys Handler.
func NewHandler(svc *Service) *Handler {
	return &Handler{svc: svc}
}

// GetPolicy handles GET /api/v1/tenants/policies.
func (h *Handler) GetPolicy(w http.ResponseWriter, r *http.Request) {
	policy, err := h.svc.GetPolicy(r.Context())
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Kebijakan tenant berhasil diambil", policy, nil)
}

// UpdatePolicy handles PUT /api/v1/tenants/policies.
func (h *Handler) UpdatePolicy(w http.ResponseWriter, r *http.Request) {
	var req UpdateTenantPolicyRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}

	policy, err := h.svc.UpdatePolicy(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Kebijakan tenant berhasil diperbarui", policy, nil)
}

// ListPools handles GET /api/v1/pools.
func (h *Handler) ListPools(w http.ResponseWriter, r *http.Request) {
	pools, err := h.svc.ListPools(r.Context())
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar pool berhasil diambil", pools, nil)
}

// CreatePool handles POST /api/v1/pools.
func (h *Handler) CreatePool(w http.ResponseWriter, r *http.Request) {
	var req CreatePoolRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}

	poolItem, err := h.svc.CreatePool(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Lokasi pool berhasil ditambahkan", poolItem, nil)
}

// UpdatePool handles PATCH /api/v1/pools/{id}.
func (h *Handler) UpdatePool(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_POOL_ID", "Parameter id pool harus berupa UUID valid")
		return
	}
	var req UpdatePoolRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	poolItem, err := h.svc.UpdatePool(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Lokasi pool berhasil diperbarui", poolItem, nil)
}
