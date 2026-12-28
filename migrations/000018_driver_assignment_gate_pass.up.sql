-- 000018_driver_assignment_gate_pass.up.sql
-- Additive columns on bkg_driver_assignments for unified Gate Pass QR & Security Gate Check-Out timestamp.
-- Does NOT modify any of the 23 core tables from 000001_init_schema.

ALTER TABLE bkg_driver_assignments
    ADD COLUMN IF NOT EXISTS gate_pass_qr VARCHAR(64),
    ADD COLUMN IF NOT EXISTS gate_checkout_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS gate_checkout_by UUID REFERENCES emp_user(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS gate_checkout_notes TEXT,
    ADD COLUMN IF NOT EXISTS gate_returned_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS gate_returned_by UUID REFERENCES emp_user(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_bkg_driver_assignments_gate_qr
    ON bkg_driver_assignments (tenant_id, UPPER(gate_pass_qr))
    WHERE gate_pass_qr IS NOT NULL;
