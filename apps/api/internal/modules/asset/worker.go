package asset

import (
	"bytes"
	"context"
	"crypto/aes"
	"crypto/cipher"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"io"
	"log"
	"net/http"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"pool-station/api/internal/pkg"
)

const (
	defaultOutboxPollInterval = 15 * time.Second
	defaultOutboxMaxAttempts  = 8
	defaultOutboxBatchSize    = 20
)

// OutboxWorker asynchronously delivers pending sys_erp_outbox commands to the tenant's
// configured ERP Business Object REST endpoint with exponential backoff and dead-lettering.
type OutboxWorker struct {
	pool         *pgxpool.Pool
	repo         *Repository
	encKey       []byte
	httpClient   *http.Client
	pollInterval time.Duration
	maxAttempts  int
}

// NewOutboxWorker initializes an ERP OutboxWorker.
func NewOutboxWorker(pool *pgxpool.Pool, repo *Repository, encKey []byte) *OutboxWorker {
	return &OutboxWorker{
		pool:   pool,
		repo:   repo,
		encKey: encKey,
		httpClient: &http.Client{
			Timeout: 15 * time.Second,
		},
		pollInterval: defaultOutboxPollInterval,
		maxAttempts:  defaultOutboxMaxAttempts,
	}
}

// Start runs the background polling loop until ctx is cancelled.
func (w *OutboxWorker) Start(ctx context.Context) {
	ticker := time.NewTicker(w.pollInterval)
	defer ticker.Stop()

	for {
		select {
		case <-ctx.Done():
			return
		case <-ticker.C:
			w.runCycle(ctx)
		}
	}
}

func (w *OutboxWorker) runCycle(ctx context.Context) {
	tx, err := w.pool.Begin(ctx)
	if err != nil {
		return
	}
	tenantIDs, err := w.repo.ListActiveTenantIDs(ctx, tx)
	_ = tx.Rollback(ctx)
	if err != nil {
		log.Printf("erp outbox list tenants error: %v", err)
		return
	}

	for _, tid := range tenantIDs {
		if ctx.Err() != nil {
			return
		}
		if _, err := w.ProcessTenantOnce(ctx, tid); err != nil {
			log.Printf("erp outbox process tenant %s error: %v", tid.String(), err)
		}
	}
}

// ProcessTenantOnce claims and dispatches up to defaultOutboxBatchSize due outbox rows for tenantID.
func (w *OutboxWorker) ProcessTenantOnce(ctx context.Context, tenantID uuid.UUID) (int, error) {
	var (
		batch []ERPOutboxItem
		conn  *ERPConnectorConfig
	)

	err := pkg.WithTenantTx(ctx, w.pool, tenantID, func(tx pgx.Tx) error {
		items, err := w.repo.ClaimPendingOutboxBatch(ctx, tx, tenantID, defaultOutboxBatchSize)
		if err != nil {
			return err
		}
		batch = items
		if len(batch) == 0 {
			return nil
		}
		c, err := w.repo.GetActiveERPConnector(ctx, tx, tenantID)
		if err != nil {
			return err
		}
		conn = c
		return nil
	})
	if err != nil {
		return 0, err
	}
	if len(batch) == 0 {
		return 0, nil
	}

	processed := 0
	for _, item := range batch {
		if ctx.Err() != nil {
			break
		}
		extRef, respMap, dispatchErr := w.dispatchItem(ctx, conn, item)
		processed++

		_ = pkg.WithTenantTx(ctx, w.pool, tenantID, func(tx pgx.Tx) error {
			if dispatchErr == nil {
				return w.repo.MarkOutboxSucceeded(ctx, tx, tenantID, item.ID, extRef, respMap)
			}
			deadLetter := item.AttemptCount >= w.maxAttempts
			backoff := computeBackoff(item.AttemptCount)
			return w.repo.MarkOutboxFailed(
				ctx, tx, tenantID, item.ID, deadLetter,
				time.Now().UTC().Add(backoff), dispatchErr.Error(), respMap,
			)
		})
	}
	return processed, nil
}

func (w *OutboxWorker) dispatchItem(ctx context.Context, conn *ERPConnectorConfig, item ERPOutboxItem) (string, map[string]any, error) {
	if conn == nil || strings.TrimSpace(conn.BaseURL) == "" {
		return "", nil, fmt.Errorf("konektor ERP aktif (connector_type ERP/SYSPRO) belum dikonfigurasi pada Integration Hub")
	}

	endpointPath := resolveEventPath(conn.ConfigJSON, item.EventType)
	targetURL := strings.TrimRight(strings.TrimSpace(conn.BaseURL), "/") + "/" + strings.TrimLeft(endpointPath, "/")

	bodyBytes, err := json.Marshal(item.PayloadJSON)
	if err != nil {
		return "", nil, fmt.Errorf("marshal outbox payload: %w", err)
	}

	req, err := http.NewRequestWithContext(ctx, http.MethodPost, targetURL, bytes.NewReader(bodyBytes))
	if err != nil {
		return "", nil, fmt.Errorf("build erp request: %w", err)
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Accept", "application/json")
	req.Header.Set("Idempotency-Key", item.IdempotencyKey)
	req.Header.Set("X-ERP-Event-Type", item.EventType)

	w.applyConnectorAuth(req, conn)

	resp, err := w.httpClient.Do(req)
	if err != nil {
		return "", nil, fmt.Errorf("http call erp (%s): %w", targetURL, err)
	}
	defer resp.Body.Close()

	rawBody, _ := io.ReadAll(io.LimitReader(resp.Body, 1<<20))
	respMap := map[string]any{
		"http_status": resp.StatusCode,
	}
	if len(rawBody) > 0 {
		var parsed map[string]any
		if json.Unmarshal(rawBody, &parsed) == nil {
			respMap["body"] = parsed
		} else {
			respMap["raw_body"] = string(rawBody)
		}
	}

	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		return "", respMap, fmt.Errorf("ERP API menolak request dengan HTTP %d", resp.StatusCode)
	}

	extRef := extractExternalRef(respMap)
	return extRef, respMap, nil
}

