package comm

import (
"bytes"
"context"
"crypto/tls"
"encoding/base64"
"encoding/json"
"fmt"
"io"
"log"
"mime/multipart"
"net"
"net/http"
"net/smtp"
"net/textproto"
"net/url"
"path/filepath"
"strings"
"time"

"github.com/google/uuid"
"github.com/jackc/pgx/v5"
)

func NormalizeWADigits(raw string) string {
	var b strings.Builder
for _, r := range raw {
if r >= '0' && r <= '9' {
b.WriteRune(r)
}
}
digits := b.String()
if digits == "" {
return ""
}
if strings.HasPrefix(digits, "0") {
return "62" + digits[1:]
}
if strings.HasPrefix(digits, "8") {
return "62" + digits
}
return digits
}

// isWABlastGateway mengadopsi auto-detector SYSPro POS untuk gateway WABlast (wb_ + nk_ + /wablast)
func isWABlastGateway(apiURL, token, sessionName string) bool {
lowerURL := strings.ToLower(strings.TrimSpace(apiURL))
lowerToken := strings.ToLower(strings.TrimSpace(token))
lowerSession := strings.ToLower(strings.TrimSpace(sessionName))
return strings.Contains(lowerURL, "/wablast") ||
strings.Contains(lowerURL, "/api/v1/send_message") ||
strings.HasPrefix(lowerToken, "wb_") ||
strings.HasPrefix(lowerSession, "nk_")
}

func resolveWABlastEndpoint(rawURL string) string {
base := strings.TrimRight(strings.TrimSpace(rawURL), "/")
lower := strings.ToLower(base)
if strings.HasSuffix(lower, "/api/v1/send_message") {
return base
}
if parsed, err := url.Parse(base); err == nil && parsed.Host != "" {
p := strings.TrimRight(parsed.Path, "/")
parts := strings.Split(p, "/")
count := len(parts)
if count >= 3 &&
strings.EqualFold(parts[count-3], "message") &&
(strings.EqualFold(parts[count-2], "sendText") ||
strings.EqualFold(parts[count-2], "sendMedia")) {
p = strings.Join(parts[:count-3], "/")
} else if count >= 2 &&
strings.EqualFold(parts[count-2], "api") &&
(strings.EqualFold(parts[count-1], "sendText") ||
strings.EqualFold(parts[count-1], "sendFile")) {
p = strings.Join(parts[:count-2], "/")
}
parsed.Path = strings.TrimRight(p, "/") + "/api/v1/send_message"
parsed.RawPath = ""
parsed.RawQuery = ""
parsed.Fragment = ""
return parsed.String()
}
return base + "/api/v1/send_message"
}

func resolveEvolutionEndpoint(rawURL, instance string, hasAttachment bool) string {
base := strings.TrimRight(strings.TrimSpace(rawURL), "/")
inst := strings.TrimSpace(instance)
if inst == "" {
inst = "default"
}
ep := "sendText"
if hasAttachment {
ep = "sendMedia"
}
if parsed, err := url.Parse(base); err == nil && parsed.Host != "" {
p := strings.TrimRight(parsed.Path, "/")
parts := strings.Split(p, "/")
count := len(parts)
if count >= 3 && strings.EqualFold(parts[count-3], "message") {
p = strings.Join(parts[:count-3], "/")
} else if count >= 2 && strings.EqualFold(parts[count-2], "api") &&
(strings.EqualFold(parts[count-1], "sendText") || strings.EqualFold(parts[count-1], "sendFile")) {
p = strings.Join(parts[:count-2], "/")
} else if count >= 3 && strings.EqualFold(parts[count-3], "api") && strings.EqualFold(parts[count-1], "send_message") {
p = strings.Join(parts[:count-3], "/")
}
parsed.Path = strings.TrimRight(p, "/") + "/message/" + ep + "/" + inst
parsed.RawPath = ""
parsed.RawQuery = ""
parsed.Fragment = ""
return parsed.String()
}
return fmt.Sprintf("%s/message/%s/%s", base, ep, url.PathEscape(inst))
}

func resolveWAHAEndpoint(rawURL string, hasAttachment bool) string {
base := strings.TrimRight(strings.TrimSpace(rawURL), "/")
lower := strings.ToLower(base)
for _, suffix := range []string{"/api/sendtext", "/api/sendfile", "/api/v1/send_message"} {
if strings.HasSuffix(lower, suffix) {
base = base[:len(base)-len(suffix)]
break
}
}
if hasAttachment {
return base + "/api/sendFile"
}
return base + "/api/sendText"
}

