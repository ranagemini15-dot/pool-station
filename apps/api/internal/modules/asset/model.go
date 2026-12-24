package asset

import (
	"time"

	"github.com/google/uuid"
)

// Asset represents a row in ast_assets (Operational EAM Register mirrored with ERP ass_mstr).
type Asset struct {
	ID                uuid.UUID  `json:"id"`
	TenantID          uuid.UUID  `json:"tenant_id"`
	AssetCode         string     `json:"asset_code"`
	QRCode            string     `json:"qr_code"`
	Name              string     `json:"name"`
	AssetClass        string     `json:"asset_class"`
	OperationalStatus string     `json:"operational_status"`
	ConditionStatus   string     `json:"condition_status"`
	PoolID            *uuid.UUID `json:"pool_id,omitempty"`
	LocationNote      *string    `json:"location_note,omitempty"`
	CustodianUserID   *uuid.UUID `json:"custodian_user_id,omitempty"`
	VehicleID         *uuid.UUID `json:"vehicle_id,omitempty"`
	EquipmentID       *uuid.UUID `json:"equipment_id,omitempty"`

	// Dual-Key & Referensi ERP (ass_mstr)
	ERPAssOID       *uuid.UUID `json:"erp_ass_oid,omitempty"`
	ERPAssID        *int64     `json:"erp_ass_id,omitempty"`
	ERPDomID        *int16     `json:"erp_dom_id,omitempty"`
	ERPEnID         *int32     `json:"erp_en_id,omitempty"`
	ERPPtID         *int64     `json:"erp_pt_id,omitempty"`
	ERPPtnrID       *int32     `json:"erp_ptnr_id,omitempty"`
	ERPItsID        *int32     `json:"erp_its_id,omitempty"`
	ERPLocID        *int32     `json:"erp_loc_id,omitempty"`
	ERPStPurcID     *int32     `json:"erp_st_purc_id,omitempty"`
	ERPLicTypeID    *int32     `json:"erp_lic_type_id,omitempty"`
	ERPEmpDeptID    *int32     `json:"erp_emp_dept_id,omitempty"`
	ERPEmpRgID      *int32     `json:"erp_emp_rg_id,omitempty"`
	ERPCostCenterID *int32     `json:"erp_cost_center_id,omitempty"`

	// Jejak CapEx PR -> PO -> Receipt -> AP
	ERPRefReqdOID *uuid.UUID `json:"erp_ref_reqd_oid,omitempty"`
	ERPRefPodOID  *uuid.UUID `json:"erp_ref_pod_oid,omitempty"`
	ERPRefRcvdOID *uuid.UUID `json:"erp_ref_rcvd_oid,omitempty"`
	ERPRefApOID   *uuid.UUID `json:"erp_ref_ap_oid,omitempty"`

	// Snapshot Finansial dari assbk_mstr
	ERPAssbkOID         *uuid.UUID `json:"erp_assbk_oid,omitempty"`
	ERPFabkID           *int64     `json:"erp_fabk_id,omitempty"`
	ERPFamtID           *int64     `json:"erp_famt_id,omitempty"`
	AcquisitionCost     float64    `json:"acquisition_cost"`
	BookValue           float64    `json:"book_value"`
	MonthlyDepreciation float64    `json:"monthly_depreciation"`

	// Subtype Mesin dari mch_mstr
	ERPMchOID      *uuid.UUID     `json:"erp_mch_oid,omitempty"`
	ERPMchMetaJSON map[string]any `json:"erp_mch_meta_json"`

	// Metadata Sync & Opname
	ERPSyncedAt  *time.Time `json:"erp_synced_at,omitempty"`
	LastOpnameAt *time.Time `json:"last_opname_at,omitempty"`
	Notes        *string    `json:"notes,omitempty"`
	IsActive     bool       `json:"is_active"`
	CreatedAt    time.Time  `json:"created_at"`
	UpdatedAt    time.Time  `json:"updated_at"`
}

// AssetFilter holds query filters for listing ast_assets.
type AssetFilter struct {
	Search            string
	AssetClass        string
	OperationalStatus string
	ConditionStatus   string
	PoolID            *uuid.UUID
	CustodianUserID   *uuid.UUID
	ERPLinkedOnly     *bool
	IsActive          *bool
	Page              int
	Limit             int
}

