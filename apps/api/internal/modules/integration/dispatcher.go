package integration

import (
	"bytes"
	"context"
	"encoding/json"
	"io"
	"log"
	"net/http"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"pool-station/api/internal/pkg"
)

// Dispatcher sends outbound webhooks with HMAC-SHA256 signatures, timeouts, and exponential backoff retries.
type Dispatcher struct {
	pool   *pgxpool.Pool
	repo   *Repository
	encKey []byte
}

func NewDispatcher(pool *pgxpool.Pool, repo *Repository, encKey []byte) *Dispatcher {
	return &Dispatcher{pool: pool, repo: repo, encKey: encKey}
}

// StartRetryWorker polls due RETRYING deliveries per tenant every 30 seconds until ctx is cancelled.
func (d *Dispatcher) StartRetryWorker(ctx context.Context) {
	ticker := time.NewTicker(30 * time.Second)
	defer ticker.Stop()

	for {
		select {
		case <-ctx.Done():
			return
		case <-ticker.C:
			d.processDueRetries(ctx)
		}
	}
}

func (d *Dispatcher) processDueRetries(ctx context.Context) {
	tx, err := d.pool.Begin(ctx)
	if err != nil {
		return
	}
	tenantIDs, err := d.repo.ListActiveTenantIDs(ctx, tx)
	_ = tx.Rollback(ctx)
	if err != nil {
		return
	}

	for _, tid := range tenantIDs {
		var due []WebhookDelivery
		_ = pkg.WithTenantTx(ctx, d.pool, tid, func(tx pgx.Tx) error {
			rows, err := d.repo.ListDueRetries(ctx, tx, tid, 20)
			if err != nil {
				return err
			}
			due = rows
			return nil
		})
		for _, item := range due {
			if _, err := d.DeliverByID(ctx, tid, item.ID); err != nil {
				log.Printf("webhook retry failed (delivery=%s): %v", item.ID, err)
			}
		}
	}
}

// DispatchEvent creates delivery records for every active outbound webhook subscribed to eventName and attempts immediate delivery.
func (d *Dispatcher) DispatchEvent(ctx context.Context, tenantID uuid.UUID, eventName string, payload map[string]any) {
	var createdIDs []uuid.UUID
	rawPayload, _ := json.Marshal(payload)

	_ = pkg.WithTenantTx(ctx, d.pool, tenantID, func(tx pgx.Tx) error {
		hooks, err := d.repo.ListActiveOutboundWebhooksForEvent(ctx, tx, tenantID, eventName)
		if err != nil {
			return err
		}
		for _, w := range hooks {
			idemKey, _ := pkg.GenerateRandomToken("evt_", 16)
			del, dup, err := d.repo.CreateDelivery(ctx, tx, tenantID, w.ID, "OUTBOUND", eventName, idemKey, json.RawMessage(`{}`), rawPayload, "PENDING")
			if err == nil && !dup && del != nil {
				createdIDs = append(createdIDs, del.ID)
			}
		}
		return nil
	})

	for _, id := range createdIDs {
		_, _ = d.DeliverByID(ctx, tenantID, id)
	}
}

