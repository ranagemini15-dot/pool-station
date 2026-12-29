package sopflow

import (
	"database/sql"
	"math"
	"net/http"
	"sort"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"pool-station/api/internal/middleware"
)

// VehicleEfficiencyItem is one ranked row in GET /api/v1/reports/fleet-efficiency.
type VehicleEfficiencyItem struct {
	Rank                  int        `json:"rank"`
	VehicleID             uuid.UUID  `json:"vehicle_id"`
	PlateNumber           string     `json:"plate_number"`
	BrandModel            string     `json:"brand_model"`
	Category              string     `json:"category"`
	OwnershipType         string     `json:"ownership_type"` // OWNED | RENTED
	PoolID                *uuid.UUID `json:"pool_id,omitempty"`
	PoolName              string     `json:"pool_name,omitempty"`
	TrackingOverride      string     `json:"tracking_override"`
	TankCapacityLiters    *float64   `json:"tank_capacity_liters,omitempty"`
	DefaultFuelTypeCode   string     `json:"default_fuel_type_code,omitempty"`
	TotalTrips            int        `json:"total_trips"`
	TotalKM               int        `json:"total_km"`
	ActiveHours           float64    `json:"active_hours"`
	TotalFuelLiters       float64    `json:"total_fuel_liters"`
	TotalFuelCostIDR      float64    `json:"total_fuel_cost_idr"`
	TotalTollParkingIDR   float64    `json:"total_toll_parking_idr"`
	TotalMaintenanceIDR   float64    `json:"total_maintenance_cost_idr"`
	FixedCostProratedIDR  float64    `json:"fixed_cost_prorated_idr"`
	OverQuotaPenaltyIDR   float64    `json:"over_quota_penalty_idr"`
	KMQuotaLimit          *int       `json:"km_quota_limit,omitempty"`
	AvgKMPerLiter         *float64   `json:"avg_km_per_liter,omitempty"`
	BaselineKMPerLiter    *float64   `json:"baseline_km_per_liter,omitempty"`
	VarianceVsBaselinePct *float64   `json:"variance_vs_baseline_pct,omitempty"`
	FuelCostPerKM         *float64   `json:"fuel_cost_per_km,omitempty"`
	MaintenanceCostPerKM  *float64   `json:"maintenance_cost_per_km,omitempty"`
	RunningCostPerKM      *float64   `json:"running_cost_per_km,omitempty"`
	TrueTCOTotalIDR       float64    `json:"true_tco_total_idr"`
	TrueTCOPerKM          *float64   `json:"true_tco_per_km,omitempty"`
	UtilizationPct        float64    `json:"utilization_pct"`
	LowUtilizationFlag    bool       `json:"low_utilization_flag"`
	EfficiencyGrade       string     `json:"efficiency_grade"` // EFISIEN | PERLU_TUNE_UP | BOROS_EVALUASI | BELUM_ADA_DATA
}

// FleetEfficiencySummary summarizes the top/bottom vehicles and fleet averages.
type FleetEfficiencySummary struct {
	TotalVehicles         int                    `json:"total_vehicles"`
	EvaluatedVehicles     int                    `json:"evaluated_vehicles"`
	FleetTotalKM          int                    `json:"fleet_total_km"`
	FleetTotalTCOIDR      float64                `json:"fleet_total_tco_idr"`
	FleetAvgKMPerLiter    *float64               `json:"fleet_avg_km_per_liter,omitempty"`
	FleetAvgTCOPerKM      *float64               `json:"fleet_avg_tco_per_km,omitempty"`
	MostEfficientVehicle  *VehicleEfficiencyItem `json:"most_efficient_vehicle,omitempty"`
	LeastEfficientVehicle *VehicleEfficiencyItem `json:"least_efficient_vehicle,omitempty"`
}

// OwnershipComparisonItem compares OWNED vs RENTED within a vehicle category.
type OwnershipComparisonItem struct {
	Category            string   `json:"category"`
	OwnershipType       string   `json:"ownership_type"`
	VehicleCount        int      `json:"vehicle_count"`
	TotalKM             int      `json:"total_km"`
	AvgKMPerLiter       *float64 `json:"avg_km_per_liter,omitempty"`
	AvgRunningCostPerKM *float64 `json:"avg_running_cost_per_km,omitempty"`
	AvgTCOPerKM         *float64 `json:"avg_tco_per_km,omitempty"`
	TotalTCOIDR         float64  `json:"total_tco_idr"`
}

