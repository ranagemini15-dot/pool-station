package ops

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

// Repository handles PostgreSQL & PostGIS operations for ops_ tables.
type Repository struct{}

// NewRepository creates a new ops Repository.
func NewRepository() *Repository {
	return &Repository{}
}

// ListInspectionTemplates returns dynamic inspection checklist items.
func (r *Repository) ListInspectionTemplates(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, vehicleCategory string, includeInactive bool) ([]InspectionTemplate, error) {
	conditions := []string{"tenant_id = $1"}
	if !includeInactive {
		conditions = append(conditions, "is_active = true")
	}
	args := []any{tenantID}
	if vehicleCategory != "" {
		conditions = append(conditions, "vehicle_category = $2::public.vehicle_category")
		args = append(args, vehicleCategory)
	}

	query := fmt.Sprintf(`
		SELECT id, tenant_id, vehicle_category::text, item_code, item_label, is_required, sort_order, is_active
		FROM ops_inspection_templates
		WHERE %s
		ORDER BY vehicle_category ASC, sort_order ASC, item_code ASC
	`, strings.Join(conditions, " AND "))

	rows, err := tx.Query(ctx, query, args...)
	if err != nil {
		return nil, fmt.Errorf("list inspection templates: %w", err)
	}
	defer rows.Close()

	items := make([]InspectionTemplate, 0)
	for rows.Next() {
		var t InspectionTemplate
		if err := rows.Scan(&t.ID, &t.TenantID, &t.VehicleCategory, &t.ItemCode, &t.ItemLabel, &t.IsRequired, &t.SortOrder, &t.IsActive); err != nil {
			return nil, fmt.Errorf("scan inspection template: %w", err)
		}
		items = append(items, t)
	}
	return items, rows.Err()
}

// GetInspectionTemplateByID retrieves a single inspection template row.
func (r *Repository) GetInspectionTemplateByID(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID, forUpdate bool) (*InspectionTemplate, error) {
	lock := ""
	if forUpdate {
		lock = " FOR UPDATE"
	}
	query := fmt.Sprintf(`
		SELECT id, tenant_id, vehicle_category::text, item_code, item_label, is_required, sort_order, is_active
		FROM ops_inspection_templates
		WHERE tenant_id = $1 AND id = $2%s
	`, lock)
	var t InspectionTemplate
	err := tx.QueryRow(ctx, query, tenantID, id).Scan(
		&t.ID, &t.TenantID, &t.VehicleCategory, &t.ItemCode, &t.ItemLabel, &t.IsRequired, &t.SortOrder, &t.IsActive,
	)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, fmt.Errorf("get inspection template: %w", err)
	}
	return &t, nil
}

// CreateInspectionTemplate inserts a new checklist item template.
func (r *Repository) CreateInspectionTemplate(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, req CreateInspectionTemplateRequest, isRequired, isActive bool) (*InspectionTemplate, error) {
	const query = `
		INSERT INTO ops_inspection_templates (
			tenant_id, vehicle_category, item_code, item_label, is_required, sort_order, is_active
		) VALUES (
			$1, $2::public.vehicle_category, $3, $4, $5, $6, $7
		)
		RETURNING id, tenant_id, vehicle_category::text, item_code, item_label, is_required, sort_order, is_active
	`
	var t InspectionTemplate
	err := tx.QueryRow(ctx, query, tenantID, req.VehicleCategory, req.ItemCode, req.ItemLabel, isRequired, req.SortOrder, isActive).Scan(
		&t.ID, &t.TenantID, &t.VehicleCategory, &t.ItemCode, &t.ItemLabel, &t.IsRequired, &t.SortOrder, &t.IsActive,
	)
	if err != nil {
		return nil, err
	}
	return &t, nil
}

