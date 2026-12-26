package bkgdoc

import (
	"database/sql"
	"encoding/base64"
	"errors"
	"fmt"
	"net/http"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	qrcode "github.com/skip2/go-qrcode"

	"pool-station/api/internal/middleware"
	"pool-station/api/internal/modules/aud"
	"pool-station/api/internal/pkg"
)

// Handler handles printable hard-copy document payloads & Security QR verification.
type Handler struct {
	pool *pgxpool.Pool
}

// NewHandler creates a new bkgdoc Handler.
func NewHandler(pool *pgxpool.Pool) *Handler {
	return &Handler{pool: pool}
}

type TenantInfo struct {
	Name           string `json:"name"`
	PoolName       string `json:"pool_name"`
	EmergencyPhone string `json:"emergency_phone"`
}

type BookingInfo struct {
	ID                  uuid.UUID `json:"id"`
	BookingCode         string    `json:"booking_code"`
	Status              string    `json:"status"`
	TripPurpose         string    `json:"trip_purpose"`
	Destination         string    `json:"destination"`
	CostCenterCode      string    `json:"cost_center_code,omitempty"`
	StartTime           time.Time `json:"start_time"`
	EndTime             time.Time `json:"end_time"`
	PassengerCount      int       `json:"passenger_count"`
	RequesterName       string    `json:"requester_name"`
	RequesterDepartment string    `json:"requester_department"`
	OverrideReason      string    `json:"override_reason,omitempty"`
}

type VehicleInfo struct {
	PlateNumber          string  `json:"plate_number"`
	BrandModel           string  `json:"brand_model"`
	OwnershipType        string  `json:"ownership_type"`
	LastOdometerKM       int     `json:"last_odometer_km"`
	FleetCardNo          *string `json:"fleet_card_no,omitempty"`
	VendorEmergencyPhone *string `json:"vendor_emergency_phone,omitempty"`
}

type DriverInfo struct {
	DriverMode      string  `json:"driver_mode"`
	FullName        string  `json:"full_name"`
	Phone           string  `json:"phone"`
	SIMNumberMasked string  `json:"sim_number_masked"`
	KTPNumberMasked *string `json:"ktp_number_masked,omitempty"`
	Relation        *string `json:"relation,omitempty"`
}

type ApprovalStepInfo struct {
	StepLabel    string     `json:"step_label"`
	ApproverName string     `json:"approver_name"`
	Decision     string     `json:"decision"`
	DecidedAt    *time.Time `json:"decided_at,omitempty"`
	IsOverride   bool       `json:"is_override"`
}

type PrintDocumentPayload struct {
	DocumentType   string             `json:"document_type"`
	DocumentNumber string             `json:"document_number"`
	PrintedAt      time.Time          `json:"printed_at"`
	PrintedByName  string             `json:"printed_by_name"`
	QRVerifyToken  string             `json:"qr_verify_token"`
	QRImageDataURL string             `json:"qr_image_data_url"`
	Tenant         TenantInfo         `json:"tenant"`
	Booking        BookingInfo        `json:"booking"`
	Vehicle        VehicleInfo        `json:"vehicle"`
	Driver         DriverInfo         `json:"driver"`
	Approvals      []ApprovalStepInfo `json:"approvals"`
}

type VerifyDocumentResult struct {
	Valid          bool      `json:"valid"`
	Reason         string    `json:"reason"`
	BookingID      string    `json:"booking_id,omitempty"`
	BookingCode    string    `json:"booking_code,omitempty"`
	Status         string    `json:"status,omitempty"`
	PlateNumber    string    `json:"plate_number,omitempty"`
	DriverMode     string    `json:"driver_mode,omitempty"`
	DriverName     string    `json:"driver_name,omitempty"`
	Destination    string    `json:"destination,omitempty"`
	PlannedEndTime time.Time `json:"planned_end_time,omitempty"`
}

