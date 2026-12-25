package comm

import (
"context"
"crypto/subtle"
"database/sql"
"encoding/json"
"errors"
"fmt"
"net/http"
"strings"
"time"

"github.com/go-chi/chi/v5"
"github.com/google/uuid"
"github.com/jackc/pgx/v5"
"github.com/jackc/pgx/v5/pgxpool"

"pool-station/api/internal/middleware"
)

type Handler struct {
pool   *pgxpool.Pool
encKey []byte
}

func NewHandler(pool *pgxpool.Pool, encKey []byte) *Handler {
return &Handler{pool: pool, encKey: encKey}
}

func (h *Handler) RegisterPublicRoutes(r chi.Router, prefix string) {
p := strings.TrimRight(prefix, "/")
r.Get(p+"/public/comm/support", h.GetPublicSupport)
r.Post(p+"/webhooks/crm-waiver-confirm", h.HandleCRMWaiverConfirm)
	r.Post(p+"/webhooks/wablast", h.HandleInboundWebhook)
r.Post(p+"/webhooks/evolution", h.HandleInboundWebhook)
r.Post(p+"/webhooks/waha", h.HandleInboundWebhook)
}

func (h *Handler) RegisterProtectedRoutes(r chi.Router) {
r.With(middleware.RequireAnyPermission("integration:view", "master:view")).Get("/comm/settings", h.GetSettings)
r.With(middleware.RequireAnyPermission("integration:manage", "master:manage")).Put("/comm/settings", h.SaveSettings)
r.With(middleware.RequireAnyPermission("integration:manage", "master:manage")).Post("/comm/test-email", h.TestEmail)
r.With(middleware.RequireAnyPermission("integration:manage", "master:manage")).Post("/comm/test-whatsapp", h.TestWhatsApp)
r.With(middleware.RequireAnyPermission("integration:manage", "master:manage")).Post("/comm/test-telegram", h.TestTelegram)
r.With(middleware.RequireAnyPermission("integration:view", "master:view")).Get("/comm/logs", h.ListDeliveryLogs)
}

func writeJSON(w http.ResponseWriter, status int, payload any) {
w.Header().Set("Content-Type", "application/json; charset=utf-8")
w.WriteHeader(status)
_ = json.NewEncoder(w).Encode(payload)
}

func writeOK(w http.ResponseWriter, status int, msg string, data any) {
writeJSON(w, status, map[string]any{"success": true, "message": msg, "data": data})
}

func writeErr(w http.ResponseWriter, status int, code, msg string) {
writeJSON(w, status, map[string]any{
"success": false,
"error":   map[string]any{"code": code, "message": msg},
})
}

func (h *Handler) withTenantTx(ctx context.Context, tenantID uuid.UUID, fn func(tx pgx.Tx) error) error {
tx, err := h.pool.Begin(ctx)
if err != nil {
return err
}
defer func() { _ = tx.Rollback(ctx) }()
if _, err := tx.Exec(ctx, "SELECT set_config('app.current_tenant_id', $1, true)", tenantID.String()); err != nil {
return err
}
if err := fn(tx); err != nil {
return err
}
return tx.Commit(ctx)
}

func (h *Handler) resolveTenant(ctx context.Context, r *http.Request) (uuid.UUID, error) {
if meta, ok := middleware.GetRequestMeta(ctx); ok && meta.TenantID != uuid.Nil {
return meta.TenantID, nil
}
if id, err := uuid.Parse(strings.TrimSpace(r.Header.Get("X-Tenant-ID"))); err == nil {
return id, nil
}
var id uuid.UUID
err := h.pool.QueryRow(ctx, `SELECT id FROM sys_tenants WHERE is_active = TRUE ORDER BY created_at ASC LIMIT 1`).Scan(&id)
return id, err
}

func actorFromReq(r *http.Request) (*uuid.UUID, string, string) {
if meta, ok := middleware.GetRequestMeta(r.Context()); ok {
var uid *uuid.UUID
if meta.UserID != nil && *meta.UserID != uuid.Nil {
copyID := *meta.UserID
uid = &copyID
}
role := strings.ToUpper(strings.TrimSpace(meta.UserRole))
for _, rc := range meta.Roles {
up := strings.ToUpper(strings.TrimSpace(rc))
if up == "SUPER_ADMIN" {
role = "SUPER_ADMIN"
break
}
if up == "ADMIN_GA" && role != "SUPER_ADMIN" {
role = "ADMIN_GA"
}
}
if role == "" {
role = "USER"
}
platform := strings.ToUpper(strings.TrimSpace(meta.Platform))
if platform == "" {
platform = "WEB"
}
return uid, role, platform
}
var uid *uuid.UUID
if parsed, err := uuid.Parse(strings.TrimSpace(r.Header.Get("X-User-ID"))); err == nil {
uid = &parsed
}
role := strings.ToUpper(strings.TrimSpace(r.Header.Get("X-User-Role")))
if role == "" {
role = "USER"
}
platform := strings.ToUpper(strings.TrimSpace(r.Header.Get("X-Platform")))
if platform == "" {
platform = "WEB"
}
return uid, role, platform
}

