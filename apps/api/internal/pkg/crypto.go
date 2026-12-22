package pkg

import (
	"crypto/aes"
	"crypto/cipher"
	"crypto/hmac"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"strings"
	"time"
)

// DeriveAES256Key converts a raw string secret into a 32-byte AES-256 key.
// Accepts a 64-character hex string, a 32-byte raw string, or hashes any other length with SHA-256.
func DeriveAES256Key(raw string) []byte {
	trimmed := strings.TrimSpace(raw)
	if len(trimmed) == 64 {
		if decoded, err := hex.DecodeString(trimmed); err == nil && len(decoded) == 32 {
			return decoded
		}
	}
	if len(trimmed) == 32 {
		return []byte(trimmed)
	}
	sum := sha256.Sum256([]byte(trimmed))
	return sum[:]
}

// EncryptAESGCM encrypts plaintext using AES-256-GCM and returns base64(nonce || ciphertext+tag).
func EncryptAESGCM(key []byte, plaintext string) (string, error) {
	if len(key) != 32 {
		return "", errors.New("aes-256-gcm key must be 32 bytes")
	}
	block, err := aes.NewCipher(key)
	if err != nil {
		return "", fmt.Errorf("create aes cipher: %w", err)
	}
	gcm, err := cipher.NewGCM(block)
	if err != nil {
		return "", fmt.Errorf("create gcm: %w", err)
	}
	nonce := make([]byte, gcm.NonceSize())
	if _, err := io.ReadFull(rand.Reader, nonce); err != nil {
		return "", fmt.Errorf("generate nonce: %w", err)
	}
	sealed := gcm.Seal(nonce, nonce, []byte(plaintext), nil)
	return base64.StdEncoding.EncodeToString(sealed), nil
}

// DecryptAESGCM decrypts a base64(nonce || ciphertext+tag) string encrypted with EncryptAESGCM.
func DecryptAESGCM(key []byte, encoded string) (string, error) {
	if len(key) != 32 {
		return "", errors.New("aes-256-gcm key must be 32 bytes")
	}
	raw, err := base64.StdEncoding.DecodeString(strings.TrimSpace(encoded))
	if err != nil {
		return "", fmt.Errorf("decode base64 ciphertext: %w", err)
	}
	block, err := aes.NewCipher(key)
	if err != nil {
		return "", fmt.Errorf("create aes cipher: %w", err)
	}
	gcm, err := cipher.NewGCM(block)
	if err != nil {
		return "", fmt.Errorf("create gcm: %w", err)
	}
	nonceSize := gcm.NonceSize()
	if len(raw) < nonceSize {
		return "", errors.New("ciphertext too short")
	}
	nonce, ciphertext := raw[:nonceSize], raw[nonceSize:]
	plaintext, err := gcm.Open(nil, nonce, ciphertext, nil)
	if err != nil {
		return "", fmt.Errorf("decrypt aes-256-gcm: %w", err)
	}
	return string(plaintext), nil
}

// SignHMACSHA256 returns an HMAC-SHA256 signature formatted as "sha256=<hex>".
func SignHMACSHA256(secret string, payload []byte) string {
	mac := hmac.New(sha256.New, []byte(secret))
	mac.Write(payload)
	return "sha256=" + hex.EncodeToString(mac.Sum(nil))
}

// VerifyHMACSHA256 validates an HMAC-SHA256 signature header in constant time.
// Accepts both "sha256=<hex>" and raw "<hex>".
func VerifyHMACSHA256(secret, signatureHeader string, payload []byte) bool {
	if strings.TrimSpace(secret) == "" || strings.TrimSpace(signatureHeader) == "" {
		return false
	}
	sig := strings.TrimSpace(signatureHeader)
	sig = strings.TrimPrefix(strings.ToLower(sig), "sha256=")
	sigBytes, err := hex.DecodeString(sig)
	if err != nil {
		return false
	}
	mac := hmac.New(sha256.New, []byte(secret))
	mac.Write(payload)
	expected := mac.Sum(nil)
	return hmac.Equal(sigBytes, expected)
}

// HashTokenSHA256 returns the lowercase hex SHA-256 digest of a raw token.
func HashTokenSHA256(raw string) string {
	sum := sha256.Sum256([]byte(raw))
	return hex.EncodeToString(sum[:])
}

// GenerateRandomToken generates a cryptographically random hex token with an optional prefix.
func GenerateRandomToken(prefix string, byteLen int) (string, error) {
	if byteLen <= 0 {
		byteLen = 24
	}
	buf := make([]byte, byteLen)
	if _, err := io.ReadFull(rand.Reader, buf); err != nil {
		return "", fmt.Errorf("generate random token: %w", err)
	}
	return prefix + hex.EncodeToString(buf), nil
}

