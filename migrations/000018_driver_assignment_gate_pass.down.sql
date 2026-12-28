-- 000018_driver_assignment_gate_pass.down.sql
DROP INDEX IF EXISTS idx_bkg_driver_assignments_gate_qr;

ALTER TABLE bkg_driver_assignments
    DROP COLUMN IF EXISTS gate_returned_by,
    DROP COLUMN IF EXISTS gate_returned_at,
    DROP COLUMN IF EXISTS gate_checkout_notes,
    DROP COLUMN IF EXISTS gate_checkout_by,
    DROP COLUMN IF EXISTS gate_checkout_at,
    DROP COLUMN IF EXISTS gate_pass_qr;
