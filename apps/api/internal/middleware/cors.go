package middleware

import (
	"net/http"
	"strings"
)

// CORS enables Cross-Origin Resource Sharing in development mode.
func CORS(next http.Handler) http.Handler {
	return CORSWithConfig("development", nil)(next)
}

// CORSWithConfig restricts allowed origins in non-development environments when CORS_ALLOWED_ORIGINS is configured.
func CORSWithConfig(appEnv string, allowedOrigins []string) func(http.Handler) http.Handler {
	env := strings.ToLower(strings.TrimSpace(appEnv))
	isDev := env == "" || env == "development" || env == "dev" || env == "local"

	allowedSet := make(map[string]struct{}, len(allowedOrigins))
	for _, o := range allowedOrigins {
		if trimmed := strings.TrimRight(strings.TrimSpace(o), "/"); trimmed != "" {
			allowedSet[trimmed] = struct{}{}
		}
	}

	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			origin := strings.TrimRight(strings.TrimSpace(r.Header.Get("Origin")), "/")
			if origin != "" {
				if isDev || len(allowedSet) == 0 {
					w.Header().Set("Access-Control-Allow-Origin", origin)
					w.Header().Set("Vary", "Origin")
				} else if _, ok := allowedSet[origin]; ok {
					w.Header().Set("Access-Control-Allow-Origin", origin)
					w.Header().Set("Vary", "Origin")
				} else if r.Method == http.MethodOptions {
					w.WriteHeader(http.StatusForbidden)
					return
				}
			} else if isDev {
				w.Header().Set("Access-Control-Allow-Origin", "*")
			}

			w.Header().Set("Access-Control-Allow-Methods", "GET, POST, PUT, PATCH, DELETE, OPTIONS")
			w.Header().Set("Access-Control-Allow-Headers", "Content-Type, Authorization, X-Tenant-ID, X-User-ID, X-User-Role, X-Platform, X-Device-ID, X-Kiosk-Token, Idempotency-Key, X-Webhook-Signature, X-HRIS-Signature")
			w.Header().Set("Access-Control-Expose-Headers", "X-Idempotency-Replayed, Content-Disposition")
			w.Header().Set("Access-Control-Max-Age", "86400")

			if r.Method == http.MethodOptions {
				w.WriteHeader(http.StatusNoContent)
				return
			}

			next.ServeHTTP(w, r)
		})
	}
}
