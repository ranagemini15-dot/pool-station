package sopflow

import (
	"time"

	"github.com/google/uuid"
)

type SOPPolicy struct {
	TenantID                          uuid.UUID `json:"tenant_id"`
	FastTrackMaxHours                 int       `json:"fast_track_max_hours"`
	FastTrackInTownOnly               bool      `json:"fast_track_in_town_only"`
	RequirePreCheckoutInspection      bool      `json:"require_pre_checkout_inspection"`
	GPSTrackingRequiredInternalDriver bool      `json:"gps_tracking_required_internal_driver"`
	GPSTrackingRequiredSelfDrive      bool      `json:"gps_tracking_required_self_drive"`
	GPSSilenceAlertMinutes            int       `json:"gps_silence_alert_minutes"`
	GPSViolationEscalationThreshold   int       `json:"gps_violation_escalation_threshold"`
	KeyCustodyLocation                string    `json:"key_custody_location"`
	KeyReturnTimeoutMinutes           int       `json:"key_return_timeout_minutes"`
	PreCheckoutGraceMinutes           int       `json:"pre_checkout_grace_minutes"`
	PublicBookingEnabled              bool      `json:"public_booking_enabled"`
	UpdatedAt                         time.Time `json:"updated_at"`
}

type PoolSummary struct {
	ID             uuid.UUID `json:"id"`
	Code           string    `json:"code"`
	Name           string    `json:"name"`
	Address        string    `json:"address"`
	AvailableUnits int       `json:"available_units"`
}

type VehicleOption struct {
	ID                  uuid.UUID `json:"id"`
	PoolID              uuid.UUID `json:"pool_id"`
	PlateNumber         string    `json:"plate_number"`
	BrandModel          string    `json:"brand_model"`
	Category            string    `json:"category"`
	Transmission        string    `json:"transmission"`
	SeatCapacity        int       `json:"seat_capacity"`
	OwnershipType       string    `json:"ownership_type"`
	CurrentOdometerKM   int       `json:"current_odometer_km"`
	AllowPersonalTrip   bool      `json:"allow_personal_trip"`
	AllowExternalDriver bool      `json:"allow_external_driver"`
	Status              string    `json:"status"`
}

type PublicBootstrapResponse struct {
	TenantID   uuid.UUID       `json:"tenant_id"`
	TenantCode string          `json:"tenant_code"`
	TenantName string          `json:"tenant_name"`
	Policy     SOPPolicy       `json:"policy"`
	Pools      []PoolSummary   `json:"pools"`
	Vehicles   []VehicleOption `json:"vehicles"`
}

type EmployeeLookupRequest struct {
	Identifier string `json:"identifier"`
}

type ComplianceSummary struct {
	UserID                  uuid.UUID          `json:"user_id"`
	WindowDays              int                `json:"window_days"`
	TotalGPSViolations      int                `json:"total_gps_violations"`
	OpenViolations          int                `json:"open_violations"`
	BlankSpotExcusedCount   int                `json:"blank_spot_excused_count"`
	KeyOverdueCount         int                `json:"key_overdue_count"`
	RequiresTwoStepEscalate bool               `json:"requires_two_step_escalate"`
	RecentIncidents         []ComplianceLogRow `json:"recent_incidents"`
}

type ComplianceLogRow struct {
	ID              uuid.UUID  `json:"id"`
	BookingID       *uuid.UUID `json:"booking_id,omitempty"`
	ViolationType   string     `json:"violation_type"`
	Severity        string     `json:"severity"`
	SilenceMinutes  int        `json:"silence_minutes"`
	DetectedAt      time.Time  `json:"detected_at"`
	UserExplanation string     `json:"user_explanation,omitempty"`
	AuditStatus     string     `json:"audit_status"`
	ReviewNotes     string     `json:"review_notes,omitempty"`
}

type EmployeeLookupResponse struct {
	ID            uuid.UUID         `json:"id"`
	EmployeeID    string            `json:"employee_id"`
	FullName      string            `json:"full_name"`
	Department    string            `json:"department"`
	JobTitle      string            `json:"job_title"`
	EmailMasked   string            `json:"email_masked"`
	PhoneMasked   string            `json:"phone_masked"`
	HasValidSIM   bool              `json:"has_valid_sim"`
	SIMExpiryDate string            `json:"sim_expiry_date,omitempty"`
	HasSupervisor bool              `json:"has_supervisor"`
	Compliance    ComplianceSummary `json:"compliance"`
}

