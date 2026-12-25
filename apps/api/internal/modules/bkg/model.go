package bkg

import (
	"time"

	"github.com/google/uuid"
)

// Booking represents a row in bkg_bookings.
type Booking struct {
	ID                          uuid.UUID                    `json:"id"`
	TenantID                    uuid.UUID                    `json:"tenant_id"`
	BookingCode                 string                       `json:"booking_code"`
	RequesterID                 uuid.UUID                    `json:"requester_id"`
	VehicleID                   uuid.UUID                    `json:"vehicle_id"`
	DriverMode                  string                       `json:"driver_mode"`
	InternalDriverID            *uuid.UUID                   `json:"internal_driver_id,omitempty"`
	TripPurpose                 string                       `json:"trip_purpose"`
	CostCenterCode              *string                      `json:"cost_center_code,omitempty"`
	PickupPoolID                *uuid.UUID                   `json:"pickup_pool_id,omitempty"`
	ReturnPoolID                *uuid.UUID                   `json:"return_pool_id,omitempty"`
	Destination                 string                       `json:"destination"`
	PassengerCount              int                          `json:"passenger_count"`
	Notes                       *string                      `json:"notes,omitempty"`
	StartTime                   time.Time                    `json:"start_time"`
	EndTime                     time.Time                    `json:"end_time"`
	BlockedRange                string                       `json:"blocked_range"`
	IsOvertime                  bool                         `json:"is_overtime"`
	OvertimeMinutes             int                          `json:"overtime_minutes"`
	OvertimeSyncedToHRIS        bool                         `json:"overtime_synced_to_hris"`
	ParentBookingID             *uuid.UUID                   `json:"parent_booking_id,omitempty"`
	RecurrenceRule              *string                      `json:"recurrence_rule,omitempty"`
	IsEmergency                 bool                         `json:"is_emergency"`
	OverrideReason              *string                      `json:"override_reason,omitempty"`
	OverrideBy                  *uuid.UUID                   `json:"override_by,omitempty"`
	ExternalDriverName          *string                      `json:"external_driver_name,omitempty"`
	ExternalDriverRelation      *string                      `json:"external_driver_relation,omitempty"`
	ExternalDriverPhone         *string                      `json:"external_driver_phone,omitempty"`
	ExternalDriverLicenseNo     *string                      `json:"external_driver_license_no,omitempty"`
	ExternalDriverLicenseExpiry *string                      `json:"external_driver_license_expiry,omitempty"`
	ExternalDriverKTPURL        *string                      `json:"external_driver_ktp_url,omitempty"`
	ExternalDriverSIMURL        *string                      `json:"external_driver_sim_url,omitempty"`
	PIIExpiresAt                *time.Time                   `json:"pii_expires_at,omitempty"`
	WaiverAcceptedAt            *time.Time                   `json:"waiver_accepted_at,omitempty"`
	Status                      string                       `json:"status"`
	GatePassQR                  *string                      `json:"gate_pass_qr,omitempty"`
	DriverAckStatus             *string                      `json:"driver_ack_status,omitempty"`
	DriverAckAt                 *time.Time                   `json:"driver_ack_at,omitempty"`
	IsScheduleLocked            bool                         `json:"is_schedule_locked"`
	Approvals                   []BookingApproval            `json:"approvals,omitempty"`
	PendingStep                 *BookingApproval             `json:"pending_step,omitempty"`
	PreemptedBookings           []PreemptedBookingSummary    `json:"preempted_bookings,omitempty"`
	PreemptedDriverAssignments  []PreemptedAssignmentSummary `json:"preempted_driver_assignments,omitempty"`
	CreatedAt                   time.Time                    `json:"created_at"`
	UpdatedAt                   time.Time                    `json:"updated_at"`
}

// PreemptedBookingSummary describes an existing booking auto-cancelled by an Emergency Override.
type PreemptedBookingSummary struct {
	ID             uuid.UUID `json:"id"`
	BookingCode    string    `json:"booking_code"`
	RequesterID    uuid.UUID `json:"requester_id"`
	RequesterName  string    `json:"requester_name,omitempty"`
	VehicleID      uuid.UUID `json:"vehicle_id"`
	PreviousStatus string    `json:"previous_status"`
	Destination    string    `json:"destination"`
	StartTime      time.Time `json:"start_time"`
	EndTime        time.Time `json:"end_time"`
}

