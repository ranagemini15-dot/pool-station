package flt

import (
	"context"
	"errors"
	"fmt"
	"strings"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

// Repository handles PostgreSQL operations for flt_ tables.
type Repository struct{}

// NewRepository creates a new flt Repository.
func NewRepository() *Repository {
	return &Repository{}
}

const vehicleSelectColumns = `
	id,
	tenant_id,
	current_pool_id,
	plate_number,
	qr_code,
	chassis_no,
	engine_no,
	brand,
	model,
	year,
	color,
	category::text,
	transmission,
	fuel_type,
	seat_capacity,
	current_odometer_km,
	service_interval_km,
	next_service_km,
	TO_CHAR(next_service_date, 'YYYY-MM-DD'),
	key_location_note,
	status::text,
	TO_CHAR(purchase_date, 'YYYY-MM-DD'),
	COALESCE(purchase_cost, 0)::double precision,
	COALESCE(monthly_depreciation, 0)::double precision,
	ownership_type::text,
	vendor_id,
	contract_no,
	TO_CHAR(contract_start_date, 'YYYY-MM-DD'),
	TO_CHAR(contract_end_date, 'YYYY-MM-DD'),
	COALESCE(monthly_rental_cost, 0)::double precision,
	km_quota_limit,
	allow_personal_trip,
	allow_external_driver,
	includes_vendor_driver,
	tracking_override,
	tank_capacity_liters::double precision,
	baseline_km_per_liter::double precision,
	default_fuel_type_code,
	COALESCE(annual_fixed_cost_idr, 0)::double precision,
	is_replacement_unit,
	replaces_vehicle_id,
	is_active,
	created_at,
	updated_at
`

func scanVehicle(row pgx.Row) (*Vehicle, error) {
	var v Vehicle
	err := row.Scan(
		&v.ID,
		&v.TenantID,
		&v.CurrentPoolID,
		&v.PlateNumber,
		&v.QRCode,
		&v.ChassisNo,
		&v.EngineNo,
		&v.Brand,
		&v.Model,
		&v.Year,
		&v.Color,
		&v.Category,
		&v.Transmission,
		&v.FuelType,
		&v.SeatCapacity,
		&v.CurrentOdometerKM,
		&v.ServiceIntervalKM,
		&v.NextServiceKM,
		&v.NextServiceDate,
		&v.KeyLocationNote,
		&v.Status,
		&v.PurchaseDate,
		&v.PurchaseCost,
		&v.MonthlyDepreciation,
		&v.OwnershipType,
		&v.VendorID,
		&v.ContractNo,
		&v.ContractStartDate,
		&v.ContractEndDate,
		&v.MonthlyRentalCost,
		&v.KMQuotaLimit,
		&v.AllowPersonalTrip,
		&v.AllowExternalDriver,
		&v.IncludesVendorDriver,
		&v.TrackingOverride,
		&v.TankCapacityLiters,
		&v.BaselineKMPerLiter,
		&v.DefaultFuelTypeCode,
		&v.AnnualFixedCostIDR,
		&v.IsReplacementUnit,
		&v.ReplacesVehicleID,
		&v.IsActive,
		&v.CreatedAt,
		&v.UpdatedAt,
	)
	if err != nil {
		return nil, err
	}
	return &v, nil
}

// ListVehicles returns paginated vehicles with optional filters and an optional anti-IDOR scope clause.
func (r *Repository) ListVehicles(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, filter ListVehiclesFilter, scopeClause string, scopeArgs []any) ([]Vehicle, int, error) {
	conditions := []string{"tenant_id = $1"}
	args := []any{tenantID}
	idx := 2

	if filter.PoolID != nil {
		conditions = append(conditions, fmt.Sprintf("current_pool_id = $%d", idx))
		args = append(args, *filter.PoolID)
		idx++
	}
	if filter.Status != "" {
		conditions = append(conditions, fmt.Sprintf("status = $%d::public.vehicle_status", idx))
		args = append(args, filter.Status)
		idx++
	}
	if filter.OwnershipType != "" {
		conditions = append(conditions, fmt.Sprintf("ownership_type = $%d::public.vehicle_ownership", idx))
		args = append(args, filter.OwnershipType)
		idx++
	}
	if strings.TrimSpace(scopeClause) != "" {
		conditions = append(conditions, scopeClause)
		args = append(args, scopeArgs...)
		idx += len(scopeArgs)
	}

	whereClause := strings.Join(conditions, " AND ")

	var total int
	if err := tx.QueryRow(ctx, fmt.Sprintf(`SELECT COUNT(*) FROM flt_vehicles WHERE %s`, whereClause), args...).Scan(&total); err != nil {
		return nil, 0, fmt.Errorf("count vehicles: %w", err)
	}

	offset := (filter.Page - 1) * filter.Limit
	query := fmt.Sprintf(`
		SELECT %s
		FROM flt_vehicles
		WHERE %s
		ORDER BY plate_number ASC
		LIMIT $%d OFFSET $%d
	`, vehicleSelectColumns, whereClause, idx, idx+1)
	queryArgs := append(append([]any{}, args...), filter.Limit, offset)

	rows, err := tx.Query(ctx, query, queryArgs...)
	if err != nil {
		return nil, 0, fmt.Errorf("list vehicles: %w", err)
	}
	defer rows.Close()

	items := make([]Vehicle, 0)
	for rows.Next() {
		v, err := scanVehicle(rows)
		if err != nil {
			return nil, 0, fmt.Errorf("scan vehicle: %w", err)
		}
		items = append(items, *v)
	}
	if err := rows.Err(); err != nil {
		return nil, 0, fmt.Errorf("iterate vehicles: %w", err)
	}
	return items, total, nil
}

// GetVehicle fetches a single vehicle by tenant and ID.
func (r *Repository) GetVehicle(ctx context.Context, tx pgx.Tx, tenantID, vehicleID uuid.UUID, forUpdate bool) (*Vehicle, error) {
	lockClause := ""
	if forUpdate {
		lockClause = " FOR UPDATE"
	}
	query := fmt.Sprintf(`
		SELECT %s
		FROM flt_vehicles
		WHERE tenant_id = $1 AND id = $2%s
	`, vehicleSelectColumns, lockClause)

	v, err := scanVehicle(tx.QueryRow(ctx, query, tenantID, vehicleID))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, fmt.Errorf("get vehicle: %w", err)
	}
	return v, nil
}

