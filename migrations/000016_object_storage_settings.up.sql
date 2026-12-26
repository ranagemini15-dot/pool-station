-- ============================================================================
-- Migration   : 000016_object_storage_settings.up.sql
-- Project     : Pool Station Enterprise (Dynamic Object Storage Settings)
-- Target DB   : pool_station_db (PostgreSQL 16, Explicit RLS)
-- Scope       : 1 Tabel Aditif (sys_storage_settings)
-- ============================================================================

BEGIN;

CREATE TABLE IF NOT EXISTS sys_storage_settings (
    tenant_id           UUID PRIMARY KEY REFERENCES sys_tenants(id) ON DELETE CASCADE,
    provider            VARCHAR(30) NOT NULL DEFAULT 'LOCAL'
                        CHECK (provider IN ('LOCAL', 'MINIO', 'RUSTFS', 'GCS_S3', 'AWS_S3', 'CLOUDFLARE_R2', 'S3_CUSTOM')),
    endpoint            VARCHAR(255) NOT NULL DEFAULT 'http://192.168.1.6:9000',
    bucket              VARCHAR(120) NOT NULL DEFAULT 'pool-station-media',
    region              VARCHAR(60) NOT NULL DEFAULT 'us-east-1',
    access_key_enc      TEXT NOT NULL DEFAULT '',
    secret_key_enc      TEXT NOT NULL DEFAULT '',
    use_path_style      BOOLEAN NOT NULL DEFAULT TRUE,
    public_base_url     VARCHAR(255) NOT NULL DEFAULT '',
    presign_ttl_minutes INT NOT NULL DEFAULT 15
                        CHECK (presign_ttl_minutes BETWEEN 1 AND 10080),
    fallback_local_read BOOLEAN NOT NULL DEFAULT TRUE,
    is_active           BOOLEAN NOT NULL DEFAULT TRUE,
    last_test_at        TIMESTAMPTZ,
    last_test_status    VARCHAR(20) CHECK (last_test_status IN ('OK', 'FAILED')),
    last_test_message   TEXT NOT NULL DEFAULT '',
    updated_by          UUID REFERENCES emp_user(id) ON DELETE SET NULL,
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Seed default konfigurasi untuk tenant aktif (sebelum FORCE RLS)
INSERT INTO sys_storage_settings (tenant_id)
SELECT id FROM sys_tenants
ON CONFLICT (tenant_id) DO NOTHING;

-- ============================================================================
-- RLS Multi-Tenant Eksplisit (1 Tabel Migrasi 000016)
-- ============================================================================

ALTER TABLE sys_storage_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE sys_storage_settings FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_sys_storage_settings ON sys_storage_settings;
CREATE POLICY tenant_isolation_sys_storage_settings ON sys_storage_settings
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

COMMIT;
