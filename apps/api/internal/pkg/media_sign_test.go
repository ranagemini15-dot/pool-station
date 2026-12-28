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

func TestValidateNoLocalDeviceMediaPath(t *testing.T) {
	bad := [][]string{
		{"file:///data/user/0/app/cache/photo.jpg"},
		{"content://media/external/images/media/42"},
		{"/data/user/0/com.sygmacorp/files/a.jpg"},
		{"/storage/emulated/0/DCIM/Camera/IMG_1.jpg"},
	}
	for _, urls := range bad {
		if err := ValidateNoLocalDeviceMediaPath(urls); err == nil {
			t.Fatalf("expected local path %v to be rejected", urls)
		}
	}
	good := []string{
		"/pool/report/image/11111111-1111-1111-1111-111111111111/trips/DRV-1/inspections/202612/a.jpg",
		"https://s3.rananugraha.site/pool-station-media/a.jpg",
		"data:image/jpeg;base64,/9j/4AAQ",
		"",
	}
	if err := ValidateNoLocalDeviceMediaPath(good); err != nil {
		t.Fatalf("expected valid paths to pass, got %v", err)
	}
}