// CreateVehicle inserts a new row into flt_vehicles.
func (r *Repository) CreateVehicle(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, req CreateVehicleRequest, allowPersonal, allowExternal, includesVendor bool) (*Vehicle, error) {
	query := fmt.Sprintf(`
		INSERT INTO flt_vehicles (
			tenant_id,
			current_pool_id,
			plate_number,
			qr_code,
			chassis_no,
			engine_no,
			brand,
			model,
			year,
			color,
			category,
			transmission,
			fuel_type,
			seat_capacity,
			current_odometer_km,
			service_interval_km,
			next_service_km,
			next_service_date,
			key_location_note,
			status,
			purchase_date,
			purchase_cost,
			monthly_depreciation,
			ownership_type,
			vendor_id,
			contract_no,
			contract_start_date,
			contract_end_date,
			monthly_rental_cost,
			km_quota_limit,
			allow_personal_trip,
			allow_external_driver,
			includes_vendor_driver,
			tracking_override,
			tank_capacity_liters,
			baseline_km_per_liter,
			default_fuel_type_code,
			annual_fixed_cost_idr
		) VALUES (
			$1, $2, $3, $4, $5, $6, $7, $8, $9, $10,
			$11::public.vehicle_category,
			COALESCE($12, 'AT'),
			COALESCE($13, 'BENSIN'),
			$14, $15, $16, $17, NULLIF($18, '')::date, $19,
			$20::public.vehicle_status,
			NULLIF($21, '')::date, $22, $23,
			$24::public.vehicle_ownership,
			$25, $26, NULLIF($27, '')::date, NULLIF($28, '')::date, $29, $30,
			$31, $32, $33,
			COALESCE(NULLIF($34, ''), 'DEFAULT'), $35, $36, NULLIF($37, ''), $38
		)
		RETURNING %s
	`, vehicleSelectColumns)

	trackingOverride := "DEFAULT"
	if req.TrackingOverride != nil && strings.TrimSpace(*req.TrackingOverride) != "" {
		trackingOverride = strings.ToUpper(strings.TrimSpace(*req.TrackingOverride))
	}
	annualFixed := 0.0
	if req.AnnualFixedCostIDR != nil && *req.AnnualFixedCostIDR >= 0 {
		annualFixed = *req.AnnualFixedCostIDR
	}

	return scanVehicle(tx.QueryRow(
		ctx,
		query,
		tenantID,
		req.CurrentPoolID,
		req.PlateNumber,
		req.QRCode,
		req.ChassisNo,
		req.EngineNo,
		req.Brand,
		req.Model,
		req.Year,
		req.Color,
		req.Category,
		req.Transmission,
		req.FuelType,
		req.SeatCapacity,
		req.CurrentOdometerKM,
		req.ServiceIntervalKM,
		req.NextServiceKM,
		ptrStr(req.NextServiceDate),
		req.KeyLocationNote,
		req.Status,
		ptrStr(req.PurchaseDate),
		req.PurchaseCost,
		req.MonthlyDepreciation,
		req.OwnershipType,
		req.VendorID,
		req.ContractNo,
		ptrStr(req.ContractStartDate),
		ptrStr(req.ContractEndDate),
		req.MonthlyRentalCost,
		req.KMQuotaLimit,
		allowPersonal,
		allowExternal,
		includesVendor,
		trackingOverride,
		req.TankCapacityLiters,
		req.BaselineKMPerLiter,
		ptrStr(req.DefaultFuelTypeCode),
		annualFixed,
	))
}

