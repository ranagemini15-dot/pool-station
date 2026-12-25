package integration

import (
	"encoding/json"
	"time"

	"github.com/google/uuid"
)

// Connector is the sanitized API view of sys_integration_connectors (credentials always masked).
type Connector struct {
	ID              uuid.UUID       `json:"id"`
	TenantID        uuid.UUID       `json:"tenant_id"`
	Code            string          `json:"code"`
	Name            string          `json:"name"`
	ConnectorType   string          `json:"connector_type"`
	BaseURL         string          `json:"base_url"`
	AuthType        string          `json:"auth_type"`
	AuthConfigMask  string          `json:"auth_config_mask"`
	AuthHeaderName  string          `json:"auth_header_name,omitempty"`
	EndpointsJSON   json.RawMessage `json:"endpoints_json"`
	FieldMapping    json.RawMessage `json:"field_mapping_json"`
	SyncEnabled     bool            `json:"sync_enabled"`
	SyncCron        *string         `json:"sync_cron,omitempty"`
	LastSyncAt      *time.Time      `json:"last_sync_at,omitempty"`
	LastSyncStatus  *string         `json:"last_sync_status,omitempty"`
	LastSyncSummary json.RawMessage `json:"last_sync_summary"`
	IsActive        bool            `json:"is_active"`
	CreatedAt       time.Time       `json:"created_at"`
	UpdatedAt       time.Time       `json:"updated_at"`

	authConfigEncrypted string
}

type CreateConnectorRequest struct {
	Code          string          `json:"code"`
	Name          string          `json:"name"`
	ConnectorType string          `json:"connector_type"`
	BaseURL       string          `json:"base_url"`
	AuthType      string          `json:"auth_type"`
	AuthConfig    map[string]any  `json:"auth_config"`
	EndpointsJSON json.RawMessage `json:"endpoints_json,omitempty"`
	FieldMapping  json.RawMessage `json:"field_mapping_json,omitempty"`
	SyncEnabled   bool            `json:"sync_enabled"`
	SyncCron      *string         `json:"sync_cron,omitempty"`
	IsActive      *bool           `json:"is_active,omitempty"`
}

type UpdateConnectorRequest struct {
	Code          *string         `json:"code,omitempty"`
	ConnectorType *string         `json:"connector_type,omitempty"`
	Name          *string         `json:"name,omitempty"`
	BaseURL       *string         `json:"base_url,omitempty"`
	AuthType      *string         `json:"auth_type,omitempty"`
	AuthConfig    map[string]any  `json:"auth_config,omitempty"`
	EndpointsJSON json.RawMessage `json:"endpoints_json,omitempty"`
	FieldMapping  json.RawMessage `json:"field_mapping_json,omitempty"`
	SyncEnabled   *bool           `json:"sync_enabled,omitempty"`
	SyncCron      *string         `json:"sync_cron,omitempty"`
	IsActive      *bool           `json:"is_active,omitempty"`
}

type DryRunRequest struct {
	SamplePayload []map[string]any  `json:"sample_payload,omitempty"`
	FieldMapping  map[string]string `json:"field_mapping_json,omitempty"`
}

type SyncRequest struct {
	Records                   []map[string]any `json:"records,omitempty"`
	AttendanceFrom            string           `json:"attendance_from,omitempty"`
	AttendanceTo              string           `json:"attendance_to,omitempty"`
	IncludeUnfilteredRequests bool             `json:"include_unfiltered_requests,omitempty"`
}

type ConnectorTestResponse struct {
	Reachable  bool   `json:"reachable"`
	StatusCode int    `json:"status_code,omitempty"`
	LatencyMS  int64  `json:"latency_ms"`
	TestedURL  string `json:"tested_url,omitempty"`
	Message    string `json:"message"`
}

