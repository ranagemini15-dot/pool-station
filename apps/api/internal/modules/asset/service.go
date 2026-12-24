package asset

import (
	"context"
	"errors"
	"fmt"
	"net/http"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"

	"pool-station/api/internal/middleware"
	"pool-station/api/internal/modules/aud"
	"pool-station/api/internal/pkg"
)

// Service implements Operational EAM Asset Register, QR Stock Opname, and ERP Outbox orchestration.
type Service struct {
	pool *pgxpool.Pool
	repo *Repository
}

// NewService creates a new asset Service.
func NewService(pool *pgxpool.Pool, repo *Repository) *Service {
	return &Service{pool: pool, repo: repo}
}

// ============================================================================
// ast_assets CRUD & ERP Inbound Sync
// ============================================================================

func (s *Service) ListAssets(ctx context.Context, f AssetFilter) ([]Asset, int, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, 0, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var (
		items []Asset
		total int
	)
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, cnt, err := s.repo.ListAssets(ctx, tx, meta.TenantID, f)
		if err != nil {
			return err
		}
		items = rows
		total = cnt
		return nil
	})
	return items, total, err
}

func (s *Service) GetAsset(ctx context.Context, id uuid.UUID) (*Asset, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var out *Asset
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		a, err := s.repo.GetAssetByID(ctx, tx, meta.TenantID, id, false)
		if err != nil {
			return err
		}
		if a == nil {
			return pkg.NewAppError(http.StatusNotFound, "ASSET_NOT_FOUND", "Aset tidak ditemukan")
		}
		out = a
		return nil
	})
	return out, err
}

func (s *Service) GetAssetByQR(ctx context.Context, qrCode string) (*Asset, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	qrCode = strings.TrimSpace(qrCode)
	if qrCode == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "Kode QR aset wajib diisi")
	}
	var out *Asset
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		a, err := s.repo.GetAssetByQR(ctx, tx, meta.TenantID, qrCode)
		if err != nil {
			return err
		}
		if a == nil {
			return pkg.NewAppError(http.StatusNotFound, "ASSET_NOT_FOUND", "Aset dengan kode QR tersebut tidak ditemukan")
		}
		out = a
		return nil
	})
	return out, err
}

func (s *Service) CreateAsset(ctx context.Context, req CreateAssetRequest) (*Asset, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}

	assetModel, err := buildAssetFromCreate(meta.TenantID, req, false)
	if err != nil {
		return nil, err
	}

	var created *Asset
	err = pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		a, err := s.repo.CreateAsset(ctx, tx, assetModel)
		if err != nil {
			return mapPgError(err)
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "asset", "ASSET_CREATED", "ast_assets", a.ID.String(), nil, a, "")); err != nil {
			return err
		}
		created = a
		return nil
	})
	return created, err
}

