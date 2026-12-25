package fleetio

import (
	"encoding/json"
	"time"

	"github.com/google/uuid"
)

// Tire represents a row in flt_tires.
type Tire struct {
	ID             uuid.UUID  `json:"id"`
	TenantID       uuid.UUID  `json:"tenant_id"`
	VehicleID      *uuid.UUID `json:"vehicle_id,omitempty"`
	PlateNumber    string     `json:"plate_number,omitempty"`
	PositionCode   string     `json:"position_code"`
	Brand          string     `json:"brand"`
	Model          *string    `json:"model,omitempty"`
	SizeSpec       string     `json:"size_spec"`
	SerialNo       *string    `json:"serial_no,omitempty"`
	DotCode        *string    `json:"dot_code,omitempty"`
	InstalledAt    *string    `json:"installed_at,omitempty"`
	InstalledKM    int        `json:"installed_km"`
	InitialTreadMM float64    `json:"initial_tread_mm"`
	CurrentTreadMM float64    `json:"current_tread_mm"`
	MinTreadMM     float64    `json:"min_tread_mm"`
	PurchaseCost   float64    `json:"purchase_cost"`
	Status         string     `json:"status"`
	Notes          *string    `json:"notes,omitempty"`
	IsCritical     bool       `json:"is_critical"`
	CreatedAt      time.Time  `json:"created_at"`
	UpdatedAt      time.Time  `json:"updated_at"`
}

type CreateTireRequest struct {
	VehicleID      *uuid.UUID `json:"vehicle_id,omitempty"`
	PositionCode   string     `json:"position_code"`
	Brand          string     `json:"brand"`
	Model          *string    `json:"model,omitempty"`
	SizeSpec       string     `json:"size_spec"`
	SerialNo       *string    `json:"serial_no,omitempty"`
	DotCode        *string    `json:"dot_code,omitempty"`
	InstalledAt    *string    `json:"installed_at,omitempty"`
	InstalledKM    int        `json:"installed_km"`
	InitialTreadMM float64    `json:"initial_tread_mm"`
	CurrentTreadMM float64    `json:"current_tread_mm"`
	MinTreadMM     float64    `json:"min_tread_mm"`
	PurchaseCost   float64    `json:"purchase_cost"`
	Status         string     `json:"status"`
	Notes          *string    `json:"notes,omitempty"`
}

type UpdateTireRequest struct {
	VehicleID      *uuid.UUID `json:"vehicle_id,omitempty"`
	PositionCode   *string    `json:"position_code,omitempty"`
	CurrentTreadMM *float64   `json:"current_tread_mm,omitempty"`
	MinTreadMM     *float64   `json:"min_tread_mm,omitempty"`
	Status         *string    `json:"status,omitempty"`
	Notes          *string    `json:"notes,omitempty"`
}

// TireLog represents a row in flt_tire_logs.
type TireLog struct {
	ID           uuid.UUID  `json:"id"`
	TenantID     uuid.UUID  `json:"tenant_id"`
	TireID       uuid.UUID  `json:"tire_id"`
	VehicleID    *uuid.UUID `json:"vehicle_id,omitempty"`
	ActionType   string     `json:"action_type"`
	FromPosition *string    `json:"from_position,omitempty"`
	ToPosition   *string    `json:"to_position,omitempty"`
	OdometerKM   *int       `json:"odometer_km,omitempty"`
	TreadDepthMM *float64   `json:"tread_depth_mm,omitempty"`
	PsiPressure  *float64   `json:"psi_pressure,omitempty"`
	Cost         float64    `json:"cost"`
	PerformedAt  time.Time  `json:"performed_at"`
	PerformedBy  *uuid.UUID `json:"performed_by,omitempty"`
	Notes        *string    `json:"notes,omitempty"`
	CreatedAt    time.Time  `json:"created_at"`
}

type CreateTireLogRequest struct {
	VehicleID    *uuid.UUID `json:"vehicle_id,omitempty"`
	ActionType   string     `json:"action_type"`
	FromPosition *string    `json:"from_position,omitempty"`
	ToPosition   *string    `json:"to_position,omitempty"`
	OdometerKM   *int       `json:"odometer_km,omitempty"`
	TreadDepthMM *float64   `json:"tread_depth_mm,omitempty"`
	PsiPressure  *float64   `json:"psi_pressure,omitempty"`
	Cost         float64    `json:"cost"`
	Notes        *string    `json:"notes,omitempty"`
}