// UpdateInspectionTemplate updates an existing checklist item template.
func (r *Repository) UpdateInspectionTemplate(ctx context.Context, tx pgx.Tx, t InspectionTemplate) (*InspectionTemplate, error) {
	const query = `
		UPDATE ops_inspection_templates
		SET item_label = $3, is_required = $4, sort_order = $5, is_active = $6
		WHERE tenant_id = $1 AND id = $2
		RETURNING id, tenant_id, vehicle_category::text, item_code, item_label, is_required, sort_order, is_active
	`
	var updated InspectionTemplate
	err := tx.QueryRow(ctx, query, t.TenantID, t.ID, t.ItemLabel, t.IsRequired, t.SortOrder, t.IsActive).Scan(
		&updated.ID, &updated.TenantID, &updated.VehicleCategory, &updated.ItemCode, &updated.ItemLabel, &updated.IsRequired, &updated.SortOrder, &updated.IsActive,
	)
	if err != nil {
		return nil, fmt.Errorf("update inspection template: %w", err)
	}
	return &updated, nil
}

// GetBookingContextForUpdate locks booking and joins vehicle details needed for check-out/in.
func (r *Repository) GetBookingContextForUpdate(ctx context.Context, tx pgx.Tx, tenantID, bookingID uuid.UUID) (*BookingContext, error) {
	const query = `
		SELECT
			b.id,
			b.vehicle_id,
			b.status::text,
			b.pickup_pool_id,
			b.return_pool_id,
			b.cost_center_code,
			v.qr_code,
			v.current_odometer_km,
			v.current_pool_id,
			v.status::text
		FROM bkg_bookings b
		INNER JOIN flt_vehicles v ON v.id = b.vehicle_id AND v.tenant_id = b.tenant_id
		WHERE b.tenant_id = $1 AND b.id = $2
		FOR UPDATE OF b, v
	`

	var bc BookingContext
	err := tx.QueryRow(ctx, query, tenantID, bookingID).Scan(
		&bc.ID, &bc.VehicleID, &bc.Status, &bc.PickupPoolID, &bc.ReturnPoolID, &bc.CostCenterCode,
		&bc.VehicleQRCode, &bc.VehicleOdometerKM, &bc.VehiclePoolID, &bc.VehicleStatus,
	)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, fmt.Errorf("get booking context: %w", err)
	}
	return &bc, nil
}

// GetPoolDistanceAndRadius computes distance in meters using PostGIS ST_Distance against sys_pools.location.
func (r *Repository) GetPoolDistanceAndRadius(ctx context.Context, tx pgx.Tx, tenantID, poolID uuid.UUID, gps GpsPoint) (distanceM int, poolRadiusM int, found bool, err error) {
	const query = `
		SELECT
			ROUND(ST_Distance(location, ST_SetSRID(ST_MakePoint($4, $3), 4326)::geography))::int AS distance_m,
			radius_meters
		FROM sys_pools
		WHERE tenant_id = $1 AND id = $2
	`
	err = tx.QueryRow(ctx, query, tenantID, poolID, gps.Latitude, gps.Longitude).Scan(&distanceM, &poolRadiusM)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return 0, 0, false, nil
		}
		return 0, 0, false, fmt.Errorf("compute pool distance: %w", err)
	}
	return distanceM, poolRadiusM, true, nil
}

// GetPolicyCheckinRadius reads pool_checkin_radius_meters from sys_tenant_policies.
func (r *Repository) GetPolicyCheckinRadius(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID) (int, error) {
	const query = `SELECT pool_checkin_radius_meters FROM sys_tenant_policies WHERE tenant_id = $1`
	var radius int
	err := tx.QueryRow(ctx, query, tenantID).Scan(&radius)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return 200, nil
		}
		return 0, fmt.Errorf("get policy checkin radius: %w", err)
	}
	return radius, nil
}

