-- 000020_trip_mel_battery_fatigue_and_damage_map.up.sql
-- Additive MEL (Go / Go-with-Defect / No-Go), Anti-Pencil-Whipping, 2D Damage Map,
-- Battery Resilience, Moving/Standby Time Decomposition, Fallback Close, and
-- Driver Post-WO Repair Verification columns.
--
-- Strictly additive on existing additive tables:
--   - bkg_driver_assignments (000012, explicit RLS preserved)
--   - bkg_sop_workflows      (000010, explicit RLS preserved)
--   - ops_issues             (000004, explicit RLS preserved)
-- ZERO modifications to the 23 core tables in 000001_init_schema.
-- ZERO modifications to migrations 000018 or 000019.
-- NO dynamic DO $$ / EXECUTE blocks.

ALTER TABLE bkg_driver_assignments
    ADD COLUMN IF NOT EXISTS preflight_duration_sec INT,
    ADD COLUMN IF NOT EXISTS preflight_declaration BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS preflight_declared_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS acknowledged_open_issue_ids JSONB NOT NULL DEFAULT '[]'::jsonb,
    ADD COLUMN IF NOT EXISTS driver_clearance_status VARCHAR(20)
        CHECK (driver_clearance_status IS NULL OR driver_clearance_status IN ('GO', 'GO_WITH_DEFECT', 'NO_GO')),
    ADD COLUMN IF NOT EXISTS preflight_damage_pins JSONB NOT NULL DEFAULT '[]'::jsonb,
    ADD COLUMN IF NOT EXISTS postflight_damage_pins JSONB NOT NULL DEFAULT '[]'::jsonb,
    ADD COLUMN IF NOT EXISTS last_device_battery_pct SMALLINT,
    ADD COLUMN IF NOT EXISTS last_device_is_charging BOOLEAN,
    ADD COLUMN IF NOT EXISTS battery_loss_detected BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS moving_duration_sec INT NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS standby_duration_sec INT NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS telemetry_coverage_pct NUMERIC(5,2),
    ADD COLUMN IF NOT EXISTS last_telemetry_point_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS closed_by_fallback_user_id UUID REFERENCES emp_user(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS fallback_close_reason TEXT;

ALTER TABLE bkg_sop_workflows
    ADD COLUMN IF NOT EXISTS preflight_duration_sec INT,
    ADD COLUMN IF NOT EXISTS preflight_declaration BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS preflight_declared_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS acknowledged_open_issue_ids JSONB NOT NULL DEFAULT '[]'::jsonb,
    ADD COLUMN IF NOT EXISTS driver_clearance_status VARCHAR(20)
        CHECK (driver_clearance_status IS NULL OR driver_clearance_status IN ('GO', 'GO_WITH_DEFECT', 'NO_GO')),
    ADD COLUMN IF NOT EXISTS preflight_damage_pins JSONB NOT NULL DEFAULT '[]'::jsonb,
    ADD COLUMN IF NOT EXISTS postflight_damage_pins JSONB NOT NULL DEFAULT '[]'::jsonb,
    ADD COLUMN IF NOT EXISTS last_device_battery_pct SMALLINT,
    ADD COLUMN IF NOT EXISTS last_device_is_charging BOOLEAN,
    ADD COLUMN IF NOT EXISTS battery_loss_detected BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS moving_duration_sec INT NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS standby_duration_sec INT NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS telemetry_coverage_pct NUMERIC(5,2),
    ADD COLUMN IF NOT EXISTS last_telemetry_point_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS closed_by_fallback_user_id UUID REFERENCES emp_user(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS fallback_close_reason TEXT;

ALTER TABLE ops_issues
    ADD COLUMN IF NOT EXISTS driver_verified_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS driver_verified_by UUID REFERENCES emp_user(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS driver_verification_note TEXT;

CREATE INDEX IF NOT EXISTS idx_bkg_driver_assignments_clearance
    ON bkg_driver_assignments (tenant_id, driver_clearance_status)
    WHERE driver_clearance_status IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_bkg_sop_workflows_clearance
    ON bkg_sop_workflows (tenant_id, driver_clearance_status)
    WHERE driver_clearance_status IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_ops_issues_driver_verify
    ON ops_issues (tenant_id, vehicle_id, status, driver_verified_at);

-- Explicit RLS remains enabled and forced on all 3 tables (no dynamic DO $$):
ALTER TABLE bkg_driver_assignments ENABLE ROW LEVEL SECURITY;
ALTER TABLE bkg_driver_assignments FORCE ROW LEVEL SECURITY;
ALTER TABLE bkg_sop_workflows ENABLE ROW LEVEL SECURITY;
ALTER TABLE bkg_sop_workflows FORCE ROW LEVEL SECURITY;
ALTER TABLE ops_issues ENABLE ROW LEVEL SECURITY;
ALTER TABLE ops_issues FORCE ROW LEVEL SECURITY;
