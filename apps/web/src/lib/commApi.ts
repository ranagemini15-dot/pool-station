import { apiFetch } from "./api";

export type WaSendMode = "gateway" | "wa_me";
export type WaAuthMode =
  | "crm_engine"
  | "wablast"
  | "waha"
  | "evolution"
  | "raw"
  | "bearer"
  | "x-api-key"
  | "body";

export interface CommSettings {
  smtp_host: string;
  smtp_port: number;
  smtp_user: string;
  smtp_pass?: string;
  has_smtp_pass: boolean;
  sender_name: string;
  is_ssl: boolean;
  wa_send_mode: WaSendMode;
  wa_fallback_to_wame: boolean;
  wa_api_url: string;
  wa_auth_mode: WaAuthMode;
  wa_api_token?: string;
  has_wa_api_token: boolean;
  wa_session_name: string;
  wa_default_number: string;
  wa_bot_enabled: boolean;
  portal_base_url: string;
  telegram_bot_token?: string;
  has_telegram_bot_token: boolean;
  telegram_chat_id: string;
  telegram_alerts_enabled: boolean;
  support_whatsapp_enabled: boolean;
  support_whatsapp_ga_number: string;
  support_whatsapp_security_number: string;
  support_whatsapp_helpdesk_number: string;
  updated_at: string;
}

export interface CommSupportInfo {
  wa_send_mode: WaSendMode;
  wa_fallback_to_wame: boolean;
  enabled: boolean;
  ga_number: string;
  security_number: string;
  helpdesk_number: string;
}

export interface CommDeliveryLog {
  id: string;
  channel: "WHATSAPP" | "EMAIL" | "TELEGRAM" | "WA_INBOUND";
  direction: "OUTBOUND" | "INBOUND";
  event_name: string;
  recipient: string;
  message_preview: string;
  status: "SENT" | "FAILED" | "FALLBACK_WAME" | "SKIPPED" | "RECEIVED";
  http_status: number;
  provider_response: string;
  error_message: string;
  created_at: string;
}

export interface TestEmailPayload {
  smtp_host?: string;
  smtp_port?: number;
  smtp_user?: string;
  smtp_pass?: string;
  sender_name?: string;
  is_ssl?: boolean;
  to_email: string;
}

export interface TestWhatsAppPayload {
  wa_api_url?: string;
  wa_auth_mode?: WaAuthMode;
  wa_api_token?: string;
  wa_session_name?: string;
  wa_default_number?: string;
  to_phone: string;
  message?: string;
}

export interface TestTelegramPayload {
  telegram_bot_token?: string;
  telegram_chat_id?: string;
  message?: string;
}

export async function getPublicCommSupport(): Promise<CommSupportInfo> {
  const res = await apiFetch<CommSupportInfo>("/public/comm/support", {
    skipTenant: true,
  });
  return res.data;
}

export async function getCommSettings(): Promise<CommSettings> {
  const res = await apiFetch<CommSettings>("/comm/settings");
  return res.data;
}

export async function saveCommSettings(
  payload: Partial<CommSettings>
): Promise<CommSettings> {
  const res = await apiFetch<CommSettings>("/comm/settings", {
    method: "PUT",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function testCommEmail(
  payload: TestEmailPayload
): Promise<{ to: string }> {
  const res = await apiFetch<{ to: string }>("/comm/test-email", {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function testCommWhatsApp(
  payload: TestWhatsAppPayload
): Promise<{ to: string; http_status: number; gateway_response: string }> {
  const res = await apiFetch<{
    to: string;
    http_status: number;
    gateway_response: string;
  }>("/comm/test-whatsapp", {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function testCommTelegram(
  payload: TestTelegramPayload
): Promise<{ chat_id: string; http_status: number }> {
  const res = await apiFetch<{ chat_id: string; http_status: number }>(
    "/comm/test-telegram",
    {
      method: "POST",
      body: JSON.stringify(payload),
    }
  );
  return res.data;
}

export async function getCommDeliveryLogs(): Promise<CommDeliveryLog[]> {
  const res = await apiFetch<CommDeliveryLog[]>("/comm/logs");
  return res.data ?? [];
}
