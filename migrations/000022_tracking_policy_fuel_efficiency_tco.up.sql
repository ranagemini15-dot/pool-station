-- 000022_tracking_policy_fuel_efficiency_tco.up.sql
-- Additive schema for:
--   1. Admin 3-Layer GPS Live Tracking Control & Watchdog Mode
--   2. Vehicle Tank Capacity, Baseline km/L, Default Fuel Type & Annual Fixed Cost
--   3. Fuel Expense Metadata (fuel_type_code, unit_price_per_liter, is_full_tank)
--   4. Idempotent default price_per_liter seed on sys_reference_items (FUEL_TYPE)
--
-- Strictly additive. ZERO modifications to 000001-000021 core or existing migrations.
-- NO dynamic DO $$ / EXECUTE blocks. Explicit RLS statements preserved.

BEGIN;

-- 1. sys_tenant_policies: 3-Layer Live Tracking & Watchdog settings
ALTER TABLE sys_tenant_policies
    ADD COLUMN IF NOT EXISTS live_tracking_enabled BOOLEAN NOT NULL DEFAULT TRUE,
    ADD COLUMN IF NOT EXISTS gps_watchdog_mode VARCHAR(20) NOT NULL DEFAULT 'SHADOW_LOG_ONLY'
        CHECK (gps_watchdog_mode IN ('OFF', 'SHADOW_LOG_ONLY', 'STRICT_ALERT')),
    ADD COLUMN IF NOT EXISTS tracking_internal_driver BOOLEAN NOT NULL DEFAULT TRUE,
    ADD COLUMN IF NOT EXISTS tracking_self_drive BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS tracking_external_driver BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS gps_ping_moving_sec INT NOT NULL DEFAULT 30
        CHECK (gps_ping_moving_sec >= 5 AND gps_ping_moving_sec <= 600),
    ADD COLUMN IF NOT EXISTS gps_ping_idle_sec INT NOT NULL DEFAULT 180
        CHECK (gps_ping_idle_sec >= 15 AND gps_ping_idle_sec <= 3600);

-- 2. flt_vehicles: Per-vehicle tracking override, tank, baseline efficiency & annual fixed cost
ALTER TABLE flt_vehicles
    ADD COLUMN IF NOT EXISTS tracking_override VARCHAR(20) NOT NULL DEFAULT 'DEFAULT'
        CHECK (tracking_override IN ('DEFAULT', 'FORCE_ON', 'FORCE_OFF', 'HARDWARE_GPS')),
    ADD COLUMN IF NOT EXISTS tank_capacity_liters NUMERIC(6,2),
    ADD COLUMN IF NOT EXISTS baseline_km_per_liter NUMERIC(6,2),
    ADD COLUMN IF NOT EXISTS default_fuel_type_code VARCHAR(40),
    ADD COLUMN IF NOT EXISTS annual_fixed_cost_idr NUMERIC(15,2) NOT NULL DEFAULT 0;

-- 3. ops_trip_expenses: Fuel metadata for automatic liter calc & Full-to-Full
ALTER TABLE ops_trip_expenses
    ADD COLUMN IF NOT EXISTS fuel_type_code VARCHAR(40),
    ADD COLUMN IF NOT EXISTS unit_price_per_liter NUMERIC(12,2),
    ADD COLUMN IF NOT EXISTS is_full_tank BOOLEAN NOT NULL DEFAULT FALSE;

-- 4. ops_driver_expense_reports: Mirror fuel metadata for Mobile/Web driver expense flow
ALTER TABLE ops_driver_expense_reports
    ADD COLUMN IF NOT EXISTS fuel_type_code VARCHAR(40),
    ADD COLUMN IF NOT EXISTS unit_price_per_liter NUMERIC(12,2),
    ADD COLUMN IF NOT EXISTS is_full_tank BOOLEAN NOT NULL DEFAULT FALSE;

-- 5. Performance indexes for Full-to-Full lookups
CREATE INDEX IF NOT EXISTS idx_ops_trip_expenses_vehicle_full_tank
    ON ops_trip_expenses (tenant_id, vehicle_id, is_full_tank, created_at DESC)
    WHERE is_full_tank = TRUE;

