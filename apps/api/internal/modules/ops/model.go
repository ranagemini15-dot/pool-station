package ops

import (
	"time"

	"github.com/google/uuid"
)

// GpsPoint represents a geographic coordinate pair.
type GpsPoint struct {
	Latitude  float64 `json:"latitude"`
	Longitude float64 `json:"longitude"`
}

// InspectionTemplate represents a row in ops_inspection_templates.
type InspectionTemplate struct {
	ID              uuid.UUID `json:"id"`
	TenantID        uuid.UUID `json:"tenant_id"`
	VehicleCategory string    `json:"vehicle_category"`
	ItemCode        string    `json:"item_code"`
	ItemLabel       string    `json:"item_label"`
	IsRequired      bool      `json:"is_required"`
	SortOrder       int       `json:"sort_order"`
	IsActive        bool      `json:"is_active"`
}

// CreateInspectionTemplateRequest is the JSON payload for POST /api/v1/inspection-templates.
type CreateInspectionTemplateRequest struct {
	VehicleCategory string `json:"vehicle_category"`
	ItemCode        string `json:"item_code"`
	ItemLabel       string `json:"item_label"`
	IsRequired      *bool  `json:"is_required,omitempty"`
	SortOrder       int    `json:"sort_order"`
	IsActive        *bool  `json:"is_active,omitempty"`
}

// UpdateInspectionTemplateRequest is the JSON payload for PATCH /api/v1/inspection-templates/{id}.
type UpdateInspectionTemplateRequest struct {
	ItemLabel  *string `json:"item_label,omitempty"`
	IsRequired *bool   `json:"is_required,omitempty"`
	SortOrder  *int    `json:"sort_order,omitempty"`
	IsActive   *bool   `json:"is_active,omitempty"`
}

// VehicleHandover represents a row in ops_vehicle_handovers.
type VehicleHandover struct {
	ID                 uuid.UUID       `json:"id"`
	TenantID           uuid.UUID       `json:"tenant_id"`
	BookingID          uuid.UUID       `json:"booking_id"`
	HandoverType       string          `json:"handover_type"`
	ActorID            uuid.UUID       `json:"actor_id"`
	OdometerKM         int             `json:"odometer_km"`
	FuelLevelPct       *int            `json:"fuel_level_pct,omitempty"`
	FleetCardID        *uuid.UUID      `json:"fleet_card_id,omitempty"`
	CardBalance        *float64        `json:"card_balance,omitempty"`
	ChecklistResult    map[string]bool `json:"checklist_result"`
	PhotoURLs          []string        `json:"photo_urls"`
	GPS                *GpsPoint       `json:"gps,omitempty"`
	DistanceFromPoolM  *int            `json:"distance_from_pool_m,omitempty"`
	SecurityVerifiedBy *uuid.UUID      `json:"security_verified_by,omitempty"`
	SecurityGateAt     *time.Time      `json:"security_gate_at,omitempty"`
	Notes              *string         `json:"notes,omitempty"`
	RecordedAt         time.Time       `json:"recorded_at"`
}

// HandoverRequest matches CheckOutRequest in docs/openapi.yaml for both check-out and check-in,
// plus optional anti-pencil-whipping metadata.
type HandoverRequest struct {
	VehicleQRCode         string          `json:"vehicle_qr_code"`
	OdometerKM            int             `json:"odometer_km"`
	FuelLevelPct          *int            `json:"fuel_level_pct,omitempty"`
	FleetCardID           *uuid.UUID      `json:"fleet_card_id,omitempty"`
	CardBalance           *float64        `json:"card_balance,omitempty"`
	ChecklistResult       map[string]bool `json:"checklist_result"`
	PhotoURLs             []string        `json:"photo_urls"`
	GPS                   *GpsPoint       `json:"gps,omitempty"`
	Notes                 *string         `json:"notes,omitempty"`
	InspectionDurationSec *int            `json:"inspection_duration_sec,omitempty"`
	ClientSubmittedAt     *time.Time      `json:"client_submitted_at,omitempty"`
	OfflineQueued         bool            `json:"offline_queued,omitempty"`
}