// SignHS256JWT signs a minimal HS256 JWT token using only the Go standard library.
func SignHS256JWT(secret string, claims map[string]any) (string, error) {
	if strings.TrimSpace(secret) == "" {
		return "", errors.New("jwt secret is empty")
	}
	headerJSON, err := json.Marshal(map[string]string{
		"alg": "HS256",
		"typ": "JWT",
	})
	if err != nil {
		return "", err
	}
	payloadJSON, err := json.Marshal(claims)
	if err != nil {
		return "", err
	}
	hEnc := base64.RawURLEncoding.EncodeToString(headerJSON)
	pEnc := base64.RawURLEncoding.EncodeToString(payloadJSON)
	signingInput := hEnc + "." + pEnc

	mac := hmac.New(sha256.New, []byte(secret))
	mac.Write([]byte(signingInput))
	sigEnc := base64.RawURLEncoding.EncodeToString(mac.Sum(nil))
	return signingInput + "." + sigEnc, nil
}

// VerifyHS256JWT verifies signature and exp claim of an HS256 JWT token.
func VerifyHS256JWT(secret, token string) (map[string]any, error) {
	if strings.TrimSpace(secret) == "" {
		return nil, errors.New("jwt secret not configured")
	}
	parts := strings.Split(strings.TrimSpace(token), ".")
	if len(parts) != 3 {
		return nil, errors.New("invalid jwt format")
	}
	signingInput := parts[0] + "." + parts[1]
	sig, err := base64.RawURLEncoding.DecodeString(parts[2])
	if err != nil {
		return nil, errors.New("invalid jwt signature encoding")
	}
	mac := hmac.New(sha256.New, []byte(secret))
	mac.Write([]byte(signingInput))
	if !hmac.Equal(sig, mac.Sum(nil)) {
		return nil, errors.New("invalid jwt signature")
	}

	headerRaw, err := base64.RawURLEncoding.DecodeString(parts[0])
	if err != nil {
		return nil, errors.New("invalid jwt header")
	}
	var hdr map[string]any
	if err := json.Unmarshal(headerRaw, &hdr); err != nil {
		return nil, errors.New("invalid jwt header json")
	}
	if alg, _ := hdr["alg"].(string); alg != "HS256" {
		return nil, errors.New("unsupported jwt alg")
	}

	payloadRaw, err := base64.RawURLEncoding.DecodeString(parts[1])
	if err != nil {
		return nil, errors.New("invalid jwt payload")
	}
	var claims map[string]any
	if err := json.Unmarshal(payloadRaw, &claims); err != nil {
		return nil, errors.New("invalid jwt payload json")
	}

	if rawExp, ok := claims["exp"]; ok {
		var expUnix int64
		switch v := rawExp.(type) {
		case float64:
			expUnix = int64(v)
		case int64:
			expUnix = v
		}
		if expUnix > 0 && time.Now().UTC().Unix() >= expUnix {
			return nil, errors.New("jwt token expired")
		}
	}

	return claims, nil
}

var sensitiveKeyTokens = []string{
	"secret",
	"password",
	"token",
	"api_key",
	"apikey",
	"authorization",
	"private_key",
	"auth_config",
	"custom_headers",
	"client_secret",
	"x-api-key",
	"x-hris-signature",
	"x-webhook-signature",
	"x-kiosk-token",
}

// IsSensitiveKey returns true if a JSON/header key name should be redacted.
func IsSensitiveKey(key string) bool {
	lower := strings.ToLower(strings.TrimSpace(key))
	for _, tok := range sensitiveKeyTokens {
		if strings.Contains(lower, tok) {
			return true
		}
	}
	return false
}

// RedactSecrets returns a JSON-safe deep copy of v with sensitive keys masked as "[REDACTED]".
func RedactSecrets(v any) any {
	if v == nil {
		return nil
	}
	raw, err := json.Marshal(v)
	if err != nil {
		return v
	}
	var decoded any
	if err := json.Unmarshal(raw, &decoded); err != nil {
		return v
	}
	return redactValue(decoded)
}

func redactValue(v any) any {
	switch t := v.(type) {
	case map[string]any:
		out := make(map[string]any, len(t))
		for k, val := range t {
			if IsSensitiveKey(k) && val != nil {
				out[k] = "[REDACTED]"
			} else {
				out[k] = redactValue(val)
			}
		}
		return out
	case []any:
		out := make([]any, len(t))
		for i, item := range t {
			out[i] = redactValue(item)
		}
		return out
	default:
		return v
	}
}
