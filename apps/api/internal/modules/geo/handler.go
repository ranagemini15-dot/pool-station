package geo

import (
	"encoding/json"
	"io"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"pool-station/api/internal/pkg"
)

// Handler exposes HTTP endpoints for the geo module.
type Handler struct {
	svc *Service
}

// NewHandler creates a new geo Handler.
func NewHandler(svc *Service) *Handler {
	return &Handler{svc: svc}
}

// ListGeofences handles GET /api/v1/geofences.
func (h *Handler) ListGeofences(w http.ResponseWriter, r *http.Request) {
	items, err := h.svc.ListGeofences(r.Context())
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar zona geofence berhasil diambil", items, nil)
}

// CreateGeofence handles POST /api/v1/geofences.
func (h *Handler) CreateGeofence(w http.ResponseWriter, r *http.Request) {
	var req CreateGeofenceRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	g, err := h.svc.CreateGeofence(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusCreated, "Zona geofence berhasil ditambahkan", g, nil)
}

// IngestTelemetry handles POST /api/v1/telemetry/ingest (single point or batch {"points": [...]}).
func (h *Handler) IngestTelemetry(w http.ResponseWriter, r *http.Request) {
	bodyBytes, err := io.ReadAll(io.LimitReader(r.Body, 2<<20))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Gagal membaca body telemetry: "+err.Error())
		return
	}

	var batchCheck struct {
		Points []TelemetryBatchPoint `json:"points"`
	}
	if err := json.Unmarshal(bodyBytes, &batchCheck); err == nil && batchCheck.Points != nil {
		count, err := h.svc.IngestTelemetryBatch(r.Context(), batchCheck.Points)
		if err != nil {
			pkg.HandleError(w, err)
			return
		}
		pkg.RespondOK(w, http.StatusOK, "Batch telemetry GPS berhasil disinkronkan", map[string]any{
			"ingested": count,
		}, nil)
		return
	}

	var req TelemetryIngestRequest
	if err := json.Unmarshal(bodyBytes, &req); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	loc, alert, err := h.svc.IngestTelemetry(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	data := map[string]any{
		"telemetry": loc,
	}
	if alert != nil {
		data["geofence_alert"] = alert
	}
	pkg.RespondOK(w, http.StatusAccepted, "Data telemetry GPS berhasil diterima", data, nil)
}

// GetVehicleLocation handles GET /api/v1/vehicles/{id}/location.
func (h *Handler) GetVehicleLocation(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_VEHICLE_ID", "Parameter id kendaraan harus berupa UUID valid")
		return
	}
	q := r.URL.Query()
	var from, to *time.Time
	if rawFrom := strings.TrimSpace(q.Get("from")); rawFrom != "" {
		parsed, err := time.Parse(time.RFC3339, rawFrom)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_FROM_TIME", "Query parameter from harus berformat RFC3339")
			return
		}
		from = &parsed
	}
	if rawTo := strings.TrimSpace(q.Get("to")); rawTo != "" {
		parsed, err := time.Parse(time.RFC3339, rawTo)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_TO_TIME", "Query parameter to harus berformat RFC3339")
			return
		}
		to = &parsed
	}
	limit := 100
	if rawLimit := strings.TrimSpace(q.Get("limit")); rawLimit != "" {
		parsed, err := strconv.Atoi(rawLimit)
		if err != nil || parsed <= 0 {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_LIMIT", "Query parameter limit harus bilangan bulat positif")
			return
		}
		limit = parsed
	}

	res, err := h.svc.GetVehicleLocation(r.Context(), id, from, to, limit)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Lokasi kendaraan berhasil diambil", res, nil)
}

// ListAlerts handles GET /api/v1/geofence-alerts.
func (h *Handler) ListAlerts(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	filter := ListAlertsFilter{
		AlertType: strings.TrimSpace(q.Get("alert_type")),
		Page:      1,
		Limit:     20,
	}
	if rawVeh := strings.TrimSpace(q.Get("vehicle_id")); rawVeh != "" {
		parsed, err := uuid.Parse(rawVeh)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_VEHICLE_ID", "Query parameter vehicle_id harus berupa UUID valid")
			return
		}
		filter.VehicleID = &parsed
	}
	if rawUnack := strings.TrimSpace(q.Get("unacknowledged")); rawUnack != "" {
		parsed, err := strconv.ParseBool(rawUnack)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_FILTER", "Query parameter unacknowledged harus true atau false")
			return
		}
		filter.Unacknowledged = &parsed
	}
	if p, err := strconv.Atoi(strings.TrimSpace(q.Get("page"))); err == nil && p > 0 {
		filter.Page = p
	}
	if l, err := strconv.Atoi(strings.TrimSpace(q.Get("limit"))); err == nil && l > 0 {
		filter.Limit = l
	}

	items, meta, err := h.svc.ListAlerts(r.Context(), filter)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Daftar alert geofence berhasil diambil", items, meta)
}

// AcknowledgeAlert handles POST /api/v1/geofence-alerts/{id}/acknowledge.
func (h *Handler) AcknowledgeAlert(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ALERT_ID", "Parameter id alert harus berupa UUID valid")
		return
	}
	alert, err := h.svc.AcknowledgeAlert(r.Context(), id)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Alert geofence berhasil dikonfirmasi (acknowledged)", alert, nil)
}

// GetTrackingConfig handles GET /api/v1/geo/tracking-config?vehicle_id=...&driver_mode=...
func (h *Handler) GetTrackingConfig(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	var vehicleID *uuid.UUID
	if rawVeh := strings.TrimSpace(q.Get("vehicle_id")); rawVeh != "" {
		parsed, err := uuid.Parse(rawVeh)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_VEHICLE_ID", "Query parameter vehicle_id harus berupa UUID valid")
			return
		}
		vehicleID = &parsed
	}
	driverMode := strings.TrimSpace(q.Get("driver_mode"))
	cfg, err := h.svc.GetTrackingConfig(r.Context(), vehicleID, driverMode)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Konfigurasi pelacakan GPS efektif berhasil dimuat", cfg, nil)
}