// GetDocumentPayload handles GET /api/v1/bookings/{id}/documents/payload?type=SURAT_JALAN|GATE_PASS|WAIVER
func (h *Handler) GetDocumentPayload(w http.ResponseWriter, r *http.Request) {
	meta, ok := middleware.GetRequestMeta(r.Context())
	if !ok || meta.TenantID == uuid.Nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
		return
	}

	bookingID, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_ID", "Parameter id booking harus UUID valid")
		return
	}

	docType := strings.ToUpper(strings.TrimSpace(r.URL.Query().Get("type")))
	if docType == "" {
		docType = "SURAT_JALAN"
	}
	var docPrefix string
	switch docType {
	case "SURAT_JALAN":
		docPrefix = "SJ"
	case "GATE_PASS":
		docPrefix = "GP"
	case "WAIVER":
		docPrefix = "WV"
	default:
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_DOCUMENT_TYPE", "Parameter type harus SURAT_JALAN, GATE_PASS, atau WAIVER")
		return
	}

	var payload *PrintDocumentPayload
	err = pkg.WithTenantTx(r.Context(), h.pool, meta.TenantID, func(tx pgx.Tx) error {
		actorName := "System User"
		actorRole := strings.ToUpper(strings.TrimSpace(meta.UserRole))
		if actorRole == "" {
			actorRole = strings.ToUpper(strings.TrimSpace(r.Header.Get("X-User-Role")))
		}
		if meta.UserID != nil && *meta.UserID != uuid.Nil {
			var dbName, dbRole string
			if qErr := tx.QueryRow(r.Context(),
				`SELECT full_name, role::text FROM emp_user WHERE tenant_id = $1 AND id = $2`,
				meta.TenantID, *meta.UserID,
			).Scan(&dbName, &dbRole); qErr == nil {
				actorName = dbName
				actorRole = strings.ToUpper(strings.TrimSpace(dbRole))
			}
		}

		var (
			tenantCode, tenantName, gaPhone                string
			poolName                                       sql.NullString
			bookingCode, status, tripPurpose, driverMode   string
			destination                                    string
			costCenter, gatePassQR, overrideReason         sql.NullString
			passengerCount                                 int
			startTime, endTime                             time.Time
			requesterID                                    uuid.UUID
			requesterName, requesterDept, requesterPhone   string
			requesterSIM                                   sql.NullString
			plateNumber, brand, model, ownershipType       string
			odometerKM                                     int
			fleetCardNo, vendorPhone                       sql.NullString
			driverUserID                                   *uuid.UUID
			intDriverName, intDriverPhone, intDriverSIM    sql.NullString
			extName, extRelation, extPhone, extSim, extKtp sql.NullString
		)

		const queryBooking = `
SELECT
    t.code,
    t.name,
    COALESCE((SELECT eu.phone FROM emp_user eu WHERE eu.tenant_id = b.tenant_id AND eu.role = 'ADMIN_GA' AND eu.status = 'ACTIVE' ORDER BY eu.created_at ASC LIMIT 1), '-'),
    p.name,
    b.booking_code,
    b.status::text,
    b.trip_purpose::text,
    b.driver_mode::text,
    b.destination,
    COALESCE(NULLIF(b.cost_center_code, ''), req.cost_center_code),
    b.gate_pass_qr,
    b.override_reason,
    b.passenger_count,
    b.start_time,
    b.end_time,
    b.requester_id,
    req.full_name,
    COALESCE(req.department, '-'),
    COALESCE(req.phone, '-'),
    req.sim_number,
    v.plate_number,
    v.brand,
    v.model,
    v.ownership_type::text,
    v.current_odometer_km,
    (SELECT fc.card_number FROM flt_fleet_cards fc WHERE fc.tenant_id = b.tenant_id AND fc.vehicle_id = v.id AND fc.is_active = TRUE ORDER BY fc.card_type ASC LIMIT 1),
    rv.emergency_phone,
    du.id,
    du.full_name,
    du.phone,
    du.sim_number,
    b.external_driver_name,
    b.external_driver_relation,
    b.external_driver_phone,
    b.external_driver_license_no,
    b.external_driver_ktp_url
FROM bkg_bookings b
JOIN sys_tenants t ON t.id = b.tenant_id
JOIN emp_user req ON req.id = b.requester_id
JOIN flt_vehicles v ON v.id = b.vehicle_id
LEFT JOIN sys_pools p ON p.id = COALESCE(b.pickup_pool_id, v.current_pool_id)
LEFT JOIN flt_rental_vendors rv ON rv.id = v.vendor_id
LEFT JOIN emp_driver d ON d.id = b.internal_driver_id
LEFT JOIN emp_user du ON du.id = d.user_id
WHERE b.tenant_id = $1 AND b.id = $2`

		if qErr := tx.QueryRow(r.Context(), queryBooking, meta.TenantID, bookingID).Scan(
			&tenantCode, &tenantName, &gaPhone, &poolName,
			&bookingCode, &status, &tripPurpose, &driverMode,
			&destination, &costCenter, &gatePassQR, &overrideReason,
			&passengerCount, &startTime, &endTime,
			&requesterID, &requesterName, &requesterDept, &requesterPhone, &requesterSIM,
			&plateNumber, &brand, &model, &ownershipType, &odometerKM,
			&fleetCardNo, &vendorPhone,
			&driverUserID, &intDriverName, &intDriverPhone, &intDriverSIM,
			&extName, &extRelation, &extPhone, &extSim, &extKtp,
		); qErr != nil {
			if errors.Is(qErr, pgx.ErrNoRows) {
				return pkg.NewAppError(http.StatusNotFound, "BOOKING_NOT_FOUND", "Booking tidak ditemukan")
			}
			return qErr
		}

		if middleware.IsDriverOnly(meta) {
			isOwn := meta.UserID != nil && (requesterID == *meta.UserID || (driverUserID != nil && *driverUserID == *meta.UserID))
			if !isOwn {
				return pkg.NewAppError(http.StatusForbidden, "FORBIDDEN", "Supir hanya dapat melihat dokumen perjalanan untuk penugasan miliknya sendiri")
			}
		}

		// Role & ownership authorization
		isPrivileged := actorRole == "SUPER_ADMIN" || actorRole == "ADMIN_GA" || actorRole == "SECURITY" || actorRole == "APPROVER"
		isRequester := meta.UserID != nil && *meta.UserID == requesterID
		isAssignedDriver := meta.UserID != nil && driverUserID != nil && *meta.UserID == *driverUserID
		if !isPrivileged && !isRequester && !isAssignedDriver {
			return pkg.NewAppError(http.StatusForbidden, "FORBIDDEN", "Anda tidak memiliki hak untuk mencetak dokumen booking ini")
		}

		// Only approved/active/completed bookings may be printed
		switch status {
		case "APPROVED", "CHECKED_OUT", "CHECKED_IN", "COMPLETED":
		default:
			return pkg.NewAppError(
				http.StatusConflict,
				"BOOKING_NOT_PRINTABLE",
				"Dokumen hanya dapat dicetak setelah booking berstatus APPROVED, CHECKED_OUT, CHECKED_IN, atau COMPLETED (status saat ini: "+status+")",
			)
		}

		if docType == "WAIVER" && tripPurpose != "PRIBADI" && driverMode != "EXTERNAL_DRIVER" {
			return pkg.NewAppError(http.StatusConflict, "WAIVER_NOT_APPLICABLE", "Waiver fisik hanya berlaku untuk perjalanan PRIBADI atau EXTERNAL_DRIVER")
		}

		// Approval trail
		approvals := make([]ApprovalStepInfo, 0, 4)
		rows, qErr := tx.Query(r.Context(), `
SELECT
    a.step_order,
    COALESCE(u.full_name, '-'),
    COALESCE(u.role::text, ''),
    a.decision::text,
    a.decided_at
FROM bkg_booking_approvals a
LEFT JOIN emp_user u ON u.id = a.approver_id
WHERE a.tenant_id = $1 AND a.booking_id = $2
ORDER BY a.step_order ASC`, meta.TenantID, bookingID)
		if qErr != nil {
			return qErr
		}
		for rows.Next() {
			var (
				stepOrder int
				appName   string
				appRole   string
				decision  string
				decidedAt sql.NullTime
			)
			if sErr := rows.Scan(&stepOrder, &appName, &appRole, &decision, &decidedAt); sErr != nil {
				rows.Close()
				return sErr
			}
			step := ApprovalStepInfo{
				StepLabel:    fmt.Sprintf("Tahap %d (%s)", stepOrder, appRole),
				ApproverName: appName,
				Decision:     decision,
				IsOverride:   overrideReason.Valid && strings.TrimSpace(overrideReason.String) != "",
			}
			if decidedAt.Valid {
				t := decidedAt.Time
				step.DecidedAt = &t
			}
			approvals = append(approvals, step)
		}
		rows.Close()
		if rErr := rows.Err(); rErr != nil {
			return rErr
		}

		// Resolve driver info with UU PDP masking
		unmaskForWaiver := docType == "WAIVER" && (actorRole == "SUPER_ADMIN" || actorRole == "ADMIN_GA" || isRequester)
		drv := DriverInfo{DriverMode: driverMode}
		switch driverMode {
		case "INTERNAL_DRIVER":
			drv.FullName = fallbackStr(intDriverName.String, "Belum ditetapkan")
			drv.Phone = fallbackStr(intDriverPhone.String, "-")
			drv.SIMNumberMasked = maskIdentifier(intDriverSIM.String, false)
		case "EXTERNAL_DRIVER":
			drv.FullName = fallbackStr(extName.String, "-")
			drv.Phone = fallbackStr(extPhone.String, "-")
			drv.SIMNumberMasked = maskIdentifier(extSim.String, unmaskForWaiver)
			if extRelation.Valid && strings.TrimSpace(extRelation.String) != "" {
				rel := strings.TrimSpace(extRelation.String)
				drv.Relation = &rel
			}
			if extKtp.Valid && strings.TrimSpace(extKtp.String) != "" {
				ktpNote := "Terverifikasi & terenkripsi (UU PDP)"
				drv.KTPNumberMasked = &ktpNote
			}
		default: // SELF or VENDOR_DRIVER
			drv.FullName = requesterName
			drv.Phone = requesterPhone
			drv.SIMNumberMasked = maskIdentifier(requesterSIM.String, unmaskForWaiver)
		}

		qrToken := strings.TrimSpace(gatePassQR.String)
		if qrToken == "" {
			qrToken = bookingCode
		}

		pngBytes, qrErr := qrcode.Encode(qrToken, qrcode.Medium, 220)
		if qrErr != nil {
			return fmt.Errorf("generate qr image: %w", qrErr)
		}
		qrDataURL := "data:image/png;base64," + base64.StdEncoding.EncodeToString(pngBytes)

		now := time.Now().UTC()
		docNumber := fmt.Sprintf("%s/%s/%s", docPrefix, strings.ToUpper(strings.TrimSpace(tenantCode)), bookingCode)

		var fcPtr, vpPtr *string
		if fleetCardNo.Valid && strings.TrimSpace(fleetCardNo.String) != "" {
			v := strings.TrimSpace(fleetCardNo.String)
			fcPtr = &v
		}
		if vendorPhone.Valid && strings.TrimSpace(vendorPhone.String) != "" {
			v := strings.TrimSpace(vendorPhone.String)
			vpPtr = &v
		}

		payload = &PrintDocumentPayload{
			DocumentType:   docType,
			DocumentNumber: docNumber,
			PrintedAt:      now,
			PrintedByName:  actorName,
			QRVerifyToken:  qrToken,
			QRImageDataURL: qrDataURL,
			Tenant: TenantInfo{
				Name:           tenantName,
				PoolName:       fallbackStr(poolName.String, "Pool Utama"),
				EmergencyPhone: fallbackStr(gaPhone, "-"),
			},
			Booking: BookingInfo{
				ID:                  bookingID,
				BookingCode:         bookingCode,
				Status:              status,
				TripPurpose:         tripPurpose,
				Destination:         destination,
				CostCenterCode:      strings.TrimSpace(costCenter.String),
				StartTime:           startTime,
				EndTime:             endTime,
				PassengerCount:      passengerCount,
				RequesterName:       requesterName,
				RequesterDepartment: requesterDept,
				OverrideReason:      strings.TrimSpace(overrideReason.String),
			},
			Vehicle: VehicleInfo{
				PlateNumber:          plateNumber,
				BrandModel:           strings.TrimSpace(brand + " " + model),
				OwnershipType:        ownershipType,
				LastOdometerKM:       odometerKM,
				FleetCardNo:          fcPtr,
				VendorEmergencyPhone: vpPtr,
			},
			Driver:    drv,
			Approvals: approvals,
		}

		auditMeta := map[string]any{
			"doc_type":        docType,
			"document_number": docNumber,
			"booking_code":    bookingCode,
			"printed_by_role": actorRole,
		}
		if err := aud.WriteLog(
			r.Context(), tx,
			aud.NewEntryFromContext(
				r.Context(), "booking", "DOCUMENT_PRINTED", "bkg_bookings", bookingID.String(),
				nil, auditMeta, fmt.Sprintf("Cetak %s (%s)", docType, docNumber),
			),
		); err != nil {
			return err
		}

		return nil
	})
	if err != nil {
		pkg.HandleError(w, err)
		return
	}

	pkg.RespondOK(w, http.StatusOK, "Payload dokumen cetak berhasil dibuat", payload, nil)
}

