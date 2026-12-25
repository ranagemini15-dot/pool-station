-- ============================================================================
-- Migration   : 000013_driver_ack_appeals_expenses.up.sql
-- Project     : Pool Station Enterprise (Driver App v2.9)
-- Target DB   : pool_station_db (PostgreSQL 16 + PostGIS, Explicit RLS)
-- Scope       : 3 Tabel Aditif:
--                 1. ops_driver_acknowledgements (Konfirmasi ala Ojol & Banding)
--                 2. ops_driver_expense_reports  (Laporan Biaya + Foto Nota /pool/report/image)
--                 3. sys_driver_notifications    (Notifikasi Real-Time Aplikasi Supir)
-- Agent Notes : 100% Additive. Tidak mengubah DDL 23 tabel inti 000001.
--               Wajib mempertahankan RLS eksplisit (tanpa DO $$ / EXECUTE format).
-- ============================================================================

-- 1. Konfirmasi Penugasan ala Ojol & Banding Penolakan Supir
CREATE TABLE IF NOT EXISTS ops_driver_acknowledgements (
    id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id         UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    task_kind         VARCHAR(25) NOT NULL CHECK (task_kind IN ('POOL_BOOKING', 'DRIVER_ASSIGNMENT')),
    task_id           UUID NOT NULL,
    driver_user_id    UUID NOT NULL REFERENCES emp_user(id) ON DELETE CASCADE,
    ack_status        VARCHAR(20) NOT NULL DEFAULT 'PENDING'
                      CHECK (ack_status IN ('PENDING', 'CONFIRMED', 'APPEALED', 'APPEAL_APPROVED', 'APPEAL_REJECTED')),
    is_emergency      BOOLEAN NOT NULL DEFAULT FALSE,
    confirmed_at      TIMESTAMPTZ,
    appeal_category   VARCHAR(30)
                      CHECK (appeal_category IS NULL OR appeal_category IN ('LEAVE_PLAN', 'OTHER_TASK', 'HEALTH', 'PERSONAL_URGENT', 'OTHER')),
    appeal_reason     TEXT,
    appealed_at       TIMESTAMPTZ,
    reviewed_by       UUID REFERENCES emp_user(id) ON DELETE SET NULL,
    reviewed_at       TIMESTAMPTZ,
    review_notes      TEXT,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT ops_driver_ack_uq UNIQUE (tenant_id, task_kind, task_id, driver_user_id)
);

CREATE INDEX IF NOT EXISTS idx_ops_driver_ack_driver_status
    ON ops_driver_acknowledgements (tenant_id, driver_user_id, ack_status);

CREATE INDEX IF NOT EXISTS idx_ops_driver_ack_task
    ON ops_driver_acknowledgements (tenant_id, task_kind, task_id);

DROP TRIGGER IF EXISTS trg_ops_driver_acknowledgements_updated ON ops_driver_acknowledgements;
CREATE TRIGGER trg_ops_driver_acknowledgements_updated
    BEFORE UPDATE ON ops_driver_acknowledgements
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

ALTER TABLE ops_driver_acknowledgements ENABLE ROW LEVEL SECURITY;
ALTER TABLE ops_driver_acknowledgements FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS p_ops_driver_acknowledgements_iso ON ops_driver_acknowledgements;
CREATE POLICY p_ops_driver_acknowledgements_iso ON ops_driver_acknowledgements
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

