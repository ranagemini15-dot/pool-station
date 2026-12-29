package ops

import (
	"context"
	"database/sql"
	"errors"
	"fmt"
	"math"
	"net/http"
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

// EventDispatcher publishes outbound webhook events asynchronously.
type EventDispatcher interface {
	DispatchEvent(ctx context.Context, tenantID uuid.UUID, eventName string, payload map[string]any)
}

// Service implements operational workflows: handovers, expenses, work orders, incidents, and traffic fines.
type Service struct {
	pool       *pgxpool.Pool
	repo       *Repository
	mediaSignKey []byte
	dispatcher   EventDispatcher
}

// NewService creates a new ops Service.
func NewService(pool *pgxpool.Pool, repo *Repository) *Service {
	return &Service{pool: pool, repo: repo}
}

// SetMediaSigningKey attaches the HMAC signing key for /pool/report/image/* proxy URLs.
func (s *Service) SetMediaSigningKey(key []byte) {
	s.mediaSignKey = key
}

func (s *Service) signURL(raw string) string {
	return pkg.SignMediaProxyURL(s.mediaSignKey, raw, 2*time.Hour)
}

func (s *Service) signURLs(urls []string) []string {
	if len(urls) == 0 {
		return urls
	}
	out := make([]string, len(urls))
	for i, u := range urls {
		out[i] = s.signURL(u)
	}
	return out
}

func (s *Service) signURLPtr(p *string) *string {
	if p == nil || strings.TrimSpace(*p) == "" {
		return p
	}
	signed := s.signURL(*p)
	return &signed
}

// SetEventDispatcher attaches an outbound webhook dispatcher.
func (s *Service) SetEventDispatcher(d EventDispatcher) {
	s.dispatcher = d
}

func (s *Service) emitEvent(tenantID uuid.UUID, eventName string, payload map[string]any) {
	if s.dispatcher == nil {
		return
	}
	go func() {
		ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
		defer cancel()
		s.dispatcher.DispatchEvent(ctx, tenantID, eventName, payload)
	}()
}

func (s *Service) ListInspectionTemplates(ctx context.Context, vehicleCategory string, includeInactive bool) ([]InspectionTemplate, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	vehicleCategory = strings.ToUpper(strings.TrimSpace(vehicleCategory))
	if vehicleCategory != "" {
		switch vehicleCategory {
		case "MPV", "SUV", "SEDAN", "PICKUP", "BOX", "MOTORCYCLE", "EV":
		default:
			return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_CATEGORY", "vehicle_category tidak valid")
		}
	}

	var items []InspectionTemplate
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, err := s.repo.ListInspectionTemplates(ctx, tx, meta.TenantID, vehicleCategory, includeInactive)
		if err != nil {
			return err
		}
		items = rows
		return nil
	})
	if err != nil {
		return nil, err
	}
	return items, nil
}

func (s *Service) CreateInspectionTemplate(ctx context.Context, req CreateInspectionTemplateRequest) (*InspectionTemplate, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi untuk menambah template inspeksi")
	}

	req.VehicleCategory = strings.ToUpper(strings.TrimSpace(req.VehicleCategory))
	switch req.VehicleCategory {
	case "MPV", "SUV", "SEDAN", "PICKUP", "BOX", "MOTORCYCLE", "EV":
	default:
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_CATEGORY", "vehicle_category tidak valid")
	}
	req.ItemCode = strings.ToUpper(strings.TrimSpace(req.ItemCode))
	req.ItemLabel = strings.TrimSpace(req.ItemLabel)
	if req.ItemCode == "" || req.ItemLabel == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "item_code dan item_label wajib diisi")
	}
	isRequired := true
	if req.IsRequired != nil {
		isRequired = *req.IsRequired
	}
	isActive := true
	if req.IsActive != nil {
		isActive = *req.IsActive
	}

	var created *InspectionTemplate
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		t, err := s.repo.CreateInspectionTemplate(ctx, tx, meta.TenantID, req, isRequired, isActive)
		if err != nil {
			var pgErr *pgconn.PgError
			if errors.As(err, &pgErr) && pgErr.Code == "23505" {
				return pkg.WrapAppError(http.StatusConflict, "TEMPLATE_CODE_EXISTS", "item_code sudah ada pada kategori kendaraan tersebut", err)
			}
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "ops", "INSPECTION_TEMPLATE_CREATED", "ops_inspection_templates", t.ID.String(), nil, t, "")); err != nil {
			return err
		}
		created = t
		return nil
	})
	if err != nil {
		return nil, err
	}
	return created, nil
}

