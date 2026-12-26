package emp

import (
	"encoding/json"
	"io"
	"net"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/google/uuid"

	"pool-station/api/internal/pkg"
)

// Handler exposes HTTP endpoints for the emp module.
type Handler struct {
	svc *Service
}

// NewHandler creates a new emp Handler.
func NewHandler(svc *Service) *Handler {
	return &Handler{svc: svc}
}

// ListEmployees handles GET /api/v1/employees.
func (h *Handler) ListEmployees(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	search := strings.TrimSpace(q.Get("search"))
	if search == "" {
		search = strings.TrimSpace(q.Get("q"))
	}
	filter := ListEmployeesFilter{
		Status:     strings.TrimSpace(q.Get("status")),
		Role:       strings.TrimSpace(q.Get("role")),
		Department: strings.TrimSpace(q.Get("department")),
		Search:     search,
	}
	if rawPage := strings.TrimSpace(q.Get("page")); rawPage != "" {
		parsed, err := strconv.Atoi(rawPage)
		if err != nil || parsed <= 0 {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_PAGE", "Query parameter page harus bilangan bulat positif")
			return
		}
		filter.Page = parsed
	}
	if rawLimit := strings.TrimSpace(q.Get("limit")); rawLimit != "" {
		parsed, err := strconv.Atoi(rawLimit)
		if err != nil || parsed <= 0 {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_LIMIT", "Query parameter limit harus bilangan bulat positif")
			return
		}
		filter.Limit = parsed
	}

	items, meta, err := h.svc.ListEmployees(r.Context(), filter)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar karyawan berhasil diambil", items, meta)
}

// ListDrivers handles GET /api/v1/drivers.
func (h *Handler) ListDrivers(w http.ResponseWriter, r *http.Request) {
	drivers, err := h.svc.ListDrivers(r.Context())
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar supir internal berhasil diambil", drivers, nil)
}

// ListAvailableDrivers handles GET /api/v1/drivers/available.
func (h *Handler) ListAvailableDrivers(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	rawStart := strings.TrimSpace(q.Get("start_time"))
	rawEnd := strings.TrimSpace(q.Get("end_time"))
	if rawStart == "" || rawEnd == "" {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_TIME_RANGE", "Query parameter start_time dan end_time wajib diisi (RFC3339)")
		return
	}

	start, err := time.Parse(time.RFC3339, rawStart)
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_START_TIME", "start_time harus berformat RFC3339")
		return
	}
	end, err := time.Parse(time.RFC3339, rawEnd)
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_END_TIME", "end_time harus berformat RFC3339")
		return
	}

	drivers, err := h.svc.ListAvailableDrivers(r.Context(), start, end)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar supir tersedia berhasil diambil", drivers, nil)
}

// WebhookEmployees handles POST /api/v1/webhooks/hris/employees.
func (h *Handler) WebhookEmployees(w http.ResponseWriter, r *http.Request) {
	rawBody, err := io.ReadAll(io.LimitReader(r.Body, 2<<20))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Gagal membaca body request")
		return
	}
	if !h.svc.VerifyHRISSignature(rawBody, r.Header.Get("X-HRIS-Signature")) {
		pkg.RespondError(w, http.StatusUnauthorized, "INVALID_HRIS_SIGNATURE", "Signature X-HRIS-Signature tidak valid")
		return
	}

	var payload HrisEmployeeWebhookPayload
	if err := json.Unmarshal(rawBody, &payload); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON webhook tidak valid: "+err.Error())
		return
	}

	res, err := h.svc.SyncEmployeeFromWebhook(r.Context(), payload, remoteIP(r), r.UserAgent())
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Event webhook karyawan HRIS berhasil diproses", res, nil)
}

// WebhookDriverSchedules handles POST /api/v1/webhooks/hris/driver-schedules.
func (h *Handler) WebhookDriverSchedules(w http.ResponseWriter, r *http.Request) {
	rawBody, err := io.ReadAll(io.LimitReader(r.Body, 2<<20))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Gagal membaca body request")
		return
	}
	if !h.svc.VerifyHRISSignature(rawBody, r.Header.Get("X-HRIS-Signature")) {
		pkg.RespondError(w, http.StatusUnauthorized, "INVALID_HRIS_SIGNATURE", "Signature X-HRIS-Signature tidak valid")
		return
	}

	var payload HrisDriverScheduleWebhookPayload
	if err := json.Unmarshal(rawBody, &payload); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON webhook tidak valid: "+err.Error())
		return
	}

	res, err := h.svc.SyncDriverSchedulesFromWebhook(r.Context(), payload, remoteIP(r), r.UserAgent())
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Jadwal supir HRIS berhasil disinkronkan", res, nil)
}

// ListDriverSchedules handles GET /api/v1/drivers/schedules.
func (h *Handler) ListDriverSchedules(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	filter := ListDriverSchedulesFilter{
		ScheduleType: strings.TrimSpace(q.Get("schedule_type")),
		Page:         1,
		Limit:        50,
	}
	if rawDriverID := strings.TrimSpace(q.Get("driver_id")); rawDriverID != "" {
		parsed, err := uuid.Parse(rawDriverID)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_DRIVER_ID", "Query parameter driver_id harus berupa UUID valid")
			return
		}
		filter.DriverID = &parsed
	}
	if p, err := strconv.Atoi(strings.TrimSpace(q.Get("page"))); err == nil && p > 0 {
		filter.Page = p
	}
	if l, err := strconv.Atoi(strings.TrimSpace(q.Get("limit"))); err == nil && l > 0 {
		filter.Limit = l
	}
	if rawFrom := strings.TrimSpace(q.Get("from")); rawFrom != "" {
		if t, err := time.Parse(time.RFC3339, rawFrom); err == nil {
			filter.From = &t
		}
	}
	if rawTo := strings.TrimSpace(q.Get("to")); rawTo != "" {
		if t, err := time.Parse(time.RFC3339, rawTo); err == nil {
			filter.To = &t
		}
	}

	items, meta, err := h.svc.ListDriverSchedules(r.Context(), filter)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar jadwal supir HRIS berhasil diambil", items, meta)
}

func remoteIP(r *http.Request) string {
	host := r.RemoteAddr
	if h, _, err := net.SplitHostPort(host); err == nil {
		host = h
	}
	host = strings.Trim(host, "[]")
	if ip := net.ParseIP(host); ip != nil {
		return ip.String()
	}
	return ""
}
