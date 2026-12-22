package bkg

import (
	"context"
	"crypto/rand"
	"encoding/hex"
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

// Service implements business rules and 3-way conflict detection for bookings.
type Service struct {
	pool *pgxpool.Pool
	repo *Repository
}

// NewService creates a new booking Service.
func NewService(pool *pgxpool.Pool, repo *Repository) *Service {
	return &Service{
		pool: pool,
		repo: repo,
	}
}

// CreateBooking validates rules, enforces 3-way conflict checks, persists booking, and writes audit log.
func (s *Service) CreateBooking(ctx context.Context, req CreateBookingRequest) (*Booking, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi untuk membuat booking")
	}

	// Normalize & validate request fields.
	if req.VehicleID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_VEHICLE_ID", "vehicle_id wajib diisi")
	}
	req.Destination = strings.TrimSpace(req.Destination)
	if req.Destination == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_DESTINATION", "destination wajib diisi")
	}
	if req.StartTime.IsZero() || req.EndTime.IsZero() || !req.EndTime.After(req.StartTime) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TIME_RANGE", "end_time harus lebih besar dari start_time")
	}

	driverMode := strings.ToUpper(strings.TrimSpace(req.DriverMode))
	if driverMode == "" {
		driverMode = "SELF"
	}
	switch driverMode {
	case "SELF", "INTERNAL_DRIVER", "EXTERNAL_DRIVER", "VENDOR_DRIVER":
	default:
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_DRIVER_MODE", "driver_mode harus salah satu dari SELF, INTERNAL_DRIVER, EXTERNAL_DRIVER, atau VENDOR_DRIVER")
	}

	tripPurpose := strings.ToUpper(strings.TrimSpace(req.TripPurpose))
	if tripPurpose == "" {
		tripPurpose = "OPERASIONAL"
	}
	switch tripPurpose {
	case "OPERASIONAL", "PRIBADI":
	default:
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TRIP_PURPOSE", "trip_purpose harus OPERASIONAL atau PRIBADI")
	}

	if req.PassengerCount == 0 {
		req.PassengerCount = 1
	}
	if req.PassengerCount < 0 {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_PASSENGER_COUNT", "passenger_count harus lebih dari 0")
	}

	if driverMode == "INTERNAL_DRIVER" && (req.InternalDriverID == nil || *req.InternalDriverID == uuid.Nil) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INTERNAL_DRIVER_REQUIRED", "internal_driver_id wajib diisi jika driver_mode = INTERNAL_DRIVER")
	}
	if driverMode != "INTERNAL_DRIVER" {
		req.InternalDriverID = nil
	}

	if driverMode == "EXTERNAL_DRIVER" {
		if req.ExternalDriver != nil {
			req.ExternalDriverName = trimValPtr(req.ExternalDriver.Name)
			req.ExternalDriverRelation = trimValPtr(req.ExternalDriver.Relation)
			req.ExternalDriverPhone = trimValPtr(req.ExternalDriver.Phone)
			req.ExternalDriverLicenseNo = trimValPtr(req.ExternalDriver.LicenseNo)
			req.ExternalDriverLicenseExpiry = trimValPtr(req.ExternalDriver.LicenseExpiry)
			req.ExternalDriverKTPURL = trimValPtr(req.ExternalDriver.KTPURL)
			req.ExternalDriverSIMURL = trimValPtr(req.ExternalDriver.SIMURL)
			req.WaiverAccepted = req.ExternalDriver.WaiverAccepted
		}

		if isBlankPtr(req.ExternalDriverName) ||
			isBlankPtr(req.ExternalDriverRelation) ||
			isBlankPtr(req.ExternalDriverPhone) ||
			isBlankPtr(req.ExternalDriverLicenseNo) ||
			isBlankPtr(req.ExternalDriverLicenseExpiry) ||
			isBlankPtr(req.ExternalDriverKTPURL) ||
			isBlankPtr(req.ExternalDriverSIMURL) ||
			!req.WaiverAccepted {
			return nil, pkg.NewAppError(
				http.StatusBadRequest,
				"EXTERNAL_DRIVER_INCOMPLETE",
				"Untuk EXTERNAL_DRIVER, wajib mengisi name, relation, phone, license_no, license_expiry, ktp_url, sim_url, dan waiver_accepted = true",
			)
		}
		if _, err := time.Parse("2006-01-02", strings.TrimSpace(*req.ExternalDriverLicenseExpiry)); err != nil {
			return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_LICENSE_EXPIRY", "license_expiry harus berformat YYYY-MM-DD")
		}
	}

	if req.IsEmergency {
		if isBlankPtr(req.OverrideReason) {
			return nil, pkg.NewAppError(http.StatusBadRequest, "OVERRIDE_REASON_REQUIRED", "override_reason wajib diisi untuk booking darurat (break-glass)")
		}
		if !middleware.HasRole(meta, "SUPER_ADMIN", "ADMIN_GA") {
			return nil, pkg.NewAppError(http.StatusForbidden, "FORBIDDEN", "Hanya SUPER_ADMIN atau ADMIN_GA yang dapat membuat booking darurat")
		}
	}

	var created *Booking
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		// 1. Read tenant policy for buffer, SLA, retention, and global toggles.
		policy, err := s.repo.GetTenantPolicy(ctx, tx, meta.TenantID)
		if err != nil {
			return err
		}
		blockedEnd := req.EndTime.Add(time.Duration(policy.DefaultBufferMinutes) * time.Minute)

		// 2. Verify requester exists in emp_user.
		requester, err := s.repo.GetUser(ctx, tx, meta.TenantID, *meta.UserID)
		if err != nil {
			return err
		}
		if requester == nil {
			return pkg.NewAppError(http.StatusNotFound, "USER_NOT_FOUND", "User pemohon tidak ditemukan pada tenant ini")
		}
		if requester.Status != "ACTIVE" {
			return pkg.NewAppError(http.StatusForbidden, "USER_NOT_ACTIVE", fmt.Sprintf("Akun pemohon berstatus %s dan tidak dapat mengajukan booking", requester.Status))
		}
		costCenter := req.CostCenterCode
		if isBlankPtr(costCenter) && requester.CostCenterCode != nil {
			costCenter = requester.CostCenterCode
		}

		// 3. Validate vehicle availability and trip/driver policies.
		vehicle, err := s.repo.GetVehicle(ctx, tx, meta.TenantID, req.VehicleID)
		if err != nil {
			return err
		}
		if vehicle == nil {
			return pkg.NewAppError(http.StatusNotFound, "VEHICLE_NOT_FOUND", "Kendaraan tidak ditemukan pada tenant ini")
		}
		if err := validateVehicleEligibility(vehicle, policy, tripPurpose, driverMode); err != nil {
			return err
		}

		pickupPoolID := req.PickupPoolID
		if pickupPoolID == nil {
			pickupPoolID = vehicle.CurrentPoolID
		}
		returnPoolID := req.ReturnPoolID
		if returnPoolID == nil {
			returnPoolID = vehicle.CurrentPoolID
		}

		// 4. Anti-bentrok #1: Work Order / Maintenance overlap check.
		woConflict, err := s.repo.HasWorkOrderConflict(ctx, tx, meta.TenantID, req.VehicleID, req.StartTime, blockedEnd)
		if err != nil {
			return err
		}
		if woConflict {
			return pkg.NewAppError(
				http.StatusConflict,
				"BOOKING_CONFLICT_MAINTENANCE",
				"Kendaraan sedang terjadwal maintenance/work order pada rentang waktu tersebut",
			)
		}

		// 5. Anti-bentrok #2: HRIS Driver schedule check (only for INTERNAL_DRIVER).
		if driverMode == "INTERNAL_DRIVER" {
			exists, available, err := s.repo.DriverExistsAndAvailable(ctx, tx, meta.TenantID, *req.InternalDriverID)
			if err != nil {
				return err
			}
			if !exists {
				return pkg.NewAppError(http.StatusNotFound, "DRIVER_NOT_FOUND", "Supir internal tidak ditemukan pada tenant ini")
			}
			if !available {
				return pkg.NewAppError(http.StatusConflict, "DRIVER_UNAVAILABLE", "Supir internal sedang tidak tersedia")
			}

			hasShift, hasAbsence, err := s.repo.CheckDriverSchedule(ctx, tx, meta.TenantID, *req.InternalDriverID, req.StartTime, req.EndTime)
			if err != nil {
				return err
			}
			if !hasShift || hasAbsence {
				return pkg.NewAppError(
					http.StatusConflict,
					"BOOKING_CONFLICT_DRIVER_SCHEDULE",
					"Jadwal supir HRIS tidak memenuhi syarat (tidak berada dalam SHIFT penuh atau beririsan dengan LEAVE/SICK/PERMIT/OFF)",
				)
			}

			driverConflict, err := s.repo.HasActiveDriverBookingConflict(ctx, tx, meta.TenantID, *req.InternalDriverID, req.StartTime, blockedEnd, nil)
			if err != nil {
				return err
			}
			if driverConflict {
				return pkg.NewAppError(
					http.StatusConflict,
					"BOOKING_CONFLICT_DRIVER",
					fmt.Sprintf("Supir internal sudah terpakai pada rentang waktu tersebut (termasuk buffer %d menit).", policy.DefaultBufferMinutes),
				)
			}
		}

		// 6. Anti-bentrok #3: Vehicle overlap check against active bookings (also enforced by DB exclusion constraint).
		vehicleConflict, err := s.repo.HasActiveVehicleBookingConflict(ctx, tx, meta.TenantID, req.VehicleID, req.StartTime, blockedEnd, nil)
		if err != nil {
			return err
		}
		if vehicleConflict {
			return pkg.NewAppError(
				http.StatusConflict,
				"BOOKING_CONFLICT_VEHICLE",
				fmt.Sprintf("Kendaraan sudah terpakai pada rentang waktu tersebut (termasuk buffer %d menit).", policy.DefaultBufferMinutes),
			)
		}

		// 7. Compute external driver compliance timestamps.
		var waiverAcceptedAt *time.Time
		var piiExpiresAt *time.Time
		if driverMode == "EXTERNAL_DRIVER" {
			now := time.Now().UTC()
			waiverAcceptedAt = &now
			exp := req.EndTime.UTC().AddDate(0, 0, policy.PIIRetentionDays)
			piiExpiresAt = &exp
		}

		bookingCode := generateBookingCode(req.StartTime)
		status := "PENDING_APPROVAL"
		var overrideBy *uuid.UUID
		var gatePassQR *string
		if req.IsEmergency {
			status = "APPROVED"
			overrideBy = meta.UserID
			qr := generateGatePassQR(bookingCode)
			gatePassQR = &qr
		}

		params := CreateBookingParams{
			TenantID:                    meta.TenantID,
			BookingCode:                 bookingCode,
			RequesterID:                 *meta.UserID,
			VehicleID:                   req.VehicleID,
			DriverMode:                  driverMode,
			InternalDriverID:            req.InternalDriverID,
			TripPurpose:                 tripPurpose,
			CostCenterCode:              trimPtr(costCenter),
			PickupPoolID:                pickupPoolID,
			ReturnPoolID:                returnPoolID,
			Destination:                 req.Destination,
			PassengerCount:              req.PassengerCount,
			Notes:                       trimPtr(req.Notes),
			StartTime:                   req.StartTime,
			EndTime:                     req.EndTime,
			BlockedEnd:                  blockedEnd,
			ParentBookingID:             req.ParentBookingID,
			RecurrenceRule:              trimPtr(req.RecurrenceRule),
			IsEmergency:                 req.IsEmergency,
			OverrideReason:              trimPtr(req.OverrideReason),
			OverrideBy:                  overrideBy,
			GatePassQR:                  gatePassQR,
			ExternalDriverName:          trimPtr(req.ExternalDriverName),
			ExternalDriverRelation:      trimPtr(req.ExternalDriverRelation),
			ExternalDriverPhone:         trimPtr(req.ExternalDriverPhone),
			ExternalDriverLicenseNo:     trimPtr(req.ExternalDriverLicenseNo),
			ExternalDriverLicenseExpiry: trimPtr(req.ExternalDriverLicenseExpiry),
			ExternalDriverKTPURL:        trimPtr(req.ExternalDriverKTPURL),
			ExternalDriverSIMURL:        trimPtr(req.ExternalDriverSIMURL),
			PIIExpiresAt:                piiExpiresAt,
			WaiverAcceptedAt:            waiverAcceptedAt,
			Status:                      status,
		}

		booking, err := s.repo.CreateBooking(ctx, tx, params)
		if err != nil {
			return mapPgError(err)
		}

		// Create initial PENDING approval step unless emergency auto-approved.
		if !req.IsEmergency {
			var approverID *uuid.UUID
			if requester.DelegateApproverID != nil {
				approverID = requester.DelegateApproverID
			} else if requester.SupervisorID != nil {
				approverID = requester.SupervisorID
			}
			if approverID != nil {
				slaDue := time.Now().UTC().Add(time.Duration(policy.ApprovalSLAHours) * time.Hour)
				if err := s.repo.CreateInitialApproval(ctx, tx, meta.TenantID, booking.ID, *approverID, slaDue); err != nil {
					return err
				}
			}
		}

		// 8. Append-only audit log inside the same transaction.
		action := "BOOKING_CREATED"
		reason := derefString(req.Notes)
		if req.IsEmergency {
			action = "BOOKING_EMERGENCY_CREATED"
			reason = derefString(req.OverrideReason)
		}
		auditEntry := aud.NewEntryFromContext(
			ctx,
			"bkg",
			action,
			"bkg_bookings",
			booking.ID.String(),
			nil,
			booking,
			reason,
		)
		if err := aud.WriteLog(ctx, tx, auditEntry); err != nil {
			return err
		}

		created = booking
		return nil
	})
	if err != nil {
		return nil, err
	}

	return created, nil
}

