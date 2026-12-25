package fleetio

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"math"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

type Repository struct{}

func NewRepository() *Repository { return &Repository{} }

// ---------- Tires & Tire Logs ----------

func (r *Repository) ListTires(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, vehicleID *uuid.UUID, status string) ([]Tire, error) {
	conds := []string{"t.tenant_id = $1"}
	args := []any{tenantID}
	idx := 2
	if vehicleID != nil {
		conds = append(conds, fmt.Sprintf("t.vehicle_id = $%d", idx))
		args = append(args, *vehicleID)
		idx++
	}
	if status != "" {
		conds = append(conds, fmt.Sprintf("t.status = $%d", idx))
		args = append(args, status)
	}
	q := fmt.Sprintf(`
SELECT t.id, t.tenant_id, t.vehicle_id, COALESCE(v.plate_number, ''),
       t.position_code, t.brand, t.model, t.size_spec, t.serial_no, t.dot_code,
       TO_CHAR(t.installed_at, 'YYYY-MM-DD'), t.installed_km,
       t.initial_tread_mm::double precision, t.current_tread_mm::double precision,
       t.min_tread_mm::double precision, t.purchase_cost::double precision,
       t.status, t.notes, t.created_at, t.updated_at
FROM flt_tires t
LEFT JOIN flt_vehicles v ON v.id = t.vehicle_id AND v.tenant_id = t.tenant_id
WHERE %s
ORDER BY COALESCE(v.plate_number, 'ZZZ'), t.position_code, t.created_at DESC
`, strings.Join(conds, " AND "))

	rows, err := tx.Query(ctx, q, args...)
	if err != nil {
		return nil, fmt.Errorf("list tires: %w", err)
	}
	defer rows.Close()

	out := make([]Tire, 0)
	for rows.Next() {
		var t Tire
		if err := rows.Scan(
			&t.ID, &t.TenantID, &t.VehicleID, &t.PlateNumber,
			&t.PositionCode, &t.Brand, &t.Model, &t.SizeSpec, &t.SerialNo, &t.DotCode,
			&t.InstalledAt, &t.InstalledKM, &t.InitialTreadMM, &t.CurrentTreadMM,
			&t.MinTreadMM, &t.PurchaseCost, &t.Status, &t.Notes, &t.CreatedAt, &t.UpdatedAt,
		); err != nil {
			return nil, err
		}
		t.IsCritical = t.Status == "MOUNTED" && t.CurrentTreadMM <= t.MinTreadMM
		out = append(out, t)
	}
	return out, rows.Err()
}

func (r *Repository) CreateTire(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, req CreateTireRequest) (*Tire, error) {
	const q = `
INSERT INTO flt_tires (
    tenant_id, vehicle_id, position_code, brand, model, size_spec, serial_no, dot_code,
    installed_at, installed_km, initial_tread_mm, current_tread_mm, min_tread_mm,
    purchase_cost, status, notes
) VALUES (
    $1, $2, $3, $4, $5, $6, $7, $8,
    NULLIF($9, '')::date, $10, $11, $12, $13,
    $14, $15, $16
)
RETURNING id, tenant_id, vehicle_id, position_code, brand, model, size_spec, serial_no, dot_code,
          TO_CHAR(installed_at, 'YYYY-MM-DD'), installed_km,
          initial_tread_mm::double precision, current_tread_mm::double precision,
          min_tread_mm::double precision, purchase_cost::double precision,
          status, notes, created_at, updated_at
`
	instAt := ""
	if req.InstalledAt != nil {
		instAt = strings.TrimSpace(*req.InstalledAt)
	}
	var t Tire
	err := tx.QueryRow(ctx, q,
		tenantID, req.VehicleID, req.PositionCode, req.Brand, req.Model, req.SizeSpec, req.SerialNo, req.DotCode,
		instAt, req.InstalledKM, req.InitialTreadMM, req.CurrentTreadMM, req.MinTreadMM,
		req.PurchaseCost, req.Status, req.Notes,
	).Scan(
		&t.ID, &t.TenantID, &t.VehicleID, &t.PositionCode, &t.Brand, &t.Model, &t.SizeSpec, &t.SerialNo, &t.DotCode,
		&t.InstalledAt, &t.InstalledKM, &t.InitialTreadMM, &t.CurrentTreadMM,
		&t.MinTreadMM, &t.PurchaseCost, &t.Status, &t.Notes, &t.CreatedAt, &t.UpdatedAt,
	)
	if err != nil {
		return nil, err
	}
	t.IsCritical = t.Status == "MOUNTED" && t.CurrentTreadMM <= t.MinTreadMM
	return &t, nil
}

