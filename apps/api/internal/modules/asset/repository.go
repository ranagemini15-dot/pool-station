package asset

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

// Repository handles PostgreSQL RLS-safe operations for ast_assets,
// ast_opname_sessions, ast_opname_scans, and sys_erp_outbox.
type Repository struct{}

// NewRepository creates a new asset Repository.
func NewRepository() *Repository {
	return &Repository{}
}

// ============================================================================
// ast_assets
// ============================================================================

const assetSelectCols = `
id, tenant_id, asset_code, qr_code, name, asset_class, operational_status, condition_status,
pool_id, location_note, custodian_user_id, vehicle_id, equipment_id,
erp_ass_oid, erp_ass_id, erp_dom_id, erp_en_id, erp_pt_id, erp_ptnr_id, erp_its_id,
erp_loc_id, erp_st_purc_id, erp_lic_type_id, erp_emp_dept_id, erp_emp_rg_id, erp_cost_center_id,
erp_ref_reqd_oid, erp_ref_pod_oid, erp_ref_rcvd_oid, erp_ref_ap_oid,
erp_assbk_oid, erp_fabk_id, erp_famt_id, acquisition_cost, book_value, monthly_depreciation,
erp_mch_oid, erp_mch_meta_json,
erp_synced_at, last_opname_at, notes, is_active, created_at, updated_at
`

func scanAsset(row pgx.Row) (*Asset, error) {
	var (
		a          Asset
		rawMchMeta []byte
	)
	if err := row.Scan(
		&a.ID, &a.TenantID, &a.AssetCode, &a.QRCode, &a.Name, &a.AssetClass, &a.OperationalStatus, &a.ConditionStatus,
		&a.PoolID, &a.LocationNote, &a.CustodianUserID, &a.VehicleID, &a.EquipmentID,
		&a.ERPAssOID, &a.ERPAssID, &a.ERPDomID, &a.ERPEnID, &a.ERPPtID, &a.ERPPtnrID, &a.ERPItsID,
		&a.ERPLocID, &a.ERPStPurcID, &a.ERPLicTypeID, &a.ERPEmpDeptID, &a.ERPEmpRgID, &a.ERPCostCenterID,
		&a.ERPRefReqdOID, &a.ERPRefPodOID, &a.ERPRefRcvdOID, &a.ERPRefApOID,
		&a.ERPAssbkOID, &a.ERPFabkID, &a.ERPFamtID, &a.AcquisitionCost, &a.BookValue, &a.MonthlyDepreciation,
		&a.ERPMchOID, &rawMchMeta,
		&a.ERPSyncedAt, &a.LastOpnameAt, &a.Notes, &a.IsActive, &a.CreatedAt, &a.UpdatedAt,
	); err != nil {
		return nil, err
	}
	a.ERPMchMetaJSON = map[string]any{}
	if len(rawMchMeta) > 0 {
		_ = json.Unmarshal(rawMchMeta, &a.ERPMchMetaJSON)
	}
	return &a, nil
}