// FleetEfficiencyResponse is the payload for GET /api/v1/reports/fleet-efficiency.
type FleetEfficiencyResponse struct {
	PeriodFrom          string                    `json:"period_from"`
	PeriodTo            string                    `json:"period_to"`
	PeriodDays          int                       `json:"period_days"`
	SortBy              string                    `json:"sort_by"`
	Summary             FleetEfficiencySummary    `json:"summary"`
	OwnershipComparison []OwnershipComparisonItem `json:"ownership_comparison"`
	Vehicles            []VehicleEfficiencyItem   `json:"vehicles"`
}

// DriverEfficiencyItem represents driver-level fuel correlation for a specific vehicle.
type DriverEfficiencyItem struct {
	DriverID         uuid.UUID `json:"driver_id"`
	DriverName       string    `json:"driver_name"`
	DriverType       string    `json:"driver_type"` // INTERNAL_DRIVER | SELF | EXTERNAL_DRIVER
	TripCount        int       `json:"trip_count"`
	TotalKM          int       `json:"total_km"`
	TotalLiters      float64   `json:"total_liters"`
	TotalFuelCostIDR float64   `json:"total_fuel_cost_idr"`
	AvgKMPerLiter    *float64  `json:"avg_km_per_liter,omitempty"`
	FuelCostPerKM    *float64  `json:"fuel_cost_per_km,omitempty"`
	AnomalyCount     int       `json:"anomaly_count"`
}

// VehicleTCOInput contains pure inputs for ComputeVehicleTrueTCO.
type VehicleTCOInput struct {
	OwnershipType       string
	PeriodDays          int
	MonthlyDepreciation float64
	AnnualFixedCostIDR  float64
	MonthlyRentalCost   float64
	KMQuotaLimit        *int
	TotalKM             int
	ActiveHours         float64
	TotalFuelLiters     float64
	TotalFuelCostIDR    float64
	TotalTollParkingIDR float64
	TotalMaintenanceIDR float64
	BaselineKMPerLiter  *float64
}

