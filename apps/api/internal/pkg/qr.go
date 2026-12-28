package pkg

import (
	"encoding/base64"
	"strings"

	"github.com/skip2/go-qrcode"
)

// MakeQRDataURL encodes token as a 256x256 PNG QR code data URL.
// Returns empty string when token is blank or encoding fails.
func MakeQRDataURL(token string) string {
	token = strings.TrimSpace(token)
	if token == "" {
		return ""
	}
	png, err := qrcode.Encode(token, qrcode.Medium, 256)
	if err != nil {
		return ""
	}
	return "data:image/png;base64," + base64.StdEncoding.EncodeToString(png)
}