// ListBookings returns bookings filtered by optional query criteria within the tenant scope.
func (s *Service) ListBookings(ctx context.Context, filter ListBookingsFilter) ([]Booking, pkg.ApiMeta, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.ApiMeta{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}

	if filter.Status != "" {
		filter.Status = strings.ToUpper(strings.TrimSpace(filter.Status))
		switch filter.Status {
		case "DRAFT", "PENDING_APPROVAL", "APPROVED", "REJECTED",
			"CHECKED_OUT", "CHECKED_IN", "COMPLETED", "CANCELLED", "AUTO_RELEASED":
		default:
			return nil, pkg.ApiMeta{}, pkg.NewAppError(http.StatusBadRequest, "INVALID_STATUS", "Nilai filter status booking tidak valid")
		}
	}

	page := filter.Page
	if page <= 0 {
		page = 1
	}
	limit := filter.Limit
	if limit <= 0 {
		limit = 20
	} else if limit > 200 {
		limit = 200
	}
	filter.Page = page
	filter.Limit = limit

	var (
		results []Booking
		total   int
	)
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		items, count, err := s.repo.ListBookings(ctx, tx, meta.TenantID, filter)
		if err != nil {
			return err
		}
		results = items
		total = count
		return nil
	})
	if err != nil {
		return nil, pkg.ApiMeta{}, err
	}

	return results, pkg.ApiMeta{Page: page, Limit: limit, Total: total}, nil
}

