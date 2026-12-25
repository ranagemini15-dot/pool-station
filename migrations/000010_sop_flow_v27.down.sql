-- ============================================================================
-- Rollback Migration: 000010_sop_flow_v27.down.sql
-- ============================================================================

BEGIN;

DROP TABLE IF EXISTS flt_vehicle_tracker_config CASCADE;
DROP TABLE IF EXISTS sys_magic_links CASCADE;
DROP TABLE IF EXISTS aud_user_compliance_logs CASCADE;
DROP TABLE IF EXISTS bkg_sop_workflows CASCADE;
DROP TABLE IF EXISTS sys_sop_policies CASCADE;

COMMIT;
