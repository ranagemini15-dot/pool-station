package syspush

import (
	"context"
	"crypto/rand"
	"crypto/rsa"
	"crypto/x509"
	"encoding/json"
	"encoding/pem"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/google/uuid"
)

func generateTestServiceAccountJSON(t *testing.T, tokenURI string) string {
	t.Helper()
	key, err := rsa.GenerateKey(rand.Reader, 2048)
	if err != nil {
		t.Fatalf("generate rsa key: %v", err)
	}
	pkcs8, err := x509.MarshalPKCS8PrivateKey(key)
	if err != nil {
		t.Fatalf("marshal pkcs8: %v", err)
	}
	privPEM := pem.EncodeToMemory(&pem.Block{Type: "PRIVATE KEY", Bytes: pkcs8})
	b, _ := json.Marshal(map[string]string{
		"project_id":   "pool-station-test",
		"client_email": "fcm@pool-station-test.iam.gserviceaccount.com",
		"private_key":  string(privPEM),
		"token_uri":    tokenURI,
	})
	return string(b)
}

func TestParseAndBuildJWTAssertion(t *testing.T) {
	raw := generateTestServiceAccountJSON(t, "https://oauth2.googleapis.com/token")
	cfg, err := ParseServiceAccountJSON(raw)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if cfg.ProjectID != "pool-station-test" {
		t.Fatalf("expected pool-station-test, got %s", cfg.ProjectID)
	}
	jwt, err := buildJWTAssertion(cfg, time.Now().UTC())
	if err != nil {
		t.Fatalf("buildJWTAssertion: %v", err)
	}
	if len(strings.Split(jwt, ".")) != 3 {
		t.Fatalf("expected 3 JWT segments, got %q", jwt)
	}
}

func TestSendMessageSuccessAndUnregistered(t *testing.T) {
	oauthSrv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`{"access_token":"test-token-123","expires_in":3600}`))
	}))
	defer oauthSrv.Close()

	var lastChannel string
	fcmSrv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Header.Get("Authorization") != "Bearer test-token-123" {
			t.Errorf("missing bearer token header")
		}
		var body struct {
			Message struct {
				Token   string `json:"token"`
				Android struct {
					Notification struct {
						ChannelID string `json:"channel_id"`
					} `json:"notification"`
				} `json:"android"`
			} `json:"message"`
		}
		_ = json.NewDecoder(r.Body).Decode(&body)
		lastChannel = body.Message.Android.Notification.ChannelID
		if body.Message.Token == "stale-token" {
			w.WriteHeader(http.StatusNotFound)
			_, _ = w.Write([]byte(`{"error":{"status":"NOT_FOUND","details":[{"errorCode":"UNREGISTERED"}]}}`))
			return
		}
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`{"name":"projects/pool-station-test/messages/msg-001"}`))
	}))
	defer fcmSrv.Close()

	cfg, err := ParseServiceAccountJSON(generateTestServiceAccountJSON(t, oauthSrv.URL))
	if err != nil {
		t.Fatalf("parse cfg: %v", err)
	}
	client := NewFCMClient()
	client.baseURL = fcmSrv.URL
	tid := uuid.New()

	msgID, unreg, err := client.SendMessage(context.Background(), tid, cfg, FCMMessage{
		Token:  "valid-device-token-123456",
		Title:  "MEL NO GO",
		Body:   "Unit dikunci",
		Urgent: true,
		Data:   map[string]string{"route": "/vehicles"},
	})
	if err != nil || unreg || msgID != "projects/pool-station-test/messages/msg-001" {
		t.Fatalf("unexpected send result: msgID=%q unreg=%v err=%v", msgID, unreg, err)
	}
	if lastChannel != "pool_station_urgent" {
		t.Fatalf("expected pool_station_urgent channel, got %q", lastChannel)
	}

	_, unreg2, err2 := client.SendMessage(context.Background(), tid, cfg, FCMMessage{
		Token: "stale-token",
		Title: "Ping",
		Body:  "Test",
	})
	if err2 == nil || !unreg2 {
		t.Fatalf("expected unregistered error, got unreg=%v err=%v", unreg2, err2)
	}
}