func verifyInboundWebhookAuth(r *http.Request, cfg SettingsRecord) bool {
expected := strings.TrimSpace(cfg.WaAPIToken)
if expected == "" {
return true
}
for _, cand := range []string{
r.Header.Get("X-Webhook-Secret"),
r.Header.Get("X-API-Key"),
r.Header.Get("X-Number-Key"),
strings.TrimPrefix(strings.TrimSpace(r.Header.Get("Authorization")), "Bearer "),
} {
trimmed := strings.TrimSpace(cand)
if trimmed != "" && subtle.ConstantTimeCompare([]byte(trimmed), []byte(expected)) == 1 {
return true
}
}
return false
}

func (h *Handler) loadSettings(ctx context.Context, tenantID uuid.UUID) (SettingsRecord, error) {
var rec SettingsRecord
rec.TenantID = tenantID
var smtpPassEnc, waTokEnc, tgTokEnc string

err := h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
err := tx.QueryRow(ctx, `
SELECT smtp_host, smtp_port, smtp_user, smtp_pass_enc, sender_name, is_ssl,
       wa_send_mode, wa_fallback_to_wame, wa_api_url, wa_auth_mode,
       wa_api_token_enc, wa_session_name, wa_default_number, wa_bot_enabled,
       portal_base_url, telegram_bot_token_enc, telegram_chat_id, telegram_alerts_enabled,
       support_whatsapp_enabled, support_whatsapp_ga_number,
       support_whatsapp_security_number, support_whatsapp_helpdesk_number, updated_at
FROM sys_communication_settings
WHERE tenant_id = $1
`, tenantID).Scan(
&rec.SMTPHost, &rec.SMTPPort, &rec.SMTPUser, &smtpPassEnc, &rec.SenderName, &rec.IsSSL,
&rec.WaSendMode, &rec.WaFallbackToWaMe, &rec.WaAPIURL, &rec.WaAuthMode,
&waTokEnc, &rec.WaSessionName, &rec.WaDefaultNumber, &rec.WaBotEnabled,
&rec.PortalBaseURL, &tgTokEnc, &rec.TelegramChatID, &rec.TelegramAlertsEnabled,
&rec.SupportWhatsAppEnabled, &rec.SupportWhatsAppGANumber,
&rec.SupportWhatsAppSecurityNumber, &rec.SupportWhatsAppHelpdeskNumber, &rec.UpdatedAt,
)
if errors.Is(err, pgx.ErrNoRows) {
_, _ = tx.Exec(ctx, `INSERT INTO sys_communication_settings (tenant_id) VALUES ($1) ON CONFLICT DO NOTHING`, tenantID)
rec.SMTPPort = 587
rec.SenderName = "Pool Station Official"
rec.IsSSL = true
rec.WaSendMode = "wa_me"
rec.WaFallbackToWaMe = true
rec.WaAPIURL = "https://pesan.sygmacorp.com/wablast"
rec.WaAuthMode = "wablast"
rec.WaSessionName = "default"
rec.WaBotEnabled = true
rec.PortalBaseURL = "http://localhost:3000"
rec.TelegramAlertsEnabled = true
rec.SupportWhatsAppEnabled = true
rec.UpdatedAt = time.Now()
return nil
}
return err
})
if err != nil {
return rec, err
}

rec.SMTPPass, _ = decryptSecret(h.encKey, smtpPassEnc)
rec.WaAPIToken, _ = decryptSecret(h.encKey, waTokEnc)
rec.TelegramBotToken, _ = decryptSecret(h.encKey, tgTokEnc)
return rec, nil
}

func toMaskedDTO(rec SettingsRecord) SettingsDTO {
return SettingsDTO{
SMTPHost:                      rec.SMTPHost,
SMTPPort:                      rec.SMTPPort,
SMTPUser:                      rec.SMTPUser,
HasSMTPPass:                   strings.TrimSpace(rec.SMTPPass) != "",
SenderName:                    rec.SenderName,
IsSSL:                         rec.IsSSL,
WaSendMode:                    rec.WaSendMode,
WaFallbackToWaMe:              rec.WaFallbackToWaMe,
WaAPIURL:                      rec.WaAPIURL,
WaAuthMode:                    rec.WaAuthMode,
HasWaAPIToken:                 strings.TrimSpace(rec.WaAPIToken) != "",
WaSessionName:                 rec.WaSessionName,
WaDefaultNumber:               rec.WaDefaultNumber,
WaBotEnabled:                  rec.WaBotEnabled,
PortalBaseURL:                 rec.PortalBaseURL,
HasTelegramBotToken:           strings.TrimSpace(rec.TelegramBotToken) != "",
TelegramChatID:                rec.TelegramChatID,
TelegramAlertsEnabled:         rec.TelegramAlertsEnabled,
SupportWhatsAppEnabled:        rec.SupportWhatsAppEnabled,
SupportWhatsAppGANumber:       rec.SupportWhatsAppGANumber,
SupportWhatsAppSecurityNumber: rec.SupportWhatsAppSecurityNumber,
SupportWhatsAppHelpdeskNumber: rec.SupportWhatsAppHelpdeskNumber,
UpdatedAt:                     rec.UpdatedAt,
}
}

