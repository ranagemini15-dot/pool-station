-- ============================================================================
-- Rollback Migration: 000003_integration_dynamic_master.down.sql
-- ============================================================================

BEGIN;

DROP TABLE IF EXISTS sys_webhook_deliveries CASCADE;
DROP TABLE IF EXISTS sys_webhooks CASCADE;
DROP TABLE IF EXISTS sys_integration_connectors CASCADE;
DROP TABLE IF EXISTS sys_custom_field_values CASCADE;
DROP TABLE IF EXISTS sys_custom_field_defs CASCADE;
DROP TABLE IF EXISTS sys_reference_items CASCADE;
DROP TABLE IF EXISTS sys_approval_delegations CASCADE;
DROP TABLE IF EXISTS sys_user_scopes CASCADE;
DROP TABLE IF EXISTS sys_user_sessions CASCADE;

COMMIT;