func (r *Repository) ListAssets(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, f AssetFilter) ([]Asset, int, error) {
	conds := []string{"tenant_id = $1"}
	args := []any{tenantID}
	idx := 2

	if s := strings.TrimSpace(f.Search); s != "" {
		conds = append(conds, fmt.Sprintf("(asset_code ILIKE $%d OR qr_code ILIKE $%d OR name ILIKE $%d)", idx, idx, idx))
		args = append(args, "%"+s+"%")
		idx++
	}
	if f.AssetClass != "" {
		conds = append(conds, fmt.Sprintf("asset_class = $%d", idx))
		args = append(args, f.AssetClass)
		idx++
	}
	if f.OperationalStatus != "" {
		conds = append(conds, fmt.Sprintf("operational_status = $%d", idx))
		args = append(args, f.OperationalStatus)
		idx++
	}
	if f.ConditionStatus != "" {
		conds = append(conds, fmt.Sprintf("condition_status = $%d", idx))
		args = append(args, f.ConditionStatus)
		idx++
	}
	if f.PoolID != nil {
		conds = append(conds, fmt.Sprintf("pool_id = $%d", idx))
		args = append(args, *f.PoolID)
		idx++
	}
	if f.CustodianUserID != nil {
		conds = append(conds, fmt.Sprintf("custodian_user_id = $%d", idx))
		args = append(args, *f.CustodianUserID)
		idx++
	}
	if f.ERPLinkedOnly != nil {
		if *f.ERPLinkedOnly {
			conds = append(conds, "(erp_ass_oid IS NOT NULL OR erp_ass_id IS NOT NULL)")
		} else {
			conds = append(conds, "(erp_ass_oid IS NULL AND erp_ass_id IS NULL)")
		}
	}
	if f.IsActive != nil {
		conds = append(conds, fmt.Sprintf("is_active = $%d", idx))
		args = append(args, *f.IsActive)
		idx++
	}

	whereClause := strings.Join(conds, " AND ")
	var total int
	if err := tx.QueryRow(ctx, fmt.Sprintf(`SELECT COUNT(*) FROM ast_assets WHERE %s`, whereClause), args...).Scan(&total); err != nil {
		return nil, 0, fmt.Errorf("count assets: %w", err)
	}

	limit := f.Limit
	if limit <= 0 || limit > 200 {
		limit = 50
	}
	page := f.Page
	if page <= 0 {
		page = 1
	}
	offset := (page - 1) * limit

	args = append(args, limit, offset)
	q := fmt.Sprintf(`
SELECT %s
FROM ast_assets
WHERE %s
ORDER BY created_at DESC, asset_code ASC
LIMIT $%d OFFSET $%d
`, assetSelectCols, whereClause, idx, idx+1)

	rows, err := tx.Query(ctx, q, args...)
	if err != nil {
		return nil, 0, fmt.Errorf("list assets: %w", err)
	}
	defer rows.Close()

	out := make([]Asset, 0)
	for rows.Next() {
		a, err := scanAsset(rows)
		if err != nil {
			return nil, 0, fmt.Errorf("scan asset: %w", err)
		}
		out = append(out, *a)
	}
	return out, total, rows.Err()
}

func (r *Repository) GetAssetByID(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID, forUpdate bool) (*Asset, error) {
	lock := ""
	if forUpdate {
		lock = " FOR UPDATE"
	}
	q := fmt.Sprintf(`SELECT %s FROM ast_assets WHERE tenant_id = $1 AND id = $2%s`, assetSelectCols, lock)
	a, err := scanAsset(tx.QueryRow(ctx, q, tenantID, id))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, fmt.Errorf("get asset by id: %w", err)
	}
	return a, nil
}

func (r *Repository) GetAssetByQR(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, qrCode string) (*Asset, error) {
	q := fmt.Sprintf(`SELECT %s FROM ast_assets WHERE tenant_id = $1 AND LOWER(qr_code) = LOWER($2)`, assetSelectCols)
	a, err := scanAsset(tx.QueryRow(ctx, q, tenantID, strings.TrimSpace(qrCode)))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, fmt.Errorf("get asset by qr: %w", err)
	}
	return a, nil
}

func (r *Repository) FindAssetByERPKey(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, erpAssOID *uuid.UUID, erpAssID *int64, assetCode string) (*Asset, error) {
	q := fmt.Sprintf(`
SELECT %s
FROM ast_assets
WHERE tenant_id = $1
  AND (
      ($2::uuid IS NOT NULL AND erp_ass_oid = $2::uuid) OR
      ($3::bigint IS NOT NULL AND erp_ass_id = $3::bigint) OR
      ($4 <> '' AND UPPER(asset_code) = UPPER($4))
  )
ORDER BY created_at ASC
LIMIT 1
FOR UPDATE
`, assetSelectCols)
	a, err := scanAsset(tx.QueryRow(ctx, q, tenantID, erpAssOID, erpAssID, strings.TrimSpace(assetCode)))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, fmt.Errorf("find asset by erp key: %w", err)
	}
	return a, nil
}

