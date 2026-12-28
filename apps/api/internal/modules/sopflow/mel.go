package sopflow

import (
	"context"
	"crypto/rand"
	"database/sql"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"pool-station/api/internal/pkg"
)

// PreflightOpenDefect represents an active ops_issues item blocking/requiring driver acknowledgement.
type PreflightOpenDefect struct {
	ID              uuid.UUID `json:"id"`
	IssueNumber     string    `json:"issue_number"`
	Category        string    `json:"category"`
	Title           string    `json:"title"`
	Description     string    `json:"description,omitempty"`
	Priority        string    `json:"priority"`
	Status          string    `json:"status"`
	IsUnsafeToDrive bool      `json:"is_unsafe_to_drive"`
	PhotoURLs       []string  `json:"photo_urls"`
	CreatedAt       time.Time `json:"created_at"`
}

// PendingRepairVerification represents a resolved issue awaiting driver confirmation after WO completion.
type PendingRepairVerification struct {
	ID              uuid.UUID  `json:"id"`
	IssueNumber     string     `json:"issue_number"`
	Title           string     `json:"title"`
	Category        string     `json:"category"`
	Status          string     `json:"status"`
	ResolutionNotes string     `json:"resolution_notes,omitempty"`
	ResolvedAt      *time.Time `json:"resolved_at,omitempty"`
}

// PreflightContextResponse is returned by GET /api/v1/sop/preflight-context.
type PreflightContextResponse struct {
	TaskKind                   string                      `json:"task_kind,omitempty"`
	TaskID                     *uuid.UUID                  `json:"task_id,omitempty"`
	VehicleID                  *uuid.UUID                  `json:"vehicle_id,omitempty"`
	PlateNumber                string                      `json:"plate_number,omitempty"`
	OpenDefects                []PreflightOpenDefect       `json:"open_defects"`
	ExistingDamagePins         []DamagePin                 `json:"existing_damage_pins"`
	PendingRepairVerifications []PendingRepairVerification `json:"pending_repair_verifications"`
	ActiveWarranties           []VehicleWarrantyInfo       `json:"active_warranties"`
}

// FallbackCloseRequest is the payload for POST /api/v1/reports/trips/{kind}/{id}/fallback-close.
type FallbackCloseRequest struct {
	FallbackCloseReason   string `json:"fallback_close_reason"`
	EndOdometerKM         *int   `json:"end_odometer_km,omitempty"`
	EndFuelPct            *int   `json:"end_fuel_pct,omitempty"`
	EndNotes              string `json:"end_notes,omitempty"`
	DriverClearanceStatus string `json:"driver_clearance_status,omitempty"` // GO | GO_WITH_DEFECT | NO_GO
}

// DriverFatigueItem summarizes 24h rolling work and rest gap for one driver.
type DriverFatigueItem struct {
	DriverID           uuid.UUID `json:"driver_id"`
	DriverName         string    `json:"driver_name"`
	DriverEmployeeID   string    `json:"driver_employee_id"`
	WorkHours24h       float64   `json:"work_hours_24h"`
	RestHoursSinceLast *float64  `json:"rest_hours_since_last,omitempty"`
	FatigueWarning     bool      `json:"fatigue_warning"`
	FatigueReason      string    `json:"fatigue_reason,omitempty"`
}

func validateAndStripDamagePins(pins []DamagePin) (string, error) {
	if len(pins) == 0 {
		return "[]", nil
	}
	urls := make([]string, 0, len(pins))
	cleaned := make([]DamagePin, 0, len(pins))
	nowStr := time.Now().UTC().Format(time.RFC3339)
	for _, p := range pins {
		if strings.TrimSpace(p.PhotoURL) != "" {
			urls = append(urls, p.PhotoURL)
		}
		if strings.TrimSpace(p.ID) == "" {
			p.ID = uuid.NewString()
		}
		v := strings.ToUpper(strings.TrimSpace(p.View))
		switch v {
		case "TOP", "FRONT", "BACK", "LEFT", "RIGHT":
		default:
			v = "TOP"
		}
		p.View = v
		p.Note = strings.TrimSpace(p.Note)
		p.PhotoURL = pkg.StripMediaSignature(strings.TrimSpace(p.PhotoURL))
		if p.CreatedAt == "" {
			p.CreatedAt = nowStr
		}
		cleaned = append(cleaned, p)
	}
	if err := pkg.ValidateNoLocalDeviceMediaPath(urls); err != nil {
		return "", err
	}
	b, _ := json.Marshal(cleaned)
	return string(b), nil
}

