package ops

import (
	"encoding/json"
	"net/http"
	"strings"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"pool-station/api/internal/pkg"
)

// ListIssues handles GET /api/v1/issues.
func (h *Handler) ListIssues(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	f := ListIssuesFilter{
		Status:   q.Get("status"),
		Priority: q.Get("priority"),
		Source:   q.Get("source"),
	}
	if raw := strings.TrimSpace(q.Get("vehicle_id")); raw != "" {
		id, err := uuid.Parse(raw)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_VEHICLE_ID", "vehicle_id harus berupa UUID valid")
			return
		}
		f.VehicleID = &id
	}
	if raw := strings.TrimSpace(q.Get("is_unsafe_to_drive")); raw != "" {
		b := strings.EqualFold(raw, "true")
		f.IsUnsafeToDrive = &b
	}
	f.Page, f.Limit = parsePaginationParams(r)

	items, meta, err := h.svc.ListIssues(r.Context(), f)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar issue kendaraan berhasil diambil", items, meta)
}

// GetIssueDetail handles GET /api/v1/issues/{id}.
func (h *Handler) GetIssueDetail(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id issue harus berupa UUID valid")
		return
	}
	detail, err := h.svc.GetIssueDetail(r.Context(), id)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Detail issue kendaraan berhasil diambil", detail, nil)
}

// CreateIssue handles POST /api/v1/issues.
func (h *Handler) CreateIssue(w http.ResponseWriter, r *http.Request) {
	var req CreateIssueRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.CreateIssue(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Issue kendaraan berhasil dibuat", item, nil)
}

// UpdateIssue handles PATCH /api/v1/issues/{id}.
func (h *Handler) UpdateIssue(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id issue harus berupa UUID valid")
		return
	}
	var req UpdateIssueRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.UpdateIssue(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Issue kendaraan berhasil diperbarui", item, nil)
}

// DriverVerifyIssue handles POST /api/v1/issues/{id}/driver-verify.
func (h *Handler) DriverVerifyIssue(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id issue harus berupa UUID valid")
		return
	}
	var req DriverVerifyIssueRequest
	_ = json.NewDecoder(r.Body).Decode(&req)
	item, err := h.svc.DriverVerifyIssue(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Hasil perbaikan issue berhasil diverifikasi oleh supir", item, nil)
}

// ConvertIssuesToWorkOrder handles POST /api/v1/issues/convert-to-work-order.
func (h *Handler) ConvertIssuesToWorkOrder(w http.ResponseWriter, r *http.Request) {
	var req ConvertIssuesToWorkOrderRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	res, err := h.svc.ConvertIssuesToWorkOrder(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Issue berhasil digabungkan ke Work Order baru", res, nil)
}

// GetWorkOrderDetail handles GET /api/v1/work-orders/{id}.
func (h *Handler) GetWorkOrderDetail(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_WORK_ORDER_ID", "Parameter id work order harus berupa UUID valid")
		return
	}
	detail, err := h.svc.GetWorkOrderDetail(r.Context(), id)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Detail Work Order berhasil diambil", detail, nil)
}

// ListWorkOrderItems handles GET /api/v1/work-orders/{id}/items.
func (h *Handler) ListWorkOrderItems(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_WORK_ORDER_ID", "Parameter id work order harus berupa UUID valid")
		return
	}
	items, err := h.svc.ListWorkOrderItems(r.Context(), id)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar item Work Order berhasil diambil", items, nil)
}

// CreateWorkOrderItem handles POST /api/v1/work-orders/{id}/items.
func (h *Handler) CreateWorkOrderItem(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_WORK_ORDER_ID", "Parameter id work order harus berupa UUID valid")
		return
	}
	var req WorkOrderItemRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.CreateWorkOrderItem(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Item Work Order berhasil ditambahkan", item, nil)
}

// UpdateWorkOrderItem handles PATCH /api/v1/work-orders/{id}/items/{item_id}.
func (h *Handler) UpdateWorkOrderItem(w http.ResponseWriter, r *http.Request) {
	woID, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_WORK_ORDER_ID", "Parameter id work order harus berupa UUID valid")
		return
	}
	itemID, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "item_id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ITEM_ID", "Parameter item_id harus berupa UUID valid")
		return
	}
	var req WorkOrderItemRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.UpdateWorkOrderItem(r.Context(), woID, itemID, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Item Work Order berhasil diperbarui", item, nil)
}

// DeleteWorkOrderItem handles DELETE /api/v1/work-orders/{id}/items/{item_id}.
func (h *Handler) DeleteWorkOrderItem(w http.ResponseWriter, r *http.Request) {
	woID, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_WORK_ORDER_ID", "Parameter id work order harus berupa UUID valid")
		return
	}
	itemID, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "item_id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ITEM_ID", "Parameter item_id harus berupa UUID valid")
		return
	}
	if err := h.svc.DeleteWorkOrderItem(r.Context(), woID, itemID); err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Item Work Order berhasil dihapus", nil, nil)
}