// CreateAssetRequest is the payload for POST /api/v1/assets.
type CreateAssetRequest struct {
	AssetCode           string         `json:"asset_code"`
	QRCode              string         `json:"qr_code,omitempty"`
	Name                string         `json:"name"`
	AssetClass          string         `json:"asset_class"`
	OperationalStatus   string         `json:"operational_status,omitempty"`
	ConditionStatus     string         `json:"condition_status,omitempty"`
	PoolID              *uuid.UUID     `json:"pool_id,omitempty"`
	LocationNote        *string        `json:"location_note,omitempty"`
	CustodianUserID     *uuid.UUID     `json:"custodian_user_id,omitempty"`
	VehicleID           *uuid.UUID     `json:"vehicle_id,omitempty"`
	EquipmentID         *uuid.UUID     `json:"equipment_id,omitempty"`
	ERPAssOID           *uuid.UUID     `json:"erp_ass_oid,omitempty"`
	ERPAssID            *int64         `json:"erp_ass_id,omitempty"`
	ERPDomID            *int16         `json:"erp_dom_id,omitempty"`
	ERPEnID             *int32         `json:"erp_en_id,omitempty"`
	ERPPtID             *int64         `json:"erp_pt_id,omitempty"`
	ERPPtnrID           *int32         `json:"erp_ptnr_id,omitempty"`
	ERPItsID            *int32         `json:"erp_its_id,omitempty"`
	ERPLocID            *int32         `json:"erp_loc_id,omitempty"`
	ERPStPurcID         *int32         `json:"erp_st_purc_id,omitempty"`
	ERPLicTypeID        *int32         `json:"erp_lic_type_id,omitempty"`
	ERPEmpDeptID        *int32         `json:"erp_emp_dept_id,omitempty"`
	ERPEmpRgID          *int32         `json:"erp_emp_rg_id,omitempty"`
	ERPCostCenterID     *int32         `json:"erp_cost_center_id,omitempty"`
	ERPRefReqdOID       *uuid.UUID     `json:"erp_ref_reqd_oid,omitempty"`
	ERPRefPodOID        *uuid.UUID     `json:"erp_ref_pod_oid,omitempty"`
	ERPRefRcvdOID       *uuid.UUID     `json:"erp_ref_rcvd_oid,omitempty"`
	ERPRefApOID         *uuid.UUID     `json:"erp_ref_ap_oid,omitempty"`
	ERPAssbkOID         *uuid.UUID     `json:"erp_assbk_oid,omitempty"`
	ERPFabkID           *int64         `json:"erp_fabk_id,omitempty"`
	ERPFamtID           *int64         `json:"erp_famt_id,omitempty"`
	AcquisitionCost     float64        `json:"acquisition_cost"`
	BookValue           float64        `json:"book_value"`
	MonthlyDepreciation float64        `json:"monthly_depreciation"`
	ERPMchOID           *uuid.UUID     `json:"erp_mch_oid,omitempty"`
	ERPMchMetaJSON      map[string]any `json:"erp_mch_meta_json,omitempty"`
	Notes               *string        `json:"notes,omitempty"`
}

// UpdateAssetRequest is the payload for PATCH /api/v1/assets/{id}.
type UpdateAssetRequest struct {
	Name                *string        `json:"name,omitempty"`
	AssetClass          *string        `json:"asset_class,omitempty"`
	OperationalStatus   *string        `json:"operational_status,omitempty"`
	ConditionStatus     *string        `json:"condition_status,omitempty"`
	PoolID              *uuid.UUID     `json:"pool_id,omitempty"`
	LocationNote        *string        `json:"location_note,omitempty"`
	CustodianUserID     *uuid.UUID     `json:"custodian_user_id,omitempty"`
	VehicleID           *uuid.UUID     `json:"vehicle_id,omitempty"`
	EquipmentID         *uuid.UUID     `json:"equipment_id,omitempty"`
	ERPLocID            *int32         `json:"erp_loc_id,omitempty"`
	ERPEmpDeptID        *int32         `json:"erp_emp_dept_id,omitempty"`
	ERPEmpRgID          *int32         `json:"erp_emp_rg_id,omitempty"`
	ERPCostCenterID     *int32         `json:"erp_cost_center_id,omitempty"`
	AcquisitionCost     *float64       `json:"acquisition_cost,omitempty"`
	BookValue           *float64       `json:"book_value,omitempty"`
	MonthlyDepreciation *float64       `json:"monthly_depreciation,omitempty"`
	ERPMchMetaJSON      map[string]any `json:"erp_mch_meta_json,omitempty"`
	Notes               *string        `json:"notes,omitempty"`
	IsActive            *bool          `json:"is_active,omitempty"`
}