func (h *Handler) parseAndSignDamagePins(rawJSON []byte, forceExisting bool) []DamagePin {
	pins := make([]DamagePin, 0)
	if len(rawJSON) == 0 {
		return pins
	}
	_ = json.Unmarshal(rawJSON, &pins)
	for i := range pins {
		if forceExisting {
			pins[i].IsExisting = true
		}
		if strings.TrimSpace(pins[i].PhotoURL) != "" {
			pins[i].PhotoURL = h.signMediaURL(pins[i].PhotoURL, 2*time.Hour)
		}
	}
	return pins
}

func (h *Handler) loadActiveWarrantiesForVehicle(ctx context.Context, tx pgx.Tx, tenantID, vehicleID uuid.UUID) []VehicleWarrantyInfo {
	out := make([]VehicleWarrantyInfo, 0)
	rows, err := tx.Query(ctx, `
		SELECT id, coverage_type, component_category, COALESCE(policy_number, ''),
		       provider_name, valid_from_date::text, valid_until_date::text, valid_until_km
		FROM flt_warranties
		WHERE tenant_id = $1 AND vehicle_id = $2 AND is_active = TRUE AND valid_until_date >= CURRENT_DATE
		ORDER BY valid_until_date ASC
	`, tenantID, vehicleID)
	if err != nil {
		return out
	}
	defer rows.Close()
	for rows.Next() {
		var w VehicleWarrantyInfo
		var km sql.NullInt32
		if sErr := rows.Scan(&w.ID, &w.CoverageType, &w.ComponentCategory, &w.PolicyNumber, &w.ProviderName, &w.ValidFromDate, &w.ValidUntilDate, &km); sErr == nil {
			if km.Valid {
				v := int(km.Int32)
				w.ValidUntilKM = &v
			}
			out = append(out, w)
		}
	}
	return out
}

func loadImpactedBookings48h(ctx context.Context, tx pgx.Tx, tenantID, vehicleID, excludeBookingID uuid.UUID) []ImpactedBookingSummary {
	out := make([]ImpactedBookingSummary, 0)
	rows, err := tx.Query(ctx, `
		SELECT b.id, b.booking_code, b.status::text, u.full_name, b.destination, b.start_time, b.end_time
		FROM bkg_bookings b
		JOIN emp_user u ON u.id = b.requester_id AND u.tenant_id = b.tenant_id
		WHERE b.tenant_id = $1
		  AND b.vehicle_id = $2
		  AND b.id <> $3
		  AND b.status::text IN ('PENDING_APPROVAL', 'APPROVED')
		  AND b.start_time <= NOW() + INTERVAL '48 hours'
		  AND b.end_time >= NOW()
		ORDER BY b.start_time ASC
		LIMIT 20
	`, tenantID, vehicleID, excludeBookingID)
	if err != nil {
		return out
	}
	defer rows.Close()
	for rows.Next() {
		var it ImpactedBookingSummary
		if sErr := rows.Scan(&it.ID, &it.BookingCode, &it.Status, &it.RequesterName, &it.Destination, &it.StartTime, &it.EndTime); sErr == nil {
			out = append(out, it)
		}
	}
	return out
}

func generateMELIssueNumber() string {
	b := make([]byte, 2)
	_, _ = rand.Read(b)
	return fmt.Sprintf("ISS-%s-%s", time.Now().Format("20060102"), strings.ToUpper(hex.EncodeToString(b)))
}

