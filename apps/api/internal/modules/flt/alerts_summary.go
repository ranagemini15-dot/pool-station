package flt

import (
	"fmt"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"pool-station/api/internal/middleware"
	"pool-station/api/internal/pkg"
)

// OverdueVehicleAlert summarizes an OVERDUE vehicle for header & dashboard alert queues.
type OverdueVehicleAlert struct {
	ID          uuid.UUID `json:"id"`
	PlateNumber string    `json:"plate_number"`
	Brand       string    `json:"brand"`
	Model       string    `json:"model"`
}

// CriticalIssueAlert summarizes an OPEN CRITICAL / unsafe-to-drive issue.
type CriticalIssueAlert struct {
	ID              uuid.UUID `json:"id"`
	VehicleID       uuid.UUID `json:"vehicle_id"`
	IssueNumber     string    `json:"issue_number"`
	Title           string    `json:"title"`
	Priority        string    `json:"priority"`
	IsUnsafeToDrive bool      `json:"is_unsafe_to_drive"`
}

// GeofenceAlertSummary summarizes an unacknowledged geofence alert.
type GeofenceAlertSummary struct {
	ID        uuid.UUID `json:"id"`
	AlertType string    `json:"alert_type"`
	Message   string    `json:"message"`
	CreatedAt time.Time `json:"created_at"`
}

// ExpiringDocumentAlert joins flt_vehicle_documents with flt_vehicles to eliminate N+1 requests.
type ExpiringDocumentAlert struct {
	ID          uuid.UUID `json:"id"`
	VehicleID   uuid.UUID `json:"vehicle_id"`
	PlateNumber string    `json:"plate_number"`
	DocType     string    `json:"doc_type"`
	DocNumber   string    `json:"doc_number"`
	ExpiryDate  string    `json:"expiry_date"`
	DaysLeft    int       `json:"days_left"`
}

// AlertsSummaryResponse aggregates header & dashboard operational exceptions in a single call.
type AlertsSummaryResponse struct {
	PendingApprovalsCount int                     `json:"pending_approvals_count"`
	PendingAppealsCount   int                     `json:"pending_appeals_count"`
	CriticalIssuesCount   int                     `json:"critical_issues_count"`
	OverdueVehicles       []OverdueVehicleAlert   `json:"overdue_vehicles"`
	CriticalIssues        []CriticalIssueAlert    `json:"critical_issues"`
	GeofenceAlerts        []GeofenceAlertSummary  `json:"geofence_alerts"`
	ExpiringDocuments     []ExpiringDocumentAlert `json:"expiring_documents"`
}

