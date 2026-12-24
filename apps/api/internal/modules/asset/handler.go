package asset

import (
	"encoding/json"
	"net/http"
	"strconv"
	"strings"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"pool-station/api/internal/middleware"
	"pool-station/api/internal/pkg"
)

// Handler exposes HTTP endpoints for Operational EAM Assets, QR Opname, and ERP Outbox.
type Handler struct {
	svc    *Service
	worker *OutboxWorker
}

// NewHandler creates a new asset Handler.
func NewHandler(svc *Service, worker *OutboxWorker) *Handler {
	return &Handler{svc: svc, worker: worker}
}

func (h *Handler) ListAssets(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	page, limit := parsePageLimit(q.Get("page"), q.Get("limit"))
	f := AssetFilter{
		Search:            strings.TrimSpace(q.Get("search")),
		AssetClass:        strings.ToUpper(strings.TrimSpace(q.Get("asset_class"))),
		OperationalStatus: strings.ToUpper(strings.TrimSpace(q.Get("operational_status"))),
		ConditionStatus:   strings.ToUpper(strings.TrimSpace(q.Get("condition_status"))),
		Page:              page,
		Limit:             limit,
	}
	if raw := strings.TrimSpace(q.Get("pool_id")); raw != "" {
		id, err := uuid.Parse(raw)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_POOL_ID", "pool_id harus UUID valid")
			return
		}
		f.PoolID = &id
	}
	if raw := strings.TrimSpace(q.Get("custodian_user_id")); raw != "" {
		id, err := uuid.Parse(raw)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_USER_ID", "custodian_user_id harus UUID valid")
			return
		}
		f.CustodianUserID = &id
	}
	if raw := strings.TrimSpace(q.Get("erp_linked")); raw != "" {
		b := strings.EqualFold(raw, "true")
		f.ERPLinkedOnly = &b
	}
	if raw := strings.TrimSpace(q.Get("is_active")); raw != "" {
		b := strings.EqualFold(raw, "true")
		f.IsActive = &b
	}

	items, total, err := h.svc.ListAssets(r.Context(), f)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar aset operasional berhasil diambil", items, map[string]any{
		"page":  page,
		"limit": limit,
		"total": total,
	})
}

func (h *Handler) GetAsset(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus UUID valid")
		return
	}
	item, err := h.svc.GetAsset(r.Context(), id)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Detail aset berhasil diambil", item, nil)
}

func (h *Handler) GetAssetByQR(w http.ResponseWriter, r *http.Request) {
	qr := strings.TrimSpace(chi.URLParam(r, "qr"))
	item, err := h.svc.GetAssetByQR(r.Context(), qr)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Aset berdasarkan QR berhasil ditemukan", item, nil)
}

func (h *Handler) CreateAsset(w http.ResponseWriter, r *http.Request) {
	var req CreateAssetRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.CreateAsset(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Aset operasional berhasil didaftarkan", item, nil)
}

func (h *Handler) UpdateAsset(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus UUID valid")
		return
	}
	var req UpdateAssetRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.UpdateAsset(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Aset operasional berhasil diperbarui", item, nil)
}

func (h *Handler) SyncFromERP(w http.ResponseWriter, r *http.Request) {
	var req SyncERPAssetsRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	res, err := h.svc.SyncFromERP(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Sinkronisasi batch aset ERP berhasil diproses", res, nil)
}

func (h *Handler) QueueERPAction(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus UUID valid")
		return
	}
	var req AssetERPActionRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.QueueERPAction(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusAccepted, "Perintah ERP berhasil dimasukkan ke antrean sys_erp_outbox", item, nil)
}

func (h *Handler) ListOpnameSessions(w http.ResponseWriter, r *http.Request) {
	items, err := h.svc.ListOpnameSessions(r.Context(), r.URL.Query().Get("status"))
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar sesi stock opname berhasil diambil", items, nil)
}

func (h *Handler) CreateOpnameSession(w http.ResponseWriter, r *http.Request) {
	var req CreateOpnameSessionRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.CreateOpnameSession(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Sesi stock opname berhasil dibuat", item, nil)
}

func (h *Handler) GetOpnameSessionDetail(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus UUID valid")
		return
	}
	detail, err := h.svc.GetOpnameSessionDetail(r.Context(), id)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Detail sesi stock opname berhasil diambil", detail, nil)
}

func (h *Handler) UpdateOpnameSessionStatus(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus UUID valid")
		return
	}
	var req UpdateOpnameSessionStatusRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.UpdateOpnameSessionStatus(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Status sesi stock opname berhasil diperbarui", item, nil)
}

func (h *Handler) RecordOpnameScan(w http.ResponseWriter, r *http.Request) {
	sessionID, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id sesi harus UUID valid")
		return
	}
	var req RecordOpnameScanRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.RecordOpnameScan(r.Context(), sessionID, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Hasil scan QR opname berhasil dicatat", item, nil)
}

func (h *Handler) ListERPOutbox(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	page, limit := parsePageLimit(q.Get("page"), q.Get("limit"))
	items, total, err := h.svc.ListERPOutbox(r.Context(), ERPOutboxFilter{
		Status:    strings.ToUpper(strings.TrimSpace(q.Get("status"))),
		EventType: strings.ToUpper(strings.TrimSpace(q.Get("event_type"))),
		Page:      page,
		Limit:     limit,
	})
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar antrean ERP outbox berhasil diambil", items, map[string]any{
		"page":  page,
		"limit": limit,
		"total": total,
	})
}

func (h *Handler) EnqueueERPOutbox(w http.ResponseWriter, r *http.Request) {
	var req EnqueueERPOutboxRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.EnqueueERPOutbox(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusAccepted, "Event berhasil ditambahkan ke sys_erp_outbox", item, nil)
}

func (h *Handler) ReplayERPOutbox(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus UUID valid")
		return
	}
	item, err := h.svc.ReplayERPOutbox(r.Context(), id)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Outbox direset ke PENDING untuk dikirim ulang", item, nil)
}

func (h *Handler) ProcessERPOutboxNow(w http.ResponseWriter, r *http.Request) {
	meta, ok := middleware.GetRequestMeta(r.Context())
	if !ok || meta.TenantID == uuid.Nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
		return
	}
	if h.worker == nil {
		pkg.RespondError(w, http.StatusServiceUnavailable, "WORKER_UNAVAILABLE", "ERP Outbox worker belum aktif")
		return
	}
	count, err := h.worker.ProcessTenantOnce(r.Context(), meta.TenantID)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Siklus pengiriman ERP outbox selesai dijalankan", map[string]any{
		"processed_count": count,
	}, nil)
}

func parsePageLimit(rawPage, rawLimit string) (int, int) {
	page, err := strconv.Atoi(strings.TrimSpace(rawPage))
	if err != nil || page <= 0 {
		page = 1
	}
	limit, err := strconv.Atoi(strings.TrimSpace(rawLimit))
	if err != nil || limit <= 0 || limit > 200 {
		limit = 50
	}
	return page, limit
}