// UpdateVehicle persists a merged Vehicle state back to flt_vehicles.
func (r *Repository) UpdateVehicle(ctx context.Context, tx pgx.Tx, v Vehicle) (*Vehicle, error) {
	query := fmt.Sprintf(`
		UPDATE flt_vehicles
		SET
			current_pool_id = $3,
			status = $4::public.vehicle_status,
			current_odometer_km = $5,
			service_interval_km = $6,
			next_service_km = $7,
			next_service_date = NULLIF($8, '')::date,
			key_location_note = $9,
			vendor_id = $10,
			contract_no = $11,
			contract_start_date = NULLIF($12, '')::date,
			contract_end_date = NULLIF($13, '')::date,
			monthly_rental_cost = $14,
			monthly_depreciation = $20,
			km_quota_limit = $15,
			allow_personal_trip = $16,
			allow_external_driver = $17,
			includes_vendor_driver = $18,
			is_active = $19,
			tracking_override = COALESCE(NULLIF($21, ''), 'DEFAULT'),
			tank_capacity_liters = $22,
			baseline_km_per_liter = $23,
			default_fuel_type_code = NULLIF($24, ''),
			annual_fixed_cost_idr = $25
		WHERE tenant_id = $1 AND id = $2
		RETURNING %s
	`, vehicleSelectColumns)

	return scanVehicle(tx.QueryRow(
		ctx,
		query,
		v.TenantID,
		v.ID,
		v.CurrentPoolID,
		v.Status,
		v.CurrentOdometerKM,
		v.ServiceIntervalKM,
		v.NextServiceKM,
		ptrStr(v.NextServiceDate),
		v.KeyLocationNote,
		v.VendorID,
		v.ContractNo,
		ptrStr(v.ContractStartDate),
		ptrStr(v.ContractEndDate),
		v.MonthlyRentalCost,
		v.KMQuotaLimit,
		v.AllowPersonalTrip,
		v.AllowExternalDriver,
		v.IncludesVendorDriver,
		v.IsActive,
		v.MonthlyDepreciation,
		v.TrackingOverride,
		v.TankCapacityLiters,
		v.BaselineKMPerLiter,
		ptrStr(v.DefaultFuelTypeCode),
		v.AnnualFixedCostIDR,
	))
}

// LinkReplacement marks replacementID as a temporary replacement for targetID.
func (r *Repository) LinkReplacement(ctx context.Context, tx pgx.Tx, tenantID, replacementID, targetID uuid.UUID) (*Vehicle, error) {
	query := fmt.Sprintf(`
		UPDATE flt_vehicles
		SET
			is_replacement_unit = true,
			replaces_vehicle_id = $3
		WHERE tenant_id = $1 AND id = $2
		RETURNING %s
	`, vehicleSelectColumns)

	return scanVehicle(tx.QueryRow(ctx, query, tenantID, replacementID, targetID))
}

