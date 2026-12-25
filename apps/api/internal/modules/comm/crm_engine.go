package comm

import (
"bytes"
"context"
"encoding/json"
"fmt"
"io"
"log"
"net/http"
"strings"
"time"

"github.com/google/uuid"
)

func resolveCRMEngineBase(rawURL string) string {
base := strings.TrimRight(strings.TrimSpace(rawURL), "/")
lower := strings.ToLower(base)
for _, suf := range []string{
"/external/send-message",
"/external/send-invoice",
"/external/tickets",
} {
if strings.HasSuffix(lower, suf) {
base = base[:len(base)-len(suf)]
lower = strings.ToLower(base)
}
}
if !strings.HasSuffix(lower, "/api/v1") {
base += "/api/v1"
}
return base
}

func resolveCRMAuthKeys(cfg SettingsRecord) (numberKey, apiKey string) {
sess := strings.TrimSpace(cfg.WaSessionName)
tok := strings.TrimSpace(cfg.WaAPIToken)

if strings.HasPrefix(strings.ToLower(sess), "nk_") {
numberKey = sess
} else if strings.HasPrefix(strings.ToLower(tok), "nk_") {
numberKey = tok
}

if strings.HasPrefix(strings.ToLower(tok), "wb_") {
apiKey = tok
} else if numberKey == "" && tok != "" {
// Fallback bila user mengisi token non-prefix
apiKey = tok
}
return numberKey, apiKey
}

func postCRMEngine(ctx context.Context, endpoint, numberKey, apiKey, idemKey string, payload map[string]any) (int, string, error) {
bodyBytes, err := json.Marshal(payload)
if err != nil {
return 0, "", err
}
reqCtx, cancel := context.WithTimeout(ctx, 15*time.Second)
defer cancel()

req, err := http.NewRequestWithContext(reqCtx, http.MethodPost, endpoint, bytes.NewReader(bodyBytes))
if err != nil {
return 0, "", err
}
req.Header.Set("Content-Type", "application/json")
req.Header.Set("Accept", "application/json")
if numberKey != "" {
req.Header.Set("X-Number-Key", numberKey)
}
if apiKey != "" {
req.Header.Set("X-API-Key", apiKey)
}
if strings.TrimSpace(idemKey) != "" {
req.Header.Set("Idempotency-Key", strings.TrimSpace(idemKey))
}

resp, err := (&http.Client{Timeout: 15 * time.Second}).Do(req)
if err != nil {
return 0, "", fmt.Errorf("gagal terhubung ke CRMChatEngineBroadcast (%s): %w", endpoint, err)
}
defer resp.Body.Close()

raw, _ := io.ReadAll(io.LimitReader(resp.Body, 4096))
respText := strings.TrimSpace(string(raw))
if len(respText) > 500 {
respText = respText[:500] + "..."
}
log.Printf("[CRM ENGINE] POST %s -> HTTP %d", endpoint, resp.StatusCode)
return resp.StatusCode, respText, nil
}

// SendCRMEngineMessage mengirim pesan transaksional via POST /api/v1/external/send-message (BullMQ external-transactional).
func SendCRMEngineMessage(ctx context.Context, cfg SettingsRecord, toPhone, message, idemKey string) (int, string, error) {
digits := NormalizeWADigits(toPhone)
if digits == "" {
return 0, "", fmt.Errorf("nomor WhatsApp tujuan kosong atau tidak valid")
}
numberKey, apiKey := resolveCRMAuthKeys(cfg)
if numberKey == "" && apiKey == "" {
return 0, "", fmt.Errorf("X-Number-Key (nk_...) atau X-API-Key (wb_...) CRMChatEngineBroadcast wajib diisi")
}

endpoint := resolveCRMEngineBase(cfg.WaAPIURL) + "/external/send-message"
if idemKey == "" {
idemKey = "ps-" + uuid.NewString()
}

// Kirim dengan field standar {phone, message}; jika DTO CRM memvalidasi 'text', otomatis coba ulang dengan {phone, text}
code, respText, err := postCRMEngine(ctx, endpoint, numberKey, apiKey, idemKey, map[string]any{
"phone":   digits,
"message": message,
})
if err != nil {
return code, respText, err
}
if code == http.StatusBadRequest && strings.Contains(strings.ToLower(respText), "text") {
code, respText, err = postCRMEngine(ctx, endpoint, numberKey, apiKey, idemKey+"-t", map[string]any{
"phone": digits,
"text":  message,
})
if err != nil {
return code, respText, err
}
}

if code < 200 || code >= 300 {
return code, respText, fmt.Errorf("CRMChatEngineBroadcast (%s) merespons HTTP %d: %s", endpoint, code, respText)
}
return code, respText, nil
}

// CreateCRMEngineTicket membuat tiket eskalasi otomatis di Live Chat /inbox Admin GA (POST /api/v1/external/tickets).
func (h *Handler) createCRMEngineTicketIfEnabled(ctx context.Context, tenantID uuid.UUID, cfg SettingsRecord, eventName, phone, subject, description string) {
if strings.ToLower(strings.TrimSpace(cfg.WaAuthMode)) != "crm_engine" || strings.ToLower(strings.TrimSpace(cfg.WaSendMode)) != "gateway" {
return
}
digits := NormalizeWADigits(phone)
if digits == "" {
digits = NormalizeWADigits(cfg.SupportWhatsAppGANumber)
}
if digits == "" {
return
}
numberKey, apiKey := resolveCRMAuthKeys(cfg)
if numberKey == "" && apiKey == "" {
return
}

endpoint := resolveCRMEngineBase(cfg.WaAPIURL) + "/external/tickets"
idem := fmt.Sprintf("ps-tkt-%s-%s", strings.ToLower(eventName), time.Now().Format("200601021504"))
code, respText, err := postCRMEngine(ctx, endpoint, numberKey, apiKey, idem, map[string]any{
"phone":       digits,
"subject":     subject,
"description": description,
"priority":    "high",
})
if err != nil || code < 200 || code >= 300 {
errMsg := respText
if err != nil {
errMsg = err.Error()
}
h.recordDelivery(ctx, tenantID, "WHATSAPP", "OUTBOUND", eventName+"_CRM_TICKET", digits, subject, "FAILED", code, respText, errMsg)
return
}
h.recordDelivery(ctx, tenantID, "WHATSAPP", "OUTBOUND", eventName+"_CRM_TICKET", digits, subject, "SENT", code, respText, "")
}
