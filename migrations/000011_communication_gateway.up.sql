-- ============================================================================
-- Migration   : 000011_communication_gateway.up.sql
-- Project     : Pool Station Enterprise (Komunikasi WAHA / SMTP / Telegram)
-- Target DB   : pool_station_db (PostgreSQL 16, Explicit RLS)
-- Scope       : 2 Tabel Aditif (sys_communication_settings, sys_comm_delivery_logs)
-- ============================================================================

BEGIN;

-- 1. Konfigurasi Komunikasi Terpadu per Tenant (Adaptasi frmSettingCommunication)
CREATE TABLE IF NOT EXISTS sys_communication_settings (
    tenant_id                        UUID PRIMARY KEY REFERENCES sys_tenants(id) ON DELETE CASCADE,

    -- 1. Email SMTP
    smtp_host                        VARCHAR(160) NOT NULL DEFAULT '',
    smtp_port                        INT NOT NULL DEFAULT 587,
    smtp_user                        VARCHAR(160) NOT NULL DEFAULT '',
    smtp_pass_enc                    TEXT NOT NULL DEFAULT '',
    sender_name                      VARCHAR(120) NOT NULL DEFAULT 'Pool Station Official',
    is_ssl                           BOOLEAN NOT NULL DEFAULT TRUE,

    -- 2. WhatsApp Gateway API (WAHA / REST / wa.me)
    wa_send_mode                     VARCHAR(20) NOT NULL DEFAULT 'wa_me'
                                     CHECK (wa_send_mode IN ('gateway', 'wa_me')),
    wa_fallback_to_wame              BOOLEAN NOT NULL DEFAULT TRUE,
    wa_api_url                       VARCHAR(255) NOT NULL DEFAULT 'http://localhost:3001',
    wa_auth_mode                     VARCHAR(20) NOT NULL DEFAULT 'waha'
                                     CHECK (wa_auth_mode IN ('crm_engine', 'wablast', 'waha', 'evolution', 'raw', 'bearer', 'x-api-key', 'body')),
    wa_api_token_enc                 TEXT NOT NULL DEFAULT '',
    wa_session_name                  VARCHAR(80) NOT NULL DEFAULT 'default',
    wa_default_number                VARCHAR(40) NOT NULL DEFAULT '',
    wa_bot_enabled                   BOOLEAN NOT NULL DEFAULT TRUE,
    portal_base_url                  VARCHAR(255) NOT NULL DEFAULT 'http://localhost:3000',

    -- 3. Telegram Bot (Alert Grup Admin GA & Watchdog)
    telegram_bot_token_enc           TEXT NOT NULL DEFAULT '',
    telegram_chat_id                 VARCHAR(80) NOT NULL DEFAULT '',
    telegram_alerts_enabled          BOOLEAN NOT NULL DEFAULT TRUE,

    -- 4. Support & Eskalasi WhatsApp Kontekstual (/book & Mobile)
    support_whatsapp_enabled         BOOLEAN NOT NULL DEFAULT TRUE,
    support_whatsapp_ga_number       VARCHAR(40) NOT NULL DEFAULT '081200000002',
    support_whatsapp_security_number VARCHAR(40) NOT NULL DEFAULT '081200000004',
    support_whatsapp_helpdesk_number VARCHAR(40) NOT NULL DEFAULT '081200000001',

    updated_by                       UUID REFERENCES emp_user(id) ON DELETE SET NULL,
    updated_at                       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Seed default konfigurasi untuk tenant aktif (sebelum FORCE RLS)
INSERT INTO sys_communication_settings (tenant_id)
SELECT id FROM sys_tenants
ON CONFLICT (tenant_id) DO NOTHING;

-- 2. Log Pengiriman & Inbound Bot (Observability WAHA / SMTP / Telegram)
CREATE TABLE IF NOT EXISTS sys_comm_delivery_logs (
    id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id         UUID NOT NULL REFERENCES sys_tenants(id) ON DELETE CASCADE,
    channel           VARCHAR(20) NOT NULL CHECK (channel IN ('WHATSAPP', 'EMAIL', 'TELEGRAM', 'WA_INBOUND')),
    direction         VARCHAR(15) NOT NULL DEFAULT 'OUTBOUND' CHECK (direction IN ('OUTBOUND', 'INBOUND')),
    event_name        VARCHAR(60) NOT NULL,
    recipient         VARCHAR(160) NOT NULL,
    message_preview   TEXT,
    status            VARCHAR(25) NOT NULL CHECK (status IN ('SENT', 'FAILED', 'FALLBACK_WAME', 'SKIPPED', 'RECEIVED')),
    http_status       INT NOT NULL DEFAULT 0,
    provider_response TEXT,
    error_message     TEXT,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_sys_comm_logs_tenant_time
    ON sys_comm_delivery_logs (tenant_id, created_at DESC);

-- ============================================================================
-- RLS Multi-Tenant Eksplisit (2 Tabel Migrasi 000011)
-- ============================================================================

ALTER TABLE sys_communication_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE sys_communication_settings FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_sys_communication_settings ON sys_communication_settings;
CREATE POLICY tenant_isolation_sys_communication_settings ON sys_communication_settings
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

ALTER TABLE sys_comm_delivery_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE sys_comm_delivery_logs FORCE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_sys_comm_delivery_logs ON sys_comm_delivery_logs;
CREATE POLICY tenant_isolation_sys_comm_delivery_logs ON sys_comm_delivery_logs
    USING (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant_id', true), '')::uuid);

COMMIT;
