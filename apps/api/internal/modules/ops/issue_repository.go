package ops

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"strings"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

const issueCols = `
	id, tenant_id, issue_number, vehicle_id, booking_id, source, category,
	title, description, dtc_code, priority, is_unsafe_to_drive, status,
	odometer_km, photo_urls, work_order_id, reported_by, assigned_to,
	resolved_at, resolution_notes,
	driver_verified_at, driver_verified_by, driver_verification_note,
	created_at, updated_at
`

func scanIssue(row pgx.Row) (*Issue, error) {
	var (
		it        Issue
		rawPhotos []byte
	)
	if err := row.Scan(
		&it.ID, &it.TenantID, &it.IssueNumber, &it.VehicleID, &it.BookingID, &it.Source, &it.Category,
		&it.Title, &it.Description, &it.DTCCode, &it.Priority, &it.IsUnsafeToDrive, &it.Status,
		&it.OdometerKM, &rawPhotos, &it.WorkOrderID, &it.ReportedBy, &it.AssignedTo,
		&it.ResolvedAt, &it.ResolutionNotes,
		&it.DriverVerifiedAt, &it.DriverVerifiedBy, &it.DriverVerificationNote,
		&it.CreatedAt, &it.UpdatedAt,
	); err != nil {
		return nil, err
	}
	it.PhotoURLs = []string{}
	if len(rawPhotos) > 0 {
		_ = json.Unmarshal(rawPhotos, &it.PhotoURLs)
	}
	return &it, nil
}

func (r *Repository) ListIssues(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, f ListIssuesFilter) ([]Issue, int, error) {
	conds := []string{"tenant_id = $1"}
	args := []any{tenantID}
	idx := 2
	if f.VehicleID != nil {
		conds = append(conds, fmt.Sprintf("vehicle_id = $%d", idx))
		args = append(args, *f.VehicleID)
		idx++
	}
	if f.Status != "" {
		conds = append(conds, fmt.Sprintf("status = $%d", idx))
		args = append(args, f.Status)
		idx++
	}
	if f.Priority != "" {
		conds = append(conds, fmt.Sprintf("priority = $%d", idx))
		args = append(args, f.Priority)
		idx++
	}
	if f.Source != "" {
		conds = append(conds, fmt.Sprintf("source = $%d", idx))
		args = append(args, f.Source)
		idx++
	}
	if f.IsUnsafeToDrive != nil {
		conds = append(conds, fmt.Sprintf("is_unsafe_to_drive = $%d", idx))
		args = append(args, *f.IsUnsafeToDrive)
		idx++
	}

	whereClause := strings.Join(conds, " AND ")
	var total int
	if err := tx.QueryRow(ctx, fmt.Sprintf(`SELECT COUNT(*) FROM ops_issues WHERE %s`, whereClause), args...).Scan(&total); err != nil {
		return nil, 0, fmt.Errorf("count issues: %w", err)
	}

	offset := (f.Page - 1) * f.Limit
	q := fmt.Sprintf(`
		SELECT %s
		FROM ops_issues
		WHERE %s
		ORDER BY
			CASE priority
				WHEN 'CRITICAL' THEN 1
				WHEN 'HIGH' THEN 2
				WHEN 'MEDIUM' THEN 3
				ELSE 4
			END ASC,
			created_at DESC
		LIMIT $%d OFFSET $%d
	`, issueCols, whereClause, idx, idx+1)
	queryArgs := append(append([]any{}, args...), f.Limit, offset)
	rows, err := tx.Query(ctx, q, queryArgs...)
	if err != nil {
		return nil, 0, fmt.Errorf("list issues: %w", err)
	}
	defer rows.Close()

	out := make([]Issue, 0)
	for rows.Next() {
		it, err := scanIssue(rows)
		if err != nil {
			return nil, 0, fmt.Errorf("scan issue: %w", err)
		}
		out = append(out, *it)
	}
	return out, total, rows.Err()
}

func (r *Repository) GetIssueByID(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID, forUpdate bool) (*Issue, error) {
	lock := ""
	if forUpdate {
		lock = " FOR UPDATE"
	}
	q := fmt.Sprintf(`SELECT %s FROM ops_issues WHERE tenant_id = $1 AND id = $2%s`, issueCols, lock)
	it, err := scanIssue(tx.QueryRow(ctx, q, tenantID, id))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, err
	}
	return it, nil
}

