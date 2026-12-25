-- ============================================================================
-- Migration   : 000015_vehicle_pm_schedules_medical.up.sql
-- Project     : Pool Station Enterprise (PM Schedules, Checklists, Medical History & Rental Care)
-- Target DB   : pool_station_db (PostgreSQL 16 + PostGIS, RLS Multi-Tenant)
-- Agent Notes : Additive only. Explicitly declares ENABLE/FORCE RLS and CREATE POLICY.
-- ============================================================================

BEGIN;

CREATE TABLE IF NOT EXISTS flt_maintenance_programs (
    id                        UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id                 UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    vehicle_id                UUID NOT NULL REFERENCES flt_vehicles(id) ON DELETE CASCADE,
    program_type              VARCHAR(40) NOT NULL CHECK (program_type IN (
                                  'OIL_CHANGE', 'PERIODIC_SERVICE', 'TIRE_REPLACEMENT',
                                  'MONTHLY_INSPECTION', 'ANNUAL_SERVICE',
                                  'RENTAL_MAINTENANCE', 'CONTRACT_RENEWAL'
                              )),
    title                     VARCHAR(160) NOT NULL,
    cadence_type              VARCHAR(20) NOT NULL CHECK (cadence_type IN (
                                  'MONTHLY', 'ANNUAL', 'ODOMETER', 'HYBRID', 'CONTRACT_END'
                              )),
    interval_months           INT,
    interval_km               INT,
    reminder_days_before      INT NOT NULL DEFAULT 14,
    reminder_km_before        INT NOT NULL DEFAULT 1000,
    responsibility            VARCHAR(20) NOT NULL DEFAULT 'INTERNAL_GA' CHECK (responsibility IN (
                                  'INTERNAL_GA', 'RENTAL_VENDOR'
                              )),
    vendor_id                 UUID REFERENCES flt_rental_vendors(id) ON DELETE SET NULL,
    requires_replacement_unit BOOLEAN NOT NULL DEFAULT FALSE,
    checklist_items_json      JSONB NOT NULL DEFAULT '[]'::jsonb,
    last_done_date            DATE,
    last_done_km              INT,
    next_due_date             DATE,
    next_due_km               INT,
    status                    VARCHAR(25) NOT NULL DEFAULT 'SCHEDULED' CHECK (status IN (
                                  'SCHEDULED', 'DUE_SOON', 'OVERDUE',
                                  'VENDOR_COORDINATING', 'IN_SERVICE', 'COMPLETED', 'PAUSED'
                              )),
    vendor_ticket_ref         VARCHAR(100),
    notes                     TEXT,
    is_active                 BOOLEAN NOT NULL DEFAULT TRUE,
    created_at                TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at                TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_flt_maint_prog_vehicle
    ON flt_maintenance_programs (tenant_id, vehicle_id, is_active, next_due_date);
CREATE INDEX IF NOT EXISTS idx_flt_maint_prog_status
    ON flt_maintenance_programs (tenant_id, status, responsibility) WHERE is_active = TRUE;

CREATE UNIQUE INDEX IF NOT EXISTS uq_flt_maint_prog_vehicle_type
    ON flt_maintenance_programs (tenant_id, vehicle_id, program_type)
    WHERE is_active = TRUE;

ALTER TABLE flt_maintenance_programs ENABLE ROW LEVEL SECURITY;
ALTER TABLE flt_maintenance_programs FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS p_flt_maintenance_programs_iso ON flt_maintenance_programs;
CREATE POLICY p_flt_maintenance_programs_iso ON flt_maintenance_programs
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

DROP TRIGGER IF EXISTS trg_flt_maintenance_programs_updated ON flt_maintenance_programs;
CREATE TRIGGER trg_flt_maintenance_programs_updated
    BEFORE UPDATE ON flt_maintenance_programs
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

CREATE TABLE IF NOT EXISTS flt_vehicle_medical_records (
    id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id             UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    vehicle_id            UUID NOT NULL REFERENCES flt_vehicles(id) ON DELETE CASCADE,
    program_id            UUID REFERENCES flt_maintenance_programs(id) ON DELETE SET NULL,
    work_order_id         UUID REFERENCES ops_work_orders(id) ON DELETE SET NULL,
    vendor_id             UUID REFERENCES flt_rental_vendors(id) ON DELETE SET NULL,
    record_type           VARCHAR(40) NOT NULL CHECK (record_type IN (
                              'OIL_CHANGE', 'PERIODIC_SERVICE', 'TIRE_REPLACEMENT',
                              'MONTHLY_CHECKLIST', 'ANNUAL_CHECKLIST', 'REPAIR',
                              'RENTAL_VENDOR_SERVICE', 'CONTRACT_RENEWAL', 'INSPECTION'
                          )),
    performed_date        DATE NOT NULL,
    odometer_km           INT,
    provider_name         VARCHAR(150),
    responsibility        VARCHAR(20) NOT NULL DEFAULT 'INTERNAL_GA' CHECK (responsibility IN (
                              'INTERNAL_GA', 'RENTAL_VENDOR'
                          )),
    covered_by_rental     BOOLEAN NOT NULL DEFAULT FALSE,
    cost_amount           NUMERIC(15, 2) NOT NULL DEFAULT 0,
    summary               VARCHAR(220) NOT NULL,
    findings              TEXT,
    checklist_result_json JSONB NOT NULL DEFAULT '[]'::jsonb,
    next_recommended_date DATE,
    next_recommended_km   INT,
    replacement_plate     VARCHAR(30),
    performed_by          UUID REFERENCES emp_user(id) ON DELETE SET NULL,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_flt_med_rec_vehicle
    ON flt_vehicle_medical_records (tenant_id, vehicle_id, performed_date DESC, created_at DESC);

ALTER TABLE flt_vehicle_medical_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE flt_vehicle_medical_records FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS p_flt_vehicle_medical_records_iso ON flt_vehicle_medical_records;
CREATE POLICY p_flt_vehicle_medical_records_iso ON flt_vehicle_medical_records
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

COMMIT;