// Warranty represents a row in flt_warranties.
type Warranty struct {
	ID                uuid.UUID `json:"id"`
	TenantID          uuid.UUID `json:"tenant_id"`
	VehicleID         uuid.UUID `json:"vehicle_id"`
	PlateNumber       string    `json:"plate_number,omitempty"`
	CoverageType      string    `json:"coverage_type"`
	ComponentCategory string    `json:"component_category"`
	PolicyNumber      *string   `json:"policy_number,omitempty"`
	ProviderName      string    `json:"provider_name"`
	ProviderContact   *string   `json:"provider_contact,omitempty"`
	ValidFromDate     string    `json:"valid_from_date"`
	ValidUntilDate    string    `json:"valid_until_date"`
	ValidUntilKM      *int      `json:"valid_until_km,omitempty"`
	TermsNotes        *string   `json:"terms_notes,omitempty"`
	DocumentURL       *string   `json:"document_url,omitempty"`
	IsActive          bool      `json:"is_active"`
	DaysRemaining     int       `json:"days_remaining"`
	CreatedAt         time.Time `json:"created_at"`
	UpdatedAt         time.Time `json:"updated_at"`
}

type CreateWarrantyRequest struct {
	VehicleID         uuid.UUID `json:"vehicle_id"`
	CoverageType      string    `json:"coverage_type"`
	ComponentCategory string    `json:"component_category"`
	PolicyNumber      *string   `json:"policy_number,omitempty"`
	ProviderName      string    `json:"provider_name"`
	ProviderContact   *string   `json:"provider_contact,omitempty"`
	ValidFromDate     string    `json:"valid_from_date"`
	ValidUntilDate    string    `json:"valid_until_date"`
	ValidUntilKM      *int      `json:"valid_until_km,omitempty"`
	TermsNotes        *string   `json:"terms_notes,omitempty"`
	DocumentURL       *string   `json:"document_url,omitempty"`
}

type UpdateWarrantyRequest struct {
	ValidUntilDate  *string `json:"valid_until_date,omitempty"`
	ValidUntilKM    *int    `json:"valid_until_km,omitempty"`
	ProviderContact *string `json:"provider_contact,omitempty"`
	TermsNotes      *string `json:"terms_notes,omitempty"`
	IsActive        *bool   `json:"is_active,omitempty"`
}

// LifecyclePolicy represents a row in flt_lifecycle_policies.
type LifecyclePolicy struct {
	ID                     uuid.UUID `json:"id"`
	TenantID               uuid.UUID `json:"tenant_id"`
	Name                   string    `json:"name"`
	VehicleCategory        string    `json:"vehicle_category"`
	OwnershipType          string    `json:"ownership_type"`
	MaxAgeMonths           int       `json:"max_age_months"`
	MaxOdometerKM          int       `json:"max_odometer_km"`
	MaxAnnualMaintRatio    float64   `json:"max_annual_maint_ratio"`
	TargetDisposalValuePct float64   `json:"target_disposal_value_pct"`
	WarningThresholdPct    float64   `json:"warning_threshold_pct"`
	IsActive               bool      `json:"is_active"`
	CreatedAt              time.Time `json:"created_at"`
	UpdatedAt              time.Time `json:"updated_at"`
}

type UpsertLifecyclePolicyRequest struct {
	Name                   string  `json:"name"`
	VehicleCategory        string  `json:"vehicle_category"`
	OwnershipType          string  `json:"ownership_type"`
	MaxAgeMonths           int     `json:"max_age_months"`
	MaxOdometerKM          int     `json:"max_odometer_km"`
	MaxAnnualMaintRatio    float64 `json:"max_annual_maint_ratio"`
	TargetDisposalValuePct float64 `json:"target_disposal_value_pct"`
	WarningThresholdPct    float64 `json:"warning_threshold_pct"`
	IsActive               *bool   `json:"is_active,omitempty"`
}

