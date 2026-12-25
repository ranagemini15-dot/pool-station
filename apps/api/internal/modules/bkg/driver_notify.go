package bkg

import (
	"context"
	"fmt"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

// upsertDriverTaskAckAndNotify ensures a pending/updated acknowledgement row and writes
// an in-app notification row for the assigned internal driver inside the same RLS transaction.
func upsertDriverTaskAckAndNotify(
	ctx context.Context,
	tx pgx.Tx,
	tenantID uuid.UUID,
	taskKind string,
	taskID uuid.UUID,
	driverID uuid.UUID,
	isEmergency bool,
	notifType string,
	title string,
	body string,
	requiresAck bool,
) error {
	var driverUserID uuid.UUID
	err := tx.QueryRow(ctx, `
		SELECT user_id
		FROM emp_driver
		WHERE tenant_id = $1 AND id = $2
	`, tenantID, driverID).Scan(&driverUserID)
	if err != nil {
		// Jika driver tidak ditemukan, jangan menggagalkan transaksi utama.
		return nil
	}

	if requiresAck {
		_, err = tx.Exec(ctx, `
			INSERT INTO ops_driver_acknowledgements (
				tenant_id, task_kind, task_id, driver_user_id, ack_status, is_emergency, updated_at
			) VALUES ($1, $2, $3, $4, 'PENDING', $5, NOW())
			ON CONFLICT (tenant_id, task_kind, task_id, driver_user_id) DO UPDATE SET
				ack_status = CASE
					WHEN ops_driver_acknowledgements.ack_status IN ('APPEALED', 'APPEAL_REJECTED')
						THEN 'PENDING'
					ELSE ops_driver_acknowledgements.ack_status
				END,
				is_emergency = ops_driver_acknowledgements.is_emergency OR EXCLUDED.is_emergency,
				updated_at = NOW()
		`, tenantID, taskKind, taskID, driverUserID, isEmergency)
		if err != nil {
			return fmt.Errorf("upsert driver task ack: %w", err)
		}
	}

	_, err = tx.Exec(ctx, `
		INSERT INTO sys_driver_notifications (
			tenant_id, driver_user_id, notif_type, task_kind, task_id, title, body, requires_ack
		) VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
	`, tenantID, driverUserID, notifType, taskKind, taskID, title, body, requiresAck)
	if err != nil {
		return fmt.Errorf("insert driver notification: %w", err)
	}
	return nil
}