// ApproveBooking approves or rejects a PENDING_APPROVAL booking and writes audit & approval records.
func (s *Service) ApproveBooking(ctx context.Context, bookingID uuid.UUID, req ApproveBookingRequest) (*ApproveBookingResponse, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi untuk memproses approval")
	}

	decision := strings.ToUpper(strings.TrimSpace(req.Decision))
	if decision != "APPROVED" && decision != "REJECTED" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_DECISION", "decision harus APPROVED atau REJECTED")
	}

	var resp *ApproveBookingResponse
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetBookingForUpdate(ctx, tx, meta.TenantID, bookingID)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "BOOKING_NOT_FOUND", "Booking tidak ditemukan")
		}
		if before.Status != "PENDING_APPROVAL" {
			return pkg.NewAppError(http.StatusConflict, "INVALID_BOOKING_STATUS", fmt.Sprintf("Booking dengan status %s tidak dapat diproses approval", before.Status))
		}

		approver, err := s.repo.GetUser(ctx, tx, meta.TenantID, *meta.UserID)
		if err != nil {
			return err
		}
		if approver == nil {
			return pkg.NewAppError(http.StatusNotFound, "USER_NOT_FOUND", "User approver tidak ditemukan pada tenant ini")
		}

		// Check active Plt/Acting delegation metadata if a pending approver step exists.
		var actingForID *uuid.UUID
		pendingApproverID, err := s.repo.GetPendingApproverID(ctx, tx, meta.TenantID, bookingID)
		if err != nil {
			return err
		}
		if pendingApproverID != nil && *pendingApproverID != *meta.UserID {
			if middleware.CanApproveFor(meta, *pendingApproverID) {
				actingForID = pendingApproverID
			} else if !middleware.HasRole(meta, "SUPER_ADMIN", "ADMIN_GA") {
				return pkg.NewAppError(http.StatusForbidden, "APPROVAL_FORBIDDEN", "Anda bukan approver atau delegasi Plt aktif untuk booking ini")
			}
		}

		var gatePassQR *string
		if decision == "APPROVED" {
			policy, err := s.repo.GetTenantPolicy(ctx, tx, meta.TenantID)
			if err != nil {
				return err
			}
			vehicle, err := s.repo.GetVehicle(ctx, tx, meta.TenantID, before.VehicleID)
			if err != nil {
				return err
			}
			if vehicle == nil {
				return pkg.NewAppError(http.StatusNotFound, "VEHICLE_NOT_FOUND", "Kendaraan tidak ditemukan")
			}
			if err := validateVehicleEligibility(vehicle, policy, before.TripPurpose, before.DriverMode); err != nil {
				return err
			}

			woConflict, err := s.repo.HasWorkOrderConflictByRange(ctx, tx, meta.TenantID, before.VehicleID, before.BlockedRange)
			if err != nil {
				return err
			}
			if woConflict {
				return pkg.NewAppError(
					http.StatusConflict,
					"BOOKING_CONFLICT_MAINTENANCE",
					"Kendaraan sedang terjadwal maintenance/work order pada rentang waktu booking ini",
				)
			}

			if before.DriverMode == "INTERNAL_DRIVER" && before.InternalDriverID != nil {
				hasShift, hasAbsence, err := s.repo.CheckDriverSchedule(ctx, tx, meta.TenantID, *before.InternalDriverID, before.StartTime, before.EndTime)
				if err != nil {
					return err
				}
				if !hasShift || hasAbsence {
					return pkg.NewAppError(
						http.StatusConflict,
						"BOOKING_CONFLICT_DRIVER_SCHEDULE",
						"Jadwal supir HRIS tidak lagi memenuhi syarat untuk rentang waktu booking ini",
					)
				}
			}

			qr := generateGatePassQR(before.BookingCode)
			gatePassQR = &qr
		}

		after, err := s.repo.UpdateBookingStatus(ctx, tx, meta.TenantID, bookingID, decision, gatePassQR)
		if err != nil {
			return mapPgError(err)
		}

		approval, err := s.repo.RecordApprovalDecision(ctx, tx, meta.TenantID, bookingID, *meta.UserID, decision, req.Comment)
		if err != nil {
			return err
		}

		action := "BOOKING_APPROVED"
		if decision == "REJECTED" {
			action = "BOOKING_REJECTED"
		}
		auditReason := req.Comment
		if actingForID != nil {
			if auditReason != "" {
				auditReason += " "
			}
			auditReason += "(Plt/Acting atas delegasi dari " + actingForID.String() + ")"
		}
		auditEntry := aud.NewEntryFromContext(
			ctx,
			"bkg",
			action,
			"bkg_bookings",
			after.ID.String(),
			before,
			after,
			auditReason,
		)
		if err := aud.WriteLog(ctx, tx, auditEntry); err != nil {
			return err
		}

		resp = &ApproveBookingResponse{
			Booking:  after,
			Approval: approval,
		}
		return nil
	})
	if err != nil {
		return nil, err
	}

	return resp, nil
}