func (s *Service) UpdateInspectionTemplate(ctx context.Context, id uuid.UUID, req UpdateInspectionTemplateRequest) (*InspectionTemplate, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi untuk mengubah template inspeksi")
	}

	var updated *InspectionTemplate
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetInspectionTemplateByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "TEMPLATE_NOT_FOUND", "Template inspeksi tidak ditemukan")
		}

		next := *before
		if req.ItemLabel != nil {
			label := strings.TrimSpace(*req.ItemLabel)
			if label == "" {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "item_label tidak boleh kosong")
			}
			next.ItemLabel = label
		}
		if req.IsRequired != nil {
			next.IsRequired = *req.IsRequired
		}
		if req.SortOrder != nil {
			next.SortOrder = *req.SortOrder
		}
		if req.IsActive != nil {
			next.IsActive = *req.IsActive
		}

		after, err := s.repo.UpdateInspectionTemplate(ctx, tx, next)
		if err != nil {
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "ops", "INSPECTION_TEMPLATE_UPDATED", "ops_inspection_templates", after.ID.String(), before, after, "")); err != nil {
			return err
		}
		updated = after
		return nil
	})
	if err != nil {
		return nil, err
	}
	return updated, nil
}

func (s *Service) CheckOut(ctx context.Context, bookingID uuid.UUID, req HandoverRequest) (*VehicleHandover, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi untuk Check-Out")
	}
	if err := validateHandoverRequest(req); err != nil {
		return nil, err
	}
	req.PhotoURLs = stripPhotoURLSignatures(req.PhotoURLs)

	var created *VehicleHandover
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		bc, err := s.repo.GetBookingContextForUpdate(ctx, tx, meta.TenantID, bookingID)
		if err != nil {
			return err
		}
		if bc == nil {
			return pkg.NewAppError(http.StatusNotFound, "BOOKING_NOT_FOUND", "Booking tidak ditemukan")
		}
		if bc.Status != "APPROVED" {
			return pkg.NewAppError(http.StatusConflict, "INVALID_BOOKING_STATUS", fmt.Sprintf("Check-Out hanya dapat dilakukan untuk booking APPROVED (status saat ini: %s)", bc.Status))
		}
		if !strings.EqualFold(strings.TrimSpace(req.VehicleQRCode), strings.TrimSpace(bc.VehicleQRCode)) {
			return pkg.NewAppError(http.StatusBadRequest, "INVALID_VEHICLE_QR", "QR code kendaraan tidak cocok dengan unit yang dibooking")
		}
		if req.OdometerKM < bc.VehicleOdometerKM {
			return pkg.NewAppError(http.StatusBadRequest, "INVALID_ODOMETER", fmt.Sprintf("Odometer tidak boleh lebih kecil dari odometer terakhir (%d km)", bc.VehicleOdometerKM))
		}

		var distPtr *int
		poolID := bc.PickupPoolID
		if poolID == nil {
			poolID = bc.VehiclePoolID
		}
		if req.GPS != nil && poolID != nil {
			dist, _, found, err := s.repo.GetPoolDistanceAndRadius(ctx, tx, meta.TenantID, *poolID, *req.GPS)
			if err != nil {
				return err
			}
			if found {
				distPtr = &dist
			}
		}

		handover, err := s.repo.InsertHandover(ctx, tx, meta.TenantID, bookingID, *meta.UserID, "CHECK_OUT", req, distPtr)
		if err != nil {
			return mapRefError(err, "Referensi actor atau fleet card tidak valid")
		}
		if err := s.repo.UpdateBookingStatus(ctx, tx, meta.TenantID, bookingID, "CHECKED_OUT"); err != nil {
			return err
		}
		if err := s.repo.UpdateVehicleAfterHandover(ctx, tx, meta.TenantID, bc.VehicleID, "IN_USE", req.OdometerKM, nil); err != nil {
			return err
		}
		if req.FleetCardID != nil && req.CardBalance != nil {
			if err := s.repo.UpdateFleetCardBalance(ctx, tx, meta.TenantID, *req.FleetCardID, *req.CardBalance); err != nil {
				return err
			}
		}

		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "ops", "BOOKING_CHECKED_OUT", "bkg_bookings", bookingID.String(), map[string]any{"status": bc.Status, "odometer_km": bc.VehicleOdometerKM}, map[string]any{
			"handover":                handover,
			"inspection_duration_sec": req.InspectionDurationSec,
			"client_submitted_at":     req.ClientSubmittedAt,
			"offline_queued":          req.OfflineQueued,
		}, deref(req.Notes))); err != nil {
			return err
		}
		created = handover
		return nil
	})
	if err != nil {
		return nil, err
	}
	s.emitEvent(meta.TenantID, "vehicle.checked_out", map[string]any{
		"booking_id":  bookingID,
		"handover_id": created.ID,
		"odometer_km": req.OdometerKM,
	})
	if created != nil {
		created.PhotoURLs = s.signURLs(created.PhotoURLs)
	}
	return created, nil
}

