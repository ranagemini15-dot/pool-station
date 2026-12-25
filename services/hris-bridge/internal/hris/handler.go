package hris

import (
	"context"
	"encoding/json"
	"log"
	"net/http"
	"strconv"
	"strings"
	"time"
)

type Handler struct {
	repo                *Repository
	queryTimeout        time.Duration
	includeGMAsDirector bool
	leaveFilterActive   bool
	permitFilterActive  bool
}

func NewHandler(repo *Repository, queryTimeout time.Duration, includeGMAsDirector, leaveFilterActive, permitFilterActive bool) *Handler {
	return &Handler{
		repo:                repo,
		queryTimeout:        queryTimeout,
		includeGMAsDirector: includeGMAsDirector,
		leaveFilterActive:   leaveFilterActive,
		permitFilterActive:  permitFilterActive,
	}
}

func (h *Handler) Health(w http.ResponseWriter, r *http.Request) {
	ctx, cancel := context.WithTimeout(r.Context(), 5*time.Second)
	defer cancel()

	if err := h.repo.Ping(ctx); err != nil {
		log.Printf("[health] koneksi HRIS DB gagal: %v", err)
		writeJSON(w, http.StatusServiceUnavailable, APIResponse{
			Success: false,
			Error:   &APIError{Code: "HRIS_DB_UNAVAILABLE", Message: "Database HRIS sedang tidak dapat dijangkau"},
		})
		return
	}
	writeJSON(w, http.StatusOK, APIResponse{
		Success: true,
		Data: map[string]any{
			"service":                "hris-bridge",
			"database":               "connected",
			"include_gm_as_director": h.includeGMAsDirector,
			"leave_filter_active":    h.leaveFilterActive,
			"permit_filter_active":   h.permitFilterActive,
		},
	})
}

func (h *Handler) ListEmployees(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	limit := parseIntDefault(q.Get("limit"), 200)
	if limit < 1 || limit > 1000 {
		limit = 200
	}
	offset := parseIntDefault(q.Get("offset"), 0)
	if offset < 0 {
		offset = 0
	}

	enID, err := parseOptionalInt64(q.Get("en_id"))
	if err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_PARAM", "Parameter en_id harus berupa angka")
		return
	}
	updatedSince, err := parseOptionalTime(q.Get("updated_since"))
	if err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_PARAM", "Format updated_since gunakan YYYY-MM-DD atau RFC3339")
		return
	}

	ctx, cancel := context.WithTimeout(r.Context(), h.queryTimeout)
	defer cancel()

	items, hasMore, err := h.repo.ListEmployees(ctx, EmployeeFilter{
		EnID:         enID,
		UpdatedSince: updatedSince,
		RoleType:     q.Get("role_type"),
		Search:       q.Get("search"),
		Limit:        limit,
		Offset:       offset,
	})
	if err != nil {
		if strings.Contains(err.Error(), "role_type tidak dikenali") {
			writeErr(w, http.StatusBadRequest, "INVALID_ROLE_TYPE", "role_type harus salah satu dari: director, director_only, gm, manager, approver")
			return
		}
		log.Printf("[employees] query gagal: %v", err)
		writeErr(w, http.StatusInternalServerError, "QUERY_ERROR", "Gagal membaca data karyawan dari HRIS")
		return
	}

	writeJSON(w, http.StatusOK, APIResponse{
		Success: true,
		Data:    map[string]any{"items": items},
		Meta: map[string]any{
			"count":    len(items),
			"limit":    limit,
			"offset":   offset,
			"has_more": hasMore,
		},
	})
}

func (h *Handler) ListDrivers(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	enID, err := parseOptionalInt64(q.Get("en_id"))
	if err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_PARAM", "Parameter en_id harus berupa angka")
		return
	}
	empID, err := parseOptionalInt64(q.Get("emp_id"))
	if err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_PARAM", "Parameter emp_id harus berupa angka")
		return
	}
	updatedSince, err := parseOptionalTime(q.Get("updated_since"))
	if err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_PARAM", "Format updated_since gunakan YYYY-MM-DD atau RFC3339")
		return
	}

	ctx, cancel := context.WithTimeout(r.Context(), h.queryTimeout)
	defer cancel()

	items, err := h.repo.ListDrivers(ctx, DriverFilter{
		EnID:         enID,
		EmpID:        empID,
		UpdatedSince: updatedSince,
	})
	if err != nil {
		log.Printf("[drivers] query gagal: %v", err)
		writeErr(w, http.StatusInternalServerError, "QUERY_ERROR", "Gagal membaca data supir dari HRIS")
		return
	}

	writeJSON(w, http.StatusOK, APIResponse{
		Success: true,
		Data:    map[string]any{"items": items},
		Meta:    map[string]any{"count": len(items)},
	})
}

