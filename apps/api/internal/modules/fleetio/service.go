package fleetio

import (
	"context"
	"fmt"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"pool-station/api/internal/middleware"
	"pool-station/api/internal/modules/aud"
	"pool-station/api/internal/pkg"
)

// EventDispatcher publishes outbound webhook events from workflow rules.
type EventDispatcher interface {
	DispatchEvent(ctx context.Context, tenantID uuid.UUID, eventName string, payload map[string]any)
}

type Service struct {
	pool         *pgxpool.Pool
	repo         *Repository
	dispatcher   EventDispatcher
	mediaSignKey []byte
}

func NewService(pool *pgxpool.Pool, repo *Repository) *Service {
	return &Service{pool: pool, repo: repo}
}

func (s *Service) SetEventDispatcher(d EventDispatcher) {
	s.dispatcher = d
}

func (s *Service) SetMediaSigningKey(key []byte) {
	s.mediaSignKey = key
}

func requireTenant(ctx context.Context) (middleware.RequestMeta, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return meta, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	return meta, nil
}

// ---------- Tires ----------

func (s *Service) ListTires(ctx context.Context, vehicleID *uuid.UUID, status string) ([]Tire, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}
	var out []Tire
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, e := s.repo.ListTires(ctx, tx, meta.TenantID, vehicleID, strings.ToUpper(strings.TrimSpace(status)))
		out = rows
		return e
	})
	return out, err
}

func (s *Service) CreateTire(ctx context.Context, req CreateTireRequest) (*Tire, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}
	req.PositionCode = strings.ToUpper(strings.TrimSpace(req.PositionCode))
	req.Brand = strings.TrimSpace(req.Brand)
	req.SizeSpec = strings.TrimSpace(req.SizeSpec)
	req.Status = strings.ToUpper(strings.TrimSpace(req.Status))
	if req.PositionCode == "" || req.Brand == "" || req.SizeSpec == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "position_code, brand, dan size_spec wajib diisi")
	}
	if req.Status == "" {
		req.Status = "MOUNTED"
	}
	if req.InitialTreadMM <= 0 {
		req.InitialTreadMM = 8.0
	}
	if req.CurrentTreadMM <= 0 {
		req.CurrentTreadMM = req.InitialTreadMM
	}
	if req.MinTreadMM <= 0 {
		req.MinTreadMM = 2.0
	}

	var out *Tire
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		t, e := s.repo.CreateTire(ctx, tx, meta.TenantID, req)
		if e != nil {
			return e
		}
		_ = aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "flt", "TIRE_CREATED", "flt_tires", t.ID.String(), nil, t, req.Brand+" "+req.PositionCode))
		out = t
		return nil
	})
	return out, err
}

func (s *Service) UpdateTire(ctx context.Context, id uuid.UUID, req UpdateTireRequest) (*Tire, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}
	var out *Tire
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		t, e := s.repo.UpdateTire(ctx, tx, meta.TenantID, id, req)
		if e != nil {
			return e
		}
		if t == nil {
			return pkg.NewAppError(http.StatusNotFound, "TIRE_NOT_FOUND", "Data ban tidak ditemukan")
		}
		_ = aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "flt", "TIRE_UPDATED", "flt_tires", t.ID.String(), nil, t, "Pembaruan status/alur ban"))
		out = t
		return nil
	})
	return out, err
}

func (s *Service) ListTireLogs(ctx context.Context, tireID uuid.UUID) ([]TireLog, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}
	var out []TireLog
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, e := s.repo.ListTireLogs(ctx, tx, meta.TenantID, tireID)
		out = rows
		return e
	})
	return out, err
}

func (s *Service) CreateTireLog(ctx context.Context, tireID uuid.UUID, req CreateTireLogRequest) (*TireLog, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}
	req.ActionType = strings.ToUpper(strings.TrimSpace(req.ActionType))
	switch req.ActionType {
	case "INSTALL", "ROTATE", "INSPECT", "PATCH", "ALIGNMENT", "RETIRE":
	default:
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_ACTION_TYPE", "action_type harus INSTALL, ROTATE, INSPECT, PATCH, ALIGNMENT, atau RETIRE")
	}

	var out *TireLog
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		l, e := s.repo.CreateTireLog(ctx, tx, meta.TenantID, tireID, meta.UserID, req)
		if e != nil {
			return e
		}
		_ = aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "flt", "TIRE_LOG_RECORDED", "flt_tire_logs", l.ID.String(), nil, l, req.ActionType))
		out = l
		return nil
	})
	return out, err
}

// ---------- Warranties ----------