func (s *Service) CheckIn(ctx context.Context, bookingID uuid.UUID, req HandoverRequest) (*VehicleHandover, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi untuk Check-In")
	}
	if err := validateHandoverRequest(req); err != nil {
		return nil, err
	}
	req.PhotoURLs = stripPhotoURLSignatures(req.PhotoURLs)

	var created *VehicleHandover
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		bc, err := s.repo.GetBookingContextForUpdate(ctx, tx, meta.TenantID, bookingID)
		if err != nil {
			return err
		}
		if bc == nil {
			return pkg.NewAppError(http.StatusNotFound, "BOOKING_NOT_FOUND", "Booking tidak ditemukan")
		}
		if bc.Status != "CHECKED_OUT" {
			return pkg.NewAppError(http.StatusConflict, "INVALID_BOOKING_STATUS", fmt.Sprintf("Check-In hanya dapat dilakukan untuk booking CHECKED_OUT (status saat ini: %s)", bc.Status))
		}
		if !strings.EqualFold(strings.TrimSpace(req.VehicleQRCode), strings.TrimSpace(bc.VehicleQRCode)) {
			return pkg.NewAppError(http.StatusBadRequest, "INVALID_VEHICLE_QR", "QR code kendaraan tidak cocok dengan unit yang dibooking")
		}
		if req.OdometerKM < bc.VehicleOdometerKM {
			return pkg.NewAppError(http.StatusBadRequest, "INVALID_ODOMETER", fmt.Sprintf("Odometer tidak boleh lebih kecil dari odometer terakhir (%d km)", bc.VehicleOdometerKM))
		}

		// Determine return pool and validate radius via PostGIS ST_Distance.
		targetPoolID := bc.ReturnPoolID
		if targetPoolID == nil {
			targetPoolID = bc.PickupPoolID
		}
		if targetPoolID == nil {
			targetPoolID = bc.VehiclePoolID
		}

		var distPtr *int
		if targetPoolID != nil {
			if req.GPS == nil {
				return pkg.NewAppError(http.StatusBadRequest, "GPS_REQUIRED", "Koordinat GPS wajib dikirim untuk validasi radius pool saat Check-In")
			}
			dist, poolRadius, found, err := s.repo.GetPoolDistanceAndRadius(ctx, tx, meta.TenantID, *targetPoolID, *req.GPS)
			if err != nil {
				return err
			}
			if found {
				allowedRadius := poolRadius
				if allowedRadius <= 0 {
					allowedRadius, err = s.repo.GetPolicyCheckinRadius(ctx, tx, meta.TenantID)
					if err != nil {
						return err
					}
				}
				if dist > allowedRadius {
					return pkg.NewAppError(
						http.StatusBadRequest,
						"OUTSIDE_POOL_RADIUS",
						fmt.Sprintf("Posisi Check-In berada %d meter dari pool (melebihi batas radius %d meter)", dist, allowedRadius),
					)
				}
				distPtr = &dist
			}
		}

		handover, err := s.repo.InsertHandover(ctx, tx, meta.TenantID, bookingID, *meta.UserID, "CHECK_IN", req, distPtr)
		if err != nil {
			return mapRefError(err, "Referensi actor atau fleet card tidak valid")
		}
		if err := s.repo.UpdateBookingStatus(ctx, tx, meta.TenantID, bookingID, "CHECKED_IN"); err != nil {
			return err
		}
		if err := s.repo.UpdateVehicleAfterHandover(ctx, tx, meta.TenantID, bc.VehicleID, "AVAILABLE", req.OdometerKM, targetPoolID); err != nil {
			return err
		}
		if req.FleetCardID != nil && req.CardBalance != nil {
			if err := s.repo.UpdateFleetCardBalance(ctx, tx, meta.TenantID, *req.FleetCardID, *req.CardBalance); err != nil {
				return err
			}
		}

		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "ops", "BOOKING_CHECKED_IN", "bkg_bookings", bookingID.String(), map[string]any{"status": bc.Status, "odometer_km": bc.VehicleOdometerKM}, map[string]any{
			"handover":                handover,
			"inspection_duration_sec": req.InspectionDurationSec,
			"client_submitted_at":     req.ClientSubmittedAt,
			"offline_queued":          req.OfflineQueued,
		}, deref(req.Notes))); err != nil {
			return err
		}
		created = handover
		return nil
	})
	if err != nil {
		return nil, err
	}
	s.emitEvent(meta.TenantID, "vehicle.checked_in", map[string]any{
		"booking_id":  bookingID,
		"handover_id": created.ID,
		"odometer_km": req.OdometerKM,
	})
	if created != nil {
		created.PhotoURLs = s.signURLs(created.PhotoURLs)
	}
	return created, nil
}

