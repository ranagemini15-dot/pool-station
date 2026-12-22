-- ============================================================================
-- Migration   : 000004_fleetio_enterprise_modules.up.sql
-- Project     : Pool Station Enterprise (PRD v2.6 — Fleetio Adaptation)
-- Target DB   : pool_station_db (PostgreSQL 16 + PostGIS, RLS Multi-Tenant)
-- Scope       : 11 Tabel Aditif (Equipment, Tires, Tire Logs, Warranties,
--               Lifecycle Policies, Issues, Parts Inventory, Work Order Items,
--               Purchase Orders + ERP Bridge, Workflow Rules, Smart Uploads)
-- Agent Notes : Additive only. DILARANG mengubah tabel 000001 maupun 000003.
--               Menggunakan RLS eksplisit (tanpa blok DO/EXECUTE dinamis)
--               agar 100% aman dari error escaping saat dieksekusi runner.
-- ============================================================================

BEGIN;

-- 1. Tool & Equipment Management (Perlengkapan di Mobil / Pool)
CREATE TABLE IF NOT EXISTS flt_equipment (
    id                      UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id               UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    code                    VARCHAR(60) NOT NULL,
    name                    VARCHAR(150) NOT NULL,
    category                VARCHAR(60) NOT NULL,
    serial_number           VARCHAR(100),
    qr_code                 VARCHAR(120),
    assigned_vehicle_id     UUID,
    assigned_pool_id        UUID REFERENCES sys_pools(id) ON DELETE SET NULL,
    assigned_employee_id    UUID,
    condition_status        VARCHAR(20) NOT NULL DEFAULT 'GOOD' CHECK (condition_status IN ('GOOD', 'NEEDS_REPAIR', 'DAMAGED', 'LOST', 'RETIRED')),
    purchase_date           DATE,
    purchase_cost           NUMERIC(15, 2) NOT NULL DEFAULT 0,
    notes                   TEXT,
    is_active               BOOLEAN NOT NULL DEFAULT TRUE,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (tenant_id, code)
);
CREATE INDEX IF NOT EXISTS idx_flt_equipment_vehicle
    ON flt_equipment (tenant_id, assigned_vehicle_id) WHERE is_active = TRUE;