// InsertHandover persists a CHECK_OUT or CHECK_IN row in ops_vehicle_handovers.
func (r *Repository) InsertHandover(
	ctx context.Context,
	tx pgx.Tx,
	tenantID, bookingID, actorID uuid.UUID,
	handoverType string,
	req HandoverRequest,
	distanceFromPoolM *int,
) (*VehicleHandover, error) {
	checklist := req.ChecklistResult
	if checklist == nil {
		checklist = map[string]bool{}
	}
	photos := req.PhotoURLs
	if photos == nil {
		photos = []string{}
	}
	checklistJSON, err := json.Marshal(checklist)
	if err != nil {
		return nil, fmt.Errorf("marshal checklist: %w", err)
	}
	photosJSON, err := json.Marshal(photos)
	if err != nil {
		return nil, fmt.Errorf("marshal photo_urls: %w", err)
	}

	var lat, lon *float64
	if req.GPS != nil {
		lat = &req.GPS.Latitude
		lon = &req.GPS.Longitude
	}

	const query = `
		INSERT INTO ops_vehicle_handovers (
			tenant_id,
			booking_id,
			handover_type,
			actor_id,
			odometer_km,
			fuel_level_pct,
			fleet_card_id,
			card_balance,
			checklist_result,
			photo_urls,
			gps_point,
			distance_from_pool_m,
			notes
		) VALUES (
			$1, $2, $3::public.handover_type, $4, $5, $6, $7, $8,
			$9::jsonb, $10::jsonb,
			CASE WHEN $11::double precision IS NOT NULL AND $12::double precision IS NOT NULL
			     THEN ST_SetSRID(ST_MakePoint($12::double precision, $11::double precision), 4326)::geography
			     ELSE NULL END,
			$13, $14
		)
		RETURNING
			id, tenant_id, booking_id, handover_type::text, actor_id, odometer_km,
			fuel_level_pct, fleet_card_id, card_balance::double precision,
			checklist_result, photo_urls,
			ST_Y(gps_point::geometry), ST_X(gps_point::geometry),
			distance_from_pool_m, security_verified_by, security_gate_at, notes, recorded_at
	`

	var (
		h           VehicleHandover
		rawCheck    []byte
		rawPhotos   []byte
		resLat      *float64
		resLon      *float64
	)
	err = tx.QueryRow(
		ctx,
		query,
		tenantID, bookingID, handoverType, actorID, req.OdometerKM, req.FuelLevelPct,
		req.FleetCardID, req.CardBalance, checklistJSON, photosJSON, lat, lon, distanceFromPoolM, req.Notes,
	).Scan(
		&h.ID, &h.TenantID, &h.BookingID, &h.HandoverType, &h.ActorID, &h.OdometerKM,
		&h.FuelLevelPct, &h.FleetCardID, &h.CardBalance,
		&rawCheck, &rawPhotos,
		&resLat, &resLon,
		&h.DistanceFromPoolM, &h.SecurityVerifiedBy, &h.SecurityGateAt, &h.Notes, &h.RecordedAt,
	)
	if err != nil {
		return nil, err
	}
	_ = json.Unmarshal(rawCheck, &h.ChecklistResult)
	_ = json.Unmarshal(rawPhotos, &h.PhotoURLs)
	if resLat != nil && resLon != nil {
		h.GPS = &GpsPoint{Latitude: *resLat, Longitude: *resLon}
	}
	return &h, nil
}

// UpdateBookingStatus updates bkg_bookings.status.
func (r *Repository) UpdateBookingStatus(ctx context.Context, tx pgx.Tx, tenantID, bookingID uuid.UUID, status string) error {
	_, err := tx.Exec(ctx, `UPDATE bkg_bookings SET status = $3::public.booking_status WHERE tenant_id = $1 AND id = $2`, tenantID, bookingID, status)
	return err
}

// UpdateVehicleAfterHandover updates vehicle status, odometer, and optionally current_pool_id.
func (r *Repository) UpdateVehicleAfterHandover(ctx context.Context, tx pgx.Tx, tenantID, vehicleID uuid.UUID, status string, odometerKM int, newPoolID *uuid.UUID) error {
	const query = `
		UPDATE flt_vehicles
		SET
			status = $3::public.vehicle_status,
			current_odometer_km = $4,
			current_pool_id = COALESCE($5, current_pool_id)
		WHERE tenant_id = $1 AND id = $2
	`
	_, err := tx.Exec(ctx, query, tenantID, vehicleID, status, odometerKM, newPoolID)
	return err
}

// UpdateFleetCardBalance updates last_balance on flt_fleet_cards.
func (r *Repository) UpdateFleetCardBalance(ctx context.Context, tx pgx.Tx, tenantID, cardID uuid.UUID, balance float64) error {
	_, err := tx.Exec(ctx, `UPDATE flt_fleet_cards SET last_balance = $3 WHERE tenant_id = $1 AND id = $2`, tenantID, cardID, balance)
	return err
}

