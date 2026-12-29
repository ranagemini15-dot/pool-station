-- 000022_tracking_policy_fuel_efficiency_tco.down.sql
-- Rollback strictly additive columns/indexes added in 000022.

BEGIN;

DROP INDEX IF EXISTS idx_ops_driver_expense_reports_full_tank;
DROP INDEX IF EXISTS idx_ops_trip_expenses_vehicle_full_tank;

ALTER TABLE ops_driver_expense_reports
    DROP COLUMN IF EXISTS is_full_tank,
    DROP COLUMN IF EXISTS unit_price_per_liter,
    DROP COLUMN IF EXISTS fuel_type_code;

ALTER TABLE ops_trip_expenses
    DROP COLUMN IF EXISTS is_full_tank,
    DROP COLUMN IF EXISTS unit_price_per_liter,
    DROP COLUMN IF EXISTS fuel_type_code;

ALTER TABLE flt_vehicles
    DROP COLUMN IF EXISTS annual_fixed_cost_idr,
    DROP COLUMN IF EXISTS default_fuel_type_code,
    DROP COLUMN IF EXISTS baseline_km_per_liter,
    DROP COLUMN IF EXISTS tank_capacity_liters,
    DROP COLUMN IF EXISTS tracking_override;

ALTER TABLE sys_tenant_policies
    DROP COLUMN IF EXISTS gps_ping_idle_sec,
    DROP COLUMN IF EXISTS gps_ping_moving_sec,
    DROP COLUMN IF EXISTS tracking_external_driver,
    DROP COLUMN IF EXISTS tracking_self_drive,
    DROP COLUMN IF EXISTS tracking_internal_driver,
    DROP COLUMN IF EXISTS gps_watchdog_mode,
    DROP COLUMN IF EXISTS live_tracking_enabled;

COMMIT;