-- 2. Tire Management (Master Ban & Posisi)
CREATE TABLE IF NOT EXISTS flt_tires (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id           UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    vehicle_id          UUID,
    position_code       VARCHAR(20) NOT NULL CHECK (position_code IN ('FL', 'FR', 'RL', 'RR', 'RL_IN', 'RL_OUT', 'RR_IN', 'RR_OUT', 'SPARE', 'STOCK')),
    brand               VARCHAR(80) NOT NULL,
    model               VARCHAR(80),
    size_spec           VARCHAR(40) NOT NULL,
    serial_no           VARCHAR(100),
    dot_code            VARCHAR(20),
    installed_at        DATE,
    installed_km        INT NOT NULL DEFAULT 0,
    initial_tread_mm    NUMERIC(4, 1) NOT NULL DEFAULT 8.0,
    current_tread_mm    NUMERIC(4, 1) NOT NULL DEFAULT 8.0,
    min_tread_mm        NUMERIC(4, 1) NOT NULL DEFAULT 2.0,
    purchase_cost       NUMERIC(15, 2) NOT NULL DEFAULT 0,
    status              VARCHAR(20) NOT NULL DEFAULT 'MOUNTED' CHECK (status IN ('MOUNTED', 'IN_STOCK', 'IN_REPAIR', 'RETIRED')),
    notes               TEXT,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_flt_tires_vehicle
    ON flt_tires (tenant_id, vehicle_id, status);

-- 3. Riwayat Rotasi, Tambal & Inspeksi Ban
CREATE TABLE IF NOT EXISTS flt_tire_logs (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id           UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    tire_id             UUID NOT NULL REFERENCES flt_tires(id) ON DELETE CASCADE,
    vehicle_id          UUID,
    action_type         VARCHAR(20) NOT NULL CHECK (action_type IN ('INSTALL', 'ROTATE', 'INSPECT', 'PATCH', 'ALIGNMENT', 'RETIRE')),
    from_position       VARCHAR(20),
    to_position         VARCHAR(20),
    odometer_km         INT,
    tread_depth_mm      NUMERIC(4, 1),
    psi_pressure        NUMERIC(5, 1),
    cost                NUMERIC(15, 2) NOT NULL DEFAULT 0,
    performed_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    performed_by        UUID,
    notes               TEXT,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_flt_tire_logs_tire
    ON flt_tire_logs (tenant_id, tire_id, performed_at DESC);

-- 4. Warranty Management (Garansi Kendaraan & Suku Cadang)
CREATE TABLE IF NOT EXISTS flt_warranties (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id           UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    vehicle_id          UUID NOT NULL,
    coverage_type       VARCHAR(20) NOT NULL CHECK (coverage_type IN ('VEHICLE', 'POWERTRAIN', 'PART', 'BATTERY', 'TIRE')),
    component_category  VARCHAR(80) NOT NULL,
    policy_number       VARCHAR(100),
    provider_name       VARCHAR(150) NOT NULL,
    provider_contact    VARCHAR(100),
    valid_from_date     DATE NOT NULL,
    valid_until_date    DATE NOT NULL,
    valid_until_km      INT,
    terms_notes         TEXT,
    document_url        TEXT,
    is_active           BOOLEAN NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_warranty_dates CHECK (valid_until_date >= valid_from_date)
);
CREATE INDEX IF NOT EXISTS idx_flt_warranties_vehicle
    ON flt_warranties (tenant_id, vehicle_id, is_active, valid_until_date);

-- 5. Vehicle Lifecycle & Replacement Policy
CREATE TABLE IF NOT EXISTS flt_lifecycle_policies (
    id                          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id                   UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    name                        VARCHAR(120) NOT NULL,
    vehicle_category            VARCHAR(60) NOT NULL,
    ownership_type              VARCHAR(20) NOT NULL DEFAULT 'OWNED' CHECK (ownership_type IN ('OWNED', 'RENTED', 'ALL')),
    max_age_months              INT NOT NULL DEFAULT 60,
    max_odometer_km             INT NOT NULL DEFAULT 150000,
    max_annual_maint_ratio      NUMERIC(5, 2) NOT NULL DEFAULT 25.00,
    target_disposal_value_pct   NUMERIC(5, 2) NOT NULL DEFAULT 30.00,
    warning_threshold_pct       NUMERIC(5, 2) NOT NULL DEFAULT 85.00,
    is_active                   BOOLEAN NOT NULL DEFAULT TRUE,
    created_at                  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at                  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (tenant_id, vehicle_category, ownership_type)
);

-- 6. Vehicle Issue Management (Triage Temuan, DTC OBD, & Safety Recall)
CREATE TABLE IF NOT EXISTS ops_issues (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id           UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    issue_number        VARCHAR(40) NOT NULL,
    vehicle_id          UUID NOT NULL,
    booking_id          UUID,
    source              VARCHAR(20) NOT NULL CHECK (source IN ('INSPECTION', 'MOBILE', 'WEB', 'DTC', 'RECALL', 'DRIVER_REPORT')),
    category            VARCHAR(60) NOT NULL,
    title               VARCHAR(180) NOT NULL,
    description         TEXT,
    dtc_code            VARCHAR(30),
    priority            VARCHAR(15) NOT NULL DEFAULT 'MEDIUM' CHECK (priority IN ('LOW', 'MEDIUM', 'HIGH', 'CRITICAL')),
    is_unsafe_to_drive  BOOLEAN NOT NULL DEFAULT FALSE,
    status              VARCHAR(20) NOT NULL DEFAULT 'OPEN' CHECK (status IN ('OPEN', 'TRIAGED', 'IN_WORK_ORDER', 'RESOLVED', 'CLOSED', 'WONT_FIX')),
    odometer_km         INT,
    photo_urls          JSONB NOT NULL DEFAULT '[]'::jsonb,
    work_order_id       UUID,
    reported_by         UUID,
    assigned_to         UUID,
    resolved_at         TIMESTAMPTZ,
    resolution_notes    TEXT,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (tenant_id, issue_number)
);
CREATE INDEX IF NOT EXISTS idx_ops_issues_triage
    ON ops_issues (tenant_id, status, priority, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_ops_issues_vehicle
    ON ops_issues (tenant_id, vehicle_id, status);

-- 7. Parts & Inventory (Stok Suku Cadang Pool)
CREATE TABLE IF NOT EXISTS ops_parts_inventory (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id           UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    sku                 VARCHAR(60) NOT NULL,
    name                VARCHAR(150) NOT NULL,
    category            VARCHAR(60) NOT NULL,
    unit_of_measure     VARCHAR(20) NOT NULL DEFAULT 'PCS',
    pool_id             UUID REFERENCES sys_pools(id) ON DELETE SET NULL,
    stock_qty           NUMERIC(12, 2) NOT NULL DEFAULT 0,
    min_stock_qty       NUMERIC(12, 2) NOT NULL DEFAULT 0,
    avg_unit_cost       NUMERIC(15, 2) NOT NULL DEFAULT 0,
    preferred_vendor_id UUID,
    storage_location    VARCHAR(100),
    is_active           BOOLEAN NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (tenant_id, sku, pool_id)
);
CREATE INDEX IF NOT EXISTS idx_ops_parts_low_stock
    ON ops_parts_inventory (tenant_id, pool_id) WHERE is_active = TRUE AND stock_qty <= min_stock_qty;

-- 8. Detail Item Jasa & Sparepart pada Work Order
CREATE TABLE IF NOT EXISTS ops_work_order_items (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id           UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    work_order_id       UUID NOT NULL,
    item_type           VARCHAR(20) NOT NULL CHECK (item_type IN ('LABOR', 'PART', 'SUBLET', 'FEE', 'DISCOUNT')),
    part_id             UUID REFERENCES ops_parts_inventory(id) ON DELETE SET NULL,
    description         VARCHAR(200) NOT NULL,
    qty                 NUMERIC(12, 2) NOT NULL DEFAULT 1,
    unit_cost           NUMERIC(15, 2) NOT NULL DEFAULT 0,
    tax_amount          NUMERIC(15, 2) NOT NULL DEFAULT 0,
    subtotal            NUMERIC(15, 2) NOT NULL DEFAULT 0,
    warranty_id         UUID REFERENCES flt_warranties(id) ON DELETE SET NULL,
    warranty_claimed    BOOLEAN NOT NULL DEFAULT FALSE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_ops_wo_items_wo
    ON ops_work_order_items (tenant_id, work_order_id);

-- 9. Purchase Orders (Pengadaan Suku Cadang / Bengkel + ERP SYSPro Bridge)
CREATE TABLE IF NOT EXISTS ops_purchase_orders (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id           UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    po_number           VARCHAR(50) NOT NULL,
    vendor_id           UUID NOT NULL,
    pool_id             UUID REFERENCES sys_pools(id) ON DELETE SET NULL,
    work_order_id       UUID,
    status              VARCHAR(25) NOT NULL DEFAULT 'DRAFT'
                        CHECK (status IN ('DRAFT', 'PENDING_APPROVAL', 'APPROVED', 'ORDERED', 'PARTIAL_RECEIVED', 'RECEIVED', 'CANCELLED')),
    currency            VARCHAR(10) NOT NULL DEFAULT 'IDR',
    subtotal_amount     NUMERIC(15, 2) NOT NULL DEFAULT 0,
    tax_amount          NUMERIC(15, 2) NOT NULL DEFAULT 0,
    total_amount        NUMERIC(15, 2) NOT NULL DEFAULT 0,
    items_json          JSONB NOT NULL DEFAULT '[]'::jsonb,
    notes               TEXT,
    requested_by        UUID NOT NULL,
    approved_by         UUID,
    approved_at         TIMESTAMPTZ,
    erp_sync_status     VARCHAR(20) NOT NULL DEFAULT 'NOT_SYNCED'
                        CHECK (erp_sync_status IN ('NOT_SYNCED', 'PENDING', 'SYNCED', 'FAILED')),
    erp_external_ref    VARCHAR(100),
    erp_synced_at       TIMESTAMPTZ,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (tenant_id, po_number)
);
CREATE INDEX IF NOT EXISTS idx_ops_po_status
    ON ops_purchase_orders (tenant_id, status, created_at DESC);

-- 10. Workflow Automations (Rule Engine IF Trigger + Condition -> Action)
CREATE TABLE IF NOT EXISTS sys_workflow_rules (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id           UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    name                VARCHAR(140) NOT NULL,
    description         TEXT,
    trigger_event       VARCHAR(80) NOT NULL,
    conditions_json     JSONB NOT NULL DEFAULT '[]'::jsonb,
    actions_json        JSONB NOT NULL DEFAULT '[]'::jsonb,
    priority            INT NOT NULL DEFAULT 100,
    is_active           BOOLEAN NOT NULL DEFAULT TRUE,
    last_triggered_at   TIMESTAMPTZ,
    trigger_count       INT NOT NULL DEFAULT 0,
    created_by          UUID,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_sys_workflow_rules_trigger
    ON sys_workflow_rules (tenant_id, trigger_event, is_active, priority);

-- 11. Smart Uploads (AI OCR Ekstraksi Nota Bengkel, Struk BBM & Dokumen Legal)
CREATE TABLE IF NOT EXISTS ops_smart_uploads (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id           UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    doc_type            VARCHAR(30) NOT NULL CHECK (doc_type IN ('WORK_ORDER_INVOICE', 'FUEL_RECEIPT', 'TOLL_RECEIPT', 'STNK', 'KIR', 'INSURANCE', 'FINE_TICKET')),
    file_url            TEXT NOT NULL,
    file_name           VARCHAR(200) NOT NULL,
    mime_type           VARCHAR(80),
    status              VARCHAR(20) NOT NULL DEFAULT 'UPLOADED'
                        CHECK (status IN ('UPLOADED', 'PROCESSING', 'EXTRACTED', 'VERIFIED', 'APPLIED', 'FAILED')),
    extracted_json      JSONB NOT NULL DEFAULT '{}'::jsonb,
    confidence_score    NUMERIC(5, 2),
    error_message       TEXT,
    linked_entity_type  VARCHAR(30),
    linked_entity_id    UUID,
    uploaded_by         UUID NOT NULL,
    verified_by         UUID,
    verified_at         TIMESTAMPTZ,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_ops_smart_uploads_queue
    ON ops_smart_uploads (tenant_id, status, created_at DESC);

-- ============================================================================
-- Foreign Key Eksplisit ke Tabel Inti 000001 (Idempotent untuk Tabel Existing)
-- ============================================================================

ALTER TABLE flt_equipment
    DROP CONSTRAINT IF EXISTS flt_equipment_assigned_vehicle_id_fkey;
ALTER TABLE flt_equipment
    ADD CONSTRAINT flt_equipment_assigned_vehicle_id_fkey
    FOREIGN KEY (assigned_vehicle_id) REFERENCES flt_vehicles(id) ON DELETE SET NULL;

ALTER TABLE flt_equipment
    DROP CONSTRAINT IF EXISTS flt_equipment_assigned_employee_id_fkey;
ALTER TABLE flt_equipment
    ADD CONSTRAINT flt_equipment_assigned_employee_id_fkey
    FOREIGN KEY (assigned_employee_id) REFERENCES emp_user(id) ON DELETE SET NULL;

ALTER TABLE flt_tires
    DROP CONSTRAINT IF EXISTS flt_tires_vehicle_id_fkey;
ALTER TABLE flt_tires
    ADD CONSTRAINT flt_tires_vehicle_id_fkey
    FOREIGN KEY (vehicle_id) REFERENCES flt_vehicles(id) ON DELETE SET NULL;

ALTER TABLE flt_tire_logs
    DROP CONSTRAINT IF EXISTS flt_tire_logs_vehicle_id_fkey;
ALTER TABLE flt_tire_logs
    ADD CONSTRAINT flt_tire_logs_vehicle_id_fkey
    FOREIGN KEY (vehicle_id) REFERENCES flt_vehicles(id) ON DELETE SET NULL;

ALTER TABLE flt_warranties
    DROP CONSTRAINT IF EXISTS flt_warranties_vehicle_id_fkey;
ALTER TABLE flt_warranties
    ADD CONSTRAINT flt_warranties_vehicle_id_fkey
    FOREIGN KEY (vehicle_id) REFERENCES flt_vehicles(id) ON DELETE CASCADE;

ALTER TABLE ops_issues
    DROP CONSTRAINT IF EXISTS ops_issues_vehicle_id_fkey;
ALTER TABLE ops_issues
    ADD CONSTRAINT ops_issues_vehicle_id_fkey
    FOREIGN KEY (vehicle_id) REFERENCES flt_vehicles(id) ON DELETE CASCADE;

ALTER TABLE ops_issues
    DROP CONSTRAINT IF EXISTS ops_issues_booking_id_fkey;
ALTER TABLE ops_issues
    ADD CONSTRAINT ops_issues_booking_id_fkey
    FOREIGN KEY (booking_id) REFERENCES bkg_bookings(id) ON DELETE SET NULL;

ALTER TABLE ops_issues
    DROP CONSTRAINT IF EXISTS ops_issues_work_order_id_fkey;
ALTER TABLE ops_issues
    ADD CONSTRAINT ops_issues_work_order_id_fkey
    FOREIGN KEY (work_order_id) REFERENCES ops_work_orders(id) ON DELETE SET NULL;

ALTER TABLE ops_work_order_items
    DROP CONSTRAINT IF EXISTS ops_work_order_items_work_order_id_fkey;
ALTER TABLE ops_work_order_items
    ADD CONSTRAINT ops_work_order_items_work_order_id_fkey
    FOREIGN KEY (work_order_id) REFERENCES ops_work_orders(id) ON DELETE CASCADE;

ALTER TABLE ops_purchase_orders
    DROP CONSTRAINT IF EXISTS ops_purchase_orders_vendor_id_fkey;
ALTER TABLE ops_purchase_orders
    ADD CONSTRAINT ops_purchase_orders_vendor_id_fkey
    FOREIGN KEY (vendor_id) REFERENCES flt_rental_vendors(id) ON DELETE RESTRICT;

ALTER TABLE ops_purchase_orders
    DROP CONSTRAINT IF EXISTS ops_purchase_orders_work_order_id_fkey;
ALTER TABLE ops_purchase_orders
    ADD CONSTRAINT ops_purchase_orders_work_order_id_fkey
    FOREIGN KEY (work_order_id) REFERENCES ops_work_orders(id) ON DELETE SET NULL;

-- ============================================================================
-- RLS Multi-Tenant Eksplisit (11 Tabel Migrasi 000004)
-- ============================================================================

ALTER TABLE flt_equipment ENABLE ROW LEVEL SECURITY;
ALTER TABLE flt_equipment FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_flt_equipment ON flt_equipment;
CREATE POLICY tenant_isolation_flt_equipment ON flt_equipment
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE flt_tires ENABLE ROW LEVEL SECURITY;
ALTER TABLE flt_tires FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_flt_tires ON flt_tires;
CREATE POLICY tenant_isolation_flt_tires ON flt_tires
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE flt_tire_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE flt_tire_logs FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_flt_tire_logs ON flt_tire_logs;
CREATE POLICY tenant_isolation_flt_tire_logs ON flt_tire_logs
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE flt_warranties ENABLE ROW LEVEL SECURITY;
ALTER TABLE flt_warranties FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_flt_warranties ON flt_warranties;
CREATE POLICY tenant_isolation_flt_warranties ON flt_warranties
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE flt_lifecycle_policies ENABLE ROW LEVEL SECURITY;
ALTER TABLE flt_lifecycle_policies FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_flt_lifecycle_policies ON flt_lifecycle_policies;
CREATE POLICY tenant_isolation_flt_lifecycle_policies ON flt_lifecycle_policies
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE ops_issues ENABLE ROW LEVEL SECURITY;
ALTER TABLE ops_issues FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_ops_issues ON ops_issues;
CREATE POLICY tenant_isolation_ops_issues ON ops_issues
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE ops_parts_inventory ENABLE ROW LEVEL SECURITY;
ALTER TABLE ops_parts_inventory FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_ops_parts_inventory ON ops_parts_inventory;
CREATE POLICY tenant_isolation_ops_parts_inventory ON ops_parts_inventory
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE ops_work_order_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE ops_work_order_items FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_ops_work_order_items ON ops_work_order_items;
CREATE POLICY tenant_isolation_ops_work_order_items ON ops_work_order_items
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE ops_purchase_orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE ops_purchase_orders FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_ops_purchase_orders ON ops_purchase_orders;
CREATE POLICY tenant_isolation_ops_purchase_orders ON ops_purchase_orders
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE sys_workflow_rules ENABLE ROW LEVEL SECURITY;
ALTER TABLE sys_workflow_rules FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_sys_workflow_rules ON sys_workflow_rules;
CREATE POLICY tenant_isolation_sys_workflow_rules ON sys_workflow_rules
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE ops_smart_uploads ENABLE ROW LEVEL SECURITY;
ALTER TABLE ops_smart_uploads FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_ops_smart_uploads ON ops_smart_uploads;
CREATE POLICY tenant_isolation_ops_smart_uploads ON ops_smart_uploads
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

COMMIT;
