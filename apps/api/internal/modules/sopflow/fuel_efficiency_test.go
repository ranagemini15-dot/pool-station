package sopflow

import (
	"math"
	"testing"
	"time"
)

func floatPtr(v float64) *float64 { return &v }
func intPtr(v int) *int           { return &v }

func almostEqual(a, b, tol float64) bool {
	return math.Abs(a-b) <= tol
}

func hasFlag(flags []string, target string) bool {
	for _, f := range flags {
		if f == target {
			return true
		}
	}
	return false
}

func TestComputeTripFuelAnalyticsRealWorldPertalite(t *testing.T) {
	// Kasus riil wajib: Pertalite Rp 10.000/L, bon Rp 500.000 (50L), jarak 120 km
	// Tangki 60L, BBM awal 20% -> akhir 80%
	// Ekspektasi:
	//   cash_out_fuel_cost_per_km = 4166.67, raw_km_per_liter = 2.40
	//   estimated_liters_used = 14L
	//   tank_adjusted_km_per_liter = 8.57, tank_adjusted_cost_per_km = 1166.67
	now := time.Date(2026, 12, 29, 10, 0, 0, 0, time.UTC)
	end := now.Add(4 * time.Hour)

	res := ComputeTripFuelAnalytics(TripFuelAnalyticsInput{
		StartOdometerKM:    intPtr(10000),
		EndOdometerKM:      intPtr(10120),
		TankCapacityLiters: floatPtr(60),
		StartFuelPct:       intPtr(20),
		EndFuelPct:         intPtr(80),
		WindowStart:        &now,
		WindowEnd:          &end,
		Expenses: []FuelExpenseSample{
			{
				Category:          "FUEL",
				Amount:            500000,
				Liters:            floatPtr(50),
				UnitPricePerLiter: floatPtr(10000),
				ExpenseDate:       now.Add(1 * time.Hour),
			},
			{
				Category:    "ETOLL",
				Amount:      100000,
				ExpenseDate: now.Add(2 * time.Hour),
			},
		},
	})

	if res.OdometerDeltaKM == nil || *res.OdometerDeltaKM != 120 {
		t.Fatalf("expected odometer_delta_km=120, got %+v", res.OdometerDeltaKM)
	}
	if res.CashOutFuelCostPerKM == nil || !almostEqual(*res.CashOutFuelCostPerKM, 4166.67, 0.01) {
		t.Fatalf("expected cash_out_fuel_cost_per_km=4166.67, got %v", res.CashOutFuelCostPerKM)
	}
	if res.RawKMPerLiter == nil || !almostEqual(*res.RawKMPerLiter, 2.40, 0.01) {
		t.Fatalf("expected raw_km_per_liter=2.40, got %v", res.RawKMPerLiter)
	}
	if res.TankAdjustedStatus != "OK" {
		t.Fatalf("expected tank_adjusted_status=OK, got %s", res.TankAdjustedStatus)
	}
	if res.EstimatedLitersUsed == nil || !almostEqual(*res.EstimatedLitersUsed, 14.0, 0.01) {
		t.Fatalf("expected estimated_liters_used=14.0, got %v", res.EstimatedLitersUsed)
	}
	if res.TankAdjustedKMPerLiter == nil || !almostEqual(*res.TankAdjustedKMPerLiter, 8.57, 0.01) {
		t.Fatalf("expected tank_adjusted_km_per_liter=8.57, got %v", res.TankAdjustedKMPerLiter)
	}
	if res.TankAdjustedCostPerKM == nil || !almostEqual(*res.TankAdjustedCostPerKM, 1166.67, 0.01) {
		t.Fatalf("expected tank_adjusted_cost_per_km=1166.67, got %v", res.TankAdjustedCostPerKM)
	}
	if res.CashOutTotalCostPerKM == nil || !almostEqual(*res.CashOutTotalCostPerKM, 5000.0, 0.01) {
		t.Fatalf("expected cash_out_total_cost_per_km=5000.0, got %v", res.CashOutTotalCostPerKM)
	}
	if res.TankRemainingNote == "" {
		t.Fatalf("expected tank_remaining_note to explain surplus fuel left in tank")
	}
	if len(res.AnomalyFlags) != 0 {
		t.Fatalf("expected zero anomalies, got %v", res.AnomalyFlags)
	}
}

func TestComputeTripFuelAnalyticsZeroDivisionSafety(t *testing.T) {
	res := ComputeTripFuelAnalytics(TripFuelAnalyticsInput{
		StartOdometerKM: intPtr(5000),
		EndOdometerKM:   intPtr(5000), // delta_km = 0
		Expenses: []FuelExpenseSample{
			{Category: "FUEL", Amount: 200000, Liters: floatPtr(20)},
		},
	})
	if res.CashOutFuelCostPerKM != nil || res.RawKMPerLiter != nil {
		t.Fatalf("expected nil per-km/per-liter when delta_km=0, got %+v", res)
	}
	if res.TankAdjustedStatus != "INSUFFICIENT_DATA" {
		t.Fatalf("expected INSUFFICIENT_DATA, got %s", res.TankAdjustedStatus)
	}
	if res.FullToFullStatus != "INSUFFICIENT_DATA" {
		t.Fatalf("expected INSUFFICIENT_DATA for full-to-full, got %s", res.FullToFullStatus)
	}
}