func (s *Service) CreateExpense(ctx context.Context, bookingID uuid.UUID, req CreateExpenseRequest) (*TripExpense, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi untuk mencatat biaya perjalanan")
	}

	req.ExpenseType = strings.ToUpper(strings.TrimSpace(req.ExpenseType))
	switch req.ExpenseType {
	case "FUEL", "ETOLL", "PARKING", "WASH", "FINE", "OTHER":
	default:
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_EXPENSE_TYPE", "expense_type harus FUEL, ETOLL, PARKING, WASH, FINE, atau OTHER")
	}
	req.BilledTo = strings.ToUpper(strings.TrimSpace(req.BilledTo))
	if req.BilledTo != "COMPANY" && req.BilledTo != "PERSONAL" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_BILLED_TO", "billed_to harus COMPANY atau PERSONAL")
	}
	if req.Amount < 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "amount harus >= 0")
	}
	if req.Liters != nil && *req.Liters < 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "liters harus >= 0")
	}

	if req.ReceiptURL != nil {
		cleaned := pkg.StripMediaSignature(strings.TrimSpace(*req.ReceiptURL))
		if cleaned == "" {
			req.ReceiptURL = nil
		} else {
			req.ReceiptURL = &cleaned
		}
	}

	var created *TripExpense
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		bc, err := s.repo.GetBookingContextForUpdate(ctx, tx, meta.TenantID, bookingID)
		if err != nil {
			return err
		}
		if bc == nil {
			return pkg.NewAppError(http.StatusNotFound, "BOOKING_NOT_FOUND", "Booking tidak ditemukan")
		}
		if req.CostCenterCode == nil && bc.CostCenterCode != nil {
			req.CostCenterCode = bc.CostCenterCode
		}
		if req.ExpenseType == "FUEL" {
			var fuelCode string
			if req.FuelTypeCode != nil {
				fuelCode = strings.ToUpper(strings.TrimSpace(*req.FuelTypeCode))
			}
			if fuelCode == "" {
				var defCode sql.NullString
				_ = tx.QueryRow(ctx, `SELECT default_fuel_type_code FROM flt_vehicles WHERE tenant_id = $1 AND id = $2`, meta.TenantID, bc.VehicleID).Scan(&defCode)
				if defCode.Valid && strings.TrimSpace(defCode.String) != "" {
					fuelCode = strings.ToUpper(strings.TrimSpace(defCode.String))
				}
			}
			if fuelCode != "" {
				req.FuelTypeCode = &fuelCode
			}
			if (req.UnitPricePerLiter == nil || *req.UnitPricePerLiter <= 0) && fuelCode != "" {
				var refPrice sql.NullFloat64
				_ = tx.QueryRow(ctx, `
					SELECT COALESCE((metadata->>'price_per_liter')::double precision, 0)
					FROM sys_reference_items
					WHERE tenant_id = $1 AND category = 'FUEL_TYPE' AND code = $2 AND is_active = TRUE
					LIMIT 1
				`, meta.TenantID, fuelCode).Scan(&refPrice)
				if refPrice.Valid && refPrice.Float64 > 0 {
					p := math.Round(refPrice.Float64*100) / 100
					req.UnitPricePerLiter = &p
				}
			}
			if (req.Liters == nil || *req.Liters <= 0) && req.UnitPricePerLiter != nil && *req.UnitPricePerLiter > 0 && req.Amount > 0 {
				l := math.Round((req.Amount / *req.UnitPricePerLiter)*100) / 100
				req.Liters = &l
			}
		}

		expense, err := s.repo.InsertTripExpense(ctx, tx, meta.TenantID, bookingID, bc.VehicleID, *meta.UserID, req)
		if err != nil {
			return mapRefError(err, "Referensi fleet_card_id atau user tidak valid")
		}
		if req.ReceiptURL != nil && strings.HasPrefix(*req.ReceiptURL, "/pool/report/image/") {
			_, _ = tx.Exec(ctx, `
				INSERT INTO ops_driver_expense_reports (
					tenant_id, task_kind, booking_id, trip_expense_id,
					driver_user_id, expense_category, amount, liters,
					fuel_type_code, unit_price_per_liter, is_full_tank,
					receipt_image_url, billed_to, status, expense_date
				) VALUES (
					$1, 'POOL_BOOKING', $2, $3,
					$4, $5, $6, $7,
					NULLIF($8, ''), $9, $10,
					$11, $12, 'VERIFIED', NOW()
				)
			`, meta.TenantID, bookingID, expense.ID, *meta.UserID, req.ExpenseType, req.Amount, req.Liters,
				deref(req.FuelTypeCode), req.UnitPricePerLiter, req.IsFullTank,
				*req.ReceiptURL, req.BilledTo)
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "ops", "TRIP_EXPENSE_CREATED", "ops_trip_expenses", expense.ID.String(), nil, expense, "")); err != nil {
			return err
		}
		created = expense
		return nil
	})
	if err != nil {
		return nil, err
	}
	if created != nil {
		created.ReceiptURL = s.signURLPtr(created.ReceiptURL)
	}
	return created, nil
}