func isMaskedPlaceholder(v string) bool {
t := strings.TrimSpace(v)
return t == "" || t == "••••••••" || t == "********"
}

func (h *Handler) GetPublicSupport(w http.ResponseWriter, r *http.Request) {
ctx := r.Context()
tenantID, err := h.resolveTenant(ctx, r)
if err != nil {
writeErr(w, http.StatusNotFound, "TENANT_NOT_FOUND", "Tenant tidak ditemukan.")
return
}
rec, err := h.loadSettings(ctx, tenantID)
if err != nil {
writeErr(w, http.StatusInternalServerError, "LOAD_SUPPORT_FAILED", err.Error())
return
}
writeOK(w, http.StatusOK, "Kontak bantuan WhatsApp siap.", PublicSupportInfo{
WaSendMode:       rec.WaSendMode,
WaFallbackToWaMe: rec.WaFallbackToWaMe,
Enabled:          rec.SupportWhatsAppEnabled,
GANumber:         NormalizeWADigits(rec.SupportWhatsAppGANumber),
SecurityNumber:   NormalizeWADigits(rec.SupportWhatsAppSecurityNumber),
HelpdeskNumber:   NormalizeWADigits(rec.SupportWhatsAppHelpdeskNumber),
})
}

func (h *Handler) GetSettings(w http.ResponseWriter, r *http.Request) {
ctx := r.Context()
tenantID, err := h.resolveTenant(ctx, r)
if err != nil {
writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "X-Tenant-ID tidak valid.")
return
}
_, role, _ := actorFromReq(r)
if role != "SUPER_ADMIN" && role != "ADMIN_GA" {
writeErr(w, http.StatusForbidden, "FORBIDDEN", "Hanya SUPER_ADMIN atau ADMIN_GA yang dapat melihat pengaturan komunikasi.")
return
}
rec, err := h.loadSettings(ctx, tenantID)
if err != nil {
writeErr(w, http.StatusInternalServerError, "LOAD_SETTINGS_FAILED", err.Error())
return
}
writeOK(w, http.StatusOK, "Pengaturan komunikasi berhasil dimuat.", toMaskedDTO(rec))
}

func (h *Handler) SaveSettings(w http.ResponseWriter, r *http.Request) {
ctx := r.Context()
tenantID, err := h.resolveTenant(ctx, r)
if err != nil {
writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "X-Tenant-ID tidak valid.")
return
}
actorID, role, platform := actorFromReq(r)
if role != "SUPER_ADMIN" && role != "ADMIN_GA" {
writeErr(w, http.StatusForbidden, "FORBIDDEN", "Hanya SUPER_ADMIN atau ADMIN_GA yang dapat menyimpan pengaturan komunikasi.")
return
}

var req SettingsDTO
if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
writeErr(w, http.StatusBadRequest, "INVALID_JSON", "Format JSON pengaturan komunikasi tidak valid.")
return
}

existing, _ := h.loadSettings(ctx, tenantID)

smtpPass := existing.SMTPPass
if !isMaskedPlaceholder(req.SMTPPass) {
smtpPass = strings.TrimSpace(req.SMTPPass)
}
waToken := existing.WaAPIToken
if !isMaskedPlaceholder(req.WaAPIToken) {
waToken = strings.TrimSpace(req.WaAPIToken)
}
tgToken := existing.TelegramBotToken
if !isMaskedPlaceholder(req.TelegramBotToken) {
tgToken = strings.TrimSpace(req.TelegramBotToken)
}

smtpEnc, err := encryptSecret(h.encKey, smtpPass)
if err != nil {
writeErr(w, http.StatusInternalServerError, "ENC_FAILED", err.Error())
return
}
waEnc, err := encryptSecret(h.encKey, waToken)
if err != nil {
writeErr(w, http.StatusInternalServerError, "ENC_FAILED", err.Error())
return
}
tgEnc, err := encryptSecret(h.encKey, tgToken)
if err != nil {
writeErr(w, http.StatusInternalServerError, "ENC_FAILED", err.Error())
return
}

if req.SMTPPort <= 0 {
req.SMTPPort = 587
}
waMode := strings.ToLower(strings.TrimSpace(req.WaSendMode))
if waMode != "gateway" {
waMode = "wa_me"
}
waAuth := strings.ToLower(strings.TrimSpace(req.WaAuthMode))
switch waAuth {
case "crm_engine", "wablast", "waha", "evolution", "raw", "bearer", "x-api-key", "body":
default:
waAuth = "wablast"
}
waSess := strings.TrimSpace(req.WaSessionName)
if waSess == "" {
waSess = "default"
}
portalURL := strings.TrimRight(strings.TrimSpace(req.PortalBaseURL), "/")
if portalURL == "" {
portalURL = "http://localhost:3000"
}