// ComputeVehicleTrueTCO computes pro-rated fixed cost, over-quota penalty, running/true TCO per KM,
// utilization %, and initial efficiency grade without divide-by-zero / NaN / Infinity.
func ComputeVehicleTrueTCO(in VehicleTCOInput) (out VehicleEfficiencyItem) {
	days := in.PeriodDays
	if days <= 0 {
		days = 30
	}
	own := strings.ToUpper(strings.TrimSpace(in.OwnershipType))
	if own == "" {
		own = "OWNED"
	}

	out.OwnershipType = own
	out.TotalKM = in.TotalKM
	if out.TotalKM < 0 {
		out.TotalKM = 0
	}
	out.ActiveHours = round2(in.ActiveHours)
	out.TotalFuelLiters = round2(in.TotalFuelLiters)
	out.TotalFuelCostIDR = round2(in.TotalFuelCostIDR)
	out.TotalTollParkingIDR = round2(in.TotalTollParkingIDR)
	out.TotalMaintenanceIDR = round2(in.TotalMaintenanceIDR)
	out.KMQuotaLimit = in.KMQuotaLimit
	out.BaselineKMPerLiter = in.BaselineKMPerLiter

	// Fixed cost pro-rated
	var fixed float64
	var overQuota float64
	if own == "RENTED" {
		fixed = in.MonthlyRentalCost * (float64(days) / 30.0)
		if in.KMQuotaLimit != nil && *in.KMQuotaLimit > 0 {
			proratedQuota := float64(*in.KMQuotaLimit) * (float64(days) / 30.0)
			if float64(out.TotalKM) > proratedQuota {
				excessKM := float64(out.TotalKM) - proratedQuota
				perKMRate := in.MonthlyRentalCost / float64(*in.KMQuotaLimit)
				if perKMRate > 0 {
					overQuota = excessKM * perKMRate
				}
			}
		}
	} else {
		annualTotal := (in.MonthlyDepreciation * 12.0) + in.AnnualFixedCostIDR
		fixed = annualTotal * (float64(days) / 365.0)
	}
	out.FixedCostProratedIDR = round2(fixed)
	out.OverQuotaPenaltyIDR = round2(overQuota)

	runningTotal := out.TotalFuelCostIDR + out.TotalTollParkingIDR + out.TotalMaintenanceIDR
	out.TrueTCOTotalIDR = round2(runningTotal + out.FixedCostProratedIDR + out.OverQuotaPenaltyIDR)

	// Utilization %
	maxHours := float64(days * 24)
	if maxHours > 0 && out.ActiveHours > 0 {
		pct := (out.ActiveHours / maxHours) * 100.0
		if pct > 100 {
			pct = 100
		}
		out.UtilizationPct = round2(pct)
	}
	minExpectedKM := float64(days) * 5.0
	if out.FixedCostProratedIDR > 0 && (float64(out.TotalKM) < minExpectedKM || out.UtilizationPct < 10.0) {
		out.LowUtilizationFlag = true
	}

	if out.TotalKM <= 0 {
		out.EfficiencyGrade = "BELUM_ADA_DATA"
		return out
	}

	kmF := float64(out.TotalKM)
	out.FuelCostPerKM = ptrFloat2(out.TotalFuelCostIDR / kmF)
	out.MaintenanceCostPerKM = ptrFloat2(out.TotalMaintenanceIDR / kmF)
	out.RunningCostPerKM = ptrFloat2(runningTotal / kmF)
	out.TrueTCOPerKM = ptrFloat2(out.TrueTCOTotalIDR / kmF)

	if out.TotalFuelLiters > 0 {
		avg := kmF / out.TotalFuelLiters
		out.AvgKMPerLiter = ptrFloat2(avg)
		if in.BaselineKMPerLiter != nil && *in.BaselineKMPerLiter > 0 {
			variance := ((avg - *in.BaselineKMPerLiter) / *in.BaselineKMPerLiter) * 100.0
			out.VarianceVsBaselinePct = ptrFloat2(variance)
		}
	}

	// Base grade (highest TCO quartile upgrade happens after sorting/collecting all vehicles)
	if out.VarianceVsBaselinePct != nil && *out.VarianceVsBaselinePct < -25.0 {
		out.EfficiencyGrade = "BOROS_EVALUASI"
	} else if (out.VarianceVsBaselinePct != nil && *out.VarianceVsBaselinePct < -15.0) ||
		(out.MaintenanceCostPerKM != nil && *out.MaintenanceCostPerKM > 1500.0) {
		out.EfficiencyGrade = "PERLU_TUNE_UP"
	} else {
		out.EfficiencyGrade = "EFISIEN"
	}
	return out
}

func parseReportDateRange(r *http.Request) (time.Time, time.Time, int) {
	now := time.Now()
	to := time.Date(now.Year(), now.Month(), now.Day(), 23, 59, 59, 0, now.Location())
	from := to.AddDate(0, 0, -29)
	from = time.Date(from.Year(), from.Month(), from.Day(), 0, 0, 0, 0, now.Location())

	if raw := strings.TrimSpace(r.URL.Query().Get("from")); raw != "" {
		if t, err := time.ParseInLocation("2006-01-02", raw, now.Location()); err == nil {
			from = t
		}
	}
	if raw := strings.TrimSpace(r.URL.Query().Get("to")); raw != "" {
		if t, err := time.ParseInLocation("2006-01-02", raw, now.Location()); err == nil {
			to = time.Date(t.Year(), t.Month(), t.Day(), 23, 59, 59, 0, now.Location())
		}
	}
	if to.Before(from) {
		from, to = to, from
	}
	days := int(math.Round(to.Sub(from).Hours()/24.0)) + 1
	if days < 1 {
		days = 1
	}
	return from, to, days
}

