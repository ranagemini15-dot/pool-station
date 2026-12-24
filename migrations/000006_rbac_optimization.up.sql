-- ============================================================================
-- Migration   : 000006_rbac_optimization.up.sql
-- Project     : Pool Station Enterprise — Optimasi RBAC 3.5 Dimensi
-- Target DB   : pool_station_db (PostgreSQL 16 + btree_gist, Explicit RLS)
-- Notes       : Additive & backward-compatible. Nol perubahan pada 23 tabel 000001.
-- ============================================================================

BEGIN;

-- 1. Katalog Permission Kanonik Global (Single Source of Truth: API, Web, Mobile)
CREATE TABLE IF NOT EXISTS sys_permissions (
    code            VARCHAR(80) PRIMARY KEY,
    module          VARCHAR(40) NOT NULL,
    label           VARCHAR(120) NOT NULL,
    description     TEXT,
    is_sensitive    BOOLEAN NOT NULL DEFAULT FALSE,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 2. Katalog Role per Tenant (6 System Roles + Dukungan Custom Roles)
CREATE TABLE IF NOT EXISTS sys_roles (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id       UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    code            VARCHAR(40) NOT NULL,
    name            VARCHAR(100) NOT NULL,
    description     TEXT,
    is_system       BOOLEAN NOT NULL DEFAULT FALSE,
    is_active       BOOLEAN NOT NULL DEFAULT TRUE,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (tenant_id, code)
);
CREATE INDEX IF NOT EXISTS idx_sys_roles_tenant_active
    ON sys_roles (tenant_id, is_active);

-- 3. Pemetaan Role -> Permission (Menghilangkan Duplikasi & Fan-Out Update)
CREATE TABLE IF NOT EXISTS sys_role_permissions (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id           UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    role_id             UUID NOT NULL REFERENCES sys_roles(id) ON DELETE CASCADE,
    permission_code     VARCHAR(80) NOT NULL REFERENCES sys_permissions(code) ON DELETE CASCADE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (tenant_id, role_id, permission_code)
);
CREATE INDEX IF NOT EXISTS idx_sys_role_perms_lookup
    ON sys_role_permissions (tenant_id, role_id);

-- 4. Pemisahan Akun Akses Aplikasi dari Master Karyawan emp_user (Tanpa ALTER emp_user)
CREATE TABLE IF NOT EXISTS sys_user_accounts (
    id                      UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id               UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    user_id                 UUID NOT NULL REFERENCES emp_user(id) ON DELETE CASCADE,
    auth_provider           VARCHAR(20) NOT NULL DEFAULT 'LOCAL'
                            CHECK (auth_provider IN ('LOCAL', 'SSO_OIDC')),
    external_subject        VARCHAR(160),
    password_hash           TEXT,
    access_status           VARCHAR(20) NOT NULL DEFAULT 'ACTIVE'
                            CHECK (access_status IN ('INVITED', 'ACTIVE', 'LOCKED', 'SUSPENDED')),
    perm_version            INT NOT NULL DEFAULT 1,
    mfa_enabled             BOOLEAN NOT NULL DEFAULT FALSE,
    failed_login_count      INT NOT NULL DEFAULT 0,
    locked_until            TIMESTAMPTZ,
    last_login_at           TIMESTAMPTZ,
    invited_at              TIMESTAMPTZ,
    activated_at            TIMESTAMPTZ,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (tenant_id, user_id)
);
CREATE INDEX IF NOT EXISTS idx_sys_user_accounts_status
    ON sys_user_accounts (tenant_id, access_status);

-- 5. Optimasi sys_user_scopes (Custom Role FK, Composable Filter, Explicit Deny, Integrity)
ALTER TABLE sys_user_scopes
    ALTER COLUMN role_code TYPE VARCHAR(40);

ALTER TABLE sys_user_scopes
    ADD COLUMN IF NOT EXISTS role_id UUID REFERENCES sys_roles(id) ON DELETE RESTRICT,
    ADD COLUMN IF NOT EXISTS scope_filter_json JSONB NOT NULL DEFAULT '{}'::jsonb,
    ADD COLUMN IF NOT EXISTS denied_permissions_json JSONB NOT NULL DEFAULT '[]'::jsonb,
    ADD COLUMN IF NOT EXISTS valid_from TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS valid_until TIMESTAMPTZ;

ALTER TABLE sys_user_scopes
    DROP CONSTRAINT IF EXISTS sys_user_scopes_role_code_check;
ALTER TABLE sys_user_scopes
    DROP CONSTRAINT IF EXISTS chk_sys_user_scopes_role_code_fmt;
ALTER TABLE sys_user_scopes
    ADD CONSTRAINT chk_sys_user_scopes_role_code_fmt
    CHECK (role_code ~ '^[A-Z0-9_]{2,40}$');

ALTER TABLE sys_user_scopes
    DROP CONSTRAINT IF EXISTS chk_sys_user_scopes_target_consistency;
ALTER TABLE sys_user_scopes
    ADD CONSTRAINT chk_sys_user_scopes_target_consistency CHECK (
        (scope_type = 'ALL_TENANT' AND pool_id IS NULL AND department_code IS NULL AND ownership_type IS NULL) OR
        (scope_type = 'POOL'       AND pool_id IS NOT NULL) OR
        (scope_type = 'DEPARTMENT' AND department_code IS NOT NULL AND length(trim(department_code)) > 0) OR
        (scope_type = 'OWNERSHIP'  AND ownership_type IS NOT NULL)
    );

ALTER TABLE sys_user_scopes
    DROP CONSTRAINT IF EXISTS chk_sys_user_scopes_valid_window;
ALTER TABLE sys_user_scopes
    ADD CONSTRAINT chk_sys_user_scopes_valid_window
    CHECK (valid_until IS NULL OR valid_from IS NULL OR valid_until > valid_from);

CREATE UNIQUE INDEX IF NOT EXISTS uq_sys_user_scopes_assignment
    ON sys_user_scopes (tenant_id, user_id, role_code, scope_type, pool_id, department_code, ownership_type)
    NULLS NOT DISTINCT
    WHERE is_active = TRUE;

-- 6. Hardening sys_user_sessions (Kiosk Strict Binding + Refresh Rotation Family)
ALTER TABLE sys_user_sessions
    ADD COLUMN IF NOT EXISTS token_family_id UUID NOT NULL DEFAULT gen_random_uuid(),
    ADD COLUMN IF NOT EXISTS replaced_by_session_id UUID REFERENCES sys_user_sessions(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS allowed_scopes JSONB NOT NULL DEFAULT '[]'::jsonb;

ALTER TABLE sys_user_sessions
    DROP CONSTRAINT IF EXISTS chk_sys_user_sessions_subject_binding;
ALTER TABLE sys_user_sessions
    ADD CONSTRAINT chk_sys_user_sessions_subject_binding CHECK (
        (session_type = 'KIOSK_DEVICE' AND user_id IS NULL AND pool_id IS NOT NULL) OR
        (session_type IN ('WEB', 'MOBILE') AND user_id IS NOT NULL) OR
        (session_type = 'API_TOKEN')
    );

CREATE INDEX IF NOT EXISTS idx_sys_user_sessions_family
    ON sys_user_sessions (tenant_id, token_family_id) WHERE revoked_at IS NULL;

-- 7. Hardening sys_approval_delegations (Anti-Overlap GIST + Action Terbatas 1-Hop)
ALTER TABLE sys_approval_delegations
    ADD COLUMN IF NOT EXISTS allowed_actions TEXT[] NOT NULL DEFAULT ARRAY['booking:approve', 'booking:reject'],
    ADD COLUMN IF NOT EXISTS scope_filter_json JSONB NOT NULL DEFAULT '{}'::jsonb;

ALTER TABLE sys_approval_delegations
    DROP CONSTRAINT IF EXISTS excl_sys_delegations_no_overlap;
ALTER TABLE sys_approval_delegations
    ADD CONSTRAINT excl_sys_delegations_no_overlap
    EXCLUDE USING gist (
        tenant_id WITH =,
        delegator_user_id WITH =,
        tstzrange(valid_from, valid_until, '[)') WITH &&
    ) WHERE (is_active = TRUE);

-- ============================================================================
-- RLS Multi-Tenant Eksplisit (3 Tabel Tenant-Scoped Baru; sys_permissions global)
-- ============================================================================

ALTER TABLE sys_roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE sys_roles FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_sys_roles ON sys_roles;
CREATE POLICY tenant_isolation_sys_roles ON sys_roles
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE sys_role_permissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE sys_role_permissions FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_sys_role_permissions ON sys_role_permissions;
CREATE POLICY tenant_isolation_sys_role_permissions ON sys_role_permissions
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE sys_user_accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE sys_user_accounts FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_sys_user_accounts ON sys_user_accounts;
CREATE POLICY tenant_isolation_sys_user_accounts ON sys_user_accounts
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

COMMIT;