err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
_, err := tx.Exec(ctx, `
INSERT INTO sys_communication_settings (
tenant_id, smtp_host, smtp_port, smtp_user, smtp_pass_enc, sender_name, is_ssl,
wa_send_mode, wa_fallback_to_wame, wa_api_url, wa_auth_mode,
wa_api_token_enc, wa_session_name, wa_default_number, wa_bot_enabled,
portal_base_url, telegram_bot_token_enc, telegram_chat_id, telegram_alerts_enabled,
support_whatsapp_enabled, support_whatsapp_ga_number,
support_whatsapp_security_number, support_whatsapp_helpdesk_number,
updated_by, updated_at
) VALUES (
$1,$2,$3,$4,$5,$6,$7,
$8,$9,$10,$11,
$12,$13,$14,$15,
$16,$17,$18,$19,
$20,$21,$22,$23,
$24,NOW()
)
ON CONFLICT (tenant_id) DO UPDATE SET
smtp_host = EXCLUDED.smtp_host,
smtp_port = EXCLUDED.smtp_port,
smtp_user = EXCLUDED.smtp_user,
smtp_pass_enc = EXCLUDED.smtp_pass_enc,
sender_name = EXCLUDED.sender_name,
is_ssl = EXCLUDED.is_ssl,
wa_send_mode = EXCLUDED.wa_send_mode,
wa_fallback_to_wame = EXCLUDED.wa_fallback_to_wame,
wa_api_url = EXCLUDED.wa_api_url,
wa_auth_mode = EXCLUDED.wa_auth_mode,
wa_api_token_enc = EXCLUDED.wa_api_token_enc,
wa_session_name = EXCLUDED.wa_session_name,
wa_default_number = EXCLUDED.wa_default_number,
wa_bot_enabled = EXCLUDED.wa_bot_enabled,
portal_base_url = EXCLUDED.portal_base_url,
telegram_bot_token_enc = EXCLUDED.telegram_bot_token_enc,
telegram_chat_id = EXCLUDED.telegram_chat_id,
telegram_alerts_enabled = EXCLUDED.telegram_alerts_enabled,
support_whatsapp_enabled = EXCLUDED.support_whatsapp_enabled,
support_whatsapp_ga_number = EXCLUDED.support_whatsapp_ga_number,
support_whatsapp_security_number = EXCLUDED.support_whatsapp_security_number,
support_whatsapp_helpdesk_number = EXCLUDED.support_whatsapp_helpdesk_number,
updated_by = EXCLUDED.updated_by,
updated_at = NOW()
`,
tenantID, strings.TrimSpace(req.SMTPHost), req.SMTPPort, strings.TrimSpace(req.SMTPUser), smtpEnc, strings.TrimSpace(req.SenderName), req.IsSSL,
waMode, req.WaFallbackToWaMe, strings.TrimSpace(req.WaAPIURL), waAuth,
waEnc, waSess, strings.TrimSpace(req.WaDefaultNumber), req.WaBotEnabled,
portalURL, tgEnc, strings.TrimSpace(req.TelegramChatID), req.TelegramAlertsEnabled,
req.SupportWhatsAppEnabled, strings.TrimSpace(req.SupportWhatsAppGANumber),
strings.TrimSpace(req.SupportWhatsAppSecurityNumber), strings.TrimSpace(req.SupportWhatsAppHelpdeskNumber),
actorID,
)
if err != nil {
return err
}

redacted, _ := json.Marshal(map[string]any{
"smtp_host":       req.SMTPHost,
"smtp_pass":       "[REDACTED]",
"wa_send_mode":    waMode,
"wa_api_url":      req.WaAPIURL,
"wa_auth_mode":    waAuth,
"wa_session_name": waSess,
"wa_api_token":    "[REDACTED]",
"wa_bot_enabled":  req.WaBotEnabled,
"telegram_token":  "[REDACTED]",
"telegram_chat":   req.TelegramChatID,
})
_, _ = tx.Exec(ctx, `
INSERT INTO aud_audit_logs (
tenant_id, actor_type, actor_id, actor_role,
module, action, entity_type, entity_id,
after_data, reason, platform
) VALUES ($1,'USER',$2,$3,'SYSTEM','COMM_SETTINGS_UPDATED','sys_communication_settings',$4,$5::jsonb,'Pembaruan konfigurasi Email/WABlast/Evolution/WAHA/Telegram',$6)
`, tenantID, actorID, role, tenantID.String(), string(redacted), platform)
return nil
})
if err != nil {
writeErr(w, http.StatusInternalServerError, "SAVE_SETTINGS_FAILED", err.Error())
return
}

updated, _ := h.loadSettings(ctx, tenantID)
writeOK(w, http.StatusOK, "Pengaturan Komunikasi berhasil disimpan.", toMaskedDTO(updated))
}

