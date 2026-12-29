package sys

import (
	"time"

	"github.com/google/uuid"
)

// TenantPolicy represents sys_tenant_policies.
type TenantPolicy struct {
	TenantID                  uuid.UUID `json:"tenant_id"`
	DefaultBufferMinutes      int       `json:"default_buffer_minutes"`
	NoShowAutoReleaseEnabled  bool      `json:"noshow_autorelease_enabled"`
	NoShowReleaseMinutes      int       `json:"noshow_release_minutes"`
	ApprovalSLAHours          int       `json:"approval_sla_hours"`
	MaxDriverHoursPerDay      int       `json:"max_driver_hours_per_day"`
	MinDriverRestMinutes      int       `json:"min_driver_rest_minutes"`
	PoolCheckinRadiusMeters   int       `json:"pool_checkin_radius_meters"`
	PIIPurgeEnabled           bool      `json:"pii_purge_enabled"`
	PIIRetentionDays          int       `json:"pii_retention_days"`
	TelemetryRetentionDays    int       `json:"telemetry_retention_days"`
	AllowPersonalTripGlobal   bool      `json:"allow_personal_trip_global"`
	AllowExternalDriverGlobal bool      `json:"allow_external_driver_global"`
	LiveTrackingEnabled       bool      `json:"live_tracking_enabled"`
	GPSWatchdogMode           string    `json:"gps_watchdog_mode"`
	TrackingInternalDriver    bool      `json:"tracking_internal_driver"`
	TrackingSelfDrive         bool      `json:"tracking_self_drive"`
	TrackingExternalDriver    bool      `json:"tracking_external_driver"`
	GPSPingMovingSec          int       `json:"gps_ping_moving_sec"`
	GPSPingIdleSec            int       `json:"gps_ping_idle_sec"`
	UpdatedAt                 time.Time `json:"updated_at"`
}

// UpdateTenantPolicyRequest allows partial updates to sys_tenant_policies.
type UpdateTenantPolicyRequest struct {
	DefaultBufferMinutes      *int    `json:"default_buffer_minutes,omitempty"`
	NoShowAutoReleaseEnabled  *bool   `json:"noshow_autorelease_enabled,omitempty"`
	NoShowReleaseMinutes      *int    `json:"noshow_release_minutes,omitempty"`
	ApprovalSLAHours          *int    `json:"approval_sla_hours,omitempty"`
	MaxDriverHoursPerDay      *int    `json:"max_driver_hours_per_day,omitempty"`
	MinDriverRestMinutes      *int    `json:"min_driver_rest_minutes,omitempty"`
	PoolCheckinRadiusMeters   *int    `json:"pool_checkin_radius_meters,omitempty"`
	PIIPurgeEnabled           *bool   `json:"pii_purge_enabled,omitempty"`
	PIIRetentionDays          *int    `json:"pii_retention_days,omitempty"`
	TelemetryRetentionDays    *int    `json:"telemetry_retention_days,omitempty"`
	AllowPersonalTripGlobal   *bool   `json:"allow_personal_trip_global,omitempty"`
	AllowExternalDriverGlobal *bool   `json:"allow_external_driver_global,omitempty"`
	LiveTrackingEnabled       *bool   `json:"live_tracking_enabled,omitempty"`
	GPSWatchdogMode           *string `json:"gps_watchdog_mode,omitempty"`
	TrackingInternalDriver    *bool   `json:"tracking_internal_driver,omitempty"`
	TrackingSelfDrive         *bool   `json:"tracking_self_drive,omitempty"`
	TrackingExternalDriver    *bool   `json:"tracking_external_driver,omitempty"`
	GPSPingMovingSec          *int    `json:"gps_ping_moving_sec,omitempty"`
	GPSPingIdleSec            *int    `json:"gps_ping_idle_sec,omitempty"`
	Reason                    string  `json:"reason,omitempty"`
}

// Pool represents a row in sys_pools with PostGIS Point coordinates extracted.
type Pool struct {
	ID           uuid.UUID `json:"id"`
	TenantID     uuid.UUID `json:"tenant_id"`
	Code         string    `json:"code"`
	Name         string    `json:"name"`
	Address      *string   `json:"address,omitempty"`
	Latitude     float64   `json:"latitude"`
	Longitude    float64   `json:"longitude"`
	RadiusMeters int       `json:"radius_meters"`
	IsActive     bool      `json:"is_active"`
	CreatedAt    time.Time `json:"created_at"`
	UpdatedAt    time.Time `json:"updated_at"`
}

// CreatePoolRequest is the JSON payload for POST /api/v1/pools.
type CreatePoolRequest struct {
	Code         string  `json:"code"`
	Name         string  `json:"name"`
	Address      *string `json:"address,omitempty"`
	Latitude     float64 `json:"latitude"`
	Longitude    float64 `json:"longitude"`
	RadiusMeters int     `json:"radius_meters"`
}

// UpdatePoolRequest is the JSON payload for PATCH /api/v1/pools/{id}.
type UpdatePoolRequest struct {
	Name         *string  `json:"name,omitempty"`
	Address      *string  `json:"address,omitempty"`
	Latitude     *float64 `json:"latitude,omitempty"`
	Longitude    *float64 `json:"longitude,omitempty"`
	RadiusMeters *int     `json:"radius_meters,omitempty"`
	IsActive     *bool    `json:"is_active,omitempty"`
}
