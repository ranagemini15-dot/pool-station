package geo

import "testing"

func TestResolveTrackingConfigPriority(t *testing.T) {
	base := TrackingPolicySnapshot{
		LiveTrackingEnabled:    true,
		GPSWatchdogMode:        "SHADOW_LOG_ONLY",
		TrackingInternalDriver: true,
		TrackingSelfDrive:      false,
		TrackingExternalDriver: false,
		GPSPingMovingSec:       30,
		GPSPingIdleSec:         180,
	}

	// 1. Global OFF overrides FORCE_ON and HARDWARE_GPS
	globalOff := base
	globalOff.LiveTrackingEnabled = false
	res := ResolveTrackingConfig(globalOff, "FORCE_ON", "INTERNAL_DRIVER")
	if res.TrackingActive {
		t.Fatalf("expected global OFF to override FORCE_ON, got active=true")
	}
	if res.WatchdogMode != "OFF" {
		t.Fatalf("expected watchdog OFF when global OFF, got %s", res.WatchdogMode)
	}

	// 2. FORCE_OFF overrides INTERNAL_DRIVER=true
	res = ResolveTrackingConfig(base, "FORCE_OFF", "INTERNAL_DRIVER")
	if res.TrackingActive {
		t.Fatalf("expected FORCE_OFF to disable tracking")
	}

	// 3. FORCE_ON overrides SELF=false
	res = ResolveTrackingConfig(base, "FORCE_ON", "SELF")
	if !res.TrackingActive {
		t.Fatalf("expected FORCE_ON to enable tracking even when SELF=false")
	}
	if res.WatchdogMode != "SHADOW_LOG_ONLY" {
		t.Fatalf("expected SHADOW_LOG_ONLY mode preserved, got %s", res.WatchdogMode)
	}

	// 4. HARDWARE_GPS always active
	res = ResolveTrackingConfig(base, "HARDWARE_GPS", "EXTERNAL_DRIVER")
	if !res.TrackingActive {
		t.Fatalf("expected HARDWARE_GPS to be active")
	}

	// 5. DEFAULT follows driver_mode toggles
	if ResolveTrackingConfig(base, "DEFAULT", "INTERNAL_DRIVER").TrackingActive != true {
		t.Fatalf("expected DEFAULT + INTERNAL_DRIVER => true")
	}
	if ResolveTrackingConfig(base, "DEFAULT", "SELF").TrackingActive != false {
		t.Fatalf("expected DEFAULT + SELF => false")
	}
	if ResolveTrackingConfig(base, "DEFAULT", "EXTERNAL_DRIVER").TrackingActive != false {
		t.Fatalf("expected DEFAULT + EXTERNAL_DRIVER => false")
	}

	strict := base
	strict.GPSWatchdogMode = "STRICT_ALERT"
	strict.TrackingSelfDrive = true
	res = ResolveTrackingConfig(strict, "DEFAULT", "SELF")
	if !res.TrackingActive || res.WatchdogMode != "STRICT_ALERT" {
		t.Fatalf("expected active + STRICT_ALERT, got %+v", res)
	}
}