// CancelBooking cancels a booking only if it has not yet reached CHECKED_OUT or later states.
func (s *Service) CancelBooking(ctx context.Context, bookingID uuid.UUID, req CancelBookingRequest) (*Booking, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi untuk membatalkan booking")
	}

	var updated *Booking
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetBookingForUpdate(ctx, tx, meta.TenantID, bookingID)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "BOOKING_NOT_FOUND", "Booking tidak ditemukan")
		}

		switch before.Status {
		case "DRAFT", "PENDING_APPROVAL", "APPROVED":
		default:
			return pkg.NewAppError(
				http.StatusConflict,
				"BOOKING_CANNOT_CANCEL",
				fmt.Sprintf("Booking dengan status %s tidak dapat dibatalkan (hanya sebelum CHECKED_OUT)", before.Status),
			)
		}

		after, err := s.repo.UpdateBookingStatus(ctx, tx, meta.TenantID, bookingID, "CANCELLED", nil)
		if err != nil {
			return err
		}

		auditEntry := aud.NewEntryFromContext(
			ctx,
			"bkg",
			"BOOKING_CANCELLED",
			"bkg_bookings",
			after.ID.String(),
			before,
			after,
			req.Reason,
		)
		if err := aud.WriteLog(ctx, tx, auditEntry); err != nil {
			return err
		}

		updated = after
		return nil
	})
	if err != nil {
		return nil, err
	}

	return updated, nil
}

