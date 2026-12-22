package dynmaster

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"strings"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

// Repository handles PostgreSQL operations for sys_reference_items, sys_custom_field_defs, and sys_custom_field_values.
type Repository struct{}

// NewRepository creates a new dynmaster Repository.
func NewRepository() *Repository {
	return &Repository{}
}

const refSelectCols = `
	id, tenant_id, category, code, label, description, sort_order, is_system, is_active, metadata, created_at, updated_at
`

func scanRef(row pgx.Row) (*ReferenceItem, error) {
	var item ReferenceItem
	if err := row.Scan(
		&item.ID, &item.TenantID, &item.Category, &item.Code, &item.Label,
		&item.Description, &item.SortOrder, &item.IsSystem, &item.IsActive,
		&item.Metadata, &item.CreatedAt, &item.UpdatedAt,
	); err != nil {
		return nil, err
	}
	if len(item.Metadata) == 0 {
		item.Metadata = json.RawMessage(`{}`)
	}
	return &item, nil
}

func (r *Repository) ListReferences(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, category string, isActive *bool) ([]ReferenceItem, error) {
	conds := []string{"tenant_id = $1"}
	args := []any{tenantID}
	idx := 2
	if category != "" {
		conds = append(conds, fmt.Sprintf("category = $%d", idx))
		args = append(args, category)
		idx++
	}
	if isActive != nil {
		conds = append(conds, fmt.Sprintf("is_active = $%d", idx))
		args = append(args, *isActive)
	}
	q := fmt.Sprintf(`SELECT %s FROM sys_reference_items WHERE %s ORDER BY category ASC, sort_order ASC, code ASC`, refSelectCols, strings.Join(conds, " AND "))
	rows, err := tx.Query(ctx, q, args...)
	if err != nil {
		return nil, fmt.Errorf("list references: %w", err)
	}
	defer rows.Close()

	out := make([]ReferenceItem, 0)
	for rows.Next() {
		item, err := scanRef(rows)
		if err != nil {
			return nil, fmt.Errorf("scan reference: %w", err)
		}
		out = append(out, *item)
	}
	return out, rows.Err()
}

func (r *Repository) GetReferenceByID(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID, forUpdate bool) (*ReferenceItem, error) {
	lock := ""
	if forUpdate {
		lock = " FOR UPDATE"
	}
	q := fmt.Sprintf(`SELECT %s FROM sys_reference_items WHERE tenant_id = $1 AND id = $2%s`, refSelectCols, lock)
	item, err := scanRef(tx.QueryRow(ctx, q, tenantID, id))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, err
	}
	return item, nil
}

func (r *Repository) CreateReference(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, req CreateReferenceItemRequest, isActive bool, meta json.RawMessage) (*ReferenceItem, error) {
	q := fmt.Sprintf(`
		INSERT INTO sys_reference_items (
			tenant_id, category, code, label, description, sort_order, is_system, is_active, metadata
		) VALUES ($1, $2, $3, $4, $5, $6, FALSE, $7, $8::jsonb)
		RETURNING %s
	`, refSelectCols)
	return scanRef(tx.QueryRow(ctx, q, tenantID, req.Category, req.Code, req.Label, req.Description, req.SortOrder, isActive, []byte(meta)))
}

func (r *Repository) UpdateReference(ctx context.Context, tx pgx.Tx, item ReferenceItem) (*ReferenceItem, error) {
	q := fmt.Sprintf(`
		UPDATE sys_reference_items
		SET label = $3, description = $4, sort_order = $5, is_active = $6, metadata = $7::jsonb, updated_at = NOW()
		WHERE tenant_id = $1 AND id = $2
		RETURNING %s
	`, refSelectCols)
	return scanRef(tx.QueryRow(ctx, q, item.TenantID, item.ID, item.Label, item.Description, item.SortOrder, item.IsActive, []byte(item.Metadata)))
}

func (r *Repository) DeleteReference(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID) error {
	_, err := tx.Exec(ctx, `DELETE FROM sys_reference_items WHERE tenant_id = $1 AND id = $2`, tenantID, id)
	return err
}

const cfDefSelectCols = `
	id, tenant_id, entity_type, field_key, label, data_type,
	options_json, validation_json, is_required, show_in_table, show_in_mobile,
	sort_order, is_active, created_at, updated_at
`

func scanCFDef(row pgx.Row) (*CustomFieldDef, error) {
	var (
		d       CustomFieldDef
		rawOpts []byte
	)
	if err := row.Scan(
		&d.ID, &d.TenantID, &d.EntityType, &d.FieldKey, &d.Label, &d.DataType,
		&rawOpts, &d.ValidationJSON, &d.IsRequired, &d.ShowInTable, &d.ShowInMobile,
		&d.SortOrder, &d.IsActive, &d.CreatedAt, &d.UpdatedAt,
	); err != nil {
		return nil, err
	}
	d.OptionsJSON = []string{}
	if len(rawOpts) > 0 {
		_ = json.Unmarshal(rawOpts, &d.OptionsJSON)
	}
	if len(d.ValidationJSON) == 0 {
		d.ValidationJSON = json.RawMessage(`{}`)
	}
	return &d, nil
}

