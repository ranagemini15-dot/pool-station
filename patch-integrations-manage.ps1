# ==============================================================================
# Pool Station -- Patch Integration Hub (Edit, Delete, Aktifkan/Nonaktifkan & URL)
# Simpan di : D:\Rana Nugraha\Documents\AntiGravity\pool-station\scripts\patch-integrations-manage.ps1
# Target    :
#   1. apps\api\internal\modules\integration\model.go
#   2. apps\api\internal\modules\integration\repository.go
#   3. apps\api\internal\modules\integration\service.go
#   4. apps\web\src\app\settings\integrations\page.tsx
# Aman      : Backup otomatis ke .patch_backup\integrations_manage_<timestamp>
#             lalu verifikasi go vet, go build modul integration, dan npx tsc --noEmit
# ==============================================================================

$ErrorActionPreference = "Stop"

$scriptDir = $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($scriptDir)) {
    $root = "D:\Rana Nugraha\Documents\AntiGravity\pool-station"
} else {
    $parent = Split-Path -Parent $scriptDir
    if (Test-Path (Join-Path $parent "apps\api") -PathType Container) {
        $root = $parent
    } else {
        $root = "D:\Rana Nugraha\Documents\AntiGravity\pool-station"
    }
}

$apiDir    = Join-Path $root "apps\api"
$webDir    = Join-Path $root "apps\web"
$stamp     = Get-Date -Format "yyyyMMdd_HHmmss"
$backupDir = Join-Path $root ".patch_backup\integrations_manage_$stamp"
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

if (-not (Test-Path $apiDir -PathType Container)) {
    throw "Folder apps\api tidak ditemukan di: $apiDir"
}
if (-not (Test-Path $webDir -PathType Container)) {
    throw "Folder apps\web tidak ditemukan di: $webDir"
}

function Write-PatchedFile {
    param(
        [Parameter(Mandatory = $true)][string]$RelPath,
        [Parameter(Mandatory = $true)][string]$Content
    )

    $fullPath = Join-Path $root $RelPath
    $parent   = Split-Path -Parent $fullPath
    if (-not (Test-Path $parent -PathType Container)) {
        New-Item -ItemType Directory -Force -Path $parent | Out-Null
    }

    $action = "CREATED"
    if (Test-Path $fullPath -PathType Leaf) {
        $bakPath   = Join-Path $backupDir $RelPath
        $bakParent = Split-Path -Parent $bakPath
        if (-not (Test-Path $bakParent -PathType Container)) {
            New-Item -ItemType Directory -Force -Path $bakParent | Out-Null
        }
        Copy-Item -Path $fullPath -Destination $bakPath -Force
        $action = "UPDATED"
    }

    $normalized = $Content.Replace("`r`n", "`n").TrimStart("`n").TrimEnd() + "`n"
    [System.IO.File]::WriteAllText($fullPath, $normalized, $utf8NoBom)
    Write-Host "[$action] $RelPath" -ForegroundColor Green
}

Write-Host ""
Write-Host "=== Pool Station Patch: Integration Hub (Edit, Delete, Toggle Aktif) ===" -ForegroundColor Cyan
Write-Host "Root   : $root"
Write-Host "Backup : $backupDir"
Write-Host ""

Write-PatchedFile -RelPath "apps\api\internal\modules\integration\model.go" -Content @'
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
	Records []map[string]any `json:"records,omitempty"`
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
'@

Write-PatchedFile -RelPath "apps\api\internal\modules\integration\repository.go" -Content @'
package integration

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

// Repository handles PostgreSQL operations for sys_integration_connectors, sys_webhooks, and sys_webhook_deliveries.
type Repository struct{}

func NewRepository() *Repository {
	return &Repository{}
}

const connectorCols = `
	id, tenant_id, code, name, connector_type, base_url, auth_type,
	auth_config_encrypted, endpoints_json, field_mapping_json,
	sync_enabled, sync_cron, last_sync_at, last_sync_status, last_sync_summary,
	is_active, created_at, updated_at
`

func scanConnector(row pgx.Row) (*Connector, error) {
	var c Connector
	if err := row.Scan(
		&c.ID, &c.TenantID, &c.Code, &c.Name, &c.ConnectorType, &c.BaseURL, &c.AuthType,
		&c.authConfigEncrypted, &c.EndpointsJSON, &c.FieldMapping,
		&c.SyncEnabled, &c.SyncCron, &c.LastSyncAt, &c.LastSyncStatus, &c.LastSyncSummary,
		&c.IsActive, &c.CreatedAt, &c.UpdatedAt,
	); err != nil {
		return nil, err
	}
	c.AuthConfigMask = "********"
	if len(c.EndpointsJSON) == 0 {
		c.EndpointsJSON = json.RawMessage(`{}`)
	}
	if len(c.FieldMapping) == 0 {
		c.FieldMapping = json.RawMessage(`{}`)
	}
	if len(c.LastSyncSummary) == 0 {
		c.LastSyncSummary = json.RawMessage(`{}`)
	}
	return &c, nil
}

func (r *Repository) ListConnectors(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, connectorType string, isActive *bool) ([]Connector, error) {
	conds := []string{"tenant_id = $1"}
	args := []any{tenantID}
	idx := 2
	if connectorType != "" {
		conds = append(conds, fmt.Sprintf("connector_type = $%d", idx))
		args = append(args, connectorType)
		idx++
	}
	if isActive != nil {
		conds = append(conds, fmt.Sprintf("is_active = $%d", idx))
		args = append(args, *isActive)
	}
	q := fmt.Sprintf(`SELECT %s FROM sys_integration_connectors WHERE %s ORDER BY created_at DESC`, connectorCols, strings.Join(conds, " AND "))
	rows, err := tx.Query(ctx, q, args...)
	if err != nil {
		return nil, fmt.Errorf("list connectors: %w", err)
	}
	defer rows.Close()

	out := make([]Connector, 0)
	for rows.Next() {
		c, err := scanConnector(rows)
		if err != nil {
			return nil, fmt.Errorf("scan connector: %w", err)
		}
		out = append(out, *c)
	}
	return out, rows.Err()
}

func (r *Repository) GetConnectorByID(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID, forUpdate bool) (*Connector, error) {
	lock := ""
	if forUpdate {
		lock = " FOR UPDATE"
	}
	q := fmt.Sprintf(`SELECT %s FROM sys_integration_connectors WHERE tenant_id = $1 AND id = $2%s`, connectorCols, lock)
	c, err := scanConnector(tx.QueryRow(ctx, q, tenantID, id))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, err
	}
	return c, nil
}

func (r *Repository) CreateConnector(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, req CreateConnectorRequest, authEnc string, isActive bool) (*Connector, error) {
	q := fmt.Sprintf(`
		INSERT INTO sys_integration_connectors (
			tenant_id, code, name, connector_type, base_url, auth_type,
			auth_config_encrypted, endpoints_json, field_mapping_json,
			sync_enabled, sync_cron, is_active
		) VALUES (
			$1, $2, $3, $4, $5, $6,
			$7, $8::jsonb, $9::jsonb,
			$10, $11, $12
		)
		RETURNING %s
	`, connectorCols)
	ep := req.EndpointsJSON
	if len(ep) == 0 {
		ep = json.RawMessage(`{}`)
	}
	fm := req.FieldMapping
	if len(fm) == 0 {
		fm = json.RawMessage(`{}`)
	}
	return scanConnector(tx.QueryRow(ctx, q, tenantID, req.Code, req.Name, req.ConnectorType, req.BaseURL, req.AuthType, authEnc, []byte(ep), []byte(fm), req.SyncEnabled, req.SyncCron, isActive))
}

func (r *Repository) UpdateConnector(ctx context.Context, tx pgx.Tx, c Connector) (*Connector, error) {
	q := fmt.Sprintf(`
		UPDATE sys_integration_connectors
		SET code = $3, connector_type = $4, name = $5, base_url = $6,
		    auth_type = $7, auth_config_encrypted = $8,
		    endpoints_json = $9::jsonb, field_mapping_json = $10::jsonb,
		    sync_enabled = $11, sync_cron = $12, is_active = $13, updated_at = NOW()
		WHERE tenant_id = $1 AND id = $2
		RETURNING %s
	`, connectorCols)
	return scanConnector(tx.QueryRow(ctx, q, c.TenantID, c.ID, c.Code, c.ConnectorType, c.Name, c.BaseURL, c.AuthType, c.authConfigEncrypted, []byte(c.EndpointsJSON), []byte(c.FieldMapping), c.SyncEnabled, c.SyncCron, c.IsActive))
}

func (r *Repository) UpdateConnectorSyncResult(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID, status string, summary map[string]any) (*Connector, error) {
	rawSum, _ := json.Marshal(summary)
	q := fmt.Sprintf(`
		UPDATE sys_integration_connectors
		SET last_sync_at = NOW(), last_sync_status = $3, last_sync_summary = $4::jsonb, updated_at = NOW()
		WHERE tenant_id = $1 AND id = $2
		RETURNING %s
	`, connectorCols)
	return scanConnector(tx.QueryRow(ctx, q, tenantID, id, status, rawSum))
}

func (r *Repository) DeleteConnector(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID) error {
	_, err := tx.Exec(ctx, `DELETE FROM sys_integration_connectors WHERE tenant_id = $1 AND id = $2`, tenantID, id)
	return err
}

func (r *Repository) UpsertSyncedEmployee(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, employeeID, fullName, email, department, status string) (bool, error) {
	if status == "" {
		status = "ACTIVE"
	}
	var existed bool
	_ = tx.QueryRow(ctx, `SELECT EXISTS (SELECT 1 FROM emp_user WHERE tenant_id = $1 AND employee_id = $2)`, tenantID, employeeID).Scan(&existed)
	const q = `
		INSERT INTO emp_user (tenant_id, employee_id, full_name, email, department, status, hris_synced_at)
		VALUES ($1, $2, $3, $4, NULLIF($5, ''), $6::public.employee_status, NOW())
		ON CONFLICT (tenant_id, employee_id)
		DO UPDATE SET
			full_name = EXCLUDED.full_name,
			email = EXCLUDED.email,
			department = COALESCE(EXCLUDED.department, emp_user.department),
			status = EXCLUDED.status,
			hris_synced_at = NOW()
	`
	_, err := tx.Exec(ctx, q, tenantID, employeeID, fullName, email, department, status)
	return !existed, err
}

const webhookCols = `
	id, tenant_id, connector_id, direction, name, endpoint_token, target_url,
	events, scope_filter_json, custom_headers_encrypted, signing_secret_encrypted,
	previous_secret_encrypted, secret_grace_until, timeout_ms, max_retries,
	is_active, created_at, updated_at
`

func scanWebhook(row pgx.Row) (*Webhook, error) {
	var w Webhook
	if err := row.Scan(
		&w.ID, &w.TenantID, &w.ConnectorID, &w.Direction, &w.Name, &w.EndpointToken, &w.TargetURL,
		&w.Events, &w.ScopeFilterJSON, &w.customHeadersEncrypted, &w.signingSecretEncrypted,
		&w.previousSecretEncrypted, &w.SecretGraceUntil, &w.TimeoutMS, &w.MaxRetries,
		&w.IsActive, &w.CreatedAt, &w.UpdatedAt,
	); err != nil {
		return nil, err
	}
	if w.Events == nil {
		w.Events = []string{}
	}
	if len(w.ScopeFilterJSON) == 0 {
		w.ScopeFilterJSON = json.RawMessage(`{}`)
	}
	w.SigningSecretMask = "whsec_********"
	w.HasPreviousSecret = w.previousSecretEncrypted != nil && *w.previousSecretEncrypted != ""
	return &w, nil
}