// InsertTripExpense persists a row in ops_trip_expenses.
func (r *Repository) InsertTripExpense(ctx context.Context, tx pgx.Tx, tenantID, bookingID, vehicleID, submittedBy uuid.UUID, req CreateExpenseRequest) (*TripExpense, error) {
	const query = `
		INSERT INTO ops_trip_expenses (
			tenant_id, booking_id, vehicle_id, fleet_card_id, expense_type,
			amount, liters, fuel_type_code, unit_price_per_liter, is_full_tank,
			cost_center_code, receipt_url, billed_to, submitted_by
		) VALUES (
			$1, $2, $3, $4, $5::public.expense_type,
			$6, $7, NULLIF($8, ''), $9, $10,
			$11, $12, $13::public.cost_bearer_type, $14
		)
		RETURNING
			id, tenant_id, booking_id, vehicle_id, fleet_card_id, expense_type::text,
			amount::double precision, liters::double precision,
			fuel_type_code, unit_price_per_liter::double precision, COALESCE(is_full_tank, FALSE),
			cost_center_code, receipt_url, billed_to::text, submitted_by, created_at
	`
	fuelCode := ""
	if req.FuelTypeCode != nil {
		fuelCode = strings.ToUpper(strings.TrimSpace(*req.FuelTypeCode))
	}
	var e TripExpense
	err := tx.QueryRow(
		ctx, query,
		tenantID, bookingID, vehicleID, req.FleetCardID, req.ExpenseType,
		req.Amount, req.Liters, fuelCode, req.UnitPricePerLiter, req.IsFullTank,
		req.CostCenterCode, req.ReceiptURL, req.BilledTo, submittedBy,
	).Scan(
		&e.ID, &e.TenantID, &e.BookingID, &e.VehicleID, &e.FleetCardID, &e.ExpenseType,
		&e.Amount, &e.Liters,
		&e.FuelTypeCode, &e.UnitPricePerLiter, &e.IsFullTank,
		&e.CostCenterCode, &e.ReceiptURL, &e.BilledTo, &e.SubmittedBy, &e.CreatedAt,
	)
	if err != nil {
		return nil, err
	}
	return &e, nil
}

const workOrderSelectColumns = `
	id, tenant_id, vehicle_id, vendor_id, order_type::text, status::text,
	is_unsafe_to_drive, workshop_name, odometer_at_service, issue_summary,
	blocked_range::text,
	COALESCE(parts_cost, 0)::double precision,
	COALESCE(labor_cost, 0)::double precision,
	TO_CHAR(warranty_until, 'YYYY-MM-DD'),
	estimated_finish_at, reported_by, completed_at, created_at, updated_at
`

func scanWorkOrder(row pgx.Row) (*WorkOrder, error) {
	var wo WorkOrder
	err := row.Scan(
		&wo.ID, &wo.TenantID, &wo.VehicleID, &wo.VendorID, &wo.OrderType, &wo.Status,
		&wo.IsUnsafeToDrive, &wo.WorkshopName, &wo.OdometerAtService, &wo.IssueSummary,
		&wo.BlockedRange, &wo.PartsCost, &wo.LaborCost, &wo.WarrantyUntil,
		&wo.EstimatedFinishAt, &wo.ReportedBy, &wo.CompletedAt, &wo.CreatedAt, &wo.UpdatedAt,
	)
	if err != nil {
		return nil, err
	}
	return &wo, nil
}