func TestComputeTripFuelAnalyticsAnomalies(t *testing.T) {
	start := time.Date(2026, 12, 29, 8, 0, 0, 0, time.UTC)
	end := start.Add(2 * time.Hour)

	res := ComputeTripFuelAnalytics(TripFuelAnalyticsInput{
		StartOdometerKM:       intPtr(1000),
		EndOdometerKM:         intPtr(1100), // delta 100 km
		PrevVehicleOdometerKM: intPtr(1200), // rollback!
		GPSDistanceKM:         floatPtr(40), // 60% variance -> mismatch!
		GPSPointCount:         15,
		TankCapacityLiters:    floatPtr(60),
		BaselineKMPerLiter:    floatPtr(12), // 70% threshold = 8.4 km/L
		StartFuelPct:          intPtr(50),
		EndFuelPct:            intPtr(50),
		WindowStart:           &start,
		WindowEnd:             &end,
		HasFullTankInTrip:     true,
		PrevFullTankOdoKM:     intPtr(900), // full delta 200 km / 65L = 3.08 km/L -> outlier!
		FullTankLitersSince:   65,
		FullTankCostSinceIDR:  650000,
		Expenses: []FuelExpenseSample{
			{
				Category:    "FUEL",
				Amount:      650000,
				Liters:      floatPtr(65), // > 60 * 1.05 = 63L -> OVER_TANK_CAPACITY
				IsFullTank:  true,
				ExpenseDate: start.Add(-2 * time.Hour), // outside trip window!
			},
		},
	})

	for _, flag := range []string{
		"OVER_TANK_CAPACITY",
		"LOW_EFFICIENCY_OUTLIER",
		"OUTSIDE_TRIP_WINDOW",
		"ODOMETER_ROLLBACK",
		"GPS_ODOMETER_MISMATCH",
	} {
		if !hasFlag(res.AnomalyFlags, flag) {
			t.Errorf("expected anomaly flag %s in %v", flag, res.AnomalyFlags)
		}
	}
	if res.FullToFullStatus != "OK" {
		t.Fatalf("expected FullToFullStatus=OK, got %s", res.FullToFullStatus)
	}
}

func TestComputeVehicleTrueTCOOwnedVsRented(t *testing.T) {
	// OWNED: 30 days, dep=3jt/bln (36jt/thn) + pajak/asuransi=6jt/thn => 42jt * 30/365 = 3,452,054.79
	owned := ComputeVehicleTrueTCO(VehicleTCOInput{
		OwnershipType:       "OWNED",
		PeriodDays:          30,
		MonthlyDepreciation: 3_000_000,
		AnnualFixedCostIDR:  6_000_000,
		TotalKM:             1000,
		ActiveHours:         120, // 120 / 720 = 16.67%
		TotalFuelLiters:     100,
		TotalFuelCostIDR:    1_000_000,
		TotalTollParkingIDR: 200_000,
		TotalMaintenanceIDR: 300_000,
		BaselineKMPerLiter:  floatPtr(11),
	})
	if !almostEqual(owned.FixedCostProratedIDR, 3452054.79, 1.0) {
		t.Fatalf("expected owned fixed cost ~3452054.79, got %.2f", owned.FixedCostProratedIDR)
	}
	if owned.LowUtilizationFlag {
		t.Fatalf("expected LowUtilizationFlag=false for 1000 km & 16.67%%")
	}
	if owned.EfficiencyGrade != "EFISIEN" {
		t.Fatalf("expected EFISIEN, got %s", owned.EfficiencyGrade)
	}

	// RENTED: 30 days, rental=6jt/bln, quota=2000km, actual=2500km -> excess 500km * (6jt/2000) = 1.5jt
	rented := ComputeVehicleTrueTCO(VehicleTCOInput{
		OwnershipType:      "RENTED",
		PeriodDays:         30,
		MonthlyRentalCost:  6_000_000,
		KMQuotaLimit:       intPtr(2000),
		TotalKM:            2500,
		ActiveHours:        200,
		TotalFuelLiters:    250,
		TotalFuelCostIDR:   2_500_000,
		BaselineKMPerLiter: floatPtr(14), // 10 km/L vs 14 = -28.57% -> BOROS_EVALUASI
	})
	if !almostEqual(rented.OverQuotaPenaltyIDR, 1_500_000, 0.1) {
		t.Fatalf("expected over-quota penalty 1500000, got %.2f", rented.OverQuotaPenaltyIDR)
	}
	if rented.EfficiencyGrade != "BOROS_EVALUASI" {
		t.Fatalf("expected BOROS_EVALUASI, got %s", rented.EfficiencyGrade)
	}

	// Low utilization check on idle vehicle
	idle := ComputeVehicleTrueTCO(VehicleTCOInput{
		OwnershipType:     "RENTED",
		PeriodDays:        30,
		MonthlyRentalCost: 5_000_000,
		TotalKM:           50,
		ActiveHours:       10,
	})
	if !idle.LowUtilizationFlag {
		t.Fatalf("expected LowUtilizationFlag=true for idle rented unit")
	}
}