func (r *Repository) CreateAsset(ctx context.Context, tx pgx.Tx, a Asset) (*Asset, error) {
	mchMeta := a.ERPMchMetaJSON
	if mchMeta == nil {
		mchMeta = map[string]any{}
	}
	mchJSON, _ := json.Marshal(mchMeta)

	q := fmt.Sprintf(`
INSERT INTO ast_assets (
tenant_id, asset_code, qr_code, name, asset_class, operational_status, condition_status,
pool_id, location_note, custodian_user_id, vehicle_id, equipment_id,
erp_ass_oid, erp_ass_id, erp_dom_id, erp_en_id, erp_pt_id, erp_ptnr_id, erp_its_id,
erp_loc_id, erp_st_purc_id, erp_lic_type_id, erp_emp_dept_id, erp_emp_rg_id, erp_cost_center_id,
erp_ref_reqd_oid, erp_ref_pod_oid, erp_ref_rcvd_oid, erp_ref_ap_oid,
erp_assbk_oid, erp_fabk_id, erp_famt_id, acquisition_cost, book_value, monthly_depreciation,
erp_mch_oid, erp_mch_meta_json, erp_synced_at, notes, is_active
) VALUES (
$1, $2, $3, $4, $5, $6, $7,
$8, $9, $10, $11, $12,
$13, $14, $15, $16, $17, $18, $19,
$20, $21, $22, $23, $24, $25,
$26, $27, $28, $29,
$30, $31, $32, $33, $34, $35,
$36, $37::jsonb, $38, $39, $40
)
RETURNING %s
`, assetSelectCols)

	return scanAsset(tx.QueryRow(
		ctx, q,
		a.TenantID, a.AssetCode, a.QRCode, a.Name, a.AssetClass, a.OperationalStatus, a.ConditionStatus,
		a.PoolID, a.LocationNote, a.CustodianUserID, a.VehicleID, a.EquipmentID,
		a.ERPAssOID, a.ERPAssID, a.ERPDomID, a.ERPEnID, a.ERPPtID, a.ERPPtnrID, a.ERPItsID,
		a.ERPLocID, a.ERPStPurcID, a.ERPLicTypeID, a.ERPEmpDeptID, a.ERPEmpRgID, a.ERPCostCenterID,
		a.ERPRefReqdOID, a.ERPRefPodOID, a.ERPRefRcvdOID, a.ERPRefApOID,
		a.ERPAssbkOID, a.ERPFabkID, a.ERPFamtID, a.AcquisitionCost, a.BookValue, a.MonthlyDepreciation,
		a.ERPMchOID, mchJSON, a.ERPSyncedAt, a.Notes, a.IsActive,
	))
}

func (r *Repository) UpdateAsset(ctx context.Context, tx pgx.Tx, a Asset) (*Asset, error) {
	mchMeta := a.ERPMchMetaJSON
	if mchMeta == nil {
		mchMeta = map[string]any{}
	}
	mchJSON, _ := json.Marshal(mchMeta)

	q := fmt.Sprintf(`
UPDATE ast_assets
SET name = $3,
    asset_class = $4,
    operational_status = $5,
    condition_status = $6,
    pool_id = $7,
    location_note = $8,
    custodian_user_id = $9,
    vehicle_id = $10,
    equipment_id = $11,
    erp_ass_oid = $12,
    erp_ass_id = $13,
    erp_dom_id = $14,
    erp_en_id = $15,
    erp_pt_id = $16,
    erp_ptnr_id = $17,
    erp_its_id = $18,
    erp_loc_id = $19,
    erp_st_purc_id = $20,
    erp_lic_type_id = $21,
    erp_emp_dept_id = $22,
    erp_emp_rg_id = $23,
    erp_cost_center_id = $24,
    erp_ref_reqd_oid = $25,
    erp_ref_pod_oid = $26,
    erp_ref_rcvd_oid = $27,
    erp_ref_ap_oid = $28,
    erp_assbk_oid = $29,
    erp_fabk_id = $30,
    erp_famt_id = $31,
    acquisition_cost = $32,
    book_value = $33,
    monthly_depreciation = $34,
    erp_mch_oid = $35,
    erp_mch_meta_json = $36::jsonb,
    erp_synced_at = $37,
    last_opname_at = $38,
    notes = $39,
    is_active = $40,
    updated_at = NOW()
WHERE tenant_id = $1 AND id = $2
RETURNING %s
`, assetSelectCols)

	return scanAsset(tx.QueryRow(
		ctx, q,
		a.TenantID, a.ID, a.Name, a.AssetClass, a.OperationalStatus, a.ConditionStatus,
		a.PoolID, a.LocationNote, a.CustodianUserID, a.VehicleID, a.EquipmentID,
		a.ERPAssOID, a.ERPAssID, a.ERPDomID, a.ERPEnID, a.ERPPtID, a.ERPPtnrID, a.ERPItsID,
		a.ERPLocID, a.ERPStPurcID, a.ERPLicTypeID, a.ERPEmpDeptID, a.ERPEmpRgID, a.ERPCostCenterID,
		a.ERPRefReqdOID, a.ERPRefPodOID, a.ERPRefRcvdOID, a.ERPRefApOID,
		a.ERPAssbkOID, a.ERPFabkID, a.ERPFamtID, a.AcquisitionCost, a.BookValue, a.MonthlyDepreciation,
		a.ERPMchOID, mchJSON, a.ERPSyncedAt, a.LastOpnameAt, a.Notes, a.IsActive,
	))
}