// TripExpense represents a row in ops_trip_expenses.
type TripExpense struct {
	ID                uuid.UUID  `json:"id"`
	TenantID          uuid.UUID  `json:"tenant_id"`
	BookingID         uuid.UUID  `json:"booking_id"`
	VehicleID         uuid.UUID  `json:"vehicle_id"`
	FleetCardID       *uuid.UUID `json:"fleet_card_id,omitempty"`
	ExpenseType       string     `json:"expense_type"`
	Amount            float64    `json:"amount"`
	Liters            *float64   `json:"liters,omitempty"`
	FuelTypeCode      *string    `json:"fuel_type_code,omitempty"`
	UnitPricePerLiter *float64   `json:"unit_price_per_liter,omitempty"`
	IsFullTank        bool       `json:"is_full_tank"`
	CostCenterCode    *string    `json:"cost_center_code,omitempty"`
	ReceiptURL        *string    `json:"receipt_url,omitempty"`
	BilledTo          string     `json:"billed_to"`
	SubmittedBy       uuid.UUID  `json:"submitted_by"`
	CreatedAt         time.Time  `json:"created_at"`
}

// CreateExpenseRequest is the payload for POST /api/v1/bookings/{id}/expenses.
type CreateExpenseRequest struct {
	ExpenseType       string     `json:"expense_type"`
	Amount            float64    `json:"amount"`
	Liters            *float64   `json:"liters,omitempty"`
	FuelTypeCode      *string    `json:"fuel_type_code,omitempty"`
	UnitPricePerLiter *float64   `json:"unit_price_per_liter,omitempty"`
	IsFullTank        bool       `json:"is_full_tank"`
	FleetCardID       *uuid.UUID `json:"fleet_card_id,omitempty"`
	CostCenterCode    *string    `json:"cost_center_code,omitempty"`
	BilledTo          string     `json:"billed_to"`
	ReceiptURL        *string    `json:"receipt_url,omitempty"`
}

// WorkOrder represents a row in ops_work_orders.
type WorkOrder struct {
	ID                uuid.UUID  `json:"id"`
	TenantID          uuid.UUID  `json:"tenant_id"`
	VehicleID         uuid.UUID  `json:"vehicle_id"`
	VendorID          *uuid.UUID `json:"vendor_id,omitempty"`
	OrderType         string     `json:"order_type"`
	Status            string     `json:"status"`
	IsUnsafeToDrive   bool       `json:"is_unsafe_to_drive"`
	WorkshopName      *string    `json:"workshop_name,omitempty"`
	OdometerAtService *int       `json:"odometer_at_service,omitempty"`
	IssueSummary      string     `json:"issue_summary"`
	BlockedRange      *string    `json:"blocked_range,omitempty"`
	PartsCost         float64    `json:"parts_cost"`
	LaborCost         float64    `json:"labor_cost"`
	WarrantyUntil     *string    `json:"warranty_until,omitempty"`
	EstimatedFinishAt *time.Time `json:"estimated_finish_at,omitempty"`
	ReportedBy        *uuid.UUID `json:"reported_by,omitempty"`
	CompletedAt       *time.Time `json:"completed_at,omitempty"`
	CreatedAt         time.Time  `json:"created_at"`
	UpdatedAt         time.Time  `json:"updated_at"`
}

// ListWorkOrdersFilter holds optional filters for GET /api/v1/work-orders.
type ListWorkOrdersFilter struct {
	VehicleID *uuid.UUID
	Status    string
	Page      int
	Limit     int
}

// CreateWorkOrderRequest is the payload for POST /api/v1/work-orders.
type CreateWorkOrderRequest struct {
	VehicleID         uuid.UUID  `json:"vehicle_id"`
	VendorID          *uuid.UUID `json:"vendor_id,omitempty"`
	OrderType         string     `json:"order_type"`
	IsUnsafeToDrive   bool       `json:"is_unsafe_to_drive"`
	WorkshopName      *string    `json:"workshop_name,omitempty"`
	OdometerAtService *int       `json:"odometer_at_service,omitempty"`
	IssueSummary      string     `json:"issue_summary"`
	StartTime         *time.Time `json:"start_time,omitempty"`
	EndTime           *time.Time `json:"end_time,omitempty"`
	PartsCost         float64    `json:"parts_cost"`
	LaborCost         float64    `json:"labor_cost"`
	WarrantyUntil     *string    `json:"warranty_until,omitempty"`
	EstimatedFinishAt *time.Time `json:"estimated_finish_at,omitempty"`
}

// UpdateWorkOrderStatusRequest is the payload for PATCH /api/v1/work-orders/{id}/status.
type UpdateWorkOrderStatusRequest struct {
	Status    string   `json:"status"`
	PartsCost *float64 `json:"parts_cost,omitempty"`
	LaborCost *float64 `json:"labor_cost,omitempty"`
}

