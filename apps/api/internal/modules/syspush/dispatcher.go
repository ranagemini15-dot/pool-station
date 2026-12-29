package syspush

import (
	"context"
	"fmt"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"

	"pool-station/api/internal/pkg"
)

func strFromPayload(m map[string]any, key string) string {
	if m == nil {
		return ""
	}
	v, ok := m[key]
	if !ok || v == nil {
		return ""
	}
	return strings.TrimSpace(fmt.Sprint(v))
}

func boolFromPayload(m map[string]any, key string) bool {
	if m == nil {
		return false
	}
	b, ok := m[key].(bool)
	return ok && b
}

func uuidFromPayload(m map[string]any, key string) uuid.UUID {
	s := strFromPayload(m, key)
	if s == "" {
		return uuid.Nil
	}
	id, err := uuid.Parse(s)
	if err != nil {
		return uuid.Nil
	}
	return id
}

// HandleEvent receives events from the backend event bus and sends FCM push notifications asynchronously.
func (s *Service) HandleEvent(_ context.Context, tenantID uuid.UUID, eventName string, payload map[string]any) {
	if tenantID == uuid.Nil || eventName == "" {
		return
	}
	go func() {
		bgCtx, cancel := context.WithTimeout(context.Background(), 20*time.Second)
		defer cancel()
		s.dispatchEventSync(bgCtx, tenantID, eventName, payload)
	}()
}

