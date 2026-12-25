package bkg

import (
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"

	"pool-station/api/internal/pkg"
)

// Handler exposes HTTP endpoints for the booking module.
type Handler struct {
	svc *Service
}

// NewHandler creates a new booking Handler.
func NewHandler(svc *Service) *Handler {
	return &Handler{svc: svc}
}

// List handles GET /api/v1/bookings.
func (h *Handler) List(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	filter := ListBookingsFilter{
		Status: strings.TrimSpace(q.Get("status")),
	}

	if rawVehicleID := strings.TrimSpace(q.Get("vehicle_id")); rawVehicleID != "" {
		parsed, err := uuid.Parse(rawVehicleID)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_VEHICLE_ID", "Query parameter vehicle_id harus berupa UUID valid")
			return
		}
		filter.VehicleID = &parsed
	}

	if rawFrom := strings.TrimSpace(q.Get("from")); rawFrom != "" {
		parsed, err := time.Parse(time.RFC3339, rawFrom)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_FROM_TIME", "Query parameter from harus berformat RFC3339")
			return
		}
		filter.From = &parsed
	}

	if rawTo := strings.TrimSpace(q.Get("to")); rawTo != "" {
		parsed, err := time.Parse(time.RFC3339, rawTo)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_TO_TIME", "Query parameter to harus berformat RFC3339")
			return
		}
		filter.To = &parsed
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

	items, meta, err := h.svc.ListBookings(r.Context(), filter)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}

	pkg.RespondOK(w, http.StatusOK, "Daftar booking berhasil diambil", items, meta)
}

// Create handles POST /api/v1/bookings.
func (h *Handler) Create(w http.ResponseWriter, r *http.Request) {
	var req CreateBookingRequest
	if err := decodeJSONBody(r, &req, false); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}

	booking, err := h.svc.CreateBooking(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}

	pkg.RespondOK(w, http.StatusCreated, "Booking berhasil dibuat", booking, nil)
}

// CreateEmergency handles POST /api/v1/bookings/emergency (break-glass override).
func (h *Handler) CreateEmergency(w http.ResponseWriter, r *http.Request) {
	var req CreateBookingRequest
	if err := decodeJSONBody(r, &req, false); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}
	req.IsEmergency = true

	booking, err := h.svc.CreateBooking(r.Context(), req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}

	msg := "Booking darurat berhasil dibuat dan dicatat ke audit log"
	if len(booking.PreemptedBookings) > 0 || len(booking.PreemptedDriverAssignments) > 0 {
		msg = "Booking darurat berhasil diterbitkan (Gate Pass QR aktif) dan jadwal bentrok dibatalkan otomatis"
	}
	pkg.RespondOK(w, http.StatusCreated, msg, booking, nil)
}

// ListApprovals handles GET /api/v1/bookings/{id}/approvals.
func (h *Handler) ListApprovals(w http.ResponseWriter, r *http.Request) {
	bookingID, err := parseUUIDParam(r, "id")
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_BOOKING_ID", "Parameter id booking harus berupa UUID valid")
		return
	}

	items, err := h.svc.ListBookingApprovals(r.Context(), bookingID)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}

	pkg.RespondOK(w, http.StatusOK, "Daftar tahapan approval booking berhasil diambil", items, nil)
}

// Approve handles POST /api/v1/bookings/{id}/approve.
func (h *Handler) Approve(w http.ResponseWriter, r *http.Request) {
	bookingID, err := parseUUIDParam(r, "id")
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_BOOKING_ID", "Parameter id booking harus berupa UUID valid")
		return
	}

	var req ApproveBookingRequest
	if err := decodeJSONBody(r, &req, false); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}

	resp, err := h.svc.ApproveBooking(r.Context(), bookingID, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}

	pkg.RespondOK(w, http.StatusOK, "Keputusan approval booking berhasil disimpan", resp, nil)
}

// Dispatch handles PATCH /api/v1/bookings/{id}/dispatch.
func (h *Handler) Dispatch(w http.ResponseWriter, r *http.Request) {
	bookingID, err := parseUUIDParam(r, "id")
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_BOOKING_ID", "Parameter id booking harus berupa UUID valid")
		return
	}

	var req DispatchBookingRequest
	if err := decodeJSONBody(r, &req, false); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}

	resp, err := h.svc.DispatchBooking(r.Context(), bookingID, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}

	pkg.RespondOK(w, http.StatusOK, "Dispatch unit & supir berhasil disimpan", resp, nil)
}

// Cancel handles POST /api/v1/bookings/{id}/cancel.
func (h *Handler) Cancel(w http.ResponseWriter, r *http.Request) {
	bookingID, err := parseUUIDParam(r, "id")
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_BOOKING_ID", "Parameter id booking harus berupa UUID valid")
		return
	}

	var req CancelBookingRequest
	if err := decodeJSONBody(r, &req, true); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}

	booking, err := h.svc.CancelBooking(r.Context(), bookingID, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}

	pkg.RespondOK(w, http.StatusOK, "Booking berhasil dibatalkan", booking, nil)
}

// ReassignVehicle handles POST /api/v1/bookings/{id}/reassign-vehicle.
func (h *Handler) ReassignVehicle(w http.ResponseWriter, r *http.Request) {
	bookingID, err := parseUUIDParam(r, "id")
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_BOOKING_ID", "Parameter id booking harus berupa UUID valid")
		return
	}

	var req ReassignVehicleRequest
	if err := decodeJSONBody(r, &req, false); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}

	resp, err := h.svc.ReassignVehicle(r.Context(), bookingID, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}

	pkg.RespondOK(w, http.StatusOK, "Kendaraan booking berhasil diganti", resp, nil)
}

// Reschedule handles PATCH /api/v1/bookings/{id}/reschedule.
func (h *Handler) Reschedule(w http.ResponseWriter, r *http.Request) {
	bookingID, err := parseUUIDParam(r, "id")
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_BOOKING_ID", "Parameter id booking harus berupa UUID valid")
		return
	}

	var req RescheduleBookingRequest
	if err := decodeJSONBody(r, &req, false); err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_REQUEST_BODY", "Payload JSON tidak valid: "+err.Error())
		return
	}

	booking, err := h.svc.RescheduleBooking(r.Context(), bookingID, req)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}

	pkg.RespondOK(w, http.StatusOK, "Jadwal booking berhasil diperbarui", booking, nil)
}

func parseUUIDParam(r *http.Request, name string) (uuid.UUID, error) {
	return uuid.Parse(strings.TrimSpace(chi.URLParam(r, name)))
}

func decodeJSONBody(r *http.Request, dst any, allowEmpty bool) error {
	dec := json.NewDecoder(r.Body)
	err := dec.Decode(dst)
	if err != nil {
		if allowEmpty && errors.Is(err, io.EOF) {
			return nil
		}
		return err
	}
	return nil
}