func buildWABlastMultipart(numberKey, recipient, message, fileName string, rawPDF []byte) ([]byte, string, error) {
var buf bytes.Buffer
mw := multipart.NewWriter(&buf)

for k, v := range map[string]string{
"number_key": numberKey,
"recipient":  recipient,
"message":    message,
"file_name":  fileName,
"priority":   "1",
} {
if err := mw.WriteField(k, v); err != nil {
return nil, "", err
}
}

safeName := strings.NewReplacer(`"`, "", "\r", "", "\n", "").Replace(filepath.Base(fileName))
if safeName == "" || safeName == "." {
safeName = "Surat-Jalan-PoolStation.pdf"
}
hdr := make(textproto.MIMEHeader)
hdr.Set("Content-Disposition", fmt.Sprintf(`form-data; name="file"; filename="%s"`, safeName))
hdr.Set("Content-Type", "application/pdf")

part, err := mw.CreatePart(hdr)
if err != nil {
return nil, "", err
}
if _, err := part.Write(rawPDF); err != nil {
return nil, "", err
}
if err := mw.Close(); err != nil {
return nil, "", err
}
return buf.Bytes(), mw.FormDataContentType(), nil
}

func SendWhatsAppMessage(ctx context.Context, cfg SettingsRecord, toPhone, message string) (int, string, error) {
return SendWhatsAppDocument(ctx, cfg, toPhone, message, "", nil)
}