func (r *Repository) ListWebhooks(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, direction string, isActive *bool) ([]Webhook, error) {
	conds := []string{"tenant_id = $1"}
	args := []any{tenantID}
	idx := 2
	if direction != "" {
		conds = append(conds, fmt.Sprintf("direction = $%d", idx))
		args = append(args, direction)
		idx++
	}
	if isActive != nil {
		conds = append(conds, fmt.Sprintf("is_active = $%d", idx))
		args = append(args, *isActive)
	}
	q := fmt.Sprintf(`SELECT %s FROM sys_webhooks WHERE %s ORDER BY created_at DESC`, webhookCols, strings.Join(conds, " AND "))
	rows, err := tx.Query(ctx, q, args...)
	if err != nil {
		return nil, fmt.Errorf("list webhooks: %w", err)
	}
	defer rows.Close()

	out := make([]Webhook, 0)
	for rows.Next() {
		w, err := scanWebhook(rows)
		if err != nil {
			return nil, fmt.Errorf("scan webhook: %w", err)
		}
		out = append(out, *w)
	}
	return out, rows.Err()
}

func (r *Repository) GetWebhookByID(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID, forUpdate bool) (*Webhook, error) {
	lock := ""
	if forUpdate {
		lock = " FOR UPDATE"
	}
	q := fmt.Sprintf(`SELECT %s FROM sys_webhooks WHERE tenant_id = $1 AND id = $2%s`, webhookCols, lock)
	w, err := scanWebhook(tx.QueryRow(ctx, q, tenantID, id))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, err
	}
	return w, nil
}

func (r *Repository) GetWebhookByEndpointToken(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, token string) (*Webhook, error) {
	q := fmt.Sprintf(`SELECT %s FROM sys_webhooks WHERE tenant_id = $1 AND endpoint_token = $2 AND direction = 'INBOUND'`, webhookCols)
	w, err := scanWebhook(tx.QueryRow(ctx, q, tenantID, token))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, err
	}
	return w, nil
}

func (r *Repository) ListActiveOutboundWebhooksForEvent(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, eventName string) ([]Webhook, error) {
	q := fmt.Sprintf(`
		SELECT %s
		FROM sys_webhooks
		WHERE tenant_id = $1
		  AND direction = 'OUTBOUND'
		  AND is_active = TRUE
		  AND ($2 = ANY(events) OR '*' = ANY(events))
	`, webhookCols)
	rows, err := tx.Query(ctx, q, tenantID, eventName)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	out := make([]Webhook, 0)
	for rows.Next() {
		w, err := scanWebhook(rows)
		if err != nil {
			return nil, err
		}
		out = append(out, *w)
	}
	return out, rows.Err()
}

func (r *Repository) CreateWebhook(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, req CreateWebhookRequest, endpointToken *string, customHdrEnc *string, secretEnc string, timeoutMS, maxRetries int, isActive bool) (*Webhook, error) {
	sf := req.ScopeFilterJSON
	if len(sf) == 0 {
		sf = json.RawMessage(`{}`)
	}
	q := fmt.Sprintf(`
		INSERT INTO sys_webhooks (
			tenant_id, connector_id, direction, name, endpoint_token, target_url,
			events, scope_filter_json, custom_headers_encrypted, signing_secret_encrypted,
			timeout_ms, max_retries, is_active
		) VALUES (
			$1, $2, $3, $4, $5, $6,
			$7, $8::jsonb, $9, $10,
			$11, $12, $13
		)
		RETURNING %s
	`, webhookCols)
	return scanWebhook(tx.QueryRow(ctx, q, tenantID, req.ConnectorID, req.Direction, req.Name, endpointToken, req.TargetURL, req.Events, []byte(sf), customHdrEnc, secretEnc, timeoutMS, maxRetries, isActive))
}

func (r *Repository) UpdateWebhook(ctx context.Context, tx pgx.Tx, w Webhook) (*Webhook, error) {
	q := fmt.Sprintf(`
		UPDATE sys_webhooks
		SET name = $3, target_url = $4, events = $5, scope_filter_json = $6::jsonb,
		    custom_headers_encrypted = $7, timeout_ms = $8, max_retries = $9,
		    is_active = $10, updated_at = NOW()
		WHERE tenant_id = $1 AND id = $2
		RETURNING %s
	`, webhookCols)
	return scanWebhook(tx.QueryRow(ctx, q, w.TenantID, w.ID, w.Name, w.TargetURL, w.Events, []byte(w.ScopeFilterJSON), w.customHeadersEncrypted, w.TimeoutMS, w.MaxRetries, w.IsActive))
}

func (r *Repository) RotateWebhookSecret(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID, prevEnc, newEnc string, graceUntil time.Time) (*Webhook, error) {
	q := fmt.Sprintf(`
		UPDATE sys_webhooks
		SET previous_secret_encrypted = $3, signing_secret_encrypted = $4,
		    secret_grace_until = $5, updated_at = NOW()
		WHERE tenant_id = $1 AND id = $2
		RETURNING %s
	`, webhookCols)
	return scanWebhook(tx.QueryRow(ctx, q, tenantID, id, prevEnc, newEnc, graceUntil))
}

func (r *Repository) DeleteWebhook(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID) error {
	_, err := tx.Exec(ctx, `DELETE FROM sys_webhooks WHERE tenant_id = $1 AND id = $2`, tenantID, id)
	return err
}

const deliveryCols = `
	id, tenant_id, webhook_id, direction, event_name, idempotency_key,
	request_headers, request_payload, response_status, response_body,
	duration_ms, attempt_count, status, next_retry_at, error_message,
	created_at, completed_at
`

func scanDelivery(row pgx.Row) (*WebhookDelivery, error) {
	var d WebhookDelivery
	if err := row.Scan(
		&d.ID, &d.TenantID, &d.WebhookID, &d.Direction, &d.EventName, &d.IdempotencyKey,
		&d.RequestHeaders, &d.RequestPayload, &d.ResponseStatus, &d.ResponseBody,
		&d.DurationMS, &d.AttemptCount, &d.Status, &d.NextRetryAt, &d.ErrorMessage,
		&d.CreatedAt, &d.CompletedAt,
	); err != nil {
		return nil, err
	}
	if len(d.RequestHeaders) == 0 {
		d.RequestHeaders = json.RawMessage(`{}`)
	}
	if len(d.RequestPayload) == 0 {
		d.RequestPayload = json.RawMessage(`{}`)
	}
	return &d, nil
}

func (r *Repository) CreateDelivery(ctx context.Context, tx pgx.Tx, tenantID, webhookID uuid.UUID, direction, eventName, idempotencyKey string, reqHeaders, reqPayload json.RawMessage, status string) (*WebhookDelivery, bool, error) {
	if len(reqHeaders) == 0 {
		reqHeaders = json.RawMessage(`{}`)
	}
	if len(reqPayload) == 0 {
		reqPayload = json.RawMessage(`{}`)
	}
	q := fmt.Sprintf(`
		INSERT INTO sys_webhook_deliveries (
			tenant_id, webhook_id, direction, event_name, idempotency_key,
			request_headers, request_payload, attempt_count, status
		) VALUES ($1, $2, $3, $4, $5, $6::jsonb, $7::jsonb, 0, $8)
		ON CONFLICT (tenant_id, webhook_id, idempotency_key) DO NOTHING
		RETURNING %s
	`, deliveryCols)
	d, err := scanDelivery(tx.QueryRow(ctx, q, tenantID, webhookID, direction, eventName, idempotencyKey, []byte(reqHeaders), []byte(reqPayload), status))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, true, nil
		}
		return nil, false, err
	}
	return d, false, nil
}

func (r *Repository) UpdateDeliveryAttempt(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID, respStatus *int, respBody *string, durationMS int, attemptCount int, status string, nextRetryAt *time.Time, errMsg *string, completed bool) (*WebhookDelivery, error) {
	q := fmt.Sprintf(`
		UPDATE sys_webhook_deliveries
		SET response_status = $3,
		    response_body = $4,
		    duration_ms = $5,
		    attempt_count = $6,
		    status = $7,
		    next_retry_at = $8,
		    error_message = $9,
		    completed_at = CASE WHEN $10 THEN NOW() ELSE completed_at END
		WHERE tenant_id = $1 AND id = $2
		RETURNING %s
	`, deliveryCols)
	return scanDelivery(tx.QueryRow(ctx, q, tenantID, id, respStatus, respBody, durationMS, attemptCount, status, nextRetryAt, errMsg, completed))
}

func (r *Repository) ListDeliveries(ctx context.Context, tx pgx.Tx, tenantID, webhookID uuid.UUID, f DeliveryFilter) ([]WebhookDelivery, int, error) {
	conds := []string{"tenant_id = $1", "webhook_id = $2"}
	args := []any{tenantID, webhookID}
	idx := 3
	if f.Status != "" {
		conds = append(conds, fmt.Sprintf("status = $%d", idx))
		args = append(args, f.Status)
		idx++
	}
	whereClause := strings.Join(conds, " AND ")
	var total int
	if err := tx.QueryRow(ctx, fmt.Sprintf(`SELECT COUNT(*) FROM sys_webhook_deliveries WHERE %s`, whereClause), args...).Scan(&total); err != nil {
		return nil, 0, err
	}
	offset := (f.Page - 1) * f.Limit
	q := fmt.Sprintf(`SELECT %s FROM sys_webhook_deliveries WHERE %s ORDER BY created_at DESC LIMIT $%d OFFSET $%d`, deliveryCols, whereClause, idx, idx+1)
	queryArgs := append(append([]any{}, args...), f.Limit, offset)
	rows, err := tx.Query(ctx, q, queryArgs...)
	if err != nil {
		return nil, 0, err
	}
	defer rows.Close()

	out := make([]WebhookDelivery, 0)
	for rows.Next() {
		d, err := scanDelivery(rows)
		if err != nil {
			return nil, 0, err
		}
		out = append(out, *d)
	}
	return out, total, rows.Err()
}

func (r *Repository) GetDeliveryByID(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID) (*WebhookDelivery, error) {
	q := fmt.Sprintf(`SELECT %s FROM sys_webhook_deliveries WHERE tenant_id = $1 AND id = $2`, deliveryCols)
	d, err := scanDelivery(tx.QueryRow(ctx, q, tenantID, id))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, err
	}
	return d, nil
}

func (r *Repository) ListActiveTenantIDs(ctx context.Context, tx pgx.Tx) ([]uuid.UUID, error) {
	rows, err := tx.Query(ctx, `SELECT id FROM sys_tenants WHERE is_active = TRUE`)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var ids []uuid.UUID
	for rows.Next() {
		var id uuid.UUID
		if err := rows.Scan(&id); err != nil {
			return nil, err
		}
		ids = append(ids, id)
	}
	return ids, rows.Err()
}

