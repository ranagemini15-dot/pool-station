package flt

import (
	"context"
	"errors"
	"net/http"
	"regexp"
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

var nonAlnumRegex = regexp.MustCompile(`[^A-Z0-9]+`)

// Service implements fleet management business logic.
type Service struct {
	pool *pgxpool.Pool
	repo *Repository
}

// NewService creates a new flt Service.
func NewService(pool *pgxpool.Pool, repo *Repository) *Service {
	return &Service{pool: pool, repo: repo}
}

func (s *Service) ListVehicles(ctx context.Context, filter ListVehiclesFilter) ([]Vehicle, pkg.ApiMeta, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.ApiMeta{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}

	if filter.Status != "" {
		filter.Status = strings.ToUpper(strings.TrimSpace(filter.Status))
		if !isValidVehicleStatus(filter.Status) {
			return nil, pkg.ApiMeta{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_STATUS", "Filter status kendaraan tidak valid")
		}
	}
	if filter.OwnershipType != "" {
		filter.OwnershipType = strings.ToUpper(strings.TrimSpace(filter.OwnershipType))
		if filter.OwnershipType != "OWNED" && filter.OwnershipType != "RENTED" {
			return nil, pkg.ApiMeta{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_OWNERSHIP_TYPE", "ownership_type harus OWNED atau RENTED")
		}
	}

	filter.Page, filter.Limit = normalizePagination(filter.Page, filter.Limit)

	startArg := 2
	if filter.PoolID != nil {
		startArg++
	}
	if filter.Status != "" {
		startArg++
	}
	if filter.OwnershipType != "" {
		startArg++
	}
	scopeClause, scopeArgs := middleware.VehicleScopeClause(meta, "", startArg)

	var (
		items []Vehicle
		total int
	)
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, count, err := s.repo.ListVehicles(ctx, tx, meta.TenantID, filter, scopeClause, scopeArgs)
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

func (s *Service) GetVehicle(ctx context.Context, vehicleID uuid.UUID) (*Vehicle, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}

	var v *Vehicle
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		found, err := s.repo.GetVehicle(ctx, tx, meta.TenantID, vehicleID, false)
		if err != nil {
			return err
		}
		if found == nil {
			return pkg.NewAppError(http.StatusNotFound, "VEHICLE_NOT_FOUND", "Kendaraan tidak ditemukan")
		}
		if found.CurrentPoolID != nil && !middleware.HasPoolAccess(meta, *found.CurrentPoolID) {
			return pkg.NewAppError(http.StatusForbidden, "SCOPE_FORBIDDEN", "Akses kendaraan di luar cakupan pool Anda")
		}
		if !middleware.HasOwnershipAccess(meta, found.OwnershipType) {
			return pkg.NewAppError(http.StatusForbidden, "SCOPE_FORBIDDEN", "Akses kendaraan di luar cakupan kepemilikan Anda")
		}
		v = found
		return nil
	})
	if err != nil {
		return nil, err
	}
	return v, nil
}

func (s *Service) CreateVehicle(ctx context.Context, req CreateVehicleRequest) (*Vehicle, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi untuk menambah kendaraan")
	}

	req.PlateNumber = strings.ToUpper(strings.TrimSpace(req.PlateNumber))
	req.Brand = strings.TrimSpace(req.Brand)
	req.Model = strings.TrimSpace(req.Model)
	if req.PlateNumber == "" || req.Brand == "" || req.Model == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "plate_number, brand, dan model wajib diisi")
	}

	req.QRCode = strings.TrimSpace(req.QRCode)
	if req.QRCode == "" {
		clean := nonAlnumRegex.ReplaceAllString(req.PlateNumber, "")
		req.QRCode = "QR-VEH-" + clean
	}

	req.Category = strings.ToUpper(strings.TrimSpace(req.Category))
	if req.Category == "" {
		req.Category = "MPV"
	}
	if !isValidCategory(req.Category) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_CATEGORY", "category kendaraan tidak valid")
	}

	req.OwnershipType = strings.ToUpper(strings.TrimSpace(req.OwnershipType))
	if req.OwnershipType == "" {
		req.OwnershipType = "OWNED"
	}
	if req.OwnershipType != "OWNED" && req.OwnershipType != "RENTED" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_OWNERSHIP_TYPE", "ownership_type harus OWNED atau RENTED")
	}

	req.Status = strings.ToUpper(strings.TrimSpace(req.Status))
	if req.Status == "" {
		req.Status = "AVAILABLE"
	}
	if !isValidVehicleStatus(req.Status) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_STATUS", "status kendaraan tidak valid")
	}

	if req.SeatCapacity == 0 {
		req.SeatCapacity = 5
	}
	if req.SeatCapacity < 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "seat_capacity harus > 0")
	}
	if req.ServiceIntervalKM == 0 {
		req.ServiceIntervalKM = 10000
	}
	if req.ServiceIntervalKM < 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "service_interval_km harus > 0")
	}
	if req.CurrentOdometerKM < 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "current_odometer_km harus >= 0")
	}
	if req.TrackingOverride != nil && strings.TrimSpace(*req.TrackingOverride) != "" {
		ov := strings.ToUpper(strings.TrimSpace(*req.TrackingOverride))
		switch ov {
		case "DEFAULT", "FORCE_ON", "FORCE_OFF", "HARDWARE_GPS":
			req.TrackingOverride = &ov
		default:
			return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TRACKING_OVERRIDE", "tracking_override harus DEFAULT, FORCE_ON, FORCE_OFF, atau HARDWARE_GPS")
		}
	}
	if req.TankCapacityLiters != nil && *req.TankCapacityLiters < 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "tank_capacity_liters harus >= 0")
	}
	if req.BaselineKMPerLiter != nil && *req.BaselineKMPerLiter < 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "baseline_km_per_liter harus >= 0")
	}
	if req.AnnualFixedCostIDR != nil && *req.AnnualFixedCostIDR < 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "annual_fixed_cost_idr harus >= 0")
	}

	allowPersonal := true
	if req.AllowPersonalTrip != nil {
		allowPersonal = *req.AllowPersonalTrip
	}
	allowExternal := true
	if req.AllowExternalDriver != nil {
		allowExternal = *req.AllowExternalDriver
	}
	includesVendor := false
	if req.IncludesVendorDriver != nil {
		includesVendor = *req.IncludesVendorDriver
	}

	if err := validateOptionalDate(req.NextServiceDate, "next_service_date"); err != nil {
		return nil, err
	}
	if err := validateOptionalDate(req.PurchaseDate, "purchase_date"); err != nil {
		return nil, err
	}
	if err := validateOptionalDate(req.ContractStartDate, "contract_start_date"); err != nil {
		return nil, err
	}
	if err := validateOptionalDate(req.ContractEndDate, "contract_end_date"); err != nil {
		return nil, err
	}

	var created *Vehicle
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		v, err := s.repo.CreateVehicle(ctx, tx, meta.TenantID, req, allowPersonal, allowExternal, includesVendor)
		if err != nil {
			var pgErr *pgconn.PgError
			if errors.As(err, &pgErr) {
				if pgErr.Code == "23505" {
					return pkg.WrapAppError(http.StatusConflict, "VEHICLE_ALREADY_EXISTS", "Plat nomor atau QR code kendaraan sudah terdaftar", err)
				}
				if pgErr.Code == "23503" {
					return pkg.WrapAppError(http.StatusBadRequest, "INVALID_REFERENCE", "Referensi pool atau vendor tidak valid", err)
				}
			}
			return err
		}

		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "flt", "VEHICLE_CREATED", "flt_vehicles", v.ID.String(), nil, v, "")); err != nil {
			return err
		}
		created = v
		return nil
	})
	if err != nil {
		return nil, err
	}
	return created, nil
}

