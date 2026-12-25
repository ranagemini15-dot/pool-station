package pkg

import (
	"encoding/json"
	"fmt"
	"net/http"
	"sync"
	"time"

	"github.com/google/uuid"
)

// RealtimeEvent represents a tenant-scoped server-sent event pushed to web dashboards.
type RealtimeEvent struct {
	ID        string         `json:"id"`
	Event     string         `json:"event"`
	TenantID  uuid.UUID      `json:"tenant_id"`
	Timestamp time.Time      `json:"timestamp"`
	Payload   map[string]any `json:"payload,omitempty"`
}

// RealtimeHub manages in-memory SSE subscribers isolated strictly by tenant_id.
type RealtimeHub struct {
	mu      sync.RWMutex
	clients map[uuid.UUID]map[chan RealtimeEvent]struct{}
}

// NewRealtimeHub creates an empty tenant-isolated SSE hub.
func NewRealtimeHub() *RealtimeHub {
	return &RealtimeHub{
		clients: make(map[uuid.UUID]map[chan RealtimeEvent]struct{}),
	}
}

// Subscribe registers a buffered event channel for the given tenant and returns an idempotent unsubscribe func.
func (h *RealtimeHub) Subscribe(tenantID uuid.UUID) (<-chan RealtimeEvent, func()) {
	ch := make(chan RealtimeEvent, 32)
	h.mu.Lock()
	if h.clients[tenantID] == nil {
		h.clients[tenantID] = make(map[chan RealtimeEvent]struct{})
	}
	h.clients[tenantID][ch] = struct{}{}
	h.mu.Unlock()

	var once sync.Once
	unsubscribe := func() {
		once.Do(func() {
			h.mu.Lock()
			if subs, ok := h.clients[tenantID]; ok {
				delete(subs, ch)
				if len(subs) == 0 {
					delete(h.clients, tenantID)
				}
			}
			close(ch)
			h.mu.Unlock()
		})
	}
	return ch, unsubscribe
}

// Publish broadcasts an event non-blockingly to all connected SSE clients within tenantID.
// Slow clients drop events rather than blocking DB transactions or HTTP handlers.
func (h *RealtimeHub) Publish(tenantID uuid.UUID, eventName string, payload map[string]any) {
	if h == nil || tenantID == uuid.Nil || eventName == "" {
		return
	}
	ev := RealtimeEvent{
		ID:        uuid.NewString(),
		Event:     eventName,
		TenantID:  tenantID,
		Timestamp: time.Now().UTC(),
		Payload:   payload,
	}

	h.mu.RLock()
	subs := h.clients[tenantID]
	if len(subs) == 0 {
		h.mu.RUnlock()
		return
	}
	for ch := range subs {
		select {
		case ch <- ev:
		default:
		}
	}
	h.mu.RUnlock()
}

// ServeSSE upgrades the HTTP response to a Server-Sent Events stream scoped strictly to tenantID.
func (h *RealtimeHub) ServeSSE(w http.ResponseWriter, r *http.Request, tenantID uuid.UUID) {
	flusher, ok := w.(http.Flusher)
	if !ok {
		RespondError(w, http.StatusInternalServerError, "SSE_UNSUPPORTED", "Streaming SSE tidak didukung oleh server")
		return
	}

	w.Header().Set("Content-Type", "text/event-stream; charset=utf-8")
	w.Header().Set("Cache-Control", "no-cache, no-transform")
	w.Header().Set("Connection", "keep-alive")
	w.Header().Set("X-Accel-Buffering", "no")
	w.WriteHeader(http.StatusOK)

	ch, unsubscribe := h.Subscribe(tenantID)
	defer unsubscribe()

	connectedPayload, _ := json.Marshal(map[string]any{
		"status":    "connected",
		"tenant_id": tenantID.String(),
		"timestamp": time.Now().UTC(),
	})
	_, _ = fmt.Fprintf(w, "event: connected\ndata: %s\n\n", connectedPayload)
	flusher.Flush()

	ticker := time.NewTicker(25 * time.Second)
	defer ticker.Stop()

	ctx := r.Context()
	for {
		select {
		case <-ctx.Done():
			return
		case ev, open := <-ch:
			if !open {
				return
			}
			raw, err := json.Marshal(ev)
			if err != nil {
				continue
			}
			if _, err := fmt.Fprintf(w, "id: %s\nevent: %s\ndata: %s\n\n", ev.ID, ev.Event, raw); err != nil {
				return
			}
			flusher.Flush()
		case <-ticker.C:
			if _, err := fmt.Fprint(w, ": keepalive\n\n"); err != nil {
				return
			}
			flusher.Flush()
		}
	}
}
