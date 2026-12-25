package comm

import (
	"strings"
	"time"

	"github.com/google/uuid"

	"pool-station/api/internal/pkg"
)

// SettingsRecord holds decrypted tenant communication settings mapped from sys_communication_settings.
type SettingsRecord struct {
	TenantID                      uuid.UUID
	SMTPHost                      string
	SMTPPort                      int
	SMTPUser                      string
	SMTPPass                      string
	SenderName                    string
	IsSSL                         bool
	WaSendMode                    string
	WaFallbackToWaMe              bool
	WaAPIURL                      string
	WaAuthMode                    string
	WaAPIToken                    string
	WaSessionName                 string
	WaDefaultNumber               string
	WaBotEnabled                  bool
	PortalBaseURL                 string
	TelegramBotToken              string
	TelegramChatID                string
	TelegramAlertsEnabled         bool
	SupportWhatsAppEnabled        bool
	SupportWhatsAppGANumber       string
	SupportWhatsAppSecurityNumber string
	SupportWhatsAppHelpdeskNumber string
	UpdatedAt                     time.Time
}

// SettingsDTO is the API request/response payload for /api/v1/comm/settings (secrets are masked on output).
type SettingsDTO struct {
	SMTPHost                      string    `json:"smtp_host"`
	SMTPPort                      int       `json:"smtp_port"`
	SMTPUser                      string    `json:"smtp_user"`
	SMTPPass                      string    `json:"smtp_pass,omitempty"`
	HasSMTPPass                   bool      `json:"has_smtp_pass"`
	SenderName                    string    `json:"sender_name"`
	IsSSL                         bool      `json:"is_ssl"`
	WaSendMode                    string    `json:"wa_send_mode"`
	WaFallbackToWaMe              bool      `json:"wa_fallback_to_wame"`
	WaAPIURL                      string    `json:"wa_api_url"`
	WaAuthMode                    string    `json:"wa_auth_mode"`
	WaAPIToken                    string    `json:"wa_api_token,omitempty"`
	HasWaAPIToken                 bool      `json:"has_wa_api_token"`
	WaSessionName                 string    `json:"wa_session_name"`
	WaDefaultNumber               string    `json:"wa_default_number"`
	WaBotEnabled                  bool      `json:"wa_bot_enabled"`
	PortalBaseURL                 string    `json:"portal_base_url"`
	TelegramBotToken              string    `json:"telegram_bot_token,omitempty"`
	HasTelegramBotToken           bool      `json:"has_telegram_bot_token"`
	TelegramChatID                string    `json:"telegram_chat_id"`
	TelegramAlertsEnabled         bool      `json:"telegram_alerts_enabled"`
	SupportWhatsAppEnabled        bool      `json:"support_whatsapp_enabled"`
	SupportWhatsAppGANumber       string    `json:"support_whatsapp_ga_number"`
	SupportWhatsAppSecurityNumber string    `json:"support_whatsapp_security_number"`
	SupportWhatsAppHelpdeskNumber string    `json:"support_whatsapp_helpdesk_number"`
	UpdatedAt                     time.Time `json:"updated_at"`
}

// PublicSupportInfo exposes non-sensitive WhatsApp support escalation contacts.
type PublicSupportInfo struct {
	WaSendMode       string `json:"wa_send_mode"`
	WaFallbackToWaMe bool   `json:"wa_fallback_to_wame"`
	Enabled          bool   `json:"enabled"`
	GANumber         string `json:"ga_number"`
	SecurityNumber   string `json:"security_number"`
	HelpdeskNumber   string `json:"helpdesk_number"`
}

// DeliveryLogDTO represents a row from sys_comm_delivery_logs.
type DeliveryLogDTO struct {
	ID               uuid.UUID `json:"id"`
	Channel          string    `json:"channel"`
	Direction        string    `json:"direction"`
	EventName        string    `json:"event_name"`
	Recipient        string    `json:"recipient"`
	MessagePreview   string    `json:"message_preview"`
	Status           string    `json:"status"`
	HTTPStatus       int       `json:"http_status"`
	ProviderResponse string    `json:"provider_response"`
	ErrorMessage     string    `json:"error_message"`
	CreatedAt        time.Time `json:"created_at"`
}

type TestEmailRequest struct {
	SMTPHost   string `json:"smtp_host"`
	SMTPPort   int    `json:"smtp_port"`
	SMTPUser   string `json:"smtp_user"`
	SMTPPass   string `json:"smtp_pass"`
	SenderName string `json:"sender_name"`
	IsSSL      *bool  `json:"is_ssl"`
	ToEmail    string `json:"to_email"`
}

type TestWhatsAppRequest struct {
	WaAPIURL        string `json:"wa_api_url"`
	WaAuthMode      string `json:"wa_auth_mode"`
	WaAPIToken      string `json:"wa_api_token"`
	WaSessionName   string `json:"wa_session_name"`
	WaDefaultNumber string `json:"wa_default_number"`
	ToPhone         string `json:"to_phone"`
	Message         string `json:"message"`
}

type TestTelegramRequest struct {
	TelegramBotToken string `json:"telegram_bot_token"`
	TelegramChatID   string `json:"telegram_chat_id"`
	Message          string `json:"message"`
}

func encryptSecret(key []byte, plaintext string) (string, error) {
	trimmed := strings.TrimSpace(plaintext)
	if trimmed == "" {
		return "", nil
	}
	return pkg.EncryptAESGCM(key, trimmed)
}

func decryptSecret(key []byte, encoded string) (string, error) {
	trimmed := strings.TrimSpace(encoded)
	if trimmed == "" {
		return "", nil
	}
	return pkg.DecryptAESGCM(key, trimmed)
}
