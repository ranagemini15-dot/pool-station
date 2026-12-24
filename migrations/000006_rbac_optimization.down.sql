-- ============================================================================
-- Rollback Migration: 000006_rbac_optimization.down.sql
-- ============================================================================

BEGIN;

ALTER TABLE sys_approval_delegations
    DROP CONSTRAINT IF EXISTS excl_sys_delegations_no_overlap,
    DROP COLUMN IF EXISTS scope_filter_json,
    DROP COLUMN IF EXISTS allowed_actions;

DROP INDEX IF EXISTS idx_sys_user_sessions_family;
ALTER TABLE sys_user_sessions
    DROP CONSTRAINT IF EXISTS chk_sys_user_sessions_subject_binding,
    DROP COLUMN IF EXISTS allowed_scopes,
    DROP COLUMN IF EXISTS replaced_by_session_id,
    DROP COLUMN IF EXISTS token_family_id;

DROP INDEX IF EXISTS uq_sys_user_scopes_assignment;
ALTER TABLE sys_user_scopes
    DROP CONSTRAINT IF EXISTS chk_sys_user_scopes_valid_window,
    DROP CONSTRAINT IF EXISTS chk_sys_user_scopes_target_consistency,
    DROP CONSTRAINT IF EXISTS chk_sys_user_scopes_role_code_fmt,
    DROP COLUMN IF EXISTS valid_until,
    DROP COLUMN IF EXISTS valid_from,
    DROP COLUMN IF EXISTS denied_permissions_json,
    DROP COLUMN IF EXISTS scope_filter_json,
    DROP COLUMN IF EXISTS role_id;

ALTER TABLE sys_user_scopes
    ALTER COLUMN role_code TYPE VARCHAR(30);
ALTER TABLE sys_user_scopes
    ADD CONSTRAINT sys_user_scopes_role_code_check
    CHECK (role_code IN ('SUPER_ADMIN', 'ADMIN_GA', 'APPROVER', 'SECURITY', 'DRIVER', 'USER'));

DROP TABLE IF EXISTS sys_user_accounts CASCADE;
DROP TABLE IF EXISTS sys_role_permissions CASCADE;
DROP TABLE IF EXISTS sys_roles CASCADE;
DROP TABLE IF EXISTS sys_permissions CASCADE;

COMMIT;