// VerifyDocumentQR handles GET /api/v1/bookings/documents/verify?qr_token=...
func (h *Handler) VerifyDocumentQR(w http.ResponseWriter, r *http.Request) {
	meta, ok := middleware.GetRequestMeta(r.Context())
	if !ok || meta.TenantID == uuid.Nil {
		pkg.RespondError(w, http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
		return
	}

	qrToken := strings.TrimSpace(r.URL.Query().Get("qr_token"))
	if qrToken == "" {
		pkg.RespondError(w, http.StatusBadRequest, "VALIDATION_ERROR", "Parameter qr_token wajib diisi")
		return
	}

	var result VerifyDocumentResult
	err := pkg.WithTenantTx(r.Context(), h.pool, meta.TenantID, func(tx pgx.Tx) error {
		var (
			bookingID                                    uuid.UUID
			bookingCode, status, plateNumber, driverMode string
			destination, requesterName                   string
			intDriverName, extDriverName                 sql.NullString
			endTime                                      time.Time
		)

		qErr := tx.QueryRow(r.Context(), `
SELECT
    b.id,
    b.booking_code,
    b.status::text,
    v.plate_number,
    b.driver_mode::text,
    b.destination,
    req.full_name,
    du.full_name,
    b.external_driver_name,
    b.end_time
FROM bkg_bookings b
JOIN flt_vehicles v ON v.id = b.vehicle_id
JOIN emp_user req ON req.id = b.requester_id
LEFT JOIN emp_driver d ON d.id = b.internal_driver_id
LEFT JOIN emp_user du ON du.id = d.user_id
WHERE b.tenant_id = $1 AND (b.gate_pass_qr = $2 OR b.booking_code = $2)
LIMIT 1`, meta.TenantID, qrToken).Scan(
			&bookingID, &bookingCode, &status, &plateNumber,
			&driverMode, &destination, &requesterName,
			&intDriverName, &extDriverName, &endTime,
		)
		if qErr != nil {
			if errors.Is(qErr, pgx.ErrNoRows) {
				result = VerifyDocumentResult{
					Valid:  false,
					Reason: "TOKEN_NOT_FOUND",
				}
				return nil
			}
			return qErr
		}

		driverName := requesterName
		if driverMode == "INTERNAL_DRIVER" && intDriverName.Valid && strings.TrimSpace(intDriverName.String) != "" {
			driverName = intDriverName.String
		} else if driverMode == "EXTERNAL_DRIVER" && extDriverName.Valid && strings.TrimSpace(extDriverName.String) != "" {
			driverName = extDriverName.String
		}

		valid := false
		reason := "INVALID_BOOKING_STATUS_" + status
		switch status {
		case "APPROVED":
			valid = true
			reason = "VALID_FOR_CHECKOUT"
		case "CHECKED_OUT":
			valid = true
			reason = "ACTIVE_IN_USE_FOR_CHECKIN"
		}

		result = VerifyDocumentResult{
			Valid:          valid,
			Reason:         reason,
			BookingID:      bookingID.String(),
			BookingCode:    bookingCode,
			Status:         status,
			PlateNumber:    plateNumber,
			DriverMode:     driverMode,
			DriverName:     driverName,
			Destination:    destination,
			PlannedEndTime: endTime,
		}
		return nil
	})
	if err != nil {
		pkg.HandleError(w, err)
		return
	}

	pkg.RespondOK(w, http.StatusOK, "Verifikasi QR dokumen selesai", result, nil)
}

func fallbackStr(v, def string) string {
	if strings.TrimSpace(v) == "" {
		return def
	}
	return strings.TrimSpace(v)
}

func maskIdentifier(raw string, showFull bool) string {
	s := strings.TrimSpace(raw)
	if s == "" {
		return "-"
	}
	if showFull || len(s) <= 4 {
		return s
	}
	if len(s) <= 8 {
		return s[:2] + strings.Repeat("*", len(s)-4) + s[len(s)-2:]
	}
	return s[:4] + strings.Repeat("*", len(s)-6) + s[len(s)-2:]
}