// SyncERPAssetsRequest carries batch items pulled/pushed from ERP ass_mstr + assbk_mstr + mch_mstr.
type SyncERPAssetsRequest struct {
	Items []CreateAssetRequest `json:"items"`
}

// SyncERPAssetsResult summarizes an inbound ERP sync batch.
type SyncERPAssetsResult struct {
	Processed int      `json:"processed"`
	Created   int      `json:"created"`
	Updated   int      `json:"updated"`
	AssetIDs  []string `json:"asset_ids"`
}

// AssetERPActionRequest queues an ERP Business Object command (ASSET_TRANSFER, ASSET_RETURN, ASSET_RETIRE, PR_CREATE).
type AssetERPActionRequest struct {
	EventType       string         `json:"event_type"`
	TargetPoolID    *uuid.UUID     `json:"target_pool_id,omitempty"`
	TargetCustodian *uuid.UUID     `json:"target_custodian_user_id,omitempty"`
	ERPEmpIDFrom    *int64         `json:"erp_emp_id_from,omitempty"`
	ERPEmpIDTo      *int64         `json:"erp_emp_id_to,omitempty"`
	ERPDeptIDTo     *int32         `json:"erp_dept_id_to,omitempty"`
	ERPRgIDTo       *int32         `json:"erp_rg_id_to,omitempty"`
	ReturnType      *int32         `json:"asrtrd_type,omitempty"`
	ReturnReasonID  *int32         `json:"asrtrd_reason,omitempty"`
	Reason          string         `json:"reason"`
	ExtraPayload    map[string]any `json:"extra_payload,omitempty"`
}

// OpnameSession represents a row in ast_opname_sessions.
type OpnameSession struct {
	ID           uuid.UUID  `json:"id"`
	TenantID     uuid.UUID  `json:"tenant_id"`
	SessionCode  string     `json:"session_code"`
	Title        string     `json:"title"`
	PoolID       *uuid.UUID `json:"pool_id,omitempty"`
	ERPLocID     *int32     `json:"erp_loc_id,omitempty"`
	ERPEmpDeptID *int32     `json:"erp_emp_dept_id,omitempty"`
	Status       string     `json:"status"`
	StartedAt    time.Time  `json:"started_at"`
	CompletedAt  *time.Time `json:"completed_at,omitempty"`
	CreatedBy    uuid.UUID  `json:"created_by"`
	Notes        *string    `json:"notes,omitempty"`
	CreatedAt    time.Time  `json:"created_at"`
	UpdatedAt    time.Time  `json:"updated_at"`
}

// CreateOpnameSessionRequest is the payload for POST /api/v1/assets/opname/sessions.
type CreateOpnameSessionRequest struct {
	SessionCode  string     `json:"session_code,omitempty"`
	Title        string     `json:"title"`
	PoolID       *uuid.UUID `json:"pool_id,omitempty"`
	ERPLocID     *int32     `json:"erp_loc_id,omitempty"`
	ERPEmpDeptID *int32     `json:"erp_emp_dept_id,omitempty"`
	Notes        *string    `json:"notes,omitempty"`
}

// UpdateOpnameSessionStatusRequest is the payload for PATCH /api/v1/assets/opname/sessions/{id}/status.
type UpdateOpnameSessionStatusRequest struct {
	Status string  `json:"status"`
	Notes  *string `json:"notes,omitempty"`
}

// OpnameScan represents a row in ast_opname_scans.
type OpnameScan struct {
	ID                    uuid.UUID  `json:"id"`
	TenantID              uuid.UUID  `json:"tenant_id"`
	SessionID             uuid.UUID  `json:"session_id"`
	AssetID               uuid.UUID  `json:"asset_id"`
	AssetCode             string     `json:"asset_code,omitempty"`
	AssetName             string     `json:"asset_name,omitempty"`
	AssetClass            string     `json:"asset_class,omitempty"`
	ScannedBy             uuid.UUID  `json:"scanned_by"`
	ScannedAt             time.Time  `json:"scanned_at"`
	FoundStatus           string     `json:"found_status"`
	ConditionStatus       string     `json:"condition_status"`
	ActualPoolID          *uuid.UUID `json:"actual_pool_id,omitempty"`
	ActualCustodianUserID *uuid.UUID `json:"actual_custodian_user_id,omitempty"`
	GPSLat                *float64   `json:"gps_lat,omitempty"`
	GPSLon                *float64   `json:"gps_lon,omitempty"`
	PhotoURLs             []string   `json:"photo_urls"`
	RecommendedERPAction  string     `json:"recommended_erp_action"`
	Notes                 *string    `json:"notes,omitempty"`
	CreatedAt             time.Time  `json:"created_at"`
}

