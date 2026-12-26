package pkg

import (
	"net/url"
	"strings"
	"testing"
	"time"
)

func TestMediaProxySignAndVerify(t *testing.T) {
	key := DeriveMediaSigningKey("jwt-secret", "enc-key")
	raw := "/pool/report/image/11111111-1111-1111-1111-111111111111/receipts/202612/abc.jpg"
	signed := SignMediaProxyURL(key, raw, 10*time.Minute)
	if !strings.Contains(signed, "?exp=") || !strings.Contains(signed, "&sig=") {
		t.Fatalf("expected signed query params, got %q", signed)
	}
	if StripMediaSignature(signed) != raw {
		t.Fatalf("strip mismatch: got %q, want %q", StripMediaSignature(signed), raw)
	}

	u, err := url.Parse(signed)
	if err != nil {
		t.Fatalf("parse signed url: %v", err)
	}
	cleanKey := strings.TrimPrefix(u.Path, mediaProxyPrefix)
	if !VerifyMediaProxySignature(key, cleanKey, u.Query().Get("exp"), u.Query().Get("sig")) {
		t.Fatalf("expected valid signature")
	}
	if VerifyMediaProxySignature(key, cleanKey+"x", u.Query().Get("exp"), u.Query().Get("sig")) {
		t.Fatalf("expected tampered key to fail verification")
	}
	if VerifyMediaProxySignature(key, cleanKey, "1000", u.Query().Get("sig")) {
		t.Fatalf("expected expired timestamp to fail verification")
	}
	if SignMediaProxyURL(key, "https://cdn.example.com/a.jpg", 10*time.Minute) != "https://cdn.example.com/a.jpg" {
		t.Fatalf("expected external URL to remain unchanged")
	}
}
