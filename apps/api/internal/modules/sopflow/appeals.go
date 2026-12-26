package sopflow

import (
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"sort"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
)

// DriverAppealItem represents an appeal submitted by an internal driver for Admin GA review.
type DriverAppealItem struct {
	ID               uuid.UUID  `json:"id"`
	TaskKind         string     `json:"task_kind"`
	TaskID           uuid.UUID  `json:"task_id"`
	TaskCode         string     `json:"task_code"`
	TaskStatus       string     `json:"task_status"`
	DriverID         uuid.UUID  `json:"driver_id"`
	DriverUserID     uuid.UUID  `json:"driver_user_id"`
	DriverName       string     `json:"driver_name"`
	DriverEmployeeID string     `json:"driver_employee_id"`
	RequesterName    string     `json:"requester_name"`
	VehicleLabel     string     `json:"vehicle_label"`
	Destination      string     `json:"destination"`
	StartTime        time.Time  `json:"start_time"`
	EndTime          time.Time  `json:"end_time"`
	IsEmergency      bool       `json:"is_emergency"`
	AckStatus        string     `json:"ack_status"`
	AppealCategory   string     `json:"appeal_category"`
	AppealReason     string     `json:"appeal_reason"`
	AppealedAt       time.Time  `json:"appealed_at"`
	ReviewedByName   *string    `json:"reviewed_by_name,omitempty"`
	ReviewedAt       *time.Time `json:"reviewed_at,omitempty"`
	ReviewNotes      *string    `json:"review_notes,omitempty"`
}

// ReviewDriverAppealRequest is the payload for POST /api/v1/driver/appeals/{kind}/{id}/review.
type ReviewDriverAppealRequest struct {
	Decision            string     `json:"decision"`
	ReplacementDriverID *uuid.UUID `json:"replacement_driver_id,omitempty"`
	ReviewNotes         string     `json:"review_notes,omitempty"`
}