func (s *Service) UpdateVehicle(ctx context.Context, vehicleID uuid.UUID, req UpdateVehicleRequest) (*Vehicle, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi untuk mengubah data kendaraan")
	}

	var updated *Vehicle
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetVehicle(ctx, tx, meta.TenantID, vehicleID, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "VEHICLE_NOT_FOUND", "Kendaraan tidak ditemukan")
		}
		if before.CurrentPoolID != nil && !middleware.HasPoolAccess(meta, *before.CurrentPoolID) {
			return pkg.NewAppError(http.StatusForbidden, "SCOPE_FORBIDDEN", "Tidak dapat mengubah kendaraan di luar cakupan pool Anda")
		}
		if !middleware.HasOwnershipAccess(meta, before.OwnershipType) {
			return pkg.NewAppError(http.StatusForbidden, "SCOPE_FORBIDDEN", "Tidak dapat mengubah kendaraan di luar cakupan kepemilikan Anda")
		}

		next := *before
		if req.CurrentPoolID != nil {
			next.CurrentPoolID = req.CurrentPoolID
		}
		if req.Status != nil {
			st := strings.ToUpper(strings.TrimSpace(*req.Status))
			if !isValidVehicleStatus(st) {
				return pkg.NewAppError(http.StatusBadRequest, "INVALID_STATUS", "status kendaraan tidak valid")
			}
			next.Status = st
		}
		if req.CurrentOdometerKM != nil {
			if *req.CurrentOdometerKM < 0 {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "current_odometer_km harus >= 0")
			}
			next.CurrentOdometerKM = *req.CurrentOdometerKM
		}
		if req.ServiceIntervalKM != nil {
			if *req.ServiceIntervalKM <= 0 {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "service_interval_km harus > 0")
			}
			next.ServiceIntervalKM = *req.ServiceIntervalKM
		}
		if req.NextServiceKM != nil {
			next.NextServiceKM = req.NextServiceKM
		}
		if req.NextServiceDate != nil {
			if err := validateOptionalDate(req.NextServiceDate, "next_service_date"); err != nil {
				return err
			}
			next.NextServiceDate = req.NextServiceDate
		}
		if req.KeyLocationNote != nil {
			next.KeyLocationNote = req.KeyLocationNote
		}
		if req.VendorID != nil {
			next.VendorID = req.VendorID
		}
		if req.ContractNo != nil {
			next.ContractNo = req.ContractNo
		}
		if req.ContractStartDate != nil {
			if err := validateOptionalDate(req.ContractStartDate, "contract_start_date"); err != nil {
				return err
			}
			next.ContractStartDate = req.ContractStartDate
		}
		if req.ContractEndDate != nil {
			if err := validateOptionalDate(req.ContractEndDate, "contract_end_date"); err != nil {
				return err
			}
			next.ContractEndDate = req.ContractEndDate
		}
		if req.MonthlyRentalCost != nil {
			next.MonthlyRentalCost = *req.MonthlyRentalCost
		}
		if req.MonthlyDepreciation != nil {
			if *req.MonthlyDepreciation < 0 {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "monthly_depreciation harus >= 0")
			}
			next.MonthlyDepreciation = *req.MonthlyDepreciation
		}
		if req.KMQuotaLimit != nil {
			if *req.KMQuotaLimit <= 0 {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "km_quota_limit harus > 0")
			}
			next.KMQuotaLimit = req.KMQuotaLimit
		}
		if req.AllowPersonalTrip != nil {
			next.AllowPersonalTrip = *req.AllowPersonalTrip
		}
		if req.AllowExternalDriver != nil {
			next.AllowExternalDriver = *req.AllowExternalDriver
		}
		if req.IncludesVendorDriver != nil {
			next.IncludesVendorDriver = *req.IncludesVendorDriver
		}
		if req.TrackingOverride != nil {
			ov := strings.ToUpper(strings.TrimSpace(*req.TrackingOverride))
			switch ov {
			case "DEFAULT", "FORCE_ON", "FORCE_OFF", "HARDWARE_GPS":
				next.TrackingOverride = ov
			default:
				return pkg.NewAppError(http.StatusBadRequest, "INVALID_TRACKING_OVERRIDE", "tracking_override harus DEFAULT, FORCE_ON, FORCE_OFF, atau HARDWARE_GPS")
			}
		}
		if req.TankCapacityLiters != nil {
			if *req.TankCapacityLiters < 0 {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "tank_capacity_liters harus >= 0")
			}
			next.TankCapacityLiters = req.TankCapacityLiters
		}
		if req.BaselineKMPerLiter != nil {
			if *req.BaselineKMPerLiter < 0 {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "baseline_km_per_liter harus >= 0")
			}
			next.BaselineKMPerLiter = req.BaselineKMPerLiter
		}
		if req.DefaultFuelTypeCode != nil {
			c := strings.ToUpper(strings.TrimSpace(*req.DefaultFuelTypeCode))
			if c == "" {
				next.DefaultFuelTypeCode = nil
			} else {
				next.DefaultFuelTypeCode = &c
			}
		}
		if req.AnnualFixedCostIDR != nil {
			if *req.AnnualFixedCostIDR < 0 {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "annual_fixed_cost_idr harus >= 0")
			}
			next.AnnualFixedCostIDR = *req.AnnualFixedCostIDR
		}
		if req.IsActive != nil {
			next.IsActive = *req.IsActive
		}

		after, err := s.repo.UpdateVehicle(ctx, tx, next)
		if err != nil {
			var pgErr *pgconn.PgError
			if errors.As(err, &pgErr) && pgErr.Code == "23503" {
				return pkg.WrapAppError(http.StatusBadRequest, "INVALID_REFERENCE", "Referensi pool atau vendor tidak valid", err)
			}
			return err
		}

		auditAction := "VEHICLE_UPDATED"
		if before.TrackingOverride != after.TrackingOverride {
			auditAction = "VEHICLE_TRACKING_OVERRIDE_UPDATED"
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "flt", auditAction, "flt_vehicles", after.ID.String(), before, after, req.Reason)); err != nil {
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

func (s *Service) LinkReplacement(ctx context.Context, targetVehicleID uuid.UUID, req LinkReplacementRequest) (*Vehicle, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi untuk menautkan unit pengganti")
	}
	if req.ReplacementVehicleID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "replacement_vehicle_id wajib diisi")
	}
	req.Reason = strings.TrimSpace(req.Reason)
	if req.Reason == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "REASON_REQUIRED", "reason wajib diisi saat menautkan unit pengganti")
	}
	if targetVehicleID == req.ReplacementVehicleID {
		return nil, pkg.NewAppError(http.StatusBadRequest, "SAME_VEHICLE", "replacement_vehicle_id tidak boleh sama dengan kendaraan utama")
	}

	var updated *Vehicle
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		target, err := s.repo.GetVehicle(ctx, tx, meta.TenantID, targetVehicleID, true)
		if err != nil {
			return err
		}
		if target == nil {
			return pkg.NewAppError(http.StatusNotFound, "VEHICLE_NOT_FOUND", "Kendaraan utama tidak ditemukan")
		}
		if target.OwnershipType != "RENTED" {
			return pkg.NewAppError(http.StatusBadRequest, "VEHICLE_NOT_RENTED", "Unit pengganti hanya dapat ditautkan ke kendaraan RENTED")
		}

		before, err := s.repo.GetVehicle(ctx, tx, meta.TenantID, req.ReplacementVehicleID, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "REPLACEMENT_VEHICLE_NOT_FOUND", "Kendaraan pengganti tidak ditemukan")
		}

		after, err := s.repo.LinkReplacement(ctx, tx, meta.TenantID, req.ReplacementVehicleID, targetVehicleID)
		if err != nil {
			return err
		}

		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(
			ctx,
			"flt",
			"VEHICLE_REPLACEMENT_LINKED",
			"flt_vehicles",
			after.ID.String(),
			before,
			after,
			req.Reason,
		)); err != nil {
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

func (s *Service) ListRentalVendors(ctx context.Context, page, limit int) ([]RentalVendor, pkg.ApiMeta, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.ApiMeta{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	page, limit = normalizePagination(page, limit)

	var (
		items []RentalVendor
		total int
	)
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, count, err := s.repo.ListRentalVendors(ctx, tx, meta.TenantID, page, limit)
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
	return items, pkg.ApiMeta{Page: page, Limit: limit, Total: total}, nil
}

func (s *Service) CreateRentalVendor(ctx context.Context, req CreateRentalVendorRequest) (*RentalVendor, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi untuk menambah vendor rental")
	}
	req.Name = strings.TrimSpace(req.Name)
	if req.Name == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "name vendor wajib diisi")
	}

	var created *RentalVendor
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		v, err := s.repo.CreateRentalVendor(ctx, tx, meta.TenantID, req)
		if err != nil {
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "flt", "RENTAL_VENDOR_CREATED", "flt_rental_vendors", v.ID.String(), nil, v, "")); err != nil {
			return err
		}
		created = v
		return nil
	})
	if err != nil {
		return nil, err
	}
	return created, nil
}