// ListWorkOrders lists work orders with optional filters and pagination.
func (r *Repository) ListWorkOrders(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, filter ListWorkOrdersFilter) ([]WorkOrder, int, error) {
	conditions := []string{"tenant_id = $1"}
	args := []any{tenantID}
	idx := 2

	if filter.VehicleID != nil {
		conditions = append(conditions, fmt.Sprintf("vehicle_id = $%d", idx))
		args = append(args, *filter.VehicleID)
		idx++
	}
	if filter.Status != "" {
		conditions = append(conditions, fmt.Sprintf("status = $%d::public.work_order_status", idx))
		args = append(args, filter.Status)
		idx++
	}

	whereClause := strings.Join(conditions, " AND ")
	var total int
	if err := tx.QueryRow(ctx, fmt.Sprintf(`SELECT COUNT(*) FROM ops_work_orders WHERE %s`, whereClause), args...).Scan(&total); err != nil {
		return nil, 0, fmt.Errorf("count work orders: %w", err)
	}

	offset := (filter.Page - 1) * filter.Limit
	query := fmt.Sprintf(`
		SELECT %s
		FROM ops_work_orders
		WHERE %s
		ORDER BY created_at DESC
		LIMIT $%d OFFSET $%d
	`, workOrderSelectColumns, whereClause, idx, idx+1)
	queryArgs := append(append([]any{}, args...), filter.Limit, offset)

	rows, err := tx.Query(ctx, query, queryArgs...)
	if err != nil {
		return nil, 0, fmt.Errorf("list work orders: %w", err)
	}
	defer rows.Close()

	items := make([]WorkOrder, 0)
	for rows.Next() {
		wo, err := scanWorkOrder(rows)
		if err != nil {
			return nil, 0, fmt.Errorf("scan work order: %w", err)
		}
		items = append(items, *wo)
	}
	return items, total, rows.Err()
}

// CreateWorkOrder inserts a new ops_work_orders row.
func (r *Repository) CreateWorkOrder(ctx context.Context, tx pgx.Tx, tenantID, reportedBy uuid.UUID, req CreateWorkOrderRequest) (*WorkOrder, error) {
	query := fmt.Sprintf(`
		INSERT INTO ops_work_orders (
			tenant_id, vehicle_id, vendor_id, order_type, status, is_unsafe_to_drive,
			workshop_name, odometer_at_service, issue_summary, blocked_range,
			parts_cost, labor_cost, warranty_until, estimated_finish_at, reported_by
		) VALUES (
			$1, $2, $3, $4::public.work_order_type, 'OPEN'::public.work_order_status, $5,
			$6, $7, $8,
			CASE WHEN $9::timestamptz IS NOT NULL AND $10::timestamptz IS NOT NULL
			     THEN tstzrange($9::timestamptz, $10::timestamptz, '[)')
			     ELSE NULL END,
			$11, $12, NULLIF($13, '')::date, $14, $15
		)
		RETURNING %s
	`, workOrderSelectColumns)

	var warranty string
	if req.WarrantyUntil != nil {
		warranty = strings.TrimSpace(*req.WarrantyUntil)
	}
	return scanWorkOrder(tx.QueryRow(
		ctx, query,
		tenantID, req.VehicleID, req.VendorID, req.OrderType, req.IsUnsafeToDrive,
		req.WorkshopName, req.OdometerAtService, req.IssueSummary,
		req.StartTime, req.EndTime, req.PartsCost, req.LaborCost, warranty, req.EstimatedFinishAt, reportedBy,
	))
}

// SetVehicleMaintenanceStatus updates flt_vehicles.status.
func (r *Repository) SetVehicleMaintenanceStatus(ctx context.Context, tx pgx.Tx, tenantID, vehicleID uuid.UUID, status string) error {
	_, err := tx.Exec(ctx, `UPDATE flt_vehicles SET status = $3::public.vehicle_status WHERE tenant_id = $1 AND id = $2`, tenantID, vehicleID, status)
	return err
}

// GetWorkOrderForUpdate locks and fetches a single work order.
func (r *Repository) GetWorkOrderForUpdate(ctx context.Context, tx pgx.Tx, tenantID, woID uuid.UUID) (*WorkOrder, error) {
	query := fmt.Sprintf(`SELECT %s FROM ops_work_orders WHERE tenant_id = $1 AND id = $2 FOR UPDATE`, workOrderSelectColumns)
	wo, err := scanWorkOrder(tx.QueryRow(ctx, query, tenantID, woID))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, fmt.Errorf("get work order: %w", err)
	}
	return wo, nil
}