func (r *Repository) ListDueRetries(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, limit int) ([]WebhookDelivery, error) {
	q := fmt.Sprintf(`
		SELECT %s
		FROM sys_webhook_deliveries
		WHERE tenant_id = $1
		  AND direction = 'OUTBOUND'
		  AND status = 'RETRYING'
		  AND next_retry_at IS NOT NULL
		  AND next_retry_at <= NOW()
		ORDER BY next_retry_at ASC
		LIMIT $2
	`, deliveryCols)
	rows, err := tx.Query(ctx, q, tenantID, limit)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var out []WebhookDelivery
	for rows.Next() {
		d, err := scanDelivery(rows)
		if err != nil {
			return nil, err
		}
		out = append(out, *d)
	}
	return out, rows.Err()
}
'@

Write-PatchedFile -RelPath "apps\api\internal\modules\integration\service.go" -Content @'
package integration

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"net/url"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"

	"pool-station/api/internal/middleware"
	"pool-station/api/internal/modules/aud"
	"pool-station/api/internal/pkg"
)

// Service implements Integration Hub Connectors, Inbound/Outbound Webhooks, and Delivery Log Replay.
type Service struct {
	pool       *pgxpool.Pool
	repo       *Repository
	dispatcher *Dispatcher
	encKey     []byte
}

func NewService(pool *pgxpool.Pool, repo *Repository, dispatcher *Dispatcher, rawEncKey string) *Service {
	return &Service{
		pool:       pool,
		repo:       repo,
		dispatcher: dispatcher,
		encKey:     pkg.DeriveAES256Key(rawEncKey),
	}
}

// ---------- Connectors ----------

func (s *Service) ListConnectors(ctx context.Context, connectorType string, isActive *bool) ([]Connector, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var out []Connector
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, err := s.repo.ListConnectors(ctx, tx, meta.TenantID, strings.ToUpper(strings.TrimSpace(connectorType)), isActive)
		if err != nil {
			return err
		}
		out = rows
		return nil
	})
	return out, err
}

func (s *Service) GetConnector(ctx context.Context, id uuid.UUID) (*Connector, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var out *Connector
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		c, err := s.repo.GetConnectorByID(ctx, tx, meta.TenantID, id, false)
		if err != nil {
			return err
		}
		if c == nil {
			return pkg.NewAppError(http.StatusNotFound, "CONNECTOR_NOT_FOUND", "Konektor integrasi tidak ditemukan")
		}
		out = c
		return nil
	})
	return out, err
}

func (s *Service) CreateConnector(ctx context.Context, req CreateConnectorRequest) (*Connector, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	req.Code = strings.ToUpper(strings.TrimSpace(req.Code))
	req.Name = strings.TrimSpace(req.Name)
	req.ConnectorType = strings.ToUpper(strings.TrimSpace(req.ConnectorType))
	req.AuthType = strings.ToUpper(strings.TrimSpace(req.AuthType))
	if req.Code == "" || req.Name == "" || strings.TrimSpace(req.BaseURL) == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "code, name, dan base_url wajib diisi")
	}
	cleanURL, err := normalizeConnectorBaseURL(req.BaseURL)
	if err != nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_BASE_URL", err.Error())
	}
	req.BaseURL = cleanURL

	if !isValidConnectorType(req.ConnectorType) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_CONNECTOR_TYPE", "connector_type harus HRIS, ERP, WHATSAPP, GPS_TRACKER, atau SSO_OIDC")
	}
	if !isValidAuthType(req.AuthType) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_AUTH_TYPE", "auth_type harus NONE, API_KEY, BEARER, BASIC, atau OAUTH2_CLIENT")
	}
	authJSON, _ := json.Marshal(req.AuthConfig)
	if req.AuthConfig == nil {
		authJSON = []byte(`{}`)
	}
	authEnc, err := pkg.EncryptAESGCM(s.encKey, string(authJSON))
	if err != nil {
		return nil, err
	}
	isActive := true
	if req.IsActive != nil {
		isActive = *req.IsActive
	}

	var created *Connector
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		c, err := s.repo.CreateConnector(ctx, tx, meta.TenantID, req, authEnc, isActive)
		if err != nil {
			var pgErr *pgconn.PgError
			if errors.As(err, &pgErr) && pgErr.Code == "23505" {
				return pkg.WrapAppError(http.StatusConflict, "CONNECTOR_CODE_EXISTS", "Kode konektor sudah terdaftar pada tenant ini", err)
			}
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "integration", "CONNECTOR_CREATED", "sys_integration_connectors", c.ID.String(), nil, c, req.Name)); err != nil {
			return err
		}
		created = c
		return nil
	})
	return created, err
}

func (s *Service) UpdateConnector(ctx context.Context, id uuid.UUID, req UpdateConnectorRequest) (*Connector, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var updated *Connector
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetConnectorByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "CONNECTOR_NOT_FOUND", "Konektor integrasi tidak ditemukan")
		}
		next := *before
		if req.Code != nil {
			code := strings.ToUpper(strings.TrimSpace(*req.Code))
			if code == "" {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "code tidak boleh kosong")
			}
			next.Code = code
		}
		if req.ConnectorType != nil {
			ct := strings.ToUpper(strings.TrimSpace(*req.ConnectorType))
			if !isValidConnectorType(ct) {
				return pkg.NewAppError(http.StatusBadRequest, "INVALID_CONNECTOR_TYPE", "connector_type harus HRIS, ERP, WHATSAPP, GPS_TRACKER, atau SSO_OIDC")
			}
			next.ConnectorType = ct
		}
		if req.Name != nil {
			name := strings.TrimSpace(*req.Name)
			if name == "" {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "name tidak boleh kosong")
			}
			next.Name = name
		}
		if req.BaseURL != nil {
			cleanURL, err := normalizeConnectorBaseURL(*req.BaseURL)
			if err != nil {
				return pkg.NewAppError(http.StatusBadRequest, "INVALID_BASE_URL", err.Error())
			}
			next.BaseURL = cleanURL
		}
		if req.AuthType != nil {
			at := strings.ToUpper(strings.TrimSpace(*req.AuthType))
			if !isValidAuthType(at) {
				return pkg.NewAppError(http.StatusBadRequest, "INVALID_AUTH_TYPE", "auth_type tidak valid")
			}
			next.AuthType = at
			if at == "NONE" && req.AuthConfig == nil {
				enc, err := pkg.EncryptAESGCM(s.encKey, `{}`)
				if err != nil {
					return err
				}
				next.authConfigEncrypted = enc
			}
		}
		if hasNonEmptyAuthConfig(req.AuthConfig) {
			authJSON, _ := json.Marshal(req.AuthConfig)
			enc, err := pkg.EncryptAESGCM(s.encKey, string(authJSON))
			if err != nil {
				return err
			}
			next.authConfigEncrypted = enc
		}
		if len(req.EndpointsJSON) > 0 {
			next.EndpointsJSON = req.EndpointsJSON
		}
		if len(req.FieldMapping) > 0 {
			next.FieldMapping = req.FieldMapping
		}
		if req.SyncEnabled != nil {
			next.SyncEnabled = *req.SyncEnabled
		}
		if req.SyncCron != nil {
			cronVal := strings.TrimSpace(*req.SyncCron)
			if cronVal == "" {
				next.SyncCron = nil
			} else {
				next.SyncCron = &cronVal
			}
		}
		if req.IsActive != nil {
			next.IsActive = *req.IsActive
		}
		after, err := s.repo.UpdateConnector(ctx, tx, next)
		if err != nil {
			var pgErr *pgconn.PgError
			if errors.As(err, &pgErr) && pgErr.Code == "23505" {
				return pkg.WrapAppError(http.StatusConflict, "CONNECTOR_CODE_EXISTS", "Kode konektor sudah terdaftar pada tenant ini", err)
			}
			return err
		}
		auditReason := ""
		if req.IsActive != nil && before.IsActive != after.IsActive {
			if after.IsActive {
				auditReason = "Konektor diaktifkan"
			} else {
				auditReason = "Konektor dinonaktifkan"
			}
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "integration", "CONNECTOR_UPDATED", "sys_integration_connectors", id.String(), before, after, auditReason)); err != nil {
			return err
		}
		updated = after
		return nil
	})
	return updated, err
}

func (s *Service) DeleteConnector(ctx context.Context, id uuid.UUID) error {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	return pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetConnectorByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "CONNECTOR_NOT_FOUND", "Konektor integrasi tidak ditemukan")
		}
		if err := s.repo.DeleteConnector(ctx, tx, meta.TenantID, id); err != nil {
			return err
		}
		return aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "integration", "CONNECTOR_DELETED", "sys_integration_connectors", id.String(), before, nil, ""))
	})
}

func (s *Service) TestConnector(ctx context.Context, id uuid.UUID) (*ConnectorTestResponse, error) {
	c, err := s.GetConnector(ctx, id)
	if err != nil {
		return nil, err
	}
	targetURL := strings.TrimSpace(c.BaseURL)
	hasCustomHealth := false
	if len(c.EndpointsJSON) > 0 {
		var ep map[string]any
		if json.Unmarshal(c.EndpointsJSON, &ep) == nil {
			if hp, ok := ep["health"].(string); ok && strings.TrimSpace(hp) != "" {
				targetURL = joinConnectorURL(targetURL, hp)
				hasCustomHealth = true
			}
		}
	}

	var authMap map[string]any
	if dec, decErr := pkg.DecryptAESGCM(s.encKey, c.authConfigEncrypted); decErr == nil {
		_ = json.Unmarshal([]byte(dec), &authMap)
	}

	client := &http.Client{Timeout: 8 * time.Second}
	doProbe := func(probeURL string) (int, int64, error) {
		req, reqErr := http.NewRequestWithContext(ctx, http.MethodGet, probeURL, nil)
		if reqErr != nil {
			return 0, 0, reqErr
		}
		if authMap != nil {
			applyAuthHeaders(req, c.AuthType, authMap)
		}
		start := time.Now()
		resp, doErr := client.Do(req)
		latency := time.Since(start).Milliseconds()
		if doErr != nil {
			return 0, latency, doErr
		}
		defer resp.Body.Close()
		return resp.StatusCode, latency, nil
	}

	statusCode, latency, probeErr := doProbe(targetURL)
	if probeErr != nil {
		msg := "Gagal menghubungi endpoint: " + probeErr.Error()
		if strings.Contains(probeErr.Error(), "parse ") {
			msg = "URL tidak valid: " + probeErr.Error()
		}
		return &ConnectorTestResponse{
			Reachable: false,
			LatencyMS: latency,
			TestedURL: targetURL,
			Message:   msg,
		}, nil
	}

	// Fallback otomatis ke /health jika Base URL HRIS tidak melayani root path (HTTP 404).
	if statusCode == http.StatusNotFound && !hasCustomHealth && c.ConnectorType == "HRIS" && !strings.HasSuffix(strings.ToLower(targetURL), "/health") {
		healthURL := joinConnectorURL(targetURL, "/health")
		if hCode, hLat, hErr := doProbe(healthURL); hErr == nil && hCode >= 200 && hCode < 300 {
			statusCode = hCode
			latency = hLat
			targetURL = healthURL
		}
	}

	reachable := statusCode >= 200 && statusCode < 300
	msg := fmt.Sprintf("Endpoint merespons HTTP %d dalam %d ms (%s)", statusCode, latency, targetURL)
	switch statusCode {
	case http.StatusUnauthorized, http.StatusForbidden:
		msg = fmt.Sprintf("Autentikasi ditolak HTTP %d (%d ms) - periksa API Key/Token", statusCode, latency)
	case http.StatusNotFound:
		msg = fmt.Sprintf("Endpoint tidak ditemukan HTTP 404 (%d ms) pada %s - periksa Base URL", latency, targetURL)
	}
	return &ConnectorTestResponse{
		Reachable:  reachable,
		StatusCode: statusCode,
		LatencyMS:  latency,
		TestedURL:  targetURL,
		Message:    msg,
	}, nil
}

