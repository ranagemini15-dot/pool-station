package fleetio

import (
	"encoding/json"
	"net/http"
	"strconv"
	"strings"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"pool-station/api/internal/pkg"
)

type Handler struct {
	svc *Service
}

func NewHandler(svc *Service) *Handler {
	return &Handler{svc: svc}
}

func (h *Handler) ListTires(w http.ResponseWriter, r *http.Request) {
	var vid *uuid.UUID
	if raw := strings.TrimSpace(r.URL.Query().Get("vehicle_id")); raw != "" {
		parsed, err := uuid.Parse(raw)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_VEHICLE_ID", "vehicle_id tidak valid")
			return
		}
		vid = &parsed
	}
	items, err := h.svc.ListTires(r.Context(), vid, r.URL.Query().Get("status"))
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar ban berhasil dimuat", items, nil)
}

func (h *Handler) CreateTire(w http.ResponseWriter, r *http.Request) {
	var req CreateTireRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_JSON", err.Error())
		return
	}
	item, err := h.svc.CreateTire(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Data ban berhasil ditambahkan", item, nil)
}

func (h *Handler) UpdateTire(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "id ban tidak valid")
		return
	}
	var req UpdateTireRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_JSON", err.Error())
		return
	}
	item, err := h.svc.UpdateTire(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Data ban berhasil diperbarui", item, nil)
}

func (h *Handler) ListTireLogs(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "id ban tidak valid")
		return
	}
	items, err := h.svc.ListTireLogs(r.Context(), id)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Riwayat ban berhasil dimuat", items, nil)
}

func (h *Handler) CreateTireLog(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "id ban tidak valid")
		return
	}
	var req CreateTireLogRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_JSON", err.Error())
		return
	}
	item, err := h.svc.CreateTireLog(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Riwayat rotasi/inspeksi ban tercatat", item, nil)
}

func (h *Handler) ListWarranties(w http.ResponseWriter, r *http.Request) {
	var vid *uuid.UUID
	if raw := strings.TrimSpace(r.URL.Query().Get("vehicle_id")); raw != "" {
		parsed, err := uuid.Parse(raw)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_VEHICLE_ID", "vehicle_id tidak valid")
			return
		}
		vid = &parsed
	}
	activeOnly, _ := strconv.ParseBool(r.URL.Query().Get("active_only"))
	items, err := h.svc.ListWarranties(r.Context(), vid, activeOnly)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar garansi berhasil dimuat", items, nil)
}

func (h *Handler) CreateWarranty(w http.ResponseWriter, r *http.Request) {
	var req CreateWarrantyRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_JSON", err.Error())
		return
	}
	item, err := h.svc.CreateWarranty(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Garansi berhasil ditambahkan", item, nil)
}

func (h *Handler) UpdateWarranty(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "id garansi tidak valid")
		return
	}
	var req UpdateWarrantyRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_JSON", err.Error())
		return
	}
	item, err := h.svc.UpdateWarranty(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Garansi berhasil diperbarui", item, nil)
}

func (h *Handler) ListLifecyclePolicies(w http.ResponseWriter, r *http.Request) {
	items, err := h.svc.ListLifecyclePolicies(r.Context())
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar kebijakan lifecycle dimuat", items, nil)
}

func (h *Handler) UpsertLifecyclePolicy(w http.ResponseWriter, r *http.Request) {
	var req UpsertLifecyclePolicyRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_JSON", err.Error())
		return
	}
	item, err := h.svc.UpsertLifecyclePolicy(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Kebijakan lifecycle disimpan", item, nil)
}

func (h *Handler) EvaluateLifecycle(w http.ResponseWriter, r *http.Request) {
	items, err := h.svc.EvaluateLifecycle(r.Context())
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Evaluasi lifecycle armada selesai", items, nil)
}

func (h *Handler) ListParts(w http.ResponseWriter, r *http.Request) {
	var pid *uuid.UUID
	if raw := strings.TrimSpace(r.URL.Query().Get("pool_id")); raw != "" {
		parsed, err := uuid.Parse(raw)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_POOL_ID", "pool_id tidak valid")
			return
		}
		pid = &parsed
	}
	lowStock, _ := strconv.ParseBool(r.URL.Query().Get("low_stock"))
	items, err := h.svc.ListParts(r.Context(), pid, lowStock)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar stok suku cadang dimuat", items, nil)
}

func (h *Handler) CreatePart(w http.ResponseWriter, r *http.Request) {
	var req CreatePartRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_JSON", err.Error())
		return
	}
	item, err := h.svc.CreatePart(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "SKU suku cadang berhasil ditambahkan", item, nil)
}

func (h *Handler) AdjustPartStock(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "id suku cadang tidak valid")
		return
	}
	var req AdjustPartStockRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_JSON", err.Error())
		return
	}
	item, err := h.svc.AdjustPartStock(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Stok suku cadang berhasil disesuaikan", item, nil)
}

func (h *Handler) ListPurchaseOrders(w http.ResponseWriter, r *http.Request) {
	items, err := h.svc.ListPurchaseOrders(r.Context(), r.URL.Query().Get("status"))
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar permintaan pengadaan dimuat", items, nil)
}

func (h *Handler) CreatePurchaseOrder(w http.ResponseWriter, r *http.Request) {
	var req CreatePurchaseOrderRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_JSON", err.Error())
		return
	}
	item, err := h.svc.CreatePurchaseOrder(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Permintaan pengadaan berhasil dibuat", item, nil)
}

func (h *Handler) EnqueuePOToERP(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "id purchase order tidak valid")
		return
	}
	item, err := h.svc.EnqueuePOToERP(r.Context(), id)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusAccepted, "PR_CREATE berhasil diantrekan ke ERP Outbox", item, nil)
}

func (h *Handler) GetFleetTCO(w http.ResponseWriter, r *http.Request) {
	res, err := h.svc.GetFleetTCO(r.Context(), r.URL.Query().Get("months"))
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Analisis True TCO per KM berhasil dimuat", res, nil)
}

func (h *Handler) GetFuelAnomalies(w http.ResponseWriter, r *http.Request) {
	res, err := h.svc.GetFuelAnomalies(r.Context())
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Analisis efisiensi & anomali BBM berhasil dimuat", res, nil)
}
