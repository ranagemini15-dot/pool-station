package flt

import (
	"time"

	"github.com/google/uuid"
)

// Vehicle represents a row in flt_vehicles.
type Vehicle struct {
	ID                   uuid.UUID  `json:"id"`
	TenantID             uuid.UUID  `json:"tenant_id"`
	CurrentPoolID        *uuid.UUID `json:"current_pool_id,omitempty"`
	PlateNumber          string     `json:"plate_number"`
	QRCode               string     `json:"qr_code"`
	ChassisNo            *string    `json:"chassis_no,omitempty"`
	EngineNo             *string    `json:"engine_no,omitempty"`
	Brand                string     `json:"brand"`
	Model                string     `json:"model"`
	Year                 *int       `json:"year,omitempty"`
	Color                *string    `json:"color,omitempty"`
	Category             string     `json:"category"`
	Transmission         *string    `json:"transmission,omitempty"`
	FuelType             *string    `json:"fuel_type,omitempty"`
	SeatCapacity         int        `json:"seat_capacity"`
	CurrentOdometerKM    int        `json:"current_odometer_km"`
	ServiceIntervalKM    int        `json:"service_interval_km"`
	NextServiceKM        *int       `json:"next_service_km,omitempty"`
	NextServiceDate      *string    `json:"next_service_date,omitempty"`
	KeyLocationNote      *string    `json:"key_location_note,omitempty"`
	Status               string     `json:"status"`
	PurchaseDate         *string    `json:"purchase_date,omitempty"`
	PurchaseCost         float64    `json:"purchase_cost"`
	MonthlyDepreciation  float64    `json:"monthly_depreciation"`
	OwnershipType        string     `json:"ownership_type"`
	VendorID             *uuid.UUID `json:"vendor_id,omitempty"`
	ContractNo           *string    `json:"contract_no,omitempty"`
	ContractStartDate    *string    `json:"contract_start_date,omitempty"`
	ContractEndDate      *string    `json:"contract_end_date,omitempty"`
	MonthlyRentalCost    float64    `json:"monthly_rental_cost"`
	KMQuotaLimit         *int       `json:"km_quota_limit,omitempty"`
	AllowPersonalTrip    bool       `json:"allow_personal_trip"`
	AllowExternalDriver  bool       `json:"allow_external_driver"`
	IncludesVendorDriver bool       `json:"includes_vendor_driver"`
	TrackingOverride     string     `json:"tracking_override"`
	TankCapacityLiters   *float64   `json:"tank_capacity_liters,omitempty"`
	BaselineKMPerLiter   *float64   `json:"baseline_km_per_liter,omitempty"`
	DefaultFuelTypeCode  *string    `json:"default_fuel_type_code,omitempty"`
	AnnualFixedCostIDR   float64    `json:"annual_fixed_cost_idr"`
	IsReplacementUnit    bool       `json:"is_replacement_unit"`
	ReplacesVehicleID    *uuid.UUID `json:"replaces_vehicle_id,omitempty"`
	IsActive             bool       `json:"is_active"`
	CreatedAt            time.Time  `json:"created_at"`
	UpdatedAt            time.Time  `json:"updated_at"`
}

// ListVehiclesFilter holds optional filters for GET /api/v1/vehicles.
type ListVehiclesFilter struct {
	PoolID        *uuid.UUID
	Status        string
	OwnershipType string
	Page          int
	Limit         int
}