// RecordOpnameScanRequest is the payload for POST /api/v1/assets/opname/sessions/{id}/scans.
type RecordOpnameScanRequest struct {
	AssetID               *uuid.UUID `json:"asset_id,omitempty"`
	QRCode                string     `json:"qr_code,omitempty"`
	FoundStatus           string     `json:"found_status"`
	ConditionStatus       string     `json:"condition_status"`
	ActualPoolID          *uuid.UUID `json:"actual_pool_id,omitempty"`
	ActualCustodianUserID *uuid.UUID `json:"actual_custodian_user_id,omitempty"`
	GPSLat                *float64   `json:"gps_lat,omitempty"`
	GPSLon                *float64   `json:"gps_lon,omitempty"`
	PhotoURLs             []string   `json:"photo_urls,omitempty"`
	RecommendedERPAction  string     `json:"recommended_erp_action,omitempty"`
	AutoQueueERPOutbox    bool       `json:"auto_queue_erp_outbox,omitempty"`
	Notes                 *string    `json:"notes,omitempty"`
}

// OpnameSessionDetail bundles a session, its scans, and exception counters.
type OpnameSessionDetail struct {
	Session        *OpnameSession `json:"session"`
	Scans          []OpnameScan   `json:"scans"`
	TotalScanned   int            `json:"total_scanned"`
	MatchedCount   int            `json:"matched_count"`
	ExceptionCount int            `json:"exception_count"`
}

// ERPOutboxItem represents a row in sys_erp_outbox.
type ERPOutboxItem struct {
	ID               uuid.UUID      `json:"id"`
	TenantID         uuid.UUID      `json:"tenant_id"`
	IdempotencyKey   string         `json:"idempotency_key"`
	EventType        string         `json:"event_type"`
	SourceEntityType string         `json:"source_entity_type"`
	SourceEntityID   uuid.UUID      `json:"source_entity_id"`
	ERPAssOID        *uuid.UUID     `json:"erp_ass_oid,omitempty"`
	ERPAssID         *int64         `json:"erp_ass_id,omitempty"`
	PayloadJSON      map[string]any `json:"payload_json"`
	Status           string         `json:"status"`
	AttemptCount     int            `json:"attempt_count"`
	NextRetryAt      time.Time      `json:"next_retry_at"`
	ERPResponseJSON  map[string]any `json:"erp_response_json,omitempty"`
	ERPExternalRef   *string        `json:"erp_external_ref,omitempty"`
	LastError        *string        `json:"last_error,omitempty"`
	CreatedBy        *uuid.UUID     `json:"created_by,omitempty"`
	CreatedAt        time.Time      `json:"created_at"`
	UpdatedAt        time.Time      `json:"updated_at"`
}

// EnqueueERPOutboxRequest is the payload for POST /api/v1/erp/outbox.
type EnqueueERPOutboxRequest struct {
	IdempotencyKey   string         `json:"idempotency_key,omitempty"`
	EventType        string         `json:"event_type"`
	SourceEntityType string         `json:"source_entity_type"`
	SourceEntityID   uuid.UUID      `json:"source_entity_id"`
	ERPAssOID        *uuid.UUID     `json:"erp_ass_oid,omitempty"`
	ERPAssID         *int64         `json:"erp_ass_id,omitempty"`
	PayloadJSON      map[string]any `json:"payload_json"`
}

// ERPOutboxFilter holds query filters for GET /api/v1/erp/outbox.
type ERPOutboxFilter struct {
	Status    string
	EventType string
	Page      int
	Limit     int
}

// ERPConnectorConfig stores minimal decrypted/plain settings resolved from sys_integration_connectors.
type ERPConnectorConfig struct {
	ConnectorID uuid.UUID
	BaseURL     string
	AuthType    string
	ConfigJSON  map[string]any
	SecretsEnc  *string
}