func (s *Service) ListWorkOrders(ctx context.Context, filter ListWorkOrdersFilter) ([]WorkOrder, pkg.ApiMeta, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.ApiMeta{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if filter.Status != "" {
		filter.Status = strings.ToUpper(strings.TrimSpace(filter.Status))
		if !isValidWorkOrderStatus(filter.Status) {
			return nil, pkg.ApiMeta{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_STATUS", "Filter status work order tidak valid")
		}
	}
	filter.Page, filter.Limit = normalizePagination(filter.Page, filter.Limit)

	var (
		items []WorkOrder
		total int
	)
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, count, err := s.repo.ListWorkOrders(ctx, tx, meta.TenantID, filter)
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
	return items, pkg.ApiMeta{Page: filter.Page, Limit: filter.Limit, Total: total}, nil
}

func (s *Service) CreateWorkOrder(ctx context.Context, req CreateWorkOrderRequest) (*WorkOrder, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi untuk membuat Work Order")
	}
	if req.VehicleID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_VEHICLE_ID", "vehicle_id wajib diisi")
	}
	req.OrderType = strings.ToUpper(strings.TrimSpace(req.OrderType))
	switch req.OrderType {
	case "PREVENTIVE", "CORRECTIVE", "VENDOR_SERVICE":
	default:
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_ORDER_TYPE", "order_type harus PREVENTIVE, CORRECTIVE, atau VENDOR_SERVICE")
	}
	req.IssueSummary = strings.TrimSpace(req.IssueSummary)
	if req.IssueSummary == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "issue_summary wajib diisi")
	}
	if (req.StartTime != nil) != (req.EndTime != nil) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TIME_RANGE", "start_time dan end_time harus diisi keduanya jika memblokir jadwal")
	}
	if req.StartTime != nil && req.EndTime != nil && !req.EndTime.After(*req.StartTime) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TIME_RANGE", "end_time harus lebih besar dari start_time")
	}
	if req.PartsCost < 0 || req.LaborCost < 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "parts_cost dan labor_cost harus >= 0")
	}
	if req.WarrantyUntil != nil && strings.TrimSpace(*req.WarrantyUntil) != "" {
		if _, err := time.Parse("2006-01-02", strings.TrimSpace(*req.WarrantyUntil)); err != nil {
			return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_DATE", "warranty_until harus berformat YYYY-MM-DD")
		}
	}

	var created *WorkOrder
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		wo, err := s.repo.CreateWorkOrder(ctx, tx, meta.TenantID, *meta.UserID, req)
		if err != nil {
			return mapRefError(err, "Referensi vehicle_id, vendor_id, atau user tidak ditemukan")
		}
		if req.IsUnsafeToDrive {
			if err := s.repo.SetVehicleMaintenanceStatus(ctx, tx, meta.TenantID, req.VehicleID, "MAINTENANCE"); err != nil {
				return err
			}
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "ops", "WORK_ORDER_CREATED", "ops_work_orders", wo.ID.String(), nil, wo, req.IssueSummary)); err != nil {
			return err
		}
		created = wo
		return nil
	})
	if err != nil {
		return nil, err
	}
	s.emitEvent(meta.TenantID, "work_order.created", map[string]any{
		"work_order_id": created.ID,
		"vehicle_id":    created.VehicleID,
		"order_type":    created.OrderType,
		"issue_summary": created.IssueSummary,
	})
	return created, nil
}