-- 2. Pelaporan & Update Biaya Perjalanan Dinas + Foto Nota (/pool/report/image)
CREATE TABLE IF NOT EXISTS ops_driver_expense_reports (
    id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id             UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    task_kind             VARCHAR(25) NOT NULL CHECK (task_kind IN ('POOL_BOOKING', 'DRIVER_ASSIGNMENT')),
    booking_id            UUID REFERENCES bkg_bookings(id) ON DELETE CASCADE,
    driver_assignment_id  UUID REFERENCES bkg_driver_assignments(id) ON DELETE CASCADE,
    trip_expense_id       UUID REFERENCES ops_trip_expenses(id) ON DELETE SET NULL,
    driver_user_id        UUID NOT NULL REFERENCES emp_user(id) ON DELETE CASCADE,
    expense_category      VARCHAR(30) NOT NULL
                          CHECK (expense_category IN ('FUEL', 'ETOLL', 'PARKING', 'TIRE_REPAIR', 'WASH', 'MEAL', 'FINE', 'OTHER')),
    amount                NUMERIC(14, 2) NOT NULL CHECK (amount >= 0),
    liters                NUMERIC(10, 2),
    merchant_name         VARCHAR(120),
    description           TEXT,
    receipt_image_url     TEXT NOT NULL,
    billed_to             VARCHAR(20) NOT NULL DEFAULT 'COMPANY'
                          CHECK (billed_to IN ('COMPANY', 'PERSONAL')),
    status                VARCHAR(20) NOT NULL DEFAULT 'SUBMITTED'
                          CHECK (status IN ('SUBMITTED', 'VERIFIED', 'REJECTED')),
    expense_date          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_at            TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at            TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT ops_driver_expense_task_ref_ck CHECK (
        (task_kind = 'POOL_BOOKING' AND booking_id IS NOT NULL) OR
        (task_kind = 'DRIVER_ASSIGNMENT' AND driver_assignment_id IS NOT NULL)
    )
);

CREATE INDEX IF NOT EXISTS idx_ops_driver_expense_reports_driver_date
    ON ops_driver_expense_reports (tenant_id, driver_user_id, expense_date DESC);

CREATE INDEX IF NOT EXISTS idx_ops_driver_expense_reports_booking
    ON ops_driver_expense_reports (tenant_id, booking_id);

CREATE INDEX IF NOT EXISTS idx_ops_driver_expense_reports_assignment
    ON ops_driver_expense_reports (tenant_id, driver_assignment_id);

DROP TRIGGER IF EXISTS trg_ops_driver_expense_reports_updated ON ops_driver_expense_reports;
CREATE TRIGGER trg_ops_driver_expense_reports_updated
    BEFORE UPDATE ON ops_driver_expense_reports
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

ALTER TABLE ops_driver_expense_reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE ops_driver_expense_reports FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS p_ops_driver_expense_reports_iso ON ops_driver_expense_reports;
CREATE POLICY p_ops_driver_expense_reports_iso ON ops_driver_expense_reports
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

-- 3. Notifikasi Aplikasi Supir (Real-Time Polling)
CREATE TABLE IF NOT EXISTS sys_driver_notifications (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id       UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    driver_user_id  UUID NOT NULL REFERENCES emp_user(id) ON DELETE CASCADE,
    notif_type      VARCHAR(35) NOT NULL
                    CHECK (notif_type IN ('NEW_POOL_TASK', 'NEW_DRIVER_ASSIGNMENT', 'EMERGENCY_ASSIGNMENT', 'TASK_CANCELLED', 'APPEAL_REVIEWED', 'SYSTEM_INFO')),
    task_kind       VARCHAR(25)
                    CHECK (task_kind IS NULL OR task_kind IN ('POOL_BOOKING', 'DRIVER_ASSIGNMENT')),
    task_id         UUID,
    title           VARCHAR(180) NOT NULL,
    body            TEXT NOT NULL,
    requires_ack    BOOLEAN NOT NULL DEFAULT FALSE,
    is_read         BOOLEAN NOT NULL DEFAULT FALSE,
    read_at         TIMESTAMPTZ,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_sys_driver_notifications_feed
    ON sys_driver_notifications (tenant_id, driver_user_id, is_read, created_at DESC);

ALTER TABLE sys_driver_notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE sys_driver_notifications FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS p_sys_driver_notifications_iso ON sys_driver_notifications;
CREATE POLICY p_sys_driver_notifications_iso ON sys_driver_notifications
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);
