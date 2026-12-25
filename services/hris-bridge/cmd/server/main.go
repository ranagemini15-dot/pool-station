package main

import (
	"context"
	"crypto/subtle"
	"database/sql"
	"log"
	"net/http"
	"os"
	"os/signal"
	"strings"
	"syscall"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/go-chi/chi/v5/middleware"
	"github.com/joho/godotenv"
	_ "github.com/lib/pq"

	"pool-station/hris-bridge/internal/config"
	"pool-station/hris-bridge/internal/hris"
)

func main() {
	_ = godotenv.Load()

	cfg, err := config.Load()
	if err != nil {
		log.Fatalf("Gagal memuat konfigurasi: %v", err)
	}
	if cfg.APIKey == "" {
		log.Println("PERINGATAN: BRIDGE_API_KEY kosong (hanya aman untuk pengujian lokal)")
	}
	if len(cfg.LeaveApprovedCodes) == 0 || len(cfg.PermitApprovedCodes) == 0 {
		log.Println("PERINGATAN: LEAVE_APPROVED_CODES / PERMIT_APPROVED_CODES belum diisi; endpoint attendance mengembalikan seluruh status pengajuan untuk verifikasi awal")
	}

	db, err := sql.Open("postgres", cfg.DSN())
	if err != nil {
		log.Fatalf("Gagal inisialisasi driver PostgreSQL: %v", err)
	}
	defer db.Close()

	db.SetMaxOpenConns(cfg.HRISMaxOpenConns)
	db.SetMaxIdleConns(cfg.HRISMaxIdleConns)
	db.SetConnMaxLifetime(5 * time.Minute)

	pingCtx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	if err := db.PingContext(pingCtx); err != nil {
		cancel()
		log.Fatalf("Gagal terhubung ke database HRIS (%s:%s/%s): %v", cfg.HRISHost, cfg.HRISPort, cfg.HRISDBName, err)
	}
	cancel()

	repo := hris.NewRepository(db, cfg.IncludeGMAsDirector, cfg.LeaveApprovedCodes, cfg.PermitApprovedCodes)
	h := hris.NewHandler(
		repo,
		cfg.HRISQueryTimeout,
		cfg.IncludeGMAsDirector,
		len(cfg.LeaveApprovedCodes) > 0,
		len(cfg.PermitApprovedCodes) > 0,
	)

	r := chi.NewRouter()
	r.Use(middleware.RequestID)
	r.Use(middleware.Logger)
	r.Use(middleware.Recoverer)
	r.Use(middleware.Timeout(cfg.HRISQueryTimeout + 5*time.Second))

	r.Route("/api/v1/hris", func(r chi.Router) {
		r.Get("/health", h.Health)

		r.Group(func(r chi.Router) {
			r.Use(apiKeyAuth(cfg.APIKey))
			r.Get("/employees", h.ListEmployees)
			r.Get("/drivers", h.ListDrivers)
			r.Get("/drivers/attendance", h.ListDriverAttendance)
			r.Get("/approvals/hierarchy", h.ListApprovalHierarchy)
			r.Get("/meta/lookups", h.GetLookups)
		})
	})

	srv := &http.Server{
		Addr:              ":" + cfg.AppPort,
		Handler:           r,
		ReadHeaderTimeout: 5 * time.Second,
		WriteTimeout:      cfg.HRISQueryTimeout + 10*time.Second,
		IdleTimeout:       60 * time.Second,
	}

	go func() {
		log.Printf("HRIS Bridge listening on :%s (env=%s, include_gm_as_director=%v)", cfg.AppPort, cfg.AppEnv, cfg.IncludeGMAsDirector)
		if err := srv.ListenAndServe(); err != nil && err != http.ErrServerClosed {
			log.Fatalf("Server berhenti tak terduga: %v", err)
		}
	}()

	stop := make(chan os.Signal, 1)
	signal.Notify(stop, syscall.SIGINT, syscall.SIGTERM)
	<-stop

	shutdownCtx, shutdownCancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer shutdownCancel()
	_ = srv.Shutdown(shutdownCtx)
	log.Println("HRIS Bridge berhenti dengan aman")
}

func apiKeyAuth(expected string) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			if expected == "" {
				next.ServeHTTP(w, r)
				return
			}
			provided := strings.TrimSpace(r.Header.Get("X-API-Key"))
			if provided == "" {
				auth := strings.TrimSpace(r.Header.Get("Authorization"))
				if strings.HasPrefix(strings.ToLower(auth), "bearer ") {
					provided = strings.TrimSpace(auth[7:])
				}
			}
			if subtle.ConstantTimeCompare([]byte(provided), []byte(expected)) != 1 {
				w.Header().Set("Content-Type", "application/json; charset=utf-8")
				w.WriteHeader(http.StatusUnauthorized)
				_, _ = w.Write([]byte(`{"success":false,"error":{"code":"UNAUTHORIZED","message":"API key tidak valid"}}`))
				return
			}
			next.ServeHTTP(w, r)
		})
	}
}
