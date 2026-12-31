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

// EventDispatcher publishes outbound webhook events asynchronously.
type EventDispatcher interface {
	DispatchEvent(ctx context.Context, tenantID uuid.UUID, eventName string, payload map[string]any)
}

// Service implements business rules, On-Behalf bookings, 2-step approval, dispatch, and 3-way conflict detection.
type Service struct {
	pool       *pgxpool.Pool
	repo       *Repository
	dispatcher EventDispatcher
}

// NewService creates a new booking Service.
func NewService(pool *pgxpool.Pool, repo *Repository) *Service {
	return &Service{
		pool: pool,
		repo: repo,
	}
}

// SetEventDispatcher attaches an outbound webhook dispatcher.
func (s *Service) SetEventDispatcher(d EventDispatcher) {
	s.dispatcher = d
}

func (s *Service) emitEvent(tenantID uuid.UUID, eventName string, payload map[string]any) {
	if s.dispatcher == nil {
		return
	}
	go func() {
		ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
		defer cancel()
		s.dispatcher.DispatchEvent(ctx, tenantID, eventName, payload)
	}()
}

// CreateBooking validates rules (incl. On-Behalf RBAC & SIM check for SELF), enforces 3-way conflict checks,
// creates multi-step bkg_booking_approvals rows, and writes an append-only audit log.
func (s *Service) CreateBooking(ctx context.Context, req CreateBookingRequest) (*Booking, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi untuk membuat booking")
	}

	// On-Behalf guard: only ADMIN_GA / SUPER_ADMIN can submit on behalf of another employee/Director.
	targetRequesterID := *meta.UserID
	isOnBehalf := false
	if req.RequesterID != nil && *req.RequesterID != uuid.Nil && *req.RequesterID != *meta.UserID {
		if !middleware.HasRole(meta, "ADMIN_GA", "SUPER_ADMIN") {
			return nil, pkg.NewAppError(
				http.StatusForbidden,
				"ON_BEHALF_FORBIDDEN",
				"Hanya ADMIN_GA atau SUPER_ADMIN yang dapat membuat booking atas nama karyawan/Direktur lain",
			)
		}
		targetRequesterID = *req.RequesterID
		isOnBehalf = true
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
	if !isValidDriverMode(driverMode) {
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

	if req.IsEmergency || req.DirectApprove {
		if !middleware.HasRole(meta, "SUPER_ADMIN", "ADMIN_GA") {
			return nil, pkg.NewAppError(http.StatusForbidden, "FORBIDDEN", "Hanya SUPER_ADMIN atau ADMIN_GA yang dapat melakukan direct approve / booking darurat")
		}
		if isBlankPtr(req.OverrideReason) {
			return nil, pkg.NewAppError(http.StatusBadRequest, "OVERRIDE_REASON_REQUIRED", "override_reason wajib diisi untuk direct approve / booking darurat")
		}
	}

	// Allow internal_driver_id = nil on initial creation so GA can assign the driver during Dispatch (Step 2).
	if driverMode != "INTERNAL_DRIVER" {
		req.InternalDriverID = nil
	} else if req.InternalDriverID != nil && *req.InternalDriverID == uuid.Nil {
		req.InternalDriverID = nil
	}
	if driverMode == "INTERNAL_DRIVER" && (req.IsEmergency || req.DirectApprove) && req.InternalDriverID == nil {
		return nil, pkg.NewAppError(
			http.StatusBadRequest,
			"INTERNAL_DRIVER_REQUIRED",
			"internal_driver_id wajib diisi untuk direct approve / booking darurat dengan mode INTERNAL_DRIVER",
		)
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

	var created *Booking
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		// 1. Read tenant policy for buffer, SLA, retention, and global toggles.
		policy, err := s.repo.GetTenantPolicy(ctx, tx, meta.TenantID)
		if err != nil {
			return err
		}
		blockedEnd := req.EndTime.Add(time.Duration(policy.DefaultBufferMinutes) * time.Minute)

		// 2. Verify acting user and target requester exist in emp_user.
		actor, err := s.repo.GetUser(ctx, tx, meta.TenantID, *meta.UserID)
		if err != nil {
			return err
		}
		if actor == nil {
			return pkg.NewAppError(http.StatusNotFound, "USER_NOT_FOUND", "User penginput tidak ditemukan pada tenant ini")
		}

		requester := actor
		if isOnBehalf {
			requester, err = s.repo.GetUser(ctx, tx, meta.TenantID, targetRequesterID)
			if err != nil {
				return err
			}
			if requester == nil {
				return pkg.NewAppError(http.StatusNotFound, "REQUESTER_NOT_FOUND", "Karyawan/Direktur pemohon tidak ditemukan pada tenant ini")
			}
		}
		if requester.Status != "ACTIVE" {
			return pkg.NewAppError(http.StatusForbidden, "USER_NOT_ACTIVE", fmt.Sprintf("Akun pemohon berstatus %s dan tidak dapat mengajukan booking", requester.Status))
		}

		// Validate requester's SIM when driving themselves (SELF).
		if driverMode == "SELF" {
			if err := validateRequesterSIM(requester, req.EndTime); err != nil {
				return err
			}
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
		if err := validateTripDriverPolicy(tripPurpose, driverMode); err != nil {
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

		shouldPreempt := req.IsEmergency && (req.CancelConflicting == nil || *req.CancelConflicting)
		bookingCode := generateBookingCode(req.StartTime)

		// 5. Anti-bentrok #2: Driver existence, absence check (CUTI/SAKIT/IZIN/ALPA), and conflict/preemption.
		if driverMode == "INTERNAL_DRIVER" && req.InternalDriverID != nil {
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

			_, hasAbsence, err := s.repo.CheckDriverSchedule(ctx, tx, meta.TenantID, *req.InternalDriverID, req.StartTime, req.EndTime)
			if err != nil {
				return err
			}
			if hasAbsence {
				return pkg.NewAppError(
					http.StatusConflict,
					"BOOKING_CONFLICT_DRIVER_SCHEDULE",
					"Supir internal sedang tidak masuk (CUTI/SAKIT/IZIN/ALPA) pada rentang waktu tersebut",
				)
			}

			if shouldPreempt {
				inProg, err := s.repo.HasInProgressDriverConflict(ctx, tx, meta.TenantID, *req.InternalDriverID, req.StartTime, blockedEnd)
				if err != nil {
					return err
				}
				if inProg {
					return pkg.NewAppError(
						http.StatusConflict,
						"DRIVER_ONGOING_IGNORED",
						"Supir sedang menjalankan perjalanan aktif (On-Going). Break-Glass Emergency hanya berlaku untuk supir yang berstatus Available atau Scheduled.",
					)
				}
			} else {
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
		}

		// 6. Anti-bentrok #3: Vehicle overlap check OR atomic Break-Glass preemption.
		var (
			preemptedBookings    []PreemptedBookingSummary
			preemptedAssignments []PreemptedAssignmentSummary
		)
		if shouldPreempt {
			checkedOut, err := s.repo.HasCheckedOutVehicleConflict(ctx, tx, meta.TenantID, req.VehicleID, req.StartTime, blockedEnd)
			if err != nil {
				return err
			}
			if checkedOut {
				return pkg.NewAppError(
					http.StatusConflict,
					"VEHICLE_CURRENTLY_CHECKED_OUT",
					"Kendaraan sedang dipakai di luar (CHECKED_OUT) dan belum kembali ke pool. Pilih kendaraan lain yang tersedia di pool.",
				)
			}

			emgReasonText := fmt.Sprintf("Dibatalkan otomatis oleh Emergency Override (%s): %s", bookingCode, derefString(req.OverrideReason))

			beforeBookings, reqNames, err := s.repo.PreemptConflictingBookings(
				ctx, tx, meta.TenantID, req.VehicleID, req.InternalDriverID, req.StartTime, blockedEnd, req.CancelAllInRange,
			)
			if err != nil {
				return err
			}
			for _, pb := range beforeBookings {
				afterCopy := pb
				afterCopy.Status = "CANCELLED"
				if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(
					ctx,
					"bkg",
					"BOOKING_CANCELLED_BY_EMERGENCY",
					"bkg_bookings",
					pb.ID.String(),
					pb,
					afterCopy,
					emgReasonText,
				)); err != nil {
					return err
				}
				preemptedBookings = append(preemptedBookings, PreemptedBookingSummary{
					ID:             pb.ID,
					BookingCode:    pb.BookingCode,
					RequesterID:    pb.RequesterID,
					RequesterName:  reqNames[pb.RequesterID],
					VehicleID:      pb.VehicleID,
					PreviousStatus: pb.Status,
					Destination:    pb.Destination,
					StartTime:      pb.StartTime,
					EndTime:        pb.EndTime,
				})
				if pb.InternalDriverID != nil {
					_ = upsertDriverTaskAckAndNotify(
						ctx, tx, meta.TenantID,
						"POOL_BOOKING", pb.ID, *pb.InternalDriverID,
						false,
						"TASK_CANCELLED",
						"Penugasan Dibatalkan (Break-Glass)",
						fmt.Sprintf("Booking %s (%s) dialihkan karena perintah darurat %s.", pb.BookingCode, pb.Destination, bookingCode),
						false,
					)
				}
			}

			beforeAssignments, err := s.repo.PreemptConflictingDriverAssignments(
				ctx, tx, meta.TenantID, req.InternalDriverID, req.StartTime, blockedEnd, req.CancelAllInRange,
				fmt.Sprintf("[EMERGENCY OVERRIDE %s] %s", bookingCode, derefString(req.OverrideReason)),
			)
			if err != nil {
				return err
			}
			for _, pa := range beforeAssignments {
				afterCopy := pa
				afterCopy.Status = "CANCELLED"
				cancelNote := fmt.Sprintf("[EMERGENCY OVERRIDE %s] %s", bookingCode, derefString(req.OverrideReason))
				afterCopy.CancelReason = &cancelNote
				if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(
					ctx,
					"bkg",
					"DRIVER_ASSIGNMENT_CANCELLED_BY_EMERGENCY",
					"bkg_driver_assignments",
					pa.ID.String(),
					pa,
					afterCopy,
					emgReasonText,
				)); err != nil {
					return err
				}
				preemptedAssignments = append(preemptedAssignments, PreemptedAssignmentSummary{
					ID:             pa.ID,
					AssignmentCode: pa.AssignmentCode,
					DriverID:       pa.DriverID,
					DriverName:     pa.DriverName,
					RequesterName:  pa.RequesterName,
					VehicleNote:    pa.VehicleNote,
					Destination:    pa.Destination,
					StartTime:      pa.StartTime,
					EndTime:        pa.EndTime,
				})
				_ = upsertDriverTaskAckAndNotify(
					ctx, tx, meta.TenantID,
					"DRIVER_ASSIGNMENT", pa.ID, pa.DriverID,
					false,
					"TASK_CANCELLED",
					"Penugasan Direksi Dibatalkan (Break-Glass)",
					fmt.Sprintf("Tugas %s (%s · %s) dialihkan karena perintah darurat %s.", pa.AssignmentCode, pa.RequesterName, pa.Destination, bookingCode),
					false,
				)
			}
		} else {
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

		status := "PENDING_APPROVAL"
		var overrideBy *uuid.UUID
		var overrideReason *string
		var gatePassQR *string
		if req.IsEmergency || req.DirectApprove {
			status = "APPROVED"
			overrideBy = meta.UserID
			overrideReason = trimPtr(req.OverrideReason)
			qr := generateGatePassQR(bookingCode)
			gatePassQR = &qr
		}

		params := CreateBookingParams{
			TenantID:                    meta.TenantID,
			BookingCode:                 bookingCode,
			RequesterID:                 targetRequesterID,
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
			OverrideReason:              overrideReason,
			OverrideBy:                  overrideBy,
			GatePassQR:                  gatePassQR,
			ExternalDriverName:          trimPtr(req.ExternalDriverName),
			ExternalDriverRelation:      trimPtr(req.ExternalDriverRelation),
			ExternalDriverPhone:         trimPtr(req.ExternalDriverPhone),
			ExternalDriverLicenseNo:     trimPtr(req.ExternalDriverLicenseNo),
			ExternalDriverLicenseExpiry: trimPtr(req.ExternalDriverLicenseExpiry),
			ExternalDriverKTPURL:        stripMediaSigPtr(trimPtr(req.ExternalDriverKTPURL)),
			ExternalDriverSIMURL:        stripMediaSigPtr(trimPtr(req.ExternalDriverSIMURL)),
			PIIExpiresAt:                piiExpiresAt,
			WaiverAcceptedAt:            waiverAcceptedAt,
			Status:                      status,
		}

		booking, err := s.repo.CreateBooking(ctx, tx, params)
		if err != nil {
			return mapPgError(err)
		}

		// 8. Build multi-step approval queue in bkg_booking_approvals.
		slaDue := time.Now().UTC().Add(time.Duration(policy.ApprovalSLAHours) * time.Hour)
		if req.IsEmergency || req.DirectApprove {
			comment := "[OVERRIDE] " + derefString(req.OverrideReason)
			approverID := *meta.UserID
			if isOnBehalf {
				approverID = targetRequesterID
			}
			if _, err := s.repo.CreateApprovalStep(ctx, tx, meta.TenantID, booking.ID, 1, approverID, "APPROVED", comment, true, nil); err != nil {
				return err
			}
		} else if isOnBehalf {
			// On-Behalf (Concierge): Step 1 is confirmation by requester/Director (or active Plt/Secretary via sys_approval_delegations).
			if _, err := s.repo.CreateApprovalStep(ctx, tx, meta.TenantID, booking.ID, 1, targetRequesterID, "PENDING", "", false, &slaDue); err != nil {
				return err
			}
		} else {
			// Self-Service: Step 1 = Direct Supervisor (if any), Step 2 = GA Dispatch.
			dispatcherID, err := s.repo.FindDefaultDispatcherID(ctx, tx, meta.TenantID)
			if err != nil {
				return err
			}
			if dispatcherID == nil {
				dispatcherID = meta.UserID
			}

			if requester.SupervisorID != nil && *requester.SupervisorID != requester.ID {
				if _, err := s.repo.CreateApprovalStep(ctx, tx, meta.TenantID, booking.ID, 1, *requester.SupervisorID, "PENDING", "", false, &slaDue); err != nil {
					return err
				}
				if _, err := s.repo.CreateApprovalStep(ctx, tx, meta.TenantID, booking.ID, 2, *dispatcherID, "PENDING", "", false, &slaDue); err != nil {
					return err
				}
			} else {
				// Top-level executive without supervisor goes straight to GA Dispatch.
				if _, err := s.repo.CreateApprovalStep(ctx, tx, meta.TenantID, booking.ID, 1, *dispatcherID, "PENDING", "", false, &slaDue); err != nil {
					return err
				}
			}
		}

		if err := s.hydrateBookingApprovals(ctx, tx, booking); err != nil {
			return err
		}
		booking.PreemptedBookings = preemptedBookings
		booking.PreemptedDriverAssignments = preemptedAssignments

		// 8b. Kirim notifikasi & permintaan konfirmasi ala Ojol ke supir internal bila booking langsung APPROVED.
		if booking.Status == "APPROVED" && booking.DriverMode == "INTERNAL_DRIVER" && booking.InternalDriverID != nil {
			notifType := "NEW_POOL_TASK"
			title := "Penugasan Mobil Pool Baru — Mohon Konfirmasi"
			if req.IsEmergency {
				notifType = "EMERGENCY_ASSIGNMENT"
				title = "TUGAS DARURAT (Break-Glass) — Segera Konfirmasi!"
			}
			body := fmt.Sprintf("Booking %s tujuan %s (%s - %s). Buka aplikasi untuk konfirmasi penerimaan.",
				booking.BookingCode, booking.Destination,
				booking.StartTime.In(time.FixedZone("WIB", 7*3600)).Format("02 Jan 15:04"),
				booking.EndTime.In(time.FixedZone("WIB", 7*3600)).Format("02 Jan 15:04"),
			)
			if err := upsertDriverTaskAckAndNotify(
				ctx, tx, meta.TenantID,
				"POOL_BOOKING", booking.ID, *booking.InternalDriverID,
				req.IsEmergency, notifType, title, body, true,
			); err != nil {
				return err
			}
		}

		// 9. Append-only audit log inside the same transaction (actor_id = logged-in user/GA).
		action := "BOOKING_CREATED"
		reason := derefString(req.Notes)
		if req.IsEmergency {
			action = "BOOKING_EMERGENCY_CREATED"
			reason = derefString(req.OverrideReason)
			if len(preemptedBookings) > 0 || len(preemptedAssignments) > 0 {
				reason = fmt.Sprintf("%s [Preempted: %d booking, %d penugasan supir]", reason, len(preemptedBookings), len(preemptedAssignments))
			}
		} else if req.DirectApprove && isOnBehalf {
			action = "BOOKING_ON_BEHALF_APPROVED"
			reason = derefString(req.OverrideReason)
		} else if req.DirectApprove {
			action = "BOOKING_DIRECT_APPROVED"
			reason = derefString(req.OverrideReason)
		} else if isOnBehalf {
			action = "BOOKING_ON_BEHALF_CREATED"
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

	s.emitEvent(meta.TenantID, "booking.created", map[string]any{
		"booking_id":         created.ID,
		"booking_code":       created.BookingCode,
		"vehicle_id":         created.VehicleID,
		"requester_id":       created.RequesterID,
		"internal_driver_id": created.InternalDriverID,
		"is_emergency":       created.IsEmergency,
		"status":             created.Status,
		"start_time":         created.StartTime,
		"end_time":           created.EndTime,
		"destination":        created.Destination,
	})
	return created, nil
}

// ListBookings returns bookings filtered by optional query criteria, hydrated with approval steps.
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

	startArg := 2
	if filter.Status != "" {
		startArg++
	}
	if filter.VehicleID != nil {
		startArg++
	}
	if filter.From != nil {
		startArg++
	}
	if filter.To != nil {
		startArg++
	}
	scopeClause, scopeArgs := middleware.BookingScopeClause(meta, "b", "v", "u", startArg)

	var (
		results []Booking
		total   int
	)
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		items, count, err := s.repo.ListBookings(ctx, tx, meta.TenantID, filter, scopeClause, scopeArgs)
		if err != nil {
			return err
		}

		if len(items) > 0 {
			ids := make([]uuid.UUID, len(items))
			for i := range items {
				ids[i] = items[i].ID
			}
			allApprovals, err := s.repo.ListApprovalsByBookings(ctx, tx, meta.TenantID, ids)
			if err != nil {
				return err
			}
			grouped := make(map[uuid.UUID][]BookingApproval, len(items))
			for _, a := range allApprovals {
				grouped[a.BookingID] = append(grouped[a.BookingID], a)
			}
			for i := range items {
				annotateApprovalSteps(&items[i], grouped[items[i].ID])
			}

			// Batch-hydrate driver acknowledgement status & schedule lock flag (no N+1)
			driverBookingIDs := make([]uuid.UUID, 0, len(items))
			for i := range items {
				if items[i].DriverMode == "INTERNAL_DRIVER" {
					driverBookingIDs = append(driverBookingIDs, items[i].ID)
				}
			}
			if len(driverBookingIDs) > 0 {
				acks, ackErr := s.repo.ListDriverAcksByBookings(ctx, tx, meta.TenantID, driverBookingIDs)
				if ackErr == nil {
					for i := range items {
						if ack, ok := acks[items[i].ID]; ok {
							st := ack.AckStatus
							items[i].DriverAckStatus = &st
							items[i].DriverAckAt = ack.ConfirmedAt
							if st == "CONFIRMED" {
								items[i].IsScheduleLocked = true
							}
						}
						if items[i].Status == "CHECKED_OUT" {
							items[i].IsScheduleLocked = true
						}
					}
				}
			} else {
				for i := range items {
					if items[i].Status == "CHECKED_OUT" {
						items[i].IsScheduleLocked = true
					}
				}
			}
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

// ListBookingApprovals returns the ordered multi-step approval chain for a booking.
func (s *Service) ListBookingApprovals(ctx context.Context, bookingID uuid.UUID) ([]BookingApproval, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}

	var items []BookingApproval
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		b, err := s.repo.GetBookingForUpdate(ctx, tx, meta.TenantID, bookingID)
		if err != nil {
			return err
		}
		if b == nil {
			return pkg.NewAppError(http.StatusNotFound, "BOOKING_NOT_FOUND", "Booking tidak ditemukan")
		}
		if err := s.hydrateBookingApprovals(ctx, tx, b); err != nil {
			return err
		}
		if b.Approvals == nil {
			items = []BookingApproval{}
		} else {
			items = b.Approvals
		}
		return nil
	})
	if err != nil {
		return nil, err
	}

	return items, nil
}

// ApproveBooking processes only the earliest PENDING approval step.
// Booking moves to APPROVED (+ QR Gate Pass) only when no PENDING steps remain.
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

		allSteps, err := s.repo.ListApprovalsByBooking(ctx, tx, meta.TenantID, bookingID)
		if err != nil {
			return err
		}
		annotateApprovalSteps(before, allSteps)

		pendingStep, err := s.repo.GetPendingApprovalForUpdate(ctx, tx, meta.TenantID, bookingID)
		if err != nil {
			return err
		}

		// Attach derived StageType/StepLabel from annotated slice onto locked row.
		if pendingStep != nil {
			for _, st := range before.Approvals {
				if st.ID == pendingStep.ID {
					pendingStep.StageType = st.StageType
					pendingStep.StepLabel = st.StepLabel
					break
				}
			}
		}

		var (
			actingForID *uuid.UUID
			isOverride  bool
		)
		if pendingStep != nil {
			if pendingStep.ApproverID == *meta.UserID {
				// Direct assigned approver / requester confirmation.
			} else if middleware.CanApproveFor(meta, pendingStep.ApproverID) {
				actingForID = &pendingStep.ApproverID
			} else if pendingStep.StageType == "GA_DISPATCH" && middleware.HasRole(meta, "ADMIN_GA", "SUPER_ADMIN") {
				// Any active ADMIN_GA / SUPER_ADMIN can finalize GA Dispatch step.
			} else {
				// Fallback legacy emp_user.delegate_approver_id check.
				stepApprover, err := s.repo.GetUser(ctx, tx, meta.TenantID, pendingStep.ApproverID)
				if err != nil {
					return err
				}
				if stepApprover != nil && stepApprover.DelegateApproverID != nil && *stepApprover.DelegateApproverID == *meta.UserID {
					actingForID = &pendingStep.ApproverID
				} else if middleware.HasRole(meta, "ADMIN_GA", "SUPER_ADMIN") {
					if isBlankPtr(req.OverrideReason) {
						return pkg.NewAppError(
							http.StatusBadRequest,
							"OVERRIDE_REASON_REQUIRED",
							"override_reason wajib diisi saat ADMIN_GA atau SUPER_ADMIN menyetujui/menolak tahap milik user lain",
						)
					}
					isOverride = true
				} else {
					return pkg.NewAppError(http.StatusForbidden, "APPROVAL_FORBIDDEN", "Anda bukan approver atau delegasi Plt aktif untuk tahap approval ini")
				}
			}
		} else {
			if !middleware.HasRole(meta, "APPROVER", "ADMIN_GA", "SUPER_ADMIN") {
				return pkg.NewAppError(http.StatusForbidden, "APPROVAL_FORBIDDEN", "Role Anda tidak memiliki izin untuk memproses approval")
			}
		}

		stepComment := strings.TrimSpace(req.Comment)
		if actingForID != nil {
			note := "(Plt/Acting atas delegasi dari " + actingForID.String() + ")"
			if stepComment != "" {
				stepComment += " " + note
			} else {
				stepComment = note
			}
		}
		if isOverride {
			note := "[OVERRIDE] " + strings.TrimSpace(*req.OverrideReason)
			if stepComment != "" {
				stepComment += " " + note
			} else {
				stepComment = note
			}
		}

		var decidedApproval *BookingApproval
		if pendingStep != nil {
			decidedApproval, err = s.repo.DecideApprovalStep(ctx, tx, pendingStep.ID, decision, stepComment)
			if err != nil {
				return err
			}
			decidedApproval.StageType = pendingStep.StageType
			decidedApproval.StepLabel = pendingStep.StepLabel
		} else {
			decidedApproval, err = s.repo.InsertNextApprovalDecision(ctx, tx, meta.TenantID, bookingID, *meta.UserID, decision, stepComment)
			if err != nil {
				return err
			}
		}

		var (
			after  *Booking
			action string
		)
		if decision == "REJECTED" {
			after, err = s.repo.UpdateBookingStatus(ctx, tx, meta.TenantID, bookingID, "REJECTED", nil)
			if err != nil {
				return err
			}
			action = "BOOKING_REJECTED"
		} else {
			remainingPending, err := s.repo.CountPendingApprovals(ctx, tx, meta.TenantID, bookingID)
			if err != nil {
				return err
			}

			if remainingPending == 0 {
				if err := s.validateFinalApprovalReadiness(ctx, tx, meta.TenantID, before); err != nil {
					return err
				}
				qr := generateGatePassQR(before.BookingCode)
				after, err = s.repo.UpdateBookingStatus(ctx, tx, meta.TenantID, bookingID, "APPROVED", &qr)
				if err != nil {
					return mapPgError(err)
				}
				action = "BOOKING_APPROVED"
				if after.DriverMode == "INTERNAL_DRIVER" && after.InternalDriverID != nil {
					body := fmt.Sprintf("Booking %s tujuan %s telah disetujui. Konfirmasi penerimaan tugas Anda.", after.BookingCode, after.Destination)
					_ = upsertDriverTaskAckAndNotify(
						ctx, tx, meta.TenantID,
						"POOL_BOOKING", after.ID, *after.InternalDriverID,
						after.IsEmergency, "NEW_POOL_TASK",
						"Penugasan Mobil Pool Baru — Mohon Konfirmasi",
						body, true,
					)
				}
			} else {
				// Multi-step approval: keep PENDING_APPROVAL until next step (e.g., GA Dispatch) is completed.
				after = before
				action = "BOOKING_STEP_APPROVED"
			}
		}

		if isOverride {
			if err := s.repo.UpdateBookingOverride(ctx, tx, meta.TenantID, bookingID, *meta.UserID, *req.OverrideReason); err != nil {
				return err
			}
			overrideByCopy := *meta.UserID
			overrideReasonCopy := strings.TrimSpace(*req.OverrideReason)
			after.OverrideBy = &overrideByCopy
			after.OverrideReason = &overrideReasonCopy
		}

		if err := s.hydrateBookingApprovals(ctx, tx, after); err != nil {
			return err
		}

		auditReason := stepComment
		if auditReason == "" && isOverride {
			auditReason = strings.TrimSpace(*req.OverrideReason)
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
			Booking:     after,
			Approval:    decidedApproval,
			PendingStep: after.PendingStep,
			Approvals:   after.Approvals,
		}
		return nil
	})
	if err != nil {
		return nil, err
	}

	if resp != nil && resp.Booking != nil {
		eventName := ""
		switch resp.Booking.Status {
		case "APPROVED":
			eventName = "booking.approved"
		case "REJECTED":
			eventName = "booking.rejected"
		case "PENDING_APPROVAL":
			eventName = "booking.approval_step_passed"
		}
		if eventName != "" {
			s.emitEvent(meta.TenantID, eventName, map[string]any{
				"booking_id":         resp.Booking.ID,
				"booking_code":       resp.Booking.BookingCode,
				"vehicle_id":         resp.Booking.VehicleID,
				"requester_id":       resp.Booking.RequesterID,
				"internal_driver_id": resp.Booking.InternalDriverID,
				"destination":        resp.Booking.Destination,
				"is_emergency":       resp.Booking.IsEmergency,
				"status":             resp.Booking.Status,
			})
		}
	}
	return resp, nil
}