// GetPreflightContext handles GET /api/v1/sop/preflight-context?kind=pool|assignment&id=<uuid>&vehicle_id=<uuid>.
func (h *Handler) GetPreflightContext(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}

	kindRaw := strings.TrimSpace(r.URL.Query().Get("kind"))
	idRaw := strings.TrimSpace(r.URL.Query().Get("id"))
	vehRaw := strings.TrimSpace(r.URL.Query().Get("vehicle_id"))

	resp := PreflightContextResponse{
		OpenDefects:                []PreflightOpenDefect{},
		ExistingDamagePins:         []DamagePin{},
		PendingRepairVerifications: []PendingRepairVerification{},
		ActiveWarranties:           []VehicleWarrantyInfo{},
	}

	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		var vehicleID uuid.UUID
		var assignmentID uuid.UUID

		if kindRaw != "" && idRaw != "" {
			tKind, ok := normalizeTaskKindParam(kindRaw)
			if !ok {
				return errors.New("BAD_REQUEST:kind harus 'pool' atau 'assignment'.")
			}
			parsedID, pErr := uuid.Parse(idRaw)
			if pErr != nil {
				return errors.New("BAD_REQUEST:id harus UUID valid.")
			}
			resp.TaskKind = tKind
			resp.TaskID = &parsedID
			if tKind == "POOL_BOOKING" {
				if qErr := tx.QueryRow(ctx, `
					SELECT b.vehicle_id, v.plate_number
					FROM bkg_bookings b
					JOIN flt_vehicles v ON v.id = b.vehicle_id AND v.tenant_id = b.tenant_id
					WHERE b.tenant_id = $1 AND b.id = $2
				`, tenantID, parsedID).Scan(&vehicleID, &resp.PlateNumber); qErr != nil {
					return errors.New("NOT_FOUND:Booking pool tidak ditemukan.")
				}
			} else {
				assignmentID = parsedID
			}
		} else if vehRaw != "" {
			parsedVeh, pErr := uuid.Parse(vehRaw)
			if pErr != nil {
				return errors.New("BAD_REQUEST:vehicle_id harus UUID valid.")
			}
			vehicleID = parsedVeh
			_ = tx.QueryRow(ctx, `SELECT plate_number FROM flt_vehicles WHERE tenant_id = $1 AND id = $2`, tenantID, vehicleID).Scan(&resp.PlateNumber)
		}

		if vehicleID != uuid.Nil {
			resp.VehicleID = &vehicleID

			// 1. Open defects
			dRows, dErr := tx.Query(ctx, `
				SELECT id, issue_number, category, title, COALESCE(description, ''),
				       priority, status, COALESCE(is_unsafe_to_drive, FALSE),
				       COALESCE(photo_urls, '[]'::jsonb), created_at
				FROM ops_issues
				WHERE tenant_id = $1 AND vehicle_id = $2 AND status IN ('OPEN', 'TRIAGED', 'IN_WORK_ORDER')
				ORDER BY CASE priority WHEN 'CRITICAL' THEN 1 WHEN 'HIGH' THEN 2 WHEN 'MEDIUM' THEN 3 ELSE 4 END, created_at DESC
				LIMIT 20
			`, tenantID, vehicleID)
			if dErr == nil {
				for dRows.Next() {
					var d PreflightOpenDefect
					var rawPhotos []byte
					if sErr := dRows.Scan(&d.ID, &d.IssueNumber, &d.Category, &d.Title, &d.Description, &d.Priority, &d.Status, &d.IsUnsafeToDrive, &rawPhotos, &d.CreatedAt); sErr == nil {
						photos := []string{}
						if len(rawPhotos) > 0 {
							_ = json.Unmarshal(rawPhotos, &photos)
						}
						for i := range photos {
							photos[i] = h.signMediaURL(photos[i], 2*time.Hour)
						}
						d.PhotoURLs = photos
						resp.OpenDefects = append(resp.OpenDefects, d)
					}
				}
				dRows.Close()
			}

			// 2. Existing damage pins from the most recent workflow of this vehicle
			var rawPins []byte
			if qErr := tx.QueryRow(ctx, `
				SELECT CASE
					WHEN jsonb_array_length(COALESCE(w.postflight_damage_pins, '[]'::jsonb)) > 0 THEN w.postflight_damage_pins
					ELSE COALESCE(w.preflight_damage_pins, '[]'::jsonb)
				END
				FROM bkg_sop_workflows w
				JOIN bkg_bookings b ON b.id = w.booking_id AND b.tenant_id = w.tenant_id
				WHERE w.tenant_id = $1
				  AND b.vehicle_id = $2
				  AND (jsonb_array_length(COALESCE(w.postflight_damage_pins, '[]'::jsonb)) > 0
				       OR jsonb_array_length(COALESCE(w.preflight_damage_pins, '[]'::jsonb)) > 0)
				ORDER BY COALESCE(w.post_checkin_completed_at, w.pre_checkout_completed_at, w.updated_at) DESC
				LIMIT 1
			`, tenantID, vehicleID).Scan(&rawPins); qErr == nil && len(rawPins) > 0 {
				resp.ExistingDamagePins = h.parseAndSignDamagePins(rawPins, true)
			}

			// 3. Pending post-WO repair verifications (resolved within last 30 days, unverified by driver)
			vRows, vErr := tx.Query(ctx, `
				SELECT id, issue_number, title, category, status, COALESCE(resolution_notes, ''), resolved_at
				FROM ops_issues
				WHERE tenant_id = $1
				  AND vehicle_id = $2
				  AND status IN ('RESOLVED', 'CLOSED')
				  AND driver_verified_at IS NULL
				  AND COALESCE(resolved_at, updated_at) >= NOW() - INTERVAL '30 days'
				ORDER BY COALESCE(resolved_at, updated_at) DESC
				LIMIT 10
			`, tenantID, vehicleID)
			if vErr == nil {
				for vRows.Next() {
					var pv PendingRepairVerification
					var resAt sql.NullTime
					if sErr := vRows.Scan(&pv.ID, &pv.IssueNumber, &pv.Title, &pv.Category, &pv.Status, &pv.ResolutionNotes, &resAt); sErr == nil {
						if resAt.Valid {
							t := resAt.Time
							pv.ResolvedAt = &t
						}
						resp.PendingRepairVerifications = append(resp.PendingRepairVerifications, pv)
					}
				}
				vRows.Close()
			}

			// 4. Active warranties
			resp.ActiveWarranties = h.loadActiveWarrantiesForVehicle(ctx, tx, tenantID, vehicleID)
		} else if assignmentID != uuid.Nil {
			// For Non-Pool Direksi assignment, fetch latest damage pins from the same driver's last completed assignment
			var rawPins []byte
			if qErr := tx.QueryRow(ctx, `
				SELECT CASE
					WHEN jsonb_array_length(COALESCE(prev.postflight_damage_pins, '[]'::jsonb)) > 0 THEN prev.postflight_damage_pins
					ELSE COALESCE(prev.preflight_damage_pins, '[]'::jsonb)
				END
				FROM bkg_driver_assignments cur
				JOIN bkg_driver_assignments prev
					ON prev.tenant_id = cur.tenant_id
				   AND prev.driver_id = cur.driver_id
				   AND prev.vehicle_note = cur.vehicle_note
				   AND prev.id <> cur.id
				WHERE cur.tenant_id = $1
				  AND cur.id = $2
				  AND (jsonb_array_length(COALESCE(prev.postflight_damage_pins, '[]'::jsonb)) > 0
				       OR jsonb_array_length(COALESCE(prev.preflight_damage_pins, '[]'::jsonb)) > 0)
				ORDER BY COALESCE(prev.actual_completed_at, prev.actual_started_at, prev.updated_at) DESC
				LIMIT 1
			`, tenantID, assignmentID).Scan(&rawPins); qErr == nil && len(rawPins) > 0 {
				resp.ExistingDamagePins = h.parseAndSignDamagePins(rawPins, true)
			}
		}
		return nil
	})
	if err != nil {
		msg := err.Error()
		switch {
		case strings.HasPrefix(msg, "BAD_REQUEST:"):
			writeErr(w, http.StatusBadRequest, "INVALID_PARAM", strings.TrimPrefix(msg, "BAD_REQUEST:"))
		case strings.HasPrefix(msg, "NOT_FOUND:"):
			writeErr(w, http.StatusNotFound, "NOT_FOUND", strings.TrimPrefix(msg, "NOT_FOUND:"))
		default:
			writeErr(w, http.StatusInternalServerError, "PREFLIGHT_CONTEXT_FAILED", msg)
		}
		return
	}

	writeOK(w, http.StatusOK, "Konteks Pre-Flight berhasil dimuat.", resp)
}