type PublicBookingSubmitRequest struct {
	Identifier             string `json:"identifier"`
	PickupPoolID           string `json:"pickup_pool_id"`
	VehicleID              string `json:"vehicle_id,omitempty"`
	TripPurpose            string `json:"trip_purpose"`
	DriverMode             string `json:"driver_mode"`
	IsOutOfTown            bool   `json:"is_out_of_town"`
	Destination            string `json:"destination"`
	PassengerCount         int    `json:"passenger_count"`
	StartTime              string `json:"start_time"`
	EndTime                string `json:"end_time"`
	Notes                  string `json:"notes,omitempty"`
	ExternalDriverName     string `json:"external_driver_name,omitempty"`
	ExternalDriverRelation string `json:"external_driver_relation,omitempty"`
	ExternalDriverPhone    string `json:"external_driver_phone,omitempty"`
	ExternalDriverLicense  string `json:"external_driver_license,omitempty"`
	WaiverAccepted         bool   `json:"waiver_accepted,omitempty"`
}

type PublicBookingSubmitResponse struct {
	BookingID           uuid.UUID `json:"booking_id"`
	BookingCode         string    `json:"booking_code"`
	Status              string    `json:"status"`
	SOPStage            string    `json:"sop_stage"`
	ApprovalTrack       string    `json:"approval_track"`
	ApprovalTrackReason string    `json:"approval_track_reason"`
	RequiresGPSTracking bool      `json:"requires_gps_tracking"`
	PlateNumber         string    `json:"plate_number"`
	VehicleName         string    `json:"vehicle_name"`
	TrackingURL         string    `json:"tracking_url"`
	MagicToken          string    `json:"magic_token"`
}

type SOPWorkflowDetail struct {
	BookingID                uuid.UUID       `json:"booking_id"`
	BookingCode              string          `json:"booking_code"`
	BookingStatus            string          `json:"booking_status"`
	SOPStage                 string          `json:"sop_stage"`
	ApprovalTrack            string          `json:"approval_track"`
	IsOutOfTown              bool            `json:"is_out_of_town"`
	RequiresGPSTracking      bool            `json:"requires_gps_tracking"`
	TripPurpose              string          `json:"trip_purpose"`
	DriverMode               string          `json:"driver_mode"`
	Destination              string          `json:"destination"`
	StartTime                time.Time       `json:"start_time"`
	EndTime                  time.Time       `json:"end_time"`
	RequesterName            string          `json:"requester_name"`
	RequesterDepartment      string          `json:"requester_department"`
	RequesterPhone           string          `json:"requester_phone,omitempty"`
	PassengerCount           int             `json:"passenger_count"`
	PickupPoolName           string          `json:"pickup_pool_name,omitempty"`
	ReturnPoolName           string          `json:"return_pool_name,omitempty"`
	Notes                    string          `json:"notes,omitempty"`
	OverrideReason           string          `json:"override_reason,omitempty"`
	InternalDriverName       string          `json:"internal_driver_name,omitempty"`
	VehicleID                uuid.UUID       `json:"vehicle_id"`
	PlateNumber              string          `json:"plate_number"`
	VehicleName              string          `json:"vehicle_name"`
	VehicleQRCode            string          `json:"vehicle_qr_code"`
	VehicleCategory          string          `json:"vehicle_category"`
	LastOdometerKM           int             `json:"last_odometer_km"`
	KeyCustodyLocation       string          `json:"key_custody_location"`
	KeyReturnTimeoutMinutes  int             `json:"key_return_timeout_minutes"`
	GatePassQR               string          `json:"gate_pass_qr,omitempty"`
	QRImageDataURL           string          `json:"qr_image_data_url,omitempty"`
	PreCheckoutCompletedAt   *time.Time      `json:"pre_checkout_completed_at,omitempty"`
	PreCheckoutOdometerKM    *int            `json:"pre_checkout_odometer_km,omitempty"`
	PreCheckoutFuelPct       *int            `json:"pre_checkout_fuel_pct,omitempty"`
	PreCheckoutEtollBalance  *float64        `json:"pre_checkout_etoll_balance,omitempty"`
	GateCheckoutAt           *time.Time      `json:"gate_checkout_at,omitempty"`
	KeysHandedOutAt          *time.Time      `json:"keys_handed_out_at,omitempty"`
	GateReturnedAt           *time.Time      `json:"gate_returned_at,omitempty"`
	PostCheckinCompletedAt   *time.Time      `json:"post_checkin_completed_at,omitempty"`
	PostCheckinOdometerKM    *int            `json:"post_checkin_odometer_km,omitempty"`
	PostCheckinFuelPct       *int            `json:"post_checkin_fuel_pct,omitempty"`
	PostCheckinEtollBalance  *float64        `json:"post_checkin_etoll_balance,omitempty"`
	KeysReturnedAt           *time.Time      `json:"keys_returned_at,omitempty"`
	LastTelemetryAt          *time.Time      `json:"last_telemetry_at,omitempty"`
	GPSOfflineIncidentsCount int             `json:"gps_offline_incidents_count"`
	IsEmergency              bool            `json:"is_emergency"`
	DriverAckStatus          string          `json:"driver_ack_status"`
	DriverAckAt              *time.Time      `json:"driver_ack_at,omitempty"`
	DriverAppealCategory     string          `json:"driver_appeal_category,omitempty"`
	DriverAppealReason       string          `json:"driver_appeal_reason,omitempty"`
	CanDoPreCheckoutViaWeb   bool            `json:"can_do_pre_checkout_via_web"`
	CanDoPostCheckinViaWeb   bool            `json:"can_do_post_checkin_via_web"`
	PreCheckoutGraceMinutes  int             `json:"pre_checkout_grace_minutes"`
	PreCheckoutEarliestAt    time.Time       `json:"pre_checkout_earliest_at"`
	CanStartPreCheckout      bool            `json:"can_start_pre_checkout"`
	PreCheckoutLockedReason  string          `json:"pre_checkout_locked_reason,omitempty"`
	CanStartPostCheckin      bool            `json:"can_start_post_checkin"`
	ChecklistItems           []ChecklistItem `json:"checklist_items,omitempty"`
	DriverClearanceStatus    string          `json:"driver_clearance_status,omitempty"`
	PreflightDurationSec     *int            `json:"preflight_duration_sec,omitempty"`
	PreflightDeclaration     bool            `json:"preflight_declaration"`
	PencilWhippingSuspected  bool            `json:"pencil_whipping_suspected"`
	MELOutcome               *MELOutcome     `json:"mel_outcome,omitempty"`
}

