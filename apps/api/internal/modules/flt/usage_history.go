package flt

import (
	"context"
	"database/sql"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"pool-station/api/internal/middleware"
	"pool-station/api/internal/pkg"
)

// VehicleUsageHistoryItem represents one chronological booking usage record for a vehicle.
type VehicleUsageHistoryItem struct {
	BookingID           uuid.UUID  `json:"booking_id"`
	BookingCode         string     `json:"booking_code"`
	Status              string     `json:"status"`
	TripPurpose         string     `json:"trip_purpose"`
	DriverMode          string     `json:"driver_mode"`
	RequesterName       string     `json:"requester_name"`
	RequesterDepartment string     `json:"requester_department,omitempty"`
	DriverName          *string    `json:"driver_name,omitempty"`
	PickupPoolName      *string    `json:"pickup_pool_name,omitempty"`
	ReturnPoolName      *string    `json:"return_pool_name,omitempty"`
	Destination         string     `json:"destination"`
	StartTime           time.Time  `json:"start_time"`
	EndTime             time.Time  `json:"end_time"`
	ActualStartAt       *time.Time `json:"actual_start_at,omitempty"`
	ActualEndAt         *time.Time `json:"actual_end_at,omitempty"`
	StartOdometerKM     *int       `json:"start_odometer_km,omitempty"`
	EndOdometerKM       *int       `json:"end_odometer_km,omitempty"`
	DistanceKM          *int       `json:"distance_km,omitempty"`
	DurationMinutes     *int       `json:"duration_minutes,omitempty"`
	TripCost            float64    `json:"trip_cost"`
}

// VehicleUsageHistorySummary aggregates utilization metrics across a vehicle's usage history.
type VehicleUsageHistorySummary struct {
	TotalTrips           int     `json:"total_trips"`
	CompletedTrips       int     `json:"completed_trips"`
	ActiveTrips          int     `json:"active_trips"`
	CancelledTrips       int     `json:"cancelled_trips"`
	TotalDistanceKM      int     `json:"total_distance_km"`
	TotalDurationMinutes int     `json:"total_duration_minutes"`
	TotalTripCost        float64 `json:"total_trip_cost"`
	UniqueRequesters     int     `json:"unique_requesters"`
}

// VehicleUsageHistoryResponse bundles vehicle summary info, utilization stats, and usage records.
type VehicleUsageHistoryResponse struct {
	VehicleID   uuid.UUID                  `json:"vehicle_id"`
	PlateNumber string                     `json:"plate_number"`
	VehicleName string                     `json:"vehicle_name"`
	Summary     VehicleUsageHistorySummary `json:"summary"`
	Items       []VehicleUsageHistoryItem  `json:"items"`
}

