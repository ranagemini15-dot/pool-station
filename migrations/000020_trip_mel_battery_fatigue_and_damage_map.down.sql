-- 000020_trip_mel_battery_fatigue_and_damage_map.down.sql

DROP INDEX IF EXISTS idx_ops_issues_driver_verify;
DROP INDEX IF EXISTS idx_bkg_sop_workflows_clearance;
DROP INDEX IF EXISTS idx_bkg_driver_assignments_clearance;

ALTER TABLE ops_issues
    DROP COLUMN IF EXISTS driver_verification_note,
    DROP COLUMN IF EXISTS driver_verified_by,
    DROP COLUMN IF EXISTS driver_verified_at;

ALTER TABLE bkg_sop_workflows
    DROP COLUMN IF EXISTS fallback_close_reason,
    DROP COLUMN IF EXISTS closed_by_fallback_user_id,
    DROP COLUMN IF EXISTS last_telemetry_point_at,
    DROP COLUMN IF EXISTS telemetry_coverage_pct,
    DROP COLUMN IF EXISTS standby_duration_sec,
    DROP COLUMN IF EXISTS moving_duration_sec,
    DROP COLUMN IF EXISTS battery_loss_detected,
    DROP COLUMN IF EXISTS last_device_is_charging,
    DROP COLUMN IF EXISTS last_device_battery_pct,
    DROP COLUMN IF EXISTS postflight_damage_pins,
    DROP COLUMN IF EXISTS preflight_damage_pins,
    DROP COLUMN IF EXISTS driver_clearance_status,
    DROP COLUMN IF EXISTS acknowledged_open_issue_ids,
    DROP COLUMN IF EXISTS preflight_declared_at,
    DROP COLUMN IF EXISTS preflight_declaration,
    DROP COLUMN IF EXISTS preflight_duration_sec;

ALTER TABLE bkg_driver_assignments
    DROP COLUMN IF EXISTS fallback_close_reason,
    DROP COLUMN IF EXISTS closed_by_fallback_user_id,
    DROP COLUMN IF EXISTS last_telemetry_point_at,
    DROP COLUMN IF EXISTS telemetry_coverage_pct,
    DROP COLUMN IF EXISTS standby_duration_sec,
    DROP COLUMN IF EXISTS moving_duration_sec,
    DROP COLUMN IF EXISTS battery_loss_detected,
    DROP COLUMN IF EXISTS last_device_is_charging,
    DROP COLUMN IF EXISTS last_device_battery_pct,
    DROP COLUMN IF EXISTS postflight_damage_pins,
    DROP COLUMN IF EXISTS preflight_damage_pins,
    DROP COLUMN IF EXISTS driver_clearance_status,
    DROP COLUMN IF EXISTS acknowledged_open_issue_ids,
    DROP COLUMN IF EXISTS preflight_declared_at,
    DROP COLUMN IF EXISTS preflight_declaration,
    DROP COLUMN IF EXISTS preflight_duration_sec;
