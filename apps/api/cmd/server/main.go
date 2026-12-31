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
	"github.com/google/uuid"

	"pool-station/api/internal/config"
	appmw "pool-station/api/internal/middleware"
	"pool-station/api/internal/modules/asset"
	"pool-station/api/internal/modules/aud"
	"pool-station/api/internal/modules/bkg"
	"pool-station/api/internal/modules/bkgdoc"
	"pool-station/api/internal/modules/comm"
	"pool-station/api/internal/modules/dynmaster"
	"pool-station/api/internal/modules/emp"
	"pool-station/api/internal/modules/fleetio"
	"pool-station/api/internal/modules/flt"
	"pool-station/api/internal/modules/geo"
	"pool-station/api/internal/modules/integration"
	"pool-station/api/internal/modules/ops"
	"pool-station/api/internal/modules/opsworker"
	"pool-station/api/internal/modules/rbac"
	"pool-station/api/internal/modules/sopflow"
	"pool-station/api/internal/modules/sys"
	"pool-station/api/internal/modules/syspush"
	"pool-station/api/internal/modules/sysstorage"
	"pool-station/api/internal/pkg"
	"pool-station/api/internal/pkg/storage"
)

type compositeEventBus struct {
	webhooks  *integration.Dispatcher
	workflows *fleetio.Service
	realtime  *pkg.RealtimeHub
	push      *syspush.Service
}

func (b *compositeEventBus) DispatchEvent(ctx context.Context, tenantID uuid.UUID, eventName string, payload map[string]any) {
	if b.realtime != nil {
		b.realtime.Publish(tenantID, eventName, payload)
	}
	if b.push != nil {
		b.push.HandleEvent(ctx, tenantID, eventName, payload)
	}
	if b.webhooks != nil {
		b.webhooks.DispatchEvent(ctx, tenantID, eventName, payload)
	}
	if b.workflows != nil {
		b.workflows.EvaluateWorkflowsForEvent(ctx, tenantID, eventName, payload)
	}
}

type compositeAlertNotifier struct {
	comm *comm.Handler
	push *syspush.Service
}

func (n *compositeAlertNotifier) NotifyGPSWatchdogAlert(ctx context.Context, tenantID uuid.UUID, bookingCode, subjectPhone, subjectName, plateNumber string, silenceMins int) {
	if n.comm != nil {
		n.comm.NotifyGPSWatchdogAlert(ctx, tenantID, bookingCode, subjectPhone, subjectName, plateNumber, silenceMins)
	}
	if n.push != nil {
		n.push.NotifyGPSWatchdogAlert(ctx, tenantID, bookingCode, subjectPhone, subjectName, plateNumber, silenceMins)
	}
}

func (n *compositeAlertNotifier) NotifyKeyOverdueAlert(ctx context.Context, tenantID uuid.UUID, bookingCode, subjectPhone, subjectName, plateNumber string, overdueMins int) {
	if n.comm != nil {
		n.comm.NotifyKeyOverdueAlert(ctx, tenantID, bookingCode, subjectPhone, subjectName, plateNumber, overdueMins)
	}
	if n.push != nil {
		n.push.NotifyKeyOverdueAlert(ctx, tenantID, bookingCode, subjectPhone, subjectName, plateNumber, overdueMins)
	}
}