// DispatchBooking lets ADMIN_GA / SUPER_ADMIN assign or swap vehicle/driver and optionally finalize approval.
func (s *Service) DispatchBooking(ctx context.Context, bookingID uuid.UUID, req DispatchBookingRequest) (*DispatchBookingResponse, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi untuk melakukan dispatch")
	}
	if !middleware.HasRole(meta, "ADMIN_GA", "SUPER_ADMIN") {
		return nil, pkg.NewAppError(http.StatusForbidden, "FORBIDDEN", "Hanya ADMIN_GA atau SUPER_ADMIN yang dapat melakukan dispatch unit dan supir")
	}

	req.Reason = strings.TrimSpace(req.Reason)

	var resp *DispatchBookingResponse
	err := pkg.WithTenantTx(ctx, s.pool, meta.TenantID, func(tx pgx.Tx) error {
		before, err := s.repo.GetBookingForUpdate(ctx, tx, meta.TenantID, bookingID)
		if err != nil {
			return err
		}
		if before == nil {
			return pkg.NewAppError(http.StatusNotFound, "BOOKING_NOT_FOUND", "Booking tidak ditemukan")
		}

		switch before.Status {
		case "PENDING_APPROVAL", "APPROVED":
		default:
			return pkg.NewAppError(
				http.StatusConflict,
				"INVALID_BOOKING_STATUS",
				fmt.Sprintf("Booking dengan status %s tidak dapat di-dispatch (hanya PENDING_APPROVAL atau APPROVED)", before.Status),
			)
		}

		actor, err := s.repo.GetUser(ctx, tx, meta.TenantID, *meta.UserID)
		if err != nil {
			return err
		}
		if actor == nil {
			return pkg.NewAppError(http.StatusNotFound, "USER_NOT_FOUND", "User pengubah tidak ditemukan pada tenant ini")
		}

		newVehicleID := before.VehicleID
		if req.VehicleID != nil && *req.VehicleID != uuid.Nil {
			newVehicleID = *req.VehicleID
		}
		vehicleChanged := newVehicleID != before.VehicleID
		if vehicleChanged && req.Reason == "" {
			return pkg.NewAppError(http.StatusBadRequest, "REASON_REQUIRED", "reason wajib diisi saat mengganti kendaraan pada tahap dispatch")
		}

		newDriverMode := before.DriverMode
		if !isBlankPtr(req.DriverMode) {
			dm := strings.ToUpper(strings.TrimSpace(*req.DriverMode))
			if !isValidDriverMode(dm) {
				return pkg.NewAppError(http.StatusBadRequest, "INVALID_DRIVER_MODE", "driver_mode harus salah satu dari SELF, INTERNAL_DRIVER, EXTERNAL_DRIVER, atau VENDOR_DRIVER")
			}
			newDriverMode = dm
		}

		newDriverID := before.InternalDriverID
		if req.InternalDriverID != nil {
			if *req.InternalDriverID == uuid.Nil {
				newDriverID = nil
			} else {
				newDriverID = req.InternalDriverID
			}
		}
		if newDriverMode != "INTERNAL_DRIVER" {
			if req.InternalDriverID != nil && *req.InternalDriverID != uuid.Nil {
				return pkg.NewAppError(http.StatusBadRequest, "DRIVER_MODE_MISMATCH", "internal_driver_id hanya dapat diisi jika driver_mode = INTERNAL_DRIVER")
			}
			newDriverID = nil
		}

		policy, err := s.repo.GetTenantPolicy(ctx, tx, meta.TenantID)
		if err != nil {
			return err
		}

		// Validate vehicle eligibility and conflicts.
		newVehicle, err := s.repo.GetVehicle(ctx, tx, meta.TenantID, newVehicleID)
		if err != nil {
			return err
		}
		if newVehicle == nil {
			return pkg.NewAppError(http.StatusNotFound, "VEHICLE_NOT_FOUND", "Kendaraan tidak ditemukan pada tenant ini")
		}
		if err := validateVehicleEligibility(newVehicle, policy, before.TripPurpose, newDriverMode); err != nil {
			return err
		}
		if err := validateTripDriverPolicy(before.TripPurpose, newDriverMode); err != nil {
			return err
		}

		woConflict, err := s.repo.HasWorkOrderConflictByRange(ctx, tx, meta.TenantID, newVehicleID, before.BlockedRange)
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

		vehicleConflict, err := s.repo.HasActiveVehicleBookingConflictByRange(ctx, tx, meta.TenantID, newVehicleID, before.BlockedRange, &bookingID)
		if err != nil {
			return err
		}
		if vehicleConflict {
			return pkg.NewAppError(
				http.StatusConflict,
				"BOOKING_CONFLICT_VEHICLE",
				"Kendaraan sudah memiliki booking aktif yang bentrok pada rentang waktu tersebut",
			)
		}

		// Validate driver mode requirements.
		if newDriverMode == "SELF" {
			requester, err := s.repo.GetUser(ctx, tx, meta.TenantID, before.RequesterID)
			if err != nil {
				return err
			}
			if requester == nil {
				return pkg.NewAppError(http.StatusNotFound, "REQUESTER_NOT_FOUND", "Data pemohon tidak ditemukan")
			}
			if err := validateRequesterSIM(requester, before.EndTime); err != nil {
				return err
			}
		}
		if newDriverMode == "EXTERNAL_DRIVER" && (isBlankPtr(before.ExternalDriverName) || before.WaiverAcceptedAt == nil) {
			return pkg.NewAppError(
				http.StatusBadRequest,
				"EXTERNAL_DRIVER_INCOMPLETE",
				"Data pengemudi eksternal dan waiver belum lengkap pada booking ini",
			)
		}
		if newDriverMode == "INTERNAL_DRIVER" {
			if (req.FinalizeApprove || before.Status == "APPROVED") && newDriverID == nil {
				return pkg.NewAppError(
					http.StatusBadRequest,
					"INTERNAL_DRIVER_REQUIRED",
					"internal_driver_id wajib diisi sebelum finalisasi APPROVED dengan mode INTERNAL_DRIVER",
				)
			}
			if newDriverID != nil {
				exists, available, err := s.repo.DriverExistsAndAvailable(ctx, tx, meta.TenantID, *newDriverID)
				if err != nil {
					return err
				}
				if !exists {
					return pkg.NewAppError(http.StatusNotFound, "DRIVER_NOT_FOUND", "Supir internal tidak ditemukan pada tenant ini")
				}
				if !available {
					return pkg.NewAppError(http.StatusConflict, "DRIVER_UNAVAILABLE", "Supir internal sedang tidak tersedia")
				}

				_, hasAbsence, err := s.repo.CheckDriverSchedule(ctx, tx, meta.TenantID, *newDriverID, before.StartTime, before.EndTime)
				if err != nil {
					return err
				}
				if hasAbsence {
					return pkg.NewAppError(
						http.StatusConflict,
						"BOOKING_CONFLICT_DRIVER_SCHEDULE",
						"Supir internal sedang tidak masuk (CUTI/SAKIT/IZIN/ALPA) pada rentang waktu tersebut",
					)
				}

				driverConflict, err := s.repo.HasActiveDriverBookingConflictByRange(ctx, tx, meta.TenantID, *newDriverID, before.BlockedRange, &bookingID)
				if err != nil {
					return err
				}
				if driverConflict {
					return pkg.NewAppError(
						http.StatusConflict,
						"BOOKING_CONFLICT_DRIVER",
						"Supir internal sudah memiliki booking aktif yang bentrok pada rentang waktu tersebut",
					)
				}
			}
		}

		after, err := s.repo.UpdateBookingDispatch(ctx, tx, meta.TenantID, bookingID, newVehicleID, newDriverMode, newDriverID)
		if err != nil {
			return mapPgError(err)
		}

		var history *BookingVehicleHistory
		if vehicleChanged {
			history, err = s.repo.InsertVehicleHistory(ctx, tx, meta.TenantID, bookingID, before.VehicleID, newVehicleID, req.Reason, *meta.UserID)
			if err != nil {
				return err
			}
		}

		var (
			decidedApproval *BookingApproval
			isOverride      bool
			action          = "BOOKING_DISPATCHED"
		)

		if req.FinalizeApprove && before.Status == "PENDING_APPROVAL" {
			allSteps, err := s.repo.ListApprovalsByBooking(ctx, tx, meta.TenantID, bookingID)
			if err != nil {
				return err
			}
			annotateApprovalSteps(before, allSteps)

			pendingStep, err := s.repo.GetPendingApprovalForUpdate(ctx, tx, meta.TenantID, bookingID)
			if err != nil {
				return err
			}
			if pendingStep != nil {
				for _, st := range before.Approvals {
					if st.ID == pendingStep.ID {
						pendingStep.StageType = st.StageType
						pendingStep.StepLabel = st.StepLabel
						break
					}
				}
			}

			if pendingStep != nil && pendingStep.StageType != "GA_DISPATCH" {
				// Bypassing SUPERVISOR_APPROVAL or REQUESTER_CONFIRMATION requires explicit override_reason.
				if isBlankPtr(req.OverrideReason) {
					return pkg.NewAppError(
						http.StatusBadRequest,
						"OVERRIDE_REASON_REQUIRED",
						"override_reason wajib diisi jika GA memfinalisasi tanpa menunggu approval atasan/konfirmasi pemohon",
					)
				}
				isOverride = true
				overrideNote := "[OVERRIDE] " + strings.TrimSpace(*req.OverrideReason)
				if err := s.repo.DecideAllPendingApprovals(ctx, tx, meta.TenantID, bookingID, "APPROVED", overrideNote); err != nil {
					return err
				}
				if err := s.repo.UpdateBookingOverride(ctx, tx, meta.TenantID, bookingID, *meta.UserID, *req.OverrideReason); err != nil {
					return err
				}
				decidedApproval = pendingStep
				decidedApproval.Decision = "APPROVED"
				decidedApproval.Comment = &overrideNote
				action = "BOOKING_DISPATCH_OVERRIDDEN"
			} else if pendingStep != nil {
				comment := req.Reason
				if comment == "" {
					comment = "Dispatch unit dan supir selesai oleh GA"
				}
				decidedApproval, err = s.repo.DecideApprovalStep(ctx, tx, pendingStep.ID, "APPROVED", comment)
				if err != nil {
					return err
				}
				decidedApproval.StageType = pendingStep.StageType
				decidedApproval.StepLabel = pendingStep.StepLabel
				action = "BOOKING_DISPATCH_APPROVED"
			} else {
				decidedApproval, err = s.repo.InsertNextApprovalDecision(ctx, tx, meta.TenantID, bookingID, *meta.UserID, "APPROVED", req.Reason)
				if err != nil {
					return err
				}
				action = "BOOKING_DISPATCH_APPROVED"
			}

			qr := generateGatePassQR(before.BookingCode)
			after, err = s.repo.UpdateBookingStatus(ctx, tx, meta.TenantID, bookingID, "APPROVED", &qr)
			if err != nil {
				return mapPgError(err)
			}
			if isOverride {
				overrideByCopy := *meta.UserID
				overrideReasonCopy := strings.TrimSpace(*req.OverrideReason)
				after.OverrideBy = &overrideByCopy
				after.OverrideReason = &overrideReasonCopy
			}
		}

		if err := s.hydrateBookingApprovals(ctx, tx, after); err != nil {
			return err
		}

		// Kirim notifikasi & konfirmasi ke supir bila status APPROVED dan supir ditetapkan / diganti.
		driverChanged := (before.InternalDriverID == nil && after.InternalDriverID != nil) ||
			(before.InternalDriverID != nil && after.InternalDriverID != nil && *before.InternalDriverID != *after.InternalDriverID)
		if after.Status == "APPROVED" && after.DriverMode == "INTERNAL_DRIVER" && after.InternalDriverID != nil && (driverChanged || before.Status != "APPROVED") {
			body := fmt.Sprintf("Anda ditugaskan pada %s tujuan %s. Mohon konfirmasi penerimaan di aplikasi.", after.BookingCode, after.Destination)
			_ = upsertDriverTaskAckAndNotify(
				ctx, tx, meta.TenantID,
				"POOL_BOOKING", after.ID, *after.InternalDriverID,
				after.IsEmergency, "NEW_POOL_TASK",
				"Penugasan Mobil Pool Baru — Mohon Konfirmasi",
				body, true,
			)
		}

		auditReason := req.Reason
		if isOverride {
			if auditReason != "" {
				auditReason += " | "
			}
			auditReason += "[OVERRIDE] " + strings.TrimSpace(*req.OverrideReason)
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

		resp = &DispatchBookingResponse{
			Booking:     after,
			History:     history,
			Approval:    decidedApproval,
			PendingStep: after.PendingStep,
			Approvals:   after.Approvals,
		}
		return nil
	})
	if err != nil {
		return nil, err
	}

	if resp != nil && resp.Booking != nil {
		s.emitEvent(meta.TenantID, "booking.dispatched", map[string]any{
			"booking_id":         resp.Booking.ID,
			"booking_code":       resp.Booking.BookingCode,
			"vehicle_id":         resp.Booking.VehicleID,
			"requester_id":       resp.Booking.RequesterID,
			"internal_driver_id": resp.Booking.InternalDriverID,
			"destination":        resp.Booking.Destination,
			"is_emergency":       resp.Booking.IsEmergency,
			"status":             resp.Booking.Status,
		})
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

	s.emitEvent(meta.TenantID, "booking.cancelled", map[string]any{
		"booking_id":   updated.ID,
		"booking_code": updated.BookingCode,
		"vehicle_id":   updated.VehicleID,
		"requester_id": updated.RequesterID,
		"status":       updated.Status,
	})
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

// RescheduleBooking moves or resizes a booking schedule (and optionally swaps vehicle for GA/Admin)
// with full 3-way conflict validation, exclusion constraint mapping, audit log, and event emission.
func (s *Service) RescheduleBooking(ctx context.Context, bookingID uuid.UUID, req RescheduleBookingRequest) (*Booking, error) {
	meta, ok := middleware.GetRequestMeta(ctx)
	if !ok || meta.TenantID == uuid.Nil {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TENANT_ID", "Header X-Tenant-ID wajib diisi")
	}
	if meta.UserID == nil {
		return nil, pkg.NewAppError(http.StatusUnauthorized, "UNAUTHORIZED", "Header X-User-ID wajib diisi")
	}
	if req.StartTime.IsZero() || req.EndTime.IsZero() || !req.EndTime.After(req.StartTime) {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TIME_RANGE", "end_time harus lebih besar dari start_time")
	}
	if req.EndTime.Sub(req.StartTime) < 15*time.Minute {
		return nil, pkg.NewAppError(http.StatusBadRequest, "INVALID_TIME_RANGE", "Durasi booking minimal 15 menit")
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

		isAdmin := middleware.HasRole(meta, "SUPER_ADMIN", "ADMIN_GA")
		isOwner := before.RequesterID == *meta.UserID
		changingVehicle := req.VehicleID != nil && *req.VehicleID != uuid.Nil && *req.VehicleID != before.VehicleID

		if !isAdmin {
			if !isOwner || before.Status != "PENDING_APPROVAL" || changingVehicle {
				return pkg.NewAppError(http.StatusForbidden, "FORBIDDEN", "Anda hanya dapat menjadwal ulang pengajuan sendiri yang masih PENDING_APPROVAL tanpa mengganti kendaraan")
			}
		}

		switch before.Status {
		case "PENDING_APPROVAL", "APPROVED", "CHECKED_OUT":
		default:
			return pkg.NewAppError(
				http.StatusConflict,
				"INVALID_BOOKING_STATUS",
				fmt.Sprintf("Booking berstatus %s tidak dapat dijadwal ulang", before.Status),
			)
		}

		// Protect schedules already confirmed by the assigned internal driver.
		if before.DriverMode == "INTERNAL_DRIVER" && before.Status == "APPROVED" {
			if ack, ackErr := s.repo.GetBookingDriverAck(ctx, tx, meta.TenantID, bookingID); ackErr == nil && ack != nil && ack.AckStatus == "CONFIRMED" {
				if !isAdmin {
					return pkg.NewAppError(
						http.StatusConflict,
						"SCHEDULE_LOCKED",
						"Booking sudah dikonfirmasi & terkunci oleh supir (status Terjadwalkan).",
					)
				}
				if isBlankPtr(req.Reason) {
					return pkg.NewAppError(
						http.StatusConflict,
						"SCHEDULE_LOCKED",
						"Booking sudah dikonfirmasi & terkunci oleh supir. Sertakan alasan override GA jika ingin menjadwal ulang.",
					)
				}
			}
		}

		effectiveStart := req.StartTime
		targetVehicleID := before.VehicleID
		if changingVehicle {
			targetVehicleID = *req.VehicleID
		}

		if before.Status == "CHECKED_OUT" {
			if changingVehicle {
				return pkg.NewAppError(http.StatusConflict, "CHECKED_OUT_EXTEND_ONLY", "Booking yang sedang berjalan (CHECKED_OUT) tidak dapat dipindahkan ke kendaraan lain")
			}
			diff := req.StartTime.Sub(before.StartTime)
			if diff < -time.Minute || diff > time.Minute {
				return pkg.NewAppError(http.StatusConflict, "CHECKED_OUT_EXTEND_ONLY", "Booking yang sedang berjalan (CHECKED_OUT) hanya dapat diubah waktu kembalinya")
			}
			effectiveStart = before.StartTime
		}

		if !req.EndTime.After(effectiveStart) || req.EndTime.Sub(effectiveStart) < 15*time.Minute {
			return pkg.NewAppError(http.StatusBadRequest, "INVALID_TIME_RANGE", "Waktu selesai minimal 15 menit setelah waktu mulai")
		}

		policy, err := s.repo.GetTenantPolicy(ctx, tx, meta.TenantID)
		if err != nil {
			return err
		}
		blockedEnd := req.EndTime.Add(time.Duration(policy.DefaultBufferMinutes) * time.Minute)

		if changingVehicle {
			newVehicle, err := s.repo.GetVehicle(ctx, tx, meta.TenantID, targetVehicleID)
			if err != nil {
				return err
			}
			if newVehicle == nil {
				return pkg.NewAppError(http.StatusNotFound, "VEHICLE_NOT_FOUND", "Kendaraan tujuan tidak ditemukan pada tenant ini")
			}
			if err := validateVehicleEligibility(newVehicle, policy, before.TripPurpose, before.DriverMode); err != nil {
				return err
			}
		}

		if before.DriverMode == "SELF" {
			requester, err := s.repo.GetUser(ctx, tx, meta.TenantID, before.RequesterID)
			if err != nil {
				return err
			}
			if requester != nil {
				if err := validateRequesterSIM(requester, req.EndTime); err != nil {
					return err
				}
			}
		}

		woConflict, err := s.repo.HasWorkOrderConflict(ctx, tx, meta.TenantID, targetVehicleID, effectiveStart, blockedEnd)
		if err != nil {
			return err
		}
		if woConflict {
			return pkg.NewAppError(
				http.StatusConflict,
				"BOOKING_CONFLICT_MAINTENANCE",
				"Kendaraan sedang terjadwal maintenance/work order pada rentang waktu tujuan",
			)
		}

		vehicleConflict, err := s.repo.HasActiveVehicleBookingConflict(ctx, tx, meta.TenantID, targetVehicleID, effectiveStart, blockedEnd, &bookingID)
		if err != nil {
			return err
		}
		if vehicleConflict {
			return pkg.NewAppError(
				http.StatusConflict,
				"BOOKING_CONFLICT_VEHICLE",
				fmt.Sprintf("Kendaraan sudah memiliki booking aktif yang bentrok pada rentang waktu tujuan (termasuk buffer %d menit)", policy.DefaultBufferMinutes),
			)
		}

		if before.DriverMode == "INTERNAL_DRIVER" && before.InternalDriverID != nil {
			_, hasAbsence, err := s.repo.CheckDriverSchedule(ctx, tx, meta.TenantID, *before.InternalDriverID, effectiveStart, req.EndTime)
			if err != nil {
				return err
			}
			if hasAbsence {
				return pkg.NewAppError(
					http.StatusConflict,
					"BOOKING_CONFLICT_DRIVER_SCHEDULE",
					"Supir internal pada booking ini sedang tidak masuk (CUTI/SAKIT/IZIN/ALPA) pada rentang waktu tujuan",
				)
			}
			driverConflict, err := s.repo.HasActiveDriverBookingConflict(ctx, tx, meta.TenantID, *before.InternalDriverID, effectiveStart, blockedEnd, &bookingID)
			if err != nil {
				return err
			}
			if driverConflict {
				return pkg.NewAppError(
					http.StatusConflict,
					"BOOKING_CONFLICT_DRIVER",
					fmt.Sprintf("Supir internal sudah memiliki booking atau penugasan lain yang bentrok pada rentang waktu tujuan (termasuk buffer %d menit)", policy.DefaultBufferMinutes),
				)
			}
		}

		after, err := s.repo.UpdateBookingSchedule(ctx, tx, meta.TenantID, bookingID, targetVehicleID, effectiveStart, req.EndTime, blockedEnd)
		if err != nil {
			return mapPgError(err)
		}

		auditReason := ""
		if req.Reason != nil {
			auditReason = strings.TrimSpace(*req.Reason)
		}
		if auditReason == "" {
			if changingVehicle {
				auditReason = fmt.Sprintf("Reschedule & pindah unit via papan jadwal (%s - %s)", effectiveStart.Format("02/01 15:04"), req.EndTime.Format("02/01 15:04"))
			} else {
				auditReason = fmt.Sprintf("Reschedule jadwal via papan jadwal (%s - %s)", effectiveStart.Format("02/01 15:04"), req.EndTime.Format("02/01 15:04"))
			}
		}

		if changingVehicle {
			if _, err := s.repo.InsertVehicleHistory(ctx, tx, meta.TenantID, bookingID, before.VehicleID, targetVehicleID, auditReason, *meta.UserID); err != nil {
				return err
			}
		}

		if err := s.hydrateBookingApprovals(ctx, tx, after); err != nil {
			return err
		}

		if err := aud.WriteLog(ctx, tx, aud.NewEntryFromContext(
			ctx,
			"bkg",
			"BOOKING_RESCHEDULED",
			"bkg_bookings",
			after.ID.String(),
			before,
			after,
			auditReason,
		)); err != nil {
			return err
		}

		updated = after
		return nil
	})
	if err != nil {
		return nil, err
	}

	if updated != nil {
		s.emitEvent(meta.TenantID, "booking.rescheduled", map[string]any{
			"booking_id":   updated.ID,
			"booking_code": updated.BookingCode,
			"vehicle_id":   updated.VehicleID,
			"requester_id": updated.RequesterID,
			"start_time":   updated.StartTime,
			"end_time":     updated.EndTime,
			"status":       updated.Status,
		})
	}
	return updated, nil
}

func (s *Service) validateFinalApprovalReadiness(ctx context.Context, tx pgx.Tx, tenantID uuid.UUID, b *Booking) error {
	policy, err := s.repo.GetTenantPolicy(ctx, tx, tenantID)
	if err != nil {
		return err
	}
	vehicle, err := s.repo.GetVehicle(ctx, tx, tenantID, b.VehicleID)
	if err != nil {
		return err
	}
	if vehicle == nil {
		return pkg.NewAppError(http.StatusNotFound, "VEHICLE_NOT_FOUND", "Kendaraan tidak ditemukan")
	}
	if err := validateVehicleEligibility(vehicle, policy, b.TripPurpose, b.DriverMode); err != nil {
		return err
	}
	if err := validateTripDriverPolicy(b.TripPurpose, b.DriverMode); err != nil {
		return err
	}

	woConflict, err := s.repo.HasWorkOrderConflictByRange(ctx, tx, tenantID, b.VehicleID, b.BlockedRange)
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

	vehicleConflict, err := s.repo.HasActiveVehicleBookingConflictByRange(ctx, tx, tenantID, b.VehicleID, b.BlockedRange, &b.ID)
	if err != nil {
		return err
	}
	if vehicleConflict {
		return pkg.NewAppError(
			http.StatusConflict,
			"BOOKING_CONFLICT_VEHICLE",
			"Kendaraan sudah memiliki booking aktif yang bentrok pada rentang waktu tersebut",
		)
	}

	if b.DriverMode == "SELF" {
		requester, err := s.repo.GetUser(ctx, tx, tenantID, b.RequesterID)
		if err != nil {
			return err
		}
		if requester == nil {
			return pkg.NewAppError(http.StatusNotFound, "REQUESTER_NOT_FOUND", "Data pemohon tidak ditemukan")
		}
		if err := validateRequesterSIM(requester, b.EndTime); err != nil {
			return err
		}
	}

	if b.DriverMode == "INTERNAL_DRIVER" {
		if b.InternalDriverID == nil {
			return pkg.NewAppError(
				http.StatusBadRequest,
				"INTERNAL_DRIVER_REQUIRED",
				"Supir internal wajib ditetapkan lewat PATCH /bookings/{id}/dispatch sebelum finalisasi APPROVED",
			)
		}
		exists, available, err := s.repo.DriverExistsAndAvailable(ctx, tx, tenantID, *b.InternalDriverID)
		if err != nil {
			return err
		}
		if !exists {
			return pkg.NewAppError(http.StatusNotFound, "DRIVER_NOT_FOUND", "Supir internal tidak ditemukan")
		}
		if !available {
			return pkg.NewAppError(http.StatusConflict, "DRIVER_UNAVAILABLE", "Supir internal sedang tidak tersedia")
		}

		_, hasAbsence, err := s.repo.CheckDriverSchedule(ctx, tx, tenantID, *b.InternalDriverID, b.StartTime, b.EndTime)
		if err != nil {
			return err
		}
		if hasAbsence {
			return pkg.NewAppError(
				http.StatusConflict,
				"BOOKING_CONFLICT_DRIVER_SCHEDULE",
				"Supir internal sedang tidak masuk (CUTI/SAKIT/IZIN/ALPA) pada rentang waktu tersebut",
			)
		}

		driverConflict, err := s.repo.HasActiveDriverBookingConflictByRange(ctx, tx, tenantID, *b.InternalDriverID, b.BlockedRange, &b.ID)
		if err != nil {
			return err
		}
		if driverConflict {
			return pkg.NewAppError(
				http.StatusConflict,
				"BOOKING_CONFLICT_DRIVER",
				"Supir internal sudah memiliki booking aktif yang bentrok pada rentang waktu tersebut",
			)
		}
	}

	return nil
}

func (s *Service) hydrateBookingApprovals(ctx context.Context, tx pgx.Tx, b *Booking) error {
	steps, err := s.repo.ListApprovalsByBooking(ctx, tx, b.TenantID, b.ID)
	if err != nil {
		return err
	}
	annotateApprovalSteps(b, steps)
	return nil
}

// annotateApprovalSteps derives StageType and StepLabel without modifying core 000001 DDL.
func annotateApprovalSteps(b *Booking, steps []BookingApproval) {
	if len(steps) == 0 {
		b.Approvals = nil
		b.PendingStep = nil
		return
	}

	out := make([]BookingApproval, len(steps))
	var pending *BookingApproval
	for i := range steps {
		st := steps[i]
		if st.StepOrder >= 2 {
			st.StageType = "GA_DISPATCH"
			st.StepLabel = "Dispatch GA (Unit & Supir)"
		} else if st.ApproverID == b.RequesterID {
			st.StageType = "REQUESTER_CONFIRMATION"
			st.StepLabel = "Konfirmasi Pemohon (Unit & Supir)"
		} else if len(steps) == 1 && st.ApproverRole != nil && (*st.ApproverRole == "ADMIN_GA" || *st.ApproverRole == "SUPER_ADMIN") {
			st.StageType = "GA_DISPATCH"
			st.StepLabel = "Dispatch GA (Unit & Supir)"
		} else {
			st.StageType = "SUPERVISOR_APPROVAL"
			st.StepLabel = "Approval Atasan"
		}
		out[i] = st
		if pending == nil && b.Status == "PENDING_APPROVAL" && st.Decision == "PENDING" {
			copied := out[i]
			pending = &copied
		}
	}

	b.Approvals = out
	b.PendingStep = pending
}

func isValidDriverMode(dm string) bool {
	switch dm {
	case "SELF", "INTERNAL_DRIVER", "EXTERNAL_DRIVER", "VENDOR_DRIVER":
		return true
	default:
		return false
	}
}

func validateRequesterSIM(requester *UserInfo, tripEnd time.Time) error {
	if isBlankPtr(requester.SimNumber) {
		return pkg.NewAppError(
			http.StatusUnprocessableEntity,
			"REQUESTER_SIM_REQUIRED",
			"Pemohon belum memiliki data SIM aktif untuk mode SELF; pilih INTERNAL_DRIVER atau EXTERNAL_DRIVER",
		)
	}
	if isBlankPtr(requester.SimExpiryDate) {
		return pkg.NewAppError(
			http.StatusUnprocessableEntity,
			"REQUESTER_SIM_EXPIRED",
			"Tanggal masa berlaku SIM pemohon tidak tersedia untuk mode SELF",
		)
	}
	expiryStr := strings.TrimSpace(*requester.SimExpiryDate)
	expiryDate, err := time.Parse("2006-01-02", expiryStr)
	if err != nil {
		return pkg.NewAppError(
			http.StatusUnprocessableEntity,
			"REQUESTER_SIM_EXPIRED",
			"Format tanggal masa berlaku SIM pemohon tidak valid",
		)
	}

	wib := time.FixedZone("WIB", 7*3600)
	todayStr := time.Now().In(wib).Format("2006-01-02")
	tripEndStr := tripEnd.In(wib).Format("2006-01-02")
	expFormatted := expiryDate.Format("2006-01-02")
	if expFormatted < todayStr || expFormatted < tripEndStr {
		return pkg.NewAppError(
			http.StatusUnprocessableEntity,
			"REQUESTER_SIM_EXPIRED",
			fmt.Sprintf("SIM pemohon (%s) sudah kedaluwarsa atau berakhir sebelum perjalanan selesai (%s)", *requester.SimNumber, expFormatted),
		)
	}
	return nil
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

func validateTripDriverPolicy(tripPurpose, driverMode string) error {
	if tripPurpose == "PRIBADI" && driverMode == "INTERNAL_DRIVER" {
		return pkg.NewAppError(
			http.StatusForbidden,
			"INTERNAL_DRIVER_NOT_ALLOWED_FOR_PERSONAL",
			"Perjalanan PRIBADI tidak dapat menggunakan supir dinas kantor (INTERNAL_DRIVER). Gunakan SELF atau EXTERNAL_DRIVER (jika meminta bantuan supir secara pribadi, lengkapi data & Digital Waiver sebagai EXTERNAL_DRIVER).",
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
		case "excl_bkg_driver_assign_overlap":
			return pkg.WrapAppError(
				http.StatusConflict,
				"DRIVER_ASSIGNMENT_CONFLICT",
				"Supir internal sudah memiliki penugasan aktif yang bentrok pada rentang waktu tersebut",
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

func stripMediaSigPtr(s *string) *string {
	if s == nil {
		return nil
	}
	clean := strings.TrimSpace(pkg.StripMediaSignature(*s))
	if clean == "" {
		return nil
	}
	return &clean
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