// UpdateWorkOrderStatus updates status, costs, and completed_at on a work order.
func (r *Repository) UpdateWorkOrderStatus(ctx context.Context, tx pgx.Tx, tenantID, woID uuid.UUID, status string, partsCost, laborCost float64) (*WorkOrder, error) {
	query := fmt.Sprintf(`
		UPDATE ops_work_orders
		SET
			status = $3::public.work_order_status,
			parts_cost = $4,
			labor_cost = $5,
			completed_at = CASE WHEN $3 = 'COMPLETED' THEN NOW() ELSE completed_at END
		WHERE tenant_id = $1 AND id = $2
		RETURNING %s
	`, workOrderSelectColumns)
	return scanWorkOrder(tx.QueryRow(ctx, query, tenantID, woID, status, partsCost, laborCost))
}

// HasOtherActiveWorkOrders checks if a vehicle has any remaining OPEN/IN_PROGRESS/WAITING_PARTS work orders.
func (r *Repository) HasOtherActiveWorkOrders(ctx context.Context, tx pgx.Tx, tenantID, vehicleID, excludeWOID uuid.UUID) (bool, error) {
	const query = `
		SELECT EXISTS (
			SELECT 1
			FROM ops_work_orders
			WHERE tenant_id = $1
			  AND vehicle_id = $2
			  AND id <> $3
			  AND status IN ('OPEN'::public.work_order_status, 'IN_PROGRESS'::public.work_order_status, 'WAITING_PARTS'::public.work_order_status)
		)
	`
	var exists bool
	if err := tx.QueryRow(ctx, query, tenantID, vehicleID, excludeWOID).Scan(&exists); err != nil {
		return false, fmt.Errorf("check active work orders: %w", err)
	}
	return exists, nil
}

// ListIncidents lists incident reports with optional filters and pagination.
func (r *Repository) ListIncidents(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, filter ListIncidentsFilter) ([]IncidentReport, int, error) {
	conditions := []string{"tenant_id = $1"}
	args := []any{tenantID}
	idx := 2

	if filter.VehicleID != nil {
		conditions = append(conditions, fmt.Sprintf("vehicle_id = $%d", idx))
		args = append(args, *filter.VehicleID)
		idx++
	}
	if filter.IncidentType != "" {
		conditions = append(conditions, fmt.Sprintf("incident_type = $%d::public.incident_type", idx))
		args = append(args, filter.IncidentType)
		idx++
	}

	whereClause := strings.Join(conditions, " AND ")
	var total int
	if err := tx.QueryRow(ctx, fmt.Sprintf(`SELECT COUNT(*) FROM ops_incident_reports WHERE %s`, whereClause), args...).Scan(&total); err != nil {
		return nil, 0, fmt.Errorf("count incidents: %w", err)
	}

	offset := (filter.Page - 1) * filter.Limit
	query := fmt.Sprintf(`
		SELECT
			id, tenant_id, booking_id, vehicle_id, incident_type::text, chronology,
			ST_Y(location::geometry), ST_X(location::geometry),
			photo_urls, insurance_claim_no, COALESCE(own_risk_amount, 0)::double precision,
			billed_to::text, work_order_id, reported_by, occurred_at, created_at
		FROM ops_incident_reports
		WHERE %s
		ORDER BY occurred_at DESC, created_at DESC
		LIMIT $%d OFFSET $%d
	`, whereClause, idx, idx+1)
	queryArgs := append(append([]any{}, args...), filter.Limit, offset)

	rows, err := tx.Query(ctx, query, queryArgs...)
	if err != nil {
		return nil, 0, fmt.Errorf("list incidents: %w", err)
	}
	defer rows.Close()

	items := make([]IncidentReport, 0)
	for rows.Next() {
		var (
			ir        IncidentReport
			rawPhotos []byte
			resLat    *float64
			resLon    *float64
		)
		if err := rows.Scan(
			&ir.ID, &ir.TenantID, &ir.BookingID, &ir.VehicleID, &ir.IncidentType, &ir.Chronology,
			&resLat, &resLon,
			&rawPhotos, &ir.InsuranceClaimNo, &ir.OwnRiskAmount,
			&ir.BilledTo, &ir.WorkOrderID, &ir.ReportedBy, &ir.OccurredAt, &ir.CreatedAt,
		); err != nil {
			return nil, 0, fmt.Errorf("scan incident: %w", err)
		}
		_ = json.Unmarshal(rawPhotos, &ir.PhotoURLs)
		if resLat != nil && resLon != nil {
			ir.Location = &GpsPoint{Latitude: *resLat, Longitude: *resLon}
		}
		items = append(items, ir)
	}
	return items, total, rows.Err()
}

