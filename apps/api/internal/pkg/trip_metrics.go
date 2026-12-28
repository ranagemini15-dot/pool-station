package pkg

import (
	"math"
	"time"
)

// TelemetryStepInput holds previous state and new telemetry sample for moving/standby decomposition.
type TelemetryStepInput struct {
	TripStartAt      time.Time
	PrevPointAt      *time.Time
	PrevBatteryPct   *int
	PrevIsCharging   *bool
	PrevMovingSec    int
	PrevStandbySec   int
	PrevBatteryLoss  bool
	RecordedAt       time.Time
	SpeedKMH         *float64
	NewBatteryPct    *int
	NewIsCharging    *bool
}

// TelemetryStepResult holds the updated cumulative telemetry metrics.
type TelemetryStepResult struct {
	MovingDurationSec    int
	StandbyDurationSec   int
	TelemetryCoveragePct float64
	BatteryLossDetected  bool
	LastBatteryPct       *int
	LastIsCharging       *bool
	LastPointAt          time.Time
}

// ComputeTelemetryStep calculates incremental moving (> 5 km/h) vs standby duration,
// coverage percentage, and battery-loss flag (gap > 10m after battery <= 10% while not charging).
func ComputeTelemetryStep(in TelemetryStepInput) TelemetryStepResult {
	res := TelemetryStepResult{
		MovingDurationSec:   in.PrevMovingSec,
		StandbyDurationSec:  in.PrevStandbySec,
		BatteryLossDetected: in.PrevBatteryLoss,
		LastBatteryPct:      in.PrevBatteryPct,
		LastIsCharging:      in.PrevIsCharging,
		LastPointAt:         in.RecordedAt,
	}
	if in.NewBatteryPct != nil {
		v := *in.NewBatteryPct
		if v < 0 {
			v = 0
		} else if v > 100 {
			v = 100
		}
		res.LastBatteryPct = &v
	}
	if in.NewIsCharging != nil {
		b := *in.NewIsCharging
		res.LastIsCharging = &b
	}

	if in.PrevPointAt != nil && in.RecordedAt.After(*in.PrevPointAt) {
		gap := in.RecordedAt.Sub(*in.PrevPointAt).Seconds()
		// Detect low-battery signal loss when device goes silent > 10 min after <= 10% battery & not charging.
		if gap > 600 && in.PrevBatteryPct != nil && *in.PrevBatteryPct <= 10 && (in.PrevIsCharging == nil || !*in.PrevIsCharging) {
			res.BatteryLossDetected = true
		}
		// Clamp step delta to 300s to avoid attributing long offline gaps as continuous movement/standby.
		delta := gap
		if delta > 300 {
			delta = 300
		}
		if delta > 0 {
			if in.SpeedKMH != nil && *in.SpeedKMH > 5.0 {
				res.MovingDurationSec += int(math.Round(delta))
			} else {
				res.StandbyDurationSec += int(math.Round(delta))
			}
		}
	} else if in.PrevPointAt == nil {
		// Initial ping counts a 1-second baseline so coverage starts non-zero.
		if in.SpeedKMH != nil && *in.SpeedKMH > 5.0 {
			res.MovingDurationSec += 1
		} else {
			res.StandbyDurationSec += 1
		}
	} else if in.PrevPointAt != nil && in.RecordedAt.Before(*in.PrevPointAt) {
		res.LastPointAt = *in.PrevPointAt
	}

	totalTracked := float64(res.MovingDurationSec + res.StandbyDurationSec)
	elapsed := res.LastPointAt.Sub(in.TripStartAt).Seconds()
	if elapsed < 1 {
		elapsed = 1
	}
	cov := (totalTracked / elapsed) * 100.0
	if cov > 100 {
		cov = 100
	} else if cov < 0 {
		cov = 0
	}
	res.TelemetryCoveragePct = math.Round(cov*100) / 100
	return res
}

// EvaluateBatteryLoss checks dynamically whether a trip suffered a low-battery drop-off
// based on last known battery percentage, charging status, last telemetry timestamp, and reference time.
func EvaluateBatteryLoss(storedFlag bool, lastBatteryPct *int, lastIsCharging *bool, lastPointAt *time.Time, refTime time.Time) bool {
	if storedFlag {
		return true
	}
	if lastBatteryPct == nil || *lastBatteryPct > 10 {
		return false
	}
	if lastIsCharging != nil && *lastIsCharging {
		return false
	}
	if lastPointAt == nil {
		return false
	}
	return refTime.Sub(*lastPointAt) > 10*time.Minute
}

// FuelAnomalyInput carries odometer, fuel, and expense timestamp data for anomaly checks.
type FuelAnomalyInput struct {
	StartOdometerKM  *int
	EndOdometerKM    *int
	TotalFuelLiters  float64
	TotalExpenseIDR  float64
	EffectiveStartAt *time.Time
	EffectiveEndAt   *time.Time
	ExpenseDates     []time.Time
	HasOdoOverride   bool
}

