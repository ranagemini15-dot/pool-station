package integration

import (
	"context"
	"encoding/json"
	"log"
	"strconv"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"

	"pool-station/api/internal/pkg"
)

// RunDueHRISSyncs executes scheduled HRIS Bridge pull syncs for active tenants whose
// HRIS connector has sync_enabled = true and a non-empty sync_cron that is due since last_sync_at.
func (s *Service) RunDueHRISSyncs(ctx context.Context) {
	tx, err := s.pool.Begin(ctx)
	if err != nil {
		return
	}
	tenantIDs, err := s.repo.ListActiveTenantIDs(ctx, tx)
	_ = tx.Rollback(ctx)
	if err != nil {
		log.Printf("[hris-cron] list tenants error: %v", err)
		return
	}

	now := time.Now().UTC()
	for _, tid := range tenantIDs {
		if ctx.Err() != nil {
			return
		}
		var due []Connector
		active := true
		_ = pkg.WithTenantTx(ctx, s.pool, tid, func(tx pgx.Tx) error {
			list, lErr := s.repo.ListConnectors(ctx, tx, tid, "HRIS", &active)
			if lErr != nil {
				return lErr
			}
			for _, c := range list {
				if !c.SyncEnabled || c.SyncCron == nil || strings.TrimSpace(*c.SyncCron) == "" {
					continue
				}
				interval := parseCronInterval(*c.SyncCron)
				if c.LastSyncAt == nil || now.Sub(c.LastSyncAt.UTC()) >= interval {
					due = append(due, c)
				}
			}
			return nil
		})

		for _, c := range due {
			if ctx.Err() != nil {
				return
			}
			var authMap map[string]any
			if dec, decErr := pkg.DecryptAESGCM(s.encKey, c.authConfigEncrypted); decErr == nil {
				_ = json.Unmarshal([]byte(dec), &authMap)
			}
			syncCtx, cancel := context.WithTimeout(ctx, 90*time.Second)
			connCopy := c
			_, sErr := s.syncHRISFromBridge(syncCtx, tid, c.ID, &connCopy, authMap, SyncRequest{})
			cancel()
			if sErr != nil {
				log.Printf("[hris-cron] sync failed tenant=%s connector=%s: %v", tid, c.Code, sErr)
			} else {
				log.Printf("[hris-cron] sync completed tenant=%s connector=%s", tid, c.Code)
			}
		}
	}
}

// parseCronInterval converts common 5-field cron expressions into an approximate minimum run interval.
// Supports "*/N * * * *", "M */N * * *", "M * * * *", and daily "M H * * *" (defaults to 60m).
func parseCronInterval(expr string) time.Duration {
	fields := strings.Fields(strings.TrimSpace(expr))
	if len(fields) != 5 {
		return 60 * time.Minute
	}
	minField, hourField := fields[0], fields[1]
	if strings.HasPrefix(minField, "*/") && hourField == "*" {
		if n, err := strconv.Atoi(strings.TrimPrefix(minField, "*/")); err == nil && n > 0 {
			if n < 5 {
				n = 5
			}
			return time.Duration(n) * time.Minute
		}
	}
	if strings.HasPrefix(hourField, "*/") {
		if n, err := strconv.Atoi(strings.TrimPrefix(hourField, "*/")); err == nil && n > 0 {
			return time.Duration(n) * time.Hour
		}
	}
	if hourField == "*" {
		return 60 * time.Minute
	}
	if _, err := strconv.Atoi(hourField); err == nil {
		return 24 * time.Hour
	}
	return 60 * time.Minute
}