func (r *Repository) CreateIssue(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, issueNumber string, reportedBy *uuid.UUID, req CreateIssueRequest) (*Issue, error) {
	photos := req.PhotoURLs
	if photos == nil {
		photos = []string{}
	}
	rawPhotos, _ := json.Marshal(photos)
	q := fmt.Sprintf(`
		INSERT INTO ops_issues (
			tenant_id, issue_number, vehicle_id, booking_id, source, category,
			title, description, dtc_code, priority, is_unsafe_to_drive, status,
			odometer_km, photo_urls, reported_by
		) VALUES (
			$1, $2, $3, $4, $5, $6,
			$7, $8, $9, $10, $11, 'OPEN',
			$12, $13::jsonb, $14
		)
		RETURNING %s
	`, issueCols)
	return scanIssue(tx.QueryRow(ctx, q, tenantID, issueNumber, req.VehicleID, req.BookingID, req.Source, req.Category, req.Title, req.Description, req.DTCCode, req.Priority, req.IsUnsafeToDrive, req.OdometerKM, rawPhotos, reportedBy))
}

func (r *Repository) UpdateIssue(ctx context.Context, tx pgx.Tx, it Issue) (*Issue, error) {
	q := fmt.Sprintf(`
		UPDATE ops_issues
		SET priority = $3,
		    status = $4,
		    is_unsafe_to_drive = $5,
		    assigned_to = $6,
		    work_order_id = $7,
		    resolution_notes = $8,
		    resolved_at = CASE WHEN $4 IN ('RESOLVED', 'CLOSED') THEN COALESCE(resolved_at, NOW()) ELSE resolved_at END,
		    updated_at = NOW()
		WHERE tenant_id = $1 AND id = $2
		RETURNING %s
	`, issueCols)
	return scanIssue(tx.QueryRow(ctx, q, it.TenantID, it.ID, it.Priority, it.Status, it.IsUnsafeToDrive, it.AssignedTo, it.WorkOrderID, it.ResolutionNotes))
}

// DriverVerifyIssue stamps driver post-WO repair confirmation on an issue.
func (r *Repository) DriverVerifyIssue(ctx context.Context, tx pgx.Tx, tenantID, id, verifierID uuid.UUID, note string) (*Issue, error) {
	q := fmt.Sprintf(`
		UPDATE ops_issues
		SET driver_verified_at = NOW(),
		    driver_verified_by = $3,
		    driver_verification_note = NULLIF($4, ''),
		    updated_at = NOW()
		WHERE tenant_id = $1 AND id = $2
		RETURNING %s
	`, issueCols)
	return scanIssue(tx.QueryRow(ctx, q, tenantID, id, verifierID, strings.TrimSpace(note)))
}

func (r *Repository) AttachIssuesToWorkOrder(ctx context.Context, tx pgx.Tx, tenantID, workOrderID uuid.UUID, issueIDs []uuid.UUID) ([]Issue, error) {
	q := fmt.Sprintf(`
		UPDATE ops_issues
		SET status = 'IN_WORK_ORDER', work_order_id = $2, updated_at = NOW()
		WHERE tenant_id = $1 AND id = ANY($3::uuid[])
		RETURNING %s
	`, issueCols)
	rows, err := tx.Query(ctx, q, tenantID, workOrderID, issueIDs)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	out := make([]Issue, 0)
	for rows.Next() {
		it, err := scanIssue(rows)
		if err != nil {
			return nil, err
		}
		out = append(out, *it)
	}
	return out, rows.Err()
}