func (s *Service) UpdateAsset(ctx context.Context, id uuid.UUID, req UpdateAssetRequest) (*Asset, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}

	var updated *Asset
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetAssetByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "ASSET_NOT_FOUND", "Aset tidak ditemukan")
		}

		next := *before
		if req.Name != nil {
			name := strings.TrimSpace(*req.Name)
			if name == "" {
				return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "name tidak boleh kosong")
			}
			next.Name = name
		}
		if req.AssetClass != nil {
			cls := strings.ToUpper(strings.TrimSpace(*req.AssetClass))
			if !isValidAssetClass(cls) {
				return pkg.NewAppError(http.StatusBadRequest, "INVALID_ASSET_CLASS", "asset_class tidak valid")
			}
			next.AssetClass = cls
		}
		if req.OperationalStatus != nil {
			st := strings.ToUpper(strings.TrimSpace(*req.OperationalStatus))
			if !isValidOperationalStatus(st) {
				return pkg.NewAppError(http.StatusBadRequest, "INVALID_OPERATIONAL_STATUS", "operational_status tidak valid")
			}
			next.OperationalStatus = st
		}
		if req.ConditionStatus != nil {
			cs := strings.ToUpper(strings.TrimSpace(*req.ConditionStatus))
			if !isValidConditionStatus(cs) {
				return pkg.NewAppError(http.StatusBadRequest, "INVALID_CONDITION_STATUS", "condition_status tidak valid")
			}
			next.ConditionStatus = cs
		}
		if req.PoolID != nil {
			next.PoolID = req.PoolID
		}
		if req.LocationNote != nil {
			next.LocationNote = req.LocationNote
		}
		if req.CustodianUserID != nil {
			next.CustodianUserID = req.CustodianUserID
		}
		if req.VehicleID != nil {
			next.VehicleID = req.VehicleID
		}
		if req.EquipmentID != nil {
			next.EquipmentID = req.EquipmentID
		}
		if req.ERPLocID != nil {
			next.ERPLocID = req.ERPLocID
		}
		if req.ERPEmpDeptID != nil {
			next.ERPEmpDeptID = req.ERPEmpDeptID
		}
		if req.ERPEmpRgID != nil {
			next.ERPEmpRgID = req.ERPEmpRgID
		}
		if req.ERPCostCenterID != nil {
			next.ERPCostCenterID = req.ERPCostCenterID
		}
		if req.AcquisitionCost != nil {
			next.AcquisitionCost = *req.AcquisitionCost
		}
		if req.BookValue != nil {
			next.BookValue = *req.BookValue
		}
		if req.MonthlyDepreciation != nil {
			next.MonthlyDepreciation = *req.MonthlyDepreciation
		}
		if req.ERPMchMetaJSON != nil {
			next.ERPMchMetaJSON = req.ERPMchMetaJSON
		}
		if req.Notes != nil {
			next.Notes = req.Notes
		}
		if req.IsActive != nil {
			next.IsActive = *req.IsActive
		}

		after, err := s.repo.UpdateAsset(ctx, tx, next)
		if err != nil {
			return mapPgError(err)
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "asset", "ASSET_UPDATED", "ast_assets", id.String(), before, after, "")); err != nil {
			return err
		}
		updated = after
		return nil
	})
	return updated, err
}

// SyncFromERP performs idempotent batch upsert of ERP ass_mstr + assbk_mstr + mch_mstr records
// without overwriting local operational QR codes, pool assignments, or last opname timestamps.
func (s *Service) SyncFromERP(ctx context.Context, req SyncERPAssetsRequest) (*SyncERPAssetsResult, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if len(req.Items) == 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "items minimal berisi 1 aset dari ERP")
	}

	res := &SyncERPAssetsResult{
		AssetIDs: make([]string, 0, len(req.Items)),
	}
	now := time.Now().UTC()

	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		for _, item := range req.Items {
			existing, err := s.repo.FindAssetByERPKey(ctx, tx, meta.TenantID, item.ERPAssOID, item.ERPAssID, item.AssetCode)
			if err != nil {
				return err
			}

			if existing == nil {
				model, err := buildAssetFromCreate(meta.TenantID, item, true)
				if err != nil {
					return err
				}
				model.ERPSyncedAt = &now
				created, err := s.repo.CreateAsset(ctx, tx, model)
				if err != nil {
					return mapPgError(err)
				}
				res.Created++
				res.Processed++
				res.AssetIDs = append(res.AssetIDs, created.ID.String())
				continue
			}

			next := *existing
			if n := strings.TrimSpace(item.Name); n != "" {
				next.Name = n
			}
			if cls := strings.ToUpper(strings.TrimSpace(item.AssetClass)); cls != "" && isValidAssetClass(cls) {
				next.AssetClass = cls
			}
			if item.ERPAssOID != nil {
				next.ERPAssOID = item.ERPAssOID
			}
			if item.ERPAssID != nil {
				next.ERPAssID = item.ERPAssID
			}
			if item.ERPDomID != nil {
				next.ERPDomID = item.ERPDomID
			}
			if item.ERPEnID != nil {
				next.ERPEnID = item.ERPEnID
			}
			if item.ERPPtID != nil {
				next.ERPPtID = item.ERPPtID
			}
			if item.ERPPtnrID != nil {
				next.ERPPtnrID = item.ERPPtnrID
			}
			if item.ERPItsID != nil {
				next.ERPItsID = item.ERPItsID
			}
			if item.ERPLocID != nil {
				next.ERPLocID = item.ERPLocID
			}
			if item.ERPStPurcID != nil {
				next.ERPStPurcID = item.ERPStPurcID
			}
			if item.ERPLicTypeID != nil {
				next.ERPLicTypeID = item.ERPLicTypeID
			}
			if item.ERPEmpDeptID != nil {
				next.ERPEmpDeptID = item.ERPEmpDeptID
			}
			if item.ERPEmpRgID != nil {
				next.ERPEmpRgID = item.ERPEmpRgID
			}
			if item.ERPCostCenterID != nil {
				next.ERPCostCenterID = item.ERPCostCenterID
			}
			if item.ERPRefReqdOID != nil {
				next.ERPRefReqdOID = item.ERPRefReqdOID
			}
			if item.ERPRefPodOID != nil {
				next.ERPRefPodOID = item.ERPRefPodOID
			}
			if item.ERPRefRcvdOID != nil {
				next.ERPRefRcvdOID = item.ERPRefRcvdOID
			}
			if item.ERPRefApOID != nil {
				next.ERPRefApOID = item.ERPRefApOID
			}
			if item.ERPAssbkOID != nil {
				next.ERPAssbkOID = item.ERPAssbkOID
			}
			if item.ERPFabkID != nil {
				next.ERPFabkID = item.ERPFabkID
			}
			if item.ERPFamtID != nil {
				next.ERPFamtID = item.ERPFamtID
			}
			if item.AcquisitionCost > 0 {
				next.AcquisitionCost = item.AcquisitionCost
			}
			if item.BookValue > 0 {
				next.BookValue = item.BookValue
			}
			if item.MonthlyDepreciation > 0 {
				next.MonthlyDepreciation = item.MonthlyDepreciation
			}
			if item.ERPMchOID != nil {
				next.ERPMchOID = item.ERPMchOID
			}
			if len(item.ERPMchMetaJSON) > 0 {
				next.ERPMchMetaJSON = item.ERPMchMetaJSON
			}
			if st := strings.ToUpper(strings.TrimSpace(item.OperationalStatus)); st == "RETIRED" {
				next.OperationalStatus = "RETIRED"
				next.IsActive = false
			}
			next.ERPSyncedAt = &now

			updated, err := s.repo.UpdateAsset(ctx, tx, next)
			if err != nil {
				return mapPgError(err)
			}
			res.Updated++
			res.Processed++
			res.AssetIDs = append(res.AssetIDs, updated.ID.String())
		}

		return aud.WriteLog(ctx, tx, aud.NewEntryFromContext(
			ctx, "asset", "ASSET_ERP_SYNCED", "ast_assets", meta.TenantID.String(),
			nil, res, fmt.Sprintf("Sinkronisasi %d aset ERP (baru=%d, update=%d)", res.Processed, res.Created, res.Updated),
		))
	})
	if err != nil {
		return nil, err
	}
	return res, nil
}