func (s *Service) DryRunConnector(ctx context.Context, id uuid.UUID, req DryRunRequest) ([]map[string]any, error) {
	c, err := s.GetConnector(ctx, id)
	if err != nil {
		return nil, err
	}
	mapping := req.FieldMapping
	if len(mapping) == 0 && len(c.FieldMapping) > 0 {
		_ = json.Unmarshal(c.FieldMapping, &mapping)
	}
	if len(mapping) == 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "MAPPING_EMPTY", "field_mapping_json belum dikonfigurasi")
	}
	samples := req.SamplePayload
	if len(samples) > 5 {
		samples = samples[:5]
	}
	preview := make([]map[string]any, 0, len(samples))
	for _, row := range samples {
		mapped := make(map[string]any, len(mapping))
		for targetField, sourcePath := range mapping {
			mapped[targetField] = lookupDotPath(row, sourcePath)
		}
		preview = append(preview, mapped)
	}
	return preview, nil
}

func (s *Service) SyncConnector(ctx context.Context, id uuid.UUID, req SyncRequest) (*Connector, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var updated *Connector
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		c, err := s.repo.GetConnectorByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if c == nil {
			return pkg.NewAppError(http.StatusNotFound, "CONNECTOR_NOT_FOUND", "Konektor integrasi tidak ditemukan")
		}
		if !c.IsActive {
			return pkg.NewAppError(http.StatusConflict, "CONNECTOR_INACTIVE", "Konektor sedang nonaktif")
		}

		mapping := map[string]string{}
		_ = json.Unmarshal(c.FieldMapping, &mapping)
		createdCount, updatedCount, failedCount := 0, 0, 0

		if c.ConnectorType == "HRIS" && len(req.Records) > 0 {
			for _, rec := range req.Records {
				empID := pickString(rec, mapping, "employee_id")
				fullName := pickString(rec, mapping, "full_name")
				email := pickString(rec, mapping, "email")
				dept := pickString(rec, mapping, "department")
				status := strings.ToUpper(pickString(rec, mapping, "status"))
				if empID == "" || fullName == "" || email == "" {
					failedCount++
					continue
				}
				isNew, err := s.repo.UpsertSyncedEmployee(ctx, tx, meta.TenantID, empID, fullName, email, dept, status)
				if err != nil {
					failedCount++
					continue
				}
				if isNew {
					createdCount++
				} else {
					updatedCount++
				}
			}
		}

		syncStatus := "SUCCESS"
		if failedCount > 0 && (createdCount > 0 || updatedCount > 0) {
			syncStatus = "PARTIAL"
		} else if failedCount > 0 {
			syncStatus = "FAILED"
		}
		summary := map[string]any{
			"created": createdCount,
			"updated": updatedCount,
			"failed":  failedCount,
			"total":   len(req.Records),
		}
		after, err := s.repo.UpdateConnectorSyncResult(ctx, tx, meta.TenantID, id, syncStatus, summary)
		if err != nil {
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "integration", "CONNECTOR_SYNC_EXECUTED", "sys_integration_connectors", id.String(), nil, summary, syncStatus)); err != nil {
			return err
		}
		updated = after
		return nil
	})
	return updated, err
}

// ---------- Webhooks ----------

func (s *Service) ListWebhooks(ctx context.Context, direction string, isActive *bool) ([]Webhook, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var out []Webhook
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, err := s.repo.ListWebhooks(ctx, tx, meta.TenantID, strings.ToUpper(strings.TrimSpace(direction)), isActive)
		if err != nil {
			return err
		}
		out = rows
		return nil
	})
	return out, err
}

func (s *Service) GetWebhook(ctx context.Context, id uuid.UUID) (*Webhook, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var out *Webhook
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		w, err := s.repo.GetWebhookByID(ctx, tx, meta.TenantID, id, false)
		if err != nil {
			return err
		}
		if w == nil {
			return pkg.NewAppError(http.StatusNotFound, "WEBHOOK_NOT_FOUND", "Konfigurasi webhook tidak ditemukan")
		}
		out = w
		return nil
	})
	return out, err
}

func (s *Service) CreateWebhook(ctx context.Context, req CreateWebhookRequest) (*CreateWebhookResponse, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	req.Direction = strings.ToUpper(strings.TrimSpace(req.Direction))
	req.Name = strings.TrimSpace(req.Name)
	if req.Direction != "INBOUND" && req.Direction != "OUTBOUND" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_DIRECTION", "direction harus INBOUND atau OUTBOUND")
	}
	if req.Name == "" || len(req.Events) == 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "name dan minimal 1 events wajib diisi")
	}
	if req.Direction == "OUTBOUND" && (req.TargetURL == nil || strings.TrimSpace(*req.TargetURL) == "") {
		return nil, pkg.NewAppError(http.StatusBadRequest, "TARGET_URL_REQUIRED", "target_url wajib diisi untuk webhook OUTBOUND")
	}

	plainSecret, err := pkg.GenerateRandomToken("whsec_", 24)
	if err != nil {
		return nil, err
	}
	secretEnc, err := pkg.EncryptAESGCM(s.encKey, plainSecret)
	if err != nil {
		return nil, err
	}

	var customHdrEnc *string
	if len(req.CustomHeaders) > 0 {
		rawHdr, _ := json.Marshal(req.CustomHeaders)
		enc, err := pkg.EncryptAESGCM(s.encKey, string(rawHdr))
		if err != nil {
			return nil, err
		}
		customHdrEnc = &enc
	}

	var endpointToken *string
	if req.Direction == "INBOUND" {
		tenantHex := strings.ReplaceAll(meta.TenantID.String(), "-", "")
		tok, err := pkg.GenerateRandomToken("whin_"+tenantHex+"_", 12)
		if err != nil {
			return nil, err
		}
		endpointToken = &tok
	}

	timeoutMS := req.TimeoutMS
	if timeoutMS <= 0 {
		timeoutMS = 10000
	}
	maxRetries := req.MaxRetries
	if maxRetries <= 0 {
		maxRetries = 5
	}
	isActive := true
	if req.IsActive != nil {
		isActive = *req.IsActive
	}

	var resp *CreateWebhookResponse
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		w, err := s.repo.CreateWebhook(ctx, tx, meta.TenantID, req, endpointToken, customHdrEnc, secretEnc, timeoutMS, maxRetries, isActive)
		if err != nil {
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "integration", "WEBHOOK_CREATED", "sys_webhooks", w.ID.String(), nil, w, req.Name)); err != nil {
			return err
		}
		resp = &CreateWebhookResponse{
			Webhook:       w,
			SigningSecret: plainSecret,
		}
		return nil
	})
	return resp, err
}

func (s *Service) UpdateWebhook(ctx context.Context, id uuid.UUID, req UpdateWebhookRequest) (*Webhook, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var updated *Webhook
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetWebhookByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "WEBHOOK_NOT_FOUND", "Konfigurasi webhook tidak ditemukan")
		}
		next := *before
		if req.Name != nil {
			next.Name = strings.TrimSpace(*req.Name)
		}
		if req.TargetURL != nil {
			next.TargetURL = req.TargetURL
		}
		if req.Events != nil {
			next.Events = req.Events
		}
		if len(req.ScopeFilterJSON) > 0 {
			next.ScopeFilterJSON = req.ScopeFilterJSON
		}
		if req.CustomHeaders != nil {
			rawHdr, _ := json.Marshal(req.CustomHeaders)
			enc, err := pkg.EncryptAESGCM(s.encKey, string(rawHdr))
			if err != nil {
				return err
			}
			next.customHeadersEncrypted = &enc
		}
		if req.TimeoutMS != nil && *req.TimeoutMS > 0 {
			next.TimeoutMS = *req.TimeoutMS
		}
		if req.MaxRetries != nil && *req.MaxRetries > 0 {
			next.MaxRetries = *req.MaxRetries
		}
		if req.IsActive != nil {
			next.IsActive = *req.IsActive
		}
		after, err := s.repo.UpdateWebhook(ctx, tx, next)
		if err != nil {
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "integration", "WEBHOOK_UPDATED", "sys_webhooks", id.String(), before, after, "")); err != nil {
			return err
		}
		updated = after
		return nil
	})
	return updated, err
}

func (s *Service) DeleteWebhook(ctx context.Context, id uuid.UUID) error {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	return pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetWebhookByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "WEBHOOK_NOT_FOUND", "Konfigurasi webhook tidak ditemukan")
		}
		if err := s.repo.DeleteWebhook(ctx, tx, meta.TenantID, id); err != nil {
			return err
		}
		return aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "integration", "WEBHOOK_DELETED", "sys_webhooks", id.String(), before, nil, ""))
	})
}

func (s *Service) RotateWebhookSecret(ctx context.Context, id uuid.UUID, graceHours int) (*RotateSecretResponse, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if graceHours <= 0 {
		graceHours = 24
	}
	if graceHours > 168 {
		graceHours = 168
	}
	newSecret, err := pkg.GenerateRandomToken("whsec_", 24)
	if err != nil {
		return nil, err
	}
	newEnc, err := pkg.EncryptAESGCM(s.encKey, newSecret)
	if err != nil {
		return nil, err
	}
	graceUntil := time.Now().UTC().Add(time.Duration(graceHours) * time.Hour)

	var resp *RotateSecretResponse
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetWebhookByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "WEBHOOK_NOT_FOUND", "Konfigurasi webhook tidak ditemukan")
		}
		after, err := s.repo.RotateWebhookSecret(ctx, tx, meta.TenantID, id, before.signingSecretEncrypted, newEnc, graceUntil)
		if err != nil {
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "integration", "WEBHOOK_SECRET_ROTATED", "sys_webhooks", id.String(), before, after, fmt.Sprintf("Grace period %d jam", graceHours))); err != nil {
			return err
		}
		resp = &RotateSecretResponse{
			Webhook:          after,
			SigningSecret:    newSecret,
			SecretGraceUntil: graceUntil,
		}
		return nil
	})
	return resp, err
}

func (s *Service) TestWebhook(ctx context.Context, id uuid.UUID, req TestWebhookRequest) (*WebhookDelivery, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	eventName := strings.TrimSpace(req.EventName)
	if eventName == "" {
		eventName = "system.ping"
	}
	payload := req.Payload
	if payload == nil {
		payload = map[string]any{"event": eventName, "timestamp": time.Now().UTC().Format(time.RFC3339), "tenant_id": meta.TenantID.String()}
	}
	rawPayload, _ := json.Marshal(payload)

	var delID uuid.UUID
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		w, err := s.repo.GetWebhookByID(ctx, tx, meta.TenantID, id, false)
		if err != nil {
			return err
		}
		if w == nil {
			return pkg.NewAppError(http.StatusNotFound, "WEBHOOK_NOT_FOUND", "Konfigurasi webhook tidak ditemukan")
		}
		if w.Direction != "OUTBOUND" {
			return pkg.NewAppError(http.StatusBadRequest, "INVALID_DIRECTION", "Test event hanya berlaku untuk webhook OUTBOUND")
		}
		idemKey, _ := pkg.GenerateRandomToken("test_", 12)
		del, _, err := s.repo.CreateDelivery(ctx, tx, meta.TenantID, id, "OUTBOUND", eventName, idemKey, json.RawMessage(`{}`), rawPayload, "PENDING")
		if err != nil {
			return err
		}
		delID = del.ID
		return nil
	})
	if err != nil {
		return nil, err
	}
	return s.dispatcher.DeliverByID(ctx, meta.TenantID, delID)
}