func (s *Service) dispatchEventSync(ctx context.Context, tenantID uuid.UUID, eventName string, payload map[string]any) {
	bookingCode := strFromPayload(payload, "booking_code")
	assignmentCode := strFromPayload(payload, "assignment_code")
	destination := strFromPayload(payload, "destination")
	plate := strFromPayload(payload, "plate_number")
	status := strings.ToUpper(strFromPayload(payload, "status"))
	clearance := strings.ToUpper(strFromPayload(payload, "driver_clearance_status"))
	isEmergency := boolFromPayload(payload, "is_emergency")
	reqUID := uuidFromPayload(payload, "requester_id")
	driverID := uuidFromPayload(payload, "internal_driver_id")
	if driverID == uuid.Nil {
		driverID = uuidFromPayload(payload, "driver_id")
	}
	driverUID := uuidFromPayload(payload, "driver_user_id")

	resolveTarget := func(fn func(tx pgx.Tx) []uuid.UUID) []uuid.UUID {
		var ids []uuid.UUID
		_ = pkg.WithTenantTx(ctx, s.pool, tenantID, func(tx pgx.Tx) error {
			ids = fn(tx)
			return nil
		})
		return ids
	}

	switch eventName {
	case "booking.created":
		if status == "PENDING_APPROVAL" {
			targets := resolveTarget(func(tx pgx.Tx) []uuid.UUID {
				out := s.resolveRoleUserIDs(ctx, tx, tenantID, "ADMIN_GA")
				if reqUID != uuid.Nil {
					out = append(out, s.resolveSupervisorAndDelegates(ctx, tx, tenantID, reqUID)...)
				}
				return out
			})
			title := "Permintaan Approval Booking Baru"
			if isEmergency {
				title = "🚨 Permintaan Booking Darurat"
			}
			body := fmt.Sprintf("Tiket %s menunggu persetujuan", bookingCode)
			if destination != "" {
				body += " — tujuan " + destination
			}
			s.SendToUsers(ctx, tenantID, targets, PushPayload{
				EventType: eventName,
				Title:     title,
				Body:      body,
				Urgent:    isEmergency,
				Route:     "/approval",
				Data:      map[string]string{"booking_code": bookingCode},
			})
		}
		if driverID != uuid.Nil && (isEmergency || status == "APPROVED") {
			targets := resolveTarget(func(tx pgx.Tx) []uuid.UUID {
				uid := s.resolveDriverUserID(ctx, tx, tenantID, driverID)
				if uid == uuid.Nil {
					return nil
				}
				return []uuid.UUID{uid}
			})
			title := "Penugasan Mobil Pool Baru"
			if isEmergency {
				title = "🚨 Penugasan Darurat (Break-Glass)"
			}
			body := fmt.Sprintf("Anda ditugaskan pada %s", bookingCode)
			if destination != "" {
				body += " tujuan " + destination
			}
			s.SendToUsers(ctx, tenantID, targets, PushPayload{
				EventType: eventName,
				Title:     title,
				Body:      body,
				Urgent:    isEmergency,
				Route:     "/driver",
				Data:      map[string]string{"booking_code": bookingCode},
			})
		}

	case "booking.approval_step_passed":
		targets := resolveTarget(func(tx pgx.Tx) []uuid.UUID {
			return s.resolveRoleUserIDs(ctx, tx, tenantID, "ADMIN_GA")
		})
		s.SendToUsers(ctx, tenantID, targets, PushPayload{
			EventType: eventName,
			Title:     "Booking Menunggu Finalisasi GA",
			Body:      fmt.Sprintf("Atasan telah menyetujui %s. Silakan dispatch unit & supir.", bookingCode),
			Urgent:    false,
			Route:     "/approval",
			Data:      map[string]string{"booking_code": bookingCode},
		})

	case "booking.approved", "booking.dispatched":
		if reqUID != uuid.Nil {
			title := "Booking Disetujui"
			body := fmt.Sprintf("Pengajuan %s telah disetujui.", bookingCode)
			if eventName == "booking.dispatched" {
				title = "Unit & Supir Ditetapkan"
				body = fmt.Sprintf("Tiket %s telah di-dispatch oleh Admin GA.", bookingCode)
			}
			s.SendToUsers(ctx, tenantID, []uuid.UUID{reqUID}, PushPayload{
				EventType: eventName,
				Title:     title,
				Body:      body,
				Urgent:    false,
				Route:     "/vehicles",
				Data:      map[string]string{"booking_code": bookingCode},
			})
		}
		if driverID != uuid.Nil {
			targets := resolveTarget(func(tx pgx.Tx) []uuid.UUID {
				uid := s.resolveDriverUserID(ctx, tx, tenantID, driverID)
				if uid == uuid.Nil {
					return nil
				}
				return []uuid.UUID{uid}
			})
			body := fmt.Sprintf("Penugasan baru %s siap dikonfirmasi di tab Tugas.", bookingCode)
			if destination != "" {
				body = fmt.Sprintf("Penugasan baru %s tujuan %s siap dikonfirmasi.", bookingCode, destination)
			}
			s.SendToUsers(ctx, tenantID, targets, PushPayload{
				EventType: eventName,
				Title:     "Penugasan Mobil Pool Baru",
				Body:      body,
				Urgent:    isEmergency,
				Route:     "/driver",
				Data:      map[string]string{"booking_code": bookingCode},
			})
		}

	case "booking.rejected":
		if reqUID != uuid.Nil {
			s.SendToUsers(ctx, tenantID, []uuid.UUID{reqUID}, PushPayload{
				EventType: eventName,
				Title:     "Booking Ditolak",
				Body:      fmt.Sprintf("Pengajuan %s ditolak. Silakan cek catatan pada aplikasi.", bookingCode),
				Urgent:    false,
				Route:     "/vehicles",
				Data:      map[string]string{"booking_code": bookingCode},
			})
		}

	case "booking.rescheduled":
		targets := resolveTarget(func(tx pgx.Tx) []uuid.UUID {
			out := make([]uuid.UUID, 0, 2)
			if reqUID != uuid.Nil {
				out = append(out, reqUID)
			}
			if driverID != uuid.Nil {
				if uid := s.resolveDriverUserID(ctx, tx, tenantID, driverID); uid != uuid.Nil {
					out = append(out, uid)
				}
			}
			return out
		})
		s.SendToUsers(ctx, tenantID, targets, PushPayload{
			EventType: eventName,
			Title:     "Jadwal Perjalanan Diperbarui",
			Body:      fmt.Sprintf("Jadwal tiket %s telah diubah oleh Admin GA.", bookingCode),
			Urgent:    false,
			Route:     "/driver",
			Data:      map[string]string{"booking_code": bookingCode},
		})

	case "driver_assignment.created", "driver_assignment.rescheduled":
		uid := driverUID
		if uid == uuid.Nil && driverID != uuid.Nil {
			ids := resolveTarget(func(tx pgx.Tx) []uuid.UUID {
				u := s.resolveDriverUserID(ctx, tx, tenantID, driverID)
				if u == uuid.Nil {
					return nil
				}
				return []uuid.UUID{u}
			})
			if len(ids) > 0 {
				uid = ids[0]
			}
		}
		if uid != uuid.Nil {
			title := "Penugasan Supir Baru"
			body := fmt.Sprintf("Tugas %s siap dikonfirmasi di tab Tugas.", assignmentCode)
			if eventName == "driver_assignment.rescheduled" {
				title = "Jadwal Tugas Supir Diperbarui"
				body = fmt.Sprintf("Jadwal tugas %s telah diubah oleh Admin GA.", assignmentCode)
			}
			s.SendToUsers(ctx, tenantID, []uuid.UUID{uid}, PushPayload{
				EventType: eventName,
				Title:     title,
				Body:      body,
				Urgent:    false,
				Route:     "/driver",
				Data:      map[string]string{"assignment_code": assignmentCode},
			})
		}

	case "driver.appeal_created":
		targets := resolveTarget(func(tx pgx.Tx) []uuid.UUID {
			return s.resolveRoleUserIDs(ctx, tx, tenantID, "ADMIN_GA")
		})
		s.SendToUsers(ctx, tenantID, targets, PushPayload{
			EventType: eventName,
			Title:     "Banding Supir Baru Masuk",
			Body:      "Ada pengajuan banding penugasan dari supir yang menunggu tinjauan GA.",
			Urgent:    true,
			Route:     "/driver",
		})

	case "driver.appeal_reviewed":
		decision := strings.ToUpper(strFromPayload(payload, "decision"))
		if origUID := uuidFromPayload(payload, "original_driver_user_id"); origUID != uuid.Nil {
			body := "Banding Anda telah ditinjau oleh Admin GA."
			if decision == "APPROVE" {
				body = "Banding Anda disetujui oleh Admin GA."
			} else if decision == "REJECT" {
				body = "Banding Anda ditolak. Mohon tetap jalankan penugasan sesuai jadwal."
			}
			s.SendToUsers(ctx, tenantID, []uuid.UUID{origUID}, PushPayload{
				EventType: eventName,
				Title:     "Hasil Banding Supir",
				Body:      body,
				Urgent:    true,
				Route:     "/driver",
			})
		}
		if repUID := uuidFromPayload(payload, "replacement_driver_user_id"); repUID != uuid.Nil {
			s.SendToUsers(ctx, tenantID, []uuid.UUID{repUID}, PushPayload{
				EventType: eventName,
				Title:     "Tugas Pengganti Baru",
				Body:      "Anda ditunjuk sebagai supir pengganti. Mohon konfirmasi di tab Tugas.",
				Urgent:    true,
				Route:     "/driver",
			})
		}

	case "handover.post_checkin", "driver_assignment.status_updated":
		if clearance == "NO_GO" {
			targets := resolveTarget(func(tx pgx.Tx) []uuid.UUID {
				return s.resolveRoleUserIDs(ctx, tx, tenantID, "ADMIN_GA", "SUPER_ADMIN")
			})
			ref := bookingCode
			if ref == "" {
				ref = assignmentCode
			}
			body := fmt.Sprintf("Trip %s ditutup dengan status NO GO.", ref)
			if plate != "" {
				body = fmt.Sprintf("Unit %s (%s) dinyatakan NO GO & dikunci Maintenance.", plate, ref)
			}
			s.SendToUsers(ctx, tenantID, targets, PushPayload{
				EventType: "mel.no_go",
				Title:     "MEL NO GO — Perlu Tindak Lanjut Kritis",
				Body:      body,
				Urgent:    true,
				Route:     "/vehicles",
				Data:      map[string]string{"ref_code": ref, "plate_number": plate},
			})
		}
	}
}