// QueueERPAction validates operational guards (including active CHECKED_OUT vehicle check)
// and enqueues an idempotent Business Object command into sys_erp_outbox.
func (s *Service) QueueERPAction(ctx context.Context, assetID uuid.UUID, req AssetERPActionRequest) (*ERPOutboxItem, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}

	eventType := strings.ToUpper(strings.TrimSpace(req.EventType))
	if !isValidOutboxEventType(eventType) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_EVENT_TYPE", "event_type harus PR_CREATE, ASSET_TRANSFER, ASSET_RETURN, atau ASSET_RETIRE")
	}
	req.Reason = strings.TrimSpace(req.Reason)
	if req.Reason == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "REASON_REQUIRED", "reason wajib diisi untuk mengirim transaksi ke ERP")
	}

	var queued *ERPOutboxItem
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		a, err := s.repo.GetAssetByID(ctx, tx, meta.TenantID, assetID, true)
		if err != nil {
			return err
		}
		if a == nil {
			return pkg.NewAppError(http.StatusNotFound, "ASSET_NOT_FOUND", "Aset tidak ditemukan")
		}

		// Anti-mutasi guard: kendaraan yang sedang CHECKED_OUT tidak boleh dimutasi permanen / dihapus buku.
		if (eventType == "ASSET_TRANSFER" || eventType == "ASSET_RETURN" || eventType == "ASSET_RETIRE") && a.VehicleID != nil {
			checkedOut, err := s.repo.HasActiveCheckedOutBooking(ctx, tx, meta.TenantID, *a.VehicleID)
			if err != nil {
				return err
			}
			if checkedOut {
				return pkg.NewAppError(
					http.StatusConflict,
					"VEHICLE_CHECKED_OUT_CONFLICT",
					"Kendaraan sedang dalam perjalanan aktif (CHECKED_OUT); selesaikan Check-In sebelum mengirim "+eventType+" ke ERP",
				)
			}
		}

		payload := map[string]any{
			"asset_id":   a.ID.String(),
			"asset_code": a.AssetCode,
			"asset_name": a.Name,
			"event_type": eventType,
			"reason":     req.Reason,
		}
		if a.ERPAssOID != nil {
			payload["ass_oid"] = a.ERPAssOID.String()
		}
		if a.ERPAssID != nil {
			payload["ass_id"] = *a.ERPAssID
		}
		if a.ERPDomID != nil {
			payload["dom_id"] = *a.ERPDomID
		}
		if a.ERPEnID != nil {
			payload["en_id"] = *a.ERPEnID
		}
		if req.TargetPoolID != nil {
			payload["target_pool_id"] = req.TargetPoolID.String()
		}
		if req.TargetCustodian != nil {
			payload["target_custodian_user_id"] = req.TargetCustodian.String()
		}
		if req.ERPEmpIDFrom != nil {
			payload["astrnfd_emp_id_from"] = *req.ERPEmpIDFrom
		}
		if req.ERPEmpIDTo != nil {
			payload["astrnfd_emp_id_to"] = *req.ERPEmpIDTo
		}
		if req.ERPDeptIDTo != nil {
			payload["astrnfd_dept_id_to"] = *req.ERPDeptIDTo
		}
		if req.ERPRgIDTo != nil {
			payload["astrnfd_rg_id_to"] = *req.ERPRgIDTo
		}
		if req.ReturnType != nil {
			payload["asrtrd_type"] = *req.ReturnType
		}
		if req.ReturnReasonID != nil {
			payload["asrtrd_reason"] = *req.ReturnReasonID
		}
		for k, v := range req.ExtraPayload {
			payload[k] = v
		}

		idemKey := fmt.Sprintf("%s:%s:%d", eventType, a.ID.String(), time.Now().UTC().UnixNano())
		out, err := s.repo.EnqueueERPOutbox(ctx, tx, ERPOutboxItem{
			TenantID:         meta.TenantID,
			IdempotencyKey:   idemKey,
			EventType:        eventType,
			SourceEntityType: "ast_assets",
			SourceEntityID:   a.ID,
			ERPAssOID:        a.ERPAssOID,
			ERPAssID:         a.ERPAssID,
			PayloadJSON:      payload,
			CreatedBy:        meta.UserID,
		})
		if err != nil {
			return mapPgError(err)
		}

		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "asset", "ERP_OUTBOX_ENQUEUED", "sys_erp_outbox", out.ID.String(), nil, out, req.Reason)); err != nil {
			return err
		}
		queued = out
		return nil
	})
	return queued, err
}