func (r *Repository) UpdateTire(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID, req UpdateTireRequest) (*Tire, error) {
	const q = `
UPDATE flt_tires
SET vehicle_id       = COALESCE($3, vehicle_id),
    position_code    = COALESCE(NULLIF($4, ''), position_code),
    current_tread_mm = COALESCE($5, current_tread_mm),
    min_tread_mm     = COALESCE($6, min_tread_mm),
    status           = COALESCE(NULLIF($7, ''), status),
    notes            = COALESCE($8, notes),
    updated_at       = NOW()
WHERE tenant_id = $1 AND id = $2
RETURNING id, tenant_id, vehicle_id, position_code, brand, model, size_spec, serial_no, dot_code,
          TO_CHAR(installed_at, 'YYYY-MM-DD'), installed_km,
          initial_tread_mm::double precision, current_tread_mm::double precision,
          min_tread_mm::double precision, purchase_cost::double precision,
          status, notes, created_at, updated_at
`
	pos := ""
	if req.PositionCode != nil {
		pos = strings.ToUpper(strings.TrimSpace(*req.PositionCode))
	}
	st := ""
	if req.Status != nil {
		st = strings.ToUpper(strings.TrimSpace(*req.Status))
	}
	var t Tire
	err := tx.QueryRow(ctx, q, tenantID, id, req.VehicleID, pos, req.CurrentTreadMM, req.MinTreadMM, st, req.Notes).Scan(
		&t.ID, &t.TenantID, &t.VehicleID, &t.PositionCode, &t.Brand, &t.Model, &t.SizeSpec, &t.SerialNo, &t.DotCode,
		&t.InstalledAt, &t.InstalledKM, &t.InitialTreadMM, &t.CurrentTreadMM,
		&t.MinTreadMM, &t.PurchaseCost, &t.Status, &t.Notes, &t.CreatedAt, &t.UpdatedAt,
	)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, err
	}
	t.IsCritical = t.Status == "MOUNTED" && t.CurrentTreadMM <= t.MinTreadMM
	return &t, nil
}