type VehicleLifecycleEval struct {
	VehicleID       uuid.UUID `json:"vehicle_id"`
	PlateNumber     string    `json:"plate_number"`
	BrandModel      string    `json:"brand_model"`
	Category        string    `json:"category"`
	OwnershipType   string    `json:"ownership_type"`
	AgeMonths       int       `json:"age_months"`
	CurrentKM       int       `json:"current_odometer_km"`
	AnnualMaintCost float64   `json:"annual_maint_cost"`
	PurchaseCost    float64   `json:"purchase_cost"`
	PolicyName      string    `json:"policy_name,omitempty"`
	AgePct          float64   `json:"age_pct"`
	OdometerPct     float64   `json:"odometer_pct"`
	MaintRatioPct   float64   `json:"maint_ratio_pct"`
	Recommendation  string    `json:"recommendation"` // HEALTHY | WARNING | EVALUATE_REPLACEMENT
}

// PartItem represents a row in ops_parts_inventory.
type PartItem struct {
	ID                uuid.UUID  `json:"id"`
	TenantID          uuid.UUID  `json:"tenant_id"`
	SKU               string     `json:"sku"`
	Name              string     `json:"name"`
	Category          string     `json:"category"`
	UnitOfMeasure     string     `json:"unit_of_measure"`
	PoolID            *uuid.UUID `json:"pool_id,omitempty"`
	PoolName          string     `json:"pool_name,omitempty"`
	StockQty          float64    `json:"stock_qty"`
	MinStockQty       float64    `json:"min_stock_qty"`
	AvgUnitCost       float64    `json:"avg_unit_cost"`
	PreferredVendorID *uuid.UUID `json:"preferred_vendor_id,omitempty"`
	StorageLocation   *string    `json:"storage_location,omitempty"`
	IsLowStock        bool       `json:"is_low_stock"`
	IsActive          bool       `json:"is_active"`
	CreatedAt         time.Time  `json:"created_at"`
	UpdatedAt         time.Time  `json:"updated_at"`
}

type CreatePartRequest struct {
	SKU               string     `json:"sku"`
	Name              string     `json:"name"`
	Category          string     `json:"category"`
	UnitOfMeasure     string     `json:"unit_of_measure"`
	PoolID            *uuid.UUID `json:"pool_id,omitempty"`
	StockQty          float64    `json:"stock_qty"`
	MinStockQty       float64    `json:"min_stock_qty"`
	AvgUnitCost       float64    `json:"avg_unit_cost"`
	PreferredVendorID *uuid.UUID `json:"preferred_vendor_id,omitempty"`
	StorageLocation   *string    `json:"storage_location,omitempty"`
}

type AdjustPartStockRequest struct {
	DeltaQty    float64  `json:"delta_qty"`
	AvgUnitCost *float64 `json:"avg_unit_cost,omitempty"`
	Reason      string   `json:"reason"`
}

// PurchaseOrder represents a row in ops_purchase_orders (operational request bridged to ERP SYSPRO PR_CREATE).
type PurchaseOrder struct {
	ID             uuid.UUID       `json:"id"`
	TenantID       uuid.UUID       `json:"tenant_id"`
	PONumber       string          `json:"po_number"`
	VendorID       uuid.UUID       `json:"vendor_id"`
	VendorName     string          `json:"vendor_name,omitempty"`
	PoolID         *uuid.UUID      `json:"pool_id,omitempty"`
	WorkOrderID    *uuid.UUID      `json:"work_order_id,omitempty"`
	Status         string          `json:"status"`
	Currency       string          `json:"currency"`
	SubtotalAmount float64         `json:"subtotal_amount"`
	TaxAmount      float64         `json:"tax_amount"`
	TotalAmount    float64         `json:"total_amount"`
	ItemsJSON      json.RawMessage `json:"items_json"`
	Notes          *string         `json:"notes,omitempty"`
	RequestedBy    uuid.UUID       `json:"requested_by"`
	ApprovedBy     *uuid.UUID      `json:"approved_by,omitempty"`
	ApprovedAt     *time.Time      `json:"approved_at,omitempty"`
	ERPSyncStatus  string          `json:"erp_sync_status"`
	ERPExternalRef *string         `json:"erp_external_ref,omitempty"`
	ERPSyncedAt    *time.Time      `json:"erp_synced_at,omitempty"`
	CreatedAt      time.Time       `json:"created_at"`
	UpdatedAt      time.Time       `json:"updated_at"`
}

