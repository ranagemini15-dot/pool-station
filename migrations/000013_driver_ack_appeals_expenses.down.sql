-- Rollback migration 000013_driver_ack_appeals_expenses
DROP TABLE IF EXISTS sys_driver_notifications;
DROP TABLE IF EXISTS ops_driver_expense_reports;
DROP TABLE IF EXISTS ops_driver_acknowledgements;