// ============================================================================
// ast_opname_sessions & ast_opname_scans
// ============================================================================

func (s *Service) ListOpnameSessions(ctx context.Context, status string) ([]OpnameSession, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var out []OpnameSession
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, err := s.repo.ListOpnameSessions(ctx, tx, meta.TenantID, status)
		if err != nil {
			return err
		}
		out = rows
		return nil
	})
	return out, err
}

func (s *Service) CreateOpnameSession(ctx context.Context, req CreateOpnameSessionRequest) (*OpnameSession, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Autentikasi pengguna diperlukan")
	}
	req.Title = strings.TrimSpace(req.Title)
	if req.Title == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "title sesi opname wajib diisi")
	}
	code := strings.ToUpper(strings.TrimSpace(req.SessionCode))
	if code == "" {
		code = fmt.Sprintf("OPN-%s-%s", time.Now().UTC().Format("20060102"), strings.ToUpper(uuid.NewString()[:6]))
	}

	var created *OpnameSession
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		sess, err := s.repo.CreateOpnameSession(ctx, tx, OpnameSession{
			TenantID:     meta.TenantID,
			SessionCode:  code,
			Title:        req.Title,
			PoolID:       req.PoolID,
			ERPLocID:     req.ERPLocID,
			ERPEmpDeptID: req.ERPEmpDeptID,
			Status:       "OPEN",
			CreatedBy:    *meta.UserID,
			Notes:        req.Notes,
		})
		if err != nil {
			return mapPgError(err)
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "asset", "OPNAME_SESSION_CREATED", "ast_opname_sessions", sess.ID.String(), nil, sess, "")); err != nil {
			return err
		}
		created = sess
		return nil
	})
	return created, err
}

