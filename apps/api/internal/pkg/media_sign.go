package pkg

import (
	"crypto/hmac"
	"crypto/sha256"
	"encoding/hex"
	"strconv"
	"strings"
	"time"
)

const mediaProxyPrefix = "/pool/report/image/"

// DeriveMediaSigningKey derives a dedicated HMAC-SHA256 key for short-lived media proxy URLs.
func DeriveMediaSigningKey(jwtSecret, encKey string) []byte {
	sum := sha256.Sum256([]byte(jwtSecret + "|media-url-v1|" + encKey))
	return sum[:]
}

// StripMediaSignature removes ?exp=...&sig=... from canonical media proxy paths before persisting to DB.
func StripMediaSignature(rawURL string) string {
	trimmed := strings.TrimSpace(rawURL)
	if !strings.HasPrefix(trimmed, mediaProxyPrefix) {
		return trimmed
	}
	if idx := strings.Index(trimmed, "?"); idx >= 0 {
		return trimmed[:idx]
	}
	return trimmed
}

// SignMediaProxyURL appends short-lived exp and HMAC-SHA256 sig query params to /pool/report/image/* URLs.
func SignMediaProxyURL(signingKey []byte, rawURL string, ttl time.Duration) string {
	if len(signingKey) == 0 {
		return rawURL
	}
	cleanURL := StripMediaSignature(rawURL)
	if !strings.HasPrefix(cleanURL, mediaProxyPrefix) {
		return rawURL
	}
	if ttl < time.Minute {
		ttl = 15 * time.Minute
	}
	cleanKey := strings.TrimPrefix(cleanURL, mediaProxyPrefix)
	if cleanKey == "" {
		return rawURL
	}
	exp := strconv.FormatInt(time.Now().UTC().Add(ttl).Unix(), 10)
	sig := computeMediaSig(signingKey, cleanKey, exp)
	return cleanURL + "?exp=" + exp + "&sig=" + sig
}

// VerifyMediaProxySignature validates exp and constant-time HMAC-SHA256 signature for cleanKey.
func VerifyMediaProxySignature(signingKey []byte, cleanKey, expStr, sigHex string) bool {
	if len(signingKey) == 0 || cleanKey == "" || expStr == "" || sigHex == "" {
		return false
	}
	expUnix, err := strconv.ParseInt(strings.TrimSpace(expStr), 10, 64)
	if err != nil || time.Now().UTC().Unix() > expUnix {
		return false
	}
	provided, err := hex.DecodeString(strings.ToLower(strings.TrimSpace(sigHex)))
	if err != nil {
		return false
	}
	mac := hmac.New(sha256.New, signingKey)
	mac.Write([]byte(strings.TrimPrefix(cleanKey, "/") + "|" + strings.TrimSpace(expStr)))
	expected := mac.Sum(nil)
	return hmac.Equal(provided, expected)
}

func computeMediaSig(signingKey []byte, cleanKey, expStr string) string {
	mac := hmac.New(sha256.New, signingKey)
	mac.Write([]byte(strings.TrimPrefix(cleanKey, "/") + "|" + expStr))
	return hex.EncodeToString(mac.Sum(nil))
}

// ValidateNoLocalDeviceMediaPath rejects raw device-local file URIs/paths so they are never stored in DB.
func ValidateNoLocalDeviceMediaPath(urls []string) error {
	blockedPrefixes := []string{
		"file://",
		"content://",
		"/data/user/",
		"/storage/emulated/",
	}
	for _, raw := range urls {
		trimmed := strings.ToLower(strings.TrimSpace(raw))
		if trimmed == "" {
			continue
		}
		for _, prefix := range blockedPrefixes {
			if strings.HasPrefix(trimmed, prefix) || strings.Contains(trimmed, prefix) {
				return NewAppError(
					422,
					"LOCAL_MEDIA_PATH_FORBIDDEN",
					"Path lokal perangkat ("+prefix+") tidak diizinkan. Unggah foto ke server object storage terlebih dahulu.",
				)
			}
		}
	}
	return nil
}
