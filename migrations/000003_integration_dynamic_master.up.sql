-- ============================================================================
-- Migration   : 000003_integration_dynamic_master.up.sql
-- Project     : Pool Station Enterprise (PRD v2.6)
-- Target DB   : pool_station_db (PostgreSQL 16 + PostGIS, RLS Multi-Tenant)
-- Scope       : 9 Tabel Aditif sys_ (User Sessions/Kiosk, RBAC 3D Scopes,
--               Approval Delegations, Dynamic References, Custom Fields,
--               Integration Connectors, Webhooks & Delivery Logs)
-- Agent Notes : Additive only. DILARANG mengubah 23 tabel inti di 000001.
--               Menggunakan RLS eksplisit (tanpa blok DO/EXECUTE dinamis)
--               agar 100% aman dari error escaping saat dieksekusi runner.
-- ============================================================================

BEGIN;

-- 1. Sesi User & Kiosk Device Token
CREATE TABLE IF NOT EXISTS sys_user_sessions (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id           UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    user_id             UUID, -- NULL jika session_type = 'KIOSK_DEVICE'
    session_type        VARCHAR(20) NOT NULL CHECK (session_type IN ('WEB', 'MOBILE', 'KIOSK_DEVICE', 'API_TOKEN')),
    device_name         VARCHAR(120) NOT NULL,
    pool_id             UUID REFERENCES sys_pools(id) ON DELETE SET NULL,
    token_hash          VARCHAR(128) NOT NULL UNIQUE,
    ip_address          INET,
    user_agent          TEXT,
    last_used_at        TIMESTAMPTZ,
    expires_at          TIMESTAMPTZ NOT NULL,
    revoked_at          TIMESTAMPTZ,
    revoked_reason      TEXT,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_sys_user_sessions_tenant_user
    ON sys_user_sessions (tenant_id, user_id) WHERE revoked_at IS NULL;

-- 2. RBAC Data Scope / Record Sets (Akses Per Pool / Divisi / Ownership)
CREATE TABLE IF NOT EXISTS sys_user_scopes (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id           UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    user_id             UUID NOT NULL,
    role_code           VARCHAR(30) NOT NULL CHECK (role_code IN ('SUPER_ADMIN', 'ADMIN_GA', 'APPROVER', 'SECURITY', 'DRIVER', 'USER')),
    scope_type          VARCHAR(20) NOT NULL CHECK (scope_type IN ('ALL_TENANT', 'POOL', 'DEPARTMENT', 'OWNERSHIP')),
    pool_id             UUID REFERENCES sys_pools(id) ON DELETE CASCADE,
    department_code     VARCHAR(60),
    ownership_type      VARCHAR(20) CHECK (ownership_type IN ('OWNED', 'RENTED')),
    permissions_json    JSONB NOT NULL DEFAULT '[]'::jsonb,
    is_active           BOOLEAN NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_sys_user_scopes_lookup
    ON sys_user_scopes (tenant_id, user_id, is_active);

-- 3. Delegasi Approval (Acting / Plt)
CREATE TABLE IF NOT EXISTS sys_approval_delegations (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id           UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    delegator_user_id   UUID NOT NULL,
    delegate_user_id    UUID NOT NULL,
    valid_from          TIMESTAMPTZ NOT NULL,
    valid_until         TIMESTAMPTZ NOT NULL,
    reason              TEXT NOT NULL,
    is_active           BOOLEAN NOT NULL DEFAULT TRUE,
    created_by          UUID NOT NULL,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_delegation_not_self CHECK (delegator_user_id <> delegate_user_id),
    CONSTRAINT chk_delegation_range CHECK (valid_until > valid_from)
);
CREATE INDEX IF NOT EXISTS idx_sys_delegations_active
    ON sys_approval_delegations (tenant_id, delegator_user_id, valid_from, valid_until) WHERE is_active = TRUE;

-- 4. Master Referensi Dinamis (Lookup / Dropdown Lists)
CREATE TABLE IF NOT EXISTS sys_reference_items (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id           UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    category            VARCHAR(50) NOT NULL,
    code                VARCHAR(60) NOT NULL,
    label               VARCHAR(120) NOT NULL,
    description         TEXT,
    sort_order          INT NOT NULL DEFAULT 0,
    is_system           BOOLEAN NOT NULL DEFAULT FALSE,
    is_active           BOOLEAN NOT NULL DEFAULT TRUE,
    metadata            JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (tenant_id, category, code)
);
CREATE INDEX IF NOT EXISTS idx_sys_ref_items_cat
    ON sys_reference_items (tenant_id, category, is_active, sort_order);

-- 5. Definisi Custom Fields Dinamis (Pola Fleetio)
CREATE TABLE IF NOT EXISTS sys_custom_field_defs (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id           UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    entity_type         VARCHAR(30) NOT NULL CHECK (entity_type IN ('VEHICLE', 'EMPLOYEE', 'BOOKING', 'WORK_ORDER', 'VENDOR', 'INCIDENT', 'ISSUE', 'EQUIPMENT')),
    field_key           VARCHAR(60) NOT NULL,
    label               VARCHAR(120) NOT NULL,
    data_type           VARCHAR(20) NOT NULL CHECK (data_type IN ('TEXT', 'NUMBER', 'DATE', 'SELECT', 'MULTI_SELECT', 'BOOLEAN')),
    options_json        JSONB NOT NULL DEFAULT '[]'::jsonb,
    validation_json     JSONB NOT NULL DEFAULT '{}'::jsonb,
    is_required         BOOLEAN NOT NULL DEFAULT FALSE,
    show_in_table       BOOLEAN NOT NULL DEFAULT FALSE,
    show_in_mobile      BOOLEAN NOT NULL DEFAULT TRUE,
    sort_order          INT NOT NULL DEFAULT 0,
    is_active           BOOLEAN NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (tenant_id, entity_type, field_key)
);

-- 6. Nilai Custom Fields (Tanpa ALTER TABLE pada 23 Tabel Inti)
CREATE TABLE IF NOT EXISTS sys_custom_field_values (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id           UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    entity_type         VARCHAR(30) NOT NULL CHECK (entity_type IN ('VEHICLE', 'EMPLOYEE', 'BOOKING', 'WORK_ORDER', 'VENDOR', 'INCIDENT', 'ISSUE', 'EQUIPMENT')),
    entity_id           UUID NOT NULL,
    values_json         JSONB NOT NULL DEFAULT '{}'::jsonb,
    updated_by          UUID,
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (tenant_id, entity_type, entity_id)
);
CREATE INDEX IF NOT EXISTS idx_sys_cf_values_gin
    ON sys_custom_field_values USING GIN (values_json);

-- 7. Master Koneksi Integrasi (HRIS API, ERP SYSPro, WA Gateway, Hardware GPS)
CREATE TABLE IF NOT EXISTS sys_integration_connectors (
    id                      UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id               UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    code                    VARCHAR(60) NOT NULL,
    name                    VARCHAR(120) NOT NULL,
    connector_type          VARCHAR(30) NOT NULL CHECK (connector_type IN ('HRIS', 'ERP', 'WHATSAPP', 'GPS_TRACKER', 'SSO_OIDC')),
    base_url                TEXT NOT NULL,
    auth_type               VARCHAR(30) NOT NULL CHECK (auth_type IN ('NONE', 'API_KEY', 'BEARER', 'BASIC', 'OAUTH2_CLIENT')),
    auth_config_encrypted   TEXT NOT NULL,
    endpoints_json          JSONB NOT NULL DEFAULT '{}'::jsonb,
    field_mapping_json      JSONB NOT NULL DEFAULT '{}'::jsonb,
    sync_enabled            BOOLEAN NOT NULL DEFAULT FALSE,
    sync_cron               VARCHAR(60) DEFAULT '0 */6 * * *',
    last_sync_at            TIMESTAMPTZ,
    last_sync_status        VARCHAR(20) CHECK (last_sync_status IN ('SUCCESS', 'PARTIAL', 'FAILED')),
    last_sync_summary       JSONB NOT NULL DEFAULT '{}'::jsonb,
    is_active               BOOLEAN NOT NULL DEFAULT TRUE,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (tenant_id, code)
);

-- 8. Master Webhook (Inbound & Outbound)
CREATE TABLE IF NOT EXISTS sys_webhooks (
    id                          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id                   UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    connector_id                UUID REFERENCES sys_integration_connectors(id) ON DELETE SET NULL,
    direction                   VARCHAR(15) NOT NULL CHECK (direction IN ('INBOUND', 'OUTBOUND')),
    name                        VARCHAR(120) NOT NULL,
    endpoint_token              VARCHAR(80) UNIQUE,
    target_url                  TEXT,
    events                      TEXT[] NOT NULL DEFAULT '{}',
    scope_filter_json           JSONB NOT NULL DEFAULT '{}'::jsonb,
    custom_headers_encrypted    TEXT,
    signing_secret_encrypted    TEXT NOT NULL,
    previous_secret_encrypted   TEXT,
    secret_grace_until          TIMESTAMPTZ,
    timeout_ms                  INT NOT NULL DEFAULT 10000,
    max_retries                 INT NOT NULL DEFAULT 5,
    is_active                   BOOLEAN NOT NULL DEFAULT TRUE,
    created_at                  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at                  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 9. Log Pengiriman & Antrean Retry Webhook
CREATE TABLE IF NOT EXISTS sys_webhook_deliveries (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id           UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    webhook_id          UUID NOT NULL REFERENCES sys_webhooks(id) ON DELETE CASCADE,
    direction           VARCHAR(15) NOT NULL CHECK (direction IN ('INBOUND', 'OUTBOUND')),
    event_name          VARCHAR(80) NOT NULL,
    idempotency_key     VARCHAR(120) NOT NULL,
    request_headers     JSONB NOT NULL DEFAULT '{}'::jsonb,
    request_payload     JSONB NOT NULL DEFAULT '{}'::jsonb,
    response_status     INT,
    response_body       TEXT,
    duration_ms         INT,
    attempt_count       INT NOT NULL DEFAULT 1,
    status              VARCHAR(20) NOT NULL CHECK (status IN ('PENDING', 'DELIVERED', 'RETRYING', 'FAILED', 'DEAD_LETTER')),
    next_retry_at       TIMESTAMPTZ,
    error_message       TEXT,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    completed_at        TIMESTAMPTZ,
    UNIQUE (tenant_id, webhook_id, idempotency_key)
);
CREATE INDEX IF NOT EXISTS idx_sys_webhook_deliveries_retry
    ON sys_webhook_deliveries (status, next_retry_at) WHERE status IN ('PENDING', 'RETRYING');
CREATE INDEX IF NOT EXISTS idx_sys_webhook_deliveries_log
    ON sys_webhook_deliveries (tenant_id, webhook_id, created_at DESC);

-- ============================================================================
-- Foreign Key Eksplisit ke Tabel Inti 000001 (Idempotent untuk Tabel Existing)
-- ============================================================================

ALTER TABLE sys_user_sessions
    DROP CONSTRAINT IF EXISTS sys_user_sessions_user_id_fkey;
ALTER TABLE sys_user_sessions
    ADD CONSTRAINT sys_user_sessions_user_id_fkey
    FOREIGN KEY (user_id) REFERENCES emp_user(id) ON DELETE CASCADE;

ALTER TABLE sys_user_scopes
    DROP CONSTRAINT IF EXISTS sys_user_scopes_user_id_fkey;
ALTER TABLE sys_user_scopes
    ADD CONSTRAINT sys_user_scopes_user_id_fkey
    FOREIGN KEY (user_id) REFERENCES emp_user(id) ON DELETE CASCADE;

-- ============================================================================
-- RLS Multi-Tenant Eksplisit (9 Tabel Migrasi 000003)
-- ============================================================================

ALTER TABLE sys_user_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE sys_user_sessions FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_sys_user_sessions ON sys_user_sessions;
CREATE POLICY tenant_isolation_sys_user_sessions ON sys_user_sessions
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE sys_user_scopes ENABLE ROW LEVEL SECURITY;
ALTER TABLE sys_user_scopes FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_sys_user_scopes ON sys_user_scopes;
CREATE POLICY tenant_isolation_sys_user_scopes ON sys_user_scopes
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE sys_approval_delegations ENABLE ROW LEVEL SECURITY;
ALTER TABLE sys_approval_delegations FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_sys_approval_delegations ON sys_approval_delegations;
CREATE POLICY tenant_isolation_sys_approval_delegations ON sys_approval_delegations
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE sys_reference_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE sys_reference_items FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_sys_reference_items ON sys_reference_items;
CREATE POLICY tenant_isolation_sys_reference_items ON sys_reference_items
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE sys_custom_field_defs ENABLE ROW LEVEL SECURITY;
ALTER TABLE sys_custom_field_defs FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_sys_custom_field_defs ON sys_custom_field_defs;
CREATE POLICY tenant_isolation_sys_custom_field_defs ON sys_custom_field_defs
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE sys_custom_field_values ENABLE ROW LEVEL SECURITY;
ALTER TABLE sys_custom_field_values FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_sys_custom_field_values ON sys_custom_field_values;
CREATE POLICY tenant_isolation_sys_custom_field_values ON sys_custom_field_values
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE sys_integration_connectors ENABLE ROW LEVEL SECURITY;
ALTER TABLE sys_integration_connectors FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_sys_integration_connectors ON sys_integration_connectors;
CREATE POLICY tenant_isolation_sys_integration_connectors ON sys_integration_connectors
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE sys_webhooks ENABLE ROW LEVEL SECURITY;
ALTER TABLE sys_webhooks FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_sys_webhooks ON sys_webhooks;
CREATE POLICY tenant_isolation_sys_webhooks ON sys_webhooks
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE sys_webhook_deliveries ENABLE ROW LEVEL SECURITY;
ALTER TABLE sys_webhook_deliveries FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_sys_webhook_deliveries ON sys_webhook_deliveries;
CREATE POLICY tenant_isolation_sys_webhook_deliveries ON sys_webhook_deliveries
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

COMMIT;
