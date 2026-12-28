package sopflow

import (
	"strings"
	"testing"
	"time"

	"pool-station/api/internal/pkg"
)

func TestValidateAndStripDamagePins(t *testing.T) {
	pins := []DamagePin{
		{
			View:     "front",
			X:        0.25,
			Y:        0.60,
			Note:     "  Baret halus bumper  ",
			PhotoURL: "/pool/report/image/11111111-1111-1111-1111-111111111111/trips/DRV-1/inspections/202612/a.jpg?exp=999999&sig=abc",
		},
	}
	raw, err := validateAndStripDamagePins(pins)
	if err != nil {
		t.Fatalf("expected valid pins, got error: %v", err)
	}
	if strings.Contains(raw, "?exp=") || strings.Contains(raw, "&sig=") {
		t.Fatalf("expected signature stripped from pin photo_url, got %s", raw)
	}
	if !strings.Contains(raw, `"view":"FRONT"`) || !strings.Contains(raw, `"note":"Baret halus bumper"`) {
		t.Fatalf("expected normalized view and trimmed note, got %s", raw)
	}

	bad := []DamagePin{{View: "LEFT", X: 0.5, Y: 0.5, PhotoURL: "content://media/external/images/12"}}
	if _, err := validateAndStripDamagePins(bad); err == nil {
		t.Fatalf("expected local content:// path in damage pin to be rejected")
	}
}

func TestBatteryLossAndMovingStandbyStep(t *testing.T) {
	start := time.Date(2026, 12, 29, 8, 0, 0, 0, time.UTC)
	bat9 := 9
	notChg := false
	fast := 45.0
	slow := 2.0

	// Initial ping at 08:00 with 9% battery, moving
	s1 := pkg.ComputeTelemetryStep(pkg.TelemetryStepInput{
		TripStartAt:   start,
		RecordedAt:    start.Add(1 * time.Minute),
		SpeedKMH:      &fast,
		NewBatteryPct: &bat9,
		NewIsCharging: &notChg,
	})
	if s1.MovingDurationSec != 1 || s1.StandbyDurationSec != 0 || s1.BatteryLossDetected {
		t.Fatalf("unexpected step1: %+v", s1)
	}

	// Next ping 2 minutes later while stopped -> standby +120s
	t2 := start.Add(3 * time.Minute)
	s2 := pkg.ComputeTelemetryStep(pkg.TelemetryStepInput{
		TripStartAt:     start,
		PrevPointAt:     &s1.LastPointAt,
		PrevBatteryPct:  s1.LastBatteryPct,
		PrevIsCharging:  s1.LastIsCharging,
		PrevMovingSec:   s1.MovingDurationSec,
		PrevStandbySec:  s1.StandbyDurationSec,
		PrevBatteryLoss: s1.BatteryLossDetected,
		RecordedAt:      t2,
		SpeedKMH:        &slow,
		NewBatteryPct:   &bat9,
		NewIsCharging:   &notChg,
	})
	if s2.StandbyDurationSec != 120 || s2.BatteryLossDetected {
		t.Fatalf("unexpected step2: %+v", s2)
	}

	// Next ping 15 minutes later after 9% non-charging -> battery_loss_detected MUST trigger!
	t3 := t2.Add(15 * time.Minute)
	s3 := pkg.ComputeTelemetryStep(pkg.TelemetryStepInput{
		TripStartAt:     start,
		PrevPointAt:     &s2.LastPointAt,
		PrevBatteryPct:  s2.LastBatteryPct,
		PrevIsCharging:  s2.LastIsCharging,
		PrevMovingSec:   s2.MovingDurationSec,
		PrevStandbySec:  s2.StandbyDurationSec,
		PrevBatteryLoss: s2.BatteryLossDetected,
		RecordedAt:      t3,
		SpeedKMH:        &fast,
	})
	if !s3.BatteryLossDetected {
		t.Fatalf("expected battery_loss_detected=true after 15m gap at 9%% non-charging")
	}
	// Step delta must be clamped at 300s (not 900s)
	if s3.MovingDurationSec != 301 {
		t.Fatalf("expected clamped moving_duration_sec=301, got %d", s3.MovingDurationSec)
	}

	// Dynamic evaluation check
	if !pkg.EvaluateBatteryLoss(false, &bat9, &notChg, &t2, t2.Add(12*time.Minute)) {
		t.Fatalf("expected dynamic EvaluateBatteryLoss=true")
	}
	isChg := true
	if pkg.EvaluateBatteryLoss(false, &bat9, &isChg, &t2, t2.Add(12*time.Minute)) {
		t.Fatalf("expected dynamic EvaluateBatteryLoss=false while charging")
	}
}