// ListDriverAppeals handles GET /api/v1/driver/appeals (Admin GA / Super Admin queue).
func (h *Handler) ListDriverAppeals(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}

	statusFilter := strings.ToUpper(strings.TrimSpace(r.URL.Query().Get("status")))
	switch statusFilter {
	case "", "ALL", "APPEALED", "APPEAL_APPROVED", "APPEAL_REJECTED":
	default:
		writeErr(w, http.StatusBadRequest, "INVALID_STATUS", "status harus ALL, APPEALED, APPEAL_APPROVED, atau APPEAL_REJECTED.")
		return
	}

	var (
		items        []DriverAppealItem
		pendingCount int
	)

	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		_ = tx.QueryRow(ctx, `
			SELECT COUNT(*)
			FROM ops_driver_acknowledgements
			WHERE tenant_id = $1 AND ack_status = 'APPEALED'
		`, tenantID).Scan(&pendingCount)

		items = make([]DriverAppealItem, 0)

		// 1. POOL_BOOKING appeals
		poolQuery := `
			SELECT
				ack.id, ack.task_kind, ack.task_id,
				b.booking_code, b.status::text,
				COALESCE(d.id, '00000000-0000-0000-0000-000000000000'::uuid),
				ack.driver_user_id, du.full_name, du.employee_id,
				ru.full_name,
				TRIM(v.plate_number || ' — ' || v.brand || ' ' || v.model),
				b.destination, b.start_time, b.end_time,
				COALESCE(b.is_emergency, FALSE),
				ack.ack_status,
				COALESCE(ack.appeal_category, 'OTHER'),
				COALESCE(ack.appeal_reason, ''),
				COALESCE(ack.appealed_at, ack.updated_at),
				rv.full_name, ack.reviewed_at, ack.review_notes
			FROM ops_driver_acknowledgements ack
			JOIN bkg_bookings b ON b.id = ack.task_id AND b.tenant_id = ack.tenant_id
			JOIN emp_user du ON du.id = ack.driver_user_id AND du.tenant_id = ack.tenant_id
			LEFT JOIN emp_driver d ON d.user_id = ack.driver_user_id AND d.tenant_id = ack.tenant_id
			JOIN emp_user ru ON ru.id = b.requester_id AND ru.tenant_id = ack.tenant_id
			JOIN flt_vehicles v ON v.id = b.vehicle_id AND v.tenant_id = ack.tenant_id
			LEFT JOIN emp_user rv ON rv.id = ack.reviewed_by AND rv.tenant_id = ack.tenant_id
			WHERE ack.tenant_id = $1
			  AND ack.task_kind = 'POOL_BOOKING'
			  AND ack.ack_status IN ('APPEALED', 'APPEAL_APPROVED', 'APPEAL_REJECTED')
		`
		poolArgs := []any{tenantID}
		if statusFilter != "" && statusFilter != "ALL" {
			poolQuery += ` AND ack.ack_status = $2`
			poolArgs = append(poolArgs, statusFilter)
		}
		poolRows, qErr := tx.Query(ctx, poolQuery, poolArgs...)
		if qErr != nil {
			return qErr
		}
		for poolRows.Next() {
			var it DriverAppealItem
			var rvName, rvNotes sql.NullString
			var rvAt sql.NullTime
			if err := poolRows.Scan(
				&it.ID, &it.TaskKind, &it.TaskID,
				&it.TaskCode, &it.TaskStatus,
				&it.DriverID, &it.DriverUserID, &it.DriverName, &it.DriverEmployeeID,
				&it.RequesterName, &it.VehicleLabel,
				&it.Destination, &it.StartTime, &it.EndTime,
				&it.IsEmergency,
				&it.AckStatus, &it.AppealCategory, &it.AppealReason, &it.AppealedAt,
				&rvName, &rvAt, &rvNotes,
			); err != nil {
				poolRows.Close()
				return err
			}
			if rvName.Valid {
				s := rvName.String
				it.ReviewedByName = &s
			}
			if rvAt.Valid {
				t := rvAt.Time
				it.ReviewedAt = &t
			}
			if rvNotes.Valid {
				s := rvNotes.String
				it.ReviewNotes = &s
			}
			items = append(items, it)
		}
		poolRows.Close()
		if err := poolRows.Err(); err != nil {
			return err
		}

		// 2. DRIVER_ASSIGNMENT (non-pool) appeals
		asgQuery := `
			SELECT
				ack.id, ack.task_kind, ack.task_id,
				da.assignment_code, da.status,
				COALESCE(d.id, da.driver_id),
				ack.driver_user_id, du.full_name, du.employee_id,
				ru.full_name,
				da.vehicle_note,
				da.destination, da.start_time, da.end_time,
				FALSE,
				ack.ack_status,
				COALESCE(ack.appeal_category, 'OTHER'),
				COALESCE(ack.appeal_reason, ''),
				COALESCE(ack.appealed_at, ack.updated_at),
				rv.full_name, ack.reviewed_at, ack.review_notes
			FROM ops_driver_acknowledgements ack
			JOIN bkg_driver_assignments da ON da.id = ack.task_id AND da.tenant_id = ack.tenant_id
			JOIN emp_user du ON du.id = ack.driver_user_id AND du.tenant_id = ack.tenant_id
			LEFT JOIN emp_driver d ON d.user_id = ack.driver_user_id AND d.tenant_id = ack.tenant_id
			JOIN emp_user ru ON ru.id = da.requester_id AND ru.tenant_id = ack.tenant_id
			LEFT JOIN emp_user rv ON rv.id = ack.reviewed_by AND rv.tenant_id = ack.tenant_id
			WHERE ack.tenant_id = $1
			  AND ack.task_kind = 'DRIVER_ASSIGNMENT'
			  AND ack.ack_status IN ('APPEALED', 'APPEAL_APPROVED', 'APPEAL_REJECTED')
		`
		asgArgs := []any{tenantID}
		if statusFilter != "" && statusFilter != "ALL" {
			asgQuery += ` AND ack.ack_status = $2`
			asgArgs = append(asgArgs, statusFilter)
		}
		asgRows, qErr := tx.Query(ctx, asgQuery, asgArgs...)
		if qErr != nil {
			return qErr
		}
		for asgRows.Next() {
			var it DriverAppealItem
			var rvName, rvNotes sql.NullString
			var rvAt sql.NullTime
			if err := asgRows.Scan(
				&it.ID, &it.TaskKind, &it.TaskID,
				&it.TaskCode, &it.TaskStatus,
				&it.DriverID, &it.DriverUserID, &it.DriverName, &it.DriverEmployeeID,
				&it.RequesterName, &it.VehicleLabel,
				&it.Destination, &it.StartTime, &it.EndTime,
				&it.IsEmergency,
				&it.AckStatus, &it.AppealCategory, &it.AppealReason, &it.AppealedAt,
				&rvName, &rvAt, &rvNotes,
			); err != nil {
				asgRows.Close()
				return err
			}
			if rvName.Valid {
				s := rvName.String
				it.ReviewedByName = &s
			}
			if rvAt.Valid {
				t := rvAt.Time
				it.ReviewedAt = &t
			}
			if rvNotes.Valid {
				s := rvNotes.String
				it.ReviewNotes = &s
			}
			items = append(items, it)
		}
		asgRows.Close()
		return asgRows.Err()
	})
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "APPEALS_LIST_FAILED", err.Error())
		return
	}

	sort.Slice(items, func(i, j int) bool {
		pi := 1
		if items[i].AckStatus == "APPEALED" {
			pi = 0
		}
		pj := 1
		if items[j].AckStatus == "APPEALED" {
			pj = 0
		}
		if pi != pj {
			return pi < pj
		}
		return items[i].AppealedAt.After(items[j].AppealedAt)
	})

	writeOK(w, http.StatusOK, "Daftar banding supir berhasil dimuat.", map[string]any{
		"pending_count": pendingCount,
		"total":         len(items),
		"items":         items,
	})
}