func (h *Handler) TestEmail(w http.ResponseWriter, r *http.Request) {
ctx := r.Context()
tenantID, err := h.resolveTenant(ctx, r)
if err != nil {
writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
return
}
var req TestEmailRequest
if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
writeErr(w, http.StatusBadRequest, "INVALID_JSON", "Payload tes email tidak valid.")
return
}
saved, _ := h.loadSettings(ctx, tenantID)
cfg := saved
if strings.TrimSpace(req.SMTPHost) != "" {
cfg.SMTPHost = strings.TrimSpace(req.SMTPHost)
}
if req.SMTPPort > 0 {
cfg.SMTPPort = req.SMTPPort
}
if strings.TrimSpace(req.SMTPUser) != "" {
cfg.SMTPUser = strings.TrimSpace(req.SMTPUser)
}
if !isMaskedPlaceholder(req.SMTPPass) {
cfg.SMTPPass = strings.TrimSpace(req.SMTPPass)
}
if strings.TrimSpace(req.SenderName) != "" {
cfg.SenderName = strings.TrimSpace(req.SenderName)
}
if req.IsSSL != nil {
cfg.IsSSL = *req.IsSSL
}
to := strings.TrimSpace(req.ToEmail)
if to == "" {
to = cfg.SMTPUser
}

subject := "Tes Koneksi Email SMTP — Pool Station"
body := fmt.Sprintf("Halo,\n\nEmail tes otomatis dari Pool Station (%s). Integrasi SMTP aktif.", time.Now().Format("02/01/2006 15:04 WIB"))
if err := SendEmailSMTP(cfg, to, subject, body); err != nil {
h.recordDelivery(ctx, tenantID, "EMAIL", "OUTBOUND", "TEST_EMAIL", to, subject, "FAILED", 0, "", err.Error())
writeErr(w, http.StatusBadGateway, "SMTP_TEST_FAILED", err.Error())
return
}
h.recordDelivery(ctx, tenantID, "EMAIL", "OUTBOUND", "TEST_EMAIL", to, subject, "SENT", 250, "SMTP OK", "")
writeOK(w, http.StatusOK, fmt.Sprintf("Email tes berhasil dikirim ke %s.", to), map[string]any{"to": to})
}

func (h *Handler) TestWhatsApp(w http.ResponseWriter, r *http.Request) {
ctx := r.Context()
tenantID, err := h.resolveTenant(ctx, r)
if err != nil {
writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
return
}
var req TestWhatsAppRequest
if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
writeErr(w, http.StatusBadRequest, "INVALID_JSON", "Payload tes WA tidak valid.")
return
}
saved, _ := h.loadSettings(ctx, tenantID)
cfg := saved
if strings.TrimSpace(req.WaAPIURL) != "" {
cfg.WaAPIURL = strings.TrimSpace(req.WaAPIURL)
}
if strings.TrimSpace(req.WaAuthMode) != "" {
cfg.WaAuthMode = strings.TrimSpace(req.WaAuthMode)
}
if !isMaskedPlaceholder(req.WaAPIToken) {
cfg.WaAPIToken = strings.TrimSpace(req.WaAPIToken)
}
if strings.TrimSpace(req.WaSessionName) != "" {
cfg.WaSessionName = strings.TrimSpace(req.WaSessionName)
}
if strings.TrimSpace(req.WaDefaultNumber) != "" {
cfg.WaDefaultNumber = strings.TrimSpace(req.WaDefaultNumber)
}
target := strings.TrimSpace(req.ToPhone)
if target == "" {
target = cfg.WaDefaultNumber
}
msg := strings.TrimSpace(req.Message)
if msg == "" {
msg = fmt.Sprintf("Tes koneksi WhatsApp Gateway Pool Station (%s). Integrasi WABlast / Evolution / WAHA aktif.", time.Now().Format("02/01/2006 15:04 WIB"))
}

statusCode, body, err := SendWhatsAppMessage(ctx, cfg, target, msg)
if err != nil {
h.recordDelivery(ctx, tenantID, "WHATSAPP", "OUTBOUND", "TEST_WHATSAPP", NormalizeWADigits(target), msg, "FAILED", statusCode, body, err.Error())
writeErr(w, http.StatusBadGateway, "WA_GATEWAY_ERROR", err.Error())
return
}
h.recordDelivery(ctx, tenantID, "WHATSAPP", "OUTBOUND", "TEST_WHATSAPP", NormalizeWADigits(target), msg, "SENT", statusCode, body, "")
writeOK(w, http.StatusOK, fmt.Sprintf("Tes WA berhasil dikirim ke %s (HTTP %d).", NormalizeWADigits(target), statusCode), map[string]any{
"to":               NormalizeWADigits(target),
"http_status":      statusCode,
"gateway_response": body,
})
}

func (h *Handler) TestTelegram(w http.ResponseWriter, r *http.Request) {
ctx := r.Context()
tenantID, err := h.resolveTenant(ctx, r)
if err != nil {
writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
return
}
var req TestTelegramRequest
if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
writeErr(w, http.StatusBadRequest, "INVALID_JSON", "Payload tes Telegram tidak valid.")
return
}
saved, _ := h.loadSettings(ctx, tenantID)
cfg := saved
if !isMaskedPlaceholder(req.TelegramBotToken) {
cfg.TelegramBotToken = strings.TrimSpace(req.TelegramBotToken)
}
if strings.TrimSpace(req.TelegramChatID) != "" {
cfg.TelegramChatID = strings.TrimSpace(req.TelegramChatID)
}
msg := strings.TrimSpace(req.Message)
if msg == "" {
msg = fmt.Sprintf("[Pool Station] Tes Telegram Bot berhasil (%s). Siap menerima alert Watchdog GPS 10 menit & Kunci 30 menit.", time.Now().Format("02/01/2006 15:04 WIB"))
}