// FallbackCloseTrip handles POST /api/v1/reports/trips/{kind}/{id}/fallback-close.
// Emergency closure by ADMIN_GA / SUPER_ADMIN / SECURITY when the driver's phone battery dies (0%).
func (h *Handler) FallbackCloseTrip(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	actorID, role, platform := actorFromReq(r)
	upperRole := strings.ToUpper(strings.TrimSpace(role))
	if upperRole != "ADMIN_GA" && upperRole != "SUPER_ADMIN" && upperRole != "SECURITY" {
		writeErr(w, http.StatusForbidden, "FORBIDDEN", "Hanya ADMIN_GA, SUPER_ADMIN, atau SECURITY yang dapat melakukan Tutup Darurat (Fallback Close).")
		return
	}
	taskKind, ok := normalizeTaskKindParam(chi.URLParam(r, "kind"))
	if !ok {
		writeErr(w, http.StatusBadRequest, "INVALID_TASK_KIND", "kind harus 'pool' atau 'assignment'.")
		return
	}
	taskID, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_TASK_ID", "UUID perjalanan tidak valid.")
		return
	}

	var req FallbackCloseRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_JSON", "Payload fallback close tidak valid.")
		return
	}
	reason := strings.TrimSpace(req.FallbackCloseReason)
	if len(reason) < 5 {
		writeErr(w, http.StatusUnprocessableEntity, "REASON_REQUIRED", "Alasan Tutup Darurat wajib diisi minimal 5 karakter.")
		return
	}
	clearance := strings.ToUpper(strings.TrimSpace(req.DriverClearanceStatus))
	if clearance == "" {
		clearance = "GO"
	}
	switch clearance {
	case "GO", "GO_WITH_DEFECT", "NO_GO":
	default:
		writeErr(w, http.StatusUnprocessableEntity, "INVALID_CLEARANCE_STATUS", "driver_clearance_status harus GO, GO_WITH_DEFECT, atau NO_GO.")
		return
	}

	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		if taskKind == "POOL_BOOKING" {
			var status, bookingCode, plateNumber string
			var vehicleID uuid.UUID
			qErr := tx.QueryRow(ctx, `
				SELECT b.status::text, b.booking_code, b.vehicle_id, v.plate_number
				FROM bkg_bookings b
				JOIN flt_vehicles v ON v.id = b.vehicle_id AND v.tenant_id = b.tenant_id
				WHERE b.tenant_id = $1 AND b.id = $2
				FOR UPDATE OF b
			`, tenantID, taskID).Scan(&status, &bookingCode, &vehicleID, &plateNumber)
			if qErr != nil {
				return errors.New("NOT_FOUND:Booking pool tidak ditemukan.")
			}
			if status != "CHECKED_OUT" && status != "APPROVED" {
				return fmt.Errorf("CONFLICT:Booking berstatus %s tidak dapat ditutup darurat.", status)
			}

			if _, err := tx.Exec(ctx, `UPDATE bkg_bookings SET status = 'COMPLETED', updated_at = NOW() WHERE tenant_id = $1 AND id = $2`, tenantID, taskID); err != nil {
				return err
			}

			endNotes := strings.TrimSpace(req.EndNotes)
			_, err := tx.Exec(ctx, `
				INSERT INTO bkg_sop_workflows (
					tenant_id, booking_id, sop_stage,
					post_checkin_by, post_checkin_completed_at,
					post_checkin_odometer_km, post_checkin_fuel_pct, post_checkin_notes,
					keys_returned_at, keys_received_by,
					driver_clearance_status, closed_by_fallback_user_id, fallback_close_reason,
					updated_at
				) VALUES (
					$1, $2, 'COMPLETED',
					$3, NOW(),
					$4, $5, NULLIF($6, ''),
					NOW(), $3,
					$7, $3, $8,
					NOW()
				)
				ON CONFLICT (tenant_id, booking_id) DO UPDATE SET
					sop_stage = 'COMPLETED',
					post_checkin_by = COALESCE(bkg_sop_workflows.post_checkin_by, EXCLUDED.post_checkin_by),
					post_checkin_completed_at = COALESCE(bkg_sop_workflows.post_checkin_completed_at, NOW()),
					post_checkin_odometer_km = COALESCE(EXCLUDED.post_checkin_odometer_km, bkg_sop_workflows.post_checkin_odometer_km),
					post_checkin_fuel_pct = COALESCE(EXCLUDED.post_checkin_fuel_pct, bkg_sop_workflows.post_checkin_fuel_pct),
					post_checkin_notes = COALESCE(NULLIF(EXCLUDED.post_checkin_notes, ''), bkg_sop_workflows.post_checkin_notes),
					keys_returned_at = COALESCE(bkg_sop_workflows.keys_returned_at, NOW()),
					keys_received_by = COALESCE(bkg_sop_workflows.keys_received_by, EXCLUDED.keys_received_by),
					driver_clearance_status = EXCLUDED.driver_clearance_status,
					closed_by_fallback_user_id = EXCLUDED.closed_by_fallback_user_id,
					fallback_close_reason = EXCLUDED.fallback_close_reason,
					updated_at = NOW()
			`, tenantID, taskID, actorID, req.EndOdometerKM, req.EndFuelPct, endNotes, clearance, reason)
			if err != nil {
				return err
			}

			vehStatus := "AVAILABLE"
			if clearance == "NO_GO" {
				vehStatus = "MAINTENANCE"
			}
			if req.EndOdometerKM != nil && *req.EndOdometerKM > 0 {
				_, _ = tx.Exec(ctx, `UPDATE flt_vehicles SET status = $3, current_odometer_km = GREATEST(current_odometer_km, $4), updated_at = NOW() WHERE tenant_id = $1 AND id = $2`, tenantID, vehicleID, vehStatus, *req.EndOdometerKM)
			} else {
				_, _ = tx.Exec(ctx, `UPDATE flt_vehicles SET status = $3, updated_at = NOW() WHERE tenant_id = $1 AND id = $2`, tenantID, vehicleID, vehStatus)
			}

			if clearance == "NO_GO" || clearance == "GO_WITH_DEFECT" {
				_, _, _ = h.createIssueForPostFlightMEL(ctx, tx, tenantID, vehicleID, &taskID, actorID, plateNumber, clearance, endNotes, reason, req.EndOdometerKM, []string{})
			}

			writeAuditLog(ctx, tx, tenantID, "USER", actorID, role, "BOOKING", "TRIP_FALLBACK_CLOSED", "bkg_bookings", taskID.String(), map[string]any{
				"booking_code":            bookingCode,
				"driver_clearance_status": clearance,
				"end_odometer_km":         req.EndOdometerKM,
				"end_fuel_pct":            req.EndFuelPct,
				"fallback_close_reason":   reason,
			}, reason, platform)
		} else {
			var status, code string
			qErr := tx.QueryRow(ctx, `
				SELECT status, assignment_code
				FROM bkg_driver_assignments
				WHERE tenant_id = $1 AND id = $2
				FOR UPDATE
			`, tenantID, taskID).Scan(&status, &code)
			if qErr != nil {
				return errors.New("NOT_FOUND:Penugasan supir tidak ditemukan.")
			}
			if status != "IN_PROGRESS" && status != "SCHEDULED" {
				return fmt.Errorf("CONFLICT:Penugasan berstatus %s tidak dapat ditutup darurat.", status)
			}
			endNotes := strings.TrimSpace(req.EndNotes)
			_, err := tx.Exec(ctx, `
				UPDATE bkg_driver_assignments
				SET status = 'COMPLETED',
				    actual_completed_at = COALESCE(actual_completed_at, NOW()),
				    end_odometer_km = COALESCE($3, end_odometer_km),
				    end_fuel_pct = COALESCE($4, end_fuel_pct),
				    end_notes = COALESCE(NULLIF($5, ''), end_notes),
				    driver_clearance_status = $6,
				    closed_by_fallback_user_id = $7,
				    fallback_close_reason = $8,
				    updated_at = NOW()
				WHERE tenant_id = $1 AND id = $2
			`, tenantID, taskID, req.EndOdometerKM, req.EndFuelPct, endNotes, clearance, actorID, reason)
			if err != nil {
				return err
			}
			writeAuditLog(ctx, tx, tenantID, "USER", actorID, role, "BOOKING", "TRIP_FALLBACK_CLOSED", "bkg_driver_assignments", taskID.String(), map[string]any{
				"assignment_code":         code,
				"driver_clearance_status": clearance,
				"end_odometer_km":         req.EndOdometerKM,
				"end_fuel_pct":            req.EndFuelPct,
				"fallback_close_reason":   reason,
			}, reason, platform)
		}
		return nil
	})
	if err != nil {
		msg := err.Error()
		switch {
		case strings.HasPrefix(msg, "NOT_FOUND:"):
			writeErr(w, http.StatusNotFound, "TRIP_NOT_FOUND", strings.TrimPrefix(msg, "NOT_FOUND:"))
		case strings.HasPrefix(msg, "CONFLICT:"):
			writeErr(w, http.StatusConflict, "INVALID_STATUS", strings.TrimPrefix(msg, "CONFLICT:"))
		default:
			writeErr(w, http.StatusInternalServerError, "FALLBACK_CLOSE_FAILED", msg)
		}
		return
	}

	h.publishEvent(tenantID, "handover.fallback_closed", map[string]any{
		"task_kind": taskKind,
		"task_id":   taskID,
		"clearance": clearance,
	})
	// Reuse GetTripFlightDossier response format by delegating directly.
	h.GetTripFlightDossier(w, r)
}