// PreemptedAssignmentSummary describes a scheduled driver-only assignment auto-cancelled by an Emergency Override.
type PreemptedAssignmentSummary struct {
	ID             uuid.UUID `json:"id"`
	AssignmentCode string    `json:"assignment_code"`
	DriverID       uuid.UUID `json:"driver_id"`
	DriverName     string    `json:"driver_name"`
	RequesterName  string    `json:"requester_name"`
	VehicleNote    string    `json:"vehicle_note"`
	Destination    string    `json:"destination"`
	StartTime      time.Time `json:"start_time"`
	EndTime        time.Time `json:"end_time"`
}

// BookingApproval represents a row in bkg_booking_approvals.
type BookingApproval struct {
	ID           uuid.UUID  `json:"id"`
	TenantID     uuid.UUID  `json:"tenant_id"`
	BookingID    uuid.UUID  `json:"booking_id"`
	StepOrder    int        `json:"step_order"`
	ApproverID   uuid.UUID  `json:"approver_id"`
	ApproverName *string    `json:"approver_name,omitempty"`
	ApproverRole *string    `json:"approver_role,omitempty"`
	StageType    string     `json:"stage_type,omitempty"` // SUPERVISOR_APPROVAL | GA_DISPATCH | REQUESTER_CONFIRMATION
	StepLabel    string     `json:"step_label,omitempty"`
	Decision     string     `json:"decision"`
	Comment      *string    `json:"comment,omitempty"`
	DecidedAt    *time.Time `json:"decided_at,omitempty"`
	SLADueAt     *time.Time `json:"sla_due_at,omitempty"`
	CreatedAt    time.Time  `json:"created_at"`
}

// BookingVehicleHistory represents a row in bkg_booking_vehicle_history.
type BookingVehicleHistory struct {
	ID           uuid.UUID `json:"id"`
	TenantID     uuid.UUID `json:"tenant_id"`
	BookingID    uuid.UUID `json:"booking_id"`
	OldVehicleID uuid.UUID `json:"old_vehicle_id"`
	NewVehicleID uuid.UUID `json:"new_vehicle_id"`
	Reason       string    `json:"reason"`
	ChangedBy    uuid.UUID `json:"changed_by"`
	ChangedAt    time.Time `json:"changed_at"`
}

// TenantPolicy holds booking-relevant fields from sys_tenant_policies.
type TenantPolicy struct {
	TenantID                  uuid.UUID
	DefaultBufferMinutes      int
	ApprovalSLAHours          int
	PIIPurgeEnabled           bool
	PIIRetentionDays          int
	AllowPersonalTripGlobal   bool
	AllowExternalDriverGlobal bool
}

// VehicleInfo holds validation-relevant fields from flt_vehicles.
type VehicleInfo struct {
	ID                   uuid.UUID
	CurrentPoolID        *uuid.UUID
	PlateNumber          string
	Status               string
	SeatCapacity         int
	AllowPersonalTrip    bool
	AllowExternalDriver  bool
	IncludesVendorDriver bool
	IsActive             bool
}

// UserInfo holds requester/approver fields from emp_user.
type UserInfo struct {
	ID                 uuid.UUID
	EmployeeID         string
	FullName           string
	Role               string
	Status             string
	SupervisorID       *uuid.UUID
	DelegateApproverID *uuid.UUID
	CostCenterCode     *string
	SimNumber          *string
	SimExpiryDate      *string
}

// ExternalDriverInput matches the nested external_driver schema in docs/openapi.yaml.
type ExternalDriverInput struct {
	Name           string `json:"name"`
	Relation       string `json:"relation"`
	Phone          string `json:"phone"`
	LicenseNo      string `json:"license_no"`
	LicenseExpiry  string `json:"license_expiry"`
	KTPURL         string `json:"ktp_url"`
	SIMURL         string `json:"sim_url"`
	WaiverAccepted bool   `json:"waiver_accepted"`
}