// CreateVehicleRequest is the payload for POST /api/v1/vehicles.
type CreateVehicleRequest struct {
	CurrentPoolID        *uuid.UUID `json:"current_pool_id,omitempty"`
	PlateNumber          string     `json:"plate_number"`
	QRCode               string     `json:"qr_code,omitempty"`
	ChassisNo            *string    `json:"chassis_no,omitempty"`
	EngineNo             *string    `json:"engine_no,omitempty"`
	Brand                string     `json:"brand"`
	Model                string     `json:"model"`
	Year                 *int       `json:"year,omitempty"`
	Color                *string    `json:"color,omitempty"`
	Category             string     `json:"category"`
	Transmission         *string    `json:"transmission,omitempty"`
	FuelType             *string    `json:"fuel_type,omitempty"`
	SeatCapacity         int        `json:"seat_capacity"`
	CurrentOdometerKM    int        `json:"current_odometer_km"`
	ServiceIntervalKM    int        `json:"service_interval_km"`
	NextServiceKM        *int       `json:"next_service_km,omitempty"`
	NextServiceDate      *string    `json:"next_service_date,omitempty"`
	KeyLocationNote      *string    `json:"key_location_note,omitempty"`
	Status               string     `json:"status"`
	PurchaseDate         *string    `json:"purchase_date,omitempty"`
	PurchaseCost         float64    `json:"purchase_cost"`
	MonthlyDepreciation  float64    `json:"monthly_depreciation"`
	OwnershipType        string     `json:"ownership_type"`
	VendorID             *uuid.UUID `json:"vendor_id,omitempty"`
	ContractNo           *string    `json:"contract_no,omitempty"`
	ContractStartDate    *string    `json:"contract_start_date,omitempty"`
	ContractEndDate      *string    `json:"contract_end_date,omitempty"`
	MonthlyRentalCost    float64    `json:"monthly_rental_cost"`
	KMQuotaLimit         *int       `json:"km_quota_limit,omitempty"`
	AllowPersonalTrip    *bool      `json:"allow_personal_trip,omitempty"`
	AllowExternalDriver  *bool      `json:"allow_external_driver,omitempty"`
	IncludesVendorDriver *bool      `json:"includes_vendor_driver,omitempty"`
	TrackingOverride     *string    `json:"tracking_override,omitempty"`
	TankCapacityLiters   *float64   `json:"tank_capacity_liters,omitempty"`
	BaselineKMPerLiter   *float64   `json:"baseline_km_per_liter,omitempty"`
	DefaultFuelTypeCode  *string    `json:"default_fuel_type_code,omitempty"`
	AnnualFixedCostIDR   *float64   `json:"annual_fixed_cost_idr,omitempty"`
}

// UpdateVehicleRequest is the payload for PATCH /api/v1/vehicles/{id}.
type UpdateVehicleRequest struct {
	CurrentPoolID        *uuid.UUID `json:"current_pool_id,omitempty"`
	Status               *string    `json:"status,omitempty"`
	CurrentOdometerKM    *int       `json:"current_odometer_km,omitempty"`
	ServiceIntervalKM    *int       `json:"service_interval_km,omitempty"`
	NextServiceKM        *int       `json:"next_service_km,omitempty"`
	NextServiceDate      *string    `json:"next_service_date,omitempty"`
	KeyLocationNote      *string    `json:"key_location_note,omitempty"`
	VendorID             *uuid.UUID `json:"vendor_id,omitempty"`
	ContractNo           *string    `json:"contract_no,omitempty"`
	ContractStartDate    *string    `json:"contract_start_date,omitempty"`
	ContractEndDate      *string    `json:"contract_end_date,omitempty"`
	MonthlyRentalCost    *float64   `json:"monthly_rental_cost,omitempty"`
	MonthlyDepreciation  *float64   `json:"monthly_depreciation,omitempty"`
	KMQuotaLimit         *int       `json:"km_quota_limit,omitempty"`
	AllowPersonalTrip    *bool      `json:"allow_personal_trip,omitempty"`
	AllowExternalDriver  *bool      `json:"allow_external_driver,omitempty"`
	IncludesVendorDriver *bool      `json:"includes_vendor_driver,omitempty"`
	TrackingOverride     *string    `json:"tracking_override,omitempty"`
	TankCapacityLiters   *float64   `json:"tank_capacity_liters,omitempty"`
	BaselineKMPerLiter   *float64   `json:"baseline_km_per_liter,omitempty"`
	DefaultFuelTypeCode  *string    `json:"default_fuel_type_code,omitempty"`
	AnnualFixedCostIDR   *float64   `json:"annual_fixed_cost_idr,omitempty"`
	IsActive             *bool      `json:"is_active,omitempty"`
	Reason               string     `json:"reason,omitempty"`
}