func (h *Handler) createIssueForPostFlightMEL(
	ctx context.Context,
	tx pgx.Tx,
	tenantID, vehicleID uuid.UUID,
	bookingID, reportedBy *uuid.UUID,
	plateNumber, clearance, notes, fallbackReason string,
	odometerKM *int,
	strippedPhotos []string,
) (*uuid.UUID, string, error) {
	if clearance != "GO_WITH_DEFECT" && clearance != "NO_GO" {
		return nil, "", nil
	}
	priority := "MEDIUM"
	unsafe := false
	titlePrefix := "Temuan Post-Flight"
	if clearance == "NO_GO" {
		priority = "CRITICAL"
		unsafe = true
		titlePrefix = "MEL NO-GO — Unit Dikunci"
	}
	desc := strings.TrimSpace(notes)
	if fallbackReason != "" {
		if desc != "" {
			desc += "\n"
		}
		desc += "Fallback Close: " + fallbackReason
	}
	if desc == "" {
		desc = fmt.Sprintf("Status MEL %s dilaporkan saat penutupan perjalanan.", clearance)
	}
	title := fmt.Sprintf("%s · %s", titlePrefix, strings.TrimSpace(plateNumber))
	if len(title) > 175 {
		title = title[:175]
	}
	if strippedPhotos == nil {
		strippedPhotos = []string{}
	}
	rawPhotos, _ := json.Marshal(strippedPhotos)
	issueNo := generateMELIssueNumber()
	var issueID uuid.UUID
	err := tx.QueryRow(ctx, `
		INSERT INTO ops_issues (
			tenant_id, issue_number, vehicle_id, booking_id, source, category,
			title, description, priority, is_unsafe_to_drive, status,
			odometer_km, photo_urls, reported_by
		) VALUES (
			$1, $2, $3, $4, 'DRIVER_REPORT', 'MECHANICAL',
			$5, $6, $7, $8, 'OPEN',
			$9, $10::jsonb, $11
		)
		RETURNING id
	`, tenantID, issueNo, vehicleID, bookingID, title, desc, priority, unsafe, odometerKM, string(rawPhotos), reportedBy).Scan(&issueID)
	if err != nil {
		return nil, "", err
	}
	return &issueID, issueNo, nil
}