// DeliverByID executes one outbound delivery attempt and persists status/backoff metadata.
func (d *Dispatcher) DeliverByID(ctx context.Context, tenantID, deliveryID uuid.UUID) (*WebhookDelivery, error) {
	var (
		del  *WebhookDelivery
		hook *Webhook
	)
	err := pkg.WithTenantTx(ctx, d.pool, tenantID, func(tx pgx.Tx) error {
		var err error
		del, err = d.repo.GetDeliveryByID(ctx, tx, tenantID, deliveryID)
		if err != nil || del == nil {
			return err
		}
		hook, err = d.repo.GetWebhookByID(ctx, tx, tenantID, del.WebhookID, false)
		return err
	})
	if err != nil {
		return nil, err
	}
	if del == nil || hook == nil {
		return nil, pkg.NewAppError(http.StatusNotFound, "DELIVERY_NOT_FOUND", "Log pengiriman atau konfigurasi webhook tidak ditemukan")
	}
	if hook.TargetURL == nil || *hook.TargetURL == "" {
		return nil, pkg.NewAppError(http.StatusBadRequest, "TARGET_URL_MISSING", "target_url webhook outbound belum dikonfigurasi")
	}

	secret, err := pkg.DecryptAESGCM(d.encKey, hook.signingSecretEncrypted)
	if err != nil {
		return nil, err
	}

	timeout := time.Duration(hook.TimeoutMS) * time.Millisecond
	if timeout <= 0 {
		timeout = 10 * time.Second
	}
	client := &http.Client{Timeout: timeout}

	req, err := http.NewRequestWithContext(ctx, http.MethodPost, *hook.TargetURL, bytes.NewReader(del.RequestPayload))
	if err != nil {
		return nil, err
	}
	sig := pkg.SignHMACSHA256(secret, del.RequestPayload)
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("X-Webhook-Event", del.EventName)
	req.Header.Set("X-Webhook-Signature", sig)
	req.Header.Set("Idempotency-Key", del.IdempotencyKey)

	if hook.customHeadersEncrypted != nil && *hook.customHeadersEncrypted != "" {
		if decHdr, decErr := pkg.DecryptAESGCM(d.encKey, *hook.customHeadersEncrypted); decErr == nil {
			var custom map[string]string
			if json.Unmarshal([]byte(decHdr), &custom) == nil {
				for k, v := range custom {
					req.Header.Set(k, v)
				}
			}
		}
	}

	// Store redacted request headers snapshot.
	hdrSnap := make(map[string]string, len(req.Header))
	for k := range req.Header {
		if pkg.IsSensitiveKey(k) {
			hdrSnap[k] = "[REDACTED]"
		} else {
			hdrSnap[k] = req.Header.Get(k)
		}
	}
	_ = hdrSnap

	start := time.Now()
	resp, doErr := client.Do(req)
	durMS := int(time.Since(start).Milliseconds())

	attempt := del.AttemptCount + 1
	maxRetries := hook.MaxRetries
	if maxRetries <= 0 {
		maxRetries = 5
	}

	var (
		respStatus *int
		respBody   *string
		errMsg     *string
		nextRetry  *time.Time
		newStatus  string
		completed  bool
	)

	if doErr != nil {
		msg := doErr.Error()
		errMsg = &msg
		if attempt >= maxRetries {
			newStatus = "DEAD_LETTER"
			completed = true
		} else {
			newStatus = "RETRYING"
			t := time.Now().UTC().Add(computeBackoff(attempt))
			nextRetry = &t
		}
	} else {
		defer resp.Body.Close()
		bodyBytes, _ := io.ReadAll(io.LimitReader(resp.Body, 4096))
		code := resp.StatusCode
		respStatus = &code
		bs := string(bodyBytes)
		respBody = &bs

		if code >= 200 && code < 300 {
			newStatus = "DELIVERED"
			completed = true
		} else {
			msg := "HTTP " + resp.Status
			errMsg = &msg
			if attempt >= maxRetries {
				newStatus = "DEAD_LETTER"
				completed = true
			} else {
				newStatus = "RETRYING"
				t := time.Now().UTC().Add(computeBackoff(attempt))
				nextRetry = &t
			}
		}
	}

	var updated *WebhookDelivery
	err = pkg.WithTenantTx(ctx, d.pool, tenantID, func(tx pgx.Tx) error {
		var uErr error
		updated, uErr = d.repo.UpdateDeliveryAttempt(ctx, tx, tenantID, deliveryID, respStatus, respBody, durMS, attempt, newStatus, nextRetry, errMsg, completed)
		return uErr
	})
	if err != nil {
		return nil, err
	}
	return updated, nil
}

func computeBackoff(attempt int) time.Duration {
	if attempt <= 0 {
		attempt = 1
	}
	d := 30 * time.Second
	for i := 1; i < attempt; i++ {
		d *= 2
		if d >= time.Hour {
			return time.Hour
		}
	}
	return d
}