type CreatePurchaseOrderRequest struct {
	PONumber       string          `json:"po_number,omitempty"`
	VendorID       uuid.UUID       `json:"vendor_id"`
	PoolID         *uuid.UUID      `json:"pool_id,omitempty"`
	WorkOrderID    *uuid.UUID      `json:"work_order_id,omitempty"`
	Currency       string          `json:"currency"`
	SubtotalAmount float64         `json:"subtotal_amount"`
	TaxAmount      float64         `json:"tax_amount"`
	ItemsJSON      json.RawMessage `json:"items_json"`
	Notes          *string         `json:"notes,omitempty"`
	EnqueueERPPR   bool            `json:"enqueue_erp_pr"`
}

// VehicleTCORow aggregates True TCO per vehicle.
type VehicleTCORow struct {
	VehicleID        uuid.UUID `json:"vehicle_id"`
	PlateNumber      string    `json:"plate_number"`
	BrandModel       string    `json:"brand_model"`
	OwnershipType    string    `json:"ownership_type"`
	FixedCost        float64   `json:"fixed_cost"`
	MaintenanceCost  float64   `json:"maintenance_cost"`
	FuelCost         float64   `json:"fuel_cost"`
	FuelLiters       float64   `json:"fuel_liters"`
	OtherExpenseCost float64   `json:"other_expense_cost"`
	TireCost         float64   `json:"tire_cost"`
	FineCost         float64   `json:"fine_cost"`
	TotalKM          int       `json:"total_km"`
	KMIsEstimate     bool      `json:"km_is_estimate"`
	TotalTCO         float64   `json:"total_tco"`
	TCOPerKM         float64   `json:"tco_per_km"`
	KMPerLiter       float64   `json:"km_per_liter"`
}

// FleetTCOSummary summarizes fleet-wide True TCO.
type FleetTCOSummary struct {
	Months              int             `json:"months"`
	TotalFixedCost      float64         `json:"total_fixed_cost"`
	TotalMaintCost      float64         `json:"total_maintenance_cost"`
	TotalFuelCost       float64         `json:"total_fuel_cost"`
	TotalFuelLiters     float64         `json:"total_fuel_liters"`
	TotalOtherExpense   float64         `json:"total_other_expense_cost"`
	TotalTireCost       float64         `json:"total_tire_cost"`
	TotalFineCost       float64         `json:"total_fine_cost"`
	TotalTrackedKM      int             `json:"total_tracked_km"`
	FleetTotalTCO       float64         `json:"fleet_total_tco"`
	AvgTCOPerKM         float64         `json:"avg_tco_per_km"`
	FleetAvgKMPerLiter  float64         `json:"fleet_avg_km_per_liter"`
	Vehicles            []VehicleTCORow `json:"vehicles"`
}

// FuelAnomalyItem flags potential BBM/odometer anomalies.
type FuelAnomalyItem struct {
	ID          string    `json:"id"`
	AnomalyType string    `json:"anomaly_type"` // ODOMETER_ROLLBACK | LOW_EFFICIENCY_OUTLIER | EXCESSIVE_SINGLE_FILL
	Severity    string    `json:"severity"`     // HIGH | MEDIUM
	VehicleID   uuid.UUID `json:"vehicle_id"`
	PlateNumber string    `json:"plate_number"`
	Description string    `json:"description"`
	MetricValue float64   `json:"metric_value"`
	DetectedAt  time.Time `json:"detected_at"`
}

// FuelAnalyticsResponse combines efficiency summary and detected anomalies.
type FuelAnalyticsResponse struct {
	FleetAvgKMPerLiter float64           `json:"fleet_avg_km_per_liter"`
	TotalFuelCost      float64           `json:"total_fuel_cost"`
	TotalFuelLiters    float64           `json:"total_fuel_liters"`
	AnomalyCount       int               `json:"anomaly_count"`
	Anomalies          []FuelAnomalyItem `json:"anomalies"`
}
