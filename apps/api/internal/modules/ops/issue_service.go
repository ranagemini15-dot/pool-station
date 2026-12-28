package ops

import (
	"context"
	"crypto/rand"
	"encoding/hex"
	"fmt"
	"net/http"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"pool-station/api/internal/middleware"
	"pool-station/api/internal/modules/aud"
	"pool-station/api/internal/pkg"
)

// ---------- Issue Triage ----------

func (s *Service) ListIssues(ctx context.Context, f ListIssuesFilter) ([]Issue, pkg.ApiMeta, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.ApiMeta{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	f.Status = strings.ToUpper(strings.TrimSpace(f.Status))
	f.Priority = strings.ToUpper(strings.TrimSpace(f.Priority))
	f.Source = strings.ToUpper(strings.TrimSpace(f.Source))
	f.Page, f.Limit = normalizePagination(f.Page, f.Limit)

	var (
		items []Issue
		total int
	)
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, count, err := s.repo.ListIssues(ctx, tx, meta.TenantID, f)
		if err != nil {
			return err
		}
		items = rows
		total = count
		return nil
	})
	if err != nil {
		return nil, pkg.ApiMeta{}, err
	}
	for i := range items {
		items[i].PhotoURLs = s.signURLs(items[i].PhotoURLs)
	}
	return items, pkg.ApiMeta{Page: f.Page, Limit: f.Limit, Total: total}, nil
}

func (s *Service) GetIssueDetail(ctx context.Context, id uuid.UUID) (*IssueDetail, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var out *IssueDetail
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		it, err := s.repo.GetIssueByID(ctx, tx, meta.TenantID, id, false)
		if err != nil {
			return err
		}
		if it == nil {
			return pkg.NewAppError(http.StatusNotFound, "ISSUE_NOT_FOUND", "Issue kendaraan tidak ditemukan")
		}
		warranties, err := s.repo.ListActiveWarrantiesForVehicle(ctx, tx, meta.TenantID, it.VehicleID)
		if err != nil {
			return err
		}
		out = &IssueDetail{
			Issue:            it,
			ActiveWarranties: warranties,
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	if out != nil && out.Issue != nil {
		out.Issue.PhotoURLs = s.signURLs(out.Issue.PhotoURLs)
	}
	return out, nil
}

func (s *Service) CreateIssue(ctx context.Context, req CreateIssueRequest) (*Issue, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if req.VehicleID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_VEHICLE_ID", "vehicle_id wajib diisi")
	}
	req.Source = strings.ToUpper(strings.TrimSpace(req.Source))
	if !isValidIssueSource(req.Source) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_SOURCE", "source issue tidak valid")
	}
	req.Category = strings.ToUpper(strings.TrimSpace(req.Category))
	req.Title = strings.TrimSpace(req.Title)
	if req.Category == "" || req.Title == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "category dan title wajib diisi")
	}
	req.Priority = strings.ToUpper(strings.TrimSpace(req.Priority))
	if req.Priority == "" {
		req.Priority = "MEDIUM"
	}
	if !isValidIssuePriority(req.Priority) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_PRIORITY", "priority harus LOW, MEDIUM, HIGH, atau CRITICAL")
	}

	if req.Title != "" && len(req.PhotoURLs) > 0 {
		req.PhotoURLs = stripPhotoURLSignatures(req.PhotoURLs)
	}

	var created *Issue
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		issueNo := generateIssueNumber()
		it, err := s.repo.CreateIssue(ctx, tx, meta.TenantID, issueNo, meta.UserID, req)
		if err != nil {
			return mapRefError(err, "Referensi vehicle_id atau booking_id tidak valid")
		}
		if req.IsUnsafeToDrive {
			if err := s.repo.SetVehicleMaintenanceStatus(ctx, tx, meta.TenantID, req.VehicleID, "MAINTENANCE"); err != nil {
				return err
			}
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "ops", "ISSUE_CREATED", "ops_issues", it.ID.String(), nil, it, req.Title)); err != nil {
			return err
		}
		created = it
		return nil
	})
	if err != nil {
		return nil, err
	}
	if created != nil {
		created.PhotoURLs = s.signURLs(created.PhotoURLs)
	}
	return created, nil
}