statusCode, body, err := SendTelegramMessage(ctx, cfg, cfg.TelegramChatID, msg)
if err != nil {
h.recordDelivery(ctx, tenantID, "TELEGRAM", "OUTBOUND", "TEST_TELEGRAM", cfg.TelegramChatID, msg, "FAILED", statusCode, body, err.Error())
writeErr(w, http.StatusBadGateway, "TELEGRAM_ERROR", err.Error())
return
}
h.recordDelivery(ctx, tenantID, "TELEGRAM", "OUTBOUND", "TEST_TELEGRAM", cfg.TelegramChatID, msg, "SENT", statusCode, body, "")
writeOK(w, http.StatusOK, "Tes Telegram Bot berhasil dikirim.", map[string]any{
"chat_id":     cfg.TelegramChatID,
"http_status": statusCode,
})
}

func (h *Handler) ListDeliveryLogs(w http.ResponseWriter, r *http.Request) {
ctx := r.Context()
tenantID, err := h.resolveTenant(ctx, r)
if err != nil {
writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
return
}
logs := make([]DeliveryLogDTO, 0)
err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
rows, err := tx.Query(ctx, `
SELECT id, channel, direction, event_name, recipient,
       COALESCE(message_preview, ''), status, http_status,
       COALESCE(provider_response, ''), COALESCE(error_message, ''), created_at
FROM sys_comm_delivery_logs
WHERE tenant_id = $1
ORDER BY created_at DESC
LIMIT 30
`, tenantID)
if err != nil {
return err
}
defer rows.Close()
for rows.Next() {
var d DeliveryLogDTO
if err := rows.Scan(
&d.ID, &d.Channel, &d.Direction, &d.EventName, &d.Recipient,
&d.MessagePreview, &d.Status, &d.HTTPStatus,
&d.ProviderResponse, &d.ErrorMessage, &d.CreatedAt,
); err != nil {
return err
}
logs = append(logs, d)
}
return nil
})
if err != nil {
writeErr(w, http.StatusInternalServerError, "LIST_LOGS_FAILED", err.Error())
return
}
writeOK(w, http.StatusOK, "Riwayat log komunikasi dimuat.", logs)
}

// ============================================================================
// UNIFIED INBOUND WEBHOOK (WABlast Webhook Forward + Evolution + WAHA)
// ============================================================================

type unifiedInboundEvent struct {
Event     string `json:"event"`
Session   string `json:"session"`
Instance  string `json:"instance"`
NumberKey string `json:"number_key"`
// Flat WABlast Webhook Forward fields
Sender  string `json:"sender"`
From    string `json:"from"`
Phone   string `json:"phone"`
Message string `json:"message"`
Text    string `json:"text"`
Body    string `json:"body"`
FromMe  bool   `json:"fromMe"`
// WAHA nested payload
Payload struct {
From   string `json:"from"`
Body   string `json:"body"`
FromMe bool   `json:"fromMe"`
} `json:"payload"`
// Evolution API v2 nested data
Data struct {
Key struct {
RemoteJid string `json:"remoteJid"`
FromMe    bool   `json:"fromMe"`
} `json:"key"`
Message struct {
Conversation        string `json:"conversation"`
ExtendedTextMessage struct {
Text string `json:"text"`
} `json:"extendedTextMessage"`
} `json:"message"`
} `json:"data"`
}

