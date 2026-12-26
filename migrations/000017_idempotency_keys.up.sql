-- ============================================================================
-- Migration   : 000017_idempotency_keys.up.sql
-- Project     : Pool Station Enterprise (Persistent Idempotency Store)
-- Target DB   : pool_station_db (PostgreSQL 16, Explicit RLS)
-- Scope       : 1 Tabel Aditif (sys_idempotency_keys)
-- ============================================================================

BEGIN;

CREATE TABLE IF NOT EXISTS sys_idempotency_keys (
    tenant_id       UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    method          VARCHAR(10) NOT NULL,
    path            VARCHAR(255) NOT NULL,
    idempotency_key VARCHAR(160) NOT NULL,
    status_code     INT NOT NULL,
    content_type    VARCHAR(120) NOT NULL DEFAULT 'application/json; charset=utf-8',
    response_body   BYTEA NOT NULL,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    expires_at      TIMESTAMPTZ NOT NULL,
    PRIMARY KEY (tenant_id, method, path, idempotency_key)
);

CREATE INDEX IF NOT EXISTS idx_sys_idempotency_keys_expires_at
    ON sys_idempotency_keys (expires_at);

-- ============================================================================
-- RLS Multi-Tenant Eksplisit (1 Tabel Migrasi 000017)
-- ============================================================================

ALTER TABLE sys_idempotency_keys ENABLE ROW LEVEL SECURITY;
ALTER TABLE sys_idempotency_keys FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_sys_idempotency_keys ON sys_idempotency_keys;
CREATE POLICY tenant_isolation_sys_idempotency_keys ON sys_idempotency_keys
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

COMMIT;