// NotifyGPSWatchdogAlert satisfies sopflow.AlertNotifier for 10m GPS silence alerts.
func (s *Service) NotifyGPSWatchdogAlert(ctx context.Context, tenantID uuid.UUID, bookingCode, _, subjectName, plateNumber string, silenceMins int) {
	var targets []uuid.UUID
	_ = pkg.WithTenantTx(ctx, s.pool, tenantID, func(tx pgx.Tx) error {
		targets = s.resolveRoleUserIDs(ctx, tx, tenantID, "ADMIN_GA")
		var drvUID uuid.NullUUID
		_ = tx.QueryRow(ctx, `
			SELECT d.user_id
			FROM bkg_bookings b
			JOIN emp_driver d ON d.id = b.internal_driver_id AND d.tenant_id = b.tenant_id
			WHERE b.tenant_id = $1 AND b.booking_code = $2
			LIMIT 1
		`, tenantID, bookingCode).Scan(&drvUID)
		if drvUID.Valid {
			targets = append(targets, drvUID.UUID)
		}
		return nil
	})
	body := fmt.Sprintf("Sinyal GPS %s (%s / %s) tidak aktif selama %d menit.", plateNumber, bookingCode, subjectName, silenceMins)
	s.SendToUsers(ctx, tenantID, targets, PushPayload{
		EventType: "watchdog.gps_silence",
		Title:     fmt.Sprintf("GPS Mati %d Menit", silenceMins),
		Body:      body,
		Urgent:    true,
		Route:     "/driver",
		Data:      map[string]string{"booking_code": bookingCode, "plate_number": plateNumber},
	})
}

