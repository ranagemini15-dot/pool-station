-- ============================================================================
-- Migration   : 000016_object_storage_settings.down.sql
-- ============================================================================

BEGIN;

DROP TABLE IF EXISTS sys_storage_settings CASCADE;

COMMIT;
