package middleware

import (
	"fmt"
	"net/http"
	"strconv"
	"sync"
	"time"

	"pool-station/api/internal/pkg"
)

type rateBucket struct {
	count   int
	resetAt time.Time
}

type ipRateLimiter struct {
	mu      sync.Mutex
	maxReqs int
	window  time.Duration
	buckets map[string]rateBucket
	lastGC  time.Time
}

func newIPRateLimiter(maxReqs int, window time.Duration) *ipRateLimiter {
	return &ipRateLimiter{
		maxReqs: maxReqs,
		window:  window,
		buckets: make(map[string]rateBucket),
		lastGC:  time.Now().UTC(),
	}
}

func (l *ipRateLimiter) allow(key string) (allowed bool, retryAfterSec int) {
	now := time.Now().UTC()
	l.mu.Lock()
	defer l.mu.Unlock()

	if now.Sub(l.lastGC) >= l.window || len(l.buckets) > 4096 {
		for k, b := range l.buckets {
			if !now.Before(b.resetAt) {
				delete(l.buckets, k)
			}
		}
		l.lastGC = now
	}

	b, ok := l.buckets[key]
	if !ok || !now.Before(b.resetAt) {
		l.buckets[key] = rateBucket{count: 1, resetAt: now.Add(l.window)}
		return true, 0
	}
	if b.count >= l.maxReqs {
		rem := int(b.resetAt.Sub(now).Seconds())
		if rem < 1 {
			rem = 1
		}
		return false, rem
	}
	b.count++
	l.buckets[key] = b
	return true, 0
}

// RateLimit enforces a per-IP fixed-window limit for auth and public endpoints.
func RateLimit(maxRequests int, window time.Duration) func(http.Handler) http.Handler {
	limiter := newIPRateLimiter(maxRequests, window)
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			ip := extractClientIP(r)
			if ip == "" {
				ip = "unknown"
			}
			key := ip + "|" + r.Method + "|" + r.URL.Path
			allowed, retryAfter := limiter.allow(key)
			if !allowed {
				w.Header().Set("Retry-After", strconv.Itoa(retryAfter))
				pkg.RespondError(
					w,
					http.StatusTooManyRequests,
					"RATE_LIMIT_EXCEEDED",
					fmt.Sprintf("Terlalu banyak permintaan. Silakan coba kembali dalam %d detik.", retryAfter),
				)
				return
			}
			next.ServeHTTP(w, r)
		})
	}
}
