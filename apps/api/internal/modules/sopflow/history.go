package sopflow

import (
	"database/sql"
	"net/http"
	"sort"
	"strconv"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

// DriverJobHistoryItem represents a completed/cancelled trip or non-pool assignment done by a driver.
type DriverJobHistoryItem struct {
	TaskKind            string     `json:"task_kind"` // POOL_BOOKING | DRIVER_ASSIGNMENT
	TaskID              uuid.UUID  `json:"task_id"`
	TaskCode            string     `json:"task_code"`
	Status              string     `json:"status"`
	DriverID            uuid.UUID  `json:"driver_id"`
	DriverName          string     `json:"driver_name"`
	DriverEmployeeID    string     `json:"driver_employee_id"`
	RequesterName       string     `json:"requester_name"`
	RequesterDepartment string     `json:"requester_department,omitempty"`
	VehicleLabel        string     `json:"vehicle_label"`
	PlateNumber         string     `json:"plate_number,omitempty"`
	Destination         string     `json:"destination"`
	StartTime           time.Time  `json:"start_time"`
	EndTime             time.Time  `json:"end_time"`
	ActualStartAt       *time.Time `json:"actual_start_at,omitempty"`
	ActualEndAt         *time.Time `json:"actual_end_at,omitempty"`
	StartOdometerKM     *int       `json:"start_odometer_km,omitempty"`
	EndOdometerKM       *int       `json:"end_odometer_km,omitempty"`
	DistanceKM          *int       `json:"distance_km,omitempty"`
	DurationMinutes     *int       `json:"duration_minutes,omitempty"`
	CompletedAt         time.Time  `json:"completed_at"`
}

// DriverJobHistorySummary aggregates completed job statistics for the filtered driver scope.
type DriverJobHistorySummary struct {
	TotalCompleted       int `json:"total_completed"`
	TotalCancelled       int `json:"total_cancelled"`
	PoolTrips            int `json:"pool_trips"`
	NonPoolTrips         int `json:"non_pool_trips"`
	TotalDistanceKM      int `json:"total_distance_km"`
	TotalDurationMinutes int `json:"total_duration_minutes"`
}

// ListDriverJobHistory handles GET /api/v1/driver/history.
func (h *Handler) ListDriverJobHistory(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	actorID, role, _ := actorFromReq(r)
	if actorID == nil {
		writeErr(w, http.StatusUnauthorized, "UNAUTHORIZED", "Identitas pengguna wajib diisi.")
		return
	}

	upperRole := strings.ToUpper(strings.TrimSpace(role))
	isAdmin := upperRole == "ADMIN_GA" || upperRole == "SUPER_ADMIN"

	statusFilter := strings.ToUpper(strings.TrimSpace(r.URL.Query().Get("status")))
	switch statusFilter {
	case "", "ALL", "COMPLETED", "CANCELLED":
	default:
		writeErr(w, http.StatusBadRequest, "INVALID_STATUS", "status harus ALL, COMPLETED, atau CANCELLED.")
		return
	}

	limit := 60
	if raw := strings.TrimSpace(r.URL.Query().Get("limit")); raw != "" {
		if n, e := strconv.Atoi(raw); e == nil && n > 0 {
			if n > 200 {
				n = 200
			}
			limit = n
		}
	}

	var filterDriverID *uuid.UUID
	if rawDrv := strings.TrimSpace(r.URL.Query().Get("driver_id")); rawDrv != "" {
		parsed, e := uuid.Parse(rawDrv)
		if e != nil {
			writeErr(w, http.StatusBadRequest, "INVALID_DRIVER_ID", "driver_id harus berupa UUID valid.")
			return
		}
		if isAdmin {
			filterDriverID = &parsed
		}
	}

	items := make([]DriverJobHistoryItem, 0)
	summary := DriverJobHistorySummary{}

	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		// 1. Completed / Cancelled Pool Bookings with internal driver
		poolWhere := `b.tenant_id = $1 AND b.driver_mode = 'INTERNAL_DRIVER' AND b.internal_driver_id IS NOT NULL`
		switch statusFilter {
		case "COMPLETED":
			poolWhere += ` AND b.status::text IN ('COMPLETED', 'CHECKED_IN')`
		case "CANCELLED":
			poolWhere += ` AND b.status::text IN ('CANCELLED', 'REJECTED', 'AUTO_RELEASED')`
		default:
			poolWhere += ` AND b.status::text IN ('COMPLETED', 'CHECKED_IN', 'CANCELLED', 'REJECTED', 'AUTO_RELEASED')`
		}
		poolArgs := []any{tenantID}
		if !isAdmin {
			poolWhere += ` AND d.user_id = $2`
			poolArgs = append(poolArgs, *actorID)
		} else if filterDriverID != nil {
			poolWhere += ` AND d.id = $2`
			poolArgs = append(poolArgs, *filterDriverID)
		}

		poolQuery := `
			SELECT
				b.id, b.booking_code, b.status::text,
				d.id, du.full_name, du.employee_id,
				ru.full_name, COALESCE(ru.department, ''),
				TRIM(v.plate_number || ' — ' || v.brand || ' ' || v.model),
				v.plate_number,
				b.destination, b.start_time, b.end_time,
				COALESCE(w.gate_checkout_at, ho_out.recorded_at),
				COALESCE(w.keys_returned_at, w.gate_returned_at, ho_in.recorded_at),
				COALESCE(w.pre_checkout_odometer_km, ho_out.odometer_km),
				COALESCE(w.post_checkin_odometer_km, ho_in.odometer_km),
				COALESCE(w.keys_returned_at, w.gate_returned_at, ho_in.recorded_at, b.updated_at)
			FROM bkg_bookings b
			JOIN emp_driver d ON d.id = b.internal_driver_id AND d.tenant_id = b.tenant_id
			JOIN emp_user du ON du.id = d.user_id AND du.tenant_id = b.tenant_id
			JOIN emp_user ru ON ru.id = b.requester_id AND ru.tenant_id = b.tenant_id
			JOIN flt_vehicles v ON v.id = b.vehicle_id AND v.tenant_id = b.tenant_id
			LEFT JOIN bkg_sop_workflows w ON w.booking_id = b.id AND w.tenant_id = b.tenant_id
			LEFT JOIN LATERAL (
				SELECT h.odometer_km, h.recorded_at
				FROM ops_vehicle_handovers h
				WHERE h.tenant_id = b.tenant_id AND h.booking_id = b.id AND h.handover_type = 'CHECK_OUT'
				ORDER BY h.recorded_at ASC
				LIMIT 1
			) ho_out ON TRUE
			LEFT JOIN LATERAL (
				SELECT h.odometer_km, h.recorded_at
				FROM ops_vehicle_handovers h
				WHERE h.tenant_id = b.tenant_id AND h.booking_id = b.id AND h.handover_type = 'CHECK_IN'
				ORDER BY h.recorded_at DESC
				LIMIT 1
			) ho_in ON TRUE
			WHERE ` + poolWhere + `
			ORDER BY COALESCE(w.keys_returned_at, w.gate_returned_at, ho_in.recorded_at, b.updated_at) DESC
			LIMIT ` + strconv.Itoa(limit)

		pRows, pErr := tx.Query(ctx, poolQuery, poolArgs...)
		if pErr != nil {
			return pErr
		}
		for pRows.Next() {
			var it DriverJobHistoryItem
			var actStart, actEnd sql.NullTime
			var startOdo, endOdo sql.NullInt32
			it.TaskKind = "POOL_BOOKING"
			if err := pRows.Scan(
				&it.TaskID, &it.TaskCode, &it.Status,
				&it.DriverID, &it.DriverName, &it.DriverEmployeeID,
				&it.RequesterName, &it.RequesterDepartment,
				&it.VehicleLabel, &it.PlateNumber,
				&it.Destination, &it.StartTime, &it.EndTime,
				&actStart, &actEnd, &startOdo, &endOdo,
				&it.CompletedAt,
			); err != nil {
				pRows.Close()
				return err
			}
			if actStart.Valid {
				t := actStart.Time
				it.ActualStartAt = &t
			}
			if actEnd.Valid {
				t := actEnd.Time
				it.ActualEndAt = &t
			}
			if startOdo.Valid {
				v := int(startOdo.Int32)
				it.StartOdometerKM = &v
			}
			if endOdo.Valid {
				v := int(endOdo.Int32)
				it.EndOdometerKM = &v
			}
			if startOdo.Valid && endOdo.Valid && endOdo.Int32 >= startOdo.Int32 {
				dist := int(endOdo.Int32 - startOdo.Int32)
				it.DistanceKM = &dist
			}
			if it.Status == "COMPLETED" || it.Status == "CHECKED_IN" {
				dur := computeDurationMinutes(it.StartTime, it.EndTime, it.ActualStartAt, it.ActualEndAt)
				it.DurationMinutes = &dur
			}
			items = append(items, it)
		}
		pRows.Close()
		if err := pRows.Err(); err != nil {
			return err
		}

		// 2. Completed / Cancelled Non-Pool Driver Assignments
		asgWhere := `da.tenant_id = $1`
		switch statusFilter {
		case "COMPLETED":
			asgWhere += ` AND da.status = 'COMPLETED'`
		case "CANCELLED":
			asgWhere += ` AND da.status = 'CANCELLED'`
		default:
			asgWhere += ` AND da.status IN ('COMPLETED', 'CANCELLED')`
		}
		asgArgs := []any{tenantID}
		if !isAdmin {
			asgWhere += ` AND d.user_id = $2`
			asgArgs = append(asgArgs, *actorID)
		} else if filterDriverID != nil {
			asgWhere += ` AND d.id = $2`
			asgArgs = append(asgArgs, *filterDriverID)
		}

		asgQuery := `
			SELECT
				da.id, da.assignment_code, da.status,
				d.id, du.full_name, du.employee_id,
				ru.full_name, COALESCE(ru.department, ''),
				da.vehicle_note, da.destination,
				da.start_time, da.end_time,
				COALESCE(da.gate_checkout_at, da.actual_started_at),
				COALESCE(da.actual_completed_at, da.gate_returned_at),
				da.start_odometer_km, da.end_odometer_km,
				COALESCE(da.actual_completed_at, da.gate_returned_at, da.updated_at)
			FROM bkg_driver_assignments da
			JOIN emp_driver d ON d.id = da.driver_id AND d.tenant_id = da.tenant_id
			JOIN emp_user du ON du.id = d.user_id AND du.tenant_id = da.tenant_id
			JOIN emp_user ru ON ru.id = da.requester_id AND ru.tenant_id = da.tenant_id
			WHERE ` + asgWhere + `
			ORDER BY COALESCE(da.actual_completed_at, da.gate_returned_at, da.updated_at) DESC
			LIMIT ` + strconv.Itoa(limit)

		aRows, aErr := tx.Query(ctx, asgQuery, asgArgs...)
		if aErr != nil {
			return aErr
		}
		for aRows.Next() {
			var it DriverJobHistoryItem
			var actStart, actEnd sql.NullTime
			var startOdo, endOdo sql.NullInt32
			it.TaskKind = "DRIVER_ASSIGNMENT"
			if err := aRows.Scan(
				&it.TaskID, &it.TaskCode, &it.Status,
				&it.DriverID, &it.DriverName, &it.DriverEmployeeID,
				&it.RequesterName, &it.RequesterDepartment,
				&it.VehicleLabel, &it.Destination,
				&it.StartTime, &it.EndTime,
				&actStart, &actEnd, &startOdo, &endOdo,
				&it.CompletedAt,
			); err != nil {
				aRows.Close()
				return err
			}
			if actStart.Valid {
				t := actStart.Time
				it.ActualStartAt = &t
			}
			if actEnd.Valid {
				t := actEnd.Time
				it.ActualEndAt = &t
			}
			if startOdo.Valid {
				v := int(startOdo.Int32)
				it.StartOdometerKM = &v
			}
			if endOdo.Valid {
				v := int(endOdo.Int32)
				it.EndOdometerKM = &v
			}
			if startOdo.Valid && endOdo.Valid && endOdo.Int32 >= startOdo.Int32 {
				dist := int(endOdo.Int32 - startOdo.Int32)
				it.DistanceKM = &dist
			}
			if it.Status == "COMPLETED" {
				dur := computeDurationMinutes(it.StartTime, it.EndTime, it.ActualStartAt, it.ActualEndAt)
				it.DurationMinutes = &dur
			}
			items = append(items, it)
		}
		aRows.Close()
		return aRows.Err()
	})
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "DRIVER_HISTORY_FAILED", err.Error())
		return
	}

	sort.Slice(items, func(i, j int) bool {
		return items[i].CompletedAt.After(items[j].CompletedAt)
	})
	if len(items) > limit {
		items = items[:limit]
	}

	for _, it := range items {
		isDone := it.Status == "COMPLETED" || it.Status == "CHECKED_IN"
		if isDone {
			summary.TotalCompleted++
			if it.TaskKind == "POOL_BOOKING" {
				summary.PoolTrips++
			} else {
				summary.NonPoolTrips++
			}
			if it.DistanceKM != nil {
				summary.TotalDistanceKM += *it.DistanceKM
			}
			if it.DurationMinutes != nil {
				summary.TotalDurationMinutes += *it.DurationMinutes
			}
		} else {
			summary.TotalCancelled++
		}
	}

	writeOK(w, http.StatusOK, "Riwayat pekerjaan supir berhasil dimuat.", map[string]any{
		"summary": summary,
		"items":   items,
	})
}

func computeDurationMinutes(schedStart, schedEnd time.Time, actStart, actEnd *time.Time) int {
	s := schedStart
	e := schedEnd
	if actStart != nil && actEnd != nil && actEnd.After(*actStart) {
		s = *actStart
		e = *actEnd
	}
	mins := int(e.Sub(s).Minutes())
	if mins < 0 {
		return 0
	}
	return mins
}
