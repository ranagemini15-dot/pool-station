ALTER TABLE sys_sop_policies
  ADD COLUMN IF NOT EXISTS pre_checkout_grace_minutes INT NOT NULL DEFAULT 60
  CHECK (pre_checkout_grace_minutes BETWEEN 0 AND 720);