func (s *Service) GetOpnameSessionDetail(ctx context.Context, id uuid.UUID) (*OpnameSessionDetail, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var detail *OpnameSessionDetail
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		sess, err := s.repo.GetOpnameSessionByID(ctx, tx, meta.TenantID, id, false)
		if err != nil {
			return err
		}
		if sess == nil {
			return pkg.NewAppError(http.StatusNotFound, "OPNAME_SESSION_NOT_FOUND", "Sesi opname tidak ditemukan")
		}
		scans, err := s.repo.ListOpnameScansBySession(ctx, tx, meta.TenantID, id)
		if err != nil {
			return err
		}
		matched := 0
		exceptions := 0
		for _, sc := range scans {
			if sc.FoundStatus == "MATCH" {
				matched++
			} else {
				exceptions++
			}
		}
		detail = &OpnameSessionDetail{
			Session:        sess,
			Scans:          scans,
			TotalScanned:   len(scans),
			MatchedCount:   matched,
			ExceptionCount: exceptions,
		}
		return nil
	})
	return detail, err
}

func (s *Service) UpdateOpnameSessionStatus(ctx context.Context, id uuid.UUID, req UpdateOpnameSessionStatusRequest) (*OpnameSession, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	st := strings.ToUpper(strings.TrimSpace(req.Status))
	switch st {
	case "OPEN", "IN_PROGRESS", "COMPLETED", "CANCELLED":
	default:
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_STATUS", "Status opname harus OPEN, IN_PROGRESS, COMPLETED, atau CANCELLED")
	}

	var updated *OpnameSession
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetOpnameSessionByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "OPNAME_SESSION_NOT_FOUND", "Sesi opname tidak ditemukan")
		}
		after, err := s.repo.UpdateOpnameSessionStatus(ctx, tx, meta.TenantID, id, st, req.Notes)
		if err != nil {
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "asset", "OPNAME_SESSION_STATUS_UPDATED", "ast_opname_sessions", id.String(), before, after, "")); err != nil {
			return err
		}
		updated = after
		return nil
	})
	return updated, err
}

