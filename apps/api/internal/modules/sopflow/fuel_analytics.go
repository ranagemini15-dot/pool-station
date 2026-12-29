package sopflow

import (
	"context"
	"database/sql"
	"fmt"
	"math"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

// FuelEfficiencyAnalytics holds integrated distance, Cash-Out, Tank-Adjusted,
// Full-to-Full efficiency metrics and anomaly flags for a single Trip Dossier.
type FuelEfficiencyAnalytics struct {
	OdometerDeltaKM        *int     `json:"odometer_delta_km,omitempty"`
	GPSDistanceKM          *float64 `json:"gps_distance_km,omitempty"`
	GPSPointCount          int      `json:"gps_point_count"`
	DistanceVariancePct    *float64 `json:"distance_variance_pct,omitempty"`
	TankCapacityLiters     *float64 `json:"tank_capacity_liters,omitempty"`
	BaselineKMPerLiter     *float64 `json:"baseline_km_per_liter,omitempty"`
	StartFuelPct           *int     `json:"start_fuel_pct,omitempty"`
	EndFuelPct             *int     `json:"end_fuel_pct,omitempty"`
	TotalFuelCostIDR       float64  `json:"total_fuel_cost_idr"`
	TotalFuelLiters        float64  `json:"total_fuel_liters"`
	TotalTripCostIDR       float64  `json:"total_trip_cost_idr"`
	CashOutFuelCostPerKM   *float64 `json:"cash_out_fuel_cost_per_km,omitempty"`
	CashOutTotalCostPerKM  *float64 `json:"cash_out_total_cost_per_km,omitempty"`
	RawKMPerLiter          *float64 `json:"raw_km_per_liter,omitempty"`
	EstimatedLitersUsed    *float64 `json:"estimated_liters_used,omitempty"`
	TankAdjustedKMPerLiter *float64 `json:"tank_adjusted_km_per_liter,omitempty"`
	TankAdjustedCostPerKM  *float64 `json:"tank_adjusted_cost_per_km,omitempty"`
	TankAdjustedStatus     string   `json:"tank_adjusted_status"` // OK | INSUFFICIENT_DATA
	TankRemainingNote      string   `json:"tank_remaining_note,omitempty"`
	FullToFullKMPerLiter   *float64 `json:"full_to_full_km_per_liter,omitempty"`
	FullToFullCostPerKM    *float64 `json:"full_to_full_cost_per_km,omitempty"`
	FullToFullStatus       string   `json:"full_to_full_status"` // OK | INSUFFICIENT_DATA
	AnomalyFlags           []string `json:"fuel_anomaly_flags"`
}

// FuelExpenseSample is a normalized expense row fed into ComputeTripFuelAnalytics.
type FuelExpenseSample struct {
	Category          string
	Amount            float64
	Liters            *float64
	UnitPricePerLiter *float64
	IsFullTank        bool
	ExpenseDate       time.Time
}

// TripFuelAnalyticsInput contains all pure inputs for ComputeTripFuelAnalytics.
type TripFuelAnalyticsInput struct {
	StartOdometerKM       *int
	EndOdometerKM         *int
	PrevVehicleOdometerKM *int
	GPSDistanceKM         *float64
	GPSPointCount         int
	TankCapacityLiters    *float64
	BaselineKMPerLiter    *float64
	StartFuelPct          *int
	EndFuelPct            *int
	FallbackUnitPriceIDR  float64
	WindowStart           *time.Time
	WindowEnd             *time.Time
	Expenses              []FuelExpenseSample
	// Full-to-Full inputs (optional, populated from previous is_full_tank event on same vehicle)
	HasFullTankInTrip     bool
	PrevFullTankOdoKM     *int
	FullTankLitersSince   float64
	FullTankCostSinceIDR  float64
}

func round2(v float64) float64 {
	if math.IsNaN(v) || math.IsInf(v, 0) {
		return 0
	}
	return math.Round(v*100) / 100
}

func ptrFloat2(v float64) *float64 {
	if math.IsNaN(v) || math.IsInf(v, 0) {
		return nil
	}
	r := math.Round(v*100) / 100
	return &r
}

func appendUniqueFlag(flags []string, flag string) []string {
	for _, existing := range flags {
		if existing == flag {
			return flags
		}
	}
	return append(flags, flag)
}

// ComputeTripFuelAnalytics computes Cash-Out, Tank-Adjusted, Full-to-Full efficiency
// metrics and anomaly flags. Strictly safe against divide-by-zero, NaN, Infinity, or negative values.
func ComputeTripFuelAnalytics(in TripFuelAnalyticsInput) FuelEfficiencyAnalytics {
	out := FuelEfficiencyAnalytics{
		GPSPointCount:      in.GPSPointCount,
		TankCapacityLiters: in.TankCapacityLiters,
		BaselineKMPerLiter: in.BaselineKMPerLiter,
		StartFuelPct:       in.StartFuelPct,
		EndFuelPct:         in.EndFuelPct,
		TankAdjustedStatus: "INSUFFICIENT_DATA",
		FullToFullStatus:   "INSUFFICIENT_DATA",
		AnomalyFlags:       make([]string, 0),
	}

	// 1. Distance & odometer rollback check
	var deltaKM int
	if in.StartOdometerKM != nil && in.EndOdometerKM != nil {
		diff := *in.EndOdometerKM - *in.StartOdometerKM
		if diff < 0 {
			out.AnomalyFlags = appendUniqueFlag(out.AnomalyFlags, "ODOMETER_ROLLBACK")
		} else {
			deltaKM = diff
			dCopy := diff
			out.OdometerDeltaKM = &dCopy
		}
	}
	if in.StartOdometerKM != nil && in.PrevVehicleOdometerKM != nil && *in.StartOdometerKM < *in.PrevVehicleOdometerKM {
		out.AnomalyFlags = appendUniqueFlag(out.AnomalyFlags, "ODOMETER_ROLLBACK")
	}

	// 2. GPS vs Odometer cross-check
	if in.GPSDistanceKM != nil && !math.IsNaN(*in.GPSDistanceKM) && !math.IsInf(*in.GPSDistanceKM, 0) && *in.GPSDistanceKM >= 0 {
		out.GPSDistanceKM = ptrFloat2(*in.GPSDistanceKM)
		if deltaKM >= 10 {
			variance := math.Abs(float64(deltaKM)-*in.GPSDistanceKM) / float64(deltaKM) * 100.0
			out.DistanceVariancePct = ptrFloat2(variance)
			if variance > 25.0 {
				out.AnomalyFlags = appendUniqueFlag(out.AnomalyFlags, "GPS_ODOMETER_MISMATCH")
			}
		}
	}

	// 3. Aggregate expenses & per-receipt anomalies
	tankCap := 0.0
	if in.TankCapacityLiters != nil && *in.TankCapacityLiters > 0 {
		tankCap = *in.TankCapacityLiters
	}
	var weightedPriceSum float64
	var weightedLitersSum float64

	for _, ex := range in.Expenses {
		if ex.Amount > 0 {
			out.TotalTripCostIDR += ex.Amount
		}
		isFuel := strings.EqualFold(strings.TrimSpace(ex.Category), "FUEL")
		if isFuel {
			if ex.Amount > 0 {
				out.TotalFuelCostIDR += ex.Amount
			}
			if ex.Liters != nil && *ex.Liters > 0 {
				out.TotalFuelLiters += *ex.Liters
				if tankCap > 0 && *ex.Liters > tankCap*1.05 {
					out.AnomalyFlags = appendUniqueFlag(out.AnomalyFlags, "OVER_TANK_CAPACITY")
				}
				if ex.UnitPricePerLiter != nil && *ex.UnitPricePerLiter > 0 {
					weightedPriceSum += *ex.UnitPricePerLiter * *ex.Liters
					weightedLitersSum += *ex.Liters
				}
			}
			if in.WindowStart != nil && in.WindowEnd != nil && !ex.ExpenseDate.IsZero() {
				ws := in.WindowStart.Add(-30 * time.Minute)
				we := in.WindowEnd.Add(30 * time.Minute)
				if ex.ExpenseDate.Before(ws) || ex.ExpenseDate.After(we) {
					out.AnomalyFlags = appendUniqueFlag(out.AnomalyFlags, "OUTSIDE_TRIP_WINDOW")
				}
			}
		}
	}
	out.TotalFuelCostIDR = round2(out.TotalFuelCostIDR)
	out.TotalFuelLiters = round2(out.TotalFuelLiters)
	out.TotalTripCostIDR = round2(out.TotalTripCostIDR)

	// 4. Cash-Out metrics
	if deltaKM > 0 {
		out.CashOutFuelCostPerKM = ptrFloat2(out.TotalFuelCostIDR / float64(deltaKM))
		out.CashOutTotalCostPerKM = ptrFloat2(out.TotalTripCostIDR / float64(deltaKM))
		if out.TotalFuelLiters > 0 {
			out.RawKMPerLiter = ptrFloat2(float64(deltaKM) / out.TotalFuelLiters)
		}
	}

	// Determine effective price per liter for Tank-Adjusted cost
	effectiveUnitPrice := 0.0
	if out.TotalFuelLiters > 0 && out.TotalFuelCostIDR > 0 {
		effectiveUnitPrice = out.TotalFuelCostIDR / out.TotalFuelLiters
	} else if weightedLitersSum > 0 {
		effectiveUnitPrice = weightedPriceSum / weightedLitersSum
	} else if in.FallbackUnitPriceIDR > 0 {
		effectiveUnitPrice = in.FallbackUnitPriceIDR
	}

	// 5. Tank-Adjusted metrics
	if tankCap > 0 && in.StartFuelPct != nil && in.EndFuelPct != nil {
		startPct := float64(*in.StartFuelPct)
		endPct := float64(*in.EndFuelPct)
		estUsed := ((startPct - endPct) / 100.0 * tankCap) + out.TotalFuelLiters
		estUsed = round2(estUsed)
		if estUsed > 0 && deltaKM > 0 {
			out.EstimatedLitersUsed = ptrFloat2(estUsed)
			out.TankAdjustedKMPerLiter = ptrFloat2(float64(deltaKM) / estUsed)
			if effectiveUnitPrice > 0 {
				out.TankAdjustedCostPerKM = ptrFloat2((estUsed * effectiveUnitPrice) / float64(deltaKM))
			}
			out.TankAdjustedStatus = "OK"
			if endPct > startPct {
				surplusL := round2((endPct - startPct) / 100.0 * tankCap)
				out.TankRemainingNote = fmt.Sprintf(
					"Level BBM akhir (%d%%) lebih tinggi dari awal (%d%%); sekitar %.1f L tersisa di tangki untuk perjalanan berikutnya.",
					*in.EndFuelPct, *in.StartFuelPct, surplusL,
				)
			}
		}
	}

	// 6. Full-to-Full metrics
	if in.HasFullTankInTrip && in.PrevFullTankOdoKM != nil && in.EndOdometerKM != nil {
		fullDelta := *in.EndOdometerKM - *in.PrevFullTankOdoKM
		litersUsed := in.FullTankLitersSince
		if litersUsed <= 0 {
			litersUsed = out.TotalFuelLiters
		}
		costUsed := in.FullTankCostSinceIDR
		if costUsed <= 0 {
			costUsed = out.TotalFuelCostIDR
		}
		if fullDelta > 0 && litersUsed > 0 {
			out.FullToFullKMPerLiter = ptrFloat2(float64(fullDelta) / litersUsed)
			if costUsed > 0 {
				out.FullToFullCostPerKM = ptrFloat2(costUsed / float64(fullDelta))
			}
			out.FullToFullStatus = "OK"
		}
	}

	// 7. Low efficiency outlier vs baseline
	if in.BaselineKMPerLiter != nil && *in.BaselineKMPerLiter > 0 {
		threshold := *in.BaselineKMPerLiter * 0.70
		var primary *float64
		if out.FullToFullStatus == "OK" && out.FullToFullKMPerLiter != nil {
			primary = out.FullToFullKMPerLiter
		} else if out.TankAdjustedStatus == "OK" && out.TankAdjustedKMPerLiter != nil {
			primary = out.TankAdjustedKMPerLiter
		}
		if primary != nil && *primary < threshold {
			out.AnomalyFlags = appendUniqueFlag(out.AnomalyFlags, "LOW_EFFICIENCY_OUTLIER")
		}
	}

	return out
}

// resolveFuelPriceAndLiters looks up default unit price from sys_reference_items (FUEL_TYPE)
// and auto-calculates liters when omitted for FUEL category expenses.
func resolveFuelPriceAndLiters(
	ctx context.Context,
	tx pgx.Tx,
	tenantID uuid.UUID,
	category string,
	amount float64,
	vehicleID *uuid.UUID,
	fuelTypeCode *string,
	unitPrice *float64,
	liters *float64,
) (outCode *string, outPrice *float64, outLiters *float64) {
	if fuelTypeCode != nil {
		c := strings.ToUpper(strings.TrimSpace(*fuelTypeCode))
		if c != "" {
			outCode = &c
		}
	}
	if unitPrice != nil && *unitPrice > 0 {
		p := round2(*unitPrice)
		outPrice = &p
	}
	if liters != nil && *liters > 0 {
		l := round2(*liters)
		outLiters = &l
	}

	if !strings.EqualFold(strings.TrimSpace(category), "FUEL") {
		return outCode, outPrice, outLiters
	}

	if outCode == nil && vehicleID != nil && *vehicleID != uuid.Nil {
		var defCode sql.NullString
		_ = tx.QueryRow(ctx, `
			SELECT default_fuel_type_code FROM flt_vehicles WHERE tenant_id = $1 AND id = $2
		`, tenantID, *vehicleID).Scan(&defCode)
		if defCode.Valid && strings.TrimSpace(defCode.String) != "" {
			c := strings.ToUpper(strings.TrimSpace(defCode.String))
			outCode = &c
		}
	}

	if outPrice == nil && outCode != nil {
		var refPrice sql.NullFloat64
		_ = tx.QueryRow(ctx, `
			SELECT COALESCE((metadata->>'price_per_liter')::double precision, 0)
			FROM sys_reference_items
			WHERE tenant_id = $1 AND category = 'FUEL_TYPE' AND code = $2 AND is_active = TRUE
			LIMIT 1
		`, tenantID, *outCode).Scan(&refPrice)
		if refPrice.Valid && refPrice.Float64 > 0 {
			p := round2(refPrice.Float64)
			outPrice = &p
		}
	}

	if outLiters == nil && outPrice != nil && *outPrice > 0 && amount > 0 {
		calc := round2(amount / *outPrice)
		outLiters = &calc
	}
	return outCode, outPrice, outLiters
}

// loadTripGPSDistanceKM computes distance in KM from geo_telemetry_locations using PostGIS "position".
// Returns (nil, count) when fewer than 2 points exist.
func loadTripGPSDistanceKM(
	ctx context.Context,
	tx pgx.Tx,
	tenantID uuid.UUID,
	bookingID *uuid.UUID,
	vehicleID *uuid.UUID,
	startAt, endAt *time.Time,
) (*float64, int) {
	if bookingID != nil && *bookingID != uuid.Nil {
		var cnt int
		var distM sql.NullFloat64
		if err := tx.QueryRow(ctx, `
			SELECT COUNT(*)::int,
			       CASE WHEN COUNT(*) >= 2
			            THEN ST_Length(ST_MakeLine("position"::geometry ORDER BY recorded_at)::geography)
			            ELSE NULL END
			FROM geo_telemetry_locations
			WHERE tenant_id = $1 AND booking_id = $2
		`, tenantID, *bookingID).Scan(&cnt, &distM); err == nil {
			if cnt >= 2 && distM.Valid {
				km := round2(distM.Float64 / 1000.0)
				return &km, cnt
			}
			return nil, cnt
		}
	}
	if vehicleID != nil && *vehicleID != uuid.Nil && startAt != nil && endAt != nil {
		var cnt int
		var distM sql.NullFloat64
		if err := tx.QueryRow(ctx, `
			SELECT COUNT(*)::int,
			       CASE WHEN COUNT(*) >= 2
			            THEN ST_Length(ST_MakeLine("position"::geometry ORDER BY recorded_at)::geography)
			            ELSE NULL END
			FROM geo_telemetry_locations
			WHERE tenant_id = $1 AND vehicle_id = $2
			  AND recorded_at BETWEEN $3 AND $4
		`, tenantID, *vehicleID, *startAt, *endAt).Scan(&cnt, &distM); err == nil {
			if cnt >= 2 && distM.Valid {
				km := round2(distM.Float64 / 1000.0)
				return &km, cnt
			}
			return nil, cnt
		}
	}
	return nil, 0
}
