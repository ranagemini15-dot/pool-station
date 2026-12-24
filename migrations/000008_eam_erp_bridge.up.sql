-- ============================================================================
-- Migration   : 000008_eam_erp_bridge.up.sql
-- Project     : Pool Station -> Enterprise Asset Management (EAM + ERP Bridge)
-- Target DB   : pool_station_db (PostgreSQL 16, Explicit RLS, 100% Additive)
-- ============================================================================

BEGIN;

-- 1. Operational Asset Register Induk (Cerminan 1:1 ass_mstr + mch_mstr + assbk_mstr)
CREATE TABLE IF NOT EXISTS ast_assets (
    id                      UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id               UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,

    -- Identitas Operasional EAM
    asset_code              VARCHAR(60) NOT NULL,
    qr_code                 VARCHAR(120) NOT NULL,
    name                    VARCHAR(180) NOT NULL,
    asset_class             VARCHAR(30) NOT NULL DEFAULT 'EQUIPMENT'
                            CHECK (asset_class IN ('VEHICLE', 'MACHINERY', 'IT_DEVICE', 'EQUIPMENT', 'FURNITURE', 'BUILDING')),
    operational_status      VARCHAR(30) NOT NULL DEFAULT 'PENDING_ONBOARDING'
                            CHECK (operational_status IN ('PENDING_ONBOARDING', 'ACTIVE', 'IN_USE', 'MAINTENANCE', 'RETURNED', 'RETIRED', 'LOST')),
    condition_status        VARCHAR(20) NOT NULL DEFAULT 'GOOD'
                            CHECK (condition_status IN ('GOOD', 'MINOR_DAMAGE', 'MAJOR_DAMAGE', 'UNUSABLE')),

    -- Lokasi, Custodian & Tautan Subtype Armada / Perlengkapan
    pool_id                 UUID REFERENCES sys_pools(id) ON DELETE SET NULL,
    location_note           VARCHAR(180),
    custodian_user_id       UUID REFERENCES emp_user(id) ON DELETE SET NULL,
    vehicle_id              UUID REFERENCES flt_vehicles(id) ON DELETE SET NULL,
    equipment_id            UUID REFERENCES flt_equipment(id) ON DELETE SET NULL,

    -- Dual-Key & Referensi Eksak ERP (ass_mstr)
    erp_ass_oid             UUID,
    erp_ass_id              BIGINT,
    erp_dom_id              SMALLINT,
    erp_en_id               INT,
    erp_pt_id               BIGINT,
    erp_ptnr_id             INT,
    erp_its_id              INT,
    erp_loc_id              INT,
    erp_st_purc_id          INT,
    erp_lic_type_id         INT,
    erp_emp_dept_id         INT,
    erp_emp_rg_id           INT,
    erp_cost_center_id      INT,

    -- Jejak CapEx PR -> PO -> Receipt -> AP (ass_mstr)
    erp_ref_reqd_oid        UUID,
    erp_ref_pod_oid         UUID,
    erp_ref_rcvd_oid        UUID,
    erp_ref_ap_oid          UUID,

    -- Snapshot Finansial dari assbk_mstr (Read-Only untuk True TCO)
    erp_assbk_oid           UUID,
    erp_fabk_id             BIGINT,
    erp_famt_id             BIGINT,
    acquisition_cost        NUMERIC(18, 2) NOT NULL DEFAULT 0,
    book_value              NUMERIC(18, 2) NOT NULL DEFAULT 0,
    monthly_depreciation    NUMERIC(18, 2) NOT NULL DEFAULT 0,

    -- Tautan Subtype Mesin dari mch_mstr (opsional untuk asset_class = MACHINERY)
    erp_mch_oid             UUID,
    erp_mch_meta_json       JSONB NOT NULL DEFAULT '{}'::jsonb,

    -- Metadata Sync & Opname Fisik
    erp_synced_at           TIMESTAMPTZ,
    last_opname_at          TIMESTAMPTZ,
    notes                   TEXT,
    is_active               BOOLEAN NOT NULL DEFAULT TRUE,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    UNIQUE (tenant_id, asset_code),
    UNIQUE (tenant_id, qr_code),
    UNIQUE (tenant_id, erp_ass_oid),
    UNIQUE (tenant_id, erp_ass_id),
    UNIQUE (tenant_id, vehicle_id),
    UNIQUE (tenant_id, equipment_id)
);

ALTER TABLE ast_assets
    ADD COLUMN IF NOT EXISTS equipment_id UUID REFERENCES flt_equipment(id) ON DELETE SET NULL;
CREATE UNIQUE INDEX IF NOT EXISTS uq_ast_assets_tenant_equipment
    ON ast_assets (tenant_id, equipment_id) WHERE equipment_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_ast_assets_class_status
    ON ast_assets (tenant_id, asset_class, operational_status) WHERE is_active = TRUE;
CREATE INDEX IF NOT EXISTS idx_ast_assets_custodian
    ON ast_assets (tenant_id, custodian_user_id) WHERE is_active = TRUE;
CREATE INDEX IF NOT EXISTS idx_ast_assets_erp_loc
    ON ast_assets (tenant_id, erp_en_id, erp_loc_id) WHERE erp_ass_oid IS NOT NULL;