func (h *Handler) HandleInboundWebhook(w http.ResponseWriter, r *http.Request) {
ctx := r.Context()
var ev unifiedInboundEvent
if err := json.NewDecoder(r.Body).Decode(&ev); err != nil {
writeErr(w, http.StatusBadRequest, "INVALID_JSON", "Payload webhook tidak valid.")
return
}

fromJid := strings.TrimSpace(ev.Payload.From)
bodyTxt := strings.TrimSpace(ev.Payload.Body)
fromMe := ev.Payload.FromMe
sessionKey := strings.TrimSpace(ev.NumberKey)
if sessionKey == "" {
sessionKey = strings.TrimSpace(ev.Session)
}

// Format Evolution API v2
if fromJid == "" && strings.TrimSpace(ev.Data.Key.RemoteJid) != "" {
fromJid = strings.TrimSpace(ev.Data.Key.RemoteJid)
fromMe = ev.Data.Key.FromMe
if sessionKey == "" {
sessionKey = strings.TrimSpace(ev.Instance)
}
bodyTxt = strings.TrimSpace(ev.Data.Message.Conversation)
if bodyTxt == "" {
bodyTxt = strings.TrimSpace(ev.Data.Message.ExtendedTextMessage.Text)
}
}

// Format flat WABlast Webhook Forward
if fromJid == "" {
for _, cand := range []string{ev.Sender, ev.From, ev.Phone} {
if strings.TrimSpace(cand) != "" {
fromJid = strings.TrimSpace(cand)
break
}
}
fromMe = ev.FromMe
for _, cand := range []string{ev.Message, ev.Text, ev.Body} {
if strings.TrimSpace(cand) != "" {
bodyTxt = strings.TrimSpace(cand)
break
}
}
}

if fromMe || strings.Contains(fromJid, "@g.us") || bodyTxt == "" {
writeOK(w, http.StatusOK, "Diabaikan (fromMe / grup / kosong).", map[string]any{"ignored": true})
return
}

lower := strings.ToLower(bodyTxt)
isBookingIntent := strings.Contains(lower, "pinjam") ||
strings.Contains(lower, "booking") ||
strings.Contains(lower, "mobil") ||
strings.Contains(lower, "kendaraan") ||
strings.Contains(lower, "pool") ||
strings.Contains(lower, "status")

if !isBookingIntent {
writeOK(w, http.StatusOK, "Bukan perintah Pool Station.", map[string]any{"ignored": true})
return
}

tenantID, err := h.resolveTenant(ctx, r)
if err != nil {
writeErr(w, http.StatusNotFound, "TENANT_NOT_FOUND", "Tenant aktif tidak ditemukan.")
return
}
cfg, err := h.loadSettings(ctx, tenantID)
if err != nil || !cfg.WaBotEnabled {
writeOK(w, http.StatusOK, "WA Bot sedang nonaktif.", map[string]any{"bot_enabled": false})
return
}
if !verifyInboundWebhookAuth(r, cfg) {
writeErr(w, http.StatusUnauthorized, "WEBHOOK_UNAUTHORIZED", "Kredensial webhook tidak valid.")
return
}

senderRaw := strings.Split(fromJid, "@")[0]
sender62 := NormalizeWADigits(senderRaw)
sender0 := sender62
if strings.HasPrefix(sender0, "62") {
sender0 = "0" + sender0[2:]
}

h.recordDelivery(ctx, tenantID, "WA_INBOUND", "INBOUND", "WA_BOT_INBOUND", sender62, bodyTxt, "RECEIVED", 200, ev.Event, "")

var empID uuid.UUID
var empName, empDept string
var latestCode, latestStatus, latestPlate sql.NullString

err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
err := tx.QueryRow(ctx, `
SELECT id, full_name, COALESCE(department, '-')
FROM emp_user
WHERE tenant_id = $1
  AND status = 'ACTIVE'
  AND (
      regexp_replace(COALESCE(phone, ''), '[^0-9]', '', 'g') = $2
      OR regexp_replace(COALESCE(phone, ''), '[^0-9]', '', 'g') = $3
  )
LIMIT 1
`, tenantID, sender0, sender62).Scan(&empID, &empName, &empDept)
if err != nil {
return err
}
_ = tx.QueryRow(ctx, `
SELECT b.booking_code, b.status::text, v.plate_number
FROM bkg_bookings b
JOIN flt_vehicles v ON v.id = b.vehicle_id
WHERE b.tenant_id = $1 AND b.requester_id = $2
  AND b.status IN ('PENDING_APPROVAL', 'APPROVED', 'CHECKED_OUT')
ORDER BY b.created_at DESC
LIMIT 1
`, tenantID, empID).Scan(&latestCode, &latestStatus, &latestPlate)
return nil
})

portal := strings.TrimRight(strings.TrimSpace(cfg.PortalBaseURL), "/")
if portal == "" {
portal = "http://localhost:3000"
}

var reply string
if err != nil {
reply = fmt.Sprintf("Halo, nomor WA Anda (%s) belum terdaftar sebagai karyawan aktif di HRIS Pool Station.\nSilakan hubungi Admin GA atau buka portal: %s/book", sender0, portal)
} else if strings.Contains(lower, "status") && latestCode.Valid {
reply = fmt.Sprintf(
"Halo %s (%s).\nPeminjaman aktif terakhir Anda:\n• Kode: %s\n• Unit: %s\n• Status: %s\n\nBuka detail, Cek Kondisi & QR Gate Pass:\n%s/book?tab=status&code=%s",
empName, empDept, latestCode.String, latestPlate.String, latestStatus.String, portal, latestCode.String,
)
} else {
reply = fmt.Sprintf(
"Halo %s (%s). Untuk mengajukan peminjaman kendaraan Pool Station (tanpa wajib install aplikasi), silakan buka tautan resmi berikut:\n%s/book\n\nKetik *status* untuk mengecek progres booking & QR Gate Pass Anda.",
empName, empDept, portal,
)
}