// NotifyKeyOverdueAlert satisfies sopflow.AlertNotifier for >30m key return overdue alerts.
func (s *Service) NotifyKeyOverdueAlert(ctx context.Context, tenantID uuid.UUID, bookingCode, _, subjectName, plateNumber string, overdueMins int) {
	var targets []uuid.UUID
	_ = pkg.WithTenantTx(ctx, s.pool, tenantID, func(tx pgx.Tx) error {
		targets = s.resolveRoleUserIDs(ctx, tx, tenantID, "SECURITY", "ADMIN_GA")
		var drvUID uuid.NullUUID
		_ = tx.QueryRow(ctx, `
			SELECT d.user_id
			FROM bkg_bookings b
			JOIN emp_driver d ON d.id = b.internal_driver_id AND d.tenant_id = b.tenant_id
			WHERE b.tenant_id = $1 AND b.booking_code = $2
			LIMIT 1
		`, tenantID, bookingCode).Scan(&drvUID)
		if drvUID.Valid {
			targets = append(targets, drvUID.UUID)
		}
		return nil
	})
	body := fmt.Sprintf("Kunci/STNK/E-Toll %s (%s / %s) belum diserahkan setelah %d menit masuk pool.", plateNumber, bookingCode, subjectName, overdueMins)
	s.SendToUsers(ctx, tenantID, targets, PushPayload{
		EventType: "watchdog.key_overdue",
		Title:     fmt.Sprintf("Kunci Terlambat %d Menit", overdueMins),
		Body:      body,
		Urgent:    true,
		Route:     "/handover",
		Data:      map[string]string{"booking_code": bookingCode, "plate_number": plateNumber},
	})
}
