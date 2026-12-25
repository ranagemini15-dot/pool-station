-- Additive migration: Driver-only assignments (non-pool / personal executive vehicles)
-- Preserves all 23 core tables in 000001 untouched.
-- Uses explicit RLS statements (no dynamic DO/EXECUTE blocks).

CREATE TABLE IF NOT EXISTS bkg_driver_assignments (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id       UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    assignment_code VARCHAR(40) NOT NULL,
    driver_id       UUID NOT NULL REFERENCES emp_driver(id) ON DELETE RESTRICT,
    requester_id    UUID NOT NULL REFERENCES emp_user(id) ON DELETE RESTRICT,
    assigned_by     UUID NOT NULL REFERENCES emp_user(id) ON DELETE RESTRICT,
    assignment_type VARCHAR(30) NOT NULL DEFAULT 'DRIVER_ONLY',
    vehicle_note    VARCHAR(200) NOT NULL DEFAULT 'Kendaraan Pribadi / Non-Pool',
    destination     TEXT NOT NULL,
    trip_purpose    VARCHAR(20) NOT NULL DEFAULT 'OPERASIONAL',
    start_time      TIMESTAMPTZ NOT NULL,
    end_time        TIMESTAMPTZ NOT NULL,
    blocked_range   TSTZRANGE NOT NULL,
    status          VARCHAR(20) NOT NULL DEFAULT 'SCHEDULED',
    notes           TEXT,
    cancel_reason   TEXT,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT bkg_driver_assignments_code_uq UNIQUE (tenant_id, assignment_code),
    CONSTRAINT bkg_driver_assignments_type_ck CHECK (assignment_type IN ('DRIVER_ONLY', 'STANDBY_EVENT')),
    CONSTRAINT bkg_driver_assignments_purpose_ck CHECK (trip_purpose = 'OPERASIONAL'),
    CONSTRAINT bkg_driver_assignments_status_ck CHECK (status IN ('SCHEDULED', 'IN_PROGRESS', 'COMPLETED', 'CANCELLED')),
    CONSTRAINT bkg_driver_assignments_time_ck CHECK (end_time > start_time),
    CONSTRAINT bkg_driver_assignments_range_ck CHECK (NOT isempty(blocked_range) AND NOT lower_inf(blocked_range) AND NOT upper_inf(blocked_range))
);

ALTER TABLE bkg_driver_assignments DROP CONSTRAINT IF EXISTS excl_bkg_driver_assign_overlap;
ALTER TABLE bkg_driver_assignments
    ADD CONSTRAINT excl_bkg_driver_assign_overlap
    EXCLUDE USING gist (driver_id WITH =, blocked_range WITH &&)
    WHERE (status IN ('SCHEDULED', 'IN_PROGRESS'));

CREATE INDEX IF NOT EXISTS idx_bkg_driver_assignments_tenant_status
    ON bkg_driver_assignments (tenant_id, status, start_time);

CREATE INDEX IF NOT EXISTS idx_bkg_driver_assignments_driver
    ON bkg_driver_assignments (tenant_id, driver_id, start_time);

DROP TRIGGER IF EXISTS trg_bkg_driver_assignments_updated ON bkg_driver_assignments;
CREATE TRIGGER trg_bkg_driver_assignments_updated
    BEFORE UPDATE ON bkg_driver_assignments
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

ALTER TABLE bkg_driver_assignments ENABLE ROW LEVEL SECURITY;
ALTER TABLE bkg_driver_assignments FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS p_bkg_driver_assignments_iso ON bkg_driver_assignments;
CREATE POLICY p_bkg_driver_assignments_iso ON bkg_driver_assignments
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);
