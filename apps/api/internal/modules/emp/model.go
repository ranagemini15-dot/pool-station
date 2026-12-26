package emp

import (
	"time"

	"github.com/google/uuid"
)

// Employee represents a row in emp_user.
type Employee struct {
	ID                 uuid.UUID  `json:"id"`
	TenantID           uuid.UUID  `json:"tenant_id"`
	EmployeeID         string     `json:"employee_id"`
	FullName           string     `json:"full_name"`
	Email              string     `json:"email"`
	Phone              *string    `json:"phone,omitempty"`
	Department         *string    `json:"department,omitempty"`
	CostCenterCode     *string    `json:"cost_center_code,omitempty"`
	JobTitle           *string    `json:"job_title,omitempty"`
	Role               string     `json:"role"`
	Status             string     `json:"status"`
	SupervisorID       *uuid.UUID `json:"supervisor_id,omitempty"`
	DelegateApproverID *uuid.UUID `json:"delegate_approver_id,omitempty"`
	SimNumber          *string    `json:"sim_number,omitempty"`
	SimExpiryDate      *string    `json:"sim_expiry_date,omitempty"`
	HRISSyncedAt       *time.Time `json:"hris_synced_at,omitempty"`
	CreatedAt          time.Time  `json:"created_at"`
	UpdatedAt          time.Time  `json:"updated_at"`
}

// ListEmployeesFilter holds optional query filters for GET /api/v1/employees.
type ListEmployeesFilter struct {
	OnlyUserID *uuid.UUID
	Status     string
	Role       string
	Department string
	Search     string
	Page       int
	Limit      int
}

// AvailableDriver represents an internal driver ready for assignment.
type AvailableDriver struct {
	DriverID          uuid.UUID  `json:"driver_id"`
	UserID            uuid.UUID  `json:"user_id"`
	EmployeeID        string     `json:"employee_id"`
	FullName          string     `json:"full_name"`
	Phone             *string    `json:"phone,omitempty"`
	HomePoolID        *uuid.UUID `json:"home_pool_id,omitempty"`
	SimType           *string    `json:"sim_type,omitempty"`
	SimNumber         *string    `json:"sim_number,omitempty"`
	IsAvailable       bool       `json:"is_available"`
	IsHolidayOvertime bool       `json:"is_holiday_overtime,omitempty"`
	HolidayNote       *string    `json:"holiday_note,omitempty"`
}

// HrisEmployeeWebhookPayload matches POST /api/v1/webhooks/hris/employees.
type HrisEmployeeWebhookPayload struct {
	EventID    string  `json:"event_id"`
	TenantCode string  `json:"tenant_code"`
	EmployeeID string  `json:"employee_id"`
	FullName   *string `json:"full_name,omitempty"`
	Email      *string `json:"email,omitempty"`
	Phone      *string `json:"phone,omitempty"`
	Department *string `json:"department,omitempty"`
	JobTitle   *string `json:"job_title,omitempty"`
	Status     string  `json:"status"`
}

// HrisEmployeeWebhookResult summarizes sync and auto-offboarding results.
type HrisEmployeeWebhookResult struct {
	Employee               *Employee `json:"employee"`
	CancelledBookingsCount int64     `json:"cancelled_bookings_count"`
	DriverDisabled         bool      `json:"driver_disabled"`
}

// HrisScheduleItem represents a single SHIFT/LEAVE/SICK/PERMIT/OFF entry.
type HrisScheduleItem struct {
	HRISRefID    string    `json:"hris_ref_id"`
	ScheduleType string    `json:"schedule_type"`
	StartTime    time.Time `json:"start_time"`
	EndTime      time.Time `json:"end_time"`
	Notes        *string   `json:"notes,omitempty"`
}

// HrisDriverScheduleWebhookPayload matches POST /api/v1/webhooks/hris/driver-schedules.
type HrisDriverScheduleWebhookPayload struct {
	EventID    string             `json:"event_id"`
	TenantCode string             `json:"tenant_code"`
	EmployeeID string             `json:"employee_id"`
	Schedules  []HrisScheduleItem `json:"schedules"`
}

// DriverSchedule represents a persisted row in emp_driver_schedules.
type DriverSchedule struct {
	ID           uuid.UUID `json:"id"`
	TenantID     uuid.UUID `json:"tenant_id"`
	DriverID     uuid.UUID `json:"driver_id"`
	ScheduleType string    `json:"schedule_type"`
	TimeRange    string    `json:"time_range"`
	HRISRefID    *string   `json:"hris_ref_id,omitempty"`
	Notes        *string   `json:"notes,omitempty"`
	SyncedAt     time.Time `json:"synced_at"`
}

// DriverScheduleView enriches emp_driver_schedules with driver/employee metadata.
type DriverScheduleView struct {
	ID           uuid.UUID `json:"id"`
	TenantID     uuid.UUID `json:"tenant_id"`
	DriverID     uuid.UUID `json:"driver_id"`
	EmployeeID   string    `json:"employee_id"`
	DriverName   string    `json:"driver_name"`
	SimType      *string   `json:"sim_type,omitempty"`
	ScheduleType string    `json:"schedule_type"`
	TimeRange    string    `json:"time_range"`
	StartTime    time.Time `json:"start_time"`
	EndTime      time.Time `json:"end_time"`
	HRISRefID    *string   `json:"hris_ref_id,omitempty"`
	Notes        *string   `json:"notes,omitempty"`
	SyncedAt     time.Time `json:"synced_at"`
}

// ListDriverSchedulesFilter holds optional filters for GET /api/v1/drivers/schedules.
type ListDriverSchedulesFilter struct {
	DriverID     *uuid.UUID
	DriverUserID *uuid.UUID
	ScheduleType string
	From         *time.Time
	To           *time.Time
	Page         int
	Limit        int
}