func (s *Service) RecordOpnameScan(ctx context.Context, sessionID uuid.UUID, req RecordOpnameScanRequest) (*OpnameScan, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Autentikasi pengguna diperlukan")
	}

	foundStatus := strings.ToUpper(strings.TrimSpace(req.FoundStatus))
	if foundStatus == "" {
		foundStatus = "MATCH"
	}
	switch foundStatus {
	case "MATCH", "WRONG_LOCATION", "WRONG_CUSTODIAN", "DAMAGED", "MISSING":
	default:
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_FOUND_STATUS", "found_status tidak valid")
	}

	condStatus := strings.ToUpper(strings.TrimSpace(req.ConditionStatus))
	if condStatus == "" {
		condStatus = "GOOD"
	}
	if !isValidConditionStatus(condStatus) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_CONDITION_STATUS", "condition_status tidak valid")
	}

	recAction := strings.ToUpper(strings.TrimSpace(req.RecommendedERPAction))
	if recAction == "" {
		switch foundStatus {
		case "WRONG_LOCATION", "WRONG_CUSTODIAN":
			recAction = "ASSET_TRANSFER"
		case "DAMAGED":
			recAction = "ASSET_RETURN"
		case "MISSING":
			recAction = "ASSET_RETIRE"
		default:
			recAction = "NONE"
		}
	}
	switch recAction {
	case "NONE", "ASSET_TRANSFER", "ASSET_RETURN", "ASSET_RETIRE":
	default:
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_ERP_ACTION", "recommended_erp_action harus NONE, ASSET_TRANSFER, ASSET_RETURN, atau ASSET_RETIRE")
	}

	var recorded *OpnameScan
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		sess, err := s.repo.GetOpnameSessionByID(ctx, tx, meta.TenantID, sessionID, true)
		if err != nil {
			return err
		}
		if sess == nil {
			return pkg.NewAppError(http.StatusNotFound, "OPNAME_SESSION_NOT_FOUND", "Sesi opname tidak ditemukan")
		}
		if sess.Status == "COMPLETED" || sess.Status == "CANCELLED" {
			return pkg.NewAppError(http.StatusConflict, "OPNAME_SESSION_CLOSED", "Sesi opname sudah ditutup dan tidak menerima scan baru")
		}

		var targetAsset *Asset
		if req.AssetID != nil && *req.AssetID != uuid.Nil {
			targetAsset, err = s.repo.GetAssetByID(ctx, tx, meta.TenantID, *req.AssetID, true)
		} else if strings.TrimSpace(req.QRCode) != "" {
			targetAsset, err = s.repo.GetAssetByQR(ctx, tx, meta.TenantID, req.QRCode)
		} else {
			return pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "asset_id atau qr_code wajib diisi")
		}
		if err != nil {
			return err
		}
		if targetAsset == nil {
			return pkg.NewAppError(http.StatusNotFound, "ASSET_NOT_FOUND", "Aset yang dipindai tidak terdaftar")
		}

		sc, err := s.repo.UpsertOpnameScan(ctx, tx, OpnameScan{
			TenantID:              meta.TenantID,
			SessionID:             sessionID,
			AssetID:               targetAsset.ID,
			ScannedBy:             *meta.UserID,
			FoundStatus:           foundStatus,
			ConditionStatus:       condStatus,
			ActualPoolID:          req.ActualPoolID,
			ActualCustodianUserID: req.ActualCustodianUserID,
			GPSLat:                req.GPSLat,
			GPSLon:                req.GPSLon,
			PhotoURLs:             req.PhotoURLs,
			RecommendedERPAction:  recAction,
			Notes:                 req.Notes,
		})
		if err != nil {
			return mapPgError(err)
		}
		sc.AssetCode = targetAsset.AssetCode
		sc.AssetName = targetAsset.Name
		sc.AssetClass = targetAsset.AssetClass

		// Update last_opname_at & condition_status on ast_assets.
		now := time.Now().UTC()
		nextAsset := *targetAsset
		nextAsset.LastOpnameAt = &now
		nextAsset.ConditionStatus = condStatus
		if foundStatus == "MISSING" {
			nextAsset.OperationalStatus = "LOST"
		}
		if _, err := s.repo.UpdateAsset(ctx, tx, nextAsset); err != nil {
			return err
		}

		// Transition session OPEN -> IN_PROGRESS automatically on first scan.
		if sess.Status == "OPEN" {
			if _, err := s.repo.UpdateOpnameSessionStatus(ctx, tx, meta.TenantID, sessionID, "IN_PROGRESS", nil); err != nil {
				return err
			}
		}

		// Optionally enqueue exception follow-up command to sys_erp_outbox.
		if req.AutoQueueERPOutbox && recAction != "NONE" {
			skipOutbox := false
			if targetAsset.VehicleID != nil {
				checkedOut, err := s.repo.HasActiveCheckedOutBooking(ctx, tx, meta.TenantID, *targetAsset.VehicleID)
				if err != nil {
					return err
				}
				skipOutbox = checkedOut
			}
			if !skipOutbox {
				idemKey := fmt.Sprintf("OPNAME:%s:%s:%s", sessionID.String(), targetAsset.ID.String(), recAction)
				payload := map[string]any{
					"source":           "OPNAME_SCAN",
					"session_code":     sess.SessionCode,
					"asset_id":         targetAsset.ID.String(),
					"asset_code":       targetAsset.AssetCode,
					"found_status":     foundStatus,
					"condition_status": condStatus,
					"event_type":       recAction,
				}
				if targetAsset.ERPAssOID != nil {
					payload["ass_oid"] = targetAsset.ERPAssOID.String()
				}
				if targetAsset.ERPAssID != nil {
					payload["ass_id"] = *targetAsset.ERPAssID
				}
				if req.ActualPoolID != nil {
					payload["actual_pool_id"] = req.ActualPoolID.String()
				}
				if req.ActualCustodianUserID != nil {
					payload["actual_custodian_user_id"] = req.ActualCustodianUserID.String()
				}
				if _, err := s.repo.EnqueueERPOutbox(ctx, tx, ERPOutboxItem{
					TenantID:         meta.TenantID,
					IdempotencyKey:   idemKey,
					EventType:        recAction,
					SourceEntityType: "ast_opname_scans",
					SourceEntityID:   sc.ID,
					ERPAssOID:        targetAsset.ERPAssOID,
					ERPAssID:         targetAsset.ERPAssID,
					PayloadJSON:      payload,
					CreatedBy:        meta.UserID,
				}); err != nil {
					return err
				}
			}
		}

		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "asset", "OPNAME_SCAN_RECORDED", "ast_opname_scans", sc.ID.String(), nil, sc, foundStatus)); err != nil {
			return err
		}
		recorded = sc
		return nil
	})
	return recorded, err
}