func (r *Repository) ListTireLogs(ctx context.Context, tx pgx.Tx, tenantID, tireID uuid.UUID) ([]TireLog, error) {
	const q = `
SELECT id, tenant_id, tire_id, vehicle_id, action_type, from_position, to_position,
       odometer_km, tread_depth_mm::double precision, psi_pressure::double precision,
       cost::double precision, performed_at, performed_by, notes, created_at
FROM flt_tire_logs
WHERE tenant_id = $1 AND tire_id = $2
ORDER BY performed_at DESC
`
	rows, err := tx.Query(ctx, q, tenantID, tireID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	out := make([]TireLog, 0)
	for rows.Next() {
		var l TireLog
		if err := rows.Scan(
			&l.ID, &l.TenantID, &l.TireID, &l.VehicleID, &l.ActionType,
			&l.FromPosition, &l.ToPosition, &l.OdometerKM, &l.TreadDepthMM,
			&l.PsiPressure, &l.Cost, &l.PerformedAt, &l.PerformedBy, &l.Notes, &l.CreatedAt,
		); err != nil {
			return nil, err
		}
		out = append(out, l)
	}
	return out, rows.Err()
}

func (r *Repository) CreateTireLog(ctx context.Context, tx pgx.Tx, tenantID, tireID uuid.UUID, actorID *uuid.UUID, req CreateTireLogRequest) (*TireLog, error) {
	const q = `
INSERT INTO flt_tire_logs (
    tenant_id, tire_id, vehicle_id, action_type, from_position, to_position,
    odometer_km, tread_depth_mm, psi_pressure, cost, performed_by, notes
) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12)
RETURNING id, tenant_id, tire_id, vehicle_id, action_type, from_position, to_position,
          odometer_km, tread_depth_mm::double precision, psi_pressure::double precision,
          cost::double precision, performed_at, performed_by, notes, created_at
`
	var l TireLog
	err := tx.QueryRow(ctx, q,
		tenantID, tireID, req.VehicleID, req.ActionType, req.FromPosition, req.ToPosition,
		req.OdometerKM, req.TreadDepthMM, req.PsiPressure, req.Cost, actorID, req.Notes,
	).Scan(
		&l.ID, &l.TenantID, &l.TireID, &l.VehicleID, &l.ActionType,
		&l.FromPosition, &l.ToPosition, &l.OdometerKM, &l.TreadDepthMM,
		&l.PsiPressure, &l.Cost, &l.PerformedAt, &l.PerformedBy, &l.Notes, &l.CreatedAt,
	)
	if err != nil {
		return nil, err
	}

	nextStatus := ""
	if req.ActionType == "RETIRE" {
		nextStatus = "RETIRED"
	} else if req.ActionType == "INSTALL" || req.ActionType == "ROTATE" {
		nextStatus = "MOUNTED"
	}
	toPos := ""
	if req.ToPosition != nil {
		toPos = strings.ToUpper(strings.TrimSpace(*req.ToPosition))
	}
	_, _ = tx.Exec(ctx, `
UPDATE flt_tires
SET position_code    = COALESCE(NULLIF($3, ''), position_code),
    current_tread_mm = COALESCE($4, current_tread_mm),
    status           = COALESCE(NULLIF($5, ''), status),
    vehicle_id       = COALESCE($6, vehicle_id),
    updated_at       = NOW()
WHERE tenant_id = $1 AND id = $2
`, tenantID, tireID, toPos, req.TreadDepthMM, nextStatus, req.VehicleID)

	return &l, nil
}

// ---------- Warranties ----------

func (r *Repository) ListWarranties(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, vehicleID *uuid.UUID, activeOnly bool) ([]Warranty, error) {
	conds := []string{"w.tenant_id = $1"}
	args := []any{tenantID}
	idx := 2
	if vehicleID != nil {
		conds = append(conds, fmt.Sprintf("w.vehicle_id = $%d", idx))
		args = append(args, *vehicleID)
	}
	if activeOnly {
		conds = append(conds, "w.is_active = TRUE")
	}
	q := fmt.Sprintf(`
SELECT w.id, w.tenant_id, w.vehicle_id, COALESCE(v.plate_number, ''),
       w.coverage_type, w.component_category, w.policy_number, w.provider_name,
       w.provider_contact, TO_CHAR(w.valid_from_date, 'YYYY-MM-DD'),
       TO_CHAR(w.valid_until_date, 'YYYY-MM-DD'), w.valid_until_km,
       w.terms_notes, w.document_url, w.is_active,
       (w.valid_until_date - CURRENT_DATE)::int AS days_remaining,
       w.created_at, w.updated_at
FROM flt_warranties w
LEFT JOIN flt_vehicles v ON v.id = w.vehicle_id AND v.tenant_id = w.tenant_id
WHERE %s
ORDER BY w.valid_until_date ASC
`, strings.Join(conds, " AND "))

	rows, err := tx.Query(ctx, q, args...)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	out := make([]Warranty, 0)
	for rows.Next() {
		var w Warranty
		if err := rows.Scan(
			&w.ID, &w.TenantID, &w.VehicleID, &w.PlateNumber,
			&w.CoverageType, &w.ComponentCategory, &w.PolicyNumber, &w.ProviderName,
			&w.ProviderContact, &w.ValidFromDate, &w.ValidUntilDate, &w.ValidUntilKM,
			&w.TermsNotes, &w.DocumentURL, &w.IsActive, &w.DaysRemaining,
			&w.CreatedAt, &w.UpdatedAt,
		); err != nil {
			return nil, err
		}
		out = append(out, w)
	}
	return out, rows.Err()
}

func (r *Repository) CreateWarranty(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, req CreateWarrantyRequest) (*Warranty, error) {
	const q = `
INSERT INTO flt_warranties (
    tenant_id, vehicle_id, coverage_type, component_category, policy_number,
    provider_name, provider_contact, valid_from_date, valid_until_date,
    valid_until_km, terms_notes, document_url
) VALUES ($1,$2,$3,$4,$5,$6,$7,$8::date,$9::date,$10,$11,$12)
RETURNING id, tenant_id, vehicle_id, coverage_type, component_category, policy_number,
          provider_name, provider_contact, TO_CHAR(valid_from_date, 'YYYY-MM-DD'),
          TO_CHAR(valid_until_date, 'YYYY-MM-DD'), valid_until_km,
          terms_notes, document_url, is_active,
          (valid_until_date - CURRENT_DATE)::int, created_at, updated_at
`
	var w Warranty
	err := tx.QueryRow(ctx, q,
		tenantID, req.VehicleID, req.CoverageType, req.ComponentCategory, req.PolicyNumber,
		req.ProviderName, req.ProviderContact, req.ValidFromDate, req.ValidUntilDate,
		req.ValidUntilKM, req.TermsNotes, req.DocumentURL,
	).Scan(
		&w.ID, &w.TenantID, &w.VehicleID, &w.CoverageType, &w.ComponentCategory, &w.PolicyNumber,
		&w.ProviderName, &w.ProviderContact, &w.ValidFromDate, &w.ValidUntilDate, &w.ValidUntilKM,
		&w.TermsNotes, &w.DocumentURL, &w.IsActive, &w.DaysRemaining, &w.CreatedAt, &w.UpdatedAt,
	)
	return &w, err
}

func (r *Repository) UpdateWarranty(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID, req UpdateWarrantyRequest) (*Warranty, error) {
	const q = `
UPDATE flt_warranties
SET valid_until_date = COALESCE(NULLIF($3, '')::date, valid_until_date),
    valid_until_km   = COALESCE($4, valid_until_km),
    provider_contact = COALESCE($5, provider_contact),
    terms_notes      = COALESCE($6, terms_notes),
    is_active        = COALESCE($7, is_active),
    updated_at       = NOW()
WHERE tenant_id = $1 AND id = $2
RETURNING id, tenant_id, vehicle_id, coverage_type, component_category, policy_number,
          provider_name, provider_contact, TO_CHAR(valid_from_date, 'YYYY-MM-DD'),
          TO_CHAR(valid_until_date, 'YYYY-MM-DD'), valid_until_km,
          terms_notes, document_url, is_active,
          (valid_until_date - CURRENT_DATE)::int, created_at, updated_at
`
	vu := ""
	if req.ValidUntilDate != nil {
		vu = strings.TrimSpace(*req.ValidUntilDate)
	}
	var w Warranty
	err := tx.QueryRow(ctx, q, tenantID, id, vu, req.ValidUntilKM, req.ProviderContact, req.TermsNotes, req.IsActive).Scan(
		&w.ID, &w.TenantID, &w.VehicleID, &w.CoverageType, &w.ComponentCategory, &w.PolicyNumber,
		&w.ProviderName, &w.ProviderContact, &w.ValidFromDate, &w.ValidUntilDate, &w.ValidUntilKM,
		&w.TermsNotes, &w.DocumentURL, &w.IsActive, &w.DaysRemaining, &w.CreatedAt, &w.UpdatedAt,
	)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	return &w, err
}

// ---------- Lifecycle Policies & Evaluation ----------

func (r *Repository) ListLifecyclePolicies(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID) ([]LifecyclePolicy, error) {
	const q = `
SELECT id, tenant_id, name, vehicle_category, ownership_type, max_age_months, max_odometer_km,
       max_annual_maint_ratio::double precision, target_disposal_value_pct::double precision,
       warning_threshold_pct::double precision, is_active, created_at, updated_at
FROM flt_lifecycle_policies
WHERE tenant_id = $1
ORDER BY vehicle_category ASC, ownership_type ASC
`
	rows, err := tx.Query(ctx, q, tenantID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	out := make([]LifecyclePolicy, 0)
	for rows.Next() {
		var p LifecyclePolicy
		if err := rows.Scan(
			&p.ID, &p.TenantID, &p.Name, &p.VehicleCategory, &p.OwnershipType,
			&p.MaxAgeMonths, &p.MaxOdometerKM, &p.MaxAnnualMaintRatio,
			&p.TargetDisposalValuePct, &p.WarningThresholdPct, &p.IsActive,
			&p.CreatedAt, &p.UpdatedAt,
		); err != nil {
			return nil, err
		}
		out = append(out, p)
	}
	return out, rows.Err()
}

func (r *Repository) UpsertLifecyclePolicy(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, req UpsertLifecyclePolicyRequest) (*LifecyclePolicy, error) {
	isActive := true
	if req.IsActive != nil {
		isActive = *req.IsActive
	}
	const q = `
INSERT INTO flt_lifecycle_policies (
    tenant_id, name, vehicle_category, ownership_type, max_age_months, max_odometer_km,
    max_annual_maint_ratio, target_disposal_value_pct, warning_threshold_pct, is_active
) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10)
ON CONFLICT (tenant_id, vehicle_category, ownership_type) DO UPDATE SET
    name = EXCLUDED.name,
    max_age_months = EXCLUDED.max_age_months,
    max_odometer_km = EXCLUDED.max_odometer_km,
    max_annual_maint_ratio = EXCLUDED.max_annual_maint_ratio,
    target_disposal_value_pct = EXCLUDED.target_disposal_value_pct,
    warning_threshold_pct = EXCLUDED.warning_threshold_pct,
    is_active = EXCLUDED.is_active,
    updated_at = NOW()
RETURNING id, tenant_id, name, vehicle_category, ownership_type, max_age_months, max_odometer_km,
          max_annual_maint_ratio::double precision, target_disposal_value_pct::double precision,
          warning_threshold_pct::double precision, is_active, created_at, updated_at
`
	var p LifecyclePolicy
	err := tx.QueryRow(ctx, q,
		tenantID, req.Name, req.VehicleCategory, req.OwnershipType, req.MaxAgeMonths,
		req.MaxOdometerKM, req.MaxAnnualMaintRatio, req.TargetDisposalValuePct,
		req.WarningThresholdPct, isActive,
	).Scan(
		&p.ID, &p.TenantID, &p.Name, &p.VehicleCategory, &p.OwnershipType,
		&p.MaxAgeMonths, &p.MaxOdometerKM, &p.MaxAnnualMaintRatio,
		&p.TargetDisposalValuePct, &p.WarningThresholdPct, &p.IsActive,
		&p.CreatedAt, &p.UpdatedAt,
	)
	return &p, err
}

func (r *Repository) EvaluateLifecycle(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID) ([]VehicleLifecycleEval, error) {
	policies, err := r.ListLifecyclePolicies(ctx, tx, tenantID)
	if err != nil {
		return nil, err
	}

	const q = `
SELECT v.id, v.plate_number, v.brand || ' ' || v.model, v.category::text, v.ownership_type::text,
       GREATEST(0, (EXTRACT(YEAR FROM NOW())::int - COALESCE(v.year, EXTRACT(YEAR FROM NOW())::int)) * 12) AS age_months,
       v.current_odometer_km,
       COALESCE(v.purchase_cost, 0)::double precision,
       COALESCE((
           SELECT SUM(wo.parts_cost + wo.labor_cost)::double precision
           FROM ops_work_orders wo
           WHERE wo.tenant_id = v.tenant_id AND wo.vehicle_id = v.id
             AND wo.created_at >= NOW() - INTERVAL '12 months'
       ), 0) AS annual_maint
FROM flt_vehicles v
WHERE v.tenant_id = $1 AND v.is_active = TRUE
ORDER BY v.plate_number ASC
`
	rows, err := tx.Query(ctx, q, tenantID)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	out := make([]VehicleLifecycleEval, 0)
	for rows.Next() {
		var e VehicleLifecycleEval
		if err := rows.Scan(
			&e.VehicleID, &e.PlateNumber, &e.BrandModel, &e.Category, &e.OwnershipType,
			&e.AgeMonths, &e.CurrentKM, &e.PurchaseCost, &e.AnnualMaintCost,
		); err != nil {
			return nil, err
		}
		var matched *LifecyclePolicy
		for i := range policies {
			p := &policies[i]
			if !p.IsActive || !strings.EqualFold(p.VehicleCategory, e.Category) {
				continue
			}
			if p.OwnershipType == e.OwnershipType || (p.OwnershipType == "ALL" && matched == nil) {
				matched = p
			}
		}
		maxAge, maxKM, maxRatio, warnPct := 60, 150000, 25.0, 85.0
		if matched != nil {
			e.PolicyName = matched.Name
			maxAge = matched.MaxAgeMonths
			maxKM = matched.MaxOdometerKM
			maxRatio = matched.MaxAnnualMaintRatio
			warnPct = matched.WarningThresholdPct
		}
		if maxAge > 0 {
			e.AgePct = round2(float64(e.AgeMonths) / float64(maxAge) * 100)
		}
		if maxKM > 0 {
			e.OdometerPct = round2(float64(e.CurrentKM) / float64(maxKM) * 100)
		}
		if e.PurchaseCost > 0 {
			e.MaintRatioPct = round2(e.AnnualMaintCost / e.PurchaseCost * 100)
		}
		peak := math.Max(e.AgePct, e.OdometerPct)
		if maxRatio > 0 && e.MaintRatioPct >= maxRatio {
			e.Recommendation = "EVALUATE_REPLACEMENT"
		} else if peak >= 100 {
			e.Recommendation = "EVALUATE_REPLACEMENT"
		} else if peak >= warnPct || (maxRatio > 0 && e.MaintRatioPct >= maxRatio*(warnPct/100)) {
			e.Recommendation = "WARNING"
		} else {
			e.Recommendation = "HEALTHY"
		}
		out = append(out, e)
	}
	return out, rows.Err()
}

// ---------- Parts Inventory & Purchase Orders (ERP Bridge) ----------

func (r *Repository) ListParts(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, poolID *uuid.UUID, lowStockOnly bool) ([]PartItem, error) {
	conds := []string{"p.tenant_id = $1", "p.is_active = TRUE"}
	args := []any{tenantID}
	idx := 2
	if poolID != nil {
		conds = append(conds, fmt.Sprintf("p.pool_id = $%d", idx))
		args = append(args, *poolID)
	}
	if lowStockOnly {
		conds = append(conds, "p.stock_qty <= p.min_stock_qty")
	}
	q := fmt.Sprintf(`
SELECT p.id, p.tenant_id, p.sku, p.name, p.category, p.unit_of_measure,
       p.pool_id, COALESCE(pl.name, ''), p.stock_qty::double precision,
       p.min_stock_qty::double precision, p.avg_unit_cost::double precision,
       p.preferred_vendor_id, p.storage_location, p.is_active, p.created_at, p.updated_at
FROM ops_parts_inventory p
LEFT JOIN sys_pools pl ON pl.id = p.pool_id AND pl.tenant_id = p.tenant_id
WHERE %s
ORDER BY (p.stock_qty <= p.min_stock_qty) DESC, p.name ASC
`, strings.Join(conds, " AND "))

	rows, err := tx.Query(ctx, q, args...)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	out := make([]PartItem, 0)
	for rows.Next() {
		var it PartItem
		if err := rows.Scan(
			&it.ID, &it.TenantID, &it.SKU, &it.Name, &it.Category, &it.UnitOfMeasure,
			&it.PoolID, &it.PoolName, &it.StockQty, &it.MinStockQty, &it.AvgUnitCost,
			&it.PreferredVendorID, &it.StorageLocation, &it.IsActive, &it.CreatedAt, &it.UpdatedAt,
		); err != nil {
			return nil, err
		}
		it.IsLowStock = it.StockQty <= it.MinStockQty
		out = append(out, it)
	}
	return out, rows.Err()
}

func (r *Repository) CreatePart(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, req CreatePartRequest) (*PartItem, error) {
	const q = `
INSERT INTO ops_parts_inventory (
    tenant_id, sku, name, category, unit_of_measure, pool_id,
    stock_qty, min_stock_qty, avg_unit_cost, preferred_vendor_id, storage_location
) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11)
RETURNING id, tenant_id, sku, name, category, unit_of_measure, pool_id,
          stock_qty::double precision, min_stock_qty::double precision, avg_unit_cost::double precision,
          preferred_vendor_id, storage_location, is_active, created_at, updated_at
`
	var it PartItem
	err := tx.QueryRow(ctx, q,
		tenantID, req.SKU, req.Name, req.Category, req.UnitOfMeasure, req.PoolID,
		req.StockQty, req.MinStockQty, req.AvgUnitCost, req.PreferredVendorID, req.StorageLocation,
	).Scan(
		&it.ID, &it.TenantID, &it.SKU, &it.Name, &it.Category, &it.UnitOfMeasure, &it.PoolID,
		&it.StockQty, &it.MinStockQty, &it.AvgUnitCost, &it.PreferredVendorID, &it.StorageLocation,
		&it.IsActive, &it.CreatedAt, &it.UpdatedAt,
	)
	it.IsLowStock = it.StockQty <= it.MinStockQty
	return &it, err
}

func (r *Repository) AdjustPartStock(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID, deltaQty float64, avgCost *float64) (*PartItem, error) {
	const q = `
UPDATE ops_parts_inventory
SET stock_qty     = GREATEST(0, stock_qty + $3),
    avg_unit_cost = COALESCE($4, avg_unit_cost),
    updated_at    = NOW()
WHERE tenant_id = $1 AND id = $2
RETURNING id, tenant_id, sku, name, category, unit_of_measure, pool_id,
          stock_qty::double precision, min_stock_qty::double precision, avg_unit_cost::double precision,
          preferred_vendor_id, storage_location, is_active, created_at, updated_at
`
	var it PartItem
	err := tx.QueryRow(ctx, q, tenantID, id, deltaQty, avgCost).Scan(
		&it.ID, &it.TenantID, &it.SKU, &it.Name, &it.Category, &it.UnitOfMeasure, &it.PoolID,
		&it.StockQty, &it.MinStockQty, &it.AvgUnitCost, &it.PreferredVendorID, &it.StorageLocation,
		&it.IsActive, &it.CreatedAt, &it.UpdatedAt,
	)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, nil
	}
	it.IsLowStock = it.StockQty <= it.MinStockQty
	return &it, err
}

func (r *Repository) ListPurchaseOrders(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, status string) ([]PurchaseOrder, error) {
	conds := []string{"po.tenant_id = $1"}
	args := []any{tenantID}
	if status != "" {
		conds = append(conds, "po.status = $2")
		args = append(args, status)
	}
	q := fmt.Sprintf(`
SELECT po.id, po.tenant_id, po.po_number, po.vendor_id, COALESCE(v.name, ''),
       po.pool_id, po.work_order_id, po.status, po.currency,
       po.subtotal_amount::double precision, po.tax_amount::double precision,
       po.total_amount::double precision, po.items_json, po.notes,
       po.requested_by, po.approved_by, po.approved_at,
       po.erp_sync_status, po.erp_external_ref, po.erp_synced_at,
       po.created_at, po.updated_at
FROM ops_purchase_orders po
LEFT JOIN flt_rental_vendors v ON v.id = po.vendor_id AND v.tenant_id = po.tenant_id
WHERE %s
ORDER BY po.created_at DESC
`, strings.Join(conds, " AND "))

	rows, err := tx.Query(ctx, q, args...)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	out := make([]PurchaseOrder, 0)
	for rows.Next() {
		var po PurchaseOrder
		if err := rows.Scan(
			&po.ID, &po.TenantID, &po.PONumber, &po.VendorID, &po.VendorName,
			&po.PoolID, &po.WorkOrderID, &po.Status, &po.Currency,
			&po.SubtotalAmount, &po.TaxAmount, &po.TotalAmount, &po.ItemsJSON, &po.Notes,
			&po.RequestedBy, &po.ApprovedBy, &po.ApprovedAt,
			&po.ERPSyncStatus, &po.ERPExternalRef, &po.ERPSyncedAt,
			&po.CreatedAt, &po.UpdatedAt,
		); err != nil {
			return nil, err
		}
		out = append(out, po)
	}
	return out, rows.Err()
}

func (r *Repository) CreatePurchaseOrder(ctx context.Context, tx pgx.Tx, tenantID, requestedBy uuid.UUID, poNumber string, req CreatePurchaseOrderRequest) (*PurchaseOrder, error) {
	items := req.ItemsJSON
	if len(items) == 0 {
		items = json.RawMessage(`[]`)
	}
	total := req.SubtotalAmount + req.TaxAmount
	const q = `
INSERT INTO ops_purchase_orders (
    tenant_id, po_number, vendor_id, pool_id, work_order_id, status, currency,
    subtotal_amount, tax_amount, total_amount, items_json, notes, requested_by
) VALUES ($1,$2,$3,$4,$5,'DRAFT',$6,$7,$8,$9,$10::jsonb,$11,$12)
RETURNING id, tenant_id, po_number, vendor_id, pool_id, work_order_id, status, currency,
          subtotal_amount::double precision, tax_amount::double precision,
          total_amount::double precision, items_json, notes,
          requested_by, approved_by, approved_at,
          erp_sync_status, erp_external_ref, erp_synced_at,
          created_at, updated_at
`
	var po PurchaseOrder
	err := tx.QueryRow(ctx, q,
		tenantID, poNumber, req.VendorID, req.PoolID, req.WorkOrderID, req.Currency,
		req.SubtotalAmount, req.TaxAmount, total, []byte(items), req.Notes, requestedBy,
	).Scan(
		&po.ID, &po.TenantID, &po.PONumber, &po.VendorID, &po.PoolID, &po.WorkOrderID,
		&po.Status, &po.Currency, &po.SubtotalAmount, &po.TaxAmount, &po.TotalAmount,
		&po.ItemsJSON, &po.Notes, &po.RequestedBy, &po.ApprovedBy, &po.ApprovedAt,
		&po.ERPSyncStatus, &po.ERPExternalRef, &po.ERPSyncedAt, &po.CreatedAt, &po.UpdatedAt,
	)
	return &po, err
}

func (r *Repository) EnqueuePOToERPOutbox(ctx context.Context, tx pgx.Tx, tenantID, poID uuid.UUID, actorID *uuid.UUID) (*PurchaseOrder, error) {
	var po PurchaseOrder
	err := tx.QueryRow(ctx, `
SELECT id, tenant_id, po_number, vendor_id, pool_id, work_order_id, status, currency,
       subtotal_amount::double precision, tax_amount::double precision,
       total_amount::double precision, items_json, notes,
       requested_by, approved_by, approved_at,
       erp_sync_status, erp_external_ref, erp_synced_at,
       created_at, updated_at
FROM ops_purchase_orders
WHERE tenant_id = $1 AND id = $2
FOR UPDATE
`, tenantID, poID).Scan(
		&po.ID, &po.TenantID, &po.PONumber, &po.VendorID, &po.PoolID, &po.WorkOrderID,
		&po.Status, &po.Currency, &po.SubtotalAmount, &po.TaxAmount, &po.TotalAmount,
		&po.ItemsJSON, &po.Notes, &po.RequestedBy, &po.ApprovedBy, &po.ApprovedAt,
		&po.ERPSyncStatus, &po.ERPExternalRef, &po.ERPSyncedAt, &po.CreatedAt, &po.UpdatedAt,
	)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, err
	}

	payload, _ := json.Marshal(map[string]any{
		"po_id":           po.ID,
		"po_number":       po.PONumber,
		"vendor_id":       po.VendorID,
		"pool_id":         po.PoolID,
		"work_order_id":   po.WorkOrderID,
		"currency":        po.Currency,
		"subtotal_amount": po.SubtotalAmount,
		"tax_amount":      po.TaxAmount,
		"total_amount":    po.TotalAmount,
		"items":           json.RawMessage(po.ItemsJSON),
		"notes":           po.Notes,
	})
	idemKey := "po-pr-" + po.ID.String()

	_, err = tx.Exec(ctx, `
INSERT INTO sys_erp_outbox (
    tenant_id, idempotency_key, event_type, source_entity_type, source_entity_id,
    payload_json, status, created_by
) VALUES ($1, $2, 'PR_CREATE', 'ops_purchase_orders', $3, $4::jsonb, 'PENDING', $5)
ON CONFLICT (tenant_id, idempotency_key) DO NOTHING
`, tenantID, idemKey, po.ID, string(payload), actorID)
	if err != nil {
		return nil, err
	}

	_, err = tx.Exec(ctx, `
UPDATE ops_purchase_orders
SET erp_sync_status = 'PENDING', updated_at = NOW()
WHERE tenant_id = $1 AND id = $2
`, tenantID, po.ID)
	if err != nil {
		return nil, err
	}
	po.ERPSyncStatus = "PENDING"
	return &po, nil
}