func main() {
	cfg, err := config.Load()
	if err != nil {
		log.Fatalf("load config: %v", err)
	}

	rootCtx, cancelWorkers := context.WithCancel(context.Background())
	defer cancelWorkers()

	pool, err := pkg.NewDBPoolWithLimits(rootCtx, cfg.DBURL, cfg.DBMaxConns, cfg.DBMinConns)
	if err != nil {
		log.Fatalf("init db pool: %v", err)
	}
	defer pool.Close()

	appmw.SetIdempotencyPool(pool)
	go appmw.StartIdempotencyCleanup(rootCtx, pool)

	sysHandler := sys.NewHandler(sys.NewService(pool, sys.NewRepository()))
	empHandler := emp.NewHandler(emp.NewService(pool, emp.NewRepository(), cfg.HRISWebhookSecret))
	fltHandler := flt.NewHandler(flt.NewService(pool, flt.NewRepository()))
	fleetioService := fleetio.NewService(pool, fleetio.NewRepository())
	fleetioHandler := fleetio.NewHandler(fleetioService)
	bkgService := bkg.NewService(pool, bkg.NewRepository())
	bkgHandler := bkg.NewHandler(bkgService)
	bkgDocHandler := bkgdoc.NewHandler(pool)
	if err := os.MkdirAll(cfg.ReportImageDir, 0o755); err != nil {
		log.Fatalf("init report image dir: %v", err)
	}
	encKeyBytes := pkg.DeriveAES256Key(cfg.IntegrationEncKey)
	localStore, err := storage.NewLocalStore(cfg.ReportImageDir)
	if err != nil {
		log.Fatalf("init local storage: %v", err)
	}
	var defaultStore storage.ObjectStorage = localStore
	if cfg.StorageDriver == "s3" {
		s3Store, s3Err := storage.NewS3Store(storage.S3Config{
			Provider:      cfg.StorageProvider,
			Endpoint:      cfg.S3Endpoint,
			Bucket:        cfg.S3Bucket,
			Region:        cfg.S3Region,
			AccessKey:     cfg.S3AccessKey,
			SecretKey:     cfg.S3SecretKey,
			UsePathStyle:  cfg.S3UsePathStyle,
			PublicBaseURL: cfg.S3PublicBaseURL,
		})
		if s3Err != nil {
			if cfg.AppEnv == "development" {
				log.Printf("WARNING: init default S3 storage gagal (%v); fallback ke local store", s3Err)
			} else {
				log.Fatalf("init S3 storage: %v", s3Err)
			}
		} else {
			defaultStore = s3Store
			hcCtx, hcCancel := context.WithTimeout(rootCtx, 5*time.Second)
			if hcErr := s3Store.HealthCheck(hcCtx); hcErr != nil {
				log.Printf("WARNING: health check default S3 (%s -> %s/%s) gagal: %v", s3Store.Provider(), s3Store.Endpoint(), s3Store.Bucket(), hcErr)
			} else {
				log.Printf("Object storage ready: %s -> %s/%s", s3Store.Provider(), s3Store.Endpoint(), s3Store.Bucket())
			}
			hcCancel()
		}
	}
	presignTTL := time.Duration(cfg.S3PresignTTLMinutes) * time.Minute
	storageResolver := storage.NewResolver(pool, encKeyBytes, defaultStore, localStore, presignTTL)
	sopHandler := sopflow.NewHandlerWithStorageResolver(pool, cfg.ReportImageDir, storageResolver)
	sysStorageHandler := sysstorage.NewHandler(pool, encKeyBytes, storageResolver)
	opsService := ops.NewService(pool, ops.NewRepository())
	opsHandler := ops.NewHandler(opsService)
	geoHandler := geo.NewHandler(geo.NewService(pool, geo.NewRepository()))
	audService := aud.NewService(pool, aud.NewRepository())
	audHandler := aud.NewHandler(audService)
	rbacHandler := rbac.NewHandler(rbac.NewService(pool, rbac.NewRepository(), cfg.JWTSecret))
	dynHandler := dynmaster.NewHandler(dynmaster.NewService(pool, dynmaster.NewRepository()))

	intRepo := integration.NewRepository()
	webhookDispatcher := integration.NewDispatcher(pool, intRepo, encKeyBytes)
	intService := integration.NewService(pool, intRepo, webhookDispatcher, cfg.IntegrationEncKey)
	intHandler := integration.NewHandler(intService)

	mediaSignKey := pkg.DeriveMediaSigningKey(cfg.JWTSecret, cfg.IntegrationEncKey)
	fleetioService.SetMediaSigningKey(mediaSignKey)
	opsService.SetMediaSigningKey(mediaSignKey)
	audService.SetMediaSigningKey(mediaSignKey)
	sopHandler.SetMediaAuth(cfg.JWTSecret, mediaSignKey)

	realtimeHub := pkg.NewRealtimeHub()
	pushService := syspush.NewService(pool, encKeyBytes)
	pushHandler := syspush.NewHandler(pushService)
	fleetioService.SetEventDispatcher(webhookDispatcher)
	eventBus := &compositeEventBus{webhooks: webhookDispatcher, workflows: fleetioService, realtime: realtimeHub, push: pushService}

	commHandler := comm.NewHandler(pool, encKeyBytes)
	sopHandler.SetNotifier(&compositeAlertNotifier{comm: commHandler, push: pushService})
	sopHandler.SetEventPublisher(func(tenantID uuid.UUID, eventName string, payload map[string]any) {
		realtimeHub.Publish(tenantID, eventName, payload)
		pushService.HandleEvent(context.Background(), tenantID, eventName, payload)
	})
	bkgService.SetEventDispatcher(eventBus)
	opsService.SetEventDispatcher(eventBus)

	assetRepo := asset.NewRepository()
	erpOutboxWorker := asset.NewOutboxWorker(pool, assetRepo, encKeyBytes)
	assetHandler := asset.NewHandler(asset.NewService(pool, assetRepo), erpOutboxWorker)

	opsScheduler := opsworker.NewScheduler(pool, eventBus, intService)

	go webhookDispatcher.StartRetryWorker(rootCtx)
	go sopHandler.StartWatchdogWorkers(rootCtx)
	go erpOutboxWorker.Start(rootCtx)
	go opsScheduler.Start(rootCtx)

	r := chi.NewRouter()
	r.Use(appmw.CORSWithConfig(cfg.AppEnv, cfg.CORSAllowedOrigins))
	r.Use(chimw.RequestID)
	r.Use(chimw.RealIP)
	r.Use(chimw.Logger)
	r.Use(chimw.Recoverer)

	// Static secure serving for uploaded driver expense receipt images (/pool/report/image/<YYYYMM>/<file>)
	r.Get("/pool/report/image/*", sopHandler.ServeReportImage)

	r.Route("/api/v1", func(api chi.Router) {
		// Tenant-scoped SSE Real-Time Stream (tanpa Timeout 30 detik agar koneksi hidup terus)
		api.Group(func(sse chi.Router) {
			sse.Use(appmw.TenantContextWithConfig(cfg.JWTSecret, cfg.AppEnv))
			sse.Use(appmw.LoadRBAC3D(pool))
			sse.Get("/events/stream", func(w http.ResponseWriter, req *http.Request) {
				meta, ok := appmw.GetRequestMeta(req.Context())
				if !ok || meta.TenantID == uuid.Nil {
					pkg.RespondError(w, http.StatusUnauthorized, "UNAUTHORIZED", "Sesi tidak valid untuk stream real-time")
					return
				}
				realtimeHub.ServeSSEWithFilter(w, req, meta.TenantID, pkg.RealtimeSubscriberFilter{
					UserID:          meta.UserID,
					RestrictedToOwn: appmw.IsDriverOnly(meta) || appmw.IsUserOnly(meta),
				})
			})
		})

		api.Group(func(rest chi.Router) {
			rest.Use(chimw.Timeout(30 * time.Second))
			rest.Use(chimw.Compress(5))
			rest.Get("/pool/report/image/*", sopHandler.ServeReportImage)
			// Public SOP v2.7 endpoints with per-IP rate limiting against enumeration/spam
			rest.Group(func(pub chi.Router) {
				pub.Use(appmw.RateLimit(20, time.Minute))
				sopHandler.RegisterPublicRoutes(pub, "")
			})
			commHandler.RegisterPublicRoutes(rest, "")
		})

		// Public health check
		api.Get("/health", func(w http.ResponseWriter, req *http.Request) {
			pingCtx, cancel := context.WithTimeout(req.Context(), 3*time.Second)
			defer cancel()

			if err := pool.Ping(pingCtx); err != nil {
				log.Printf("health db ping failed: %v", err)
				pkg.RespondError(w, http.StatusServiceUnavailable, "DB_UNAVAILABLE", "Koneksi database gagal")
				return
			}

			storageInfo := map[string]any{
				"driver":   defaultStore.Driver(),
				"provider": defaultStore.Provider(),
				"bucket":   defaultStore.Bucket(),
				"status":   "ok",
			}
			var activeTenantID uuid.UUID
			if tErr := pool.QueryRow(pingCtx, `SELECT id FROM sys_tenants WHERE is_active = TRUE ORDER BY created_at ASC LIMIT 1`).Scan(&activeTenantID); tErr == nil {
				resolved := storageResolver.ForTenant(pingCtx, activeTenantID)
				if resolved.Store != nil {
					storageInfo["driver"] = resolved.Store.Driver()
					storageInfo["provider"] = resolved.Store.Provider()
					storageInfo["bucket"] = resolved.Store.Bucket()
					if hcErr := resolved.Store.HealthCheck(pingCtx); hcErr != nil {
						storageInfo["status"] = "degraded"
						storageInfo["error"] = hcErr.Error()
					}
				}
			}

			pkg.RespondOK(w, http.StatusOK, "Pool Station EAM API v2.8.0 running", map[string]any{
				"status":   "ok",
				"version":  "2.8.0",
				"env":      cfg.AppEnv,
				"database": "connected",
				"storage":  storageInfo,
			}, nil)
		})

		// Public Auth endpoints (rate-limited per IP against brute-force)
		api.With(appmw.RateLimit(10, time.Minute)).Post("/auth/login", rbacHandler.Login)
		api.With(appmw.RateLimit(30, time.Minute)).Post("/auth/refresh", rbacHandler.Refresh)

		// Inbound Webhooks (HMAC-SHA256 authenticated & idempotent)
		api.Post("/webhooks/hris/employees", empHandler.WebhookEmployees)
		api.Post("/webhooks/hris/driver-schedules", empHandler.WebhookDriverSchedules)
		api.Post("/webhooks/inbound/{endpoint_token}", intHandler.InboundWebhook)

		// Read-only Kiosk Device Token route (/board?kiosk=true)
		api.Group(func(kiosk chi.Router) {
			kiosk.Use(chimw.Timeout(30 * time.Second))
			kiosk.Use(chimw.Compress(5))
			kiosk.Use(appmw.KioskAuth(pool))
			kiosk.With(appmw.RequirePermission("board:kiosk")).Get("/kiosk/board", rbacHandler.GetKioskBoard)
		})

		// Tenant-scoped REST API routes (RLS + Env-Strict JWT + RBAC 3.5D)
		api.Group(func(protected chi.Router) {
			protected.Use(chimw.Timeout(30 * time.Second))
			protected.Use(chimw.Compress(5))
			protected.Use(appmw.TenantContextWithConfig(cfg.JWTSecret, cfg.AppEnv))
			protected.Use(appmw.LoadRBAC3D(pool))

			// Auth session endpoints
			protected.Post("/auth/logout", rbacHandler.Logout)
			protected.Post("/auth/change-password", rbacHandler.ChangePassword)
			protected.Get("/auth/me", rbacHandler.Me)
			protected.With(appmw.RequirePermission("users:manage")).Post("/users/{id}/set-password", rbacHandler.AdminSetUserPassword)

			// 1. sys: Tenant policies & Pools
			protected.Get("/tenants/policies", sysHandler.GetPolicy)
			protected.With(appmw.RequirePermission("master:manage")).Put("/tenants/policies", sysHandler.UpdatePolicy)
			protected.Get("/pools", sysHandler.ListPools)
			protected.With(appmw.RequirePermission("master:manage")).Post("/pools", sysHandler.CreatePool)
			protected.With(appmw.RequirePermission("master:manage")).Patch("/pools/{id}", sysHandler.UpdatePool)
			pushHandler.RegisterProtectedRoutes(protected)

			// 2. rbac: Permissions Catalog, Custom Roles, 3.5D Scopes, Delegations, Sessions & Kiosk Tokens
			protected.With(appmw.RequireAnyPermission("rbac:manage", "users:view")).Get("/permissions", rbacHandler.ListPermissions)
			protected.With(appmw.RequireAnyPermission("rbac:manage", "users:view")).Get("/roles", rbacHandler.ListRoles)
			protected.With(appmw.RequirePermission("rbac:manage")).Post("/roles", rbacHandler.CreateRole)
			protected.With(appmw.RequirePermission("rbac:manage")).Patch("/roles/{id}", rbacHandler.UpdateRole)
			protected.With(appmw.RequirePermission("rbac:manage")).Put("/roles/{id}/permissions", rbacHandler.ReplaceRolePermissions)
			protected.With(appmw.RequirePermission("rbac:manage")).Delete("/roles/{id}", rbacHandler.DeleteRole)

			protected.Get("/users/scopes", rbacHandler.ListScopes)
			protected.With(appmw.RequirePermission("users:manage")).Post("/users/scopes", rbacHandler.CreateScope)
			protected.With(appmw.RequirePermission("users:manage")).Patch("/users/scopes/{id}", rbacHandler.UpdateScope)
			protected.With(appmw.RequirePermission("users:manage")).Delete("/users/scopes/{id}", rbacHandler.DeleteScope)

			protected.Get("/approval-delegations", rbacHandler.ListDelegations)
			protected.With(appmw.RequireAnyPermission("users:manage", "delegation:manage_self")).Post("/approval-delegations", rbacHandler.CreateDelegation)
			protected.With(appmw.RequireAnyPermission("users:manage", "delegation:manage_self")).Post("/approval-delegations/{id}/revoke", rbacHandler.RevokeDelegation)

			protected.With(appmw.RequirePermission("users:view")).Get("/sessions", rbacHandler.ListSessions)
			protected.With(appmw.RequirePermission("users:manage")).Post("/sessions/{id}/revoke", rbacHandler.RevokeSession)

			protected.With(appmw.RequirePermission("users:view")).Get("/kiosk-tokens", rbacHandler.ListKioskTokens)
			protected.With(appmw.RequirePermission("users:manage")).Post("/kiosk-tokens", rbacHandler.CreateKioskToken)
			protected.With(appmw.RequirePermission("users:manage")).Post("/kiosk-tokens/{id}/revoke", rbacHandler.RevokeKioskToken)

			// 3. dynmaster: Dynamic References & Custom Fields
			protected.Get("/references", dynHandler.ListReferences)
			protected.With(appmw.RequirePermission("master:manage")).Post("/references", dynHandler.CreateReference)
			protected.With(appmw.RequirePermission("master:manage")).Patch("/references/{id}", dynHandler.UpdateReference)
			protected.With(appmw.RequirePermission("master:manage")).Delete("/references/{id}", dynHandler.DeleteReference)

			protected.Get("/custom-fields/definitions", dynHandler.ListCustomFieldDefs)
			protected.With(appmw.RequirePermission("custom_field:manage")).Post("/custom-fields/definitions", dynHandler.CreateCustomFieldDef)
			protected.With(appmw.RequirePermission("custom_field:manage")).Patch("/custom-fields/definitions/{id}", dynHandler.UpdateCustomFieldDef)
			protected.With(appmw.RequirePermission("custom_field:manage")).Delete("/custom-fields/definitions/{id}", dynHandler.DeleteCustomFieldDef)
			protected.Get("/custom-fields/values/{entity_type}/{entity_id}", dynHandler.GetCustomFieldValues)
			protected.With(appmw.RequireAnyPermission("custom_field:manage", "fleet:manage", "booking:create", "maintenance:manage", "master:manage")).Put("/custom-fields/values/{entity_type}/{entity_id}", dynHandler.UpsertCustomFieldValues)

			// 3b. comm: Email SMTP, WhatsApp Gateway & Telegram alerts
			commHandler.RegisterProtectedRoutes(protected)
			sysStorageHandler.RegisterProtectedRoutes(protected)

			// 4. integration: Connectors, Webhooks, Delivery Logs & Replay
			protected.With(appmw.RequirePermission("integration:view")).Get("/integrations/connectors", intHandler.ListConnectors)
			protected.With(appmw.RequirePermission("integration:manage")).Post("/integrations/connectors", intHandler.CreateConnector)
			protected.With(appmw.RequirePermission("integration:view")).Get("/integrations/connectors/{id}", intHandler.GetConnector)
			protected.With(appmw.RequirePermission("integration:manage")).Patch("/integrations/connectors/{id}", intHandler.UpdateConnector)
			protected.With(appmw.RequirePermission("integration:manage")).Delete("/integrations/connectors/{id}", intHandler.DeleteConnector)
			protected.With(appmw.RequirePermission("integration:view")).Post("/integrations/connectors/{id}/test", intHandler.TestConnector)
			protected.With(appmw.RequirePermission("integration:view")).Post("/integrations/connectors/{id}/dry-run", intHandler.DryRunConnector)
			protected.With(appmw.RequirePermission("integration:manage")).Post("/integrations/connectors/{id}/sync", intHandler.SyncConnector)

			protected.With(appmw.RequirePermission("webhook:view")).Get("/webhooks", intHandler.ListWebhooks)
			protected.With(appmw.RequirePermission("webhook:manage")).Post("/webhooks", intHandler.CreateWebhook)
			protected.With(appmw.RequirePermission("webhook:view")).Get("/webhooks/{id}", intHandler.GetWebhook)
			protected.With(appmw.RequirePermission("webhook:manage")).Patch("/webhooks/{id}", intHandler.UpdateWebhook)
			protected.With(appmw.RequirePermission("webhook:manage")).Delete("/webhooks/{id}", intHandler.DeleteWebhook)
			protected.With(appmw.RequirePermission("webhook:manage")).Post("/webhooks/{id}/rotate-secret", intHandler.RotateSecret)
			protected.With(appmw.RequirePermission("webhook:view")).Post("/webhooks/{id}/test", intHandler.TestWebhook)
			protected.With(appmw.RequirePermission("webhook:view")).Get("/webhooks/{id}/deliveries", intHandler.ListDeliveries)

			protected.With(appmw.RequirePermission("webhook:view")).Get("/webhook-deliveries/{id}", intHandler.GetDelivery)
			protected.With(appmw.RequirePermission("webhook:manage")).Post("/webhook-deliveries/{id}/replay", intHandler.ReplayDelivery)

			// 5. emp: Employees & Available drivers
			protected.Get("/employees", empHandler.ListEmployees)
			protected.Get("/drivers", empHandler.ListDrivers)
			protected.Get("/drivers/available", empHandler.ListAvailableDrivers)
			protected.Get("/drivers/schedules", empHandler.ListDriverSchedules)

			// 6. flt: Vehicles, Vendors, Documents, Alerts Summary & Fleet Cards
			protected.Get("/alerts/summary", fltHandler.GetAlertsSummary)
			protected.Get("/vehicles", fltHandler.ListVehicles)
			protected.With(appmw.RequirePermission("fleet:manage")).Post("/vehicles", fltHandler.CreateVehicle)
			protected.Get("/vehicles/{id}", fltHandler.GetVehicle)
			protected.With(appmw.RequirePermission("fleet:manage")).Patch("/vehicles/{id}", fltHandler.UpdateVehicle)
			protected.With(appmw.RequirePermission("fleet:manage")).Post("/vehicles/{id}/replacement", fltHandler.LinkReplacement)
			protected.Get("/vehicles/{id}/documents", fltHandler.ListVehicleDocuments)
			protected.With(appmw.RequirePermission("fleet:manage")).Post("/vehicles/{id}/documents", fltHandler.CreateVehicleDocument)
			protected.With(appmw.RequireAnyPermission("fleet:view", "maintenance:view", "booking:dispatch")).Get("/vehicles/{id}/medical-history", fltHandler.GetVehicleMedicalHistory)
			protected.With(appmw.RequireAnyPermission("fleet:view", "maintenance:view", "booking:dispatch")).Get("/vehicles/{id}/usage-history", fltHandler.GetVehicleUsageHistory)
			protected.With(appmw.RequireAnyPermission("fleet:manage", "maintenance:manage")).Post("/vehicles/{id}/medical-records", fltHandler.CreateVehicleMedicalRecord)
			protected.With(appmw.RequireAnyPermission("fleet:manage", "maintenance:manage")).Post("/vehicles/{id}/maintenance-programs", fltHandler.CreateMaintenanceProgram)
			protected.With(appmw.RequireAnyPermission("fleet:manage", "maintenance:manage")).Post("/vehicles/{id}/maintenance-programs/apply-standard", fltHandler.ApplyStandardMaintenancePrograms)
			protected.Get("/vehicles/{id}/location", geoHandler.GetVehicleLocation)

			protected.With(appmw.RequireAnyPermission("maintenance:view", "fleet:view")).Get("/maintenance-programs", fltHandler.ListMaintenancePrograms)
			protected.With(appmw.RequireAnyPermission("fleet:manage", "maintenance:manage")).Patch("/maintenance-programs/{id}", fltHandler.UpdateMaintenanceProgram)
			protected.With(appmw.RequireAnyPermission("fleet:manage", "maintenance:manage")).Post("/maintenance-programs/{id}/complete", fltHandler.CompleteMaintenanceProgram)

			protected.With(appmw.RequireAnyPermission("vendor:view", "fleet:view", "maintenance:view")).Get("/rental-vendors", fltHandler.ListRentalVendors)
			protected.With(appmw.RequirePermission("vendor:manage")).Post("/rental-vendors", fltHandler.CreateRentalVendor)

			protected.With(appmw.RequireAnyPermission("fuel:view", "fuel:manage", "handover:view", "fleet:view")).Get("/fleet-cards", fltHandler.ListFleetCards)
			protected.With(appmw.RequirePermission("fuel:manage")).Post("/fleet-cards", fltHandler.CreateFleetCard)

			// 7. bkg + ops + aud endpoints under /bookings
			protected.Get("/bookings", bkgHandler.List)
			protected.Get("/bookings/documents/verify", bkgDocHandler.VerifyDocumentQR)
			protected.Get("/bookings/{id}/documents/payload", bkgDocHandler.GetDocumentPayload)
			sopHandler.RegisterProtectedRoutes(protected)
			protected.With(appmw.Idempotency, appmw.RequirePermission("booking:create")).Post("/bookings", bkgHandler.Create)
			protected.With(appmw.RequirePermission("booking:override")).Post("/bookings/emergency", bkgHandler.CreateEmergency)
			protected.Get("/bookings/{id}/approvals", bkgHandler.ListApprovals)
			protected.With(appmw.RequireAnyPermission("booking:approve", "booking:override")).Post("/bookings/{id}/approve", bkgHandler.Approve)
			protected.With(appmw.RequirePermission("booking:dispatch")).Patch("/bookings/{id}/dispatch", bkgHandler.Dispatch)
			protected.With(appmw.RequireAnyPermission("booking:create", "booking:dispatch", "booking:override")).Patch("/bookings/{id}/reschedule", bkgHandler.Reschedule)
			protected.With(appmw.RequirePermission("booking:cancel")).Post("/bookings/{id}/cancel", bkgHandler.Cancel)
			protected.With(appmw.RequirePermission("booking:swap_vehicle")).Post("/bookings/{id}/reassign-vehicle", bkgHandler.ReassignVehicle)
			protected.With(appmw.Idempotency, appmw.RequirePermission("handover:execute")).Post("/bookings/{id}/check-out", opsHandler.CheckOut)
			protected.With(appmw.Idempotency, appmw.RequirePermission("handover:execute")).Post("/bookings/{id}/check-in", opsHandler.CheckIn)
			protected.With(appmw.RequireAnyPermission("expense:manage", "fuel:manage")).Post("/bookings/{id}/expenses", opsHandler.CreateExpense)
			protected.With(appmw.RequirePermission("pii:view")).Get("/bookings/{id}/pii-access", audHandler.GetBookingPII)

			protected.Get("/driver-assignments", bkgHandler.ListDriverAssignments)
			protected.With(appmw.RequirePermission("booking:dispatch")).Post("/driver-assignments", bkgHandler.CreateDriverAssignment)
			protected.With(appmw.RequirePermission("booking:dispatch")).Patch("/driver-assignments/{id}/reschedule", bkgHandler.RescheduleDriverAssignment)
			protected.With(appmw.RequireAnyPermission("booking:dispatch", "driver:view", "driver:manage")).Patch("/driver-assignments/{id}/status", bkgHandler.UpdateDriverAssignmentStatus)

			// 8. ops: Issue Triage
			protected.With(appmw.RequireAnyPermission("issue:view", "issue:report", "issue:manage", "maintenance:view")).Get("/issues", opsHandler.ListIssues)
			protected.With(appmw.Idempotency, appmw.RequirePermission("issue:report")).Post("/issues", opsHandler.CreateIssue)
			protected.With(appmw.RequirePermission("issue:manage")).Post("/issues/convert-to-work-order", opsHandler.ConvertIssuesToWorkOrder)
			protected.With(appmw.RequireAnyPermission("issue:view", "issue:report", "issue:manage", "maintenance:view")).Get("/issues/{id}", opsHandler.GetIssueDetail)
			protected.With(appmw.RequirePermission("issue:manage")).Patch("/issues/{id}", opsHandler.UpdateIssue)
			protected.Post("/issues/{id}/driver-verify", opsHandler.DriverVerifyIssue)

			// 9. ops: Inspection templates, Work orders + Items, Incidents & Traffic fines
			protected.Get("/inspection-templates", opsHandler.ListInspectionTemplates)
			protected.With(appmw.RequirePermission("master:manage")).Post("/inspection-templates", opsHandler.CreateInspectionTemplate)
			protected.With(appmw.RequirePermission("master:manage")).Patch("/inspection-templates/{id}", opsHandler.UpdateInspectionTemplate)

			protected.With(appmw.RequireAnyPermission("maintenance:view", "fleet:view")).Get("/work-orders", opsHandler.ListWorkOrders)
			protected.With(appmw.RequirePermission("maintenance:manage")).Post("/work-orders", opsHandler.CreateWorkOrder)
			protected.With(appmw.RequireAnyPermission("maintenance:view", "fleet:view")).Get("/work-orders/{id}", opsHandler.GetWorkOrderDetail)
			protected.With(appmw.RequirePermission("maintenance:manage")).Patch("/work-orders/{id}/status", opsHandler.UpdateWorkOrderStatus)
			protected.With(appmw.RequireAnyPermission("maintenance:view", "fleet:view")).Get("/work-orders/{id}/items", opsHandler.ListWorkOrderItems)
			protected.With(appmw.RequirePermission("maintenance:manage")).Post("/work-orders/{id}/items", opsHandler.CreateWorkOrderItem)
			protected.With(appmw.RequirePermission("maintenance:manage")).Patch("/work-orders/{id}/items/{item_id}", opsHandler.UpdateWorkOrderItem)
			protected.With(appmw.RequirePermission("maintenance:manage")).Delete("/work-orders/{id}/items/{item_id}", opsHandler.DeleteWorkOrderItem)

			protected.With(appmw.RequireAnyPermission("incident:view", "incident:report", "incident:manage", "fleet:view")).Get("/incidents", opsHandler.ListIncidents)
			protected.With(appmw.Idempotency, appmw.RequirePermission("incident:report")).Post("/incidents", opsHandler.CreateIncident)
			protected.With(appmw.RequireAnyPermission("incident:view", "incident:manage")).Get("/traffic-fines", opsHandler.ListTrafficFines)
			protected.With(appmw.RequirePermission("incident:manage")).Post("/traffic-fines", opsHandler.CreateTrafficFine)

			// 10. geo: Geofences, Telemetry, Tracking Config & Alerts
			protected.Get("/geo/tracking-config", geoHandler.GetTrackingConfig)
			protected.With(appmw.RequireAnyPermission("map:view", "fleet:view")).Get("/geofences", geoHandler.ListGeofences)
			protected.With(appmw.RequirePermission("master:manage")).Post("/geofences", geoHandler.CreateGeofence)
			protected.With(appmw.Idempotency).Post("/telemetry/ingest", geoHandler.IngestTelemetry)
			protected.With(appmw.RequireAnyPermission("map:view", "fleet:view")).Get("/geofence-alerts", geoHandler.ListAlerts)
			protected.With(appmw.RequireAnyPermission("map:view", "fleet:manage", "booking:override", "master:manage")).Post("/geofence-alerts/{id}/acknowledge", geoHandler.AcknowledgeAlert)

			// 10b. fleetio: Tires, Warranties, Lifecycle, Parts, PO (ERP PR_CREATE), True TCO & Fuel Anomalies
			protected.With(appmw.RequirePermission("fleet:view")).Get("/tires", fleetioHandler.ListTires)
			protected.With(appmw.RequirePermission("fleet:manage")).Post("/tires", fleetioHandler.CreateTire)
			protected.With(appmw.RequirePermission("fleet:manage")).Patch("/tires/{id}", fleetioHandler.UpdateTire)
			protected.With(appmw.RequirePermission("fleet:view")).Get("/tires/{id}/logs", fleetioHandler.ListTireLogs)
			protected.With(appmw.RequireAnyPermission("fleet:manage", "maintenance:manage")).Post("/tires/{id}/logs", fleetioHandler.CreateTireLog)

			protected.With(appmw.RequirePermission("fleet:view")).Get("/warranties", fleetioHandler.ListWarranties)
			protected.With(appmw.RequireAnyPermission("fleet:manage", "maintenance:manage")).Post("/warranties", fleetioHandler.CreateWarranty)
			protected.With(appmw.RequireAnyPermission("fleet:manage", "maintenance:manage")).Patch("/warranties/{id}", fleetioHandler.UpdateWarranty)

			protected.With(appmw.RequirePermission("fleet:view")).Get("/lifecycle-policies", fleetioHandler.ListLifecyclePolicies)
			protected.With(appmw.RequireAnyPermission("fleet:manage", "master:manage")).Post("/lifecycle-policies", fleetioHandler.UpsertLifecyclePolicy)
			protected.With(appmw.RequirePermission("fleet:view")).Get("/lifecycle-policies/evaluation", fleetioHandler.EvaluateLifecycle)

			protected.With(appmw.RequirePermission("maintenance:view")).Get("/parts", fleetioHandler.ListParts)
			protected.With(appmw.RequirePermission("maintenance:manage")).Post("/parts", fleetioHandler.CreatePart)
			protected.With(appmw.RequirePermission("maintenance:manage")).Patch("/parts/{id}/adjust-stock", fleetioHandler.AdjustPartStock)

			protected.With(appmw.RequirePermission("maintenance:view")).Get("/purchase-orders", fleetioHandler.ListPurchaseOrders)
			protected.With(appmw.RequirePermission("maintenance:manage")).Post("/purchase-orders", fleetioHandler.CreatePurchaseOrder)
			protected.With(appmw.RequireAnyPermission("maintenance:manage", "erp_sync:manage")).Post("/purchase-orders/{id}/enqueue-erp-pr", fleetioHandler.EnqueuePOToERP)

			protected.With(appmw.RequireAnyPermission("expense:view", "report:view", "fleet:view")).Get("/analytics/tco", fleetioHandler.GetFleetTCO)
			protected.With(appmw.RequireAnyPermission("fuel:view", "report:view", "fleet:view")).Get("/analytics/fuel-anomalies", fleetioHandler.GetFuelAnomalies)
			protected.With(appmw.RequireAnyPermission("booking:view", "report:view", "board:view")).Get("/analytics/carpool-matches", fleetioHandler.GetCarpoolMatches)
			protected.With(appmw.RequireAnyPermission("driver:view", "report:view", "audit:view")).Get("/analytics/driver-scores", fleetioHandler.GetDriverSafetyScores)

			// 10c. Fase C Intelligence: Workflow Automations & Smart Uploads (OCR)
			protected.With(appmw.RequireAnyPermission("integration:view", "master:view")).Get("/workflows", fleetioHandler.ListWorkflowRules)
			protected.With(appmw.RequireAnyPermission("integration:manage", "master:manage")).Post("/workflows", fleetioHandler.CreateWorkflowRule)
			protected.With(appmw.RequireAnyPermission("integration:manage", "master:manage")).Patch("/workflows/{id}", fleetioHandler.UpdateWorkflowRule)
			protected.With(appmw.RequireAnyPermission("integration:manage", "master:manage")).Delete("/workflows/{id}", fleetioHandler.DeleteWorkflowRule)
			protected.With(appmw.RequireAnyPermission("integration:view", "master:view")).Post("/workflows/{id}/test", fleetioHandler.TestWorkflowRule)

			protected.With(appmw.RequireAnyPermission("expense:view", "fuel:view", "maintenance:view", "fleet:view")).Get("/smart-uploads", fleetioHandler.ListSmartUploads)
			protected.With(appmw.RequireAnyPermission("expense:manage", "fuel:manage", "maintenance:manage", "fleet:manage")).Post("/smart-uploads", fleetioHandler.CreateSmartUpload)
			protected.With(appmw.RequireAnyPermission("expense:manage", "fuel:manage", "maintenance:manage", "fleet:manage")).Post("/smart-uploads/{id}/verify", fleetioHandler.VerifySmartUpload)

			// 11. aud: Read-only audit logs & CSV export
			protected.With(appmw.RequirePermission("audit:view")).Get("/audit-logs", audHandler.ListAuditLogs)
			protected.With(appmw.RequirePermission("audit:export")).Get("/audit-logs/export", audHandler.ExportAuditLogs)

			// 12. asset (EAM: Operational Asset Register, QR Stock Opname & ERP Outbox)
			protected.With(appmw.RequirePermission("asset:view")).Get("/assets", assetHandler.ListAssets)
			protected.With(appmw.RequirePermission("asset:manage")).Post("/assets", assetHandler.CreateAsset)
			protected.With(appmw.RequirePermission("erp_sync:manage")).Post("/assets/sync-erp", assetHandler.SyncFromERP)
			protected.With(appmw.RequireAnyPermission("asset:view", "opname:execute")).Get("/assets/by-qr/{qr}", assetHandler.GetAssetByQR)

			protected.With(appmw.RequirePermission("opname:view")).Get("/assets/opname/sessions", assetHandler.ListOpnameSessions)
			protected.With(appmw.RequireAnyPermission("asset:manage", "opname:execute")).Post("/assets/opname/sessions", assetHandler.CreateOpnameSession)
			protected.With(appmw.RequirePermission("opname:view")).Get("/assets/opname/sessions/{id}", assetHandler.GetOpnameSessionDetail)
			protected.With(appmw.RequireAnyPermission("asset:manage", "opname:execute")).Patch("/assets/opname/sessions/{id}/status", assetHandler.UpdateOpnameSessionStatus)
			protected.With(appmw.RequirePermission("opname:execute")).Post("/assets/opname/sessions/{id}/scans", assetHandler.RecordOpnameScan)

			protected.With(appmw.RequirePermission("asset:view")).Get("/assets/{id}", assetHandler.GetAsset)
			protected.With(appmw.RequirePermission("asset:manage")).Patch("/assets/{id}", assetHandler.UpdateAsset)
			protected.With(appmw.Idempotency, appmw.RequirePermission("asset:manage")).Post("/assets/{id}/erp-action", assetHandler.QueueERPAction)

			protected.With(appmw.RequirePermission("erp_sync:view")).Get("/erp/outbox", assetHandler.ListERPOutbox)
			protected.With(appmw.Idempotency, appmw.RequirePermission("erp_sync:manage")).Post("/erp/outbox", assetHandler.EnqueueERPOutbox)
			protected.With(appmw.RequirePermission("erp_sync:manage")).Post("/erp/outbox/process", assetHandler.ProcessERPOutboxNow)
			protected.With(appmw.RequirePermission("erp_sync:manage")).Post("/erp/outbox/{id}/replay", assetHandler.ReplayERPOutbox)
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
		log.Printf("Pool Station EAM API v2.8.0 listening on %s (env=%s)", addr, cfg.AppEnv)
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
	log.Println("Pool Station EAM API stopped")
}