// ============================================================================
// sys_erp_outbox API Management
// ============================================================================

func (s *Service) ListERPOutbox(ctx context.Context, f ERPOutboxFilter) ([]ERPOutboxItem, int, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, 0, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var (
		items []ERPOutboxItem
		total int
	)
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, cnt, err := s.repo.ListERPOutbox(ctx, tx, meta.TenantID, f)
		if err != nil {
			return err
		}
		items = rows
		total = cnt
		return nil
	})
	return items, total, err
}

func (s *Service) EnqueueERPOutbox(ctx context.Context, req EnqueueERPOutboxRequest) (*ERPOutboxItem, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	eventType := strings.ToUpper(strings.TrimSpace(req.EventType))
	if !isValidOutboxEventType(eventType) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_EVENT_TYPE", "event_type harus PR_CREATE, ASSET_TRANSFER, ASSET_RETURN, atau ASSET_RETIRE")
	}
	srcType := strings.TrimSpace(req.SourceEntityType)
	if srcType == "" || req.SourceEntityID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "source_entity_type dan source_entity_id wajib diisi")
	}
	idemKey := strings.TrimSpace(req.IdempotencyKey)
	if idemKey == "" {
		idemKey = fmt.Sprintf("%s:%s:%d", eventType, req.SourceEntityID.String(), time.Now().UTC().UnixNano())
	}

	var queued *ERPOutboxItem
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		out, err := s.repo.EnqueueERPOutbox(ctx, tx, ERPOutboxItem{
			TenantID:         meta.TenantID,
			IdempotencyKey:   idemKey,
			EventType:        eventType,
			SourceEntityType: srcType,
			SourceEntityID:   req.SourceEntityID,
			ERPAssOID:        req.ERPAssOID,
			ERPAssID:         req.ERPAssID,
			PayloadJSON:      req.PayloadJSON,
			CreatedBy:        meta.UserID,
		})
		if err != nil {
			return mapPgError(err)
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "asset", "ERP_OUTBOX_ENQUEUED", "sys_erp_outbox", out.ID.String(), nil, out, "")); err != nil {
			return err
		}
		queued = out
		return nil
	})
	return queued, err
}

func (s *Service) ReplayERPOutbox(ctx context.Context, id uuid.UUID) (*ERPOutboxItem, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var updated *ERPOutboxItem
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetERPOutboxByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "OUTBOX_NOT_FOUND", "Item ERP outbox tidak ditemukan")
		}
		if before.Status == "SUCCEEDED" {
			return pkg.NewAppError(http.StatusConflict, "ALREADY_SUCCEEDED", "Transaksi outbox sudah berhasil diposting ke ERP")
		}
		after, err := s.repo.ResetOutboxForReplay(ctx, tx, meta.TenantID, id)
		if err != nil {
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "asset", "ERP_OUTBOX_REPLAYED", "sys_erp_outbox", id.String(), before, after, "Manual replay oleh admin")); err != nil {
			return err
		}
		updated = after
		return nil
	})
	return updated, err
}

// ============================================================================
// Validation & Mapping Helpers
// ============================================================================

