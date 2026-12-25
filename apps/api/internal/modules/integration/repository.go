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
	_, created, err := r.UpsertSyncedEmployeeFull(ctx, tx, tenantID, employeeID, fullName, email, "", department, "", status, "")
	return created, err
}

// UpsertSyncedEmployeeFull melakukan upsert karyawan ke emp_user tanpa menimpa sim_number, sim_expiry_date, cost_center_code, maupun role manual.
func (r *Repository) UpsertSyncedEmployeeFull(
	ctx context.Context,
	tx pgx.Tx,
	tenantID uuid.UUID,
	employeeID, fullName, email, phone, department, jobTitle, status, fallbackEmail string,
) (uuid.UUID, bool, error) {
	status = normalizeEmployeeStatus(status)
	email = strings.TrimSpace(email)
	if email == "" {
		email = strings.TrimSpace(fallbackEmail)
	}
	if email == "" {
		email = "hris-" + sanitizeEmailLocal(employeeID) + "@hris.local"
	}

	var existingID uuid.UUID
	existed := false
	if err := tx.QueryRow(ctx, `SELECT id FROM emp_user WHERE tenant_id = $1 AND employee_id = $2`, tenantID, employeeID).Scan(&existingID); err == nil {
		existed = true
	}

	// Hindari bentrok UNIQUE(tenant_id, email) dengan karyawan berbeda (mis. data seed atau duplikat HRIS).
	var emailConflict bool
	if err := tx.QueryRow(ctx, `
		SELECT EXISTS (
			SELECT 1 FROM emp_user
			WHERE tenant_id = $1 AND LOWER(email) = LOWER($2) AND employee_id <> $3
		)
	`, tenantID, email, employeeID).Scan(&emailConflict); err == nil && emailConflict {
		if fallbackEmail != "" && !strings.EqualFold(fallbackEmail, email) {
			email = fallbackEmail
		} else {
			email = "hris-" + sanitizeEmailLocal(employeeID) + "@hris.local"
		}
	}

	const q = `
		INSERT INTO emp_user (
			tenant_id, employee_id, full_name, email, phone, department, job_title, status, hris_synced_at
		) VALUES (
			$1, $2, $3, $4, NULLIF($5, ''), NULLIF($6, ''), NULLIF($7, ''), $8::public.employee_status, NOW()
		)
		ON CONFLICT (tenant_id, employee_id)
		DO UPDATE SET
			full_name = EXCLUDED.full_name,
			email = EXCLUDED.email,
			phone = COALESCE(EXCLUDED.phone, emp_user.phone),
			department = COALESCE(EXCLUDED.department, emp_user.department),
			job_title = COALESCE(EXCLUDED.job_title, emp_user.job_title),
			status = EXCLUDED.status,
			hris_synced_at = NOW(),
			updated_at = NOW()
		RETURNING id
	`
	var outID uuid.UUID
	if err := tx.QueryRow(ctx, q, tenantID, employeeID, fullName, email, phone, department, jobTitle, status).Scan(&outID); err != nil {
		return uuid.Nil, false, err
	}
	return outID, !existed, nil
}