// HasActiveCheckedOutBooking prevents permanent ERP Asset Transfer / Retirement while a vehicle is on trip.
func (r *Repository) HasActiveCheckedOutBooking(ctx context.Context, tx pgx.Tx, tenantID, vehicleID uuid.UUID) (bool, error) {
	var exists bool
	err := tx.QueryRow(ctx, `
SELECT EXISTS (
SELECT 1
FROM bkg_bookings
WHERE tenant_id = $1
  AND vehicle_id = $2
  AND status = 'CHECKED_OUT'::public.booking_status
)
`, tenantID, vehicleID).Scan(&exists)
	return exists, err
}

// ============================================================================
// ast_opname_sessions & ast_opname_scans
// ============================================================================

const opnameSessionCols = `
id, tenant_id, session_code, title, pool_id, erp_loc_id, erp_emp_dept_id,
status, started_at, completed_at, created_by, notes, created_at, updated_at
`

func scanOpnameSession(row pgx.Row) (*OpnameSession, error) {
	var s OpnameSession
	if err := row.Scan(
		&s.ID, &s.TenantID, &s.SessionCode, &s.Title, &s.PoolID, &s.ERPLocID, &s.ERPEmpDeptID,
		&s.Status, &s.StartedAt, &s.CompletedAt, &s.CreatedBy, &s.Notes, &s.CreatedAt, &s.UpdatedAt,
	); err != nil {
		return nil, err
	}
	return &s, nil
}

func (r *Repository) ListOpnameSessions(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, status string) ([]OpnameSession, error) {
	conds := []string{"tenant_id = $1"}
	args := []any{tenantID}
	if s := strings.ToUpper(strings.TrimSpace(status)); s != "" {
		conds = append(conds, "status = $2")
		args = append(args, s)
	}
	q := fmt.Sprintf(`SELECT %s FROM ast_opname_sessions WHERE %s ORDER BY started_at DESC`, opnameSessionCols, strings.Join(conds, " AND "))
	rows, err := tx.Query(ctx, q, args...)
	if err != nil {
		return nil, fmt.Errorf("list opname sessions: %w", err)
	}
	defer rows.Close()

	out := make([]OpnameSession, 0)
	for rows.Next() {
		s, err := scanOpnameSession(rows)
		if err != nil {
			return nil, err
		}
		out = append(out, *s)
	}
	return out, rows.Err()
}

func (r *Repository) GetOpnameSessionByID(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID, forUpdate bool) (*OpnameSession, error) {
	lock := ""
	if forUpdate {
		lock = " FOR UPDATE"
	}
	q := fmt.Sprintf(`SELECT %s FROM ast_opname_sessions WHERE tenant_id = $1 AND id = $2%s`, opnameSessionCols, lock)
	s, err := scanOpnameSession(tx.QueryRow(ctx, q, tenantID, id))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, err
	}
	return s, nil
}

func (r *Repository) CreateOpnameSession(ctx context.Context, tx pgx.Tx, s OpnameSession) (*OpnameSession, error) {
	q := fmt.Sprintf(`
INSERT INTO ast_opname_sessions (
tenant_id, session_code, title, pool_id, erp_loc_id, erp_emp_dept_id,
status, created_by, notes
) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)
RETURNING %s
`, opnameSessionCols)
	return scanOpnameSession(tx.QueryRow(
		ctx, q, s.TenantID, s.SessionCode, s.Title, s.PoolID, s.ERPLocID, s.ERPEmpDeptID,
		s.Status, s.CreatedBy, s.Notes,
	))
}