func (h *Handler) ListDriverAttendance(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	now := time.Now().In(wibZone)
	fromStr := strings.TrimSpace(q.Get("from"))
	toStr := strings.TrimSpace(q.Get("to"))
	if fromStr == "" {
		fromStr = now.AddDate(0, 0, -7).Format("2006-01-02")
	}
	if toStr == "" {
		toStr = now.AddDate(0, 0, 14).Format("2006-01-02")
	}

	fromDate, err := time.Parse("2006-01-02", fromStr)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_PARAM", "Format tanggal from harus YYYY-MM-DD")
		return
	}
	toDate, err := time.Parse("2006-01-02", toStr)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_PARAM", "Format tanggal to harus YYYY-MM-DD")
		return
	}
	if toDate.Before(fromDate) {
		writeErr(w, http.StatusBadRequest, "INVALID_RANGE", "Tanggal to tidak boleh lebih awal dari from")
		return
	}
	if toDate.Sub(fromDate) > 93*24*time.Hour {
		writeErr(w, http.StatusBadRequest, "RANGE_TOO_WIDE", "Rentang tanggal maksimal 93 hari per permintaan")
		return
	}

	empID, err := parseOptionalInt64(q.Get("emp_id"))
	if err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_PARAM", "Parameter emp_id harus berupa angka")
		return
	}

	ctx, cancel := context.WithTimeout(r.Context(), h.queryTimeout)
	defer cancel()

	items, err := h.repo.ListDriverAttendance(ctx, AttendanceFilter{
		From:  fromStr,
		To:    toStr,
		EmpID: empID,
	})
	if err != nil {
		log.Printf("[attendance] query gagal: %v", err)
		writeErr(w, http.StatusInternalServerError, "QUERY_ERROR", "Gagal membaca kehadiran dan jadwal supir dari HRIS")
		return
	}

	writeJSON(w, http.StatusOK, APIResponse{
		Success: true,
		Data:    map[string]any{"items": items},
		Meta: map[string]any{
			"count":                len(items),
			"from":                 fromStr,
			"to":                   toStr,
			"leave_filter_active":  h.leaveFilterActive,
			"permit_filter_active": h.permitFilterActive,
		},
	})
}

func (h *Handler) ListApprovalHierarchy(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	enID, err := parseOptionalInt64(q.Get("en_id"))
	if err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_PARAM", "Parameter en_id harus berupa angka")
		return
	}
	empID, err := parseOptionalInt64(q.Get("emp_id"))
	if err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_PARAM", "Parameter emp_id harus berupa angka")
		return
	}

	ctx, cancel := context.WithTimeout(r.Context(), h.queryTimeout)
	defer cancel()

	items, err := h.repo.ListApprovalHierarchy(ctx, HierarchyFilter{
		EnID:  enID,
		EmpID: empID,
	})
	if err != nil {
		log.Printf("[hierarchy] query gagal: %v", err)
		writeErr(w, http.StatusInternalServerError, "QUERY_ERROR", "Gagal membaca hierarki approval dari HRIS")
		return
	}

	writeJSON(w, http.StatusOK, APIResponse{
		Success: true,
		Data:    map[string]any{"items": items},
		Meta:    map[string]any{"count": len(items)},
	})
}

func (h *Handler) GetLookups(w http.ResponseWriter, r *http.Request) {
	ctx, cancel := context.WithTimeout(r.Context(), h.queryTimeout)
	defer cancel()

	bundle, err := h.repo.GetLookups(ctx)
	if err != nil {
		log.Printf("[lookups] query gagal: %v", err)
		writeErr(w, http.StatusInternalServerError, "QUERY_ERROR", "Gagal membaca tabel referensi dari HRIS")
		return
	}
	writeJSON(w, http.StatusOK, APIResponse{
		Success: true,
		Data:    bundle,
	})
}

func parseIntDefault(raw string, fallback int) int {
	raw = strings.TrimSpace(raw)
	if raw == "" {
		return fallback
	}
	v, err := strconv.Atoi(raw)
	if err != nil {
		return fallback
	}
	return v
}

func parseOptionalInt64(raw string) (*int64, error) {
	raw = strings.TrimSpace(raw)
	if raw == "" {
		return nil, nil
	}
	v, err := strconv.ParseInt(raw, 10, 64)
	if err != nil {
		return nil, err
	}
	return &v, nil
}

func parseOptionalTime(raw string) (*time.Time, error) {
	raw = strings.TrimSpace(raw)
	if raw == "" {
		return nil, nil
	}
	if t, err := time.Parse(time.RFC3339, raw); err == nil {
		return &t, nil
	}
	t, err := time.ParseInLocation("2006-01-02", raw, wibZone)
	if err != nil {
		return nil, err
	}
	return &t, nil
}

func writeErr(w http.ResponseWriter, status int, code, msg string) {
	writeJSON(w, status, APIResponse{
		Success: false,
		Error:   &APIError{Code: code, Message: msg},
	})
}

func writeJSON(w http.ResponseWriter, status int, payload any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(payload)
}