// GetFleetEfficiencyReport handles GET /api/v1/reports/fleet-efficiency.
func (h *Handler) GetFleetEfficiencyReport(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	from, to, periodDays := parseReportDateRange(r)
	q := r.URL.Query()
	catFilter := strings.ToUpper(strings.TrimSpace(q.Get("category")))
	ownFilter := strings.ToUpper(strings.TrimSpace(q.Get("ownership")))
	sortBy := strings.ToLower(strings.TrimSpace(q.Get("sort_by")))
	if sortBy == "" {
		sortBy = "true_tco_per_km"
	}
	var poolFilter *uuid.UUID
	if rawPool := strings.TrimSpace(q.Get("pool_id")); rawPool != "" {
		if parsed, pErr := uuid.Parse(rawPool); pErr == nil {
			poolFilter = &parsed
		}
	}

	resp := FleetEfficiencyResponse{
		PeriodFrom:          from.Format("2006-01-02"),
		PeriodTo:            to.Format("2006-01-02"),
		PeriodDays:          periodDays,
		SortBy:              sortBy,
		OwnershipComparison: make([]OwnershipComparisonItem, 0),
		Vehicles:            make([]VehicleEfficiencyItem, 0),
	}

	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		vRows, vErr := tx.Query(ctx, `
			SELECT v.id, v.plate_number, TRIM(COALESCE(v.brand, '') || ' ' || COALESCE(v.model, '')),
			       v.category::text, v.ownership_type::text, v.current_pool_id, COALESCE(p.name, ''),
			       COALESCE(v.tracking_override, 'DEFAULT'),
			       v.tank_capacity_liters::double precision,
			       v.baseline_km_per_liter::double precision,
			       COALESCE(v.default_fuel_type_code, ''),
			       COALESCE(v.monthly_depreciation, 0)::double precision,
			       COALESCE(v.annual_fixed_cost_idr, 0)::double precision,
			       COALESCE(v.monthly_rental_cost, 0)::double precision,
			       v.km_quota_limit
			FROM flt_vehicles v
			LEFT JOIN sys_pools p ON p.id = v.current_pool_id AND p.tenant_id = v.tenant_id
			WHERE v.tenant_id = $1 AND v.is_active = TRUE
		`, tenantID)
		if vErr != nil {
			return vErr
		}
		type vehMeta struct {
			id            uuid.UUID
			plate         string
			brandModel    string
			category      string
			ownership     string
			poolID        *uuid.UUID
			poolName      string
			override      string
			tankCap       *float64
			baselineKML   *float64
			defFuel       string
			monthlyDep    float64
			annualFixed   float64
			monthlyRental float64
			kmQuota       *int
		}
		vehList := make([]vehMeta, 0)
		for vRows.Next() {
			var m vehMeta
			var pid uuid.NullUUID
			var tc, bl sql.NullFloat64
			var kq sql.NullInt32
			if sErr := vRows.Scan(
				&m.id, &m.plate, &m.brandModel, &m.category, &m.ownership, &pid, &m.poolName,
				&m.override, &tc, &bl, &m.defFuel, &m.monthlyDep, &m.annualFixed, &m.monthlyRental, &kq,
			); sErr != nil {
				continue
			}
			if catFilter != "" && !strings.EqualFold(m.category, catFilter) {
				continue
			}
			if ownFilter != "" && !strings.EqualFold(m.ownership, ownFilter) {
				continue
			}
			if pid.Valid {
				id := pid.UUID
				m.poolID = &id
			}
			if poolFilter != nil && (m.poolID == nil || *m.poolID != *poolFilter) {
				continue
			}
			if tc.Valid && tc.Float64 > 0 {
				v := tc.Float64
				m.tankCap = &v
			}
			if bl.Valid && bl.Float64 > 0 {
				v := bl.Float64
				m.baselineKML = &v
			}
			if kq.Valid && kq.Int32 > 0 {
				v := int(kq.Int32)
				m.kmQuota = &v
			}
			vehList = append(vehList, m)
		}
		vRows.Close()

		// Trip counts, KM & active hours per vehicle from bkg_bookings + bkg_sop_workflows
		type tripAgg struct {
			trips int
			km    int
			hours float64
		}
		tripMap := make(map[uuid.UUID]*tripAgg)
		tRows, tErr := tx.Query(ctx, `
			SELECT b.vehicle_id,
			       COUNT(*)::int,
			       COALESCE(SUM(CASE
			           WHEN w.post_odometer_km IS NOT NULL AND w.pre_odometer_km IS NOT NULL AND w.post_odometer_km >= w.pre_odometer_km
			           THEN w.post_odometer_km - w.pre_odometer_km
			           ELSE 0 END), 0)::int,
			       COALESCE(SUM(GREATEST(0, EXTRACT(EPOCH FROM (
			           COALESCE(w.returned_at_gate_at, w.post_completed_at, b.end_time) -
			           COALESCE(w.gate_checkout_at, w.pre_completed_at, b.start_time)
			       )) / 3600.0)), 0)::double precision
			FROM bkg_bookings b
			LEFT JOIN bkg_sop_workflows w ON w.tenant_id = b.tenant_id AND w.booking_id = b.id
			WHERE b.tenant_id = $1
			  AND b.vehicle_id IS NOT NULL
			  AND b.status::text IN ('CHECKED_OUT', 'CHECKED_IN', 'COMPLETED')
			  AND COALESCE(w.gate_checkout_at, b.start_time) BETWEEN $2 AND $3
			GROUP BY b.vehicle_id
		`, tenantID, from, to)
		if tErr != nil {
			return tErr
		}
		for tRows.Next() {
			var vid uuid.UUID
			var a tripAgg
			if sErr := tRows.Scan(&vid, &a.trips, &a.km, &a.hours); sErr == nil {
				tripMap[vid] = &a
			}
		}
		tRows.Close()

		// Fuel & Toll/Parking expenses from ops_trip_expenses + unlinked ops_driver_expense_reports (no double count)
		type expAgg struct {
			fuelLiters float64
			fuelCost   float64
			tollPark   float64
		}
		expMap := make(map[uuid.UUID]*expAgg)
		getExp := func(vid uuid.UUID) *expAgg {
			if e, ok := expMap[vid]; ok {
				return e
			}
			e := &expAgg{}
			expMap[vid] = e
			return e
		}
		eRows, eErr := tx.Query(ctx, `
			SELECT vehicle_id, expense_type::text, COALESCE(amount, 0)::double precision, COALESCE(liters, 0)::double precision
			FROM ops_trip_expenses
			WHERE tenant_id = $1 AND created_at BETWEEN $2 AND $3
		`, tenantID, from, to)
		if eErr != nil {
			return eErr
		}
		for eRows.Next() {
			var vid uuid.UUID
			var etype string
			var amt, lit float64
			if sErr := eRows.Scan(&vid, &etype, &amt, &lit); sErr == nil {
				a := getExp(vid)
				switch strings.ToUpper(etype) {
				case "FUEL":
					a.fuelCost += amt
					a.fuelLiters += lit
				case "ETOLL", "TOLL", "PARKING", "OVERNIGHT_PARKING":
					a.tollPark += amt
				}
			}
		}
		eRows.Close()

		deRows, deErr := tx.Query(ctx, `
			SELECT b.vehicle_id, r.expense_category, COALESCE(r.amount, 0)::double precision, COALESCE(r.liters, 0)::double precision
			FROM ops_driver_expense_reports r
			JOIN bkg_bookings b ON b.tenant_id = r.tenant_id AND b.id = r.booking_id
			WHERE r.tenant_id = $1
			  AND r.trip_expense_id IS NULL
			  AND r.status <> 'REJECTED'
			  AND r.expense_date BETWEEN $2 AND $3
		`, tenantID, from, to)
		if deErr == nil {
			for deRows.Next() {
				var vid uuid.UUID
				var cat string
				var amt, lit float64
				if sErr := deRows.Scan(&vid, &cat, &amt, &lit); sErr == nil {
					a := getExp(vid)
					switch strings.ToUpper(cat) {
					case "FUEL":
						a.fuelCost += amt
						a.fuelLiters += lit
					case "ETOLL", "TOLL", "PARKING", "OVERNIGHT_PARKING":
						a.tollPark += amt
					}
				}
			}
			deRows.Close()
		}

		// Maintenance cost from ops_work_orders
		maintMap := make(map[uuid.UUID]float64)
		mRows, mErr := tx.Query(ctx, `
			SELECT vehicle_id, COALESCE(SUM(COALESCE(parts_cost, 0) + COALESCE(labor_cost, 0)), 0)::double precision
			FROM ops_work_orders
			WHERE tenant_id = $1
			  AND status::text <> 'CANCELLED'
			  AND COALESCE(completed_at, created_at) BETWEEN $2 AND $3
			GROUP BY vehicle_id
		`, tenantID, from, to)
		if mErr != nil {
			return mErr
		}
		for mRows.Next() {
			var vid uuid.UUID
			var cost float64
			if sErr := mRows.Scan(&vid, &cost); sErr == nil {
				maintMap[vid] = cost
			}
		}
		mRows.Close()

		// Assemble per-vehicle items
		items := make([]VehicleEfficiencyItem, 0, len(vehList))
		evaluatedTCOS := make([]float64, 0)
		var totalFleetKM int
		var totalFleetLiters, totalFleetTCO float64

		for _, m := range vehList {
			ta := tripMap[m.id]
			if ta == nil {
				ta = &tripAgg{}
			}
			ea := expMap[m.id]
			if ea == nil {
				ea = &expAgg{}
			}
			item := ComputeVehicleTrueTCO(VehicleTCOInput{
				OwnershipType:       m.ownership,
				PeriodDays:          periodDays,
				MonthlyDepreciation: m.monthlyDep,
				AnnualFixedCostIDR:  m.annualFixed,
				MonthlyRentalCost:   m.monthlyRental,
				KMQuotaLimit:        m.kmQuota,
				TotalKM:             ta.km,
				ActiveHours:         ta.hours,
				TotalFuelLiters:     ea.fuelLiters,
				TotalFuelCostIDR:    ea.fuelCost,
				TotalTollParkingIDR: ea.tollPark,
				TotalMaintenanceIDR: maintMap[m.id],
				BaselineKMPerLiter:  m.baselineKML,
			})
			item.VehicleID = m.id
			item.PlateNumber = m.plate
			item.BrandModel = m.brandModel
			item.Category = m.category
			item.PoolID = m.poolID
			item.PoolName = m.poolName
			item.TrackingOverride = m.override
			item.TankCapacityLiters = m.tankCap
			item.DefaultFuelTypeCode = m.defFuel
			item.TotalTrips = ta.trips

			totalFleetKM += item.TotalKM
			totalFleetLiters += item.TotalFuelLiters
			totalFleetTCO += item.TrueTCOTotalIDR
			if item.TotalKM > 0 && item.TrueTCOPerKM != nil {
				evaluatedTCOS = append(evaluatedTCOS, *item.TrueTCOPerKM)
			}
			items = append(items, item)
		}

		// Promote top quartile True TCO/km to BOROS_EVALUASI when >= 4 evaluated vehicles
		if len(evaluatedTCOS) >= 4 {
			sort.Float64s(evaluatedTCOS)
			q75 := evaluatedTCOS[int(math.Floor(float64(len(evaluatedTCOS))*0.75))]
			for i := range items {
				if items[i].TotalKM > 0 && items[i].TrueTCOPerKM != nil && *items[i].TrueTCOPerKM >= q75 {
					items[i].EfficiencyGrade = "BOROS_EVALUASI"
				}
			}
		}

		// Sort items
		sort.SliceStable(items, func(i, j int) bool {
			a, b := items[i], items[j]
			aHas := a.TotalKM > 0
			bHas := b.TotalKM > 0
			if aHas != bHas {
				return aHas
			}
			switch sortBy {
			case "running_cost_per_km":
				return derefFloat(a.RunningCostPerKM, 1e18) < derefFloat(b.RunningCostPerKM, 1e18)
			case "avg_km_per_liter":
				return derefFloat(a.AvgKMPerLiter, -1) > derefFloat(b.AvgKMPerLiter, -1)
			case "total_km":
				return a.TotalKM > b.TotalKM
			case "utilization_pct":
				return a.UtilizationPct > b.UtilizationPct
			default: // true_tco_per_km ascending (lowest = most efficient)
				return derefFloat(a.TrueTCOPerKM, 1e18) < derefFloat(b.TrueTCOPerKM, 1e18)
			}
		})
		for i := range items {
			items[i].Rank = i + 1
		}

		// Summary
		resp.Summary.TotalVehicles = len(items)
		resp.Summary.EvaluatedVehicles = len(evaluatedTCOS)
		resp.Summary.FleetTotalKM = totalFleetKM
		resp.Summary.FleetTotalTCOIDR = round2(totalFleetTCO)
		if totalFleetKM > 0 {
			resp.Summary.FleetAvgTCOPerKM = ptrFloat2(totalFleetTCO / float64(totalFleetKM))
			if totalFleetLiters > 0 {
				resp.Summary.FleetAvgKMPerLiter = ptrFloat2(float64(totalFleetKM) / totalFleetLiters)
			}
		}
		var best, worst *VehicleEfficiencyItem
		for i := range items {
			if items[i].TotalKM <= 0 || items[i].TrueTCOPerKM == nil {
				continue
			}
			if best == nil || *items[i].TrueTCOPerKM < *best.TrueTCOPerKM {
				cp := items[i]
				best = &cp
			}
			if worst == nil || *items[i].TrueTCOPerKM > *worst.TrueTCOPerKM {
				cp := items[i]
				worst = &cp
			}
		}
		resp.Summary.MostEfficientVehicle = best
		resp.Summary.LeastEfficientVehicle = worst

		// Ownership comparison grouped by (category, ownership_type)
		type compKey struct{ cat, own string }
		type compAgg struct {
			count   int
			km      int
			liters  float64
			running float64
			tco     float64
		}
		compMap := make(map[compKey]*compAgg)
		for _, it := range items {
			k := compKey{cat: it.Category, own: it.OwnershipType}
			c, ok := compMap[k]
			if !ok {
				c = &compAgg{}
				compMap[k] = c
			}
			c.count++
			c.km += it.TotalKM
			c.liters += it.TotalFuelLiters
			c.running += it.TotalFuelCostIDR + it.TotalTollParkingIDR + it.TotalMaintenanceIDR
			c.tco += it.TrueTCOTotalIDR
		}
		compKeys := make([]compKey, 0, len(compMap))
		for k := range compMap {
			compKeys = append(compKeys, k)
		}
		sort.Slice(compKeys, func(i, j int) bool {
			if compKeys[i].cat != compKeys[j].cat {
				return compKeys[i].cat < compKeys[j].cat
			}
			return compKeys[i].own < compKeys[j].own
		})
		for _, k := range compKeys {
			c := compMap[k]
			row := OwnershipComparisonItem{
				Category:      k.cat,
				OwnershipType: k.own,
				VehicleCount:  c.count,
				TotalKM:       c.km,
				TotalTCOIDR:   round2(c.tco),
			}
			if c.km > 0 {
				row.AvgRunningCostPerKM = ptrFloat2(c.running / float64(c.km))
				row.AvgTCOPerKM = ptrFloat2(c.tco / float64(c.km))
				if c.liters > 0 {
					row.AvgKMPerLiter = ptrFloat2(float64(c.km) / c.liters)
				}
			}
			resp.OwnershipComparison = append(resp.OwnershipComparison, row)
		}

		resp.Vehicles = items
		return nil
	})
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "FLEET_EFFICIENCY_FAILED", err.Error())
		return
	}

	writeOK(w, http.StatusOK, "Peringkat efisiensi armada & True TCO berhasil dimuat.", resp)
}

