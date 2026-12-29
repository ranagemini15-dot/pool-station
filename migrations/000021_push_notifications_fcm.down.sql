-- ============================================================================
-- Migration   : 000021_push_notifications_fcm.down.sql
-- Project     : Pool Station Enterprise (Rollback FCM Push Notifications)
-- ============================================================================

BEGIN;

DROP POLICY IF EXISTS tenant_isolation_sys_push_delivery_logs ON sys_push_delivery_logs;
DROP POLICY IF EXISTS tenant_isolation_sys_push_devices ON sys_push_devices;
DROP POLICY IF EXISTS tenant_isolation_sys_push_settings ON sys_push_settings;

DROP TABLE IF EXISTS sys_push_delivery_logs;
DROP TABLE IF EXISTS sys_push_devices;
DROP TABLE IF EXISTS sys_push_settings;

COMMIT;