func (r *Repository) UpdateOpnameSessionStatus(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID, status string, notes *string) (*OpnameSession, error) {
	q := fmt.Sprintf(`
UPDATE ast_opname_sessions
SET status = $3,
    completed_at = CASE WHEN $3 = 'COMPLETED' THEN NOW() ELSE completed_at END,
    notes = COALESCE($4, notes),
    updated_at = NOW()
WHERE tenant_id = $1 AND id = $2
RETURNING %s
`, opnameSessionCols)
	return scanOpnameSession(tx.QueryRow(ctx, q, tenantID, id, status, notes))
}

func (r *Repository) UpsertOpnameScan(ctx context.Context, tx pgx.Tx, sc OpnameScan) (*OpnameScan, error) {
	photos := sc.PhotoURLs
	if photos == nil {
		photos = []string{}
	}
	photosJSON, _ := json.Marshal(photos)

	const q = `
INSERT INTO ast_opname_scans (
tenant_id, session_id, asset_id, scanned_by, scanned_at,
found_status, condition_status, actual_pool_id, actual_custodian_user_id,
gps_lat, gps_lon, photo_urls, recommended_erp_action, notes
) VALUES (
$1, $2, $3, $4, NOW(),
$5, $6, $7, $8,
$9, $10, $11::jsonb, $12, $13
)
ON CONFLICT (tenant_id, session_id, asset_id) DO UPDATE
SET scanned_by = EXCLUDED.scanned_by,
    scanned_at = NOW(),
    found_status = EXCLUDED.found_status,
    condition_status = EXCLUDED.condition_status,
    actual_pool_id = EXCLUDED.actual_pool_id,
    actual_custodian_user_id = EXCLUDED.actual_custodian_user_id,
    gps_lat = EXCLUDED.gps_lat,
    gps_lon = EXCLUDED.gps_lon,
    photo_urls = EXCLUDED.photo_urls,
    recommended_erp_action = EXCLUDED.recommended_erp_action,
    notes = EXCLUDED.notes
RETURNING
id, tenant_id, session_id, asset_id, scanned_by, scanned_at,
found_status, condition_status, actual_pool_id, actual_custodian_user_id,
gps_lat, gps_lon, photo_urls, recommended_erp_action, notes, created_at
`
	var (
		out       OpnameScan
		rawPhotos []byte
	)
	if err := tx.QueryRow(
		ctx, q,
		sc.TenantID, sc.SessionID, sc.AssetID, sc.ScannedBy,
		sc.FoundStatus, sc.ConditionStatus, sc.ActualPoolID, sc.ActualCustodianUserID,
		sc.GPSLat, sc.GPSLon, photosJSON, sc.RecommendedERPAction, sc.Notes,
	).Scan(
		&out.ID, &out.TenantID, &out.SessionID, &out.AssetID, &out.ScannedBy, &out.ScannedAt,
		&out.FoundStatus, &out.ConditionStatus, &out.ActualPoolID, &out.ActualCustodianUserID,
		&out.GPSLat, &out.GPSLon, &rawPhotos, &out.RecommendedERPAction, &out.Notes, &out.CreatedAt,
	); err != nil {
		return nil, fmt.Errorf("upsert opname scan: %w", err)
	}
	out.PhotoURLs = []string{}
	if len(rawPhotos) > 0 {
		_ = json.Unmarshal(rawPhotos, &out.PhotoURLs)
	}
	return &out, nil
}

