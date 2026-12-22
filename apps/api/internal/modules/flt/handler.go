package flt

import (
	"encoding/json"
	"net/http"
	"strconv"
	"strings"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"pool-station/api/internal/pkg"
)

// Handler exposes HTTP endpoints for the flt module.
type Handler struct {
	svc *Service
}

// NewHandler creates a new flt Handler.
func NewHandler(svc *Service) *Handler {
	return &Handler{svc: svc}
}

// ListVehicles handles GET /api/v1/vehicles.
func (h *Handler) ListVehicles(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	filter := ListVehiclesFilter{
		Status:        strings.TrimSpace(q.Get("status")),
		OwnershipType: strings.TrimSpace(q.Get("ownership_type")),
	}
	if rawPool := strings.TrimSpace(q.Get("pool_id")); rawPool != "" {
		parsed, err := uuid.Parse(rawPool)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_POOL_ID", "Query parameter pool_id harus berupa UUID valid")
			return
		}
		filter.PoolID = &parsed
	}
	filter.Page, filter.Limit = parsePaginationParams(r)

	items, meta, err := h.svc.ListVehicles(r.Context(), filter)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar kendaraan berhasil diambil", items, meta)
}

// CreateVehicle handles POST /api/v1/vehicles.
func (h *Handler) CreateVehicle(w http.ResponseWriter, r *http.Request) {
	var req CreateVehicleRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	v, err := h.svc.CreateVehicle(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Kendaraan berhasil ditambahkan", v, nil)
}

// GetVehicle handles GET /api/v1/vehicles/{id}.
func (h *Handler) GetVehicle(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_VEHICLE_ID", "Parameter id kendaraan harus berupa UUID valid")
		return
	}
	v, err := h.svc.GetVehicle(r.Context(), id)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Detail kendaraan berhasil diambil", v, nil)
}

// UpdateVehicle handles PATCH /api/v1/vehicles/{id}.
func (h *Handler) UpdateVehicle(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_VEHICLE_ID", "Parameter id kendaraan harus berupa UUID valid")
		return
	}
	var req UpdateVehicleRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	v, err := h.svc.UpdateVehicle(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Data kendaraan berhasil diperbarui", v, nil)
}

// LinkReplacement handles POST /api/v1/vehicles/{id}/replacement.
func (h *Handler) LinkReplacement(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_VEHICLE_ID", "Parameter id kendaraan harus berupa UUID valid")
		return
	}
	var req LinkReplacementRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	v, err := h.svc.LinkReplacement(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Unit pengganti berhasil ditautkan", v, nil)
}

// ListRentalVendors handles GET /api/v1/rental-vendors.
func (h *Handler) ListRentalVendors(w http.ResponseWriter, r *http.Request) {
	page, limit := parsePaginationParams(r)
	items, meta, err := h.svc.ListRentalVendors(r.Context(), page, limit)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar vendor rental berhasil diambil", items, meta)
}

// CreateRentalVendor handles POST /api/v1/rental-vendors.
func (h *Handler) CreateRentalVendor(w http.ResponseWriter, r *http.Request) {
	var req CreateRentalVendorRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	v, err := h.svc.CreateRentalVendor(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Vendor rental berhasil ditambahkan", v, nil)
}

// ListVehicleDocuments handles GET /api/v1/vehicles/{id}/documents.
func (h *Handler) ListVehicleDocuments(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_VEHICLE_ID", "Parameter id kendaraan harus berupa UUID valid")
		return
	}
	docs, err := h.svc.ListVehicleDocuments(r.Context(), id)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar dokumen kendaraan berhasil diambil", docs, nil)
}

// CreateVehicleDocument handles POST /api/v1/vehicles/{id}/documents.
func (h *Handler) CreateVehicleDocument(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_VEHICLE_ID", "Parameter id kendaraan harus berupa UUID valid")
		return
	}
	var req CreateVehicleDocumentRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	doc, err := h.svc.CreateVehicleDocument(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Dokumen kendaraan berhasil ditambahkan", doc, nil)
}

// ListFleetCards handles GET /api/v1/fleet-cards.
func (h *Handler) ListFleetCards(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	filter := ListFleetCardsFilter{
		CardType: strings.TrimSpace(q.Get("card_type")),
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

	items, meta, err := h.svc.ListFleetCards(r.Context(), filter)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar kartu armada berhasil diambil", items, meta)
}

// CreateFleetCard handles POST /api/v1/fleet-cards.
func (h *Handler) CreateFleetCard(w http.ResponseWriter, r *http.Request) {
	var req CreateFleetCardRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	card, err := h.svc.CreateFleetCard(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Kartu armada berhasil ditambahkan", card, nil)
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