// HandleInbound processes dynamic inbound webhook calls with HMAC verification & idempotency.
func (s *Service) HandleInbound(ctx context.Context, endpointToken, signatureHeader, idempotencyKey string, tenantHeader *uuid.UUID, body []byte) (map[string]any, error) {
	tenantID := uuid.Nil
	if strings.HasPrefix(endpointToken, "whin_") && len(endpointToken) >= 37 {
		hexID := endpointToken[5:37]
		formatted := fmt.Sprintf("%s-%s-%s-%s-%s", hexID[0:8], hexID[8:12], hexID[12:16], hexID[16:20], hexID[20:32])
		if parsed, err := uuid.Parse(formatted); err == nil {
			tenantID = parsed
		}
	}
	if tenantID == uuid.Nil && tenantHeader != nil {
		tenantID = *tenantHeader
	}
	if tenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_WEBHOOK_TOKEN", "Token webhook inbound tidak valid atau header X-Tenant-ID diperlukan")
	}

	if strings.TrimSpace(idempotencyKey) == "" {
		idempotencyKey = pkg.HashTokenSHA256(string(body))
	}

	var result map[string]any
	err := pkg.WithTenantTx(ctx, s.pool, tenantID, func(tx pgx.Tx) error {
		hook, err := s.repo.GetWebhookByEndpointToken(ctx, tx, tenantID, endpointToken)
		if err != nil {
			return err
		}
		if hook == nil || !hook.IsActive {
			return pkg.NewAppError(http.StatusNotFound, "WEBHOOK_NOT_FOUND", "Endpoint webhook inbound tidak ditemukan atau nonaktif")
		}

		activeSecret, err := pkg.DecryptAESGCM(s.encKey, hook.signingSecretEncrypted)
		if err != nil {
			return err
		}
		valid := pkg.VerifyHMACSHA256(activeSecret, signatureHeader, body)
		if !valid && hook.previousSecretEncrypted != nil && hook.SecretGraceUntil != nil && time.Now().UTC().Before(*hook.SecretGraceUntil) {
			if prevSecret, pErr := pkg.DecryptAESGCM(s.encKey, *hook.previousSecretEncrypted); pErr == nil {
				valid = pkg.VerifyHMACSHA256(prevSecret, signatureHeader, body)
			}
		}
		if !valid {
			return pkg.NewAppError(http.StatusUnauthorized, "INVALID_SIGNATURE", "Signature HMAC-SHA256 webhook tidak valid")
		}

		var eventName = "inbound.event"
		var payloadMap map[string]any
		if json.Unmarshal(body, &payloadMap) == nil {
			if e, ok := payloadMap["event"].(string); ok && e != "" {
				eventName = e
			}
		}

		del, isDup, err := s.repo.CreateDelivery(ctx, tx, tenantID, hook.ID, "INBOUND", eventName, idempotencyKey, json.RawMessage(`{"X-Webhook-Signature":"[REDACTED]"}`), body, "DELIVERED")
		if err != nil {
			return err
		}
		if isDup {
			result = map[string]any{"status": "duplicate_ignored", "idempotency_key": idempotencyKey}
			return nil
		}
		code := 200
		msg := "ACCEPTED"
		_, _ = s.repo.UpdateDeliveryAttempt(ctx, tx, tenantID, del.ID, &code, &msg, 0, 1, "DELIVERED", nil, nil, true)
		result = map[string]any{"status": "accepted", "delivery_id": del.ID, "idempotency_key": idempotencyKey}
		return nil
	})
	return result, err
}

func (s *Service) ListDeliveries(ctx context.Context, webhookID uuid.UUID, f DeliveryFilter) ([]WebhookDelivery, pkg.ApiMeta, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.ApiMeta{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if f.Page <= 0 {
		f.Page = 1
	}
	if f.Limit <= 0 {
		f.Limit = 20
	} else if f.Limit > 200 {
		f.Limit = 200
	}
	var (
		items []WebhookDelivery
		total int
	)
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, count, err := s.repo.ListDeliveries(ctx, tx, meta.TenantID, webhookID, f)
		if err != nil {
			return err
		}
		items = rows
		total = count
		return nil
	})
	if err != nil {
		return nil, pkg.ApiMeta{}, err
	}
	return items, pkg.ApiMeta{Page: f.Page, Limit: f.Limit, Total: total}, nil
}

func (s *Service) GetDelivery(ctx context.Context, deliveryID uuid.UUID) (*WebhookDelivery, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var out *WebhookDelivery
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		d, err := s.repo.GetDeliveryByID(ctx, tx, meta.TenantID, deliveryID)
		if err != nil {
			return err
		}
		if d == nil {
			return pkg.NewAppError(http.StatusNotFound, "DELIVERY_NOT_FOUND", "Log pengiriman webhook tidak ditemukan")
		}
		out = d
		return nil
	})
	return out, err
}

func (s *Service) ReplayDelivery(ctx context.Context, deliveryID uuid.UUID) (*WebhookDelivery, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	updated, err := s.dispatcher.DeliverByID(ctx, meta.TenantID, deliveryID)
	if err != nil {
		return nil, err
	}
	_ = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		return aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "integration", "WEBHOOK_DELIVERY_REPLAYED", "sys_webhook_deliveries", deliveryID.String(), nil, updated, "Manual replay"))
	})
	return updated, nil
}

// ---------- Helpers ----------

// normalizeConnectorBaseURL membersihkan karakter kurung siku nyasar atau prefix ganda (mis. https://[http://...])
// dan memastikan skema http:// atau https:// serta host valid sebelum disimpan ke database.
func normalizeConnectorBaseURL(raw string) (string, error) {
	s := strings.TrimSpace(raw)
	s = strings.Trim(s, `"'`)
	if strings.HasPrefix(s, "[") && strings.HasSuffix(s, "]") {
		inner := strings.TrimSpace(s[1 : len(s)-1])
		lowerInner := strings.ToLower(inner)
		if strings.HasPrefix(lowerInner, "http://") || strings.HasPrefix(lowerInner, "https://") {
			s = inner
		}
	}

	for _, prefix := range []string{"https://", "http://"} {
		if strings.HasPrefix(strings.ToLower(s), prefix) {
			rest := strings.TrimSpace(s[len(prefix):])
			if strings.HasPrefix(rest, "[") && strings.HasSuffix(rest, "]") {
				candidate := strings.TrimSpace(rest[1 : len(rest)-1])
				lowerCand := strings.ToLower(candidate)
				if strings.HasPrefix(lowerCand, "http://") || strings.HasPrefix(lowerCand, "https://") {
					s = candidate
					break
				}
			}
			lowerRest := strings.ToLower(rest)
			if strings.HasPrefix(lowerRest, "http://") || strings.HasPrefix(lowerRest, "https://") {
				s = rest
				break
			}
		}
	}

	u, err := url.Parse(s)
	if err != nil {
		return "", fmt.Errorf("URL tidak valid: %w", err)
	}
	scheme := strings.ToLower(u.Scheme)
	if scheme != "http" && scheme != "https" {
		return "", fmt.Errorf("Base URL wajib diawali http:// atau https://")
	}
	if strings.TrimSpace(u.Host) == "" {
		return "", fmt.Errorf("Base URL wajib memiliki host yang valid (contoh: http://127.0.0.1:8081/api/v1/hris)")
	}
	return strings.TrimRight(u.String(), "/"), nil
}

func joinConnectorURL(baseURL, suffix string) string {
	b := strings.TrimRight(strings.TrimSpace(baseURL), "/")
	p := strings.TrimSpace(suffix)
	if p == "" {
		return b
	}
	lowerP := strings.ToLower(p)
	if strings.HasPrefix(lowerP, "http://") || strings.HasPrefix(lowerP, "https://") {
		return p
	}
	if !strings.HasPrefix(p, "/") {
		p = "/" + p
	}
	return b + p
}

func hasNonEmptyAuthConfig(cfg map[string]any) bool {
	if len(cfg) == 0 {
		return false
	}
	for _, v := range cfg {
		if v == nil {
			continue
		}
		if str, ok := v.(string); ok {
			trimmed := strings.TrimSpace(str)
			if trimmed == "" || trimmed == "********" {
				continue
			}
			return true
		}
		return true
	}
	return false
}

func isValidConnectorType(s string) bool {
	switch s {
	case "HRIS", "ERP", "WHATSAPP", "GPS_TRACKER", "SSO_OIDC":
		return true
	default:
		return false
	}
}

func isValidAuthType(s string) bool {
	switch s {
	case "NONE", "API_KEY", "BEARER", "BASIC", "OAUTH2_CLIENT":
		return true
	default:
		return false
	}
}

func applyAuthHeaders(req *http.Request, authType string, cfg map[string]any) {
	switch authType {
	case "API_KEY":
		headerName, _ := cfg["header_name"].(string)
		if headerName == "" {
			headerName = "X-API-Key"
		}
		if key, _ := cfg["api_key"].(string); key != "" {
			req.Header.Set(headerName, key)
		}
	case "BEARER":
		if tok, _ := cfg["token"].(string); tok != "" {
			req.Header.Set("Authorization", "Bearer "+tok)
		}
	case "BASIC":
		user, _ := cfg["username"].(string)
		pass, _ := cfg["password"].(string)
		if user != "" {
			req.SetBasicAuth(user, pass)
		}
	}
}

func lookupDotPath(data map[string]any, path string) any {
	parts := strings.Split(strings.TrimSpace(path), ".")
	var cur any = data
	for _, p := range parts {
		m, ok := cur.(map[string]any)
		if !ok {
			return nil
		}
		cur, ok = m[p]
		if !ok {
			return nil
		}
	}
	return cur
}

func pickString(row map[string]any, mapping map[string]string, target string) string {
	path := target
	if mapped, ok := mapping[target]; ok && strings.TrimSpace(mapped) != "" {
		path = mapped
	}
	if val := lookupDotPath(row, path); val != nil {
		return strings.TrimSpace(fmt.Sprint(val))
	}
	return ""
}
'@

Write-PatchedFile -RelPath "apps\web\src\app\settings\integrations\page.tsx" -Content @'
"use client";