func (s *Service) UpdateWorkOrderStatus(ctx context.Context, woID uuid.UUID, req UpdateWorkOrderStatusRequest) (*WorkOrder, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi untuk mengubah status Work Order")
	}

	status := strings.ToUpper(strings.TrimSpace(req.Status))
	if !isValidWorkOrderStatus(status) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_STATUS", "status Work Order tidak valid")
	}
	if req.PartsCost != nil && *req.PartsCost < 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "parts_cost harus >= 0")
	}
	if req.LaborCost != nil && *req.LaborCost < 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "labor_cost harus >= 0")
	}

	var updated *WorkOrder
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetWorkOrderForUpdate(ctx, tx, meta.TenantID, woID)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "WORK_ORDER_NOT_FOUND", "Work Order tidak ditemukan")
		}

		partsCost := before.PartsCost
		if req.PartsCost != nil {
			partsCost = *req.PartsCost
		}
		laborCost := before.LaborCost
		if req.LaborCost != nil {
			laborCost = *req.LaborCost
		}

		after, err := s.repo.UpdateWorkOrderStatus(ctx, tx, meta.TenantID, woID, status, partsCost, laborCost)
		if err != nil {
			return err
		}

		if status == "COMPLETED" || status == "CANCELLED" {
			hasOther, err := s.repo.HasOtherActiveWorkOrders(ctx, tx, meta.TenantID, before.VehicleID, woID)
			if err != nil {
				return err
			}
			if !hasOther {
				// Only unlock units that are currently locked in MAINTENANCE.
				_, _ = tx.Exec(
					ctx,
					`UPDATE flt_vehicles SET status = 'AVAILABLE'::public.vehicle_status WHERE tenant_id = $1 AND id = $2 AND status = 'MAINTENANCE'::public.vehicle_status`,
					meta.TenantID,
					before.VehicleID,
				)
			}
		}

		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "ops", "WORK_ORDER_STATUS_UPDATED", "ops_work_orders", woID.String(), before, after, "")); err != nil {
			return err
		}
		updated = after
		return nil
	})
	if err != nil {
		return nil, err
	}
	return updated, nil
}

