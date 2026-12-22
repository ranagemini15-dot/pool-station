package dynmaster

import (
	"encoding/json"
	"net/http"
	"strings"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"pool-station/api/internal/pkg"
)

// Handler exposes HTTP endpoints for Dynamic References and Custom Fields.
type Handler struct {
	svc *Service
}

// NewHandler creates a new dynmaster Handler.
func NewHandler(svc *Service) *Handler {
	return &Handler{svc: svc}
}

func (h *Handler) ListReferences(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	var isActive *bool
	if raw := strings.TrimSpace(q.Get("is_active")); raw != "" {
		b := strings.EqualFold(raw, "true")
		isActive = &b
	}
	items, err := h.svc.ListReferences(r.Context(), q.Get("category"), isActive)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar referensi dinamis berhasil diambil", items, nil)
}

func (h *Handler) CreateReference(w http.ResponseWriter, r *http.Request) {
	var req CreateReferenceItemRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.CreateReference(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Item referensi dinamis berhasil dibuat", item, nil)
}

func (h *Handler) UpdateReference(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus berupa UUID valid")
		return
	}
	var req UpdateReferenceItemRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.UpdateReference(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Item referensi dinamis berhasil diperbarui", item, nil)
}

func (h *Handler) DeleteReference(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus berupa UUID valid")
		return
	}
	if err := h.svc.DeleteReference(r.Context(), id); err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Item referensi dinamis berhasil dihapus", nil, nil)
}

func (h *Handler) ListCustomFieldDefs(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	var isActive *bool
	if raw := strings.TrimSpace(q.Get("is_active")); raw != "" {
		b := strings.EqualFold(raw, "true")
		isActive = &b
	}
	items, err := h.svc.ListCustomFieldDefs(r.Context(), q.Get("entity_type"), isActive)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar definisi custom field berhasil diambil", items, nil)
}

func (h *Handler) CreateCustomFieldDef(w http.ResponseWriter, r *http.Request) {
	var req CreateCustomFieldDefRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.CreateCustomFieldDef(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Definisi custom field berhasil dibuat", item, nil)
}

func (h *Handler) UpdateCustomFieldDef(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus berupa UUID valid")
		return
	}
	var req UpdateCustomFieldDefRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.UpdateCustomFieldDef(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Definisi custom field berhasil diperbarui", item, nil)
}

func (h *Handler) DeleteCustomFieldDef(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus berupa UUID valid")
		return
	}
	if err := h.svc.DeleteCustomFieldDef(r.Context(), id); err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Definisi custom field berhasil dihapus", nil, nil)
}

func (h *Handler) GetCustomFieldValues(w http.ResponseWriter, r *http.Request) {
	entityType := strings.TrimSpace(chi.URLParam(r, "entity_type"))
	entityID, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "entity_id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ENTITY_ID", "Parameter entity_id harus berupa UUID valid")
		return
	}
	item, err := h.svc.GetCustomFieldValues(r.Context(), entityType, entityID)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Nilai custom field berhasil diambil", item, nil)
}

func (h *Handler) UpsertCustomFieldValues(w http.ResponseWriter, r *http.Request) {
	entityType := strings.TrimSpace(chi.URLParam(r, "entity_type"))
	entityID, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "entity_id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ENTITY_ID", "Parameter entity_id harus berupa UUID valid")
		return
	}
	var req UpsertCustomFieldValuesRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.UpsertCustomFieldValues(r.Context(), entityType, entityID, req.ValuesJSON)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Nilai custom field berhasil disimpan", item, nil)
}