// IncidentReport represents a row in ops_incident_reports.
type IncidentReport struct {
	ID               uuid.UUID  `json:"id"`
	TenantID         uuid.UUID  `json:"tenant_id"`
	BookingID        *uuid.UUID `json:"booking_id,omitempty"`
	VehicleID        uuid.UUID  `json:"vehicle_id"`
	IncidentType     string     `json:"incident_type"`
	Chronology       string     `json:"chronology"`
	Location         *GpsPoint  `json:"location,omitempty"`
	PhotoURLs        []string   `json:"photo_urls"`
	InsuranceClaimNo *string    `json:"insurance_claim_no,omitempty"`
	OwnRiskAmount    float64    `json:"own_risk_amount"`
	BilledTo         *string    `json:"billed_to,omitempty"`
	WorkOrderID      *uuid.UUID `json:"work_order_id,omitempty"`
	ReportedBy       uuid.UUID  `json:"reported_by"`
	OccurredAt       time.Time  `json:"occurred_at"`
	CreatedAt        time.Time  `json:"created_at"`
}

// ListIncidentsFilter holds optional filters for GET /api/v1/incidents.
type ListIncidentsFilter struct {
	VehicleID    *uuid.UUID
	IncidentType string
	Page         int
	Limit        int
}

// CreateIncidentRequest is the payload for POST /api/v1/incidents.
type CreateIncidentRequest struct {
	BookingID        *uuid.UUID `json:"booking_id,omitempty"`
	VehicleID        uuid.UUID  `json:"vehicle_id"`
	IncidentType     string     `json:"incident_type"`
	Chronology       string     `json:"chronology"`
	Location         *GpsPoint  `json:"location,omitempty"`
	PhotoURLs        []string   `json:"photo_urls"`
	InsuranceClaimNo *string    `json:"insurance_claim_no,omitempty"`
	OwnRiskAmount    float64    `json:"own_risk_amount"`
	BilledTo         *string    `json:"billed_to,omitempty"`
	WorkOrderID      *uuid.UUID `json:"work_order_id,omitempty"`
	OccurredAt       time.Time  `json:"occurred_at"`
}

// TrafficFine represents a row in ops_traffic_fines.
type TrafficFine struct {
	ID           uuid.UUID  `json:"id"`
	TenantID     uuid.UUID  `json:"tenant_id"`
	VehicleID    uuid.UUID  `json:"vehicle_id"`
	BookingID    *uuid.UUID `json:"booking_id,omitempty"`
	ViolationAt  time.Time  `json:"violation_at"`
	TicketNumber *string    `json:"ticket_number,omitempty"`
	Amount       float64    `json:"amount"`
	BilledTo     string     `json:"billed_to"`
	Status       string     `json:"status"`
	DriverNote   *string    `json:"driver_note,omitempty"`
	ReceiptURL   *string    `json:"receipt_url,omitempty"`
	PaidAt       *time.Time `json:"paid_at,omitempty"`
	CreatedAt    time.Time  `json:"created_at"`
}

// ListTrafficFinesFilter holds optional filters for GET /api/v1/traffic-fines.
type ListTrafficFinesFilter struct {
	VehicleID *uuid.UUID
	Status    string
	Page      int
	Limit     int
}

// CreateTrafficFineRequest is the payload for POST /api/v1/traffic-fines.
type CreateTrafficFineRequest struct {
	VehicleID    uuid.UUID  `json:"vehicle_id"`
	BookingID    *uuid.UUID `json:"booking_id,omitempty"`
	ViolationAt  time.Time  `json:"violation_at"`
	TicketNumber *string    `json:"ticket_number,omitempty"`
	Amount       float64    `json:"amount"`
	BilledTo     string     `json:"billed_to"`
	DriverNote   *string    `json:"driver_note,omitempty"`
	ReceiptURL   *string    `json:"receipt_url,omitempty"`
}

// BookingContext holds booking & vehicle details needed for handover / expense workflows.
type BookingContext struct {
	ID                uuid.UUID
	VehicleID         uuid.UUID
	Status            string
	PickupPoolID      *uuid.UUID
	ReturnPoolID      *uuid.UUID
	CostCenterCode    *string
	VehicleQRCode     string
	VehicleOdometerKM int
	VehiclePoolID     *uuid.UUID
	VehicleStatus     string
}