func (r *Repository) ListOpnameScansBySession(ctx context.Context, tx pgx.Tx, tenantID, sessionID uuid.UUID) ([]OpnameScan, error) {
	const q = `
SELECT
s.id, s.tenant_id, s.session_id, s.asset_id, a.asset_code, a.name, a.asset_class,
s.scanned_by, s.scanned_at, s.found_status, s.condition_status,
s.actual_pool_id, s.actual_custodian_user_id, s.gps_lat, s.gps_lon,
s.photo_urls, s.recommended_erp_action, s.notes, s.created_at
FROM ast_opname_scans s
JOIN ast_assets a ON a.tenant_id = s.tenant_id AND a.id = s.asset_id
WHERE s.tenant_id = $1 AND s.session_id = $2
ORDER BY s.scanned_at DESC
`
	rows, err := tx.Query(ctx, q, tenantID, sessionID)
	if err != nil {
		return nil, fmt.Errorf("list opname scans: %w", err)
	}
	defer rows.Close()

	out := make([]OpnameScan, 0)
	for rows.Next() {
		var (
			sc        OpnameScan
			rawPhotos []byte
		)
		if err := rows.Scan(
			&sc.ID, &sc.TenantID, &sc.SessionID, &sc.AssetID, &sc.AssetCode, &sc.AssetName, &sc.AssetClass,
			&sc.ScannedBy, &sc.ScannedAt, &sc.FoundStatus, &sc.ConditionStatus,
			&sc.ActualPoolID, &sc.ActualCustodianUserID, &sc.GPSLat, &sc.GPSLon,
			&rawPhotos, &sc.RecommendedERPAction, &sc.Notes, &sc.CreatedAt,
		); err != nil {
			return nil, err
		}
		sc.PhotoURLs = []string{}
		if len(rawPhotos) > 0 {
			_ = json.Unmarshal(rawPhotos, &sc.PhotoURLs)
		}
		out = append(out, sc)
	}
	return out, rows.Err()
}

// ============================================================================
// sys_erp_outbox & ERP Connector Lookup (RLS-Safe)
// ============================================================================

const outboxSelectCols = `
id, tenant_id, idempotency_key, event_type, source_entity_type, source_entity_id,
erp_ass_oid, erp_ass_id, payload_json, status, attempt_count, next_retry_at,
erp_response_json, erp_external_ref, last_error, created_by, created_at, updated_at
`

func scanOutbox(row pgx.Row) (*ERPOutboxItem, error) {
	var (
		o          ERPOutboxItem
		rawPayload []byte
		rawResp    []byte
	)
	if err := row.Scan(
		&o.ID, &o.TenantID, &o.IdempotencyKey, &o.EventType, &o.SourceEntityType, &o.SourceEntityID,
		&o.ERPAssOID, &o.ERPAssID, &rawPayload, &o.Status, &o.AttemptCount, &o.NextRetryAt,
		&rawResp, &o.ERPExternalRef, &o.LastError, &o.CreatedBy, &o.CreatedAt, &o.UpdatedAt,
	); err != nil {
		return nil, err
	}
	o.PayloadJSON = map[string]any{}
	if len(rawPayload) > 0 {
		_ = json.Unmarshal(rawPayload, &o.PayloadJSON)
	}
	if len(rawResp) > 0 {
		respMap := map[string]any{}
		if err := json.Unmarshal(rawResp, &respMap); err == nil {
			o.ERPResponseJSON = respMap
		}
	}
	return &o, nil
}

func (r *Repository) EnqueueERPOutbox(ctx context.Context, tx pgx.Tx, item ERPOutboxItem) (*ERPOutboxItem, error) {
	payload := item.PayloadJSON
	if payload == nil {
		payload = map[string]any{}
	}
	payloadBytes, _ := json.Marshal(payload)

	q := fmt.Sprintf(`
INSERT INTO sys_erp_outbox (
tenant_id, idempotency_key, event_type, source_entity_type, source_entity_id,
erp_ass_oid, erp_ass_id, payload_json, status, created_by
) VALUES ($1, $2, $3, $4, $5, $6, $7, $8::jsonb, 'PENDING', $9)
ON CONFLICT (tenant_id, idempotency_key) DO UPDATE
SET updated_at = sys_erp_outbox.updated_at
RETURNING %s
`, outboxSelectCols)

	return scanOutbox(tx.QueryRow(
		ctx, q,
		item.TenantID, item.IdempotencyKey, item.EventType, item.SourceEntityType, item.SourceEntityID,
		item.ERPAssOID, item.ERPAssID, payloadBytes, item.CreatedBy,
	))
}