// ListRentalVendors lists rental vendors with pagination.
func (r *Repository) ListRentalVendors(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, page, limit int) ([]RentalVendor, int, error) {
	var total int
	if err := tx.QueryRow(ctx, `SELECT COUNT(*) FROM flt_rental_vendors WHERE tenant_id = $1`, tenantID).Scan(&total); err != nil {
		return nil, 0, fmt.Errorf("count rental vendors: %w", err)
	}

	offset := (page - 1) * limit
	const query = `
		SELECT id, tenant_id, name, pic_name, pic_phone, emergency_phone, sla_notes, is_active, created_at, updated_at
		FROM flt_rental_vendors
		WHERE tenant_id = $1
		ORDER BY name ASC
		LIMIT $2 OFFSET $3
	`
	rows, err := tx.Query(ctx, query, tenantID, limit, offset)
	if err != nil {
		return nil, 0, fmt.Errorf("list rental vendors: %w", err)
	}
	defer rows.Close()

	items := make([]RentalVendor, 0)
	for rows.Next() {
		var v RentalVendor
		if err := rows.Scan(
			&v.ID, &v.TenantID, &v.Name, &v.PICName, &v.PICPhone,
			&v.EmergencyPhone, &v.SLANotes, &v.IsActive, &v.CreatedAt, &v.UpdatedAt,
		); err != nil {
			return nil, 0, fmt.Errorf("scan rental vendor: %w", err)
		}
		items = append(items, v)
	}
	return items, total, rows.Err()
}

// CreateRentalVendor inserts a new vendor row.
func (r *Repository) CreateRentalVendor(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, req CreateRentalVendorRequest) (*RentalVendor, error) {
	const query = `
		INSERT INTO flt_rental_vendors (tenant_id, name, pic_name, pic_phone, emergency_phone, sla_notes)
		VALUES ($1, $2, $3, $4, $5, $6)
		RETURNING id, tenant_id, name, pic_name, pic_phone, emergency_phone, sla_notes, is_active, created_at, updated_at
	`
	var v RentalVendor
	err := tx.QueryRow(ctx, query, tenantID, req.Name, req.PICName, req.PICPhone, req.EmergencyPhone, req.SLANotes).Scan(
		&v.ID, &v.TenantID, &v.Name, &v.PICName, &v.PICPhone,
		&v.EmergencyPhone, &v.SLANotes, &v.IsActive, &v.CreatedAt, &v.UpdatedAt,
	)
	if err != nil {
		return nil, err
	}
	return &v, nil
}

// ListVehicleDocuments lists legal documents for a vehicle ordered by expiry_date ASC.
func (r *Repository) ListVehicleDocuments(ctx context.Context, tx pgx.Tx, tenantID, vehicleID uuid.UUID) ([]VehicleDocument, error) {
	const query = `
		SELECT
			id, tenant_id, vehicle_id, doc_type::text, doc_number,
			TO_CHAR(expiry_date, 'YYYY-MM-DD'),
			COALESCE(cost_amount, 0)::double precision,
			file_url, reminder_h30_sent, reminder_h7_sent, reminder_h1_sent,
			created_at, updated_at
		FROM flt_vehicle_documents
		WHERE tenant_id = $1 AND vehicle_id = $2
		ORDER BY expiry_date ASC
	`
	rows, err := tx.Query(ctx, query, tenantID, vehicleID)
	if err != nil {
		return nil, fmt.Errorf("list vehicle documents: %w", err)
	}
	defer rows.Close()

	docs := make([]VehicleDocument, 0)
	for rows.Next() {
		var d VehicleDocument
		if err := rows.Scan(
			&d.ID, &d.TenantID, &d.VehicleID, &d.DocType, &d.DocNumber,
			&d.ExpiryDate, &d.CostAmount, &d.FileURL,
			&d.ReminderH30Sent, &d.ReminderH7Sent, &d.ReminderH1Sent,
			&d.CreatedAt, &d.UpdatedAt,
		); err != nil {
			return nil, fmt.Errorf("scan vehicle document: %w", err)
		}
		docs = append(docs, d)
	}
	return docs, rows.Err()
}