// InsertIncident persists a row in ops_incident_reports.
func (r *Repository) InsertIncident(ctx context.Context, tx pgx.Tx, tenantID, reportedBy uuid.UUID, req CreateIncidentRequest) (*IncidentReport, error) {
	photos := req.PhotoURLs
	if photos == nil {
		photos = []string{}
	}
	photosJSON, err := json.Marshal(photos)
	if err != nil {
		return nil, fmt.Errorf("marshal incident photo_urls: %w", err)
	}

	var lat, lon *float64
	if req.Location != nil {
		lat = &req.Location.Latitude
		lon = &req.Location.Longitude
	}

	const query = `
		INSERT INTO ops_incident_reports (
			tenant_id, booking_id, vehicle_id, incident_type, chronology,
			location, photo_urls, insurance_claim_no, own_risk_amount, billed_to,
			work_order_id, reported_by, occurred_at
		) VALUES (
			$1, $2, $3, $4::public.incident_type, $5,
			CASE WHEN $6::double precision IS NOT NULL AND $7::double precision IS NOT NULL
			     THEN ST_SetSRID(ST_MakePoint($7::double precision, $6::double precision), 4326)::geography
			     ELSE NULL END,
			$8::jsonb, $9, $10, NULLIF($11, '')::public.cost_bearer_type,
			$12, $13, $14
		)
		RETURNING
			id, tenant_id, booking_id, vehicle_id, incident_type::text, chronology,
			ST_Y(location::geometry), ST_X(location::geometry),
			photo_urls, insurance_claim_no, COALESCE(own_risk_amount, 0)::double precision,
			billed_to::text, work_order_id, reported_by, occurred_at, created_at
	`

	var billedTo string
	if req.BilledTo != nil {
		billedTo = strings.ToUpper(strings.TrimSpace(*req.BilledTo))
	}

	var (
		ir        IncidentReport
		rawPhotos []byte
		resLat    *float64
		resLon    *float64
	)
	err = tx.QueryRow(
		ctx, query,
		tenantID, req.BookingID, req.VehicleID, req.IncidentType, req.Chronology,
		lat, lon, photosJSON, req.InsuranceClaimNo, req.OwnRiskAmount, billedTo,
		req.WorkOrderID, reportedBy, req.OccurredAt,
	).Scan(
		&ir.ID, &ir.TenantID, &ir.BookingID, &ir.VehicleID, &ir.IncidentType, &ir.Chronology,
		&resLat, &resLon,
		&rawPhotos, &ir.InsuranceClaimNo, &ir.OwnRiskAmount,
		&ir.BilledTo, &ir.WorkOrderID, &ir.ReportedBy, &ir.OccurredAt, &ir.CreatedAt,
	)
	if err != nil {
		return nil, err
	}
	_ = json.Unmarshal(rawPhotos, &ir.PhotoURLs)
	if resLat != nil && resLon != nil {
		ir.Location = &GpsPoint{Latitude: *resLat, Longitude: *resLon}
	}
	return &ir, nil
}

// FindBookingByViolationTime locates the booking active on vehicleID at violationAt.
func (r *Repository) FindBookingByViolationTime(ctx context.Context, tx pgx.Tx, tenantID, vehicleID uuid.UUID, violationAt time.Time) (*uuid.UUID, error) {
	const query = `
		SELECT id
		FROM bkg_bookings
		WHERE tenant_id = $1
		  AND vehicle_id = $2
		  AND start_time <= $3
		  AND end_time >= $3
		  AND status IN (
			'CHECKED_OUT'::public.booking_status,
			'CHECKED_IN'::public.booking_status,
			'COMPLETED'::public.booking_status,
			'APPROVED'::public.booking_status
		  )
		ORDER BY start_time DESC
		LIMIT 1
	`
	var bookingID uuid.UUID
	err := tx.QueryRow(ctx, query, tenantID, vehicleID, violationAt).Scan(&bookingID)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, fmt.Errorf("find booking by violation time: %w", err)
	}
	return &bookingID, nil
}