// SendWhatsAppDocument mengirim pesan teks atau lampiran PDF melalui WABlast, Evolution API v2, WAHA, atau REST generik.
func SendWhatsAppDocument(ctx context.Context, cfg SettingsRecord, toPhone, message, pdfFileName string, pdfBytes []byte) (int, string, error) {
apiURL := strings.TrimSpace(cfg.WaAPIURL)
if apiURL == "" || (!strings.HasPrefix(strings.ToLower(apiURL), "http://") && !strings.HasPrefix(strings.ToLower(apiURL), "https://")) {
return 0, "", fmt.Errorf("WA_API_URL tidak valid (wajib diawali http:// atau https://)")
}
digits := NormalizeWADigits(toPhone)
if digits == "" {
return 0, "", fmt.Errorf("nomor WhatsApp tujuan kosong atau tidak valid")
}

authMode := strings.ToLower(strings.TrimSpace(cfg.WaAuthMode))
if authMode == "" {
authMode = "wablast"
}
token := strings.TrimSpace(cfg.WaAPIToken)
session := strings.TrimSpace(cfg.WaSessionName)
if session == "" {
session = "default"
}

effectiveMode := authMode
if (effectiveMode == "evolution" || effectiveMode == "waha") && isWABlastGateway(apiURL, token, session) {
effectiveMode = "wablast"
}

hasPDF := len(pdfBytes) > 0
if pdfFileName == "" {
pdfFileName = "Dokumen-PoolStation.pdf"
}

targetURL := apiURL
contentType := "application/json"
var reqBodyBytes []byte
var bodyMap map[string]any

switch effectiveMode {
case "wablast":
if token == "" {
return 0, "", fmt.Errorf("API Key WABlast (wb_...) wajib diisi")
}
if strings.TrimSpace(cfg.WaSessionName) == "" {
return 0, "", fmt.Errorf("Number Key (nk_...) atau nama sesi WABlast wajib diisi")
}
targetURL = resolveWABlastEndpoint(apiURL)
if hasPDF {
mpBytes, mpCT, err := buildWABlastMultipart(session, digits, message, pdfFileName, pdfBytes)
if err != nil {
return 0, "", fmt.Errorf("gagal menyusun multipart PDF WABlast: %w", err)
}
reqBodyBytes = mpBytes
contentType = mpCT
} else {
bodyMap = map[string]any{
"number_key": session,
"recipient":  digits,
"message":    message,
"priority":   1,
}
}

case "evolution":
if token == "" {
return 0, "", fmt.Errorf("Evolution API Key wajib diisi")
}
targetURL = resolveEvolutionEndpoint(apiURL, session, hasPDF)
if hasPDF {
bodyMap = map[string]any{
"number":    digits,
"mediatype": "document",
"mimetype":  "application/pdf",
"fileName":  pdfFileName,
"media":     base64.StdEncoding.EncodeToString(pdfBytes),
"caption":   message,
}
} else {
bodyMap = map[string]any{
"number": digits,
"text":   message,
}
}

case "waha":
targetURL = resolveWAHAEndpoint(apiURL, hasPDF)
chatID := digits + "@c.us"
if hasPDF {
bodyMap = map[string]any{
"session": session,
"chatId":  chatID,
"file": map[string]any{
"mimetype": "application/pdf",
"filename": pdfFileName,
"data":     base64.StdEncoding.EncodeToString(pdfBytes),
},
"caption": message,
}
} else {
bodyMap = map[string]any{
"session": session,
"chatId":  chatID,
"text":    message,
}
}

default:
if token == "" {
return 0, "", fmt.Errorf("WA API Token belum diisi")
}
bodyMap = map[string]any{
"phone":   digits,
"target":  digits,
"number":  digits,
"message": message,
}
if sender := NormalizeWADigits(cfg.WaDefaultNumber); sender != "" {
bodyMap["sender"] = sender
}
if effectiveMode == "body" {
bodyMap["api_key"] = token
bodyMap["token"] = token
}
}

if len(reqBodyBytes) == 0 {
var err error
reqBodyBytes, err = json.Marshal(bodyMap)
if err != nil {
return 0, "", err
}
}

reqCtx, cancel := context.WithTimeout(ctx, 20*time.Second)
defer cancel()

req, err := http.NewRequestWithContext(reqCtx, http.MethodPost, targetURL, bytes.NewReader(reqBodyBytes))
if err != nil {
return 0, "", err
}
req.Header.Set("Content-Type", contentType)
req.Header.Set("Accept", "application/json")

switch effectiveMode {
case "wablast":
req.Header.Set("x-api-key", token)
case "evolution":
req.Header.Set("apikey", token)
case "waha":
if token != "" {
req.Header.Set("X-Api-Key", token)
}
case "x-api-key":
req.Header.Set("X-API-Key", token)
case "bearer":
if strings.HasPrefix(strings.ToLower(token), "bearer ") {
req.Header.Set("Authorization", token)
} else {
req.Header.Set("Authorization", "Bearer "+token)
}
case "body":
// sent in JSON body
default:
req.Header.Set("Authorization", token)
}

resp, err := (&http.Client{Timeout: 20 * time.Second}).Do(req)
if err != nil {
return 0, "", fmt.Errorf("gagal terhubung ke %s: %w", targetURL, err)
}
defer resp.Body.Close()

rawBody, _ := io.ReadAll(io.LimitReader(resp.Body, 4096))
respText := strings.TrimSpace(string(rawBody))
if len(respText) > 500 {
respText = respText[:500] + "..."
}

log.Printf("[WA GATEWAY] Mode=%s (effective=%s) URL=%s HTTP=%d", authMode, effectiveMode, targetURL, resp.StatusCode)

if resp.StatusCode < 200 || resp.StatusCode >= 300 {
respCT := strings.TrimSpace(resp.Header.Get("Content-Type"))
diag := fmt.Sprintf("WA Gateway (%s) merespons HTTP %d", targetURL, resp.StatusCode)
if srv := strings.TrimSpace(resp.Header.Get("Server")); srv != "" {
diag += fmt.Sprintf(" | Server: %s", srv)
}
if respCT != "" {
diag += fmt.Sprintf(" | Content-Type: %s", respCT)
}
if respText != "" {
diag += fmt.Sprintf(" | Response: %s", respText)
}
if resp.StatusCode == http.StatusNotFound && strings.Contains(strings.ToLower(respCT), "text/html") {
diag += " | Indikasi: endpoint tidak ditemukan di web server/reverse proxy; periksa Base URL & Protokol."
}
return resp.StatusCode, respText, fmt.Errorf("%s", diag)
}

var parsed map[string]any
if json.Unmarshal(rawBody, &parsed) == nil {
for _, k := range []string{"status", "ok", "success"} {
if b, isBool := parsed[k].(bool); isBool && !b {
msg := respText
for _, mk := range []string{"message", "reason", "error", "detail"} {
if s, ok := parsed[mk].(string); ok && strings.TrimSpace(s) != "" {
msg = s
break
}
}
return resp.StatusCode, respText, fmt.Errorf("WA Gateway menolak pengiriman: %s", msg)
}
}
}

return resp.StatusCode, respText, nil
}