// DamagePin represents a 2D car damage silhouette pin captured during Pre-Flight or Post-Flight.
type DamagePin struct {
	ID         string  `json:"id"`
	View       string  `json:"view"` // TOP | FRONT | BACK | LEFT | RIGHT
	X          float64 `json:"x"`
	Y          float64 `json:"y"`
	Note       string  `json:"note"`
	PhotoURL   string  `json:"photo_url,omitempty"`
	IsExisting bool    `json:"is_existing,omitempty"`
	CreatedAt  string  `json:"created_at,omitempty"`
}

// ImpactedBookingSummary lists upcoming bookings on a vehicle locked by NO_GO MEL.
type ImpactedBookingSummary struct {
	ID            uuid.UUID `json:"id"`
	BookingCode   string    `json:"booking_code"`
	Status        string    `json:"status"`
	RequesterName string    `json:"requester_name"`
	Destination   string    `json:"destination"`
	StartTime     time.Time `json:"start_time"`
	EndTime       time.Time `json:"end_time"`
}

// VehicleWarrantyInfo summarizes an active warranty record from flt_warranties.
type VehicleWarrantyInfo struct {
	ID                uuid.UUID `json:"id"`
	CoverageType      string    `json:"coverage_type"`
	ComponentCategory string    `json:"component_category"`
	PolicyNumber      string    `json:"policy_number,omitempty"`
	ProviderName      string    `json:"provider_name"`
	ValidFromDate     string    `json:"valid_from_date"`
	ValidUntilDate    string    `json:"valid_until_date"`
	ValidUntilKM      *int      `json:"valid_until_km,omitempty"`
}

// MELOutcome summarizes automated actions triggered by Post-Flight MEL clearance.
type MELOutcome struct {
	ClearanceStatus    string                   `json:"clearance_status"`
	CreatedIssueID     *uuid.UUID               `json:"created_issue_id,omitempty"`
	CreatedIssueNumber string                   `json:"created_issue_number,omitempty"`
	VehicleLocked      bool                     `json:"vehicle_locked"`
	ImpactedBookings   []ImpactedBookingSummary `json:"impacted_bookings"`
	ActiveWarranties   []VehicleWarrantyInfo    `json:"active_warranties"`
}

type ChecklistItem struct {
	Code       string `json:"code"`
	Label      string `json:"label"`
	IsRequired bool   `json:"is_required"`
}