// FuelAnomalyResult holds calculated efficiency metrics and anomaly flag codes.
type FuelAnomalyResult struct {
	DeltaKM      *int
	KMPerLiter   *float64
	CostPerKM    *float64
	AnomalyFlags []string
}

// EvaluateFuelAnomalies computes delta_km, km_per_liter, cost_per_km, and flags
// ODOMETER_ROLLBACK, UNREALISTIC_CONSUMPTION, and RECEIPT_OUTSIDE_TRIP_WINDOW.
func EvaluateFuelAnomalies(in FuelAnomalyInput) FuelAnomalyResult {
	res := FuelAnomalyResult{
		AnomalyFlags: []string{},
	}
	if in.StartOdometerKM != nil && in.EndOdometerKM != nil {
		d := *in.EndOdometerKM - *in.StartOdometerKM
		res.DeltaKM = &d
		if d < 0 && !in.HasOdoOverride {
			res.AnomalyFlags = append(res.AnomalyFlags, "ODOMETER_ROLLBACK")
		}
		if d > 0 && in.TotalFuelLiters > 0 {
			kpl := math.Round((float64(d)/in.TotalFuelLiters)*100) / 100
			res.KMPerLiter = &kpl
			if kpl < 3.0 || kpl > 35.0 {
				res.AnomalyFlags = append(res.AnomalyFlags, "UNREALISTIC_CONSUMPTION")
			}
		}
		if d > 0 && in.TotalExpenseIDR > 0 {
			cpk := math.Round((in.TotalExpenseIDR/float64(d))*100) / 100
			res.CostPerKM = &cpk
		}
	}

	if in.EffectiveStartAt != nil && in.EffectiveEndAt != nil && len(in.ExpenseDates) > 0 {
		winStart := in.EffectiveStartAt.Add(-2 * time.Hour)
		winEnd := in.EffectiveEndAt.Add(2 * time.Hour)
		for _, dt := range in.ExpenseDates {
			if dt.Before(winStart) || dt.After(winEnd) {
				res.AnomalyFlags = append(res.AnomalyFlags, "RECEIPT_OUTSIDE_TRIP_WINDOW")
				break
			}
		}
	}
	return res
}

// FatigueResult summarizes driver fatigue risk based on 24h rolling work and rest gap.
type FatigueResult struct {
	WorkHours24h        float64
	RestHoursSinceLast  *float64
	FatigueWarning      bool
	FatigueReason       string
}

// EvaluateDriverFatigue flags a driver when rolling 24h work exceeds 10h or rest since previous trip is < 8h.
func EvaluateDriverFatigue(workMinutes24h int, restHoursSinceLast *float64) FatigueResult {
	wh := math.Round((float64(workMinutes24h)/60.0)*100) / 100
	res := FatigueResult{
		WorkHours24h:       wh,
		RestHoursSinceLast: restHoursSinceLast,
	}
	if restHoursSinceLast != nil {
		rounded := math.Round((*restHoursSinceLast)*100) / 100
		res.RestHoursSinceLast = &rounded
	}
	overWork := wh > 10.0
	shortRest := res.RestHoursSinceLast != nil && *res.RestHoursSinceLast < 8.0
	if overWork && shortRest {
		res.FatigueWarning = true
		res.FatigueReason = "Jam kerja 24 jam > 10 jam & jeda istirahat < 8 jam"
	} else if overWork {
		res.FatigueWarning = true
		res.FatigueReason = "Akumulasi tugas 24 jam terakhir melebihi 10 jam"
	} else if shortRest {
		res.FatigueWarning = true
		res.FatigueReason = "Jeda istirahat sejak trip sebelumnya kurang dari 8 jam"
	}
	return res
}

// TripExceptionInput captures all exception-first predicate fields.
type TripExceptionInput struct {
	DriverClearanceStatus   string
	NeedsAttention          bool
	PencilWhippingSuspected bool
	BatteryLossDetected     bool
	GPSOfflineIncidents     int
	FuelAnomalyCount        int
	IsOverdue               bool
	FatigueWarning          bool
	FallbackCloseReason     string
}

// IsTripException returns true when a trip requires GA attention under the Exception-First view.
func IsTripException(in TripExceptionInput) bool {
	if in.DriverClearanceStatus == "NO_GO" || in.DriverClearanceStatus == "GO_WITH_DEFECT" {
		return true
	}
	return in.NeedsAttention ||
		in.PencilWhippingSuspected ||
		in.BatteryLossDetected ||
		in.GPSOfflineIncidents > 0 ||
		in.FuelAnomalyCount > 0 ||
		in.IsOverdue ||
		in.FatigueWarning ||
		in.FallbackCloseReason != ""
}