// ---------- Analytics: True TCO per KM & Fuel Anomalies ----------

func (r *Repository) ComputeFleetTCO(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, months int) (*FleetTCOSummary, error) {
	const q = `
WITH tracked_km AS (
    SELECT b.vehicle_id,
           COALESCE(SUM(GREATEST(0, ci.odometer_km - co.odometer_km)), 0)::int AS dist_km
    FROM bkg_bookings b
    JOIN ops_vehicle_handovers co ON co.tenant_id = b.tenant_id AND co.booking_id = b.id AND co.handover_type = 'CHECK_OUT'
    JOIN ops_vehicle_handovers ci ON ci.tenant_id = b.tenant_id AND ci.booking_id = b.id AND ci.handover_type = 'CHECK_IN'
    WHERE b.tenant_id = $1
      AND ci.recorded_at >= NOW() - make_interval(months => $2)
    GROUP BY b.vehicle_id
)
SELECT v.id, v.plate_number, v.brand || ' ' || v.model, v.ownership_type::text,
       CASE WHEN v.ownership_type::text = 'RENTED'
            THEN COALESCE(v.monthly_rental_cost, 0)::double precision * $2
            ELSE COALESCE(v.monthly_depreciation, 0)::double precision * $2
       END AS fixed_cost,
       COALESCE((
           SELECT SUM(wo.parts_cost + wo.labor_cost)::double precision
           FROM ops_work_orders wo
           WHERE wo.tenant_id = v.tenant_id AND wo.vehicle_id = v.id
             AND wo.created_at >= NOW() - make_interval(months => $2)
       ), 0) AS maint_cost,
       COALESCE((
           SELECT SUM(e.amount)::double precision
           FROM ops_trip_expenses e
           WHERE e.tenant_id = v.tenant_id AND e.vehicle_id = v.id
             AND e.expense_type::text = 'FUEL'
             AND e.created_at >= NOW() - make_interval(months => $2)
       ), 0) AS fuel_cost,
       COALESCE((
           SELECT SUM(COALESCE(e.liters, 0))::double precision
           FROM ops_trip_expenses e
           WHERE e.tenant_id = v.tenant_id AND e.vehicle_id = v.id
             AND e.expense_type::text = 'FUEL'
             AND e.created_at >= NOW() - make_interval(months => $2)
       ), 0) AS fuel_liters,
       COALESCE((
           SELECT SUM(e.amount)::double precision
           FROM ops_trip_expenses e
           WHERE e.tenant_id = v.tenant_id AND e.vehicle_id = v.id
             AND e.expense_type::text <> 'FUEL'
             AND e.created_at >= NOW() - make_interval(months => $2)
       ), 0) AS other_cost,
       (COALESCE((
           SELECT SUM(t.purchase_cost)::double precision
           FROM flt_tires t
           WHERE t.tenant_id = v.tenant_id AND t.vehicle_id = v.id
             AND t.created_at >= NOW() - make_interval(months => $2)
       ), 0) + COALESCE((
           SELECT SUM(tl.cost)::double precision
           FROM flt_tire_logs tl
           WHERE tl.tenant_id = v.tenant_id AND tl.vehicle_id = v.id
             AND tl.performed_at >= NOW() - make_interval(months => $2)
       ), 0)) AS tire_cost,
       COALESCE((
           SELECT SUM(f.amount)::double precision
           FROM ops_traffic_fines f
           WHERE f.tenant_id = v.tenant_id AND f.vehicle_id = v.id
             AND f.violation_at >= NOW() - make_interval(months => $2)
       ), 0) AS fine_cost,
       COALESCE(tk.dist_km, 0)::int AS dist_km,
       v.current_odometer_km
FROM flt_vehicles v
LEFT JOIN tracked_km tk ON tk.vehicle_id = v.id
WHERE v.tenant_id = $1
ORDER BY v.plate_number ASC
`
	rows, err := tx.Query(ctx, q, tenantID, months)
	if err != nil {
		return nil, fmt.Errorf("compute fleet tco: %w", err)
	}
	defer rows.Close()

	summary := &FleetTCOSummary{Months: months, Vehicles: make([]VehicleTCORow, 0)}
	for rows.Next() {
		var row VehicleTCORow
		var curOdo int
		if err := rows.Scan(
			&row.VehicleID, &row.PlateNumber, &row.BrandModel, &row.OwnershipType,
			&row.FixedCost, &row.MaintenanceCost, &row.FuelCost, &row.FuelLiters,
			&row.OtherExpenseCost, &row.TireCost, &row.FineCost, &row.TotalKM, &curOdo,
		); err != nil {
			return nil, err
		}
		if row.TotalKM <= 0 && curOdo > 0 {
			row.TotalKM = curOdo
			row.KMIsEstimate = true
		}
		row.TotalTCO = round2(row.FixedCost + row.MaintenanceCost + row.FuelCost + row.OtherExpenseCost + row.TireCost + row.FineCost)
		if row.TotalKM > 0 {
			row.TCOPerKM = round2(row.TotalTCO / float64(row.TotalKM))
		}
		if row.FuelLiters > 0 && row.TotalKM > 0 {
			row.KMPerLiter = round2(float64(row.TotalKM) / row.FuelLiters)
		}

		summary.TotalFixedCost += row.FixedCost
		summary.TotalMaintCost += row.MaintenanceCost
		summary.TotalFuelCost += row.FuelCost
		summary.TotalFuelLiters += row.FuelLiters
		summary.TotalOtherExpense += row.OtherExpenseCost
		summary.TotalTireCost += row.TireCost
		summary.TotalFineCost += row.FineCost
		summary.TotalTrackedKM += row.TotalKM
		summary.FleetTotalTCO += row.TotalTCO
		summary.Vehicles = append(summary.Vehicles, row)
	}
	summary.FleetTotalTCO = round2(summary.FleetTotalTCO)
	if summary.TotalTrackedKM > 0 {
		summary.AvgTCOPerKM = round2(summary.FleetTotalTCO / float64(summary.TotalTrackedKM))
	}
	if summary.TotalFuelLiters > 0 && summary.TotalTrackedKM > 0 {
		summary.FleetAvgKMPerLiter = round2(float64(summary.TotalTrackedKM) / summary.TotalFuelLiters)
	}
	return summary, rows.Err()
}

