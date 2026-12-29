-- ============================================================================
-- Migration   : 000021_push_notifications_fcm.up.sql
-- Project     : Pool Station Enterprise (Firebase Cloud Messaging HTTP v1)
-- Target DB   : pool_station_db (PostgreSQL 16, Explicit RLS)
-- Scope       : 3 Tabel Aditif (sys_push_settings, sys_push_devices, sys_push_delivery_logs)
-- ============================================================================

BEGIN;

-- 1. Pengaturan FCM per tenant (Service Account JSON terenkripsi AES-256-GCM)
CREATE TABLE IF NOT EXISTS sys_push_settings (
    tenant_id                UUID PRIMARY KEY REFERENCES sys_tenants(id) ON DELETE CASCADE,
    provider                 VARCHAR(20) NOT NULL DEFAULT 'FCM_V1'
                             CHECK (provider IN ('FCM_V1', 'DISABLED')),
    project_id               VARCHAR(128) NOT NULL DEFAULT '',
    client_email             VARCHAR(255) NOT NULL DEFAULT '',
    service_account_json_enc TEXT NOT NULL DEFAULT '',
    is_active                BOOLEAN NOT NULL DEFAULT FALSE,
    last_test_at             TIMESTAMPTZ,
    last_test_status         VARCHAR(20) CHECK (last_test_status IN ('OK', 'FAILED')),
    last_test_message        TEXT NOT NULL DEFAULT '',
    updated_by               UUID REFERENCES emp_user(id) ON DELETE SET NULL,
    updated_at               TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Seed default konfigurasi untuk setiap tenant aktif (sebelum FORCE RLS)
INSERT INTO sys_push_settings (tenant_id)
SELECT id FROM sys_tenants
ON CONFLICT (tenant_id) DO NOTHING;

-- 2. Registrasi token perangkat FCM pengguna (Android / iOS / Web)
CREATE TABLE IF NOT EXISTS sys_push_devices (
    id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id    UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    user_id      UUID NOT NULL REFERENCES emp_user(id) ON DELETE CASCADE,
    fcm_token    TEXT NOT NULL,
    platform     VARCHAR(20) NOT NULL DEFAULT 'ANDROID'
                 CHECK (platform IN ('ANDROID', 'IOS', 'WEB')),
    device_name  VARCHAR(120) NOT NULL DEFAULT '',
    app_version  VARCHAR(40) NOT NULL DEFAULT '',
    is_active    BOOLEAN NOT NULL DEFAULT TRUE,
    last_seen_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_sys_push_devices_tenant_token UNIQUE (tenant_id, fcm_token)
);
CREATE INDEX IF NOT EXISTS idx_sys_push_devices_tenant_user_active
    ON sys_push_devices (tenant_id, user_id, is_active);

-- 3. Log pengiriman Push Notification (audit & troubleshooting)
CREATE TABLE IF NOT EXISTS sys_push_delivery_logs (
    id             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id      UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    user_id        UUID REFERENCES emp_user(id) ON DELETE SET NULL,
    device_id      UUID REFERENCES sys_push_devices(id) ON DELETE SET NULL,
    event_type     VARCHAR(64) NOT NULL,
    title          VARCHAR(200) NOT NULL,
    body           TEXT NOT NULL,
    data_json      JSONB NOT NULL DEFAULT '{}'::jsonb,
    status         VARCHAR(20) NOT NULL CHECK (status IN ('SENT', 'SKIPPED', 'FAILED')),
    fcm_message_id VARCHAR(200) NOT NULL DEFAULT '',
    error_message  TEXT NOT NULL DEFAULT '',
    created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_sys_push_delivery_logs_tenant_created
    ON sys_push_delivery_logs (tenant_id, created_at DESC);

-- ============================================================================
-- RLS Multi-Tenant Eksplisit (3 Tabel Migrasi 000021)
-- ============================================================================

ALTER TABLE sys_push_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE sys_push_settings FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_sys_push_settings ON sys_push_settings;
CREATE POLICY tenant_isolation_sys_push_settings ON sys_push_settings
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE sys_push_devices ENABLE ROW LEVEL SECURITY;
ALTER TABLE sys_push_devices FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_sys_push_devices ON sys_push_devices;
CREATE POLICY tenant_isolation_sys_push_devices ON sys_push_devices
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE sys_push_delivery_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE sys_push_delivery_logs FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_sys_push_delivery_logs ON sys_push_delivery_logs;
CREATE POLICY tenant_isolation_sys_push_delivery_logs ON sys_push_delivery_logs
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

COMMIT;
