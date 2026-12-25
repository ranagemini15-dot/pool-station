-- ============================================================================
-- Migration   : 000010_sop_flow_v27.up.sql
-- Project     : Pool Station Enterprise (SOP Final v2.7)
-- Target DB   : pool_station_db (PostgreSQL 16 + PostGIS, Explicit RLS)
-- Scope       : 5 Tabel Aditif (sys_sop_policies, bkg_sop_workflows,
--               aud_user_compliance_logs, sys_magic_links,
--               flt_vehicle_tracker_config)
-- Agent Notes : 100% Additive. Tidak mengubah DDL 23 tabel inti 000001.
-- ============================================================================

BEGIN;

-- 1. Kebijakan Operasional SOP v2.7 per Tenant
CREATE TABLE IF NOT EXISTS sys_sop_policies (
    tenant_id                              UUID PRIMARY KEY REFERENCES sys_tenants(id) ON DELETE CASCADE,
    fast_track_max_hours                   INT NOT NULL DEFAULT 12 CHECK (fast_track_max_hours > 0),
    fast_track_in_town_only                BOOLEAN NOT NULL DEFAULT TRUE,
    require_pre_checkout_inspection        BOOLEAN NOT NULL DEFAULT TRUE,
    gps_tracking_required_internal_driver  BOOLEAN NOT NULL DEFAULT TRUE,
    gps_tracking_required_self_drive       BOOLEAN NOT NULL DEFAULT FALSE,
    gps_silence_alert_minutes              INT NOT NULL DEFAULT 10 CHECK (gps_silence_alert_minutes > 0),
    gps_violation_escalation_threshold     INT NOT NULL DEFAULT 2 CHECK (gps_violation_escalation_threshold > 0),
    key_custody_location                   VARCHAR(30) NOT NULL DEFAULT 'SECURITY_POST'
                                           CHECK (key_custody_location IN ('SECURITY_POST', 'GA_DESK', 'SMART_CABINET')),
    key_return_timeout_minutes             INT NOT NULL DEFAULT 30 CHECK (key_return_timeout_minutes > 0),
    public_booking_enabled                 BOOLEAN NOT NULL DEFAULT TRUE,
    updated_at                             TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Seed default kebijakan SOP v2.7 untuk seluruh tenant aktif (sebelum FORCE RLS)
INSERT INTO sys_sop_policies (tenant_id)
SELECT id FROM sys_tenants
ON CONFLICT (tenant_id) DO NOTHING;

-- 2. Alur Detail SOP v2.7 per Booking (Pre-Checkout, Gate Out, Gate Return, Post-Checkin, Key Custody)
CREATE TABLE IF NOT EXISTS bkg_sop_workflows (
    id                           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id                    UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    booking_id                   UUID NOT NULL REFERENCES bkg_bookings(id) ON DELETE CASCADE,
    is_out_of_town               BOOLEAN NOT NULL DEFAULT FALSE,
    approval_track               VARCHAR(30) NOT NULL DEFAULT 'FAST_TRACK_GA'
                                 CHECK (approval_track IN ('FAST_TRACK_GA', 'TWO_STEP_SUPERVISOR_GA')),
    requires_gps_tracking        BOOLEAN NOT NULL DEFAULT FALSE,
    sop_stage                    VARCHAR(35) NOT NULL DEFAULT 'REQUESTED'
                                 CHECK (sop_stage IN (
                                     'REQUESTED',
                                     'APPROVED_AWAITING_PRECHECK',
                                     'PRECHECK_READY_FOR_GATE',
                                     'CHECKED_OUT_ON_TRIP',
                                     'RETURNED_AT_GATE',
                                     'POSTCHECK_DONE_AWAITING_KEY',
                                     'COMPLETED',
                                     'CANCELLED'
                                 )),

    -- Langkah 3: Pre-Check-Out (Pengemudi Aktual)
    pre_checkout_by              UUID REFERENCES emp_user(id) ON DELETE SET NULL,
    pre_checkout_channel         VARCHAR(25) CHECK (pre_checkout_channel IN ('DRIVER_APP', 'WEB_MAGIC_LINK', 'WEB_PORTAL')),
    pre_checkout_completed_at    TIMESTAMPTZ,
    pre_checkout_odometer_km     INT,
    pre_checkout_fuel_pct        INT,
    pre_checkout_etoll_balance   NUMERIC(12, 2),
    pre_checkout_checklist_json  JSONB NOT NULL DEFAULT '{}'::jsonb,
    pre_checkout_photo_urls      JSONB NOT NULL DEFAULT '[]'::jsonb,

    -- Langkah 4: Konfirmasi Keluar Gerbang + Serah Kunci (Pos Security)
    gate_checkout_at             TIMESTAMPTZ,
    gate_checkout_by             UUID REFERENCES emp_user(id) ON DELETE SET NULL,
    keys_handed_out_at           TIMESTAMPTZ,

    -- Langkah 6A: Scan Stiker QR Permanen Mobil di Gerbang Masuk (3 Detik)
    gate_returned_at             TIMESTAMPTZ,
    gate_returned_by             UUID REFERENCES emp_user(id) ON DELETE SET NULL,
    gate_return_qr_scanned       VARCHAR(120),

    -- Langkah 6B: Inspeksi Akhir di Slot Parkir Pool
    post_checkin_by              UUID REFERENCES emp_user(id) ON DELETE SET NULL,
    post_checkin_completed_at    TIMESTAMPTZ,
    post_checkin_odometer_km     INT,
    post_checkin_fuel_pct        INT,
    post_checkin_etoll_balance   NUMERIC(12, 2),
    post_checkin_photo_urls      JSONB NOT NULL DEFAULT '[]'::jsonb,
    post_checkin_notes           TEXT,

    -- Langkah 6C: Konfirmasi Terima Kunci/STNK/E-Toll di Pos Security -> COMPLETED
    keys_returned_at             TIMESTAMPTZ,
    keys_received_by             UUID REFERENCES emp_user(id) ON DELETE SET NULL,

    -- Watchdog Telemetri & Kunci
    last_telemetry_at            TIMESTAMPTZ,
    gps_offline_incidents_count  INT NOT NULL DEFAULT 0,
    gps_alert_last_sent_at       TIMESTAMPTZ,
    key_timeout_alert_sent_at    TIMESTAMPTZ,

    created_at                   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at                   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (tenant_id, booking_id)
);

CREATE INDEX IF NOT EXISTS idx_bkg_sop_workflows_stage
    ON bkg_sop_workflows (tenant_id, sop_stage, updated_at DESC);
CREATE INDEX IF NOT EXISTS idx_bkg_sop_workflows_gps_watch
    ON bkg_sop_workflows (sop_stage, requires_gps_tracking, last_telemetry_at)
    WHERE sop_stage = 'CHECKED_OUT_ON_TRIP' AND requires_gps_tracking = TRUE;
CREATE INDEX IF NOT EXISTS idx_bkg_sop_workflows_key_watch
    ON bkg_sop_workflows (sop_stage, gate_returned_at)
    WHERE sop_stage IN ('RETURNED_AT_GATE', 'POSTCHECK_DONE_AWAITING_KEY') AND keys_returned_at IS NULL;

-- 3. Log Kepatuhan GPS & Pengembalian Kunci (Masuk Pertimbangan Approval 90 Hari)
CREATE TABLE IF NOT EXISTS aud_user_compliance_logs (
    id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id         UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    user_id           UUID NOT NULL REFERENCES emp_user(id) ON DELETE CASCADE,
    booking_id        UUID REFERENCES bkg_bookings(id) ON DELETE SET NULL,
    vehicle_id        UUID REFERENCES flt_vehicles(id) ON DELETE SET NULL,
    violation_type    VARCHAR(40) NOT NULL
                      CHECK (violation_type IN (
                          'GPS_SIGNAL_LOST_10M',
                          'GPS_DISABLED_BY_USER',
                          'PERMISSION_REVOKED',
                          'KEY_RETURN_OVERDUE'
                      )),
    severity          VARCHAR(15) NOT NULL DEFAULT 'HIGH'
                      CHECK (severity IN ('LOW', 'MEDIUM', 'HIGH')),
    silence_minutes   INT NOT NULL DEFAULT 0,
    last_lat          DOUBLE PRECISION,
    last_lon          DOUBLE PRECISION,
    detected_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    resolved_at       TIMESTAMPTZ,
    user_explanation  TEXT,
    audit_status      VARCHAR(30) NOT NULL DEFAULT 'OPEN'
                      CHECK (audit_status IN (
                          'OPEN',
                          'AUTO_VERIFIED_BLANK_SPOT',
                          'VALID_VIOLATION',
                          'EXCUSED'
                      )),
    reviewed_by       UUID REFERENCES emp_user(id) ON DELETE SET NULL,
    reviewed_at       TIMESTAMPTZ,
    review_notes      TEXT,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_aud_compliance_user_90d
    ON aud_user_compliance_logs (tenant_id, user_id, detected_at DESC);
CREATE INDEX IF NOT EXISTS idx_aud_compliance_open
    ON aud_user_compliance_logs (tenant_id, audit_status, detected_at DESC)
    WHERE audit_status IN ('OPEN', 'VALID_VIOLATION');

-- 4. Magic Link Bertanda Tangan (WA Bot & Web Portal /book, /m/pre-checkout, /m/post-checkin)
CREATE TABLE IF NOT EXISTS sys_magic_links (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id   UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    token_hash  VARCHAR(128) NOT NULL UNIQUE,
    purpose     VARCHAR(30) NOT NULL
                CHECK (purpose IN ('PUBLIC_BOOKING', 'PRE_CHECKOUT', 'POST_CHECKIN', 'STATUS_TRACKING')),
    user_id     UUID REFERENCES emp_user(id) ON DELETE SET NULL,
    booking_id  UUID REFERENCES bkg_bookings(id) ON DELETE CASCADE,
    expires_at  TIMESTAMPTZ NOT NULL,
    used_at     TIMESTAMPTZ,
    revoked_at  TIMESTAMPTZ,
    created_by  UUID REFERENCES emp_user(id) ON DELETE SET NULL,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_sys_magic_links_lookup
    ON sys_magic_links (tenant_id, booking_id, purpose, expires_at DESC);

-- 5. Konfigurasi Hardware GPS & Slot Lemari Kunci per Kendaraan
CREATE TABLE IF NOT EXISTS flt_vehicle_tracker_config (
    vehicle_id            UUID PRIMARY KEY REFERENCES flt_vehicles(id) ON DELETE CASCADE,
    tenant_id             UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    has_hardware_gps      BOOLEAN NOT NULL DEFAULT FALSE,
    tracker_imei          VARCHAR(64),
    key_cabinet_slot      VARCHAR(60),
    key_custody_location  VARCHAR(30) NOT NULL DEFAULT 'SECURITY_POST'
                          CHECK (key_custody_location IN ('SECURITY_POST', 'GA_DESK', 'SMART_CABINET')),
    updated_at            TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================================
-- RLS Multi-Tenant Eksplisit (5 Tabel Migrasi 000010)
-- ============================================================================

ALTER TABLE sys_sop_policies ENABLE ROW LEVEL SECURITY;
ALTER TABLE sys_sop_policies FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_sys_sop_policies ON sys_sop_policies;
CREATE POLICY tenant_isolation_sys_sop_policies ON sys_sop_policies
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE bkg_sop_workflows ENABLE ROW LEVEL SECURITY;
ALTER TABLE bkg_sop_workflows FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_bkg_sop_workflows ON bkg_sop_workflows;
CREATE POLICY tenant_isolation_bkg_sop_workflows ON bkg_sop_workflows
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE aud_user_compliance_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE aud_user_compliance_logs FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_aud_user_compliance_logs ON aud_user_compliance_logs;
CREATE POLICY tenant_isolation_aud_user_compliance_logs ON aud_user_compliance_logs
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE sys_magic_links ENABLE ROW LEVEL SECURITY;
ALTER TABLE sys_magic_links FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_sys_magic_links ON sys_magic_links;
CREATE POLICY tenant_isolation_sys_magic_links ON sys_magic_links
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE flt_vehicle_tracker_config ENABLE ROW LEVEL SECURITY;
ALTER TABLE flt_vehicle_tracker_config FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_flt_vehicle_tracker_config ON flt_vehicle_tracker_config;
CREATE POLICY tenant_isolation_flt_vehicle_tracker_config ON flt_vehicle_tracker_config
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

COMMIT;