func (r *Repository) DetectFuelAnomalies(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID) (*FuelAnalyticsResponse, error) {
	tco, err := r.ComputeFleetTCO(ctx, tx, tenantID, 12)
	if err != nil {
		return nil, err
	}
	resp := &FuelAnalyticsResponse{
		FleetAvgKMPerLiter: tco.FleetAvgKMPerLiter,
		TotalFuelCost:      tco.TotalFuelCost,
		TotalFuelLiters:    tco.TotalFuelLiters,
		Anomalies:          make([]FuelAnomalyItem, 0),
	}

	// 1. Odometer rollback detection on consecutive handovers
	rbRows, err := tx.Query(ctx, `
WITH seq AS (
    SELECT h.id, b.vehicle_id, v.plate_number, h.odometer_km,
           LAG(h.odometer_km) OVER (PARTITION BY b.vehicle_id ORDER BY h.recorded_at ASC, h.id ASC) AS prev_km,
           h.recorded_at
    FROM ops_vehicle_handovers h
    JOIN bkg_bookings b ON b.id = h.booking_id AND b.tenant_id = h.tenant_id
    JOIN flt_vehicles v ON v.id = b.vehicle_id AND v.tenant_id = h.tenant_id
    WHERE h.tenant_id = $1
)
SELECT id::text, vehicle_id, plate_number, odometer_km, prev_km, recorded_at
FROM seq
WHERE prev_km IS NOT NULL AND odometer_km < prev_km
ORDER BY recorded_at DESC
LIMIT 30
`, tenantID)
	if err == nil {
		for rbRows.Next() {
			var id, plate string
			var vid uuid.UUID
			var odo, prev int
			var at time.Time
			if rbRows.Scan(&id, &vid, &plate, &odo, &prev, &at) == nil {
				resp.Anomalies = append(resp.Anomalies, FuelAnomalyItem{
					ID:          "rb-" + id,
					AnomalyType: "ODOMETER_ROLLBACK",
					Severity:    "HIGH",
					VehicleID:   vid,
					PlateNumber: plate,
					Description: fmt.Sprintf("Odometer turun dari %d km menjadi %d km.", prev, odo),
					MetricValue: float64(prev - odo),
					DetectedAt:  at,
				})
			}
		}
		rbRows.Close()
	}

	// 2. Low fuel efficiency outliers
	now := time.Now().UTC()
	for _, v := range tco.Vehicles {
		if v.KMPerLiter <= 0 || v.FuelLiters < 10 {
			continue
		}
		threshold := 5.0
		if tco.FleetAvgKMPerLiter > 0 && tco.FleetAvgKMPerLiter*0.6 > threshold {
			threshold = tco.FleetAvgKMPerLiter * 0.6
		}
		if v.KMPerLiter < threshold {
			resp.Anomalies = append(resp.Anomalies, FuelAnomalyItem{
				ID:          "eff-" + v.VehicleID.String(),
				AnomalyType: "LOW_EFFICIENCY_OUTLIER",
				Severity:    "MEDIUM",
				VehicleID:   v.VehicleID,
				PlateNumber: v.PlateNumber,
				Description: fmt.Sprintf("Efisiensi %.1f km/L di bawah ambang wajar %.1f km/L.", v.KMPerLiter, threshold),
				MetricValue: v.KMPerLiter,
				DetectedAt:  now,
			})
		}
	}

	// 3. Excessive single fuel fill
	exRows, err := tx.Query(ctx, `
SELECT e.id::text, e.vehicle_id, v.plate_number, e.amount::double precision, COALESCE(e.liters, 0)::double precision, e.created_at
FROM ops_trip_expenses e
JOIN flt_vehicles v ON v.id = e.vehicle_id AND v.tenant_id = e.tenant_id
WHERE e.tenant_id = $1
  AND e.expense_type::text = 'FUEL'
  AND (COALESCE(e.liters, 0) > 85 OR e.amount > 1500000)
ORDER BY e.created_at DESC
LIMIT 30
`, tenantID)
	if err == nil {
		for exRows.Next() {
			var id, plate string
			var vid uuid.UUID
			var amt, lit float64
			var at time.Time
			if exRows.Scan(&id, &vid, &plate, &amt, &lit, &at) == nil {
				resp.Anomalies = append(resp.Anomalies, FuelAnomalyItem{
					ID:          "fill-" + id,
					AnomalyType: "EXCESSIVE_SINGLE_FILL",
					Severity:    "MEDIUM",
					VehicleID:   vid,
					PlateNumber: plate,
					Description: fmt.Sprintf("Pengisian BBM tinggi dalam 1 nota (%.1f L / Rp %.0f).", lit, amt),
					MetricValue: amt,
					DetectedAt:  at,
				})
			}
		}
		exRows.Close()
	}

	resp.AnomalyCount = len(resp.Anomalies)
	return resp, nil
}

func round2(v float64) float64 {
	return math.Round(v*100) / 100
}