func (r *Repository) GetEmployeeIDMap(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID) (map[string]uuid.UUID, error) {
	rows, err := tx.Query(ctx, `SELECT id, employee_id FROM emp_user WHERE tenant_id = $1`, tenantID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	out := make(map[string]uuid.UUID)
	for rows.Next() {
		var (
			id    uuid.UUID
			empNo string
		)
		if err := rows.Scan(&id, &empNo); err != nil {
			return nil, err
		}
		out[strings.TrimSpace(empNo)] = id
	}
	return out, rows.Err()
}

// PromoteUserRoleIfDefault menaikkan role ke DRIVER atau APPROVER hanya bila role saat ini masih 'USER'
// (melindungi SUPER_ADMIN, ADMIN_GA, SECURITY, dan penyesuaian manual lainnya).
func (r *Repository) PromoteUserRoleIfDefault(ctx context.Context, tx pgx.Tx, tenantID, userID uuid.UUID, targetRole string) (bool, error) {
	var q string
	switch strings.ToUpper(strings.TrimSpace(targetRole)) {
	case "DRIVER":
		q = `UPDATE emp_user SET role = 'DRIVER', updated_at = NOW() WHERE tenant_id = $1 AND id = $2 AND role::text = 'USER'`
	case "APPROVER":
		q = `UPDATE emp_user SET role = 'APPROVER', updated_at = NOW() WHERE tenant_id = $1 AND id = $2 AND role::text = 'USER'`
	default:
		return false, nil
	}
	tag, err := tx.Exec(ctx, q, tenantID, userID)
	if err != nil {
		return false, err
	}
	return tag.RowsAffected() > 0, nil
}
func (r *Repository) UpdateEmployeeSupervisor(ctx context.Context, tx pgx.Tx, tenantID, userID, supervisorID uuid.UUID) (bool, error) {
	if userID == supervisorID {
		return false, nil
	}
	tag, err := tx.Exec(ctx, `
		UPDATE emp_user
		SET supervisor_id = $3, updated_at = NOW()
		WHERE tenant_id = $1 AND id = $2 AND supervisor_id IS DISTINCT FROM $3
	`, tenantID, userID, supervisorID)
	if err != nil {
		return false, err
	}
	return tag.RowsAffected() > 0, nil
}

// UpsertSyncedDriver menyinkronkan master supir ke emp_driver tanpa menimpa sim_type (input manual admin GA).
func (r *Repository) UpsertSyncedDriver(ctx context.Context, tx pgx.Tx, tenantID, userID uuid.UUID, isAvailable bool) (uuid.UUID, bool, error) {
	var existingID uuid.UUID
	err := tx.QueryRow(ctx, `SELECT id FROM emp_driver WHERE tenant_id = $1 AND user_id = $2 LIMIT 1`, tenantID, userID).Scan(&existingID)
	if err == nil {
		_, updErr := tx.Exec(ctx, `UPDATE emp_driver SET is_available = $3 WHERE tenant_id = $1 AND id = $2`, tenantID, existingID, isAvailable)
		return existingID, false, updErr
	}
	if !errors.Is(err, pgx.ErrNoRows) {
		return uuid.Nil, false, err
	}
	var createdID uuid.UUID
	if err := tx.QueryRow(ctx, `
		INSERT INTO emp_driver (tenant_id, user_id, is_available)
		VALUES ($1, $2, $3)
		RETURNING id
	`, tenantID, userID, isAvailable).Scan(&createdID); err != nil {
		return uuid.Nil, false, err
	}
	return createdID, true, nil
}

// EnsureDriverUserScope memastikan setiap supir aktif dari HRIS memiliki scope DRIVER aktif di sys_user_scopes untuk login aplikasi mobile driver.
func (r *Repository) EnsureDriverUserScope(ctx context.Context, tx pgx.Tx, tenantID, userID uuid.UUID) error {
	_, err := tx.Exec(ctx, `
		INSERT INTO sys_user_scopes (
			tenant_id, user_id, role_code, role_id, scope_type,
			permissions_json, scope_filter_json, denied_permissions_json, is_active
		)
		SELECT $1, $2, 'DRIVER', r.id, 'ALL_TENANT',
		       '[]'::jsonb, '{}'::jsonb, '[]'::jsonb, TRUE
		FROM (SELECT 1) AS _seed
		LEFT JOIN sys_roles r ON r.tenant_id = $1 AND UPPER(r.code) = 'DRIVER'
		WHERE NOT EXISTS (
			SELECT 1 FROM sys_user_scopes sc
			WHERE sc.tenant_id = $1
			  AND sc.user_id = $2
			  AND UPPER(sc.role_code) = 'DRIVER'
			  AND sc.is_active = TRUE
		)
	`, tenantID, userID)
	return err
}

// UpsertSyncedDriverSchedule melakukan upsert idempoten ke emp_driver_schedules berdasarkan hris_ref_id.
func (r *Repository) UpsertSyncedDriverSchedule(
	ctx context.Context,
	tx pgx.Tx,
	tenantID, driverID uuid.UUID,
	scheduleType string,
	startTime, endTime time.Time,
	hrisRefID, notes string,
) (bool, error) {
	var existingID uuid.UUID
	err := tx.QueryRow(ctx, `
		SELECT id FROM emp_driver_schedules
		WHERE tenant_id = $1 AND hris_ref_id = $2
		LIMIT 1
	`, tenantID, hrisRefID).Scan(&existingID)
	if err == nil {
		_, updErr := tx.Exec(ctx, `
			UPDATE emp_driver_schedules
			SET driver_id = $3,
			    schedule_type = $4,
			    time_range = tstzrange($5::timestamptz, $6::timestamptz, '[)'),
			    notes = NULLIF($7, ''),
			    synced_at = NOW()
			WHERE tenant_id = $1 AND id = $2
		`, tenantID, existingID, driverID, scheduleType, startTime, endTime, notes)
		return false, updErr
	}
	if !errors.Is(err, pgx.ErrNoRows) {
		return false, err
	}
	_, insErr := tx.Exec(ctx, `
		INSERT INTO emp_driver_schedules (
			tenant_id, driver_id, schedule_type, time_range, hris_ref_id, notes, synced_at
		) VALUES (
			$1, $2, $3, tstzrange($4::timestamptz, $5::timestamptz, '[)'), $6, NULLIF($7, ''), NOW()
		)
	`, tenantID, driverID, scheduleType, startTime, endTime, hrisRefID, notes)
	return true, insErr
}

func normalizeEmployeeStatus(raw string) string {
	switch strings.ToUpper(strings.TrimSpace(raw)) {
	case "ACTIVE", "RESIGNED", "INACTIVE", "SUSPENDED":
		return strings.ToUpper(strings.TrimSpace(raw))
	default:
		return "ACTIVE"
	}
}

func sanitizeEmailLocal(s string) string {
	var b strings.Builder
	for _, r := range strings.ToLower(strings.TrimSpace(s)) {
		if (r >= 'a' && r <= 'z') || (r >= '0' && r <= '9') || r == '-' || r == '.' || r == '_' {
			b.WriteRune(r)
		} else {
			b.WriteRune('-')
		}
	}
	out := strings.Trim(b.String(), ".-_")
	if out == "" {
		return "user"
	}
	return out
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