// CreateVehicleDocument inserts a legal document row for a vehicle.
func (r *Repository) CreateVehicleDocument(ctx context.Context, tx pgx.Tx, tenantID, vehicleID uuid.UUID, req CreateVehicleDocumentRequest) (*VehicleDocument, error) {
	const query = `
		INSERT INTO flt_vehicle_documents (
			tenant_id, vehicle_id, doc_type, doc_number, expiry_date, cost_amount, file_url
		) VALUES (
			$1, $2, $3::public.vehicle_doc_type, $4, $5::date, $6, $7
		)
		RETURNING
			id, tenant_id, vehicle_id, doc_type::text, doc_number,
			TO_CHAR(expiry_date, 'YYYY-MM-DD'),
			COALESCE(cost_amount, 0)::double precision,
			file_url, reminder_h30_sent, reminder_h7_sent, reminder_h1_sent,
			created_at, updated_at
	`
	var d VehicleDocument
	err := tx.QueryRow(ctx, query, tenantID, vehicleID, req.DocType, req.DocNumber, req.ExpiryDate, req.CostAmount, req.FileURL).Scan(
		&d.ID, &d.TenantID, &d.VehicleID, &d.DocType, &d.DocNumber,
		&d.ExpiryDate, &d.CostAmount, &d.FileURL,
		&d.ReminderH30Sent, &d.ReminderH7Sent, &d.ReminderH1Sent,
		&d.CreatedAt, &d.UpdatedAt,
	)
	if err != nil {
		return nil, err
	}
	return &d, nil
}

// ListFleetCards lists E-Toll / fuel cards with optional filters and pagination.
func (r *Repository) ListFleetCards(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, filter ListFleetCardsFilter) ([]FleetCard, int, error) {
	conditions := []string{"tenant_id = $1"}
	args := []any{tenantID}
	idx := 2

	if filter.VehicleID != nil {
		conditions = append(conditions, fmt.Sprintf("vehicle_id = $%d", idx))
		args = append(args, *filter.VehicleID)
		idx++
	}
	if filter.CardType != "" {
		conditions = append(conditions, fmt.Sprintf("card_type = $%d::public.fleet_card_type", idx))
		args = append(args, filter.CardType)
		idx++
	}

	whereClause := strings.Join(conditions, " AND ")
	var total int
	if err := tx.QueryRow(ctx, fmt.Sprintf(`SELECT COUNT(*) FROM flt_fleet_cards WHERE %s`, whereClause), args...).Scan(&total); err != nil {
		return nil, 0, fmt.Errorf("count fleet cards: %w", err)
	}

	offset := (filter.Page - 1) * filter.Limit
	query := fmt.Sprintf(`
		SELECT id, tenant_id, vehicle_id, card_type::text, card_number, provider,
		       COALESCE(last_balance, 0)::double precision, is_active, created_at, updated_at
		FROM flt_fleet_cards
		WHERE %s
		ORDER BY card_type ASC, card_number ASC
		LIMIT $%d OFFSET $%d
	`, whereClause, idx, idx+1)
	queryArgs := append(append([]any{}, args...), filter.Limit, offset)

	rows, err := tx.Query(ctx, query, queryArgs...)
	if err != nil {
		return nil, 0, fmt.Errorf("list fleet cards: %w", err)
	}
	defer rows.Close()

	cards := make([]FleetCard, 0)
	for rows.Next() {
		var c FleetCard
		if err := rows.Scan(
			&c.ID, &c.TenantID, &c.VehicleID, &c.CardType, &c.CardNumber,
			&c.Provider, &c.LastBalance, &c.IsActive, &c.CreatedAt, &c.UpdatedAt,
		); err != nil {
			return nil, 0, fmt.Errorf("scan fleet card: %w", err)
		}
		cards = append(cards, c)
	}
	return cards, total, rows.Err()
}

// CreateFleetCard inserts a new E-Toll or fuel card row.
func (r *Repository) CreateFleetCard(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, req CreateFleetCardRequest) (*FleetCard, error) {
	const query = `
		INSERT INTO flt_fleet_cards (tenant_id, vehicle_id, card_type, card_number, provider, last_balance)
		VALUES ($1, $2, $3::public.fleet_card_type, $4, $5, $6)
		RETURNING id, tenant_id, vehicle_id, card_type::text, card_number, provider,
		          COALESCE(last_balance, 0)::double precision, is_active, created_at, updated_at
	`
	var c FleetCard
	err := tx.QueryRow(ctx, query, tenantID, req.VehicleID, req.CardType, req.CardNumber, req.Provider, req.LastBalance).Scan(
		&c.ID, &c.TenantID, &c.VehicleID, &c.CardType, &c.CardNumber,
		&c.Provider, &c.LastBalance, &c.IsActive, &c.CreatedAt, &c.UpdatedAt,
	)
	if err != nil {
		return nil, err
	}
	return &c, nil
}

func ptrStr(p *string) string {
	if p == nil {
		return ""
	}
	return strings.TrimSpace(*p)
}