// Webhook is the sanitized API view of sys_webhooks (secrets never exposed after creation/rotation).
type Webhook struct {
	ID                uuid.UUID       `json:"id"`
	TenantID          uuid.UUID       `json:"tenant_id"`
	ConnectorID       *uuid.UUID      `json:"connector_id,omitempty"`
	Direction         string          `json:"direction"`
	Name              string          `json:"name"`
	EndpointToken     *string         `json:"endpoint_token,omitempty"`
	TargetURL         *string         `json:"target_url,omitempty"`
	Events            []string        `json:"events"`
	ScopeFilterJSON   json.RawMessage `json:"scope_filter_json"`
	SigningSecretMask string          `json:"signing_secret_mask"`
	HasPreviousSecret bool            `json:"has_previous_secret"`
	SecretGraceUntil  *time.Time      `json:"secret_grace_until,omitempty"`
	TimeoutMS         int             `json:"timeout_ms"`
	MaxRetries        int             `json:"max_retries"`
	IsActive          bool            `json:"is_active"`
	CreatedAt         time.Time       `json:"created_at"`
	UpdatedAt         time.Time       `json:"updated_at"`

	signingSecretEncrypted  string
	previousSecretEncrypted *string
	customHeadersEncrypted  *string
}

type CreateWebhookRequest struct {
	ConnectorID     *uuid.UUID        `json:"connector_id,omitempty"`
	Direction       string            `json:"direction"`
	Name            string            `json:"name"`
	TargetURL       *string           `json:"target_url,omitempty"`
	Events          []string          `json:"events"`
	ScopeFilterJSON json.RawMessage   `json:"scope_filter_json,omitempty"`
	CustomHeaders   map[string]string `json:"custom_headers,omitempty"`
	TimeoutMS       int               `json:"timeout_ms"`
	MaxRetries      int               `json:"max_retries"`
	IsActive        *bool             `json:"is_active,omitempty"`
}

type UpdateWebhookRequest struct {
	Name            *string           `json:"name,omitempty"`
	TargetURL       *string           `json:"target_url,omitempty"`
	Events          []string          `json:"events,omitempty"`
	ScopeFilterJSON json.RawMessage   `json:"scope_filter_json,omitempty"`
	CustomHeaders   map[string]string `json:"custom_headers,omitempty"`
	TimeoutMS       *int              `json:"timeout_ms,omitempty"`
	MaxRetries      *int              `json:"max_retries,omitempty"`
	IsActive        *bool             `json:"is_active,omitempty"`
}

type CreateWebhookResponse struct {
	Webhook       *Webhook `json:"webhook"`
	SigningSecret string   `json:"signing_secret"`
}

type RotateSecretRequest struct {
	GraceHours int `json:"grace_hours"`
}

type RotateSecretResponse struct {
	Webhook          *Webhook  `json:"webhook"`
	SigningSecret    string    `json:"signing_secret"`
	SecretGraceUntil time.Time `json:"secret_grace_until"`
}

type TestWebhookRequest struct {
	EventName string         `json:"event_name"`
	Payload   map[string]any `json:"payload"`
}

// WebhookDelivery represents a row in sys_webhook_deliveries.
type WebhookDelivery struct {
	ID             uuid.UUID       `json:"id"`
	TenantID       uuid.UUID       `json:"tenant_id"`
	WebhookID      uuid.UUID       `json:"webhook_id"`
	Direction      string          `json:"direction"`
	EventName      string          `json:"event_name"`
	IdempotencyKey string          `json:"idempotency_key"`
	RequestHeaders json.RawMessage `json:"request_headers"`
	RequestPayload json.RawMessage `json:"request_payload"`
	ResponseStatus *int            `json:"response_status,omitempty"`
	ResponseBody   *string         `json:"response_body,omitempty"`
	DurationMS     *int            `json:"duration_ms,omitempty"`
	AttemptCount   int             `json:"attempt_count"`
	Status         string          `json:"status"`
	NextRetryAt    *time.Time      `json:"next_retry_at,omitempty"`
	ErrorMessage   *string         `json:"error_message,omitempty"`
	CreatedAt      time.Time       `json:"created_at"`
	CompletedAt    *time.Time      `json:"completed_at,omitempty"`
}

type DeliveryFilter struct {
	Status string
	Page   int
	Limit  int
}
