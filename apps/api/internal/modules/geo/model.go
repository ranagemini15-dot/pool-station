package geo

import (
	"encoding/json"
	"time"

	"github.com/google/uuid"
)

// Geofence represents a row in geo_geofences.
type Geofence struct {
	ID        uuid.UUID       `json:"id"`
	TenantID  uuid.UUID       `json:"tenant_id"`
	Name      string          `json:"name"`
	FenceType string          `json:"fence_type"`
	Area      json.RawMessage `json:"area"`
	IsActive  bool            `json:"is_active"`
	CreatedAt time.Time       `json:"created_at"`
	UpdatedAt time.Time       `json:"updated_at"`
}

// CreateGeofenceRequest is the payload for POST /api/v1/geofences.
type CreateGeofenceRequest struct {
	Name      string          `json:"name"`
	FenceType string          `json:"fence_type"`
	Area      json.RawMessage `json:"area"`
}

// TelemetryLocation represents a row in geo_telemetry_locations.
type TelemetryLocation struct {
	ID         int64      `json:"id"`
	TenantID   uuid.UUID  `json:"tenant_id"`
	VehicleID  uuid.UUID  `json:"vehicle_id"`
	BookingID  *uuid.UUID `json:"booking_id,omitempty"`
	Source     string     `json:"source"`
	Latitude   float64    `json:"latitude"`
	Longitude  float64    `json:"longitude"`
	SpeedKMH   *float64   `json:"speed_kmh,omitempty"`
	Heading    *float64   `json:"heading,omitempty"`
	AccuracyM  *float64   `json:"accuracy_m,omitempty"`
	IgnitionOn *bool      `json:"ignition_on,omitempty"`
	OdometerKM *int       `json:"odometer_km,omitempty"`
	RecordedAt time.Time  `json:"recorded_at"`
	ReceivedAt time.Time  `json:"received_at"`
}

// TelemetryIngestRequest matches docs/openapi.yaml TelemetryIngestRequest.
type TelemetryIngestRequest struct {
	VehicleID          uuid.UUID  `json:"vehicle_id"`
	BookingID          *uuid.UUID `json:"booking_id,omitempty"`
	DriverAssignmentID *uuid.UUID `json:"driver_assignment_id,omitempty"`
	Source             string     `json:"source"`
	Latitude           float64    `json:"latitude"`
	Longitude          float64    `json:"longitude"`
	SpeedKMH           *float64   `json:"speed_kmh,omitempty"`
	Heading            *float64   `json:"heading,omitempty"`
	AccuracyM          *float64   `json:"accuracy_m,omitempty"`
	IgnitionOn         *bool      `json:"ignition_on,omitempty"`
	OdometerKM         *int       `json:"odometer_km,omitempty"`
	BatteryLevel       *int       `json:"battery_level,omitempty"`
	IsCharging         *bool      `json:"is_charging,omitempty"`
	IsMockLocation     *bool      `json:"is_mock_location,omitempty"`
	RecordedAt         time.Time  `json:"recorded_at"`
}

// TelemetryBatchPoint represents a single point inside a batch ingest payload from offline mobile sync.
type TelemetryBatchPoint struct {
	BookingID          *uuid.UUID `json:"booking_id,omitempty"`
	DriverAssignmentID *uuid.UUID `json:"driver_assignment_id,omitempty"`
	VehicleID          *uuid.UUID `json:"vehicle_id,omitempty"`
	Source             string     `json:"source,omitempty"`
	Latitude           float64    `json:"latitude"`
	Longitude          float64    `json:"longitude"`
	SpeedKMH           *float64   `json:"speed_kmh,omitempty"`
	Heading            *float64   `json:"heading,omitempty"`
	AccuracyM          *float64   `json:"accuracy_m,omitempty"`
	BatteryLevel       *int       `json:"battery_level,omitempty"`
	IsCharging         *bool      `json:"is_charging,omitempty"`
	IsMockLocation     *bool      `json:"is_mock_location,omitempty"`
	EventType          string     `json:"event_type,omitempty"`
	RecordedAt         time.Time  `json:"recorded_at"`
}

// TelemetryBatchIngestRequest supports batch backfill from SQLite offline_gps_buffer.
type TelemetryBatchIngestRequest struct {
	Points []TelemetryBatchPoint `json:"points"`
}

// VehicleLocationResponse bundles latest position and recent track history.
type VehicleLocationResponse struct {
	VehicleID uuid.UUID           `json:"vehicle_id"`
	Latest    *TelemetryLocation  `json:"latest,omitempty"`
	History   []TelemetryLocation `json:"history"`
}

// GeofenceAlert represents a row in geo_geofence_alerts.
type GeofenceAlert struct {
	ID             uuid.UUID  `json:"id"`
	TenantID       uuid.UUID  `json:"tenant_id"`
	VehicleID      uuid.UUID  `json:"vehicle_id"`
	BookingID      *uuid.UUID `json:"booking_id,omitempty"`
	GeofenceID     *uuid.UUID `json:"geofence_id,omitempty"`
	AlertType      string     `json:"alert_type"`
	Message        *string    `json:"message,omitempty"`
	Latitude       *float64   `json:"latitude,omitempty"`
	Longitude      *float64   `json:"longitude,omitempty"`
	AcknowledgedBy *uuid.UUID `json:"acknowledged_by,omitempty"`
	AcknowledgedAt *time.Time `json:"acknowledged_at,omitempty"`
	CreatedAt      time.Time  `json:"created_at"`
}

// ListAlertsFilter holds optional filters for GET /api/v1/geofence-alerts.
type ListAlertsFilter struct {
	VehicleID      *uuid.UUID
	AlertType      string
	Unacknowledged *bool
	Page           int
	Limit          int
}