func resolveEventPath(cfg map[string]any, eventType string) string {
	if cfg != nil {
		if epMap, ok := cfg["endpoints"].(map[string]any); ok {
			if raw, ok := epMap[eventType].(string); ok && strings.TrimSpace(raw) != "" {
				return strings.TrimSpace(raw)
			}
		}
	}
	switch eventType {
	case "PR_CREATE":
		return "/api/erp/requisitions"
	case "ASSET_TRANSFER":
		return "/api/erp/asset-transfers"
	case "ASSET_RETURN":
		return "/api/erp/asset-returns"
	case "ASSET_RETIRE":
		return "/api/erp/asset-retirements"
	default:
		return "/api/erp/events"
	}
}

func (w *OutboxWorker) applyConnectorAuth(req *http.Request, conn *ERPConnectorConfig) {
	secrets := map[string]any{}
	if conn.SecretsEnc != nil && strings.TrimSpace(*conn.SecretsEnc) != "" {
		if plain, err := decryptSecretGCM(w.encKey, *conn.SecretsEnc); err == nil {
			_ = json.Unmarshal([]byte(plain), &secrets)
		} else {
			_ = json.Unmarshal([]byte(*conn.SecretsEnc), &secrets)
		}
	}

	if hdrs, ok := conn.ConfigJSON["headers"].(map[string]any); ok {
		for k, v := range hdrs {
			if sv, ok := v.(string); ok && strings.TrimSpace(sv) != "" {
				req.Header.Set(k, sv)
			}
		}
	}

	authType := strings.ToUpper(strings.TrimSpace(conn.AuthType))
	switch authType {
	case "BEARER", "OAUTH2":
		if tok := firstString(secrets, "bearer_token", "access_token", "token"); tok != "" {
			req.Header.Set("Authorization", "Bearer "+tok)
		}
	case "API_KEY":
		headerName := firstString(conn.ConfigJSON, "api_key_header")
		if headerName == "" {
			headerName = "X-API-Key"
		}
		if key := firstString(secrets, "api_key", "token"); key != "" {
			req.Header.Set(headerName, key)
		}
	case "BASIC":
		user := firstString(secrets, "username", "user")
		pass := firstString(secrets, "password", "pass")
		if user != "" {
			req.SetBasicAuth(user, pass)
		}
	}
}

func decryptSecretGCM(key []byte, encoded string) (string, error) {
	if len(key) != 32 {
		return "", fmt.Errorf("invalid aes key length")
	}
	raw, err := base64.StdEncoding.DecodeString(strings.TrimSpace(encoded))
	if err != nil {
		return "", err
	}
	block, err := aes.NewCipher(key)
	if err != nil {
		return "", err
	}
	gcm, err := cipher.NewGCM(block)
	if err != nil {
		return "", err
	}
	ns := gcm.NonceSize()
	if len(raw) <= ns {
		return "", fmt.Errorf("ciphertext too short")
	}
	plain, err := gcm.Open(nil, raw[:ns], raw[ns:], nil)
	if err != nil {
		return "", err
	}
	return string(plain), nil
}

func firstString(m map[string]any, keys ...string) string {
	for _, k := range keys {
		if v, ok := m[k].(string); ok && strings.TrimSpace(v) != "" {
			return strings.TrimSpace(v)
		}
	}
	return ""
}

func extractExternalRef(resp map[string]any) string {
	body, ok := resp["body"].(map[string]any)
	if !ok {
		return ""
	}
	if s := firstString(body, "erp_external_ref", "document_no", "ref_no", "oid", "id"); s != "" {
		return s
	}
	if data, ok := body["data"].(map[string]any); ok {
		return firstString(data, "erp_external_ref", "document_no", "ref_no", "oid", "id")
	}
	return ""
}

func computeBackoff(attempt int) time.Duration {
	if attempt <= 1 {
		return 30 * time.Second
	}
	delay := 30 * time.Second
	for i := 1; i < attempt && i < 7; i++ {
		delay *= 2
	}
	if delay > 30*time.Minute {
		return 30 * time.Minute
	}
	return delay
}
