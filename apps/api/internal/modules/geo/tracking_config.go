package geo

import (
	"context"
	"database/sql"
	"errors"
	"strings"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

// TrackingPolicySnapshot holds the 3-layer GPS tracking settings from sys_tenant_policies.
type TrackingPolicySnapshot struct {
	LiveTrackingEnabled    bool
	GPSWatchdogMode        string
	TrackingInternalDriver bool
	TrackingSelfDrive      bool
	TrackingExternalDriver bool
	GPSPingMovingSec       int
	GPSPingIdleSec         int
}

// EffectiveTrackingConfig is the resolved tracking policy returned to Mobile & Watchdog.
type EffectiveTrackingConfig struct {
	TrackingActive  bool   `json:"tracking_active"`
	WatchdogMode    string `json:"watchdog_mode"`
	PingMovingSec   int    `json:"ping_moving_sec"`
	PingIdleSec     int    `json:"ping_idle_sec"`
	VehicleOverride string `json:"vehicle_override"`
	DriverMode      string `json:"driver_mode"`
	ReasonLabel     string `json:"reason_label"`
}

// DefaultTrackingPolicySnapshot returns safe schema defaults when no tenant row exists yet.
func DefaultTrackingPolicySnapshot() TrackingPolicySnapshot {
	return TrackingPolicySnapshot{
		LiveTrackingEnabled:    true,
		GPSWatchdogMode:        "SHADOW_LOG_ONLY",
		TrackingInternalDriver: true,
		TrackingSelfDrive:      false,
		TrackingExternalDriver: false,
		GPSPingMovingSec:       30,
		GPSPingIdleSec:         180,
	}
}

// ResolveTrackingConfig deterministically resolves the 3-layer tracking control priority:
//  1. Global live_tracking_enabled = false => tracking_active = false, watchdog = OFF
//  2. Vehicle override: FORCE_OFF => false; FORCE_ON / HARDWARE_GPS => true
//  3. DEFAULT => follow driver_mode toggle (INTERNAL_DRIVER / SELF / EXTERNAL_DRIVER / VENDOR_DRIVER)
func ResolveTrackingConfig(pol TrackingPolicySnapshot, vehicleOverride, driverMode string) EffectiveTrackingConfig {
	ov := strings.ToUpper(strings.TrimSpace(vehicleOverride))
	if ov == "" {
		ov = "DEFAULT"
	}
	dm := strings.ToUpper(strings.TrimSpace(driverMode))
	if dm == "" {
		dm = "INTERNAL_DRIVER"
	}

	mode := strings.ToUpper(strings.TrimSpace(pol.GPSWatchdogMode))
	switch mode {
	case "OFF", "SHADOW_LOG_ONLY", "STRICT_ALERT":
	default:
		mode = "SHADOW_LOG_ONLY"
	}

	movingSec := pol.GPSPingMovingSec
	if movingSec < 5 {
		movingSec = 30
	}
	idleSec := pol.GPSPingIdleSec
	if idleSec < 15 {
		idleSec = 180
	}

	out := EffectiveTrackingConfig{
		WatchdogMode:    mode,
		PingMovingSec:   movingSec,
		PingIdleSec:     idleSec,
		VehicleOverride: ov,
		DriverMode:      dm,
	}

	// Layer 1: Global kill-switch overrides everything
	if !pol.LiveTrackingEnabled {
		out.TrackingActive = false
		out.WatchdogMode = "OFF"
		out.ReasonLabel = "Pelacakan GPS nonaktif secara global oleh Admin"
		return out
	}

	// Layer 2: Vehicle-level override
	switch ov {
	case "FORCE_OFF":
		out.TrackingActive = false
		out.ReasonLabel = "Pelacakan GPS dinonaktifkan khusus kendaraan ini (FORCE_OFF)"
		return out
	case "FORCE_ON":
		out.TrackingActive = true
		out.ReasonLabel = "Pelacakan GPS diwajibkan khusus kendaraan ini (FORCE_ON)"
		return out
	case "HARDWARE_GPS":
		out.TrackingActive = true
		out.ReasonLabel = "Kendaraan menggunakan perangkat Hardware GPS tracker"
		return out
	}

	// Layer 3: Driver-mode toggle
	switch dm {
	case "SELF":
		out.TrackingActive = pol.TrackingSelfDrive
		if out.TrackingActive {
			out.ReasonLabel = "Pelacakan GPS aktif untuk mode lepas kunci (SELF)"
		} else {
			out.ReasonLabel = "Pelacakan GPS nonaktif untuk mode lepas kunci (SELF)"
		}
	case "EXTERNAL_DRIVER", "VENDOR_DRIVER":
		out.TrackingActive = pol.TrackingExternalDriver
		if out.TrackingActive {
			out.ReasonLabel = "Pelacakan GPS aktif untuk supir eksternal / vendor"
		} else {
			out.ReasonLabel = "Pelacakan GPS nonaktif untuk supir eksternal / vendor"
		}
	default:
		out.TrackingActive = pol.TrackingInternalDriver
		if out.TrackingActive {
			out.ReasonLabel = "Pelacakan GPS aktif untuk supir internal"
		} else {
			out.ReasonLabel = "Pelacakan GPS nonaktif untuk supir internal"
		}
	}
	return out
}

// LoadTrackingPolicy reads the 3-layer tracking policy from sys_tenant_policies.
func LoadTrackingPolicy(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID) (TrackingPolicySnapshot, error) {
	pol := DefaultTrackingPolicySnapshot()
	err := tx.QueryRow(ctx, `
		SELECT
			COALESCE(live_tracking_enabled, TRUE),
			COALESCE(gps_watchdog_mode, 'SHADOW_LOG_ONLY'),
			COALESCE(tracking_internal_driver, TRUE),
			COALESCE(tracking_self_drive, FALSE),
			COALESCE(tracking_external_driver, FALSE),
			COALESCE(gps_ping_moving_sec, 30),
			COALESCE(gps_ping_idle_sec, 180)
		FROM sys_tenant_policies
		WHERE tenant_id = $1
	`, tenantID).Scan(
		&pol.LiveTrackingEnabled,
		&pol.GPSWatchdogMode,
		&pol.TrackingInternalDriver,
		&pol.TrackingSelfDrive,
		&pol.TrackingExternalDriver,
		&pol.GPSPingMovingSec,
		&pol.GPSPingIdleSec,
	)
	if err != nil && !errors.Is(err, pgx.ErrNoRows) {
		return pol, err
	}
	return pol, nil
}

// LoadVehicleTrackingOverride reads flt_vehicles.tracking_override (defaults to "DEFAULT").
func LoadVehicleTrackingOverride(ctx context.Context, tx pgx.Tx, tenantID, vehicleID uuid.UUID) string {
	var ov sql.NullString
	if err := tx.QueryRow(ctx, `
		SELECT tracking_override FROM flt_vehicles WHERE tenant_id = $1 AND id = $2
	`, tenantID, vehicleID).Scan(&ov); err != nil || !ov.Valid || strings.TrimSpace(ov.String) == "" {
		return "DEFAULT"
	}
	return strings.ToUpper(strings.TrimSpace(ov.String))
}
