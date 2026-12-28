package ops

import (
	"time"

	"github.com/google/uuid"
)

// WarrantySummary provides active warranty context inside issue/WO detail responses.
type WarrantySummary struct {
	ID                uuid.UUID `json:"id"`
	VehicleID         uuid.UUID `json:"vehicle_id"`
	CoverageType      string    `json:"coverage_type"`
	ComponentCategory string    `json:"component_category"`
	PolicyNumber      *string   `json:"policy_number,omitempty"`
	ProviderName      string    `json:"provider_name"`
	ValidFromDate     string    `json:"valid_from_date"`
	ValidUntilDate    string    `json:"valid_until_date"`
	ValidUntilKM      *int      `json:"valid_until_km,omitempty"`
}

// Issue represents a row in ops_issues.
type Issue struct {
	ID               uuid.UUID  `json:"id"`
	TenantID         uuid.UUID  `json:"tenant_id"`
	IssueNumber      string     `json:"issue_number"`
	VehicleID        uuid.UUID  `json:"vehicle_id"`
	BookingID        *uuid.UUID `json:"booking_id,omitempty"`
	Source           string     `json:"source"`
	Category         string     `json:"category"`
	Title            string     `json:"title"`
	Description      *string    `json:"description,omitempty"`
	DTCCode          *string    `json:"dtc_code,omitempty"`
	Priority         string     `json:"priority"`
	IsUnsafeToDrive  bool       `json:"is_unsafe_to_drive"`
	Status           string     `json:"status"`
	OdometerKM       *int       `json:"odometer_km,omitempty"`
	PhotoURLs        []string   `json:"photo_urls"`
	WorkOrderID      *uuid.UUID `json:"work_order_id,omitempty"`
	ReportedBy       *uuid.UUID `json:"reported_by,omitempty"`
	AssignedTo       *uuid.UUID `json:"assigned_to,omitempty"`
	ResolvedAt             *time.Time `json:"resolved_at,omitempty"`
	ResolutionNotes        *string    `json:"resolution_notes,omitempty"`
	DriverVerifiedAt       *time.Time `json:"driver_verified_at,omitempty"`
	DriverVerifiedBy       *uuid.UUID `json:"driver_verified_by,omitempty"`
	DriverVerificationNote *string    `json:"driver_verification_note,omitempty"`
	CreatedAt              time.Time  `json:"created_at"`
	UpdatedAt              time.Time  `json:"updated_at"`
}

// DriverVerifyIssueRequest is the payload for POST /api/v1/issues/{id}/driver-verify.
type DriverVerifyIssueRequest struct {
	Note string `json:"note,omitempty"`
}

type IssueDetail struct {
	Issue            *Issue            `json:"issue"`
	ActiveWarranties []WarrantySummary `json:"active_warranties"`
}

type ListIssuesFilter struct {
	VehicleID       *uuid.UUID
	Status          string
	Priority        string
	Source          string
	IsUnsafeToDrive *bool
	Page            int
	Limit           int
}

type CreateIssueRequest struct {
	VehicleID       uuid.UUID  `json:"vehicle_id"`
	BookingID       *uuid.UUID `json:"booking_id,omitempty"`
	Source          string     `json:"source"`
	Category        string     `json:"category"`
	Title           string     `json:"title"`
	Description     *string    `json:"description,omitempty"`
	DTCCode         *string    `json:"dtc_code,omitempty"`
	Priority        string     `json:"priority"`
	IsUnsafeToDrive bool       `json:"is_unsafe_to_drive"`
	OdometerKM      *int       `json:"odometer_km,omitempty"`
	PhotoURLs       []string   `json:"photo_urls"`
}

type UpdateIssueRequest struct {
	Priority        *string    `json:"priority,omitempty"`
	Status          *string    `json:"status,omitempty"`
	IsUnsafeToDrive *bool      `json:"is_unsafe_to_drive,omitempty"`
	AssignedTo      *uuid.UUID `json:"assigned_to,omitempty"`
	WorkOrderID     *uuid.UUID `json:"work_order_id,omitempty"`
	ResolutionNotes *string    `json:"resolution_notes,omitempty"`
}

type ConvertIssuesToWorkOrderRequest struct {
	VehicleID       uuid.UUID   `json:"vehicle_id"`
	IssueIDs        []uuid.UUID `json:"issue_ids"`
	OrderType       string      `json:"order_type"`
	IsUnsafeToDrive bool        `json:"is_unsafe_to_drive"`
	WorkshopName    *string     `json:"workshop_name,omitempty"`
	IssueSummary    string      `json:"issue_summary"`
	StartTime       *time.Time  `json:"start_time,omitempty"`
	EndTime         *time.Time  `json:"end_time,omitempty"`
}

type ConvertIssuesResponse struct {
	WorkOrder *WorkOrder `json:"work_order"`
	Issues    []Issue    `json:"issues"`
}

// WorkOrderItem represents a row in ops_work_order_items.
type WorkOrderItem struct {
	ID              uuid.UUID  `json:"id"`
	TenantID        uuid.UUID  `json:"tenant_id"`
	WorkOrderID     uuid.UUID  `json:"work_order_id"`
	ItemType        string     `json:"item_type"`
	PartID          *uuid.UUID `json:"part_id,omitempty"`
	Description     string     `json:"description"`
	Qty             float64    `json:"qty"`
	UnitCost        float64    `json:"unit_cost"`
	TaxAmount       float64    `json:"tax_amount"`
	Subtotal        float64    `json:"subtotal"`
	WarrantyID      *uuid.UUID `json:"warranty_id,omitempty"`
	WarrantyClaimed bool       `json:"warranty_claimed"`
	CreatedAt       time.Time  `json:"created_at"`
	UpdatedAt       time.Time  `json:"updated_at"`
}

type WorkOrderItemRequest struct {
	ItemType        string     `json:"item_type"`
	PartID          *uuid.UUID `json:"part_id,omitempty"`
	Description     string     `json:"description"`
	Qty             float64    `json:"qty"`
	UnitCost        float64    `json:"unit_cost"`
	TaxAmount       float64    `json:"tax_amount"`
	WarrantyID      *uuid.UUID `json:"warranty_id,omitempty"`
	WarrantyClaimed bool       `json:"warranty_claimed"`
}

type WorkOrderDetail struct {
	WorkOrder        *WorkOrder        `json:"work_order"`
	Items            []WorkOrderItem   `json:"items"`
	ActiveWarranties []WarrantySummary `json:"active_warranties"`
}
