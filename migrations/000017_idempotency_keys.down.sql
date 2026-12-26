-- ============================================================================
-- Migration   : 000017_idempotency_keys.down.sql
-- ============================================================================

BEGIN;

DROP TABLE IF EXISTS sys_idempotency_keys CASCADE;

COMMIT;