if strings.ToLower(cfg.WaSendMode) == "gateway" {
if sessionKey != "" && cfg.WaSessionName == "" {
cfg.WaSessionName = sessionKey
}
go func(c SettingsRecord, phone, msg string) {
bgCtx, cancel := context.WithTimeout(context.Background(), 15*time.Second)
defer cancel()
h.dispatchWAIfEnabled(bgCtx, tenantID, c, "WA_BOT_AUTOREPLY", phone, msg)
}(cfg, sender62, reply)
}

writeOK(w, http.StatusOK, "Webhook masuk diproses.", map[string]any{
"matched_employee": empName,
"reply_preview":    reply,
})
}
// HandleCRMWaiverConfirm menerima callback dari WhatsApp Flow / Bot GA CRMChatEngineBroadcast
// ketika karyawan menyetujui pernyataan tanggung jawab peminjaman kendaraan di WhatsApp.
func (h *Handler) HandleCRMWaiverConfirm(w http.ResponseWriter, r *http.Request) {
ctx := r.Context()
tenantID, err := h.resolveTenant(ctx, r)
if err != nil {
writeErr(w, http.StatusNotFound, "TENANT_NOT_FOUND", "Tenant tidak ditemukan.")
return
}
if cfg, cfgErr := h.loadSettings(ctx, tenantID); cfgErr == nil && !verifyInboundWebhookAuth(r, cfg) {
writeErr(w, http.StatusUnauthorized, "WEBHOOK_UNAUTHORIZED", "Kredensial webhook konfirmasi waiver tidak valid.")
return
}

var req struct {
Phone       string `json:"phone"`
BookingCode string `json:"booking_code"`
Agreed      bool   `json:"agreed"`
Statement   string `json:"statement"`
FlowName    string `json:"flow_name"`
}
if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
writeErr(w, http.StatusBadRequest, "INVALID_JSON", "Payload konfirmasi pernyataan tidak valid.")
return
}
if !req.Agreed {
writeOK(w, http.StatusOK, "Karyawan belum menyetujui pernyataan; tidak ada perubahan.", map[string]any{"accepted": false})
return
}

phone62 := NormalizeWADigits(req.Phone)
phone0 := phone62
if strings.HasPrefix(phone0, "62") {
phone0 = "0" + phone0[2:]
}

var updatedID uuid.UUID
var updatedCode string
err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
if strings.TrimSpace(req.BookingCode) != "" {
err := tx.QueryRow(ctx, `
UPDATE bkg_bookings
SET waiver_accepted_at = NOW(), updated_at = NOW()
WHERE tenant_id = $1 AND UPPER(booking_code) = UPPER($2)
RETURNING id, booking_code
`, tenantID, strings.TrimSpace(req.BookingCode)).Scan(&updatedID, &updatedCode)
if err != nil {
return err
}
} else {
err := tx.QueryRow(ctx, `
UPDATE bkg_bookings b
SET waiver_accepted_at = NOW(), updated_at = NOW()
FROM emp_user u
WHERE b.tenant_id = $1
  AND u.id = b.requester_id
  AND b.status IN ('PENDING_APPROVAL', 'APPROVED')
  AND (
      regexp_replace(COALESCE(u.phone, ''), '[^0-9]', '', 'g') = $2
      OR regexp_replace(COALESCE(u.phone, ''), '[^0-9]', '', 'g') = $3
  )
  AND b.id = (
      SELECT b2.id FROM bkg_bookings b2
      WHERE b2.tenant_id = $1 AND b2.requester_id = u.id
        AND b2.status IN ('PENDING_APPROVAL', 'APPROVED')
      ORDER BY b2.created_at DESC LIMIT 1
  )
RETURNING b.id, b.booking_code
`, tenantID, phone0, phone62).Scan(&updatedID, &updatedCode)
if err != nil {
return err
}
}

afterJSON, _ := json.Marshal(map[string]any{
"booking_code": updatedCode,
"phone":        phone62,
"flow_name":    req.FlowName,
"statement":    req.Statement,
})
_, _ = tx.Exec(ctx, `
INSERT INTO aud_audit_logs (
tenant_id, actor_type, actor_role, module, action,
entity_type, entity_id, after_data, reason, platform
) VALUES ($1, 'SYSTEM', 'CRM_BOT_GA', 'BOOKING', 'WAIVER_CONFIRMED_VIA_CRM_BOT',
          'bkg_bookings', $2, $3::jsonb, 'Konfirmasi pernyataan tanggung jawab via Bot GA CRMChatEngineBroadcast', 'API')
`, tenantID, updatedID.String(), string(afterJSON))
return nil
})
if err != nil {
writeErr(w, http.StatusNotFound, "BOOKING_NOT_FOUND", "Booking aktif untuk nomor/kode tersebut tidak ditemukan.")
return
}

h.recordDelivery(ctx, tenantID, "WA_INBOUND", "INBOUND", "CRM_WAIVER_CONFIRMED", phone62, "Waiver disetujui untuk "+updatedCode, "RECEIVED", 200, req.FlowName, "")
writeOK(w, http.StatusOK, "Pernyataan tanggung jawab tercatat sah pada booking "+updatedCode+".", map[string]any{
"booking_id":   updatedID,
"booking_code": updatedCode,
"accepted":     true,
})
}