func (r *Repository) ListERPOutbox(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, f ERPOutboxFilter) ([]ERPOutboxItem, int, error) {
	conds := []string{"tenant_id = $1"}
	args := []any{tenantID}
	idx := 2

	if s := strings.ToUpper(strings.TrimSpace(f.Status)); s != "" {
		conds = append(conds, fmt.Sprintf("status = $%d", idx))
		args = append(args, s)
		idx++
	}
	if e := strings.ToUpper(strings.TrimSpace(f.EventType)); e != "" {
		conds = append(conds, fmt.Sprintf("event_type = $%d", idx))
		args = append(args, e)
		idx++
	}

	whereClause := strings.Join(conds, " AND ")
	var total int
	if err := tx.QueryRow(ctx, fmt.Sprintf(`SELECT COUNT(*) FROM sys_erp_outbox WHERE %s`, whereClause), args...).Scan(&total); err != nil {
		return nil, 0, fmt.Errorf("count erp outbox: %w", err)
	}

	limit := f.Limit
	if limit <= 0 || limit > 200 {
		limit = 50
	}
	page := f.Page
	if page <= 0 {
		page = 1
	}
	offset := (page - 1) * limit
	args = append(args, limit, offset)

	q := fmt.Sprintf(`
SELECT %s
FROM sys_erp_outbox
WHERE %s
ORDER BY created_at DESC
LIMIT $%d OFFSET $%d
`, outboxSelectCols, whereClause, idx, idx+1)

	rows, err := tx.Query(ctx, q, args...)
	if err != nil {
		return nil, 0, fmt.Errorf("list erp outbox: %w", err)
	}
	defer rows.Close()

	out := make([]ERPOutboxItem, 0)
	for rows.Next() {
		item, err := scanOutbox(rows)
		if err != nil {
			return nil, 0, err
		}
		out = append(out, *item)
	}
	return out, total, rows.Err()
}

func (r *Repository) GetERPOutboxByID(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID, forUpdate bool) (*ERPOutboxItem, error) {
	lock := ""
	if forUpdate {
		lock = " FOR UPDATE"
	}
	q := fmt.Sprintf(`SELECT %s FROM sys_erp_outbox WHERE tenant_id = $1 AND id = $2%s`, outboxSelectCols, lock)
	item, err := scanOutbox(tx.QueryRow(ctx, q, tenantID, id))
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, err
	}
	return item, nil
}

func (r *Repository) ResetOutboxForReplay(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID) (*ERPOutboxItem, error) {
	q := fmt.Sprintf(`
UPDATE sys_erp_outbox
SET status = 'PENDING',
    next_retry_at = NOW(),
    last_error = NULL,
    updated_at = NOW()
WHERE tenant_id = $1 AND id = $2
RETURNING %s
`, outboxSelectCols)
	return scanOutbox(tx.QueryRow(ctx, q, tenantID, id))
}

func (r *Repository) ListActiveTenantIDs(ctx context.Context, tx pgx.Tx) ([]uuid.UUID, error) {
	rows, err := tx.Query(ctx, `SELECT id FROM sys_tenants WHERE is_active = TRUE ORDER BY created_at ASC`)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	out := make([]uuid.UUID, 0)
	for rows.Next() {
		var id uuid.UUID
		if err := rows.Scan(&id); err != nil {
			return nil, err
		}
		out = append(out, id)
	}
	return out, rows.Err()
}

// ClaimPendingOutboxBatch locks due rows in sys_erp_outbox using SKIP LOCKED and marks them PROCESSING.
func (r *Repository) ClaimPendingOutboxBatch(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, limit int) ([]ERPOutboxItem, error) {
	if limit <= 0 {
		limit = 20
	}
	q := fmt.Sprintf(`
WITH due AS (
SELECT id
FROM sys_erp_outbox
WHERE tenant_id = $1
  AND status IN ('PENDING', 'FAILED')
  AND next_retry_at <= NOW()
ORDER BY next_retry_at ASC, created_at ASC
LIMIT $2
FOR UPDATE SKIP LOCKED
)
UPDATE sys_erp_outbox o
SET status = 'PROCESSING',
    attempt_count = o.attempt_count + 1,
    updated_at = NOW()
FROM due
WHERE o.tenant_id = $1 AND o.id = due.id
RETURNING %s
`, strings.ReplaceAll(outboxSelectCols, "\n\t", "\n\to."))

	// Build explicit prefixed column list cleanly for RETURNING with FROM due.
	const returningQ = `
WITH due AS (
SELECT id
FROM sys_erp_outbox
WHERE tenant_id = $1
  AND status IN ('PENDING', 'FAILED')
  AND next_retry_at <= NOW()
ORDER BY next_retry_at ASC, created_at ASC
LIMIT $2
FOR UPDATE SKIP LOCKED
)
UPDATE sys_erp_outbox o
SET status = 'PROCESSING',
    attempt_count = o.attempt_count + 1,
    updated_at = NOW()
FROM due
WHERE o.tenant_id = $1 AND o.id = due.id
RETURNING
o.id, o.tenant_id, o.idempotency_key, o.event_type, o.source_entity_type, o.source_entity_id,
o.erp_ass_oid, o.erp_ass_id, o.payload_json, o.status, o.attempt_count, o.next_retry_at,
o.erp_response_json, o.erp_external_ref, o.last_error, o.created_by, o.created_at, o.updated_at
`
	_ = q

	rows, err := tx.Query(ctx, returningQ, tenantID, limit)
	if err != nil {
		return nil, fmt.Errorf("claim pending outbox: %w", err)
	}
	defer rows.Close()

	out := make([]ERPOutboxItem, 0)
	for rows.Next() {
		item, err := scanOutbox(rows)
		if err != nil {
			return nil, err
		}
		out = append(out, *item)
	}
	return out, rows.Err()
}

