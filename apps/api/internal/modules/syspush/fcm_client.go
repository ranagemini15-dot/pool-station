package syspush

import (
	"bytes"
	"context"
	"crypto"
	"crypto/rand"
	"crypto/rsa"
	"crypto/sha256"
	"crypto/x509"
	"encoding/base64"
	"encoding/json"
	"encoding/pem"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"strings"
	"sync"
	"time"

	"github.com/google/uuid"
)

const (
	fcmScope        = "https://www.googleapis.com/auth/firebase.messaging"
	defaultTokenURI = "https://oauth2.googleapis.com/token"
)

// ServiceAccountConfig holds parsed Firebase Service Account JSON credentials.
type ServiceAccountConfig struct {
	ProjectID   string `json:"project_id"`
	ClientEmail string `json:"client_email"`
	PrivateKey  string `json:"private_key"`
	TokenURI    string `json:"token_uri"`
}

// ParseServiceAccountJSON validates and parses a Firebase Service Account JSON payload.
func ParseServiceAccountJSON(raw string) (*ServiceAccountConfig, error) {
	trimmed := strings.TrimSpace(raw)
	if trimmed == "" {
		return nil, errors.New("Service Account JSON kosong")
	}
	var cfg ServiceAccountConfig
	if err := json.Unmarshal([]byte(trimmed), &cfg); err != nil {
		return nil, fmt.Errorf("format Service Account JSON tidak valid: %w", err)
	}
	cfg.ProjectID = strings.TrimSpace(cfg.ProjectID)
	cfg.ClientEmail = strings.TrimSpace(cfg.ClientEmail)
	cfg.PrivateKey = strings.TrimSpace(cfg.PrivateKey)
	cfg.TokenURI = strings.TrimSpace(cfg.TokenURI)
	if cfg.TokenURI == "" {
		cfg.TokenURI = defaultTokenURI
	}
	if cfg.ProjectID == "" {
		return nil, errors.New("field project_id wajib ada pada Service Account JSON")
	}
	if cfg.ClientEmail == "" {
		return nil, errors.New("field client_email wajib ada pada Service Account JSON")
	}
	if cfg.PrivateKey == "" {
		return nil, errors.New("field private_key wajib ada pada Service Account JSON")
	}
	if _, err := parseRSAPrivateKey(cfg.PrivateKey); err != nil {
		return nil, err
	}
	return &cfg, nil
}

func parseRSAPrivateKey(pemStr string) (*rsa.PrivateKey, error) {
	normalized := strings.ReplaceAll(pemStr, "\\n", "\n")
	block, _ := pem.Decode([]byte(normalized))
	if block == nil {
		return nil, errors.New("private_key bukan format PEM yang valid")
	}
	if key, err := x509.ParsePKCS8PrivateKey(block.Bytes); err == nil {
		rsaKey, ok := key.(*rsa.PrivateKey)
		if !ok {
			return nil, errors.New("private_key bukan kunci RSA")
		}
		return rsaKey, nil
	}
	if rsaKey, err := x509.ParsePKCS1PrivateKey(block.Bytes); err == nil {
		return rsaKey, nil
	}
	return nil, errors.New("gagal mem-parse private_key RSA (PKCS8/PKCS1)")
}

func buildJWTAssertion(cfg *ServiceAccountConfig, now time.Time) (string, error) {
	privKey, err := parseRSAPrivateKey(cfg.PrivateKey)
	if err != nil {
		return "", err
	}
	headerBytes, _ := json.Marshal(map[string]string{
		"alg": "RS256",
		"typ": "JWT",
	})
	claimsBytes, _ := json.Marshal(map[string]any{
		"iss":   cfg.ClientEmail,
		"scope": fcmScope,
		"aud":   cfg.TokenURI,
		"iat":   now.Unix(),
		"exp":   now.Add(55 * time.Minute).Unix(),
	})

	enc := base64.RawURLEncoding
	unsigned := enc.EncodeToString(headerBytes) + "." + enc.EncodeToString(claimsBytes)
	digest := sha256.Sum256([]byte(unsigned))
	sig, err := rsa.SignPKCS1v15(rand.Reader, privKey, crypto.SHA256, digest[:])
	if err != nil {
		return "", fmt.Errorf("gagal menandatangani JWT RS256: %w", err)
	}
	return unsigned + "." + enc.EncodeToString(sig), nil
}

// FCMMessage describes a single FCM HTTP v1 notification message.
type FCMMessage struct {
	Token     string
	Title     string
	Body      string
	ChannelID string
	Urgent    bool
	Data      map[string]string
}

type cachedOAuthToken struct {
	accessToken string
	expiresAt   time.Time
}

// FCMClient sends FCM HTTP v1 notifications using pure Go stdlib + OAuth2 token caching.
type FCMClient struct {
	httpClient *http.Client
	baseURL    string // defaults to https://fcm.googleapis.com
	mu         sync.RWMutex
	tokens     map[uuid.UUID]cachedOAuthToken
}

// NewFCMClient creates a new FCM HTTP v1 client.
func NewFCMClient() *FCMClient {
	return &FCMClient{
		httpClient: &http.Client{Timeout: 10 * time.Second},
		baseURL:    "https://fcm.googleapis.com",
		tokens:     make(map[uuid.UUID]cachedOAuthToken),
	}
}