func (r *Repository) ListCustomFieldDefs(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, entityType string, isActive *bool) ([]CustomFieldDef, error) {
	conds := []string{"tenant_id = $1"}
	args := []any{tenantID}
	idx := 2
	if entityType != "" {
		conds = append(conds, fmt.Sprintf("entity_type = $%d", idx))
		args = append(args, entityType)
		idx++
	}
	if isActive != nil {
		conds = append(conds, fmt.Sprintf("is_active = $%d", idx))
		args = append(args, *isActive)
	}
	q := fmt.Sprintf(`SELECT %s FROM sys_custom_field_defs WHERE %s ORDER BY entity_type ASC, sort_order ASC, field_key ASC`, cfDefSelectCols, strings.Join(conds, " AND "))
	rows, err := tx.Query(ctx, q, args...)
	if err != nil {
		return nil, fmt.Errorf("list custom field defs: %w", err)
	}
	defer rows.Close()

	out := make([]CustomFieldDef, 0)
	for rows.Next() {
		d, err := scanCFDef(rows)
		if err != nil {
			return nil, fmt.Errorf("scan custom field def: %w", err)
		}
		out = append(out, *d)
	}
	return out, rows.Err()
}

func (r *Repository) GetCustomFieldDefByID(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID, forUpdate bool) (*CustomFieldDef, error) {
	lock := ""
	if forUpdate {
		lock = " FOR UPDATE"
	}
	q := fmt.Sprintf(`SELECT %s FROM sys_custom_field_defs WHERE tenant_id = $1 AND id = $2%s`, cfDefSelectCols, lock)
	d, err := scanCFDef(tx.QueryRow(ctx, q, tenantID, id))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, err
	}
	return d, nil
}

func (r *Repository) CreateCustomFieldDef(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, req CreateCustomFieldDefRequest, showInMobile, isActive bool, opts []byte, valJSON json.RawMessage) (*CustomFieldDef, error) {
	q := fmt.Sprintf(`
		INSERT INTO sys_custom_field_defs (
			tenant_id, entity_type, field_key, label, data_type,
			options_json, validation_json, is_required, show_in_table, show_in_mobile,
			sort_order, is_active
		) VALUES (
			$1, $2, $3, $4, $5,
			$6::jsonb, $7::jsonb, $8, $9, $10,
			$11, $12
		)
		RETURNING %s
	`, cfDefSelectCols)
	return scanCFDef(tx.QueryRow(ctx, q, tenantID, req.EntityType, req.FieldKey, req.Label, req.DataType, opts, []byte(valJSON), req.IsRequired, req.ShowInTable, showInMobile, req.SortOrder, isActive))
}

func (r *Repository) UpdateCustomFieldDef(ctx context.Context, tx pgx.Tx, d CustomFieldDef) (*CustomFieldDef, error) {
	opts, _ := json.Marshal(d.OptionsJSON)
	q := fmt.Sprintf(`
		UPDATE sys_custom_field_defs
		SET label = $3, options_json = $4::jsonb, validation_json = $5::jsonb,
		    is_required = $6, show_in_table = $7, show_in_mobile = $8,
		    sort_order = $9, is_active = $10, updated_at = NOW()
		WHERE tenant_id = $1 AND id = $2
		RETURNING %s
	`, cfDefSelectCols)
	return scanCFDef(tx.QueryRow(ctx, q, d.TenantID, d.ID, d.Label, opts, []byte(d.ValidationJSON), d.IsRequired, d.ShowInTable, d.ShowInMobile, d.SortOrder, d.IsActive))
}

func (r *Repository) DeleteCustomFieldDef(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID) error {
	_, err := tx.Exec(ctx, `DELETE FROM sys_custom_field_defs WHERE tenant_id = $1 AND id = $2`, tenantID, id)
	return err
}

func (r *Repository) GetCustomFieldValue(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, entityType string, entityID uuid.UUID) (*CustomFieldValue, error) {
	const q = `
		SELECT id, tenant_id, entity_type, entity_id, values_json, updated_by, updated_at
		FROM sys_custom_field_values
		WHERE tenant_id = $1 AND entity_type = $2 AND entity_id = $3
	`
	var (
		v   CustomFieldValue
		raw []byte
	)
	if err := tx.QueryRow(ctx, q, tenantID, entityType, entityID).Scan(&v.ID, &v.TenantID, &v.EntityType, &v.EntityID, &raw, &v.UpdatedBy, &v.UpdatedAt); err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, err
	}
	v.ValuesJSON = map[string]any{}
	if len(raw) > 0 {
		_ = json.Unmarshal(raw, &v.ValuesJSON)
	}
	return &v, nil
}

func (r *Repository) UpsertCustomFieldValue(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, entityType string, entityID uuid.UUID, values map[string]any, updatedBy *uuid.UUID) (*CustomFieldValue, error) {
	rawVals, err := json.Marshal(values)
	if err != nil {
		return nil, err
	}
	const q = `
		INSERT INTO sys_custom_field_values (tenant_id, entity_type, entity_id, values_json, updated_by, updated_at)
		VALUES ($1, $2, $3, $4::jsonb, $5, NOW())
		ON CONFLICT (tenant_id, entity_type, entity_id)
		DO UPDATE SET values_json = EXCLUDED.values_json, updated_by = EXCLUDED.updated_by, updated_at = NOW()
		RETURNING id, tenant_id, entity_type, entity_id, values_json, updated_by, updated_at
	`
	var (
		v   CustomFieldValue
		raw []byte
	)
	if err := tx.QueryRow(ctx, q, tenantID, entityType, entityID, rawVals, updatedBy).Scan(&v.ID, &v.TenantID, &v.EntityType, &v.EntityID, &raw, &v.UpdatedBy, &v.UpdatedAt); err != nil {
		return nil, err
	}
	v.ValuesJSON = map[string]any{}
	if len(raw) > 0 {
		_ = json.Unmarshal(raw, &v.ValuesJSON)
	}
	return &v, nil
}