func TestFuelAndOdometerAnomalyGuard(t *testing.T) {
	sOdo, eOdo := 10000, 9950
	st := time.Date(2026, 12, 29, 8, 0, 0, 0, time.UTC)
	en := time.Date(2026, 12, 29, 12, 0, 0, 0, time.UTC)
	res := pkg.EvaluateFuelAnomalies(pkg.FuelAnomalyInput{
		StartOdometerKM:  &sOdo,
		EndOdometerKM:    &eOdo,
		EffectiveStartAt: &st,
		EffectiveEndAt:   &en,
		ExpenseDates:     []time.Time{st.Add(-5 * time.Hour)},
	})
	got := strings.Join(res.AnomalyFlags, ",")
	if !strings.Contains(got, "ODOMETER_ROLLBACK") || !strings.Contains(got, "RECEIPT_OUTSIDE_TRIP_WINDOW") {
		t.Fatalf("expected rollback and outside window flags, got %q", got)
	}

	s2, e2 := 10000, 10020
	res2 := pkg.EvaluateFuelAnomalies(pkg.FuelAnomalyInput{
		StartOdometerKM: &s2,
		EndOdometerKM:   &e2,
		TotalFuelLiters: 20, // 1 km/L -> unrealistic
		TotalExpenseIDR: 200000,
	})
	if res2.KMPerLiter == nil || *res2.KMPerLiter != 1.0 {
		t.Fatalf("expected km/L=1.0, got %v", res2.KMPerLiter)
	}
	if res2.CostPerKM == nil || *res2.CostPerKM != 10000.0 {
		t.Fatalf("expected cost/km=10000, got %v", res2.CostPerKM)
	}
	if len(res2.AnomalyFlags) == 0 || res2.AnomalyFlags[0] != "UNREALISTIC_CONSUMPTION" {
		t.Fatalf("expected UNREALISTIC_CONSUMPTION, got %v", res2.AnomalyFlags)
	}
}

func TestDriverFatigueGuard(t *testing.T) {
	rest10 := 10.0
	okRes := pkg.EvaluateDriverFatigue(480, &rest10) // 8h work, 10h rest
	if okRes.FatigueWarning {
		t.Fatalf("expected no fatigue warning, got %+v", okRes)
	}

	overWork := pkg.EvaluateDriverFatigue(630, &rest10) // 10.5h work
	if !overWork.FatigueWarning {
		t.Fatalf("expected fatigue warning for >10h work")
	}

	rest6 := 6.0
	shortRest := pkg.EvaluateDriverFatigue(300, &rest6) // 5h work, 6h rest
	if !shortRest.FatigueWarning {
		t.Fatalf("expected fatigue warning for <8h rest")
	}
}

func TestExceptionsOnlyPredicate(t *testing.T) {
	if pkg.IsTripException(pkg.TripExceptionInput{DriverClearanceStatus: "GO"}) {
		t.Fatalf("clean GO trip must not be flagged as exception")
	}
	cases := []struct {
		name string
		in   pkg.TripExceptionInput
	}{
		{"NO_GO", pkg.TripExceptionInput{DriverClearanceStatus: "NO_GO"}},
		{"GO_WITH_DEFECT", pkg.TripExceptionInput{DriverClearanceStatus: "GO_WITH_DEFECT"}},
		{"snagging", pkg.TripExceptionInput{NeedsAttention: true}},
		{"pencil_whipping", pkg.TripExceptionInput{PencilWhippingSuspected: true}},
		{"battery_loss", pkg.TripExceptionInput{BatteryLossDetected: true}},
		{"gps_offline", pkg.TripExceptionInput{GPSOfflineIncidents: 1}},
		{"fuel_anomaly", pkg.TripExceptionInput{FuelAnomalyCount: 1}},
		{"overdue", pkg.TripExceptionInput{IsOverdue: true}},
		{"fatigue", pkg.TripExceptionInput{FatigueWarning: true}},
		{"fallback_close", pkg.TripExceptionInput{FallbackCloseReason: "HP mati total 0%"}},
	}
	for _, tc := range cases {
		if !pkg.IsTripException(tc.in) {
			t.Fatalf("case %s expected IsTripException=true", tc.name)
		}
	}
}

func TestMELNoGoWarrantyAndPencilWhippingFinalize(t *testing.T) {
	dur12 := 12
	it := TripFlightReportItem{
		DriverClearanceStatus: "NO_GO",
		PreflightDurationSec:  &dur12,
		Status:                "COMPLETED",
	}
	finalizeTripMetrics(&it, 0, nil, nil, time.Now().UTC())
	if !it.PencilWhippingSuspected {
		t.Fatalf("expected pencil_whipping_suspected=true for 12s preflight")
	}
	if !it.IsException {
		t.Fatalf("expected NO_GO + pencil_whipping trip to be flagged as exception")
	}
	// Verify warranty metadata structure compiles and carries coverage
	w := VehicleWarrantyInfo{CoverageType: "POWERTRAIN", ComponentCategory: "Mesin & Rem", ProviderName: "Dealer Resmi", ValidUntilDate: "2027-12-31"}
	out := MELOutcome{ClearanceStatus: "NO_GO", VehicleLocked: true, ActiveWarranties: []VehicleWarrantyInfo{w}}
	if !out.VehicleLocked || len(out.ActiveWarranties) != 1 {
		t.Fatalf("unexpected MEL outcome: %+v", out)
	}
}