// ReassignVehicle replaces the booking's vehicle, records bkg_booking_vehicle_history, and writes audit log.
func (s *Service) ReassignVehicle(ctx context.Context, bookingID uuid.UUID, req ReassignVehicleRequest) (*ReassignVehicleResponse, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi untuk mengganti kendaraan")
	}

	if req.NewVehicleID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_VEHICLE_ID", "new_vehicle_id wajib diisi")
	}
	req.Reason = strings.TrimSpace(req.Reason)
	if req.Reason == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "REASON_REQUIRED", "reason wajib diisi saat mengganti kendaraan")
	}

	var resp *ReassignVehicleResponse
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetBookingForUpdate(ctx, tx, meta.TenantID, bookingID)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "BOOKING_NOT_FOUND", "Booking tidak ditemukan")
		}

		switch before.Status {
		case "COMPLETED", "CANCELLED", "REJECTED", "AUTO_RELEASED":
			return pkg.NewAppError(
				http.StatusConflict,
				"INVALID_BOOKING_STATUS",
				fmt.Sprintf("Booking dengan status %s tidak dapat diganti kendaraannya", before.Status),
			)
		}

		if before.VehicleID == req.NewVehicleID {
			return pkg.NewAppError(http.StatusBadRequest, "SAME_VEHICLE", "new_vehicle_id sama dengan kendaraan saat ini")
		}

		actor, err := s.repo.GetUser(ctx, tx, meta.TenantID, *meta.UserID)
		if err != nil {
			return err
		}
		if actor == nil {
			return pkg.NewAppError(http.StatusNotFound, "USER_NOT_FOUND", "User pengubah tidak ditemukan pada tenant ini")
		}

		policy, err := s.repo.GetTenantPolicy(ctx, tx, meta.TenantID)
		if err != nil {
			return err
		}
		newVehicle, err := s.repo.GetVehicle(ctx, tx, meta.TenantID, req.NewVehicleID)
		if err != nil {
			return err
		}
		if newVehicle == nil {
			return pkg.NewAppError(http.StatusNotFound, "VEHICLE_NOT_FOUND", "Kendaraan pengganti tidak ditemukan pada tenant ini")
		}
		if err := validateVehicleEligibility(newVehicle, policy, before.TripPurpose, before.DriverMode); err != nil {
			return err
		}

		woConflict, err := s.repo.HasWorkOrderConflictByRange(ctx, tx, meta.TenantID, req.NewVehicleID, before.BlockedRange)
		if err != nil {
			return err
		}
		if woConflict {
			return pkg.NewAppError(
				http.StatusConflict,
				"BOOKING_CONFLICT_MAINTENANCE",
				"Kendaraan pengganti sedang terjadwal maintenance/work order pada rentang waktu booking ini",
			)
		}

		vehicleConflict, err := s.repo.HasActiveVehicleBookingConflictByRange(ctx, tx, meta.TenantID, req.NewVehicleID, before.BlockedRange, &bookingID)
		if err != nil {
			return err
		}
		if vehicleConflict {
			return pkg.NewAppError(
				http.StatusConflict,
				"BOOKING_CONFLICT_VEHICLE",
				"Kendaraan pengganti sudah memiliki booking aktif yang bentrok pada rentang waktu tersebut",
			)
		}

		after, err := s.repo.UpdateBookingVehicle(ctx, tx, meta.TenantID, bookingID, req.NewVehicleID)
		if err != nil {
			return mapPgError(err)
		}

		history, err := s.repo.InsertVehicleHistory(ctx, tx, meta.TenantID, bookingID, before.VehicleID, req.NewVehicleID, req.Reason, *meta.UserID)
		if err != nil {
			return err
		}

		auditEntry := aud.NewEntryFromContext(
			ctx,
			"bkg",
			"BOOKING_VEHICLE_REASSIGNED",
			"bkg_bookings",
			after.ID.String(),
			before,
			after,
			req.Reason,
		)
		if err := aud.WriteLog(ctx, tx, auditEntry); err != nil {
			return err
		}

		resp = &ReassignVehicleResponse{
			Booking: after,
			History: history,
		}
		return nil
	})
	if err != nil {
		return nil, err
	}

	return resp, nil
}

