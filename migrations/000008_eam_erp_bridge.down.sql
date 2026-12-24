-- ============================================================================
-- Rollback Migration: 000008_eam_erp_bridge.down.sql
-- ============================================================================

BEGIN;

DROP TABLE IF EXISTS sys_erp_outbox CASCADE;
DROP TABLE IF EXISTS ast_opname_scans CASCADE;
DROP TABLE IF EXISTS ast_opname_sessions CASCADE;
DROP TABLE IF EXISTS ast_assets CASCADE;

COMMIT;