// CreateBookingRequest is the JSON payload for POST /api/v1/bookings.
type CreateBookingRequest struct {
	RequesterID                 *uuid.UUID           `json:"requester_id,omitempty"`
	VehicleID                   uuid.UUID            `json:"vehicle_id"`
	DriverMode                  string               `json:"driver_mode"`
	InternalDriverID            *uuid.UUID           `json:"internal_driver_id,omitempty"`
	TripPurpose                 string               `json:"trip_purpose"`
	CostCenterCode              *string              `json:"cost_center_code,omitempty"`
	PickupPoolID                *uuid.UUID           `json:"pickup_pool_id,omitempty"`
	ReturnPoolID                *uuid.UUID           `json:"return_pool_id,omitempty"`
	Destination                 string               `json:"destination"`
	PassengerCount              int                  `json:"passenger_count"`
	Notes                       *string              `json:"notes,omitempty"`
	StartTime                   time.Time            `json:"start_time"`
	EndTime                     time.Time            `json:"end_time"`
	ParentBookingID             *uuid.UUID           `json:"parent_booking_id,omitempty"`
	RecurrenceRule              *string              `json:"recurrence_rule,omitempty"`
	IsEmergency                 bool                 `json:"is_emergency"`
	DirectApprove               bool                 `json:"direct_approve,omitempty"`
	OverrideReason              *string              `json:"override_reason,omitempty"`
	CancelConflicting           *bool                `json:"cancel_conflicting,omitempty"`
	CancelAllInRange            bool                 `json:"cancel_all_in_range,omitempty"`
	ExternalDriver              *ExternalDriverInput `json:"external_driver,omitempty"`
	ExternalDriverName          *string              `json:"external_driver_name,omitempty"`
	ExternalDriverRelation      *string              `json:"external_driver_relation,omitempty"`
	ExternalDriverPhone         *string              `json:"external_driver_phone,omitempty"`
	ExternalDriverLicenseNo     *string              `json:"external_driver_license_no,omitempty"`
	ExternalDriverLicenseExpiry *string              `json:"external_driver_license_expiry,omitempty"`
	ExternalDriverKTPURL        *string              `json:"external_driver_ktp_url,omitempty"`
	ExternalDriverSIMURL        *string              `json:"external_driver_sim_url,omitempty"`
	WaiverAccepted              bool                 `json:"waiver_accepted"`
}

// ListBookingsFilter holds optional query filters for GET /api/v1/bookings.
type ListBookingsFilter struct {
	Status    string
	VehicleID *uuid.UUID
	From      *time.Time
	To        *time.Time
	Page      int
	Limit     int
}

// ApproveBookingRequest is the JSON payload for POST /api/v1/bookings/{id}/approve.
type ApproveBookingRequest struct {
	Decision       string  `json:"decision"`
	Comment        string  `json:"comment"`
	OverrideReason *string `json:"override_reason,omitempty"`
}

// CancelBookingRequest is the JSON payload for POST /api/v1/bookings/{id}/cancel.
type CancelBookingRequest struct {
	Reason string `json:"reason"`
}

// ReassignVehicleRequest is the JSON payload for POST /api/v1/bookings/{id}/reassign-vehicle.
type ReassignVehicleRequest struct {
	NewVehicleID uuid.UUID `json:"new_vehicle_id"`
	Reason       string    `json:"reason"`
}

// ReassignVehicleResponse bundles updated booking and history record.
type ReassignVehicleResponse struct {
	Booking *Booking               `json:"booking"`
	History *BookingVehicleHistory `json:"history"`
}

// ApproveBookingResponse bundles updated booking and approval decision record.
type ApproveBookingResponse struct {
	Booking     *Booking          `json:"booking"`
	Approval    *BookingApproval  `json:"approval"`
	PendingStep *BookingApproval  `json:"pending_step,omitempty"`
	Approvals   []BookingApproval `json:"approvals,omitempty"`
}

// DispatchBookingRequest is the JSON payload for PATCH /api/v1/bookings/{id}/dispatch.
type DispatchBookingRequest struct {
	VehicleID        *uuid.UUID `json:"vehicle_id,omitempty"`
	DriverMode       *string    `json:"driver_mode,omitempty"`
	InternalDriverID *uuid.UUID `json:"internal_driver_id,omitempty"`
	FinalizeApprove  bool       `json:"finalize_approve,omitempty"`
	Reason           string     `json:"reason,omitempty"`
	OverrideReason   *string    `json:"override_reason,omitempty"`
}

// DispatchBookingResponse bundles updated booking, optional swap history, and approval state.
type DispatchBookingResponse struct {
	Booking     *Booking               `json:"booking"`
	History     *BookingVehicleHistory `json:"history,omitempty"`
	Approval    *BookingApproval       `json:"approval,omitempty"`
	PendingStep *BookingApproval       `json:"pending_step,omitempty"`
	Approvals   []BookingApproval      `json:"approvals,omitempty"`
}

// RescheduleBookingRequest is the JSON payload for PATCH /api/v1/bookings/{id}/reschedule.
type RescheduleBookingRequest struct {
	StartTime time.Time  `json:"start_time"`
	EndTime   time.Time  `json:"end_time"`
	VehicleID *uuid.UUID `json:"vehicle_id,omitempty"`
	Reason    *string    `json:"reason,omitempty"`
}