import * as React from "react";
import {
  AlertCircle,
  CheckCircle2,
  Pencil,
  Play,
  PlugZap,
  Plus,
  Power,
  RefreshCw,
  Trash2,
} from "lucide-react";
import {
  ApiClientError,
  createConnector,
  deleteConnector,
  dryRunConnector,
  getConnectors,
  syncConnector,
  testConnector,
  updateConnector,
} from "@/lib/api";
import type { ConnectorTestResponse, IntegrationConnector } from "@/lib/types";
import { formatDateTimeID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { Textarea } from "@/components/ui/textarea";
import { RouteGuard, useRole } from "@/components/domain/RoleContext";

function sanitizeBaseUrlInput(raw: string): string {
  let s = raw.trim().replace(/^["']+|["']+$/g, "");
  if (s.startsWith("[") && s.endsWith("]")) {
    const inner = s.slice(1, -1).trim();
    if (/^https?:\/\//i.test(inner)) {
      s = inner;
    }
  }
  const dupMatch = s.match(/^https?:\/\/\[?(https?:\/\/.+?)\]?$/i);
  if (dupMatch && dupMatch[1]) {
    s = dupMatch[1].trim();
  }
  return s.replace(/\/+$/, "");
}

function IntegrationsContent() {
  const { can } = useRole();
  const canManage = can("action:manage_integrations");

  const [connectors, setConnectors] = React.useState<IntegrationConnector[]>([]);
  const [statusFilter, setStatusFilter] = React.useState<"ALL" | "ACTIVE" | "INACTIVE">("ALL");
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [successMsg, setSuccessMsg] = React.useState<string | null>(null);

  // Shared Create / Edit Connector Drawer
  const [formOpen, setFormOpen] = React.useState(false);
  const [editingConnector, setEditingConnector] =
    React.useState<IntegrationConnector | null>(null);
  const [code, setCode] = React.useState("");
  const [name, setName] = React.useState("");
  const [ctype, setCtype] =
    React.useState<IntegrationConnector["connector_type"]>("HRIS");
  const [baseUrl, setBaseUrl] = React.useState("");
  const [authType, setAuthType] =
    React.useState<IntegrationConnector["auth_type"]>("API_KEY");
  const [headerName, setHeaderName] = React.useState("X-API-Key");
  const [apiKeyVal, setApiKeyVal] = React.useState("");
  const [basicUser, setBasicUser] = React.useState("");
  const [basicPass, setBasicPass] = React.useState("");
  const [syncCron, setSyncCron] = React.useState("0 */6 * * *");
  const [syncEnabled, setSyncEnabled] = React.useState(true);
  const [isActive, setIsActive] = React.useState(true);
  const [saving, setSaving] = React.useState(false);

  // Quick Toggle Active / Inactive state
  const [togglingId, setTogglingId] = React.useState<string | null>(null);

  // Delete Confirmation Modal
  const [deleteTarget, setDeleteTarget] =
    React.useState<IntegrationConnector | null>(null);
  const [deleting, setDeleting] = React.useState(false);

  // Detail Drawer (3 Tabs)
  const [selected, setSelected] = React.useState<IntegrationConnector | null>(
    null
  );
  const [drawerTab, setDrawerTab] = React.useState<"auth" | "mapping" | "sync">(
    "auth"
  );
  const [testing, setTesting] = React.useState(false);
  const [testResult, setTestResult] =
    React.useState<ConnectorTestResponse | null>(null);
  const [mappingText, setMappingText] = React.useState(
    '{\n  "employee_id": "employee_id",\n  "full_name": "full_name",\n  "email": "email",\n  "department": "emp_departemen",\n  "status": "normalized_status"\n}'
  );
  const [sampleText, setSampleText] = React.useState(
    '[\n  { "employee_id": "1.05.0028", "full_name": "Enjang Mida", "email": "emp-99@hris.local", "emp_departemen": "General Affairs", "normalized_status": "ACTIVE" }\n]'
  );
  const [dryRunResult, setDryRunResult] = React.useState<Array<
    Record<string, unknown>
  > | null>(null);
  const [mappingSaving, setMappingSaving] = React.useState(false);
  const [syncing, setSyncing] = React.useState(false);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const list = await getConnectors();
      setConnectors(list);
      setSelected((prev) =>
        prev ? list.find((item) => item.id === prev.id) ?? null : null
      );
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal memuat konektor integrasi."
      );
    } finally {
      setLoading(false);
    }
  }, []);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  const activeCount = React.useMemo(
    () => connectors.filter((c) => c.is_active).length,
    [connectors]
  );
  const inactiveCount = connectors.length - activeCount;

  const filteredConnectors = React.useMemo(() => {
    if (statusFilter === "ACTIVE") return connectors.filter((c) => c.is_active);
    if (statusFilter === "INACTIVE") return connectors.filter((c) => !c.is_active);
    return connectors;
  }, [connectors, statusFilter]);

  const openCreateModal = () => {
    setEditingConnector(null);
    setCode("");
    setName("");
    setCtype("HRIS");
    setBaseUrl("");
    setAuthType("API_KEY");
    setHeaderName("X-API-Key");
    setApiKeyVal("");
    setBasicUser("");
    setBasicPass("");
    setSyncCron("0 */6 * * *");
    setSyncEnabled(true);
    setIsActive(true);
    setErrorMsg(null);
    setFormOpen(true);
  };

  const openEditModal = (c: IntegrationConnector) => {
    setEditingConnector(c);
    setCode(c.code);
    setName(c.name);
    setCtype(c.connector_type);
    setBaseUrl(sanitizeBaseUrlInput(c.base_url));
    setAuthType(c.auth_type);
    setHeaderName("X-API-Key");
    setApiKeyVal("");
    setBasicUser("");
    setBasicPass("");
    setSyncCron(c.sync_cron || "0 */6 * * *");
    setSyncEnabled(c.sync_enabled);
    setIsActive(c.is_active);
    setErrorMsg(null);
    setFormOpen(true);
  };

  const buildAuthConfig = (isEdit: boolean): Record<string, unknown> | undefined => {
    if (authType === "NONE") {
      return {};
    }
    if (authType === "API_KEY") {
      const key = apiKeyVal.trim();
      if (!key) {
        return isEdit ? undefined : {};
      }
      return {
        header_name: headerName.trim() || "X-API-Key",
        api_key: key,
      };
    }
    if (authType === "BEARER") {
      const tok = apiKeyVal.trim();
      if (!tok) {
        return isEdit ? undefined : {};
      }
      return { token: tok };
    }
    if (authType === "BASIC") {
      const u = basicUser.trim();
      const p = basicPass;
      if (!u && !p) {
        return isEdit ? undefined : {};
      }
      return { username: u, password: p };
    }
    if (authType === "OAUTH2_CLIENT") {
      const tok = apiKeyVal.trim();
      if (!tok) {
        return isEdit ? undefined : {};
      }
      return { client_secret: tok };
    }
    return isEdit ? undefined : {};
  };

  const handleSaveConnector = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaving(true);
    setErrorMsg(null);
    setSuccessMsg(null);

    const cleanedUrl = sanitizeBaseUrlInput(baseUrl);
    if (!/^https?:\/\/[^/\s]+/i.test(cleanedUrl)) {
      setErrorMsg(
        "Base URL tidak valid. Gunakan awalan http:// atau https:// tanpa tanda kurung siku (contoh: http://127.0.0.1:8081/api/v1/hris)."
      );
      setSaving(false);
      return;
    }

    try {
      if (editingConnector) {
        const payload: Record<string, unknown> = {
          code: code.trim().toUpperCase(),
          name: name.trim(),
          connector_type: ctype,
          base_url: cleanedUrl,
          auth_type: authType,
          sync_enabled: syncEnabled,
          sync_cron: syncCron.trim() || "0 */6 * * *",
          is_active: isActive,
        };
        const authCfg = buildAuthConfig(true);
        if (authCfg !== undefined) {
          payload.auth_config = authCfg;
        }
        const updated = await updateConnector(editingConnector.id, payload);
        setFormOpen(false);
        setEditingConnector(null);
        setTestResult(null);
        if (selected?.id === updated.id) {
          setSelected(updated);
        }
        setSuccessMsg(`Konektor "${updated.name}" berhasil diperbarui.`);
      } else {
        const created = await createConnector({
          code: code.trim().toUpperCase(),
          name: name.trim(),
          connector_type: ctype,
          base_url: cleanedUrl,
          auth_type: authType,
          auth_config: buildAuthConfig(false) ?? {},
          sync_enabled: syncEnabled,
          sync_cron: syncCron.trim() || "0 */6 * * *",
        });
        setFormOpen(false);
        setSuccessMsg(`Konektor "${created.name}" berhasil ditambahkan.`);
      }
      await loadData();
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal menyimpan konektor."
      );
    } finally {
      setSaving(false);
    }
  };

  const handleToggleActive = async (c: IntegrationConnector) => {
    setTogglingId(c.id);
    setErrorMsg(null);
    setSuccessMsg(null);
    const nextActive = !c.is_active;
    try {
      const updated = await updateConnector(c.id, { is_active: nextActive });
      setConnectors((prev) =>
        prev.map((item) => (item.id === updated.id ? updated : item))
      );
      if (selected?.id === updated.id) {
        setSelected(updated);
      }
      setSuccessMsg(
        nextActive
          ? `Konektor "${updated.name}" berhasil diaktifkan.`
          : `Konektor "${updated.name}" berhasil dinonaktifkan.`
      );
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal mengubah status aktif konektor."
      );
    } finally {
      setTogglingId(null);
    }
  };

  const handleConfirmDelete = async () => {
    if (!deleteTarget) return;
    setDeleting(true);
    setErrorMsg(null);
    setSuccessMsg(null);
    try {
      const removedName = deleteTarget.name;
      const removedId = deleteTarget.id;
      await deleteConnector(removedId);
      setDeleteTarget(null);
      if (selected?.id === removedId) {
        setSelected(null);
      }
      setSuccessMsg(`Konektor "${removedName}" berhasil dihapus.`);
      await loadData();
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal menghapus konektor."
      );
    } finally {
      setDeleting(false);
    }
  };

  const handleTestConnection = async () => {
    if (!selected) return;
    setTesting(true);
    setErrorMsg(null);
    try {
      const res = await testConnector(selected.id);
      setTestResult(res);
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal menjalankan Test Connection."
      );
    } finally {
      setTesting(false);
    }
  };

  const handleDryRun = async () => {
    if (!selected) return;
    setErrorMsg(null);
    try {
      const mapping = JSON.parse(mappingText) as Record<string, string>;
      const sample = JSON.parse(sampleText) as Array<Record<string, unknown>>;
      const preview = await dryRunConnector(selected.id, {
        sample_payload: sample,
        field_mapping_json: mapping,
      });
      setDryRunResult(preview);
    } catch (err) {
      setErrorMsg(
        err instanceof Error ? err.message : "Format JSON tidak valid."
      );
    }
  };

  const handleSaveMapping = async () => {
    if (!selected) return;
    setMappingSaving(true);
    setErrorMsg(null);
    setSuccessMsg(null);
    try {
      const mapping = JSON.parse(mappingText) as Record<string, string>;
      const updated = await updateConnector(selected.id, {
        field_mapping_json: mapping,
      });
      setSelected(updated);
      setSuccessMsg("Field mapping berhasil disimpan.");
      await loadData();
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : err instanceof Error
            ? err.message
            : "Gagal menyimpan field mapping."
      );
    } finally {
      setMappingSaving(false);
    }
  };

  const handleSyncNow = async () => {
    if (!selected) return;
    setSyncing(true);
    setErrorMsg(null);
    setSuccessMsg(null);
    try {
      const updated = await syncConnector(selected.id, []);
      setSelected(updated);
      setSuccessMsg(`Sinkronisasi "${updated.name}" selesai diproses.`);
      await loadData();
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal menjalankan sinkronisasi konektor."
      );
    } finally {
      setSyncing(false);
    }
  };

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-xl font-semibold text-foreground">
            Integration Hub (HRIS, ERP, WA & GPS)
          </h1>
          <p className="text-sm text-muted-foreground">
            Kredensial terenkripsi AES-256-GCM, Test Connection, Dynamic Field Mapping + Dry-Run Preview.
          </p>
        </div>
        <div className="flex items-center gap-2">
          <Button
            variant="outline"
            size="sm"
            onClick={loadData}
            disabled={loading}
          >
            <RefreshCw
              className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`}
            />
            Muat Ulang
          </Button>
          {canManage && (
            <Button variant="accent" size="sm" onClick={openCreateModal}>
              <Plus className="h-3.5 w-3.5" />
              Tambah Konektor
            </Button>
          )}
        </div>
      </div>

      {/* Filter Status Cepat */}
      {connectors.length > 0 && (
        <div className="flex flex-wrap items-center gap-1.5">
          <Button
            type="button"
            size="sm"
            variant={statusFilter === "ALL" ? "default" : "outline"}
            onClick={() => setStatusFilter("ALL")}
            className="h-7 px-2.5 text-xs tabular-nums"
          >
            Semua ({connectors.length})
          </Button>
          <Button
            type="button"
            size="sm"
            variant={statusFilter === "ACTIVE" ? "default" : "outline"}
            onClick={() => setStatusFilter("ACTIVE")}
            className="h-7 px-2.5 text-xs tabular-nums"
          >
            Aktif ({activeCount})
          </Button>
          <Button
            type="button"
            size="sm"
            variant={statusFilter === "INACTIVE" ? "default" : "outline"}
            onClick={() => setStatusFilter("INACTIVE")}
            className="h-7 px-2.5 text-xs tabular-nums"
          >
            Nonaktif ({inactiveCount})
          </Button>
        </div>
      )}

      {successMsg && (
        <div className="flex items-start gap-2 rounded-md border border-status-available/30 bg-status-available-soft px-3.5 py-2.5 text-sm text-status-available">
          <CheckCircle2 className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{successMsg}</span>
        </div>
      )}

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-md border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      {loading ? (
        <div className="grid grid-cols-1 gap-4 md:grid-cols-2 lg:grid-cols-3">
          {[1, 2, 3].map((i) => (
            <div
              key={i}
              className="h-44 animate-pulse rounded-lg bg-secondary"
            />
          ))}
        </div>
      ) : filteredConnectors.length === 0 ? (
        <Card className="p-10 text-center space-y-2">
          <PlugZap className="mx-auto h-7 w-7 text-muted-subtle" />
          <p className="text-sm text-muted-foreground">
            {connectors.length === 0
              ? "Belum ada konektor integrasi eksternal."
              : "Tidak ada konektor pada filter status ini."}
          </p>
          {connectors.length === 0 && canManage && (
            <Button size="sm" variant="outline" onClick={openCreateModal}>
              Tambah Konektor Pertama
            </Button>
          )}
        </Card>
      ) : (
        <div className="grid grid-cols-1 gap-4 md:grid-cols-2 lg:grid-cols-3">
          {filteredConnectors.map((c) => {
            const isToggling = togglingId === c.id;
            return (
              <Card
                key={c.id}
                className={`cursor-pointer hover:bg-secondary/30 transition-colors ${
                  c.is_active ? "" : "opacity-80 border-dashed"
                }`}
                onClick={() => {
                  setSelected(c);
                  setDrawerTab("auth");
                  setTestResult(null);
                  setDryRunResult(null);
                  if (Object.keys(c.field_mapping_json || {}).length > 0) {
                    setMappingText(
                      JSON.stringify(c.field_mapping_json, null, 2)
                    );
                  }
                }}
              >
                <CardHeader className="pb-2 flex flex-row items-start justify-between space-y-0 gap-2">
                  <div className="min-w-0">
                    <CardTitle className="text-sm truncate">{c.name}</CardTitle>
                    <p className="font-mono text-[11px] text-muted-foreground">
                      {c.code} &middot; {c.connector_type}
                    </p>
                  </div>
                  <StatusBadge
                    status={
                      c.is_active
                        ? c.last_sync_status || "CONNECTED"
                        : "INACTIVE"
                    }
                  />
                </CardHeader>
                <CardContent className="space-y-3 text-xs text-muted-foreground">
                  <p className="font-mono truncate" title={c.base_url}>
                    {c.base_url}
                  </p>
                  <p className="tabular-nums truncate">
                    Sync terakhir:{" "}
                    {c.last_sync_at
                      ? formatDateTimeID(c.last_sync_at)
                      : "Belum pernah"}
                  </p>
                  {canManage && (
                    <div
                      className="flex flex-wrap items-center justify-between gap-1.5 pt-2 border-t border-border/60"
                      onClick={(e) => e.stopPropagation()}
                    >
                      <Button
                        type="button"
                        variant="outline"
                        size="sm"
                        className={`h-7 px-2.5 text-xs ${
                          c.is_active
                            ? "text-muted-foreground hover:text-foreground"
                            : "border-status-available/40 text-status-available hover:bg-status-available-soft"
                        }`}
                        disabled={isToggling}
                        onClick={() => handleToggleActive(c)}
                        title={
                          c.is_active
                            ? "Nonaktifkan konektor"
                            : "Aktifkan konektor"
                        }
                      >
                        <Power className="h-3.5 w-3.5" />
                        {isToggling
                          ? "Memproses..."
                          : c.is_active
                            ? "Nonaktifkan"
                            : "Aktifkan"}
                      </Button>

                      <div className="flex items-center gap-1">
                        <Button
                          type="button"
                          variant="ghost"
                          size="sm"
                          className="h-7 px-2 text-xs"
                          onClick={() => openEditModal(c)}
                          title="Edit konektor"
                        >
                          <Pencil className="h-3.5 w-3.5" />
                          Edit
                        </Button>
                        <Button
                          type="button"
                          variant="ghost"
                          size="sm"
                          className="h-7 px-2 text-xs text-status-overdue hover:text-status-overdue hover:bg-status-overdue-soft"
                          onClick={() => setDeleteTarget(c)}
                          title="Hapus konektor"
                        >
                          <Trash2 className="h-3.5 w-3.5" />
                          Hapus
                        </Button>
                      </div>
                    </div>
                  )}
                </CardContent>
              </Card>
            );
          })}
        </div>
      )}

      {/* Detail Drawer (3 Tabs) */}
      <DrawerModal
        open={Boolean(selected)}
        onClose={() => setSelected(null)}
        title={selected ? `${selected.name} (${selected.code})` : ""}
        description={selected?.base_url}
        size="xl"
      >
        {selected && (
          <div className="space-y-4">
            <div className="flex flex-wrap items-center justify-between gap-2 border-b border-border pb-2">
              <div className="flex gap-1.5">
                <Button
                  size="sm"
                  variant={drawerTab === "auth" ? "default" : "ghost"}
                  onClick={() => setDrawerTab("auth")}
                >
                  Koneksi & Auth
                </Button>
                <Button
                  size="sm"
                  variant={drawerTab === "mapping" ? "default" : "ghost"}
                  onClick={() => setDrawerTab("mapping")}
                >
                  Field Mapping & Dry-Run
                </Button>
                <Button
                  size="sm"
                  variant={drawerTab === "sync" ? "default" : "ghost"}
                  onClick={() => setDrawerTab("sync")}
                >
                  Jadwal & Sync
                </Button>
              </div>
              {canManage && (
                <div className="flex flex-wrap items-center gap-1.5">
                  <Button
                    size="sm"
                    variant="outline"
                    disabled={togglingId === selected.id}
                    className={
                      selected.is_active
                        ? ""
                        : "border-status-available/40 text-status-available hover:bg-status-available-soft"
                    }
                    onClick={() => handleToggleActive(selected)}
                  >
                    <Power className="h-3.5 w-3.5" />
                    {togglingId === selected.id
                      ? "Memproses..."
                      : selected.is_active
                        ? "Nonaktifkan"
                        : "Aktifkan"}
                  </Button>
                  <Button
                    size="sm"
                    variant="outline"
                    onClick={() => openEditModal(selected)}
                  >
                    <Pencil className="h-3.5 w-3.5" />
                    Edit
                  </Button>
                  <Button
                    size="sm"
                    variant="outline"
                    className="border-status-overdue/30 text-status-overdue hover:bg-status-overdue-soft hover:text-status-overdue"
                    onClick={() => setDeleteTarget(selected)}
                  >
                    <Trash2 className="h-3.5 w-3.5" />
                    Hapus
                  </Button>
                </div>
              )}
            </div>

            {!selected.is_active && (
              <div className="flex items-start gap-2 rounded-md border border-border bg-secondary/50 px-3 py-2 text-xs text-muted-foreground">
                <AlertCircle className="mt-0.5 h-3.5 w-3.5 shrink-0" />
                <span>
                  Konektor ini sedang <strong>Nonaktif</strong>. Sinkronisasi otomatis dan Sync Now dinonaktifkan sampai konektor diaktifkan kembali.
                </span>
              </div>
            )}

            {drawerTab === "auth" && (
              <div className="space-y-4 text-sm">
                <div className="grid grid-cols-1 sm:grid-cols-2 gap-3 rounded-md border border-border bg-secondary/40 p-3 text-xs">
                  <div className="sm:col-span-2">
                    <p className="text-muted-foreground">Base URL</p>
                    <p className="font-mono font-semibold break-all">
                      {selected.base_url}
                    </p>
                  </div>
                  <div>
                    <p className="text-muted-foreground">Status Konektor</p>
                    <div className="mt-1">
                      <StatusBadge
                        status={selected.is_active ? "ACTIVE" : "INACTIVE"}
                      />
                    </div>
                  </div>
                  <div>
                    <p className="text-muted-foreground">Tipe Auth</p>
                    <p className="font-mono font-semibold">
                      {selected.auth_type}
                    </p>
                  </div>
                  <div className="sm:col-span-2">
                    <p className="text-muted-foreground">
                      Kredensial (Masked)
                    </p>
                    <p className="font-mono font-semibold">
                      {selected.auth_config_mask}
                    </p>
                  </div>
                </div>
                <Button
                  size="sm"
                  variant="accent"
                  onClick={handleTestConnection}
                  disabled={testing}
                >
                  <Play className="h-3.5 w-3.5" />
                  {testing ? "Menguji..." : "Test Connection"}
                </Button>
                {testResult && (
                  <div
                    className={`rounded-md border p-3 text-xs tabular-nums ${
                      testResult.reachable
                        ? "border-status-available/30 bg-status-available-soft text-status-available"
                        : "border-status-overdue/30 bg-status-overdue-soft text-status-overdue"
                    }`}
                  >
                    <p className="font-semibold flex items-center gap-1.5">
                      {testResult.reachable ? (
                        <CheckCircle2 className="h-4 w-4 shrink-0" />
                      ) : (
                        <AlertCircle className="h-4 w-4 shrink-0" />
                      )}
                      <span>{testResult.message}</span>
                    </p>
                  </div>
                )}
              </div>
            )}

            {drawerTab === "mapping" && (
              <div className="space-y-3 text-xs">
                <div className="space-y-1">
                  <Label>
                    field_mapping_json (Target -&gt; Source Dot-Path)
                  </Label>
                  <Textarea
                    value={mappingText}
                    onChange={(e) => setMappingText(e.target.value)}
                    className="font-mono text-xs min-h-[120px]"
                  />
                </div>
                <div className="space-y-1">
                  <Label>Sample Payload JSON (Maks. 5 Baris)</Label>
                  <Textarea
                    value={sampleText}
                    onChange={(e) => setSampleText(e.target.value)}
                    className="font-mono text-xs min-h-[100px]"
                  />
                </div>
                <div className="flex gap-2">
                  <Button size="sm" variant="outline" onClick={handleDryRun}>
                    Dry-Run Preview
                  </Button>
                  {canManage && (
                    <Button
                      size="sm"
                      variant="accent"
                      onClick={handleSaveMapping}
                      disabled={mappingSaving}
                    >
                      {mappingSaving ? "Menyimpan..." : "Simpan Mapping"}
                    </Button>
                  )}
                </div>
                {dryRunResult && (
                  <pre className="max-h-48 overflow-auto rounded-md border border-border bg-secondary/40 p-3 font-mono text-[11px]">
                    {JSON.stringify(dryRunResult, null, 2)}
                  </pre>
                )}
              </div>
            )}

            {drawerTab === "sync" && (
              <div className="space-y-3 text-xs">
                <p className="text-muted-foreground">
                  Cron Schedule:{" "}
                  <span className="font-mono font-semibold text-foreground">
                    {selected.sync_cron || "0 */6 * * *"}
                  </span>
                </p>
                <p className="text-muted-foreground">
                  Summary Terakhir:{" "}
                  <span className="font-mono">
                    {JSON.stringify(selected.last_sync_summary)}
                  </span>
                </p>
                <Button
                  size="sm"
                  variant="accent"
                  onClick={handleSyncNow}
                  disabled={syncing || !selected.is_active}
                  title={
                    !selected.is_active
                      ? "Aktifkan konektor terlebih dahulu untuk menjalankan Sync Now"
                      : undefined
                  }
                >
                  <RefreshCw
                    className={`h-3.5 w-3.5 ${syncing ? "animate-spin" : ""}`}
                  />
                  {syncing ? "Menyinkronkan..." : "Sync Now"}
                </Button>
              </div>
            )}
          </div>
        )}
      </DrawerModal>

      {/* Create / Edit Connector Drawer */}
      <DrawerModal
        open={formOpen}
        onClose={() => {
          setFormOpen(false);
          setEditingConnector(null);
        }}
        title={
          editingConnector
            ? `Edit Konektor: ${editingConnector.code}`
            : "Tambah Konektor Integrasi"
        }
        description={
          editingConnector
            ? "Kosongkan kolom API Key / Token bila tidak ingin mengganti kredensial tersimpan."
            : "Kredensial akan dienkripsi AES-256-GCM sebelum disimpan ke database."
        }
        size="md"
        footer={
          <>
            <Button
              variant="outline"
              onClick={() => {
                setFormOpen(false);
                setEditingConnector(null);
              }}
            >
              Batal
            </Button>
            <Button
              variant="accent"
              form="conn-form"
              type="submit"
              disabled={saving}
            >
              {saving
                ? "Menyimpan..."
                : editingConnector
                  ? "Simpan Perubahan"
                  : "Simpan"}
            </Button>
          </>
        }
      >
        <form id="conn-form" onSubmit={handleSaveConnector} className="space-y-4">
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label>Kode</Label>
              <Input
                placeholder="HRIS-SYGMA"
                value={code}
                onChange={(e) => setCode(e.target.value)}
                className="font-mono uppercase"
                required
              />
            </div>
            <div className="space-y-1.5">
              <Label>Tipe</Label>
              <Select
                value={ctype}
                onChange={(e) =>
                  setCtype(
                    e.target.value as IntegrationConnector["connector_type"]
                  )
                }
              >
                <option value="HRIS">HRIS</option>
                <option value="ERP">ERP</option>
                <option value="WHATSAPP">WHATSAPP</option>
                <option value="GPS_TRACKER">GPS_TRACKER</option>
                <option value="SSO_OIDC">SSO_OIDC</option>
              </Select>
            </div>
          </div>

          <div className="space-y-1.5">
            <Label>Nama Konektor</Label>
            <Input
              placeholder="HRIS Bridge Syaamil Group"
              value={name}
              onChange={(e) => setName(e.target.value)}
              required
            />
          </div>

          <div className="space-y-1.5">
            <Label>Base URL</Label>
            <Input
              placeholder="http://127.0.0.1:8081/api/v1/hris"
              value={baseUrl}
              onChange={(e) => setBaseUrl(e.target.value)}
              onBlur={() => setBaseUrl((prev) => sanitizeBaseUrlInput(prev))}
              className="font-mono text-xs"
              required
            />
            <p className="text-[11px] text-muted-foreground">
              Awali dengan <span className="font-mono">http://</span> atau{" "}
              <span className="font-mono">https://</span> tanpa tanda kurung siku.
            </p>
          </div>

          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label>Auth Type</Label>
              <Select
                value={authType}
                onChange={(e) =>
                  setAuthType(
                    e.target.value as IntegrationConnector["auth_type"]
                  )
                }
              >
                <option value="API_KEY">API_KEY</option>
                <option value="BEARER">BEARER</option>
                <option value="BASIC">BASIC</option>
                <option value="OAUTH2_CLIENT">OAUTH2_CLIENT</option>
                <option value="NONE">NONE</option>
              </Select>
            </div>

            {authType === "API_KEY" && (
              <div className="space-y-1.5">
                <Label>Header Name</Label>
                <Input
                  placeholder="X-API-Key"
                  value={headerName}
                  onChange={(e) => setHeaderName(e.target.value)}
                  className="font-mono text-xs"
                />
              </div>
            )}

            {(authType === "BEARER" || authType === "OAUTH2_CLIENT") && (
              <div className="space-y-1.5">
                <Label>
                  {authType === "BEARER" ? "Bearer Token" : "Client Secret"}
                </Label>
                <Input
                  type="password"
                  placeholder={
                    editingConnector
                      ? "Kosongkan jika tidak diubah"
                      : "Masukkan token"
                  }
                  value={apiKeyVal}
                  onChange={(e) => setApiKeyVal(e.target.value)}
                />
              </div>
            )}
          </div>

          {authType === "API_KEY" && (
            <div className="space-y-1.5">
              <Label>API Key / Token</Label>
              <Input
                type="password"
                placeholder={
                  editingConnector
                    ? "Kosongkan jika tidak mengubah API Key lama"
                    : "Masukkan API Key dari .env service"
                }
                value={apiKeyVal}
                onChange={(e) => setApiKeyVal(e.target.value)}
              />
            </div>
          )}

          {authType === "BASIC" && (
            <div className="grid grid-cols-2 gap-3">
              <div className="space-y-1.5">
                <Label>Username</Label>
                <Input
                  placeholder={
                    editingConnector ? "Kosongkan jika tetap" : "Username"
                  }
                  value={basicUser}
                  onChange={(e) => setBasicUser(e.target.value)}
                />
              </div>
              <div className="space-y-1.5">
                <Label>Password</Label>
                <Input
                  type="password"
                  placeholder={
                    editingConnector ? "Kosongkan jika tetap" : "Password"
                  }
                  value={basicPass}
                  onChange={(e) => setBasicPass(e.target.value)}
                />
              </div>
            </div>
          )}

          <div className="grid grid-cols-2 gap-3 pt-1">
            <div className="space-y-1.5">
              <Label>Jadwal Sync (Cron)</Label>
              <Input
                placeholder="0 */6 * * *"
                value={syncCron}
                onChange={(e) => setSyncCron(e.target.value)}
                className="font-mono text-xs"
              />
            </div>
            <div className="flex flex-col justify-end gap-2 pb-1 text-xs">
              <label className="flex items-center gap-2 cursor-pointer">
                <input
                  type="checkbox"
                  checked={syncEnabled}
                  onChange={(e) => setSyncEnabled(e.target.checked)}
                  className="h-4 w-4 rounded border-border"
                />
                <span>Aktifkan Jadwal Sync</span>
              </label>
              {editingConnector && (
                <label className="flex items-center gap-2 cursor-pointer">
                  <input
                    type="checkbox"
                    checked={isActive}
                    onChange={(e) => setIsActive(e.target.checked)}
                    className="h-4 w-4 rounded border-border"
                  />
                  <span>Status Konektor Aktif</span>
                </label>
              )}
            </div>
          </div>
        </form>
      </DrawerModal>

      {/* Delete Confirmation Modal */}
      <DrawerModal
        open={Boolean(deleteTarget)}
        onClose={() => !deleting && setDeleteTarget(null)}
        title="Hapus Konektor Integrasi"
        description="Tindakan ini akan menghapus konektor dari Integration Hub dan dicatat pada Audit Log."
        size="md"
        footer={
          <>
            <Button
              variant="outline"
              onClick={() => setDeleteTarget(null)}
              disabled={deleting}
            >
              Batal
            </Button>
            <Button
              variant="default"
              className="bg-status-overdue text-white hover:bg-status-overdue/90"
              onClick={handleConfirmDelete}
              disabled={deleting}
            >
              <Trash2 className="h-3.5 w-3.5" />
              {deleting ? "Menghapus..." : "Ya, Hapus Konektor"}
            </Button>
          </>
        }
      >
        {deleteTarget && (
          <div className="space-y-3 text-sm">
            <p>
              Apakah Anda yakin ingin menghapus konektor{" "}
              <span className="font-semibold text-foreground">
                {deleteTarget.name}
              </span>{" "}
              (<span className="font-mono text-xs">{deleteTarget.code}</span>)?
            </p>
            <div className="rounded-md border border-border bg-secondary/40 p-3 text-xs space-y-1">
              <p className="text-muted-foreground">Base URL:</p>
              <p className="font-mono break-all text-foreground">
                {deleteTarget.base_url}
              </p>
            </div>
            <p className="text-xs text-muted-foreground">
              Webhook yang terhubung ke konektor ini tidak ikut terhapus, namun relasi konektornya akan dilepas.
            </p>
          </div>
        )}
      </DrawerModal>
    </div>
  );
}

export default function IntegrationsPage() {
  return (
    <RouteGuard permission="view:settings_integrations">
      <IntegrationsContent />
    </RouteGuard>
  );
}
'@

Write-Host ""
Write-Host "1/3 Menjalankan go vet ./internal/modules/integration/..." -ForegroundColor Cyan
Push-Location $apiDir
try {
    go vet ./internal/modules/integration/...
    if ($LASTEXITCODE -ne 0) {
        throw "go vet gagal (exit code $LASTEXITCODE)"
    }
    Write-Host "[OK] go vet bersih." -ForegroundColor Green

    Write-Host "2/3 Menjalankan go build ./internal/modules/integration/..." -ForegroundColor Cyan
    go build ./internal/modules/integration/...
    if ($LASTEXITCODE -ne 0) {
        throw "go build modul integration gagal (exit code $LASTEXITCODE)"
    }
    Write-Host "[OK] Modul integration berhasil dikompilasi." -ForegroundColor Green
} finally {
    Pop-Location
}

Write-Host "3/3 Menjalankan npx tsc --noEmit di apps\web..." -ForegroundColor Cyan
Push-Location $webDir
try {
    npx tsc --noEmit
    if ($LASTEXITCODE -ne 0) {
        throw "TypeScript check gagal (exit code $LASTEXITCODE)"
    }
    Write-Host "[OK] TypeScript check lulus 0 error." -ForegroundColor Green
} finally {
    Pop-Location
}

Write-Host ""
Write-Host "[SUKSES] Patch Edit, Delete & Aktifkan/Nonaktifkan Integration Hub selesai!" -ForegroundColor Green
Write-Host "Langkah selanjutnya:" -ForegroundColor Cyan
Write-Host "  powershell -ExecutionPolicy Bypass -File `".\scripts\start-all.ps1`" -ForceRestart" -ForegroundColor Cyan