// DriverVerifyIssue records driver confirmation that a post-WO repair issue has been verified in the field.
func (s *Service) DriverVerifyIssue(ctx context.Context, id uuid.UUID, req DriverVerifyIssueRequest) (*Issue, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil || *meta.UserID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Identitas pengguna wajib diisi")
	}
	note := strings.TrimSpace(req.Note)
	var updated *Issue
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetIssueByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "ISSUE_NOT_FOUND", "Issue kendaraan tidak ditemukan")
		}
		eligible := before.Status == "RESOLVED" || before.Status == "CLOSED"
		if !eligible && before.Status == "IN_WORK_ORDER" && before.WorkOrderID != nil {
			var woStatus string
			if qErr := tx.QueryRow(ctx, `SELECT status::text FROM ops_work_orders WHERE tenant_id = $1 AND id = $2`, meta.TenantID, *before.WorkOrderID).Scan(&woStatus); qErr == nil {
				eligible = woStatus == "COMPLETED" || woStatus == "DONE"
			}
		}
		if !eligible {
			return pkg.NewAppError(http.StatusConflict, "ISSUE_NOT_READY_FOR_VERIFY", "Verifikasi supir hanya untuk issue yang sudah selesai diperbaiki (RESOLVED/CLOSED atau WO selesai).")
		}
		after, err := s.repo.DriverVerifyIssue(ctx, tx, meta.TenantID, id, *meta.UserID, note)
		if err != nil {
			return err
		}
		auditReason := note
		if auditReason == "" {
			auditReason = fmt.Sprintf("Supir memverifikasi hasil perbaikan issue %s", after.IssueNumber)
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "ops", "ISSUE_DRIVER_VERIFIED", "ops_issues", after.ID.String(), before, after, auditReason)); err != nil {
			return err
		}
		updated = after
		return nil
	})
	if err != nil {
		return nil, err
	}
	if updated != nil {
		updated.PhotoURLs = s.signURLs(updated.PhotoURLs)
	}
	return updated, nil
}

func (s *Service) UpdateIssue(ctx context.Context, id uuid.UUID, req UpdateIssueRequest) (*Issue, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var updated *Issue
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetIssueByID(ctx, tx, meta.TenantID, id, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "ISSUE_NOT_FOUND", "Issue kendaraan tidak ditemukan")
		}
		next := *before
		if req.Priority != nil {
			p := strings.ToUpper(strings.TrimSpace(*req.Priority))
			if !isValidIssuePriority(p) {
				return pkg.NewAppError(http.StatusBadRequest, "INVALID_PRIORITY", "priority issue tidak valid")
			}
			next.Priority = p
		}
		if req.Status != nil {
			st := strings.ToUpper(strings.TrimSpace(*req.Status))
			if !isValidIssueStatus(st) {
				return pkg.NewAppError(http.StatusBadRequest, "INVALID_STATUS", "status issue tidak valid")
			}
			next.Status = st
		}
		if req.IsUnsafeToDrive != nil {
			next.IsUnsafeToDrive = *req.IsUnsafeToDrive
		}
		if req.AssignedTo != nil {
			next.AssignedTo = req.AssignedTo
		}
		if req.WorkOrderID != nil {
			next.WorkOrderID = req.WorkOrderID
		}
		if req.ResolutionNotes != nil {
			next.ResolutionNotes = req.ResolutionNotes
		}

		after, err := s.repo.UpdateIssue(ctx, tx, next)
		if err != nil {
			return mapRefError(err, "Referensi work_order_id tidak valid")
		}
		if next.IsUnsafeToDrive {
			if err := s.repo.SetVehicleMaintenanceStatus(ctx, tx, meta.TenantID, after.VehicleID, "MAINTENANCE"); err != nil {
				return err
			}
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "ops", "ISSUE_UPDATED", "ops_issues", id.String(), before, after, deref(req.ResolutionNotes))); err != nil {
			return err
		}
		updated = after
		return nil
	})
	return updated, err
}