-- 2. Sesi Stock Opname Fisik Aset (Web + Flutter Mobile QR)
CREATE TABLE IF NOT EXISTS ast_opname_sessions (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id           UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    session_code        VARCHAR(40) NOT NULL,
    title               VARCHAR(160) NOT NULL,
    pool_id             UUID REFERENCES sys_pools(id) ON DELETE SET NULL,
    erp_loc_id          INT,
    erp_emp_dept_id     INT,
    status              VARCHAR(20) NOT NULL DEFAULT 'OPEN'
                        CHECK (status IN ('OPEN', 'IN_PROGRESS', 'COMPLETED', 'CANCELLED')),
    started_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    completed_at        TIMESTAMPTZ,
    created_by          UUID NOT NULL REFERENCES emp_user(id) ON DELETE RESTRICT,
    notes               TEXT,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (tenant_id, session_code)
);

CREATE INDEX IF NOT EXISTS idx_ast_opname_sessions_status
    ON ast_opname_sessions (tenant_id, status, started_at DESC);

-- 3. Hasil Scan Opname QR (Pemicu Exception -> Asset Transfer / Asset Return di ERP)
CREATE TABLE IF NOT EXISTS ast_opname_scans (
    id                          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id                   UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    session_id                  UUID NOT NULL REFERENCES ast_opname_sessions(id) ON DELETE CASCADE,
    asset_id                    UUID NOT NULL REFERENCES ast_assets(id) ON DELETE CASCADE,
    scanned_by                  UUID NOT NULL REFERENCES emp_user(id) ON DELETE RESTRICT,
    scanned_at                  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    found_status                VARCHAR(20) NOT NULL DEFAULT 'MATCH'
                                CHECK (found_status IN ('MATCH', 'WRONG_LOCATION', 'WRONG_CUSTODIAN', 'DAMAGED', 'MISSING')),
    condition_status            VARCHAR(20) NOT NULL DEFAULT 'GOOD'
                                CHECK (condition_status IN ('GOOD', 'MINOR_DAMAGE', 'MAJOR_DAMAGE', 'UNUSABLE')),
    actual_pool_id              UUID REFERENCES sys_pools(id) ON DELETE SET NULL,
    actual_custodian_user_id    UUID REFERENCES emp_user(id) ON DELETE SET NULL,
    gps_lat                     DOUBLE PRECISION,
    gps_lon                     DOUBLE PRECISION,
    photo_urls                  JSONB NOT NULL DEFAULT '[]'::jsonb,
    recommended_erp_action      VARCHAR(25) NOT NULL DEFAULT 'NONE'
                                CHECK (recommended_erp_action IN ('NONE', 'ASSET_TRANSFER', 'ASSET_RETURN', 'ASSET_RETIRE')),
    notes                       TEXT,
    created_at                  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (tenant_id, session_id, asset_id)
);

CREATE INDEX IF NOT EXISTS idx_ast_opname_scans_exceptions
    ON ast_opname_scans (tenant_id, session_id, found_status)
    WHERE found_status <> 'MATCH';

-- 4. Transactional Outbox untuk Kirim Perintah ke API / Business Objects ERP
CREATE TABLE IF NOT EXISTS sys_erp_outbox (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id           UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    idempotency_key     VARCHAR(120) NOT NULL,
    event_type          VARCHAR(40) NOT NULL
                        CHECK (event_type IN (
                            'PR_CREATE',       -- ke reqd_det (dari Work Order / Parts)
                            'ASSET_TRANSFER',  -- ke astrnfd_det (mutasi custodian/dept/rg)
                            'ASSET_RETURN',    -- ke asrtrd_det (return + reason code)
                            'ASSET_RETIRE'     -- ke asrtrd_det (retirement / hapus buku)
                        )),
    source_entity_type  VARCHAR(40) NOT NULL,
    source_entity_id    UUID NOT NULL,
    erp_ass_oid         UUID,
    erp_ass_id          BIGINT,
    payload_json        JSONB NOT NULL,
    status              VARCHAR(20) NOT NULL DEFAULT 'PENDING'
                        CHECK (status IN ('PENDING', 'PROCESSING', 'SUCCEEDED', 'FAILED', 'DEAD_LETTER')),
    attempt_count       INT NOT NULL DEFAULT 0,
    next_retry_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    erp_response_json   JSONB,
    erp_external_ref    VARCHAR(120),
    last_error          TEXT,
    created_by          UUID REFERENCES emp_user(id) ON DELETE SET NULL,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (tenant_id, idempotency_key)
);

CREATE INDEX IF NOT EXISTS idx_sys_erp_outbox_worker
    ON sys_erp_outbox (status, next_retry_at)
    WHERE status IN ('PENDING', 'FAILED');

-- ============================================================================
-- RLS Multi-Tenant Eksplisit (4 Tabel Baru EAM + ERP Bridge)
-- ============================================================================

ALTER TABLE ast_assets ENABLE ROW LEVEL SECURITY;
ALTER TABLE ast_assets FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_ast_assets ON ast_assets;
CREATE POLICY tenant_isolation_ast_assets ON ast_assets
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE ast_opname_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE ast_opname_sessions FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_ast_opname_sessions ON ast_opname_sessions;
CREATE POLICY tenant_isolation_ast_opname_sessions ON ast_opname_sessions
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE ast_opname_scans ENABLE ROW LEVEL SECURITY;
ALTER TABLE ast_opname_scans FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_ast_opname_scans ON ast_opname_scans;
CREATE POLICY tenant_isolation_ast_opname_scans ON ast_opname_scans
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE sys_erp_outbox ENABLE ROW LEVEL SECURITY;
ALTER TABLE sys_erp_outbox FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_sys_erp_outbox ON sys_erp_outbox;
CREATE POLICY tenant_isolation_sys_erp_outbox ON sys_erp_outbox
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

COMMIT;