// GetAlertsSummary handles GET /api/v1/alerts/summary?doc_days=45&pool_id=...
func (h *Handler) GetAlertsSummary(w http.ResponseWriter, r *http.Request) {
	meta, ok := middleware.GetRequestMeta(r.Context())
	if !ok || meta.TenantID == uuid.Nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
		return
	}

	resp := AlertsSummaryResponse{
		OverdueVehicles:   make([]OverdueVehicleAlert, 0),
		CriticalIssues:    make([]CriticalIssueAlert, 0),
		GeofenceAlerts:    make([]GeofenceAlertSummary, 0),
		ExpiringDocuments: make([]ExpiringDocumentAlert, 0),
	}

	// Single-user roles (DRIVER-only / USER-only) receive an empty summary without querying pool-wide alerts.
	if middleware.IsDriverOnly(meta) || middleware.IsUserOnly(meta) {
		pkg.RespondOK(w, http.StatusOK, "Ringkasan peringatan berhasil dimuat", resp, nil)
		return
	}

	docDays := 45
	if raw := strings.TrimSpace(r.URL.Query().Get("doc_days")); raw != "" {
		if n, err := strconv.Atoi(raw); err == nil && n > 0 {
			if n > 365 {
				n = 365
			}
			docDays = n
		}
	}

	var poolFilter *uuid.UUID
	if rawPool := strings.TrimSpace(r.URL.Query().Get("pool_id")); rawPool != "" {
		parsed, err := uuid.Parse(rawPool)
		if err != nil {
			pkg.RespondError(w, http.StatusBadRequest, "INVALID_POOL_ID", "Query parameter pool_id harus berupa UUID valid")
			return
		}
		poolFilter = &parsed
	}

	canViewAppeals := middleware.HasAnyPermission(meta, "booking:dispatch", "driver:manage", "booking:override")
	canViewGeo := middleware.HasAnyPermission(meta, "map:view", "fleet:view")

	err := pkg.WithTenantTx(r.Context(), h.svc.pool, meta.TenantID, func(tx pgx.Tx) error {
		// 1. Pending approvals count (scope-aware)
		bScope, bArgs := middleware.BookingScopeClause(meta, "b", "v", "u", 2)
		bWhere := "b.tenant_id = $1 AND b.status = 'PENDING_APPROVAL'::public.booking_status"
		args := []any{meta.TenantID}
		if bScope != "" {
			bWhere += " AND " + bScope
			args = append(args, bArgs...)
		}
		_ = tx.QueryRow(r.Context(), fmt.Sprintf(`
			SELECT COUNT(*)::int
			FROM bkg_bookings b
			LEFT JOIN flt_vehicles v ON v.id = b.vehicle_id AND v.tenant_id = b.tenant_id
			LEFT JOIN emp_user u ON u.id = b.requester_id AND u.tenant_id = b.tenant_id
			WHERE %s
		`, bWhere), args...).Scan(&resp.PendingApprovalsCount)

		// 2. Pending driver appeals count
		if canViewAppeals {
			_ = tx.QueryRow(r.Context(), `
				SELECT COUNT(*)::int
				FROM ops_driver_acknowledgements
				WHERE tenant_id = $1 AND ack_status = 'APPEALED'
			`, meta.TenantID).Scan(&resp.PendingAppealsCount)
		}

		// 3. Critical / unsafe-to-drive OPEN issues
		_ = tx.QueryRow(r.Context(), `
			SELECT COUNT(*)::int
			FROM ops_issues
			WHERE tenant_id = $1 AND status = 'OPEN' AND (priority = 'CRITICAL' OR is_unsafe_to_drive = TRUE)
		`, meta.TenantID).Scan(&resp.CriticalIssuesCount)
		if rows, qErr := tx.Query(r.Context(), `
			SELECT id, vehicle_id, issue_number, title, priority, is_unsafe_to_drive
			FROM ops_issues
			WHERE tenant_id = $1 AND status = 'OPEN' AND (priority = 'CRITICAL' OR is_unsafe_to_drive = TRUE)
			ORDER BY created_at DESC
			LIMIT 10
		`, meta.TenantID); qErr == nil {
			for rows.Next() {
				var it CriticalIssueAlert
				if sErr := rows.Scan(&it.ID, &it.VehicleID, &it.IssueNumber, &it.Title, &it.Priority, &it.IsUnsafeToDrive); sErr == nil {
					resp.CriticalIssues = append(resp.CriticalIssues, it)
				}
			}
			rows.Close()
		}

		// 4. Vehicle scope base args for OVERDUE vehicles & expiring docs
		vConds := []string{"v.tenant_id = $1", "v.is_active = TRUE"}
		vArgs := []any{meta.TenantID}
		vIdx := 2
		if poolFilter != nil {
			vConds = append(vConds, fmt.Sprintf("v.current_pool_id = $%d", vIdx))
			vArgs = append(vArgs, *poolFilter)
			vIdx++
		}
		if vScope, sArgs := middleware.VehicleScopeClause(meta, "v", vIdx); vScope != "" {
			vConds = append(vConds, vScope)
			vArgs = append(vArgs, sArgs...)
			vIdx += len(sArgs)
		}
		vWhere := strings.Join(vConds, " AND ")

		if rows, qErr := tx.Query(r.Context(), fmt.Sprintf(`
			SELECT v.id, v.plate_number, v.brand, v.model
			FROM flt_vehicles v
			WHERE %s AND v.status = 'OVERDUE'::public.vehicle_status
			ORDER BY v.plate_number ASC
			LIMIT 15
		`, vWhere), vArgs...); qErr == nil {
			for rows.Next() {
				var ov OverdueVehicleAlert
				if sErr := rows.Scan(&ov.ID, &ov.PlateNumber, &ov.Brand, &ov.Model); sErr == nil {
					resp.OverdueVehicles = append(resp.OverdueVehicles, ov)
				}
			}
			rows.Close()
		}

		// 5. Expiring vehicle documents (single JOIN replacing 20+ N+1 HTTP calls)
		docArgs := append(append([]any{}, vArgs...), docDays)
		if rows, qErr := tx.Query(r.Context(), fmt.Sprintf(`
			SELECT
				d.id, d.vehicle_id, v.plate_number, d.doc_type::text,
				COALESCE(d.doc_number, ''),
				TO_CHAR(d.expiry_date, 'YYYY-MM-DD'),
				(d.expiry_date - CURRENT_DATE)::int
			FROM flt_vehicle_documents d
			JOIN flt_vehicles v ON v.id = d.vehicle_id AND v.tenant_id = d.tenant_id
			WHERE %s AND d.expiry_date <= CURRENT_DATE + ($%d * INTERVAL '1 day')
			ORDER BY d.expiry_date ASC, v.plate_number ASC
			LIMIT 50
		`, vWhere, vIdx), docArgs...); qErr == nil {
			for rows.Next() {
				var doc ExpiringDocumentAlert
				if sErr := rows.Scan(&doc.ID, &doc.VehicleID, &doc.PlateNumber, &doc.DocType, &doc.DocNumber, &doc.ExpiryDate, &doc.DaysLeft); sErr == nil {
					resp.ExpiringDocuments = append(resp.ExpiringDocuments, doc)
				}
			}
			rows.Close()
		}

		// 6. Unacknowledged geofence alerts
		if canViewGeo {
			if rows, qErr := tx.Query(r.Context(), `
				SELECT id, alert_type::text, COALESCE(message, ''), created_at
				FROM geo_geofence_alerts
				WHERE tenant_id = $1 AND acknowledged_by IS NULL
				ORDER BY created_at DESC
				LIMIT 5
			`, meta.TenantID); qErr == nil {
				for rows.Next() {
					var ga GeofenceAlertSummary
					if sErr := rows.Scan(&ga.ID, &ga.AlertType, &ga.Message, &ga.CreatedAt); sErr == nil {
						resp.GeofenceAlerts = append(resp.GeofenceAlerts, ga)
					}
				}
				rows.Close()
			}
		}

		return nil
	})
	if err != nil {
		pkg.HandleError(w, err)
		return
	}

	pkg.RespondOK(w, http.StatusOK, "Ringkasan peringatan berhasil dimuat", resp, nil)
}