// ReviewDriverAppeal handles POST /api/v1/driver/appeals/{kind}/{id}/review.
func (h *Handler) ReviewDriverAppeal(w http.ResponseWriter, r *http.Request) {
	ctx := r.Context()
	tenantID, _, _, err := h.resolveTenant(ctx, r)
	if err != nil {
		writeErr(w, http.StatusBadRequest, "TENANT_REQUIRED", "Tenant tidak valid.")
		return
	}
	actorID, role, platform := actorFromReq(r)
	if actorID == nil {
		writeErr(w, http.StatusUnauthorized, "UNAUTHORIZED", "Identitas Admin GA wajib diisi.")
		return
	}
	if !strings.EqualFold(role, "ADMIN_GA") && !strings.EqualFold(role, "SUPER_ADMIN") {
		writeErr(w, http.StatusForbidden, "FORBIDDEN", "Hanya ADMIN_GA atau SUPER_ADMIN yang dapat memproses banding supir.")
		return
	}
	taskKind, ok := normalizeTaskKindParam(chi.URLParam(r, "kind"))
	if !ok {
		writeErr(w, http.StatusBadRequest, "INVALID_TASK_KIND", "kind harus 'pool' atau 'assignment'.")
		return
	}
	taskID, err := uuid.Parse(chi.URLParam(r, "id"))
	if err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_TASK_ID", "UUID tugas tidak valid.")
		return
	}

	var req ReviewDriverAppealRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_JSON", "Payload review banding tidak valid.")
		return
	}

	decision := strings.ToUpper(strings.TrimSpace(req.Decision))
	if decision != "APPROVED" && decision != "REJECTED" {
		writeErr(w, http.StatusUnprocessableEntity, "INVALID_DECISION", "decision harus APPROVED atau REJECTED.")
		return
	}
	notes := strings.TrimSpace(req.ReviewNotes)
	if decision == "REJECTED" && len(notes) < 3 {
		writeErr(w, http.StatusUnprocessableEntity, "REVIEW_NOTES_REQUIRED", "Catatan alasan penolakan banding wajib diisi minimal 3 karakter.")
		return
	}

	var (
		taskCode      string
		nextAckStatus string
		replacedID    *uuid.UUID
		driverUserID  uuid.UUID
	)

	err = h.withTenantTx(ctx, tenantID, func(tx pgx.Tx) error {
		var (
			ackID        uuid.UUID
			ackStatus    string
			taskStatus   string
			destination  string
			startTime    time.Time
			endTime      time.Time
			blockedRange string
			isEmergency  bool
			oldDriverID  uuid.UUID
		)

		if taskKind == "POOL_BOOKING" {
			err := tx.QueryRow(ctx, `
				SELECT b.booking_code, b.status::text, b.destination, b.start_time, b.end_time,
				       b.blocked_range::text, COALESCE(b.is_emergency, FALSE),
				       COALESCE(b.internal_driver_id, '00000000-0000-0000-0000-000000000000'::uuid)
				FROM bkg_bookings b
				WHERE b.tenant_id = $1 AND b.id = $2
				FOR UPDATE
			`, tenantID, taskID).Scan(&taskCode, &taskStatus, &destination, &startTime, &endTime, &blockedRange, &isEmergency, &oldDriverID)
			if err != nil {
				return errors.New("NOT_FOUND:Booking pool tidak ditemukan.")
			}
			if taskStatus == "CHECKED_OUT" || taskStatus == "COMPLETED" || taskStatus == "CANCELLED" || taskStatus == "REJECTED" {
				return fmt.Errorf("CONFLICT:Banding tidak dapat diproses karena booking sudah berstatus %s.", taskStatus)
			}
		} else {
			err := tx.QueryRow(ctx, `
				SELECT da.assignment_code, da.status, da.destination, da.start_time, da.end_time,
				       da.blocked_range::text, da.driver_id
				FROM bkg_driver_assignments da
				WHERE da.tenant_id = $1 AND da.id = $2
				FOR UPDATE
			`, tenantID, taskID).Scan(&taskCode, &taskStatus, &destination, &startTime, &endTime, &blockedRange, &oldDriverID)
			if err != nil {
				return errors.New("NOT_FOUND:Penugasan supir non-pool tidak ditemukan.")
			}
			if taskStatus == "IN_PROGRESS" || taskStatus == "COMPLETED" || taskStatus == "CANCELLED" {
				return fmt.Errorf("CONFLICT:Banding tidak dapat diproses karena penugasan sudah berstatus %s.", taskStatus)
			}
		}

		// Lock the active APPEALED row
		err = tx.QueryRow(ctx, `
			SELECT id, driver_user_id, ack_status
			FROM ops_driver_acknowledgements
			WHERE tenant_id = $1 AND task_kind = $2 AND task_id = $3 AND ack_status = 'APPEALED'
			ORDER BY appealed_at DESC NULLS LAST, updated_at DESC
			LIMIT 1
			FOR UPDATE
		`, tenantID, taskKind, taskID).Scan(&ackID, &driverUserID, &ackStatus)
		if err != nil {
			return errors.New("NOT_FOUND:Pengajuan banding aktif (APPEALED) untuk tugas ini tidak ditemukan.")
		}

		if decision == "APPROVED" {
			nextAckStatus = "APPEAL_APPROVED"

			hasReplacement := req.ReplacementDriverID != nil && *req.ReplacementDriverID != uuid.Nil
			if taskKind == "DRIVER_ASSIGNMENT" && !hasReplacement {
				return errors.New("VALIDATION:Untuk penugasan non-pool, wajib memilih supir pengganti saat menyetujui banding.")
			}

			var newDriverUserID uuid.UUID
			if hasReplacement {
				newDriverID := *req.ReplacementDriverID
				if newDriverID == oldDriverID {
					return errors.New("VALIDATION:Supir pengganti harus berbeda dengan supir yang mengajukan banding.")
				}

				var available bool
				err := tx.QueryRow(ctx, `
					SELECT user_id, is_available
					FROM emp_driver
					WHERE tenant_id = $1 AND id = $2
				`, tenantID, newDriverID).Scan(&newDriverUserID, &available)
				if err != nil {
					return errors.New("NOT_FOUND:Supir pengganti tidak ditemukan.")
				}
				if !available {
					return errors.New("CONFLICT:Supir pengganti sedang tidak tersedia.")
				}

				var hasAbsence bool
				_ = tx.QueryRow(ctx, `
					SELECT EXISTS (
						SELECT 1 FROM emp_driver_schedules
						WHERE tenant_id = $1 AND driver_id = $2
						  AND (
							schedule_type IN ('LEAVE'::public.driver_schedule_type, 'SICK'::public.driver_schedule_type, 'PERMIT'::public.driver_schedule_type)
							OR (schedule_type = 'OFF'::public.driver_schedule_type AND LOWER(COALESCE(notes, '')) ~ '(alpa|alpha|mangkir|tanpa keterangan)')
						  )
						  AND time_range && tstzrange($3, $4, '[)')
					)
				`, tenantID, newDriverID, startTime, endTime).Scan(&hasAbsence)
				if hasAbsence {
					return errors.New("CONFLICT:Supir pengganti sedang cuti/sakit/izin/alpa pada rentang jadwal tugas ini.")
				}

				var hasConflict bool
				if taskKind == "POOL_BOOKING" {
					_ = tx.QueryRow(ctx, `
						SELECT (
							EXISTS (
								SELECT 1 FROM bkg_bookings
								WHERE tenant_id = $1 AND internal_driver_id = $2 AND id <> $3
								  AND status IN ('APPROVED'::public.booking_status, 'CHECKED_OUT'::public.booking_status)
								  AND blocked_range && $4::tstzrange
							) OR EXISTS (
								SELECT 1 FROM bkg_driver_assignments
								WHERE tenant_id = $1 AND driver_id = $2
								  AND status IN ('SCHEDULED', 'IN_PROGRESS')
								  AND blocked_range && $4::tstzrange
							)
						)
					`, tenantID, newDriverID, taskID, blockedRange).Scan(&hasConflict)
				} else {
					_ = tx.QueryRow(ctx, `
						SELECT (
							EXISTS (
								SELECT 1 FROM bkg_bookings
								WHERE tenant_id = $1 AND internal_driver_id = $2
								  AND status IN ('APPROVED'::public.booking_status, 'CHECKED_OUT'::public.booking_status)
								  AND blocked_range && $4::tstzrange
							) OR EXISTS (
								SELECT 1 FROM bkg_driver_assignments
								WHERE tenant_id = $1 AND driver_id = $2 AND id <> $3
								  AND status IN ('SCHEDULED', 'IN_PROGRESS')
								  AND blocked_range && $4::tstzrange
							)
						)
					`, tenantID, newDriverID, taskID, blockedRange).Scan(&hasConflict)
				}
				if hasConflict {
					return errors.New("CONFLICT:Supir pengganti sudah memiliki jadwal booking/penugasan yang bentrok pada rentang waktu ini.")
				}

				if taskKind == "POOL_BOOKING" {
					_, uErr := tx.Exec(ctx, `
						UPDATE bkg_bookings
						SET internal_driver_id = $3, updated_at = NOW()
						WHERE tenant_id = $1 AND id = $2
					`, tenantID, taskID, newDriverID)
					if uErr != nil {
						var pgErr *pgconn.PgError
						if errors.As(uErr, &pgErr) && pgErr.Code == "23P01" {
							return errors.New("CONFLICT:Supir pengganti bentrok jadwal di database.")
						}
						return uErr
					}
				} else {
					_, uErr := tx.Exec(ctx, `
						UPDATE bkg_driver_assignments
						SET driver_id = $3, updated_at = NOW()
						WHERE tenant_id = $1 AND id = $2
					`, tenantID, taskID, newDriverID)
					if uErr != nil {
						var pgErr *pgconn.PgError
						if errors.As(uErr, &pgErr) && pgErr.Code == "23P01" {
							return errors.New("CONFLICT:Supir pengganti bentrok jadwal di database.")
						}
						return uErr
					}
				}

				// Create pending ack + notification for replacement driver
				_, _ = tx.Exec(ctx, `
					INSERT INTO ops_driver_acknowledgements (
						tenant_id, task_kind, task_id, driver_user_id, ack_status, is_emergency, updated_at
					) VALUES ($1, $2, $3, $4, 'PENDING', $5, NOW())
					ON CONFLICT (tenant_id, task_kind, task_id, driver_user_id) DO UPDATE SET
						ack_status = 'PENDING',
						is_emergency = EXCLUDED.is_emergency,
						updated_at = NOW()
				`, tenantID, taskKind, taskID, newDriverUserID, isEmergency)

				notifType := "NEW_POOL_TASK"
				notifTitle := "Penugasan Pengganti Mobil Pool — Mohon Konfirmasi"
				if taskKind == "DRIVER_ASSIGNMENT" {
					notifType = "NEW_DRIVER_ASSIGNMENT"
					notifTitle = "Penugasan Pengganti Non-Pool — Mohon Konfirmasi"
				}
				_, _ = tx.Exec(ctx, `
					INSERT INTO sys_driver_notifications (
						tenant_id, driver_user_id, notif_type, task_kind, task_id, title, body, requires_ack
					) VALUES ($1, $2, $3, $4, $5, $6, $7, TRUE)
				`, tenantID, newDriverUserID, notifType, taskKind, taskID, notifTitle,
					fmt.Sprintf("Anda ditugaskan menggantikan %s tujuan %s. Mohon konfirmasi terima tugas.", taskCode, destination))

				replacedID = &newDriverID
			} else if taskKind == "POOL_BOOKING" {
				// Release pool booking back to GA dispatch queue
				_, _ = tx.Exec(ctx, `
					UPDATE bkg_bookings
					SET internal_driver_id = NULL, updated_at = NOW()
					WHERE tenant_id = $1 AND id = $2
				`, tenantID, taskID)
			}

			// Update old driver appeal row
			_, err = tx.Exec(ctx, `
				UPDATE ops_driver_acknowledgements
				SET ack_status = 'APPEAL_APPROVED',
				    reviewed_by = $3,
				    reviewed_at = NOW(),
				    review_notes = NULLIF($4, ''),
				    updated_at = NOW()
				WHERE tenant_id = $1 AND id = $2
			`, tenantID, ackID, actorID, notes)
			if err != nil {
				return err
			}

			oldBody := fmt.Sprintf("Banding Anda untuk tugas %s (%s) telah DISETUJUI oleh Admin GA.", taskCode, destination)
			if notes != "" {
				oldBody += " Catatan: " + notes
			}
			_, _ = tx.Exec(ctx, `
				INSERT INTO sys_driver_notifications (
					tenant_id, driver_user_id, notif_type, task_kind, task_id, title, body, requires_ack
				) VALUES ($1, $2, 'APPEAL_REVIEWED', $3, $4, $5, $6, FALSE)
			`, tenantID, driverUserID, taskKind, taskID, "Banding Disetujui — Penugasan Dialihkan", oldBody)

			writeAuditLog(ctx, tx, tenantID, "USER", actorID, role, "DRIVER", "DRIVER_APPEAL_APPROVED", "ops_driver_acknowledgements", taskID.String(), map[string]any{
				"task_kind":             taskKind,
				"task_code":             taskCode,
				"old_driver_user_id":    driverUserID,
				"replacement_driver_id": replacedID,
				"review_notes":          notes,
			}, notes, platform)
		} else {
			nextAckStatus = "APPEAL_REJECTED"
			_, err = tx.Exec(ctx, `
				UPDATE ops_driver_acknowledgements
				SET ack_status = 'APPEAL_REJECTED',
				    reviewed_by = $3,
				    reviewed_at = NOW(),
				    review_notes = $4,
				    updated_at = NOW()
				WHERE tenant_id = $1 AND id = $2
			`, tenantID, ackID, actorID, notes)
			if err != nil {
				return err
			}

			_, _ = tx.Exec(ctx, `
				INSERT INTO sys_driver_notifications (
					tenant_id, driver_user_id, notif_type, task_kind, task_id, title, body, requires_ack
				) VALUES ($1, $2, 'APPEAL_REVIEWED', $3, $4, $5, $6, TRUE)
			`, tenantID, driverUserID, taskKind, taskID,
				"Banding Ditolak — Mohon Konfirmasi Tugas",
				fmt.Sprintf("Banding untuk %s (%s) ditolak Admin GA. Alasan: %s", taskCode, destination, notes))

			writeAuditLog(ctx, tx, tenantID, "USER", actorID, role, "DRIVER", "DRIVER_APPEAL_REJECTED", "ops_driver_acknowledgements", taskID.String(), map[string]any{
				"task_kind":      taskKind,
				"task_code":      taskCode,
				"driver_user_id": driverUserID,
				"review_notes":   notes,
			}, notes, platform)
		}

		return nil
	})
	if err != nil {
		msg := err.Error()
		switch {
		case strings.HasPrefix(msg, "NOT_FOUND:"):
			writeErr(w, http.StatusNotFound, "APPEAL_NOT_FOUND", strings.TrimPrefix(msg, "NOT_FOUND:"))
		case strings.HasPrefix(msg, "VALIDATION:"):
			writeErr(w, http.StatusUnprocessableEntity, "VALIDATION_ERROR", strings.TrimPrefix(msg, "VALIDATION:"))
		case strings.HasPrefix(msg, "CONFLICT:"):
			writeErr(w, http.StatusConflict, "APPEAL_CONFLICT", strings.TrimPrefix(msg, "CONFLICT:"))
		default:
			writeErr(w, http.StatusInternalServerError, "APPEAL_REVIEW_FAILED", msg)
		}
		return
	}

	h.publishEvent(tenantID, "driver.appeal_reviewed", map[string]any{
		"task_kind":             taskKind,
		"task_id":               taskID,
		"task_code":             taskCode,
		"ack_status":            nextAckStatus,
		"driver_user_id":        driverUserID,
		"replacement_driver_id": replacedID,
	})
	writeOK(w, http.StatusOK, "Keputusan banding supir berhasil disimpan.", map[string]any{
		"task_kind":             taskKind,
		"task_id":               taskID,
		"task_code":             taskCode,
		"ack_status":            nextAckStatus,
		"replacement_driver_id": replacedID,
		"review_notes":          notes,
	})
}
