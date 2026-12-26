package pkg

import (
	"encoding/json"
	"fmt"
	"net/http"
	"strings"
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

// RealtimeSubscriberFilter restricts SSE delivery for single-user roles (DRIVER-only / USER-only).
type RealtimeSubscriberFilter struct {
	UserID          *uuid.UUID
	RestrictedToOwn bool
}

type realtimeSubscriber struct {
	ch     chan RealtimeEvent
	filter RealtimeSubscriberFilter
}

// RealtimeHub manages in-memory SSE subscribers isolated strictly by tenant_id and optional user filter.
type RealtimeHub struct {
	mu      sync.RWMutex
	clients map[uuid.UUID]map[*realtimeSubscriber]struct{}
}

// NewRealtimeHub creates an empty tenant-isolated SSE hub.
func NewRealtimeHub() *RealtimeHub {
	return &RealtimeHub{
		clients: make(map[uuid.UUID]map[*realtimeSubscriber]struct{}),
	}
}

// Subscribe registers an unfiltered tenant-level subscriber.
func (h *RealtimeHub) Subscribe(tenantID uuid.UUID) (<-chan RealtimeEvent, func()) {
	return h.SubscribeWithFilter(tenantID, RealtimeSubscriberFilter{})
}

// SubscribeWithFilter registers a buffered event channel scoped by tenantID and subscriber filter.
func (h *RealtimeHub) SubscribeWithFilter(tenantID uuid.UUID, filter RealtimeSubscriberFilter) (<-chan RealtimeEvent, func()) {
	sub := &realtimeSubscriber{
		ch:     make(chan RealtimeEvent, 32),
		filter: filter,
	}
	h.mu.Lock()
	if h.clients[tenantID] == nil {
		h.clients[tenantID] = make(map[*realtimeSubscriber]struct{})
	}
	h.clients[tenantID][sub] = struct{}{}
	h.mu.Unlock()

	var once sync.Once
	unsubscribe := func() {
		once.Do(func() {
			h.mu.Lock()
			if subs, ok := h.clients[tenantID]; ok {
				delete(subs, sub)
				if len(subs) == 0 {
					delete(h.clients, tenantID)
				}
			}
			close(sub.ch)
			h.mu.Unlock()
		})
	}
	return sub.ch, unsubscribe
}

func matchesSubscriberFilter(sub *realtimeSubscriber, payload map[string]any) bool {
	if !sub.filter.RestrictedToOwn {
		return true
	}
	if sub.filter.UserID == nil || *sub.filter.UserID == uuid.Nil || len(payload) == 0 {
		return false
	}
	target := strings.ToLower(sub.filter.UserID.String())
	for _, key := range []string{"driver_user_id", "requester_id", "target_user_id", "old_driver_user_id"} {
		raw, ok := payload[key]
		if !ok || raw == nil {
			continue
		}
		var val string
		switch v := raw.(type) {
		case uuid.UUID:
			val = v.String()
		case *uuid.UUID:
			if v != nil {
				val = v.String()
			}
		case string:
			val = v
		default:
			val = fmt.Sprint(v)
		}
		if strings.ToLower(strings.TrimSpace(val)) == target {
			return true
		}
	}
	return false
}

// Publish broadcasts an event non-blockingly to matching SSE clients within tenantID.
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
	for sub := range subs {
		if !matchesSubscriberFilter(sub, payload) {
			continue
		}
		select {
		case sub.ch <- ev:
		default:
		}
	}
	h.mu.RUnlock()
}

// ServeSSE upgrades the HTTP response to a tenant-wide SSE stream.
func (h *RealtimeHub) ServeSSE(w http.ResponseWriter, r *http.Request, tenantID uuid.UUID) {
	h.ServeSSEWithFilter(w, r, tenantID, RealtimeSubscriberFilter{})
}

// ServeSSEWithFilter upgrades the HTTP response to an SSE stream filtered by tenant and role/user scope.
func (h *RealtimeHub) ServeSSEWithFilter(w http.ResponseWriter, r *http.Request, tenantID uuid.UUID, filter RealtimeSubscriberFilter) {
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

	ch, unsubscribe := h.SubscribeWithFilter(tenantID, filter)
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