// ListIncidents returns incident reports filtered by optional vehicle_id and incident_type.
func (s *Service) ListIncidents(ctx context.Context, filter ListIncidentsFilter) ([]IncidentReport, pkg.ApiMeta, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.ApiMeta{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if filter.IncidentType != "" {
		filter.IncidentType = strings.ToUpper(strings.TrimSpace(filter.IncidentType))
		switch filter.IncidentType {
		case "ACCIDENT", "BREAKDOWN", "DAMAGE", "THEFT":
		default:
			return nil, pkg.ApiMeta{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_INCIDENT_TYPE", "Filter incident_type harus ACCIDENT, BREAKDOWN, DAMAGE, atau THEFT")
		}
	}
	filter.Page, filter.Limit = normalizePagination(filter.Page, filter.Limit)

	var (
		items []IncidentReport
		total int
	)
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, count, err := s.repo.ListIncidents(ctx, tx, meta.TenantID, filter)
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
	for i := range items {
		items[i].PhotoURLs = s.signURLs(items[i].PhotoURLs)
	}
	return items, pkg.ApiMeta{Page: filter.Page, Limit: filter.Limit, Total: total}, nil
}

func (s *Service) CreateIncident(ctx context.Context, req CreateIncidentRequest) (*IncidentReport, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi untuk melapor insiden")
	}
	if req.VehicleID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_VEHICLE_ID", "vehicle_id wajib diisi")
	}
	req.IncidentType = strings.ToUpper(strings.TrimSpace(req.IncidentType))
	switch req.IncidentType {
	case "ACCIDENT", "BREAKDOWN", "DAMAGE", "THEFT":
	default:
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_INCIDENT_TYPE", "incident_type harus ACCIDENT, BREAKDOWN, DAMAGE, atau THEFT")
	}
	req.Chronology = strings.TrimSpace(req.Chronology)
	if req.Chronology == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "chronology wajib diisi")
	}
	if req.OccurredAt.IsZero() {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "occurred_at wajib diisi")
	}
	if req.OwnRiskAmount < 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "own_risk_amount harus >= 0")
	}
	if req.Location != nil {
		if req.Location.Latitude < -90 || req.Location.Latitude > 90 || req.Location.Longitude < -180 || req.Location.Longitude > 180 {
			return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_COORDINATES", "Koordinat lokasi insiden tidak valid")
		}
	}
	if req.BilledTo != nil && strings.TrimSpace(*req.BilledTo) != "" {
		bt := strings.ToUpper(strings.TrimSpace(*req.BilledTo))
		if bt != "COMPANY" && bt != "PERSONAL" {
			return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_BILLED_TO", "billed_to harus COMPANY atau PERSONAL")
		}
		req.BilledTo = &bt
	}

	var created *IncidentReport
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		ir, err := s.repo.InsertIncident(ctx, tx, meta.TenantID, *meta.UserID, req)
		if err != nil {
			return mapRefError(err, "Referensi kendaraan, booking, work order, atau user tidak ditemukan")
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "ops", "INCIDENT_REPORTED", "ops_incident_reports", ir.ID.String(), nil, ir, req.Chronology)); err != nil {
			return err
		}
		created = ir
		return nil
	})
	if err != nil {
		return nil, err
	}
	if created != nil {
		created.PhotoURLs = s.signURLs(created.PhotoURLs)
	}
	return created, nil
}