// InvalidateCache removes the cached OAuth2 token for a tenant.
func (c *FCMClient) InvalidateCache(tenantID uuid.UUID) {
	c.mu.Lock()
	delete(c.tokens, tenantID)
	c.mu.Unlock()
}

// ValidateCredentials verifies the Service Account JSON by requesting an OAuth2 access token.
func (c *FCMClient) ValidateCredentials(ctx context.Context, tenantID uuid.UUID, cfg *ServiceAccountConfig) error {
	c.InvalidateCache(tenantID)
	_, err := c.getAccessToken(ctx, tenantID, cfg)
	return err
}

func (c *FCMClient) getAccessToken(ctx context.Context, tenantID uuid.UUID, cfg *ServiceAccountConfig) (string, error) {
	c.mu.RLock()
	cached, ok := c.tokens[tenantID]
	c.mu.RUnlock()
	if ok && time.Now().Before(cached.expiresAt) {
		return cached.accessToken, nil
	}

	assertion, err := buildJWTAssertion(cfg, time.Now().UTC())
	if err != nil {
		return "", err
	}

	form := url.Values{}
	form.Set("grant_type", "urn:ietf:params:oauth:grant-type:jwt-bearer")
	form.Set("assertion", assertion)

	req, err := http.NewRequestWithContext(ctx, http.MethodPost, cfg.TokenURI, strings.NewReader(form.Encode()))
	if err != nil {
		return "", err
	}
	req.Header.Set("Content-Type", "application/x-www-form-urlencoded")

	res, err := c.httpClient.Do(req)
	if err != nil {
		return "", fmt.Errorf("gagal menghubungi OAuth2 server: %w", err)
	}
	defer res.Body.Close()

	body, _ := io.ReadAll(io.LimitReader(res.Body, 1<<20))
	if res.StatusCode < 200 || res.StatusCode >= 300 {
		return "", fmt.Errorf("OAuth2 ditolak (HTTP %d): %s", res.StatusCode, strings.TrimSpace(string(body)))
	}

	var parsed struct {
		AccessToken string `json:"access_token"`
		ExpiresIn   int    `json:"expires_in"`
	}
	if err := json.Unmarshal(body, &parsed); err != nil || parsed.AccessToken == "" {
		return "", errors.New("respons OAuth2 tidak mengandung access_token")
	}
	ttl := 50 * time.Minute
	if parsed.ExpiresIn > 300 {
		ttl = time.Duration(parsed.ExpiresIn-120) * time.Second
	}

	c.mu.Lock()
	c.tokens[tenantID] = cachedOAuthToken{
		accessToken: parsed.AccessToken,
		expiresAt:   time.Now().Add(ttl),
	}
	c.mu.Unlock()
	return parsed.AccessToken, nil
}

// SendMessage posts one notification via FCM HTTP v1.
// Returns (messageID, isUnregisteredToken, error).
func (c *FCMClient) SendMessage(ctx context.Context, tenantID uuid.UUID, cfg *ServiceAccountConfig, msg FCMMessage) (string, bool, error) {
	accessToken, err := c.getAccessToken(ctx, tenantID, cfg)
	if err != nil {
		return "", false, err
	}

	channelID := strings.TrimSpace(msg.ChannelID)
	if channelID == "" {
		if msg.Urgent {
			channelID = "pool_station_urgent"
		} else {
			channelID = "pool_station_general"
		}
	}
	priority := "HIGH"
	notifPriority := "PRIORITY_HIGH"
	if msg.Urgent {
		notifPriority = "PRIORITY_MAX"
	}

	data := make(map[string]string, len(msg.Data)+3)
	for k, v := range msg.Data {
		data[k] = v
	}
	data["title"] = msg.Title
	data["body"] = msg.Body
	data["channel_id"] = channelID

	payload := map[string]any{
		"message": map[string]any{
			"token": msg.Token,
			"notification": map[string]string{
				"title": msg.Title,
				"body":  msg.Body,
			},
			"data": data,
			"android": map[string]any{
				"priority": priority,
				"notification": map[string]any{
					"channel_id":            channelID,
					"notification_priority": notifPriority,
					"sound":                 "default",
				},
			},
		},
	}

	raw, err := json.Marshal(payload)
	if err != nil {
		return "", false, err
	}

	endpoint := fmt.Sprintf("%s/v1/projects/%s/messages:send", strings.TrimRight(c.baseURL, "/"), url.PathEscape(cfg.ProjectID))
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, endpoint, bytes.NewReader(raw))
	if err != nil {
		return "", false, err
	}
	req.Header.Set("Authorization", "Bearer "+accessToken)
	req.Header.Set("Content-Type", "application/json")

	res, err := c.httpClient.Do(req)
	if err != nil {
		return "", false, fmt.Errorf("gagal mengirim ke FCM: %w", err)
	}
	defer res.Body.Close()

	body, _ := io.ReadAll(io.LimitReader(res.Body, 1<<20))
	if res.StatusCode >= 200 && res.StatusCode < 300 {
		var okResp struct {
			Name string `json:"name"`
		}
		_ = json.Unmarshal(body, &okResp)
		return okResp.Name, false, nil
	}

	bodyStr := string(body)
	isUnreg := res.StatusCode == http.StatusNotFound ||
		res.StatusCode == http.StatusGone ||
		strings.Contains(strings.ToUpper(bodyStr), "UNREGISTERED")
	return "", isUnreg, fmt.Errorf("FCM error (HTTP %d): %s", res.StatusCode, strings.TrimSpace(bodyStr))
}
