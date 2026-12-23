package main

import (
	"context"
	"errors"
	"log"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"github.com/go-chi/chi/v5"
	chimw "github.com/go-chi/chi/v5/middleware"

	"pool-station/api/internal/config"
	appmw "pool-station/api/internal/middleware"
	"pool-station/api/internal/modules/aud"
	"pool-station/api/internal/modules/bkg"
	"pool-station/api/internal/modules/dynmaster"
	"pool-station/api/internal/modules/emp"
	"pool-station/api/internal/modules/flt"
	"pool-station/api/internal/modules/geo"
	"pool-station/api/internal/modules/integration"
	"pool-station/api/internal/modules/ops"
	"pool-station/api/internal/modules/rbac"
	"pool-station/api/internal/modules/sys"
	"pool-station/api/internal/pkg"
)

func main() {
	cfg, err := config.Load()
	if err != nil {
		log.Fatalf("load config: %v", err)
	}

	rootCtx, cancelWorkers := context.WithCancel(context.Background())
	defer cancelWorkers()

	pool, err := pkg.NewDBPool(rootCtx, cfg.DBURL)
	if err != nil {
		log.Fatalf("init db pool: %v", err)
	}
	defer pool.Close()

	// Initialize repositories, services, and handlers for all modules (v2.6.0).
	sysHandler := sys.NewHandler(sys.NewService(pool, sys.NewRepository()))
	empHandler := emp.NewHandler(emp.NewService(pool, emp.NewRepository(), cfg.HRISWebhookSecret))
	fltHandler := flt.NewHandler(flt.NewService(pool, flt.NewRepository()))
	bkgHandler := bkg.NewHandler(bkg.NewService(pool, bkg.NewRepository()))
	opsHandler := ops.NewHandler(ops.NewService(pool, ops.NewRepository()))
	geoHandler := geo.NewHandler(geo.NewService(pool, geo.NewRepository()))
	audHandler := aud.NewHandler(aud.NewService(pool, aud.NewRepository()))
	rbacHandler := rbac.NewHandler(rbac.NewService(pool, rbac.NewRepository(), cfg.JWTSecret))
	dynHandler := dynmaster.NewHandler(dynmaster.NewService(pool, dynmaster.NewRepository()))

	intRepo := integration.NewRepository()
	encKeyBytes := pkg.DeriveAES256Key(cfg.IntegrationEncKey)
	webhookDispatcher := integration.NewDispatcher(pool, intRepo, encKeyBytes)
	intHandler := integration.NewHandler(integration.NewService(pool, intRepo, webhookDispatcher, cfg.IntegrationEncKey))

	// Start background outbound webhook exponential backoff retry worker.
	go webhookDispatcher.StartRetryWorker(rootCtx)

	r := chi.NewRouter()
	r.Use(appmw.CORS)
	r.Use(chimw.RequestID)
	r.Use(chimw.RealIP)
	r.Use(chimw.Logger)
	r.Use(chimw.Recoverer)
	r.Use(chimw.Timeout(30 * time.Second))

	r.Route("/api/v1", func(api chi.Router) {
		// Public health check
		api.Get("/health", func(w http.ResponseWriter, req *http.Request) {
			pingCtx, cancel := context.WithTimeout(req.Context(), 3*time.Second)
			defer cancel()

			if err := pool.Ping(pingCtx); err != nil {
				log.Printf("health db ping failed: %v", err)
				pkg.RespondError(w, http.StatusServiceUnavailable, "DB_UNAVAILABLE", "Koneksi database gagal")
				return
			}

			pkg.RespondOK(w, http.StatusOK, "Pool Station API v2.6.0 running", map[string]any{
				"status":   "ok",
				"version":  "2.6.0",
				"env":      cfg.AppEnv,
				"database": "connected",
			}, nil)
		})

		// Public Auth endpoints
		api.Post("/auth/login", rbacHandler.Login)
		api.Post("/auth/refresh", rbacHandler.Refresh)

		// Inbound Webhooks (HMAC-SHA256 authenticated & idempotent)
		api.Post("/webhooks/hris/employees", empHandler.WebhookEmployees)
		api.Post("/webhooks/hris/driver-schedules", empHandler.WebhookDriverSchedules)
		api.Post("/webhooks/inbound/{endpoint_token}", intHandler.InboundWebhook)

		// Read-only Kiosk Device Token route (/board?kiosk=true)
		api.Group(func(kiosk chi.Router) {
			kiosk.Use(appmw.KioskAuth(pool))
			kiosk.Get("/kiosk/board", rbacHandler.GetKioskBoard)
		})

		// Tenant-scoped REST API routes (RLS + JWT/Dev Headers + RBAC 3D Scopes/Delegations)
		api.Group(func(protected chi.Router) {
			protected.Use(appmw.TenantContextWithJWT(cfg.JWTSecret))
			protected.Use(appmw.LoadRBAC3D(pool))

			// Auth session endpoints
			protected.Post("/auth/logout", rbacHandler.Logout)
			protected.Get("/auth/me", rbacHandler.Me)

			// 1. sys: Tenant policies & Pools
			protected.Get("/tenants/policies", sysHandler.GetPolicy)
			protected.Put("/tenants/policies", sysHandler.UpdatePolicy)
			protected.Get("/pools", sysHandler.ListPools)
			protected.Post("/pools", sysHandler.CreatePool)
			protected.Patch("/pools/{id}", sysHandler.UpdatePool)

			// 2. rbac: 3D Scopes, Delegations, Active Sessions & Kiosk Tokens
			protected.Get("/users/scopes", rbacHandler.ListScopes)
			protected.Post("/users/scopes", rbacHandler.CreateScope)
			protected.Patch("/users/scopes/{id}", rbacHandler.UpdateScope)
			protected.Delete("/users/scopes/{id}", rbacHandler.DeleteScope)

			protected.Get("/approval-delegations", rbacHandler.ListDelegations)
			protected.Post("/approval-delegations", rbacHandler.CreateDelegation)
			protected.Post("/approval-delegations/{id}/revoke", rbacHandler.RevokeDelegation)

			protected.Get("/sessions", rbacHandler.ListSessions)
			protected.Post("/sessions/{id}/revoke", rbacHandler.RevokeSession)

			protected.Get("/kiosk-tokens", rbacHandler.ListKioskTokens)
			protected.Post("/kiosk-tokens", rbacHandler.CreateKioskToken)
			protected.Post("/kiosk-tokens/{id}/revoke", rbacHandler.RevokeKioskToken)

			// 3. dynmaster: Dynamic References & Custom Fields
			protected.Get("/references", dynHandler.ListReferences)
			protected.Post("/references", dynHandler.CreateReference)
			protected.Patch("/references/{id}", dynHandler.UpdateReference)
			protected.Delete("/references/{id}", dynHandler.DeleteReference)

			protected.Get("/custom-fields/definitions", dynHandler.ListCustomFieldDefs)
			protected.Post("/custom-fields/definitions", dynHandler.CreateCustomFieldDef)
			protected.Patch("/custom-fields/definitions/{id}", dynHandler.UpdateCustomFieldDef)
			protected.Delete("/custom-fields/definitions/{id}", dynHandler.DeleteCustomFieldDef)
			protected.Get("/custom-fields/values/{entity_type}/{entity_id}", dynHandler.GetCustomFieldValues)
			protected.Put("/custom-fields/values/{entity_type}/{entity_id}", dynHandler.UpsertCustomFieldValues)

			// 4. integration: Connectors, Webhooks, Delivery Logs & Replay
			protected.Get("/integrations/connectors", intHandler.ListConnectors)
			protected.Post("/integrations/connectors", intHandler.CreateConnector)
			protected.Get("/integrations/connectors/{id}", intHandler.GetConnector)
			protected.Patch("/integrations/connectors/{id}", intHandler.UpdateConnector)
			protected.Delete("/integrations/connectors/{id}", intHandler.DeleteConnector)
			protected.Post("/integrations/connectors/{id}/test", intHandler.TestConnector)
			protected.Post("/integrations/connectors/{id}/dry-run", intHandler.DryRunConnector)
			protected.Post("/integrations/connectors/{id}/sync", intHandler.SyncConnector)

			protected.Get("/webhooks", intHandler.ListWebhooks)
			protected.Post("/webhooks", intHandler.CreateWebhook)
			protected.Get("/webhooks/{id}", intHandler.GetWebhook)
			protected.Patch("/webhooks/{id}", intHandler.UpdateWebhook)
			protected.Delete("/webhooks/{id}", intHandler.DeleteWebhook)
			protected.Post("/webhooks/{id}/rotate-secret", intHandler.RotateSecret)
			protected.Post("/webhooks/{id}/test", intHandler.TestWebhook)
			protected.Get("/webhooks/{id}/deliveries", intHandler.ListDeliveries)

			protected.Get("/webhook-deliveries/{id}", intHandler.GetDelivery)
			protected.Post("/webhook-deliveries/{id}/replay", intHandler.ReplayDelivery)

			// 5. emp: Employees & Available drivers
			protected.Get("/employees", empHandler.ListEmployees)
			protected.Get("/drivers/available", empHandler.ListAvailableDrivers)
			protected.Get("/drivers/schedules", empHandler.ListDriverSchedules)

			// 6. flt: Vehicles, Vendors, Documents & Fleet Cards
			protected.Get("/vehicles", fltHandler.ListVehicles)
			protected.Post("/vehicles", fltHandler.CreateVehicle)
			protected.Get("/vehicles/{id}", fltHandler.GetVehicle)
			protected.Patch("/vehicles/{id}", fltHandler.UpdateVehicle)
			protected.Post("/vehicles/{id}/replacement", fltHandler.LinkReplacement)
			protected.Get("/vehicles/{id}/documents", fltHandler.ListVehicleDocuments)
			protected.Post("/vehicles/{id}/documents", fltHandler.CreateVehicleDocument)
			protected.Get("/vehicles/{id}/location", geoHandler.GetVehicleLocation)

			protected.Get("/rental-vendors", fltHandler.ListRentalVendors)
			protected.Post("/rental-vendors", fltHandler.CreateRentalVendor)

			protected.Get("/fleet-cards", fltHandler.ListFleetCards)
			protected.Post("/fleet-cards", fltHandler.CreateFleetCard)

			// 7. bkg + ops + aud endpoints under /bookings
			protected.Get("/bookings", bkgHandler.List)
			protected.With(appmw.Idempotency).Post("/bookings", bkgHandler.Create)
			protected.Post("/bookings/emergency", bkgHandler.CreateEmergency)
			protected.Get("/bookings/{id}/approvals", bkgHandler.ListApprovals)
			protected.Post("/bookings/{id}/approve", bkgHandler.Approve)
			protected.Patch("/bookings/{id}/dispatch", bkgHandler.Dispatch)
			protected.Post("/bookings/{id}/cancel", bkgHandler.Cancel)
			protected.Post("/bookings/{id}/reassign-vehicle", bkgHandler.ReassignVehicle)
			protected.With(appmw.Idempotency).Post("/bookings/{id}/check-out", opsHandler.CheckOut)
			protected.With(appmw.Idempotency).Post("/bookings/{id}/check-in", opsHandler.CheckIn)
			protected.Post("/bookings/{id}/expenses", opsHandler.CreateExpense)
			protected.Get("/bookings/{id}/pii-access", audHandler.GetBookingPII)

			// 8. ops: Issue Triage (Fleetio Wave 1)
			protected.Get("/issues", opsHandler.ListIssues)
			protected.Post("/issues", opsHandler.CreateIssue)
			protected.Post("/issues/convert-to-work-order", opsHandler.ConvertIssuesToWorkOrder)
			protected.Get("/issues/{id}", opsHandler.GetIssueDetail)
			protected.Patch("/issues/{id}", opsHandler.UpdateIssue)

			// 9. ops: Inspection templates, Work orders + Items, Incidents & Traffic fines
			protected.Get("/inspection-templates", opsHandler.ListInspectionTemplates)
			protected.Post("/inspection-templates", opsHandler.CreateInspectionTemplate)
			protected.Patch("/inspection-templates/{id}", opsHandler.UpdateInspectionTemplate)

			protected.Get("/work-orders", opsHandler.ListWorkOrders)
			protected.Post("/work-orders", opsHandler.CreateWorkOrder)
			protected.Get("/work-orders/{id}", opsHandler.GetWorkOrderDetail)
			protected.Patch("/work-orders/{id}/status", opsHandler.UpdateWorkOrderStatus)
			protected.Get("/work-orders/{id}/items", opsHandler.ListWorkOrderItems)
			protected.Post("/work-orders/{id}/items", opsHandler.CreateWorkOrderItem)
			protected.Patch("/work-orders/{id}/items/{item_id}", opsHandler.UpdateWorkOrderItem)
			protected.Delete("/work-orders/{id}/items/{item_id}", opsHandler.DeleteWorkOrderItem)

			protected.Get("/incidents", opsHandler.ListIncidents)
			protected.Post("/incidents", opsHandler.CreateIncident)
			protected.Get("/traffic-fines", opsHandler.ListTrafficFines)
			protected.Post("/traffic-fines", opsHandler.CreateTrafficFine)

			// 10. geo: Geofences, Telemetry & Alerts
			protected.Get("/geofences", geoHandler.ListGeofences)
			protected.Post("/geofences", geoHandler.CreateGeofence)
			protected.Post("/telemetry/ingest", geoHandler.IngestTelemetry)
			protected.Get("/geofence-alerts", geoHandler.ListAlerts)

			// 11. aud: Read-only audit logs & CSV export
			protected.Get("/audit-logs", audHandler.ListAuditLogs)
			protected.Get("/audit-logs/export", audHandler.ExportAuditLogs)
		})
	})

	addr := ":" + cfg.AppPort
	srv := &http.Server{
		Addr:              addr,
		Handler:           r,
		ReadHeaderTimeout: 10 * time.Second,
	}

	serverErr := make(chan error, 1)
	go func() {
		log.Printf("Pool Station API v2.6.0 listening on %s (env=%s)", addr, cfg.AppEnv)
		if err := srv.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
			serverErr <- err
		}
	}()

	stop := make(chan os.Signal, 1)
	signal.Notify(stop, syscall.SIGINT, syscall.SIGTERM)

	select {
	case err := <-serverErr:
		log.Fatalf("server error: %v", err)
	case sig := <-stop:
		log.Printf("shutdown signal received: %s", sig)
	}

	cancelWorkers()
	shutdownCtx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()

	if err := srv.Shutdown(shutdownCtx); err != nil {
		log.Printf("graceful shutdown error: %v", err)
	}
	log.Println("Pool Station API stopped")
}