func validateVehicleEligibility(v *VehicleInfo, policy TenantPolicy, tripPurpose, driverMode string) error {
	if !v.IsActive {
		return pkg.NewAppError(http.StatusBadRequest, "VEHICLE_INACTIVE", "Kendaraan sudah tidak aktif")
	}
	if v.Status == "MAINTENANCE" || v.Status == "OUT_OF_SERVICE" {
		return pkg.NewAppError(
			http.StatusConflict,
			"VEHICLE_UNAVAILABLE",
			fmt.Sprintf("Kendaraan tidak tersedia karena berstatus %s", v.Status),
		)
	}
	if tripPurpose == "PRIBADI" && (!policy.AllowPersonalTripGlobal || !v.AllowPersonalTrip) {
		return pkg.NewAppError(
			http.StatusForbidden,
			"PERSONAL_TRIP_NOT_ALLOWED",
			"Kendaraan atau kebijakan tenant tidak mengizinkan perjalanan PRIBADI",
		)
	}
	if driverMode == "EXTERNAL_DRIVER" && (!policy.AllowExternalDriverGlobal || !v.AllowExternalDriver) {
		return pkg.NewAppError(
			http.StatusForbidden,
			"EXTERNAL_DRIVER_NOT_ALLOWED",
			"Kendaraan atau kebijakan tenant tidak mengizinkan penggunaan EXTERNAL_DRIVER",
		)
	}
	return nil
}