func (s *Service) ConvertIssuesToWorkOrder(ctx context.Context, req ConvertIssuesToWorkOrderRequest) (*ConvertIssuesResponse, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header Authorization atau X-User-ID wajib diisi")
	}
	if req.VehicleID == uuid.Nil || len(req.IssueIDs) == 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "vehicle_id dan minimal 1 issue_ids wajib diisi")
	}
	req.OrderType = strings.ToUpper(strings.TrimSpace(req.OrderType))
	switch req.OrderType {
	case "PREVENTIVE", "CORRECTIVE", "VENDOR_SERVICE":
	default:
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_ORDER_TYPE", "order_type harus PREVENTIVE, CORRECTIVE, atau VENDOR_SERVICE")
	}
	req.IssueSummary = strings.TrimSpace(req.IssueSummary)
	if req.IssueSummary == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "issue_summary wajib diisi")
	}

	var resp *ConvertIssuesResponse
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		hasUnsafe := req.IsUnsafeToDrive
		for _, iid := range req.IssueIDs {
			it, err := s.repo.GetIssueByID(ctx, tx, meta.TenantID, iid, true)
			if err != nil {
				return err
			}
			if it == nil {
				return pkg.NewAppError(http.StatusNotFound, "ISSUE_NOT_FOUND", fmt.Sprintf("Issue %s tidak ditemukan", iid.String()))
			}
			if it.VehicleID != req.VehicleID {
				return pkg.NewAppError(http.StatusBadRequest, "ISSUE_VEHICLE_MISMATCH", "Seluruh issue yang digabung harus berasal dari kendaraan (vehicle_id) yang sama")
			}
			if it.IsUnsafeToDrive {
				hasUnsafe = true
			}
		}

		wo, err := s.repo.CreateWorkOrder(ctx, tx, meta.TenantID, *meta.UserID, CreateWorkOrderRequest{
			VehicleID:       req.VehicleID,
			OrderType:       req.OrderType,
			IsUnsafeToDrive: hasUnsafe,
			WorkshopName:    req.WorkshopName,
			IssueSummary:    req.IssueSummary,
			StartTime:       req.StartTime,
			EndTime:         req.EndTime,
		})
		if err != nil {
			return mapRefError(err, "Referensi kendaraan tidak valid")
		}

		updatedIssues, err := s.repo.AttachIssuesToWorkOrder(ctx, tx, meta.TenantID, wo.ID, req.IssueIDs)
		if err != nil {
			return err
		}

		if hasUnsafe {
			if err := s.repo.SetVehicleMaintenanceStatus(ctx, tx, meta.TenantID, req.VehicleID, "MAINTENANCE"); err != nil {
				return err
			}
		}

		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "ops", "ISSUES_CONVERTED_TO_WORK_ORDER", "ops_work_orders", wo.ID.String(), nil, map[string]any{
			"work_order": wo,
			"issue_ids":  req.IssueIDs,
		}, req.IssueSummary)); err != nil {
			return err
		}

		resp = &ConvertIssuesResponse{
			WorkOrder: wo,
			Issues:    updatedIssues,
		}
		return nil
	})
	return resp, err
}

// ---------- Work Order Detail & Line Items ----------

func (s *Service) GetWorkOrderDetail(ctx context.Context, woID uuid.UUID) (*WorkOrderDetail, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var out *WorkOrderDetail
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		wo, err := s.repo.GetWorkOrderForUpdate(ctx, tx, meta.TenantID, woID)
		if err != nil {
			return err
		}
		if wo == nil {
			return pkg.NewAppError(http.StatusNotFound, "WORK_ORDER_NOT_FOUND", "Work Order tidak ditemukan")
		}
		items, err := s.repo.ListWorkOrderItems(ctx, tx, meta.TenantID, woID)
		if err != nil {
			return err
		}
		warranties, err := s.repo.ListActiveWarrantiesForVehicle(ctx, tx, meta.TenantID, wo.VehicleID)
		if err != nil {
			return err
		}
		out = &WorkOrderDetail{
			WorkOrder:        wo,
			Items:            items,
			ActiveWarranties: warranties,
		}
		return nil
	})
	if err != nil {
		return nil, err
	}
	return out, nil
}

func (s *Service) ListWorkOrderItems(ctx context.Context, woID uuid.UUID) ([]WorkOrderItem, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	var out []WorkOrderItem
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		rows, err := s.repo.ListWorkOrderItems(ctx, tx, meta.TenantID, woID)
		if err != nil {
			return err
		}
		out = rows
		return nil
	})
	if err != nil {
		return nil, err
	}
	return out, nil
}

func (s *Service) CreateWorkOrderItem(ctx context.Context, woID uuid.UUID, req WorkOrderItemRequest) (*WorkOrderItem, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	req.ItemType = strings.ToUpper(strings.TrimSpace(req.ItemType))
	req.Description = strings.TrimSpace(req.Description)
	if !isValidWOItemType(req.ItemType) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_ITEM_TYPE", "item_type harus LABOR, PART, SUBLET, FEE, atau DISCOUNT")
	}
	if req.Description == "" || req.Qty <= 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "description wajib diisi dan qty harus > 0")
	}
	subtotal := computeWOItemSubtotal(req.ItemType, req.Qty, req.UnitCost, req.TaxAmount)

	var created *WorkOrderItem
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		item, err := s.repo.CreateWorkOrderItem(ctx, tx, meta.TenantID, woID, req, subtotal)
		if err != nil {
			return mapRefError(err, "Referensi work_order_id, part_id, atau warranty_id tidak valid")
		}
		if err := s.repo.RecalculateWorkOrderTotals(ctx, tx, meta.TenantID, woID); err != nil {
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "ops", "WORK_ORDER_ITEM_CREATED", "ops_work_order_items", item.ID.String(), nil, item, req.Description)); err != nil {
			return err
		}
		created = item
		return nil
	})
	return created, err
}