func (s *Service) ListVehicleDocuments(ctx context.Context, vehicleID uuid.UUID) ([]VehicleDocument, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}

	var docs []VehicleDocument
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		v, err := s.repo.GetVehicle(ctx, tx, meta.TenantID, vehicleID, false)
		if err != nil {
			return err
		}
		if v == nil {
			return pkg.NewAppError(http.StatusNotFound, "VEHICLE_NOT_FOUND", "Kendaraan tidak ditemukan")
		}
		rows, err := s.repo.ListVehicleDocuments(ctx, tx, meta.TenantID, vehicleID)
		if err != nil {
			return err
		}
		docs = rows
		return nil
	})
	if err != nil {
		return nil, err
	}
	return docs, nil
}

func (s *Service) CreateVehicleDocument(ctx context.Context, vehicleID uuid.UUID, req CreateVehicleDocumentRequest) (*VehicleDocument, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi untuk menambah dokumen kendaraan")
	}

	req.DocType = strings.ToUpper(strings.TrimSpace(req.DocType))
	switch req.DocType {
	case "STNK_ANNUAL", "STNK_5YEAR", "KIR", "INSURANCE", "TAX", "CONTRACT":
	default:
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_DOC_TYPE", "doc_type harus STNK_ANNUAL, STNK_5YEAR, KIR, INSURANCE, TAX, atau CONTRACT")
	}
	req.ExpiryDate = strings.TrimSpace(req.ExpiryDate)
	if _, err := time.Parse("2006-01-02", req.ExpiryDate); err != nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_EXPIRY_DATE", "expiry_date harus berformat YYYY-MM-DD")
	}
	if req.CostAmount < 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "cost_amount harus >= 0")
	}

	var created *VehicleDocument
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		v, err := s.repo.GetVehicle(ctx, tx, meta.TenantID, vehicleID, false)
		if err != nil {
			return err
		}
		if v == nil {
			return pkg.NewAppError(http.StatusNotFound, "VEHICLE_NOT_FOUND", "Kendaraan tidak ditemukan")
		}

		doc, err := s.repo.CreateVehicleDocument(ctx, tx, meta.TenantID, vehicleID, req)
		if err != nil {
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "flt", "VEHICLE_DOCUMENT_CREATED", "flt_vehicle_documents", doc.ID.String(), nil, doc, "")); err != nil {
			return err
		}
		created = doc
		return nil
	})
	if err != nil {
		return nil, err
	}
	return created, nil
}