func (s *Service) ListWarranties(ctx context.Context, vehicleID *uuid.UUID, activeOnly bool) ([]Warranty, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}
	var out []Warranty
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, e := s.repo.ListWarranties(ctx, tx, meta.TenantID, vehicleID, activeOnly)
		out = rows
		return e
	})
	return out, err
}

func (s *Service) CreateWarranty(ctx context.Context, req CreateWarrantyRequest) (*Warranty, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}
	req.CoverageType = strings.ToUpper(strings.TrimSpace(req.CoverageType))
	req.ComponentCategory = strings.TrimSpace(req.ComponentCategory)
	req.ProviderName = strings.TrimSpace(req.ProviderName)
	if req.VehicleID == uuid.Nil || req.CoverageType == "" || req.ComponentCategory == "" || req.ProviderName == "" || req.ValidFromDate == "" || req.ValidUntilDate == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "Data garansi wajib lengkap")
	}

	var out *Warranty
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		w, e := s.repo.CreateWarranty(ctx, tx, meta.TenantID, req)
		if e != nil {
			return e
		}
		_ = aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "flt", "WARRANTY_CREATED", "flt_warranties", w.ID.String(), nil, w, req.ProviderName))
		out = w
		return nil
	})
	return out, err
}

func (s *Service) UpdateWarranty(ctx context.Context, id uuid.UUID, req UpdateWarrantyRequest) (*Warranty, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}
	var out *Warranty
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		w, e := s.repo.UpdateWarranty(ctx, tx, meta.TenantID, id, req)
		if e != nil {
			return e
		}
		if w == nil {
			return pkg.NewAppError(http.StatusNotFound, "WARRANTY_NOT_FOUND", "Garansi tidak ditemukan")
		}
		out = w
		return nil
	})
	return out, err
}

// ---------- Lifecycle ----------

func (s *Service) ListLifecyclePolicies(ctx context.Context) ([]LifecyclePolicy, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}
	var out []LifecyclePolicy
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, e := s.repo.ListLifecyclePolicies(ctx, tx, meta.TenantID)
		out = rows
		return e
	})
	return out, err
}

func (s *Service) UpsertLifecyclePolicy(ctx context.Context, req UpsertLifecyclePolicyRequest) (*LifecyclePolicy, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}
	req.Name = strings.TrimSpace(req.Name)
	req.VehicleCategory = strings.ToUpper(strings.TrimSpace(req.VehicleCategory))
	req.OwnershipType = strings.ToUpper(strings.TrimSpace(req.OwnershipType))
	if req.OwnershipType == "" {
		req.OwnershipType = "OWNED"
	}
	if req.Name == "" || req.VehicleCategory == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "name dan vehicle_category wajib diisi")
	}
	if req.MaxAgeMonths <= 0 {
		req.MaxAgeMonths = 60
	}
	if req.MaxOdometerKM <= 0 {
		req.MaxOdometerKM = 150000
	}
	if req.MaxAnnualMaintRatio <= 0 {
		req.MaxAnnualMaintRatio = 25
	}
	if req.TargetDisposalValuePct <= 0 {
		req.TargetDisposalValuePct = 30
	}
	if req.WarningThresholdPct <= 0 {
		req.WarningThresholdPct = 85
	}

	var out *LifecyclePolicy
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		p, e := s.repo.UpsertLifecyclePolicy(ctx, tx, meta.TenantID, req)
		if e != nil {
			return e
		}
		_ = aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "flt", "LIFECYCLE_POLICY_SAVED", "flt_lifecycle_policies", p.ID.String(), nil, p, req.Name))
		out = p
		return nil
	})
	return out, err
}

func (s *Service) EvaluateLifecycle(ctx context.Context) ([]VehicleLifecycleEval, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}
	var out []VehicleLifecycleEval
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, e := s.repo.EvaluateLifecycle(ctx, tx, meta.TenantID)
		out = rows
		return e
	})
	return out, err
}

// ---------- Parts & Purchase Orders ----------

func (s *Service) ListParts(ctx context.Context, poolID *uuid.UUID, lowStockOnly bool) ([]PartItem, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}
	var out []PartItem
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, e := s.repo.ListParts(ctx, tx, meta.TenantID, poolID, lowStockOnly)
		out = rows
		return e
	})
	return out, err
}

func (s *Service) CreatePart(ctx context.Context, req CreatePartRequest) (*PartItem, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}
	req.SKU = strings.ToUpper(strings.TrimSpace(req.SKU))
	req.Name = strings.TrimSpace(req.Name)
	req.Category = strings.TrimSpace(req.Category)
	req.UnitOfMeasure = strings.ToUpper(strings.TrimSpace(req.UnitOfMeasure))
	if req.UnitOfMeasure == "" {
		req.UnitOfMeasure = "PCS"
	}
	if req.SKU == "" || req.Name == "" || req.Category == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "sku, name, dan category wajib diisi")
	}

	var out *PartItem
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		p, e := s.repo.CreatePart(ctx, tx, meta.TenantID, req)
		if e != nil {
			return e
		}
		_ = aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "ops", "PART_CREATED", "ops_parts_inventory", p.ID.String(), nil, p, req.SKU))
		out = p
		return nil
	})
	return out, err
}