func (s *Service) UpdateWorkOrderItem(ctx context.Context, woID, itemID uuid.UUID, req WorkOrderItemRequest) (*WorkOrderItem, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	req.ItemType = strings.ToUpper(strings.TrimSpace(req.ItemType))
	req.Description = strings.TrimSpace(req.Description)
	if !isValidWOItemType(req.ItemType) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_ITEM_TYPE", "item_type harus LABOR, PART, SUBLET, FEE, atau DISCOUNT")
	}
	if req.Description == "" || req.Qty <= 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "VALIDATION_ERROR", "description wajib diisi dan qty harus > 0")
	}

	var updated *WorkOrderItem
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetWorkOrderItemByID(ctx, tx, meta.TenantID, woID, itemID, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "WORK_ORDER_ITEM_NOT_FOUND", "Item Work Order tidak ditemukan")
		}
		next := *before
		next.ItemType = req.ItemType
		next.PartID = req.PartID
		next.Description = req.Description
		next.Qty = req.Qty
		next.UnitCost = req.UnitCost
		next.TaxAmount = req.TaxAmount
		next.Subtotal = computeWOItemSubtotal(req.ItemType, req.Qty, req.UnitCost, req.TaxAmount)
		next.WarrantyID = req.WarrantyID
		next.WarrantyClaimed = req.WarrantyClaimed

		after, err := s.repo.UpdateWorkOrderItem(ctx, tx, next)
		if err != nil {
			return mapRefError(err, "Referensi part_id atau warranty_id tidak valid")
		}
		if err := s.repo.RecalculateWorkOrderTotals(ctx, tx, meta.TenantID, woID); err != nil {
			return err
		}
		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "ops", "WORK_ORDER_ITEM_UPDATED", "ops_work_order_items", itemID.String(), before, after, "")); err != nil {
			return err
		}
		updated = after
		return nil
	})
	return updated, err
}

func (s *Service) DeleteWorkOrderItem(ctx context.Context, woID, itemID uuid.UUID) error {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	return pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetWorkOrderItemByID(ctx, tx, meta.TenantID, woID, itemID, true)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "WORK_ORDER_ITEM_NOT_FOUND", "Item Work Order tidak ditemukan")
		}
		if err := s.repo.DeleteWorkOrderItem(ctx, tx, meta.TenantID, woID, itemID); err != nil {
			return err
		}
		if err := s.repo.RecalculateWorkOrderTotals(ctx, tx, meta.TenantID, woID); err != nil {
			return err
		}
		return aud.WriteLog(ctx, tx, aud.NewEntryFromContext(ctx, "ops", "WORK_ORDER_ITEM_DELETED", "ops_work_order_items", itemID.String(), before, nil, ""))
	})
}

func computeWOItemSubtotal(itemType string, qty, unitCost, taxAmount float64) float64 {
	raw := qty*unitCost + taxAmount
	if itemType == "DISCOUNT" && raw > 0 {
		return -raw
	}
	return raw
}

func isValidIssueSource(s string) bool {
	switch s {
	case "INSPECTION", "MOBILE", "WEB", "DTC", "RECALL", "DRIVER_REPORT":
		return true
	default:
		return false
	}
}

func isValidIssuePriority(s string) bool {
	switch s {
	case "LOW", "MEDIUM", "HIGH", "CRITICAL":
		return true
	default:
		return false
	}
}

func isValidIssueStatus(s string) bool {
	switch s {
	case "OPEN", "TRIAGED", "IN_WORK_ORDER", "RESOLVED", "CLOSED", "WONT_FIX":
		return true
	default:
		return false
	}
}

func isValidWOItemType(s string) bool {
	switch s {
	case "LABOR", "PART", "SUBLET", "FEE", "DISCOUNT":
		return true
	default:
		return false
	}
}

func generateIssueNumber() string {
	b := make([]byte, 2)
	_, _ = rand.Read(b)
	return fmt.Sprintf("ISS-%s-%s", time.Now().UTC().Format("20060102"), strings.ToUpper(hex.EncodeToString(b)))
}
