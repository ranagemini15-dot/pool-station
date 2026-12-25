package fleetio

import (
	"encoding/json"
	"net/http"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"pool-station/api/internal/pkg"
)

func (h *Handler) ListWorkflowRules(w http.ResponseWriter, r *http.Request) {
	items, err := h.svc.ListWorkflowRules(r.Context())
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar aturan otomasi dimuat", items, nil)
}

func (h *Handler) CreateWorkflowRule(w http.ResponseWriter, r *http.Request) {
	var req CreateWorkflowRuleRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_JSON", err.Error())
		return
	}
	item, err := h.svc.CreateWorkflowRule(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Aturan otomasi berhasil dibuat", item, nil)
}

func (h *Handler) UpdateWorkflowRule(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "id rule tidak valid")
		return
	}
	var req UpdateWorkflowRuleRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_JSON", err.Error())
		return
	}
	item, err := h.svc.UpdateWorkflowRule(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Aturan otomasi diperbarui", item, nil)
}

func (h *Handler) DeleteWorkflowRule(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "id rule tidak valid")
		return
	}
	if err := h.svc.DeleteWorkflowRule(r.Context(), id); err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Aturan otomasi dihapus", nil, nil)
}

func (h *Handler) TestWorkflowRule(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "id rule tidak valid")
		return
	}
	var req TestWorkflowRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_JSON", err.Error())
		return
	}
	res, err := h.svc.TestWorkflowRule(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Simulasi workflow rule selesai", res, nil)
}

func (h *Handler) ListSmartUploads(w http.ResponseWriter, r *http.Request) {
	items, err := h.svc.ListSmartUploads(r.Context(), r.URL.Query().Get("status"), r.URL.Query().Get("doc_type"))
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar Smart Uploads dimuat", items, nil)
}

func (h *Handler) CreateSmartUpload(w http.ResponseWriter, r *http.Request) {
	var req CreateSmartUploadRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_JSON", err.Error())
		return
	}
	item, err := h.svc.CreateSmartUpload(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Dokumen berhasil diproses Smart Upload", item, nil)
}

func (h *Handler) VerifySmartUpload(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "id upload tidak valid")
		return
	}
	var req VerifySmartUploadRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_JSON", err.Error())
		return
	}
	item, err := h.svc.VerifySmartUpload(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Dokumen Smart Upload diverifikasi", item, nil)
}

func (h *Handler) GetCarpoolMatches(w http.ResponseWriter, r *http.Request) {
	items, err := h.svc.GetCarpoolMatches(r.Context())
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Rekomendasi carpool berhasil dihitung", items, nil)
}

func (h *Handler) GetDriverSafetyScores(w http.ResponseWriter, r *http.Request) {
	items, err := h.svc.GetDriverSafetyScores(r.Context())
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Skor kepatuhan & keselamatan supir dimuat", items, nil)
}
