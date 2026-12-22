package ops

import (
	"encoding/json"
	"net/http"
	"strconv"
	"strings"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"pool-station/api/internal/pkg"
)

// Handler exposes HTTP endpoints for the ops module.
type Handler struct {
	svc *Service
}

// NewHandler creates a new ops Handler.
func NewHandler(svc *Service) *Handler {
	return &Handler{svc: svc}
}

// ListInspectionTemplates handles GET /api/v1/inspection-templates.
func (h *Handler) ListInspectionTemplates(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	cat := strings.TrimSpace(q.Get("vehicle_category"))
	includeInactive := strings.EqualFold(strings.TrimSpace(q.Get("include_inactive")), "true")
	items, err := h.svc.ListInspectionTemplates(r.Context(), cat, includeInactive)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Template inspeksi berhasil diambil", items, nil)
}

// CreateInspectionTemplate handles POST /api/v1/inspection-templates.
func (h *Handler) CreateInspectionTemplate(w http.ResponseWriter, r *http.Request) {
	var req CreateInspectionTemplateRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	res, err := h.svc.CreateInspectionTemplate(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Template inspeksi berhasil ditambahkan", res, nil)
}

// UpdateInspectionTemplate handles PATCH /api/v1/inspection-templates/{id}.
func (h *Handler) UpdateInspectionTemplate(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_TEMPLATE_ID", "Parameter id template harus berupa UUID valid")
		return
	}
	var req UpdateInspectionTemplateRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	res, err := h.svc.UpdateInspectionTemplate(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Template inspeksi berhasil diperbarui", res, nil)
}

// CheckOut handles POST /api/v1/bookings/{id}/check-out.
func (h *Handler) CheckOut(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_BOOKING_ID", "Parameter id booking harus berupa UUID valid")
		return
	}
	var req HandoverRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	res, err := h.svc.CheckOut(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Check-Out kendaraan berhasil", res, nil)
}

// CheckIn handles POST /api/v1/bookings/{id}/check-in.
func (h *Handler) CheckIn(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_BOOKING_ID", "Parameter id booking harus berupa UUID valid")
		return
	}
	var req HandoverRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	res, err := h.svc.CheckIn(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Check-In kendaraan berhasil", res, nil)
}

// CreateExpense handles POST /api/v1/bookings/{id}/expenses.
func (h *Handler) CreateExpense(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_BOOKING_ID", "Parameter id booking harus berupa UUID valid")
		return
	}
	var req CreateExpenseRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	res, err := h.svc.CreateExpense(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Biaya perjalanan berhasil dicatat", res, nil)
}

// ListWorkOrders handles GET /api/v1/work-orders.
func (h *Handler) ListWorkOrders(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	filter := ListWorkOrdersFilter{
		Status: strings.TrimSpace(q.Get("status")),
	}
	if rawVeh := strings.TrimSpace(q.Get("vehicle_id")); rawVeh != "" {
		parsed, err := uuid.Parse(rawVeh)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_VEHICLE_ID", "Query parameter vehicle_id harus berupa UUID valid")
			return
		}
		filter.VehicleID = &parsed
	}
	filter.Page, filter.Limit = parsePaginationParams(r)

	items, meta, err := h.svc.ListWorkOrders(r.Context(), filter)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar Work Order berhasil diambil", items, meta)
}

// CreateWorkOrder handles POST /api/v1/work-orders.
func (h *Handler) CreateWorkOrder(w http.ResponseWriter, r *http.Request) {
	var req CreateWorkOrderRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	res, err := h.svc.CreateWorkOrder(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Work Order berhasil dibuat", res, nil)
}

// UpdateWorkOrderStatus handles PATCH /api/v1/work-orders/{id}/status.
func (h *Handler) UpdateWorkOrderStatus(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_WORK_ORDER_ID", "Parameter id work order harus berupa UUID valid")
		return
	}
	var req UpdateWorkOrderStatusRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	res, err := h.svc.UpdateWorkOrderStatus(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Status Work Order berhasil diperbarui", res, nil)
}

// ListIncidents handles GET /api/v1/incidents.
func (h *Handler) ListIncidents(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	filter := ListIncidentsFilter{
		IncidentType: strings.TrimSpace(q.Get("incident_type")),
	}
	if rawVeh := strings.TrimSpace(q.Get("vehicle_id")); rawVeh != "" {
		parsed, err := uuid.Parse(rawVeh)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_VEHICLE_ID", "Query parameter vehicle_id harus berupa UUID valid")
			return
		}
		filter.VehicleID = &parsed
	}
	filter.Page, filter.Limit = parsePaginationParams(r)

	items, meta, err := h.svc.ListIncidents(r.Context(), filter)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar laporan insiden berhasil diambil", items, meta)
}

// CreateIncident handles POST /api/v1/incidents.
func (h *Handler) CreateIncident(w http.ResponseWriter, r *http.Request) {
	var req CreateIncidentRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	res, err := h.svc.CreateIncident(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Laporan insiden berhasil disimpan", res, nil)
}

// ListTrafficFines handles GET /api/v1/traffic-fines.
func (h *Handler) ListTrafficFines(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	filter := ListTrafficFinesFilter{
		Status: strings.TrimSpace(q.Get("status")),
	}
	if rawVeh := strings.TrimSpace(q.Get("vehicle_id")); rawVeh != "" {
		parsed, err := uuid.Parse(rawVeh)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_VEHICLE_ID", "Query parameter vehicle_id harus berupa UUID valid")
			return
		}
		filter.VehicleID = &parsed
	}
	filter.Page, filter.Limit = parsePaginationParams(r)

	items, meta, err := h.svc.ListTrafficFines(r.Context(), filter)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar tilang E-TLE berhasil diambil", items, meta)
}

// CreateTrafficFine handles POST /api/v1/traffic-fines.
func (h *Handler) CreateTrafficFine(w http.ResponseWriter, r *http.Request) {
	var req CreateTrafficFineRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	res, err := h.svc.CreateTrafficFine(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Data tilang E-TLE berhasil dicatat", res, nil)
}

func parsePaginationParams(r *http.Request) (int, int) {
	q := r.URL.Query()
	page, limit := 1, 20
	if p, err := strconv.Atoi(strings.TrimSpace(q.Get("page"))); err == nil && p > 0 {
		page = p
	}
	if l, err := strconv.Atoi(strings.TrimSpace(q.Get("limit"))); err == nil && l > 0 {
		limit = l
	}
	return page, limit
}