type PreCheckoutRequest struct {
	BookingCode              string          `json:"booking_code,omitempty"`
	Identifier               string          `json:"identifier,omitempty"`
	OdometerKM               int             `json:"odometer_km"`
	FuelLevelPct             int             `json:"fuel_level_pct"`
	EtollBalance             float64         `json:"etoll_balance"`
	Checklist                map[string]bool `json:"checklist"`
	DocumentChecklist        map[string]bool `json:"document_checklist,omitempty"`
	Notes                    string          `json:"notes,omitempty"`
	ReadyConfirmed           *bool           `json:"ready_confirmed,omitempty"`
	PreflightDurationSec     *int            `json:"preflight_duration_sec,omitempty"`
	PreflightDeclaration     *bool           `json:"preflight_declaration,omitempty"`
	AcknowledgedOpenIssueIDs []string        `json:"acknowledged_open_issue_ids,omitempty"`
	PreflightDamagePins      []DamagePin     `json:"preflight_damage_pins,omitempty"`
	PhotoURLs                []string        `json:"photo_urls"`
	Channel                  string          `json:"channel,omitempty"`
}

type GateConfirmCheckoutRequest struct {
	QRToken        string `json:"qr_token"`
	KeysHandedOver bool   `json:"keys_handed_over"`
	Notes          string `json:"notes,omitempty"`
}

type GateScanReturnRequest struct {
	VehicleQRCode string `json:"vehicle_qr_code"`
	Notes         string `json:"notes,omitempty"`
}

type PostCheckinRequest struct {
	BookingCode            string      `json:"booking_code,omitempty"`
	Identifier             string      `json:"identifier,omitempty"`
	OdometerKM             int         `json:"odometer_km"`
	FuelLevelPct           int         `json:"fuel_level_pct"`
	EtollBalance           float64     `json:"etoll_balance"`
	PhotoURLs              []string    `json:"photo_urls"`
	Notes                  string      `json:"notes,omitempty"`
	DriverClearanceStatus  string      `json:"driver_clearance_status,omitempty"` // GO | GO_WITH_DEFECT | NO_GO
	PostflightDamagePins   []DamagePin `json:"postflight_damage_pins,omitempty"`
	OdometerOverrideReason string      `json:"odometer_override_reason,omitempty"`
}

type ConfirmKeyReturnRequest struct {
	KeysReceived  bool   `json:"keys_received"`
	STNKReceived  bool   `json:"stnk_received"`
	EtollReceived bool   `json:"etoll_received"`
	Notes         string `json:"notes,omitempty"`
}

type TelemetryPoint struct {
	Latitude       float64   `json:"latitude"`
	Longitude      float64   `json:"longitude"`
	SpeedKMH       float64   `json:"speed_kmh"`
	Heading        float64   `json:"heading"`
	BatteryLevel   *int      `json:"battery_level,omitempty"`
	IsCharging     *bool     `json:"is_charging,omitempty"`
	IsMockLocation *bool     `json:"is_mock_location,omitempty"`
	RecordedAt     time.Time `json:"recorded_at"`
}

type TelemetryHeartbeatRequest struct {
	BookingID          string           `json:"booking_id"`
	DriverAssignmentID string           `json:"driver_assignment_id,omitempty"`
	EventType          string           `json:"event_type"` // PING | BACKFILL | GPS_DISABLED | PERMISSION_REVOKED
	Latitude           float64          `json:"latitude,omitempty"`
	Longitude          float64          `json:"longitude,omitempty"`
	SpeedKMH           float64          `json:"speed_kmh,omitempty"`
	Heading            float64          `json:"heading,omitempty"`
	BatteryLevel       *int             `json:"battery_level,omitempty"`
	IsCharging         *bool            `json:"is_charging,omitempty"`
	IsMockLocation     *bool            `json:"is_mock_location,omitempty"`
	Points             []TelemetryPoint `json:"points,omitempty"`
}

type ClarifyComplianceRequest struct {
	Explanation string `json:"explanation"`
}

type ReviewComplianceRequest struct {
	AuditStatus string `json:"audit_status"` // VALID_VIOLATION | EXCUSED
	ReviewNotes string `json:"review_notes"`
}

type CreateMagicLinkRequest struct {
	Purpose        string `json:"purpose"`
	BookingID      string `json:"booking_id,omitempty"`
	UserID         string `json:"user_id,omitempty"`
	ExpiresMinutes int    `json:"expires_minutes,omitempty"`
}