func buildAssetFromCreate(tenantID uuid.UUID, req CreateAssetRequest, fromERP bool) (Asset, error) {
	code := strings.ToUpper(strings.TrimSpace(req.AssetCode))
	name := strings.TrimSpace(req.Name)
	if code == "" {
		return Asset{}, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "asset_code wajib diisi")
	}
	if name == "" {
		return Asset{}, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "name aset wajib diisi")
	}

	qr := strings.TrimSpace(req.QRCode)
	if qr == "" {
		qr = "QR-AST-" + code
	}

	cls := strings.ToUpper(strings.TrimSpace(req.AssetClass))
	if cls == "" {
		cls = "EQUIPMENT"
	}
	if !isValidAssetClass(cls) {
		return Asset{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_ASSET_CLASS", "asset_class harus VEHICLE, MACHINERY, IT_DEVICE, EQUIPMENT, FURNITURE, atau BUILDING")
	}

	opStatus := strings.ToUpper(strings.TrimSpace(req.OperationalStatus))
	if opStatus == "" {
		if fromERP {
			opStatus = "PENDING_ONBOARDING"
		} else {
			opStatus = "ACTIVE"
		}
	}
	if !isValidOperationalStatus(opStatus) {
		return Asset{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_OPERATIONAL_STATUS", "operational_status tidak valid")
	}

	cond := strings.ToUpper(strings.TrimSpace(req.ConditionStatus))
	if cond == "" {
		cond = "GOOD"
	}
	if !isValidConditionStatus(cond) {
		return Asset{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_CONDITION_STATUS", "condition_status tidak valid")
	}

	return Asset{
		TenantID:            tenantID,
		AssetCode:           code,
		QRCode:              qr,
		Name:                name,
		AssetClass:          cls,
		OperationalStatus:   opStatus,
		ConditionStatus:     cond,
		PoolID:              req.PoolID,
		LocationNote:        req.LocationNote,
		CustodianUserID:     req.CustodianUserID,
		VehicleID:           req.VehicleID,
		EquipmentID:         req.EquipmentID,
		ERPAssOID:           req.ERPAssOID,
		ERPAssID:            req.ERPAssID,
		ERPDomID:            req.ERPDomID,
		ERPEnID:             req.ERPEnID,
		ERPPtID:             req.ERPPtID,
		ERPPtnrID:           req.ERPPtnrID,
		ERPItsID:            req.ERPItsID,
		ERPLocID:            req.ERPLocID,
		ERPStPurcID:         req.ERPStPurcID,
		ERPLicTypeID:        req.ERPLicTypeID,
		ERPEmpDeptID:        req.ERPEmpDeptID,
		ERPEmpRgID:          req.ERPEmpRgID,
		ERPCostCenterID:     req.ERPCostCenterID,
		ERPRefReqdOID:       req.ERPRefReqdOID,
		ERPRefPodOID:        req.ERPRefPodOID,
		ERPRefRcvdOID:       req.ERPRefRcvdOID,
		ERPRefApOID:         req.ERPRefApOID,
		ERPAssbkOID:         req.ERPAssbkOID,
		ERPFabkID:           req.ERPFabkID,
		ERPFamtID:           req.ERPFamtID,
		AcquisitionCost:     req.AcquisitionCost,
		BookValue:           req.BookValue,
		MonthlyDepreciation: req.MonthlyDepreciation,
		ERPMchOID:           req.ERPMchOID,
		ERPMchMetaJSON:      req.ERPMchMetaJSON,
		Notes:               req.Notes,
		IsActive:            opStatus != "RETIRED",
	}, nil
}

func isValidAssetClass(v string) bool {
	switch v {
	case "VEHICLE", "MACHINERY", "IT_DEVICE", "EQUIPMENT", "FURNITURE", "BUILDING":
		return true
	default:
		return false
	}
}

func isValidOperationalStatus(v string) bool {
	switch v {
	case "PENDING_ONBOARDING", "ACTIVE", "IN_USE", "MAINTENANCE", "RETURNED", "RETIRED", "LOST":
		return true
	default:
		return false
	}
}

func isValidConditionStatus(v string) bool {
	switch v {
	case "GOOD", "MINOR_DAMAGE", "MAJOR_DAMAGE", "UNUSABLE":
		return true
	default:
		return false
	}
}

func isValidOutboxEventType(v string) bool {
	switch v {
	case "PR_CREATE", "ASSET_TRANSFER", "ASSET_RETURN", "ASSET_RETIRE":
		return true
	default:
		return false
	}
}

func mapPgError(err error) error {
	var pgErr *pgconn.PgError
	if !errors.As(err, &pgErr) {
		return err
	}
	switch pgErr.Code {
	case "23505":
		return pkg.WrapAppError(http.StatusConflict, "DUPLICATE_ENTRY", "Data aset atau kunci unik (asset_code/qr_code/erp_ass_oid/idempotency_key) sudah terdaftar", err)
	case "23503":
		return pkg.WrapAppError(http.StatusBadRequest, "INVALID_REFERENCE", "Referensi foreign key tidak valid (cek pool_id, custodian_user_id, vehicle_id, atau equipment_id)", err)
	case "23514":
		return pkg.WrapAppError(http.StatusBadRequest, "CONSTRAINT_VIOLATION", "Input melanggar aturan integritas EAM: "+pgErr.ConstraintName, err)
	default:
		return err
	}
}
