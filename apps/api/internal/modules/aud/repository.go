package aud

import (
	"context"
	"errors"
	"fmt"
	"strings"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

// Repository handles strictly read-only queries on aud_audit_logs and PII reads on bkg_bookings.
type Repository struct{}

// NewRepository creates a new aud Repository.
func NewRepository() *Repository {
	return &Repository{}
}

// ListAuditLogs queries aud_audit_logs with optional filters and pagination.
func (r *Repository) ListAuditLogs(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, filter ListAuditLogsFilter) ([]AuditLog, int, error) {
	conditions := []string{"tenant_id = $1"}
	args := []any{tenantID}
	idx := 2

	if filter.Module != "" {
		conditions = append(conditions, fmt.Sprintf("LOWER(module) = LOWER($%d)", idx))
		args = append(args, filter.Module)
		idx++
	}
	if filter.Action != "" {
		conditions = append(conditions, fmt.Sprintf("UPPER(action) = UPPER($%d)", idx))
		args = append(args, filter.Action)
		idx++
	}
	if filter.ActorID != nil {
		conditions = append(conditions, fmt.Sprintf("actor_id = $%d", idx))
		args = append(args, *filter.ActorID)
		idx++
	}
	if filter.EntityType != "" {
		conditions = append(conditions, fmt.Sprintf("entity_type = $%d", idx))
		args = append(args, filter.EntityType)
		idx++
	}
	if filter.EntityID != "" {
		conditions = append(conditions, fmt.Sprintf("entity_id = $%d", idx))
		args = append(args, filter.EntityID)
		idx++
	}
	if filter.From != nil {
		conditions = append(conditions, fmt.Sprintf("created_at >= $%d", idx))
		args = append(args, *filter.From)
		idx++
	}
	if filter.To != nil {
		conditions = append(conditions, fmt.Sprintf("created_at <= $%d", idx))
		args = append(args, *filter.To)
		idx++
	}

	whereClause := strings.Join(conditions, " AND ")
	var total int
	if err := tx.QueryRow(ctx, fmt.Sprintf(`SELECT COUNT(*) FROM aud_audit_logs WHERE %s`, whereClause), args...).Scan(&total); err != nil {
		return nil, 0, fmt.Errorf("count audit logs: %w", err)
	}

	offset := (filter.Page - 1) * filter.Limit
	query := fmt.Sprintf(`
		SELECT
			id, tenant_id, actor_type::text, actor_id, actor_role,
			module, action, entity_type, entity_id,
			before_data, after_data, reason,
			HOST(ip_address), user_agent, platform, device_id, created_at
		FROM aud_audit_logs
		WHERE %s
		ORDER BY created_at DESC, id DESC
		LIMIT $%d OFFSET $%d
	`, whereClause, idx, idx+1)
	queryArgs := append(append([]any{}, args...), filter.Limit, offset)

	rows, err := tx.Query(ctx, query, queryArgs...)
	if err != nil {
		return nil, 0, fmt.Errorf("list audit logs: %w", err)
	}
	defer rows.Close()

	logs := make([]AuditLog, 0)
	for rows.Next() {
		var l AuditLog
		if err := rows.Scan(
			&l.ID, &l.TenantID, &l.ActorType, &l.ActorID, &l.ActorRole,
			&l.Module, &l.Action, &l.EntityType, &l.EntityID,
			&l.BeforeData, &l.AfterData, &l.Reason,
			&l.IPAddress, &l.UserAgent, &l.Platform, &l.DeviceID, &l.CreatedAt,
		); err != nil {
			return nil, 0, fmt.Errorf("scan audit log: %w", err)
		}
		logs = append(logs, l)
	}
	return logs, total, rows.Err()
}

// GetBookingPII fetches external driver PII columns from bkg_bookings.
func (r *Repository) GetBookingPII(ctx context.Context, tx pgx.Tx, tenantID, bookingID uuid.UUID) (*BookingPIIRecord, error) {
	const query = `
		SELECT
			id,
			booking_code,
			driver_mode::text,
			external_driver_name,
			external_driver_relation,
			external_driver_phone,
			external_driver_license_no,
			TO_CHAR(external_driver_license_expiry, 'YYYY-MM-DD'),
			external_driver_ktp_url,
			external_driver_sim_url,
			pii_expires_at,
			waiver_accepted_at
		FROM bkg_bookings
		WHERE tenant_id = $1 AND id = $2
	`
	var p BookingPIIRecord
	err := tx.QueryRow(ctx, query, tenantID, bookingID).Scan(
		&p.BookingID,
		&p.BookingCode,
		&p.DriverMode,
		&p.ExternalDriverName,
		&p.ExternalDriverRelation,
		&p.ExternalDriverPhone,
		&p.ExternalDriverLicenseNo,
		&p.ExternalDriverLicenseExpiry,
		&p.ExternalDriverKTPURL,
		&p.ExternalDriverSIMURL,
		&p.PIIExpiresAt,
		&p.WaiverAcceptedAt,
	)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, fmt.Errorf("get booking pii: %w", err)
	}
	return &p, nil
}