// GetVehicleUsageHistory returns chronological booking/trip history for a single vehicle.
func (s *Service) GetVehicleUsageHistory(
	ctx context.Context,
	vehicleID uuid.UUID,
	statusFilter string,
	limit int,
) (*VehicleUsageHistoryResponse, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}

	if limit <= 0 {
		limit = 100
	} else if limit > 200 {
		limit = 200
	}

	resp := &VehicleUsageHistoryResponse{
		VehicleID: vehicleID,
		Items:     make([]VehicleUsageHistoryItem, 0),
	}

	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		var brand, model string
		err := tx.QueryRow(ctx, `
			SELECT plate_number, brand, model
			FROM flt_vehicles
			WHERE tenant_id = $1 AND id = $2
		`, meta.TenantID, vehicleID).Scan(&resp.PlateNumber, &brand, &model)
		if err != nil {
			return pkg.NewAppError(http.StatusNotFound, "VEHICLE_NOT_FOUND", "Kendaraan tidak ditemukan")
		}
		resp.VehicleName = strings.TrimSpace(brand + " " + model)

		whereSQL := `b.tenant_id = $1 AND b.vehicle_id = $2`
		switch strings.ToUpper(strings.TrimSpace(statusFilter)) {
		case "COMPLETED":
			whereSQL += ` AND b.status::text IN ('COMPLETED', 'CHECKED_IN')`
		case "ACTIVE":
			whereSQL += ` AND b.status::text IN ('PENDING_APPROVAL', 'APPROVED', 'CHECKED_OUT')`
		case "CANCELLED":
			whereSQL += ` AND b.status::text IN ('CANCELLED', 'REJECTED', 'AUTO_RELEASED')`
		}

		query := `
			SELECT
				b.id, b.booking_code, b.status::text,
				b.trip_purpose::text, b.driver_mode::text,
				ru.full_name, COALESCE(ru.department, ''),
				COALESCE(du.full_name, NULLIF(b.external_driver_name, '')),
				pin.name, pout.name,
				b.destination, b.start_time, b.end_time,
				COALESCE(w.gate_checkout_at, ho_out.recorded_at),
				COALESCE(w.keys_returned_at, w.gate_returned_at, ho_in.recorded_at),
				COALESCE(w.pre_checkout_odometer_km, ho_out.odometer_km),
				COALESCE(w.post_checkin_odometer_km, ho_in.odometer_km),
				COALESCE(exp.total_cost, 0)
			FROM bkg_bookings b
			JOIN emp_user ru ON ru.id = b.requester_id AND ru.tenant_id = b.tenant_id
			LEFT JOIN emp_driver d ON d.id = b.internal_driver_id AND d.tenant_id = b.tenant_id
			LEFT JOIN emp_user du ON du.id = d.user_id AND du.tenant_id = b.tenant_id
			LEFT JOIN sys_pools pin ON pin.id = b.pickup_pool_id AND pin.tenant_id = b.tenant_id
			LEFT JOIN sys_pools pout ON pout.id = b.return_pool_id AND pout.tenant_id = b.tenant_id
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
			LEFT JOIN LATERAL (
				SELECT COALESCE(SUM(e.amount), 0)::double precision AS total_cost
				FROM ops_trip_expenses e
				WHERE e.tenant_id = b.tenant_id AND e.booking_id = b.id
			) exp ON TRUE
			WHERE ` + whereSQL + `
			ORDER BY b.start_time DESC
			LIMIT ` + strconv.Itoa(limit)

		rows, qErr := tx.Query(ctx, query, meta.TenantID, vehicleID)
		if qErr != nil {
			return qErr
		}
		defer rows.Close()

		reqSet := make(map[string]struct{})
		for rows.Next() {
			var it VehicleUsageHistoryItem
			var driverName, pickupPool, returnPool sql.NullString
			var actStart, actEnd sql.NullTime
			var startOdo, endOdo sql.NullInt32

			if err := rows.Scan(
				&it.BookingID, &it.BookingCode, &it.Status,
				&it.TripPurpose, &it.DriverMode,
				&it.RequesterName, &it.RequesterDepartment,
				&driverName, &pickupPool, &returnPool,
				&it.Destination, &it.StartTime, &it.EndTime,
				&actStart, &actEnd, &startOdo, &endOdo,
				&it.TripCost,
			); err != nil {
				return err
			}
			if driverName.Valid && strings.TrimSpace(driverName.String) != "" {
				s := driverName.String
				it.DriverName = &s
			}
			if pickupPool.Valid {
				s := pickupPool.String
				it.PickupPoolName = &s
			}
			if returnPool.Valid {
				s := returnPool.String
				it.ReturnPoolName = &s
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
				s := it.StartTime
				e := it.EndTime
				if it.ActualStartAt != nil && it.ActualEndAt != nil && it.ActualEndAt.After(*it.ActualStartAt) {
					s = *it.ActualStartAt
					e = *it.ActualEndAt
				}
				mins := int(e.Sub(s).Minutes())
				if mins < 0 {
					mins = 0
				}
				it.DurationMinutes = &mins
			}

			resp.Items = append(resp.Items, it)
			resp.Summary.TotalTrips++
			reqSet[it.RequesterName] = struct{}{}
			resp.Summary.TotalTripCost += it.TripCost
			switch it.Status {
			case "COMPLETED", "CHECKED_IN":
				resp.Summary.CompletedTrips++
				if it.DistanceKM != nil {
					resp.Summary.TotalDistanceKM += *it.DistanceKM
				}
				if it.DurationMinutes != nil {
					resp.Summary.TotalDurationMinutes += *it.DurationMinutes
				}
			case "PENDING_APPROVAL", "APPROVED", "CHECKED_OUT":
				resp.Summary.ActiveTrips++
			default:
				resp.Summary.CancelledTrips++
			}
		}
		resp.Summary.UniqueRequesters = len(reqSet)
		return rows.Err()
	})
	if err != nil {
		return nil, err
	}
	return resp, nil
}

// GetVehicleUsageHistory handles GET /api/v1/vehicles/{id}/usage-history.
func (h *Handler) GetVehicleUsageHistory(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_VEHICLE_ID", "Parameter id kendaraan harus berupa UUID valid")
		return
	}
	status := strings.TrimSpace(r.URL.Query().Get("status"))
	limit := 100
	if raw := strings.TrimSpace(r.URL.Query().Get("limit")); raw != "" {
		if n, e := strconv.Atoi(raw); e == nil && n > 0 {
			limit = n
		}
	}
	res, err := h.svc.GetVehicleUsageHistory(r.Context(), id, status, limit)
	if err != nil {
		pkg.HandleError(w, err)
		return
	}
	pkg.RespondOK(w, http.StatusOK, "Riwayat penggunaan kendaraan berhasil diambil", res, nil)
}