// GetVehicleDriverEfficiency handles GET /api/v1/reports/fleet-efficiency/{vehicle_id}/drivers.
func (h *Handler) GetVehicleDriverEfficiency(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	vehID, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "vehicle_id")))
	if err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_VEHICLE_ID", "Parameter vehicle_id harus berupa UUID valid.")
		return
	}
	from, to, _ := parseReportDateRange(r)

	items := make([]DriverEfficiencyItem, 0)
	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		rows, qErr := tx.Query(ctx, `
			WITH trip_base AS (
				SELECT b.id AS booking_id,
				       COALESCE(d.user_id, b.requester_id) AS driver_uid,
				       COALESCE(u.full_name, '-') AS driver_name,
				       b.driver_mode::text AS driver_type,
				       CASE WHEN w.post_odometer_km IS NOT NULL AND w.pre_odometer_km IS NOT NULL AND w.post_odometer_km >= w.pre_odometer_km
				            THEN w.post_odometer_km - w.pre_odometer_km ELSE 0 END AS delta_km,
				       COALESCE(e.fuel_liters, 0)::double precision AS fuel_liters,
				       COALESCE(e.fuel_cost, 0)::double precision AS fuel_cost,
				       CASE WHEN COALESCE(w.driver_clearance_status, '') IN ('NO_GO', 'GO_WITH_DEFECT')
				              OR COALESCE(w.gps_offline_incidents_count, 0) > 0
				              OR (w.post_odometer_km IS NOT NULL AND w.pre_odometer_km IS NOT NULL AND w.post_odometer_km < w.pre_odometer_km)
				            THEN 1 ELSE 0 END AS has_anomaly
				FROM bkg_bookings b
				LEFT JOIN bkg_sop_workflows w ON w.tenant_id = b.tenant_id AND w.booking_id = b.id
				LEFT JOIN emp_driver d ON d.id = b.internal_driver_id AND d.tenant_id = b.tenant_id
				LEFT JOIN emp_user u ON u.id = COALESCE(d.user_id, b.requester_id) AND u.tenant_id = b.tenant_id
				LEFT JOIN (
					SELECT booking_id,
					       SUM(COALESCE(liters, 0))::double precision AS fuel_liters,
					       SUM(COALESCE(amount, 0))::double precision AS fuel_cost
					FROM ops_trip_expenses
					WHERE tenant_id = $1 AND expense_type = 'FUEL'::public.expense_type
					GROUP BY booking_id
				) e ON e.booking_id = b.id
				WHERE b.tenant_id = $1
				  AND b.vehicle_id = $2
				  AND b.status::text IN ('CHECKED_OUT', 'CHECKED_IN', 'COMPLETED')
				  AND COALESCE(w.gate_checkout_at, b.start_time) BETWEEN $3 AND $4
			)
			SELECT driver_uid, driver_name, driver_type,
			       COUNT(*)::int,
			       COALESCE(SUM(delta_km), 0)::int,
			       COALESCE(SUM(fuel_liters), 0)::double precision,
			       COALESCE(SUM(fuel_cost), 0)::double precision,
			       COALESCE(SUM(has_anomaly), 0)::int
			FROM trip_base
			GROUP BY driver_uid, driver_name, driver_type
			ORDER BY SUM(delta_km) DESC, driver_name ASC
		`, tenantID, vehID, from, to)
		if qErr != nil {
			return qErr
		}
		defer rows.Close()
		for rows.Next() {
			var it DriverEfficiencyItem
			if sErr := rows.Scan(
				&it.DriverID, &it.DriverName, &it.DriverType,
				&it.TripCount, &it.TotalKM, &it.TotalLiters, &it.TotalFuelCostIDR, &it.AnomalyCount,
			); sErr == nil {
				it.TotalLiters = round2(it.TotalLiters)
				it.TotalFuelCostIDR = round2(it.TotalFuelCostIDR)
				if it.TotalKM > 0 {
					it.FuelCostPerKM = ptrFloat2(it.TotalFuelCostIDR / float64(it.TotalKM))
					if it.TotalLiters > 0 {
						it.AvgKMPerLiter = ptrFloat2(float64(it.TotalKM) / it.TotalLiters)
					}
				}
				items = append(items, it)
			}
		}
		return nil
	})
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "VEHICLE_DRIVER_EFFICIENCY_FAILED", err.Error())
		return
	}

	_ = middleware.GetRequestMeta
	writeOK(w, http.StatusOK, "Korelasi efisiensi BBM per supir berhasil dimuat.", map[string]any{
		"vehicle_id":  vehID,
		"period_from": from.Format("2006-01-02"),
		"period_to":   to.Format("2006-01-02"),
		"drivers":     items,
	})
}

func derefFloat(p *float64, fallback float64) float64 {
	if p == nil {
		return fallback
	}
	return *p
}