func SendEmailSMTP(cfg SettingsRecord, toEmail, subject, body string) error {
host := strings.TrimSpace(cfg.SMTPHost)
if host == "" {
return fmt.Errorf("SMTP Host belum diisi")
}
port := cfg.SMTPPort
if port <= 0 {
port = 587
}
user := strings.TrimSpace(cfg.SMTPUser)
pass := strings.TrimSpace(cfg.SMTPPass)
to := strings.TrimSpace(toEmail)
if to == "" {
return fmt.Errorf("alamat email tujuan kosong")
}
senderName := strings.TrimSpace(cfg.SenderName)
if senderName == "" {
senderName = "Pool Station"
}
fromHeader := user
if fromHeader == "" {
fromHeader = "noreply@poolstation.local"
}

msg := strings.Join([]string{
fmt.Sprintf("From: %s <%s>", senderName, fromHeader),
fmt.Sprintf("To: %s", to),
fmt.Sprintf("Subject: %s", subject),
"MIME-Version: 1.0",
"Content-Type: text/plain; charset=UTF-8",
"",
body,
}, "\r\n")

addr := fmt.Sprintf("%s:%d", host, port)
tlsCfg := &tls.Config{ServerName: host, MinVersion: tls.VersionTLS12}

var client *smtp.Client
var err error
if cfg.IsSSL && port == 465 {
conn, dialErr := tls.DialWithDialer(&net.Dialer{Timeout: 10 * time.Second}, "tcp", addr, tlsCfg)
if dialErr != nil {
return dialErr
}
client, err = smtp.NewClient(conn, host)
if err != nil {
_ = conn.Close()
return err
}
} else {
conn, dialErr := net.DialTimeout("tcp", addr, 10*time.Second)
if dialErr != nil {
return dialErr
}
client, err = smtp.NewClient(conn, host)
if err != nil {
_ = conn.Close()
return err
}
if cfg.IsSSL {
if ok, _ := client.Extension("STARTTLS"); ok {
if err := client.StartTLS(tlsCfg); err != nil {
_ = client.Close()
return err
}
}
}
}
defer func() { _ = client.Close() }()

if user != "" && pass != "" {
if err := client.Auth(smtp.PlainAuth("", user, pass, host)); err != nil {
return fmt.Errorf("autentikasi SMTP gagal: %w", err)
}
}
if err := client.Mail(fromHeader); err != nil {
return err
}
if err := client.Rcpt(to); err != nil {
return err
}
wc, err := client.Data()
if err != nil {
return err
}
if _, err := wc.Write([]byte(msg)); err != nil {
_ = wc.Close()
return err
}
if err := wc.Close(); err != nil {
return err
}
return client.Quit()
}

func SendTelegramMessage(ctx context.Context, cfg SettingsRecord, chatID, text string) (int, string, error) {
token := strings.TrimSpace(cfg.TelegramBotToken)
if token == "" {
return 0, "", fmt.Errorf("TELEGRAM_BOT_TOKEN belum diisi")
}
target := strings.TrimSpace(chatID)
if target == "" {
target = strings.TrimSpace(cfg.TelegramChatID)
}
if target == "" {
return 0, "", fmt.Errorf("TELEGRAM_CHAT_ID belum diisi")
}

endpoint := fmt.Sprintf("https://api.telegram.org/bot%s/sendMessage", token)
payload, _ := json.Marshal(map[string]any{"chat_id": target, "text": text})
reqCtx, cancel := context.WithTimeout(ctx, 10*time.Second)
defer cancel()

req, err := http.NewRequestWithContext(reqCtx, http.MethodPost, endpoint, bytes.NewReader(payload))
if err != nil {
return 0, "", err
}
req.Header.Set("Content-Type", "application/json")

resp, err := (&http.Client{Timeout: 10 * time.Second}).Do(req)
if err != nil {
return 0, "", err
}
defer resp.Body.Close()

raw, _ := io.ReadAll(io.LimitReader(resp.Body, 2048))
respText := strings.TrimSpace(string(raw))
if resp.StatusCode < 200 || resp.StatusCode >= 300 {
return resp.StatusCode, respText, fmt.Errorf("Telegram merespons HTTP %d: %s", resp.StatusCode, respText)
}
return resp.StatusCode, respText, nil
}

func (h *Handler) recordDelivery(ctx context.Context, tenantID uuid.UUID, channel, direction, eventName, recipient, preview, status string, httpStatus int, providerResp, errMsg string) {
if len(preview) > 280 {
preview = preview[:280] + "..."
}
if len(providerResp) > 500 {
providerResp = providerResp[:500] + "..."
}
_ = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
_, err := tx.Exec(ctx, `
INSERT INTO sys_comm_delivery_logs (
tenant_id, channel, direction, event_name, recipient,
message_preview, status, http_status, provider_response, error_message
) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,NULLIF($9,''),NULLIF($10,''))
`, tenantID, channel, direction, eventName, recipient, preview, status, httpStatus, providerResp, errMsg)
return err
})
}