// LinkReplacementRequest is the payload for POST /api/v1/vehicles/{id}/replacement.
type LinkReplacementRequest struct {
	ReplacementVehicleID uuid.UUID `json:"replacement_vehicle_id"`
	Reason               string    `json:"reason"`
}

// RentalVendor represents a row in flt_rental_vendors.
type RentalVendor struct {
	ID             uuid.UUID `json:"id"`
	TenantID       uuid.UUID `json:"tenant_id"`
	Name           string    `json:"name"`
	PICName        *string   `json:"pic_name,omitempty"`
	PICPhone       *string   `json:"pic_phone,omitempty"`
	EmergencyPhone *string   `json:"emergency_phone,omitempty"`
	SLANotes       *string   `json:"sla_notes,omitempty"`
	IsActive       bool      `json:"is_active"`
	CreatedAt      time.Time `json:"created_at"`
	UpdatedAt      time.Time `json:"updated_at"`
}

// CreateRentalVendorRequest is the payload for POST /api/v1/rental-vendors.
type CreateRentalVendorRequest struct {
	Name           string  `json:"name"`
	PICName        *string `json:"pic_name,omitempty"`
	PICPhone       *string `json:"pic_phone,omitempty"`
	EmergencyPhone *string `json:"emergency_phone,omitempty"`
	SLANotes       *string `json:"sla_notes,omitempty"`
}

// VehicleDocument represents a row in flt_vehicle_documents.
type VehicleDocument struct {
	ID              uuid.UUID `json:"id"`
	TenantID        uuid.UUID `json:"tenant_id"`
	VehicleID       uuid.UUID `json:"vehicle_id"`
	DocType         string    `json:"doc_type"`
	DocNumber       *string   `json:"doc_number,omitempty"`
	ExpiryDate      string    `json:"expiry_date"`
	CostAmount      float64   `json:"cost_amount"`
	FileURL         *string   `json:"file_url,omitempty"`
	ReminderH30Sent bool      `json:"reminder_h30_sent"`
	ReminderH7Sent  bool      `json:"reminder_h7_sent"`
	ReminderH1Sent  bool      `json:"reminder_h1_sent"`
	CreatedAt       time.Time `json:"created_at"`
	UpdatedAt       time.Time `json:"updated_at"`
}

// CreateVehicleDocumentRequest is the payload for POST /api/v1/vehicles/{id}/documents.
type CreateVehicleDocumentRequest struct {
	DocType    string  `json:"doc_type"`
	DocNumber  *string `json:"doc_number,omitempty"`
	ExpiryDate string  `json:"expiry_date"`
	CostAmount float64 `json:"cost_amount"`
	FileURL    *string `json:"file_url,omitempty"`
}

// FleetCard represents a row in flt_fleet_cards.
type FleetCard struct {
	ID          uuid.UUID  `json:"id"`
	TenantID    uuid.UUID  `json:"tenant_id"`
	VehicleID   *uuid.UUID `json:"vehicle_id,omitempty"`
	CardType    string     `json:"card_type"`
	CardNumber  string     `json:"card_number"`
	Provider    *string    `json:"provider,omitempty"`
	LastBalance float64    `json:"last_balance"`
	IsActive    bool       `json:"is_active"`
	CreatedAt   time.Time  `json:"created_at"`
	UpdatedAt   time.Time  `json:"updated_at"`
}

// CreateFleetCardRequest is the payload for POST /api/v1/fleet-cards.
type CreateFleetCardRequest struct {
	VehicleID   *uuid.UUID `json:"vehicle_id,omitempty"`
	CardType    string     `json:"card_type"`
	CardNumber  string     `json:"card_number"`
	Provider    *string    `json:"provider,omitempty"`
	LastBalance float64    `json:"last_balance"`
}

// ListFleetCardsFilter holds optional filters for GET /api/v1/fleet-cards.
type ListFleetCardsFilter struct {
	VehicleID *uuid.UUID
	CardType  string
	Page      int
	Limit     int
}