CREATE INDEX IF NOT EXISTS idx_ops_driver_expense_reports_full_tank
    ON ops_driver_expense_reports (tenant_id, booking_id, is_full_tank, expense_date DESC)
    WHERE is_full_tank = TRUE;

-- 6. Idempotent price_per_liter metadata update on sys_reference_items (FUEL_TYPE)
-- Only sets price_per_liter if the key does not already exist.
UPDATE sys_reference_items
SET metadata = COALESCE(metadata, '{}'::jsonb) || '{"price_per_liter": 10000}'::jsonb, updated_at = NOW()
WHERE category = 'FUEL_TYPE' AND code = 'PERTALITE' AND NOT (COALESCE(metadata, '{}'::jsonb) ? 'price_per_liter');

UPDATE sys_reference_items
SET metadata = COALESCE(metadata, '{}'::jsonb) || '{"price_per_liter": 12950}'::jsonb, updated_at = NOW()
WHERE category = 'FUEL_TYPE' AND code = 'PERTAMAX' AND NOT (COALESCE(metadata, '{}'::jsonb) ? 'price_per_liter');

UPDATE sys_reference_items
SET metadata = COALESCE(metadata, '{}'::jsonb) || '{"price_per_liter": 14400}'::jsonb, updated_at = NOW()
WHERE category = 'FUEL_TYPE' AND code = 'PERTAMAX_TURBO' AND NOT (COALESCE(metadata, '{}'::jsonb) ? 'price_per_liter');

UPDATE sys_reference_items
SET metadata = COALESCE(metadata, '{}'::jsonb) || '{"price_per_liter": 6800}'::jsonb, updated_at = NOW()
WHERE category = 'FUEL_TYPE' AND code = 'BIOSOLAR' AND NOT (COALESCE(metadata, '{}'::jsonb) ? 'price_per_liter');

UPDATE sys_reference_items
SET metadata = COALESCE(metadata, '{}'::jsonb) || '{"price_per_liter": 13900}'::jsonb, updated_at = NOW()
WHERE category = 'FUEL_TYPE' AND code = 'DEXLITE' AND NOT (COALESCE(metadata, '{}'::jsonb) ? 'price_per_liter');

UPDATE sys_reference_items
SET metadata = COALESCE(metadata, '{}'::jsonb) || '{"price_per_liter": 14500}'::jsonb, updated_at = NOW()
WHERE category = 'FUEL_TYPE' AND code = 'PERTAMINA_DEX' AND NOT (COALESCE(metadata, '{}'::jsonb) ? 'price_per_liter');

UPDATE sys_reference_items
SET metadata = COALESCE(metadata, '{}'::jsonb) || '{"price_per_liter": 2466}'::jsonb, updated_at = NOW()
WHERE category = 'FUEL_TYPE' AND code = 'EV_AC_CHARGING' AND NOT (COALESCE(metadata, '{}'::jsonb) ? 'price_per_liter');

UPDATE sys_reference_items
SET metadata = COALESCE(metadata, '{}'::jsonb) || '{"price_per_liter": 2466}'::jsonb, updated_at = NOW()
WHERE category = 'FUEL_TYPE' AND code = 'EV_DC_FAST' AND NOT (COALESCE(metadata, '{}'::jsonb) ? 'price_per_liter');

-- 7. Explicit RLS enforcement on all touched tables (no dynamic DO $$):
ALTER TABLE sys_tenant_policies ENABLE ROW LEVEL SECURITY;
ALTER TABLE sys_tenant_policies FORCE ROW LEVEL SECURITY;
ALTER TABLE flt_vehicles ENABLE ROW LEVEL SECURITY;
ALTER TABLE flt_vehicles FORCE ROW LEVEL SECURITY;
ALTER TABLE ops_trip_expenses ENABLE ROW LEVEL SECURITY;
ALTER TABLE ops_trip_expenses FORCE ROW LEVEL SECURITY;
ALTER TABLE ops_driver_expense_reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE ops_driver_expense_reports FORCE ROW LEVEL SECURITY;
ALTER TABLE sys_reference_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE sys_reference_items FORCE ROW LEVEL SECURITY;

COMMIT;