func (r *Repository) MarkOutboxSucceeded(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID, externalRef string, resp map[string]any) error {
	var respJSON []byte
	if resp != nil {
		respJSON, _ = json.Marshal(resp)
	}
	_, err := tx.Exec(ctx, `
UPDATE sys_erp_outbox
SET status = 'SUCCEEDED',
    erp_external_ref = NULLIF($3, ''),
    erp_response_json = COALESCE($4::jsonb, erp_response_json),
    last_error = NULL,
    updated_at = NOW()
WHERE tenant_id = $1 AND id = $2
`, tenantID, id, strings.TrimSpace(externalRef), respJSON)
	return err
}

func (r *Repository) MarkOutboxFailed(ctx context.Context, tx pgx.Tx, tenantID, id uuid.UUID, deadLetter bool, nextRetry time.Time, errMsg string, resp map[string]any) error {
	status := "FAILED"
	if deadLetter {
		status = "DEAD_LETTER"
	}
	var respJSON []byte
	if resp != nil {
		respJSON, _ = json.Marshal(resp)
	}
	_, err := tx.Exec(ctx, `
UPDATE sys_erp_outbox
SET status = $3,
    next_retry_at = $4,
    last_error = $5,
    erp_response_json = COALESCE($6::jsonb, erp_response_json),
    updated_at = NOW()
WHERE tenant_id = $1 AND id = $2
`, tenantID, id, status, nextRetry, errMsg, respJSON)
	return err
}

// GetActiveERPConnector resolves an enabled ERP connector from sys_integration_connectors if configured.
func (r *Repository) GetActiveERPConnector(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID) (*ERPConnectorConfig, error) {
	const q = `
SELECT id, COALESCE(base_url, ''), COALESCE(auth_type, 'NONE'),
       endpoints_json, field_mapping_json, auth_config_encrypted
FROM sys_integration_connectors
WHERE tenant_id = $1
  AND is_active = TRUE
  AND UPPER(connector_type) IN ('ERP', 'ERP_SYSPRO', 'SYSPRO', 'ERP_ASSET')
ORDER BY updated_at DESC
LIMIT 1
`
	var (
		cfg          ERPConnectorConfig
		rawEndpoints []byte
		rawMapping   []byte
	)
	if err := tx.QueryRow(ctx, q, tenantID).Scan(
		&cfg.ConnectorID,
		&cfg.BaseURL,
		&cfg.AuthType,
		&rawEndpoints,
		&rawMapping,
		&cfg.SecretsEnc,
	); err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, nil
		}
		return nil, err
	}
	cfg.ConfigJSON = map[string]any{}
	if len(rawEndpoints) > 0 {
		var ep map[string]any
		if json.Unmarshal(rawEndpoints, &ep) == nil && len(ep) > 0 {
			cfg.ConfigJSON["endpoints"] = ep
			for _, k := range []string{"headers", "api_key_header"} {
				if v, ok := ep[k]; ok {
					cfg.ConfigJSON[k] = v
				}
			}
		}
	}
	if len(rawMapping) > 0 {
		var fm map[string]any
		if json.Unmarshal(rawMapping, &fm) == nil && len(fm) > 0 {
			cfg.ConfigJSON["field_mapping"] = fm
		}
	}
	return &cfg, nil
}