func (s *Service) ListTrafficFines(ctx context.Context, filter ListTrafficFinesFilter) ([]TrafficFine, pkg.ApiMeta, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.ApiMeta{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if filter.Status != "" {
		filter.Status = strings.ToUpper(strings.TrimSpace(filter.Status))
		switch filter.Status {
		case "UNPAID", "PAID", "DISPUTED":
		default:
			return nil, pkg.ApiMeta{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_STATUS", "Filter status tilang harus UNPAID, PAID, atau DISPUTED")
		}
	}
	filter.Page, filter.Limit = normalizePagination(filter.Page, filter.Limit)

	var (
		items []TrafficFine
		total int
	)
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, count, err := s.repo.ListTrafficFines(ctx, tx, meta.TenantID, filter)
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
	for i := range items {
		items[i].ReceiptURL = s.signURLPtr(items[i].ReceiptURL)
	}
	return items, pkg.ApiMeta{Page: filter.Page, Limit: filter.Limit, Total: total}, nil
}

func (s *Service) CreateTrafficFine(ctx context.Context, req CreateTrafficFineRequest) (*TrafficFine, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi untuk mencatat tilang")
	}
	if req.VehicleID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_VEHICLE_ID", "vehicle_id wajib diisi")
	}
	if req.ViolationAt.IsZero() {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "violation_at wajib diisi")
	}
	if req.Amount < 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "amount harus >= 0")
	}
	req.BilledTo = strings.ToUpper(strings.TrimSpace(req.BilledTo))
	if req.BilledTo != "COMPANY" && req.BilledTo != "PERSONAL" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_BILLED_TO", "billed_to harus COMPANY atau PERSONAL")
	}

	var created *TrafficFine
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		// Automatically trace the responsible booking if not explicitly supplied.
		if req.BookingID == nil {
			matched, err := s.repo.FindBookingByViolationTime(ctx, tx, meta.TenantID, req.VehicleID, req.ViolationAt)
			if err != nil {
				return err
			}
			req.BookingID = matched
		}

		fine, err := s.repo.InsertTrafficFine(ctx, tx, meta.TenantID, req)
		if err != nil {
			return mapRefError(err, "Referensi vehicle_id atau booking_id tidak ditemukan")
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "ops", "TRAFFIC_FINE_CREATED", "ops_traffic_fines", fine.ID.String(), nil, fine, deref(req.TicketNumber))); err != nil {
			return err
		}
		created = fine
		return nil
	})
	if err != nil {
		return nil, err
	}
	return created, nil
}

func stripPhotoURLSignatures(urls []string) []string {
	if len(urls) == 0 {
		return urls
	}
	out := make([]string, 0, len(urls))
	for _, u := range urls {
		trimmed := pkg.StripMediaSignature(strings.TrimSpace(u))
		if trimmed != "" {
			out = append(out, trimmed)
		}
	}
	return out
}

func validateHandoverRequest(req HandoverRequest) error {
	if strings.TrimSpace(req.VehicleQRCode) == "" {
		return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "vehicle_qr_code wajib diisi")
	}
	if req.OdometerKM < 0 {
		return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "odometer_km harus >= 0")
	}
	if req.FuelLevelPct != nil && (*req.FuelLevelPct < 0 || *req.FuelLevelPct > 100) {
		return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "fuel_level_pct harus berada di antara 0 dan 100")
	}
	if req.InspectionDurationSec != nil && *req.InspectionDurationSec < 0 {
		return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "inspection_duration_sec harus >= 0")
	}
	for _, passed := range req.ChecklistResult {
		if !passed && len(req.PhotoURLs) == 0 {
			return pkg.NewAppError(http.StatusBadRequest, "FAIL_PHOTO_REQUIRED", "Foto bukti wajib diunggah apabila terdapat item checklist berstatus FAIL")
		}
	}
	if req.GPS != nil {
		if req.GPS.Latitude < -90 || req.GPS.Latitude > 90 || req.GPS.Longitude < -180 || req.GPS.Longitude > 180 {
			return pkg.NewAppError(http.StatusBadRequest, "INVALID_COORDINATES", "Koordinat GPS tidak valid")
		}
	}
	return nil
}

func isValidWorkOrderStatus(s string) bool {
	switch s {
	case "OPEN", "IN_PROGRESS", "WAITING_PARTS", "COMPLETED", "CANCELLED":
		return true
	default:
		return false
	}
}

func mapRefError(err error, msg string) error {
	var pgErr *pgconn.PgError
	if errors.As(err, &pgErr) && pgErr.Code == "23503" {
		return pkg.WrapAppError(http.StatusBadRequest, "INVALID_REFERENCE", msg, err)
	}
	return err
}

func normalizePagination(page, limit int) (int, int) {
	if page <= 0 {
		page = 1
	}
	if limit <= 0 {
		limit = 20
	} else if limit > 200 {
		limit = 200
	}
	return page, limit
}

func deref(s *string) string {
	if s == nil {
		return ""
	}
	return *s
}