func computeDriverFatigueMap(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, now time.Time) map[uuid.UUID]DriverFatigueItem {
	type tripSpan struct {
		driverID   uuid.UUID
		driverName string
		empID      string
		start      time.Time
		end        time.Time
		completed  bool
	}
	spans := make([]tripSpan, 0)
	cutoff := now.Add(-48 * time.Hour)

	pRows, pErr := tx.Query(ctx, `
		SELECT d.id, du.full_name, du.employee_id,
		       COALESCE(w.gate_checkout_at, w.pre_checkout_completed_at, b.start_time),
		       COALESCE(w.keys_returned_at, w.gate_returned_at, w.post_checkin_completed_at, b.end_time),
		       b.status::text IN ('COMPLETED', 'CHECKED_IN')
		FROM bkg_bookings b
		JOIN emp_driver d ON d.id = b.internal_driver_id AND d.tenant_id = b.tenant_id
		JOIN emp_user du ON du.id = d.user_id AND du.tenant_id = b.tenant_id
		LEFT JOIN bkg_sop_workflows w ON w.booking_id = b.id AND w.tenant_id = b.tenant_id
		WHERE b.tenant_id = $1
		  AND b.driver_mode = 'INTERNAL_DRIVER'
		  AND b.status::text IN ('CHECKED_OUT', 'COMPLETED', 'CHECKED_IN')
		  AND COALESCE(w.keys_returned_at, w.gate_returned_at, b.end_time) >= $2
	`, tenantID, cutoff)
	if pErr == nil {
		for pRows.Next() {
			var sp tripSpan
			if sErr := pRows.Scan(&sp.driverID, &sp.driverName, &sp.empID, &sp.start, &sp.end, &sp.completed); sErr == nil {
				spans = append(spans, sp)
			}
		}
		pRows.Close()
	}

	aRows, aErr := tx.Query(ctx, `
		SELECT d.id, du.full_name, du.employee_id,
		       COALESCE(da.gate_checkout_at, da.actual_started_at, da.start_time),
		       COALESCE(da.actual_completed_at, da.gate_returned_at, da.end_time),
		       da.status = 'COMPLETED'
		FROM bkg_driver_assignments da
		JOIN emp_driver d ON d.id = da.driver_id AND d.tenant_id = da.tenant_id
		JOIN emp_user du ON du.id = d.user_id AND du.tenant_id = da.tenant_id
		WHERE da.tenant_id = $1
		  AND da.status IN ('IN_PROGRESS', 'COMPLETED')
		  AND COALESCE(da.actual_completed_at, da.gate_returned_at, da.end_time) >= $2
	`, tenantID, cutoff)
	if aErr == nil {
		for aRows.Next() {
			var sp tripSpan
			if sErr := aRows.Scan(&sp.driverID, &sp.driverName, &sp.empID, &sp.start, &sp.end, &sp.completed); sErr == nil {
				spans = append(spans, sp)
			}
		}
		aRows.Close()
	}

	type acc struct {
		name      string
		empID     string
		workMin24 int
		lastEnd   *time.Time
	}
	byDriver := make(map[uuid.UUID]*acc)
	win24 := now.Add(-24 * time.Hour)

	for _, sp := range spans {
		a, ok := byDriver[sp.driverID]
		if !ok {
			a = &acc{name: sp.driverName, empID: sp.empID}
			byDriver[sp.driverID] = a
		}
		effStart := sp.start
		effEnd := sp.end
		if !sp.completed && effEnd.After(now) {
			effEnd = now
		}
		if effStart.Before(win24) {
			effStart = win24
		}
		if effEnd.After(effStart) {
			mins := int(effEnd.Sub(effStart).Minutes())
			if mins > 0 && mins <= 24*60 {
				a.workMin24 += mins
			}
		}
		if sp.completed && !sp.end.After(now) {
			if a.lastEnd == nil || sp.end.After(*a.lastEnd) {
				t := sp.end
				a.lastEnd = &t
			}
		}
	}

	out := make(map[uuid.UUID]DriverFatigueItem, len(byDriver))
	for id, a := range byDriver {
		var restHrs *float64
		if a.lastEnd != nil {
			h := now.Sub(*a.lastEnd).Hours()
			if h < 0 {
				h = 0
			}
			restHrs = &h
		}
		f := pkg.EvaluateDriverFatigue(a.workMin24, restHrs)
		out[id] = DriverFatigueItem{
			DriverID:           id,
			DriverName:         a.name,
			DriverEmployeeID:   a.empID,
			WorkHours24h:       f.WorkHours24h,
			RestHoursSinceLast: f.RestHoursSinceLast,
			FatigueWarning:     f.FatigueWarning,
			FatigueReason:      f.FatigueReason,
		}
	}
	return out
}