func (s *Service) ListFleetCards(ctx context.Context, filter ListFleetCardsFilter) ([]FleetCard, pkg.ApiMeta, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.ApiMeta{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if filter.CardType != "" {
		filter.CardType = strings.ToUpper(strings.TrimSpace(filter.CardType))
		if filter.CardType != "ETOLL" && filter.CardType != "FUEL_CARD" {
			return nil, pkg.ApiMeta{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_CARD_TYPE", "card_type harus ETOLL atau FUEL_CARD")
		}
	}
	filter.Page, filter.Limit = normalizePagination(filter.Page, filter.Limit)

	var (
		items []FleetCard
		total int
	)
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, count, err := s.repo.ListFleetCards(ctx, tx, meta.TenantID, filter)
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

func (s *Service) CreateFleetCard(ctx context.Context, req CreateFleetCardRequest) (*FleetCard, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi untuk menambah kartu armada")
	}

	req.CardType = strings.ToUpper(strings.TrimSpace(req.CardType))
	if req.CardType != "ETOLL" && req.CardType != "FUEL_CARD" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_CARD_TYPE", "card_type harus ETOLL atau FUEL_CARD")
	}
	req.CardNumber = strings.TrimSpace(req.CardNumber)
	if req.CardNumber == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "card_number wajib diisi")
	}

	var created *FleetCard
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		c, err := s.repo.CreateFleetCard(ctx, tx, meta.TenantID, req)
		if err != nil {
			var pgErr *pgconn.PgError
			if errors.As(err, &pgErr) {
				if pgErr.Code == "23505" {
					return pkg.WrapAppError(http.StatusConflict, "CARD_NUMBER_EXISTS", "Nomor kartu sudah terdaftar pada tenant ini", err)
				}
				if pgErr.Code == "23503" {
					return pkg.WrapAppError(http.StatusBadRequest, "INVALID_REFERENCE", "Referensi vehicle_id tidak ditemukan", err)
				}
			}
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "flt", "FLEET_CARD_CREATED", "flt_fleet_cards", c.ID.String(), nil, c, "")); err != nil {
			return err
		}
		created = c
		return nil
	})
	if err != nil {
		return nil, err
	}
	return created, nil
}

func isValidVehicleStatus(s string) bool {
	switch s {
	case "AVAILABLE", "DUE_SOON", "BOOKED", "IN_USE", "MAINTENANCE", "OVERDUE", "OUT_OF_SERVICE":
		return true
	default:
		return false
	}
}

func isValidCategory(s string) bool {
	switch s {
	case "MPV", "SUV", "SEDAN", "PICKUP", "BOX", "MOTORCYCLE", "EV":
		return true
	default:
		return false
	}
}

func validateOptionalDate(p *string, field string) error {
	if p == nil || strings.TrimSpace(*p) == "" {
		return nil
	}
	if _, err := time.Parse("2006-01-02", strings.TrimSpace(*p)); err != nil {
		return pkg.NewAppError(http.StatusBadRequest, "INVALID_DATE", field+" harus berformat YYYY-MM-DD")
	}
	return nil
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