func mapPgError(err error) error {
	var pgErr *pgconn.PgError
	if errors.As(err, &pgErr) && pgErr.Code == "23P01" {
		switch pgErr.ConstraintName {
		case "excl_bkg_vehicle_overlap":
			return pkg.WrapAppError(
				http.StatusConflict,
				"BOOKING_CONFLICT_VEHICLE",
				"Jadwal kendaraan bentrok dengan booking lain yang sudah APPROVED/CHECKED_OUT",
				err,
			)
		case "excl_bkg_driver_overlap":
			return pkg.WrapAppError(
				http.StatusConflict,
				"BOOKING_CONFLICT_DRIVER",
				"Jadwal supir internal bentrok dengan booking lain yang sudah APPROVED/CHECKED_OUT",
				err,
			)
		default:
			return pkg.WrapAppError(
				http.StatusConflict,
				"BOOKING_CONFLICT",
				"Terjadi bentrok jadwal booking",
				err,
			)
		}
	}
	return err
}

func generateBookingCode(startTime time.Time) string {
	b := make([]byte, 3)
	if _, err := rand.Read(b); err != nil {
		return fmt.Sprintf("BKG-%s-%06d", startTime.Format("20060102"), time.Now().UnixNano()%1000000)
	}
	return fmt.Sprintf("BKG-%s-%s", startTime.Format("20060102"), strings.ToUpper(hex.EncodeToString(b)))
}

func generateGatePassQR(bookingCode string) string {
	b := make([]byte, 4)
	if _, err := rand.Read(b); err != nil {
		return "GP-" + bookingCode
	}
	return fmt.Sprintf("GP-%s-%s", bookingCode, strings.ToUpper(hex.EncodeToString(b)))
}

func isBlankPtr(s *string) bool {
	return s == nil || strings.TrimSpace(*s) == ""
}

func trimPtr(s *string) *string {
	if s == nil {
		return nil
	}
	trimmed := strings.TrimSpace(*s)
	if trimmed == "" {
		return nil
	}
	return &trimmed
}

func trimValPtr(s string) *string {
	trimmed := strings.TrimSpace(s)
	if trimmed == "" {
		return nil
	}
	return &trimmed
}

func derefString(s *string) string {
	if s == nil {
		return ""
	}
	return *s
}