func (h *Handler) dispatchWAIfEnabled(ctx context.Context, tenantID uuid.UUID, cfg SettingsRecord, eventName, toPhone, message string) {
if strings.TrimSpace(toPhone) == "" {
return
}
if strings.ToLower(cfg.WaSendMode) != "gateway" {
h.recordDelivery(ctx, tenantID, "WHATSAPP", "OUTBOUND", eventName, NormalizeWADigits(toPhone), message, "FALLBACK_WAME", 0, "", "Mode disetel ke Click-to-Chat (wa.me)")
return
}
code, body, err := SendWhatsAppMessage(ctx, cfg, toPhone, message)
if err != nil {
h.recordDelivery(ctx, tenantID, "WHATSAPP", "OUTBOUND", eventName, NormalizeWADigits(toPhone), message, "FAILED", code, body, err.Error())
return
}
h.recordDelivery(ctx, tenantID, "WHATSAPP", "OUTBOUND", eventName, NormalizeWADigits(toPhone), message, "SENT", code, body, "")
}

func (h *Handler) dispatchTelegramAlertIfEnabled(ctx context.Context, tenantID uuid.UUID, cfg SettingsRecord, eventName, message string) {
if !cfg.TelegramAlertsEnabled || strings.TrimSpace(cfg.TelegramBotToken) == "" || strings.TrimSpace(cfg.TelegramChatID) == "" {
return
}
code, body, err := SendTelegramMessage(ctx, cfg, cfg.TelegramChatID, message)
if err != nil {
h.recordDelivery(ctx, tenantID, "TELEGRAM", "OUTBOUND", eventName, cfg.TelegramChatID, message, "FAILED", code, body, err.Error())
return
}
h.recordDelivery(ctx, tenantID, "TELEGRAM", "OUTBOUND", eventName, cfg.TelegramChatID, message, "SENT", code, body, "")
}

// ---- Implementasi sopflow.Notifier ----

func (h *Handler) NotifyBookingSubmitted(ctx context.Context, tenantID uuid.UUID, bookingCode, requesterName, requesterPhone, plateNumber, approvalTrack, trackingPath string) {
cfg, err := h.loadSettings(ctx, tenantID)
if err != nil {
return
}
base := strings.TrimRight(strings.TrimSpace(cfg.PortalBaseURL), "/")
if base == "" {
base = "http://localhost:3000"
}
trackLabel := "Jalur Cepat (1 Lapis GA)"
if approvalTrack == "TWO_STEP_SUPERVISOR_GA" {
trackLabel = "2 Lapis (Atasan Langsung -> GA)"
}
msgUser := fmt.Sprintf(
"Halo %s, pengajuan kendaraan %s berhasil diterima.\nUnit: %s\nJalur: %s\nPantau status & QR di:\n%s%s",
requesterName, bookingCode, plateNumber, trackLabel, base, trackingPath,
)
h.dispatchWAIfEnabled(ctx, tenantID, cfg, "BOOKING_SUBMITTED", requesterPhone, msgUser)
if cfg.SupportWhatsAppGANumber != "" {
msgGA := fmt.Sprintf("[Pool Station] Pengajuan baru %s oleh %s (%s) — %s.\nBuka /approvals untuk proses persetujuan.", bookingCode, requesterName, plateNumber, trackLabel)
h.dispatchWAIfEnabled(ctx, tenantID, cfg, "BOOKING_SUBMITTED_GA", cfg.SupportWhatsAppGANumber, msgGA)
}
}

func (h *Handler) NotifyGateCheckout(ctx context.Context, tenantID uuid.UUID, bookingCode, requesterName, requesterPhone, plateNumber, driverMode string, requiresGPS bool) {
cfg, err := h.loadSettings(ctx, tenantID)
if err != nil {
return
}
gpsNote := "GPS Tracking tidak diwajibkan untuk sesi lepas kunci ini."
if requiresGPS {
gpsNote = "GPS Foreground HP Supir & Watchdog 10 Menit kini AKTIF."
}
msg := fmt.Sprintf("[Pool Station] Check-Out Gerbang SAH.\nBooking: %s | Unit: %s\nKunci, STNK & E-Toll telah diserahkan oleh Pos Security.\n%s", bookingCode, plateNumber, gpsNote)
h.dispatchWAIfEnabled(ctx, tenantID, cfg, "GATE_CHECKOUT_CONFIRMED", requesterPhone, msg)
}

