package aud

import (
	"encoding/json"
	"time"

	"github.com/google/uuid"
)

// AuditLog represents a read-only row from aud_audit_logs.
type AuditLog struct {
	ID         int64           `json:"id"`
	TenantID   uuid.UUID       `json:"tenant_id"`
	ActorType  string          `json:"actor_type"`
	ActorID    *uuid.UUID      `json:"actor_id,omitempty"`
	ActorRole  *string         `json:"actor_role,omitempty"`
	Module     string          `json:"module"`
	Action     string          `json:"action"`
	EntityType string          `json:"entity_type"`
	EntityID   *string         `json:"entity_id,omitempty"`
	BeforeData json.RawMessage `json:"before_data,omitempty"`
	AfterData  json.RawMessage `json:"after_data,omitempty"`
	Reason     *string         `json:"reason,omitempty"`
	IPAddress  *string         `json:"ip_address,omitempty"`
	UserAgent  *string         `json:"user_agent,omitempty"`
	Platform   *string         `json:"platform,omitempty"`
	DeviceID   *string         `json:"device_id,omitempty"`
	CreatedAt  time.Time       `json:"created_at"`
}

// ListAuditLogsFilter holds optional query filters for GET /api/v1/audit-logs.
type ListAuditLogsFilter struct {
	Module     string
	Action     string
	ActorID    *uuid.UUID
	EntityType string
	EntityID   string
	From       *time.Time
	To         *time.Time
	Page       int
	Limit      int
}

// BookingPIIRecord represents external driver PII stored on bkg_bookings.
type BookingPIIRecord struct {
	BookingID                   uuid.UUID  `json:"booking_id"`
	BookingCode                 string     `json:"booking_code"`
	DriverMode                  string     `json:"driver_mode"`
	ExternalDriverName          *string    `json:"external_driver_name,omitempty"`
	ExternalDriverRelation      *string    `json:"external_driver_relation,omitempty"`
	ExternalDriverPhone         *string    `json:"external_driver_phone,omitempty"`
	ExternalDriverLicenseNo     *string    `json:"external_driver_license_no,omitempty"`
	ExternalDriverLicenseExpiry *string    `json:"external_driver_license_expiry,omitempty"`
	ExternalDriverKTPURL        *string    `json:"external_driver_ktp_url,omitempty"`
	ExternalDriverSIMURL        *string    `json:"external_driver_sim_url,omitempty"`
	PIIExpiresAt                *time.Time `json:"pii_expires_at,omitempty"`
	WaiverAcceptedAt            *time.Time `json:"waiver_accepted_at,omitempty"`
}