// ListTrafficFines lists E-TLE traffic fines with optional filters and pagination.
func (r *Repository) ListTrafficFines(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, filter ListTrafficFinesFilter) ([]TrafficFine, int, error) {
	conditions := []string{"tenant_id = $1"}
	args := []any{tenantID}
	idx := 2

	if filter.VehicleID != nil {
		conditions = append(conditions, fmt.Sprintf("vehicle_id = $%d", idx))
		args = append(args, *filter.VehicleID)
		idx++
	}
	if filter.Status != "" {
		conditions = append(conditions, fmt.Sprintf("status = $%d::public.fine_status", idx))
		args = append(args, filter.Status)
		idx++
	}

	whereClause := strings.Join(conditions, " AND ")
	var total int
	if err := tx.QueryRow(ctx, fmt.Sprintf(`SELECT COUNT(*) FROM ops_traffic_fines WHERE %s`, whereClause), args...).Scan(&total); err != nil {
		return nil, 0, fmt.Errorf("count traffic fines: %w", err)
	}

	offset := (filter.Page - 1) * filter.Limit
	query := fmt.Sprintf(`
		SELECT
			id, tenant_id, vehicle_id, booking_id, violation_at, ticket_number,
			amount::double precision, billed_to::text, status::text, driver_note,
			receipt_url, paid_at, created_at
		FROM ops_traffic_fines
		WHERE %s
		ORDER BY violation_at DESC
		LIMIT $%d OFFSET $%d
	`, whereClause, idx, idx+1)
	queryArgs := append(append([]any{}, args...), filter.Limit, offset)

	rows, err := tx.Query(ctx, query, queryArgs...)
	if err != nil {
		return nil, 0, fmt.Errorf("list traffic fines: %w", err)
	}
	defer rows.Close()

	fines := make([]TrafficFine, 0)
	for rows.Next() {
		var f TrafficFine
		if err := rows.Scan(
			&f.ID, &f.TenantID, &f.VehicleID, &f.BookingID, &f.ViolationAt, &f.TicketNumber,
			&f.Amount, &f.BilledTo, &f.Status, &f.DriverNote, &f.ReceiptURL, &f.PaidAt, &f.CreatedAt,
		); err != nil {
			return nil, 0, fmt.Errorf("scan traffic fine: %w", err)
		}
		fines = append(fines, f)
	}
	return fines, total, rows.Err()
}

// InsertTrafficFine persists a new row in ops_traffic_fines.
func (r *Repository) InsertTrafficFine(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, req CreateTrafficFineRequest) (*TrafficFine, error) {
	const query = `
		INSERT INTO ops_traffic_fines (
			tenant_id, vehicle_id, booking_id, violation_at, ticket_number,
			amount, billed_to, driver_note, receipt_url
		) VALUES (
			$1, $2, $3, $4, $5, $6, $7::public.cost_bearer_type, $8, $9
		)
		RETURNING
			id, tenant_id, vehicle_id, booking_id, violation_at, ticket_number,
			amount::double precision, billed_to::text, status::text, driver_note,
			receipt_url, paid_at, created_at
	`
	var f TrafficFine
	err := tx.QueryRow(
		ctx, query,
		tenantID, req.VehicleID, req.BookingID, req.ViolationAt, req.TicketNumber,
		req.Amount, req.BilledTo, req.DriverNote, req.ReceiptURL,
	).Scan(
		&f.ID, &f.TenantID, &f.VehicleID, &f.BookingID, &f.ViolationAt, &f.TicketNumber,
		&f.Amount, &f.BilledTo, &f.Status, &f.DriverNote, &f.ReceiptURL, &f.PaidAt, &f.CreatedAt,
	)
	if err != nil {
		return nil, err
	}
	return &f, nil
}