func (r *Repository) ListActiveWarrantiesForVehicle(ctx context.Context, tx pgx.Tx, tenantID, vehicleID uuid.UUID) ([]WarrantySummary, error) {
	const q = `
		SELECT id, vehicle_id, coverage_type, component_category, policy_number,
		       provider_name, TO_CHAR(valid_from_date, 'YYYY-MM-DD'),
		       TO_CHAR(valid_until_date, 'YYYY-MM-DD'), valid_until_km
		FROM flt_warranties
		WHERE tenant_id = $1
		  AND vehicle_id = $2
		  AND is_active = TRUE
		  AND valid_until_date >= CURRENT_DATE
		ORDER BY valid_until_date ASC
	`
	rows, err := tx.Query(ctx, q, tenantID, vehicleID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	out := make([]WarrantySummary, 0)
	for rows.Next() {
		var w WarrantySummary
		if err := rows.Scan(&w.ID, &w.VehicleID, &w.CoverageType, &w.ComponentCategory, &w.PolicyNumber, &w.ProviderName, &w.ValidFromDate, &w.ValidUntilDate, &w.ValidUntilKM); err != nil {
			return nil, err
		}
		out = append(out, w)
	}
	return out, rows.Err()
}

const woItemCols = `
	id, tenant_id, work_order_id, item_type, part_id, description,
	qty::double precision, unit_cost::double precision, tax_amount::double precision,
	subtotal::double precision, warranty_id, warranty_claimed, created_at, updated_at
`

func scanWOItem(row pgx.Row) (*WorkOrderItem, error) {
	var item WorkOrderItem
	if err := row.Scan(
		&item.ID, &item.TenantID, &item.WorkOrderID, &item.ItemType, &item.PartID, &item.Description,
		&item.Qty, &item.UnitCost, &item.TaxAmount, &item.Subtotal,
		&item.WarrantyID, &item.WarrantyClaimed, &item.CreatedAt, &item.UpdatedAt,
	); err != nil {
		return nil, err
	}
	return &item, nil
}

func (r *Repository) ListWorkOrderItems(ctx context.Context, tx pgx.Tx, tenantID, woID uuid.UUID) ([]WorkOrderItem, error) {
	q := fmt.Sprintf(`SELECT %s FROM ops_work_order_items WHERE tenant_id = $1 AND work_order_id = $2 ORDER BY created_at ASC`, woItemCols)
	rows, err := tx.Query(ctx, q, tenantID, woID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	out := make([]WorkOrderItem, 0)
	for rows.Next() {
		it, err := scanWOItem(rows)
		if err != nil {
			return nil, err
		}
		out = append(out, *it)
	}
	return out, rows.Err()
}

func (r *Repository) GetWorkOrderItemByID(ctx context.Context, tx pgx.Tx, tenantID, woID, itemID uuid.UUID, forUpdate bool) (*WorkOrderItem, error) {
	lock := ""
	if forUpdate {
		lock = " FOR UPDATE"
	}
	q := fmt.Sprintf(`SELECT %s FROM ops_work_order_items WHERE tenant_id = $1 AND work_order_id = $2 AND id = $3%s`, woItemCols, lock)
	it, err := scanWOItem(tx.QueryRow(ctx, q, tenantID, woID, itemID))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, err
	}
	return it, nil
}

func (r *Repository) CreateWorkOrderItem(ctx context.Context, tx pgx.Tx, tenantID, woID uuid.UUID, req WorkOrderItemRequest, subtotal float64) (*WorkOrderItem, error) {
	q := fmt.Sprintf(`
		INSERT INTO ops_work_order_items (
			tenant_id, work_order_id, item_type, part_id, description,
			qty, unit_cost, tax_amount, subtotal, warranty_id, warranty_claimed
		) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11)
		RETURNING %s
	`, woItemCols)
	return scanWOItem(tx.QueryRow(ctx, q, tenantID, woID, req.ItemType, req.PartID, req.Description, req.Qty, req.UnitCost, req.TaxAmount, subtotal, req.WarrantyID, req.WarrantyClaimed))
}

func (r *Repository) UpdateWorkOrderItem(ctx context.Context, tx pgx.Tx, item WorkOrderItem) (*WorkOrderItem, error) {
	q := fmt.Sprintf(`
		UPDATE ops_work_order_items
		SET item_type = $4, part_id = $5, description = $6, qty = $7,
		    unit_cost = $8, tax_amount = $9, subtotal = $10,
		    warranty_id = $11, warranty_claimed = $12, updated_at = NOW()
		WHERE tenant_id = $1 AND work_order_id = $2 AND id = $3
		RETURNING %s
	`, woItemCols)
	return scanWOItem(tx.QueryRow(ctx, q, item.TenantID, item.WorkOrderID, item.ID, item.ItemType, item.PartID, item.Description, item.Qty, item.UnitCost, item.TaxAmount, item.Subtotal, item.WarrantyID, item.WarrantyClaimed))
}

func (r *Repository) DeleteWorkOrderItem(ctx context.Context, tx pgx.Tx, tenantID, woID, itemID uuid.UUID) error {
	_, err := tx.Exec(ctx, `DELETE FROM ops_work_order_items WHERE tenant_id = $1 AND work_order_id = $2 AND id = $3`, tenantID, woID, itemID)
	return err
}

func (r *Repository) RecalculateWorkOrderTotals(ctx context.Context, tx pgx.Tx, tenantID, woID uuid.UUID) error {
	const q = `
		UPDATE ops_work_orders wo
		SET
			parts_cost = GREATEST(0, COALESCE((
				SELECT SUM(subtotal) FROM ops_work_order_items
				WHERE tenant_id = $1 AND work_order_id = $2 AND item_type IN ('PART', 'DISCOUNT')
			), 0)),
			labor_cost = GREATEST(0, COALESCE((
				SELECT SUM(subtotal) FROM ops_work_order_items
				WHERE tenant_id = $1 AND work_order_id = $2 AND item_type IN ('LABOR', 'SUBLET', 'FEE')
			), 0))
		WHERE wo.tenant_id = $1 AND wo.id = $2
	`
	_, err := tx.Exec(ctx, q, tenantID, woID)
	return err
}