func (s *Service) AdjustPartStock(ctx context.Context, id uuid.UUID, req AdjustPartStockRequest) (*PartItem, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}
	if req.DeltaQty == 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "delta_qty tidak boleh 0")
	}
	var out *PartItem
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		p, e := s.repo.AdjustPartStock(ctx, tx, meta.TenantID, id, req.DeltaQty, req.AvgUnitCost)
		if e != nil {
			return e
		}
		if p == nil {
			return pkg.NewAppError(http.StatusNotFound, "PART_NOT_FOUND", "Suku cadang tidak ditemukan")
		}
		_ = aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "ops", "PART_STOCK_ADJUSTED", "ops_parts_inventory", p.ID.String(), nil, map[string]any{"delta_qty": req.DeltaQty, "new_qty": p.StockQty}, req.Reason))
		out = p
		return nil
	})
	return out, err
}

func (s *Service) ListPurchaseOrders(ctx context.Context, status string) ([]PurchaseOrder, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}
	var out []PurchaseOrder
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, e := s.repo.ListPurchaseOrders(ctx, tx, meta.TenantID, strings.ToUpper(strings.TrimSpace(status)))
		out = rows
		return e
	})
	return out, err
}

func (s *Service) CreatePurchaseOrder(ctx context.Context, req CreatePurchaseOrderRequest) (*PurchaseOrder, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Autentikasi pengguna wajib")
	}
	if req.VendorID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "vendor_id wajib diisi")
	}
	if req.Currency == "" {
		req.Currency = "IDR"
	}
	poNum := strings.ToUpper(strings.TrimSpace(req.PONumber))
	if poNum == "" {
		poNum = fmt.Sprintf("PRQ-%s-%s", time.Now().Format("20060102"), strings.ToUpper(uuid.NewString()[:4]))
	}

	var out *PurchaseOrder
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		po, e := s.repo.CreatePurchaseOrder(ctx, tx, meta.TenantID, *meta.UserID, poNum, req)
		if e != nil {
			return e
		}
		if req.EnqueueERPPR {
			updated, enqErr := s.repo.EnqueuePOToERPOutbox(ctx, tx, meta.TenantID, po.ID, meta.UserID)
			if enqErr != nil {
				return enqErr
			}
			if updated != nil {
				po = updated
			}
		}
		_ = aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "ops", "PURCHASE_ORDER_CREATED", "ops_purchase_orders", po.ID.String(), nil, po, poNum))
		out = po
		return nil
	})
	return out, err
}

func (s *Service) EnqueuePOToERP(ctx context.Context, poID uuid.UUID) (*PurchaseOrder, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}
	var out *PurchaseOrder
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		po, e := s.repo.EnqueuePOToERPOutbox(ctx, tx, meta.TenantID, poID, meta.UserID)
		if e != nil {
			return e
		}
		if po == nil {
			return pkg.NewAppError(http.StatusNotFound, "PO_NOT_FOUND", "Purchase request tidak ditemukan")
		}
		_ = aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "ops", "PO_ENQUEUED_ERP_PR", "ops_purchase_orders", po.ID.String(), nil, map[string]any{"po_number": po.PONumber, "event_type": "PR_CREATE"}, "Antre perintah PR_CREATE ke ERP SYSPRO"))
		out = po
		return nil
	})
	return out, err
}

// ---------- Analytics ----------

func (s *Service) GetFleetTCO(ctx context.Context, rawMonths string) (*FleetTCOSummary, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}
	months := 12
	if n, pErr := strconv.Atoi(strings.TrimSpace(rawMonths)); pErr == nil && n >= 1 && n <= 60 {
		months = n
	}
	var out *FleetTCOSummary
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		res, e := s.repo.ComputeFleetTCO(ctx, tx, meta.TenantID, months)
		out = res
		return e
	})
	return out, err
}

func (s *Service) GetFuelAnomalies(ctx context.Context) (*FuelAnalyticsResponse, error) {
	meta, err := requireTenant(ctx)
	if err != nil {
		return nil, err
	}
	var out *FuelAnalyticsResponse
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		res, e := s.repo.DetectFuelAnomalies(ctx, tx, meta.TenantID)
		out = res
		return e
	})
	return out, err
}
