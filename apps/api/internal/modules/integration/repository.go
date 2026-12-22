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
	c.AuthConfigMask = "••••••••"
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
		SET name = $3, base_url = $4, auth_type = $5, auth_config_encrypted = $6,
		    endpoints_json = $7::jsonb, field_mapping_json = $8::jsonb,
		    sync_enabled = $9, sync_cron = $10, is_active = $11, updated_at = NOW()
		WHERE tenant_id = $1 AND id = $2
		RETURNING %s
	`, connectorCols)
	return scanConnector(tx.QueryRow(ctx, q, c.TenantID, c.ID, c.Name, c.BaseURL, c.AuthType, c.authConfigEncrypted, []byte(c.EndpointsJSON), []byte(c.FieldMapping), c.SyncEnabled, c.SyncCron, c.IsActive))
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
	w.SigningSecretMask = "whsec_••••••••"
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
			return nil, true, nil // duplicate idempotency key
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