// GetDriversFatigueSummary handles GET /api/v1/drivers/fatigue-summary.
func (h *Handler) GetDriversFatigueSummary(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	now := time.Now().UTC()
	var items []DriverFatigueItem
	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		fMap := computeDriverFatigueMap(ctx, tx, tenantID, now)
		items = make([]DriverFatigueItem, 0, len(fMap))
		for _, v := range fMap {
			items = append(items, v)
		}
		return nil
	})
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "FATIGUE_SUMMARY_FAILED", err.Error())
		return
	}
	writeOK(w, http.StatusOK, "Ringkasan kelelahan supir (Fatigue Guard) berhasil dimuat.", map[string]any{
		"server_now": now,
		"items":      items,
	})
}

func (h *Handler) updateWorkflowTelemetryStep(
	ctx context.Context,
	tx pgx.Tx,
	tenantID uuid.UUID,
	bookingID uuid.UUID,
	speedKMH float64,
	batteryPct *int,
	isCharging *bool,
	isMock *bool,
	recordedAt time.Time,
	actorID *uuid.UUID,
	role, platform string,
) {
	var (
		prevPointAt   sql.NullTime
		prevBat       sql.NullInt32
		prevChg       sql.NullBool
		prevMove      int
		prevStandby   int
		prevLoss      bool
		tripStartTime sql.NullTime
	)
	if qErr := tx.QueryRow(ctx, `
		SELECT w.last_telemetry_point_at, w.last_device_battery_pct, w.last_device_is_charging,
		       COALESCE(w.moving_duration_sec, 0), COALESCE(w.standby_duration_sec, 0),
		       COALESCE(w.battery_loss_detected, FALSE),
		       COALESCE(w.gate_checkout_at, w.pre_checkout_completed_at, b.start_time)
		FROM bkg_bookings b
		LEFT JOIN bkg_sop_workflows w ON w.booking_id = b.id AND w.tenant_id = b.tenant_id
		WHERE b.tenant_id = $1 AND b.id = $2
	`, tenantID, bookingID).Scan(&prevPointAt, &prevBat, &prevChg, &prevMove, &prevStandby, &prevLoss, &tripStartTime); qErr != nil {
		return
	}
	var pAt *time.Time
	if prevPointAt.Valid {
		t := prevPointAt.Time
		pAt = &t
	}
	var pBat *int
	if prevBat.Valid {
		v := int(prevBat.Int32)
		pBat = &v
	}
	var pChg *bool
	if prevChg.Valid {
		b := prevChg.Bool
		pChg = &b
	}
	start := recordedAt
	if tripStartTime.Valid {
		start = tripStartTime.Time
	}
	spd := speedKMH
	step := pkg.ComputeTelemetryStep(pkg.TelemetryStepInput{
		TripStartAt:     start,
		PrevPointAt:     pAt,
		PrevBatteryPct:  pBat,
		PrevIsCharging:  pChg,
		PrevMovingSec:   prevMove,
		PrevStandbySec:  prevStandby,
		PrevBatteryLoss: prevLoss,
		RecordedAt:      recordedAt,
		SpeedKMH:        &spd,
		NewBatteryPct:   batteryPct,
		NewIsCharging:   isCharging,
	})
	_, _ = tx.Exec(ctx, `
		UPDATE bkg_sop_workflows
		SET moving_duration_sec = $3,
		    standby_duration_sec = $4,
		    telemetry_coverage_pct = $5,
		    last_device_battery_pct = $6,
		    last_device_is_charging = $7,
		    battery_loss_detected = $8,
		    last_telemetry_point_at = $9,
		    last_telemetry_at = NOW(),
		    updated_at = NOW()
		WHERE tenant_id = $1 AND booking_id = $2
	`, tenantID, bookingID, step.MovingDurationSec, step.StandbyDurationSec, step.TelemetryCoveragePct,
		step.LastBatteryPct, step.LastIsCharging, step.BatteryLossDetected, step.LastPointAt)
	if isMock != nil && *isMock {
		writeAuditLog(ctx, tx, tenantID, "USER", actorID, role, "GEOFENCE", "MOCK_LOCATION_DETECTED", "bkg_bookings", bookingID.String(), map[string]any{
			"speed_kmh":     speedKMH,
			"battery_level": batteryPct,
			"recorded_at":   recordedAt,
		}, "Deteksi indikasi fake/mock GPS dari perangkat supir", platform)
	}
}
