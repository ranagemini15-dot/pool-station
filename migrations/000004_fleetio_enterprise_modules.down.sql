-- ============================================================================
-- Rollback Migration: 000004_fleetio_enterprise_modules.down.sql
-- ============================================================================

BEGIN;

DROP TABLE IF EXISTS ops_smart_uploads CASCADE;
DROP TABLE IF EXISTS sys_workflow_rules CASCADE;
DROP TABLE IF EXISTS ops_purchase_orders CASCADE;
DROP TABLE IF EXISTS ops_work_order_items CASCADE;
DROP TABLE IF EXISTS ops_parts_inventory CASCADE;
DROP TABLE IF EXISTS ops_issues CASCADE;
DROP TABLE IF EXISTS flt_lifecycle_policies CASCADE;
DROP TABLE IF EXISTS flt_warranties CASCADE;
DROP TABLE IF EXISTS flt_tire_logs CASCADE;
DROP TABLE IF EXISTS flt_tires CASCADE;
DROP TABLE IF EXISTS flt_equipment CASCADE;

COMMIT;
