package integration

import (
	"encoding/json"
	"io"
	"net/http"
	"strconv"
	"strings"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"pool-station/api/internal/pkg"
)

// Handler exposes HTTP endpoints for Integration Connectors, Webhooks, and Delivery Logs.
type Handler struct {
	svc *Service
}

func NewHandler(svc *Service) *Handler {
	return &Handler{svc: svc}
}

// ---------- Connectors ----------

func (h *Handler) ListConnectors(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	var isActive *bool
	if raw := strings.TrimSpace(q.Get("is_active")); raw != "" {
		b := strings.EqualFold(raw, "true")
		isActive = &b
	}
	items, err := h.svc.ListConnectors(r.Context(), q.Get("connector_type"), isActive)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar konektor integrasi berhasil diambil", items, nil)
}

func (h *Handler) GetConnector(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus berupa UUID valid")
		return
	}
	item, err := h.svc.GetConnector(r.Context(), id)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Detail konektor integrasi berhasil diambil", item, nil)
}

func (h *Handler) CreateConnector(w http.ResponseWriter, r *http.Request) {
	var req CreateConnectorRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.CreateConnector(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Konektor integrasi berhasil dibuat", item, nil)
}

func (h *Handler) UpdateConnector(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus berupa UUID valid")
		return
	}
	var req UpdateConnectorRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.UpdateConnector(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Konektor integrasi berhasil diperbarui", item, nil)
}

func (h *Handler) DeleteConnector(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus berupa UUID valid")
		return
	}
	if err := h.svc.DeleteConnector(r.Context(), id); err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Konektor integrasi berhasil dihapus", nil, nil)
}

func (h *Handler) TestConnector(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus berupa UUID valid")
		return
	}
	res, err := h.svc.TestConnector(r.Context(), id)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, res.Message, res, nil)
}

func (h *Handler) DryRunConnector(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus berupa UUID valid")
		return
	}
	var req DryRunRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	preview, err := h.svc.DryRunConnector(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Pratinjau Dry-Run field mapping berhasil", preview, nil)
}

func (h *Handler) SyncConnector(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus berupa UUID valid")
		return
	}
	var req SyncRequest
	_ = json.NewDecoder(r.Body).Decode(&req)
	res, err := h.svc.SyncConnector(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusAccepted, "Sinkronisasi konektor selesai diproses", res, nil)
}

// ---------- Webhooks ----------

func (h *Handler) ListWebhooks(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	var isActive *bool
	if raw := strings.TrimSpace(q.Get("is_active")); raw != "" {
		b := strings.EqualFold(raw, "true")
		isActive = &b
	}
	items, err := h.svc.ListWebhooks(r.Context(), q.Get("direction"), isActive)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar webhook berhasil diambil", items, nil)
}

func (h *Handler) GetWebhook(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus berupa UUID valid")
		return
	}
	item, err := h.svc.GetWebhook(r.Context(), id)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Detail webhook berhasil diambil", item, nil)
}

func (h *Handler) CreateWebhook(w http.ResponseWriter, r *http.Request) {
	var req CreateWebhookRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	resp, err := h.svc.CreateWebhook(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Webhook berhasil dibuat (simpan signing_secret sekarang, hanya tampil 1x)", resp, nil)
}

func (h *Handler) UpdateWebhook(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus berupa UUID valid")
		return
	}
	var req UpdateWebhookRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	item, err := h.svc.UpdateWebhook(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Webhook berhasil diperbarui", item, nil)
}

func (h *Handler) DeleteWebhook(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus berupa UUID valid")
		return
	}
	if err := h.svc.DeleteWebhook(r.Context(), id); err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Webhook berhasil dihapus", nil, nil)
}

func (h *Handler) RotateSecret(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus berupa UUID valid")
		return
	}
	var req RotateSecretRequest
	_ = json.NewDecoder(r.Body).Decode(&req)
	resp, err := h.svc.RotateWebhookSecret(r.Context(), id, req.GraceHours)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Signing secret berhasil dirotasi (grace period aktif)", resp, nil)
}

func (h *Handler) TestWebhook(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id harus berupa UUID valid")
		return
	}
	var req TestWebhookRequest
	_ = json.NewDecoder(r.Body).Decode(&req)
	del, err := h.svc.TestWebhook(r.Context(), id, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Test event webhook selesai dikirim", del, nil)
}

func (h *Handler) InboundWebhook(w http.ResponseWriter, r *http.Request) {
	endpointToken := strings.TrimSpace(chi.URLParam(r, "endpoint_token"))
	body, err := io.ReadAll(io.LimitReader(r.Body, 2<<20))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Gagal membaca body request")
		return
	}
	var tenantHeader *uuid.UUID
	if raw := strings.TrimSpace(r.Header.Get("X-Tenant-ID")); raw != "" {
		if parsed, pErr := uuid.Parse(raw); pErr == nil {
			tenantHeader = &parsed
		}
	}
	res, err := h.svc.HandleInbound(r.Context(), endpointToken, r.Header.Get("X-Webhook-Signature"), r.Header.Get("Idempotency-Key"), tenantHeader, body)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Payload webhook inbound diproses", res, nil)
}

func (h *Handler) ListDeliveries(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id webhook harus berupa UUID valid")
		return
	}
	q := r.URL.Query()
	f := DeliveryFilter{
		Status: strings.ToUpper(strings.TrimSpace(q.Get("status"))),
		Page:   1,
		Limit:  20,
	}
	if p, err := strconv.Atoi(strings.TrimSpace(q.Get("page"))); err == nil && p > 0 {
		f.Page = p
	}
	if l, err := strconv.Atoi(strings.TrimSpace(q.Get("limit"))); err == nil && l > 0 {
		f.Limit = l
	}
	items, meta, err := h.svc.ListDeliveries(r.Context(), id, f)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Log pengiriman webhook berhasil diambil", items, meta)
}

func (h *Handler) GetDelivery(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id delivery harus berupa UUID valid")
		return
	}
	item, err := h.svc.GetDelivery(r.Context(), id)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Detail pengiriman webhook berhasil diambil", item, nil)
}

func (h *Handler) ReplayDelivery(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id delivery harus berupa UUID valid")
		return
	}
	item, err := h.svc.ReplayDelivery(r.Context(), id)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusAccepted, "Replay pengiriman webhook selesai dijalankan", item, nil)
}