func (h *Handler) NotifyKeyReturnCompleted(ctx context.Context, tenantID uuid.UUID, bookingCode, requesterName, requesterPhone, plateNumber string, odoKM int) {
cfg, err := h.loadSettings(ctx, tenantID)
if err != nil {
return
}
msg := fmt.Sprintf("Terima kasih %s. Pengembalian unit %s (%s) telah SELESAI (COMPLETED).\nKunci, STNK & E-Toll diterima Pos Security (KM akhir: %d km).", requesterName, plateNumber, bookingCode, odoKM)
h.dispatchWAIfEnabled(ctx, tenantID, cfg, "BOOKING_COMPLETED", requesterPhone, msg)
}

func (h *Handler) NotifyGPSWatchdogAlert(ctx context.Context, tenantID uuid.UUID, bookingCode, subjectPhone, subjectName, plateNumber string, silenceMins int) {
cfg, err := h.loadSettings(ctx, tenantID)
if err != nil {
return
}
msgDriver := fmt.Sprintf("[PERINGATAN GPS POOL STATION]\nHalo %s, posisi unit %s (%s) tidak terdeteksi selama %d menit saat perjalanan aktif.\nPastikan GPS & aplikasi Pool Station tetap menyala. Kejadian ini tercatat untuk audit kepatuhan.", subjectName, plateNumber, bookingCode, silenceMins)
h.dispatchWAIfEnabled(ctx, tenantID, cfg, "GPS_WATCHDOG_ALERT_10M", subjectPhone, msgDriver)

msgAdmin := fmt.Sprintf("ALERT GPS MATI >= %d MENIT\nBooking: %s\nUnit: %s\nPengemudi/Pemohon: %s\nStatus: Tercatat di aud_user_compliance_logs.", silenceMins, bookingCode, plateNumber, subjectName)
h.dispatchTelegramAlertIfEnabled(ctx, tenantID, cfg, "GPS_WATCHDOG_ALERT_10M", msgAdmin)
	h.createCRMEngineTicketIfEnabled(ctx, tenantID, cfg, "GPS_WATCHDOG_ALERT_10M", subjectPhone, fmt.Sprintf("[GA Alert] GPS Mati %dm — %s (%s)", silenceMins, plateNumber, bookingCode), msgAdmin)
	h.createCRMEngineTicketIfEnabled(ctx, tenantID, cfg, "GPS_WATCHDOG_ALERT_10M", subjectPhone, fmt.Sprintf("[GA Alert] GPS Mati %dm — %s (%s)", silenceMins, plateNumber, bookingCode), msgAdmin)
}

func (h *Handler) NotifyKeyOverdueAlert(ctx context.Context, tenantID uuid.UUID, bookingCode, subjectPhone, subjectName, plateNumber string, overdueMins int) {
cfg, err := h.loadSettings(ctx, tenantID)
if err != nil {
return
}
msgUser := fmt.Sprintf("[PENGINGAT KUNCI POOL STATION]\nHalo %s, unit %s (%s) sudah masuk gerbang %d menit lalu namun Kunci/STNK/E-Toll belum dikonfirmasi di Pos Security.\nMohon segera selesaikan inspeksi akhir & serahkan kunci ke Pos Security.", subjectName, plateNumber, bookingCode, overdueMins)
h.dispatchWAIfEnabled(ctx, tenantID, cfg, "KEY_RETURN_OVERDUE", subjectPhone, msgUser)

msgAdmin := fmt.Sprintf("ALERT KUNCI BELUM KEMBALI (%d menit pasca gerbang)\nBooking: %s | Unit: %s | Pengemudi: %s", overdueMins, bookingCode, plateNumber, subjectName)
h.dispatchTelegramAlertIfEnabled(ctx, tenantID, cfg, "KEY_RETURN_OVERDUE", msgAdmin)
	h.createCRMEngineTicketIfEnabled(ctx, tenantID, cfg, "KEY_RETURN_OVERDUE", subjectPhone, fmt.Sprintf("[GA Alert] Kunci Belum Kembali %dm — %s", overdueMins, plateNumber), msgAdmin)
	h.createCRMEngineTicketIfEnabled(ctx, tenantID, cfg, "KEY_RETURN_OVERDUE", subjectPhone, fmt.Sprintf("[GA Alert] Kunci Belum Kembali %dm — %s", overdueMins, plateNumber), msgAdmin)
}
