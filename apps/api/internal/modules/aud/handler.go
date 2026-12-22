package aud

import (
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"pool-station/api/internal/pkg"
)

// Handler exposes read-only audit log and PII access endpoints.
type Handler struct {
	svc *Service
}

// NewHandler creates a new aud Handler.
func NewHandler(svc *Service) *Handler {
	return &Handler{svc: svc}
}

// ListAuditLogs handles GET /api/v1/audit-logs.
func (h *Handler) ListAuditLogs(w http.ResponseWriter, r *http.Request) {
	filter, ok := parseAuditFilter(w, r)
	if !ok {
		return
	}
	items, meta, err := h.svc.ListAuditLogs(r.Context(), filter)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar audit log berhasil diambil", items, meta)
}

// ExportAuditLogs handles GET /api/v1/audit-logs/export.
func (h *Handler) ExportAuditLogs(w http.ResponseWriter, r *http.Request) {
	filter, ok := parseAuditFilter(w, r)
	if !ok {
		return
	}
	data, err := h.svc.ExportAuditLogsCSV(r.Context(), filter)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	w.Header().Set("Content-Type", "text/csv; charset=utf-8")
	w.Header().Set("Content-Disposition", `attachment; filename="audit-logs.csv"`)
	w.WriteHeader(http.StatusOK)
	_, _ = w.Write(data)
}

func parseAuditFilter(w http.ResponseWriter, r *http.Request) (ListAuditLogsFilter, bool) {
	q := r.URL.Query()
	filter := ListAuditLogsFilter{
		Module:     strings.TrimSpace(q.Get("module")),
		Action:     strings.TrimSpace(q.Get("action")),
		EntityType: strings.TrimSpace(q.Get("entity_type")),
		EntityID:   strings.TrimSpace(q.Get("entity_id")),
		Page:       1,
		Limit:      20,
	}

	if rawActor := strings.TrimSpace(q.Get("actor_id")); rawActor != "" {
		parsed, err := uuid.Parse(rawActor)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_ACTOR_ID", "Query parameter actor_id harus berupa UUID valid")
			return filter, false
		}
		filter.ActorID = &parsed
	}
	if rawFrom := strings.TrimSpace(q.Get("from")); rawFrom != "" {
		parsed, err := time.Parse(time.RFC3339, rawFrom)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_FROM_TIME", "Query parameter from harus berformat RFC3339")
			return filter, false
		}
		filter.From = &parsed
	}
	if rawTo := strings.TrimSpace(q.Get("to")); rawTo != "" {
		parsed, err := time.Parse(time.RFC3339, rawTo)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_TO_TIME", "Query parameter to harus berformat RFC3339")
			return filter, false
		}
		filter.To = &parsed
	}
	if p, err := strconv.Atoi(strings.TrimSpace(q.Get("page"))); err == nil && p > 0 {
		filter.Page = p
	}
	if l, err := strconv.Atoi(strings.TrimSpace(q.Get("limit"))); err == nil && l > 0 {
		filter.Limit = l
	}
	return filter, true
}

// GetBookingPII handles GET /api/v1/bookings/{id}/pii-access.
func (h *Handler) GetBookingPII(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_BOOKING_ID", "Parameter id booking harus berupa UUID valid")
		return
	}
	reason := strings.TrimSpace(r.URL.Query().Get("reason"))

	rec, err := h.svc.AccessBookingPII(r.Context(), id, reason)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Akses data PII EXTERNAL_DRIVER berhasil dicatat", rec, nil)
}
