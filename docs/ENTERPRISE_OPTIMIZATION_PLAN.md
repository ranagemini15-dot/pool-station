# Rencana Optimasi Enterprise Pool Station (`ENTERPRISE_OPTIMIZATION_PLAN.md`)

**Versi:** v1.0 (Hasil Audit Aktual Codebase vs Benchmark Pasar Enterprise)  
**Cakupan:** `migrations/` (`000001`–`000015`), `apps/api` (Golang), `services/hris-bridge` (Golang), `apps/web` (Next.js 15), dan `apps/mobile` (Flutter)  
**Acuan:** `AGENTS.md`, `docs/PRD_POOL_STATION_FINAL.md` (`v2.6`), `docs/DESIGN.md` (`v2.7`), `docs/SOP_FINAL_v2.7.md`, dan `docs/openapi.yaml` (`v2.6.0`)

---

## 1. Ringkasan Eksekutif & Inventaris Codebase Aktual

Pool Station telah memiliki fondasi arsitektur yang kuat sebagai *Operational Execution Layer* untuk Motor Pool, Fleet Management, dan Operational EAM. Namun, audit langsung pada repositori menemukan beberapa **bug kritis runtime (P0)**, **celah penegakan keamanan RBAC 3.5D**, **worker latar belakang yang belum aktif**, serta **sejumlah tabel adaptasi Fleetio (`000004`) yang belum memiliki layer API/Web**.

### Inventaris 5 Komponen Aktual

| Komponen | Stack Aktual | Status Audit Saat Ini |
| :--- | :--- | :--- |
| **`migrations/`** (`000001`–`000015`) | PostgreSQL 16 + PostGIS 3.7.0 (`pgcrypto`, `btree_gist`) | **41 tabel aditif** pada `000003`–`000015` (`40` ber-RLS eksplisit `ENABLE` + `FORCE` + `CREATE POLICY`; `1` katalog global `sys_permissions`). **Temuan kritis P0:** `000001_init_schema.up.sql` dan `000002_seed_dev.sql` berukuran **0 byte (kosong di VCS)** sehingga *fresh database bootstrap* gagal. |
| **`apps/api/`** | Golang (`chi/v5`, `pgx/v5`, `godotenv`, `google/uuid`) | 14 modul (`sys`, `rbac`, `dynmaster`, `integration`, `emp`, `flt`, `bkg`, `bkgdoc`, `ops`, `geo`, `aud`, `asset`, `sopflow`, dan `comm` yang **belum di-wire** di `main.go`). Hanya **3 worker** aktif di startup, 2 di antaranya memiliki kendala integrasi/SQL. |
| **`services/hris-bridge/`** | Golang (Read-only SQL Bridge ke HRIS) | 5 endpoint terlindungi API key (`GET /employees`, `/drivers`, `/drivers/attendance`, `/approvals/hierarchy`, `/meta/lookups`) + `/health`. Posture read-only DB sangat baik (`default_transaction_read_only=true`). Celah: `BRIDGE_API_KEY` tidak wajib di `staging`, `HRIS_DB_SSLMODE` default `disable`, dan filter `emp_active = 'Y'` menyembunyikan karyawan *resign* dari pull sync. |
| **`apps/web/`** | Next.js 15 (App Router), React 19, TypeScript, Tailwind CSS v3, TanStack Table | **33 file `page.tsx`** (`29` live API operasional + `4` utilitas/parsial). Shell 7 grup sidebar di `AppShell.tsx`, termasuk `/assets` (EAM + Opname + ERP Outbox), `/book` (Portal SOP v2.7), `/master/fleet`, `/settings/rbac`, `VehicleMedicalHistoryDrawer`, dan `SecurityGateSopConsole`. Tidak ada `@radix-ui/*`, library peta (Leaflet/MapLibre), maupun chart library. `src/lib/commApi.ts` kosong (0 byte). |
| **`apps/mobile/`** | Flutter (`material_ui`), Riverpod, GoRouter, Dio, `geolocator`, `pdf`/`printing` | 1 codebase multi-role dengan tab dinamis dari `/auth/me`, dokumen PDF A4/Thermal 80mm, alur Driver 5 tahap SOP v2.7 + Foreground GPS offline queue (300 titik), serta Opname QR. Belum ada scanner kamera QR asli (`mobile_scanner`), persistent offline queue untuk form serah terima, watermark kamera langsung, maupun timer anti-pencil-whipping. |

### Ringkasan Migrasi Database (`000001`–`000015`)

- `000001_init_schema.up.sql` & `000002_seed_dev.sql` — **0 byte (Kosong — P0 Blocker untuk fresh deployment).**
- `000003_integration_dynamic_master.up.sql` — 9 tabel `sys_` (Sessions/Kiosk, RBAC Scopes, Delegations, Dynamic References, Custom Fields, Integration Connectors, Webhooks & Delivery Logs) — **RLS eksplisit**.
- `000004_fleetio_enterprise_modules.up.sql` — 11 tabel aditif Fleetio (`flt_equipment`, `flt_tires`, `flt_tire_logs`, `flt_warranties`, `flt_lifecycle_policies`, `ops_issues`, `ops_parts_inventory`, `ops_work_order_items`, `ops_purchase_orders`, `sys_workflow_rules`, `ops_smart_uploads`) — **RLS eksplisit**.
- `000005_seed_enterprise_refs.sql` — Seed idempotent 6 kategori `sys_reference_items`.
- `000006_rbac_optimization.up.sql` — 4 tabel RBAC 3.5D (`sys_permissions` global tanpa RLS; `sys_roles`, `sys_role_permissions`, `sys_user_accounts` dengan **RLS eksplisit**) + ekstensi `sys_user_scopes`, `sys_user_sessions`, `sys_approval_delegations`.
- `000007_seed_rbac_catalog.sql` — Seed 48 izin kanonik, 6 role sistem, dan backfill akun tenant `SYGMA`.
- `000008_eam_erp_bridge.up.sql` — 4 tabel EAM & ERP Outbox (`ast_assets`, `ast_opname_sessions`, `ast_opname_scans`, `sys_erp_outbox`) — **RLS eksplisit**.
- `000009_backfill_eam_assets.sql` — Backfill kendaraan/equipment ke `ast_assets` (tenant `SYGMA`) + 6 izin EAM/ERP.
- `000010_sop_flow_v27.up.sql` — 5 tabel SOP v2.7 (`sys_sop_policies`, `bkg_sop_workflows`, `aud_user_compliance_logs`, `sys_magic_links`, `flt_vehicle_tracker_config`) — **RLS eksplisit**.
- `000011_communication_gateway.up.sql` — 2 tabel gateway komunikasi (`sys_communication_settings`, `sys_comm_delivery_logs`) — **RLS eksplisit**.
- `000012_driver_assignments.up.sql` — 1 tabel `bkg_driver_assignments` (dengan `EXCLUDE USING gist`) — **RLS eksplisit**.
- `000013_driver_ack_appeals_expenses.up.sql` — 3 tabel Driver App v2.9 (`ops_driver_acknowledgements`, `ops_driver_expense_reports`, `sys_driver_notifications`) — **RLS eksplisit**.
- `000014_sop_grace_time.up.sql` — Tambah kolom `pre_checkout_grace_minutes` pada `sys_sop_policies`.
- `000015_vehicle_pm_schedules_medical.up.sql` — 2 tabel PM & rekam medis armada (`flt_maintenance_programs`, `flt_vehicle_medical_records`) — **RLS eksplisit**.

---

## 2. Benchmarking Pasar Enterprise (5 Kompetitor) vs Kondisi Aktual

### A. Smartrak PoolCar (Motor Pool & Shared Fleet)
- **Motor Pool Board + Mode Kiosk (`Done`):** Timeline Gantt interaktif di `apps/web/src/app/board/page.tsx` dan mode layar penuh `/board?kiosk=true` berbasis Kiosk Device Token *read-only*.
- **No-Show Auto-Release (`Missing`):** Kebijakan `noshow_auto_release_enabled` & `noshow_release_minutes` sudah tersimpan di `sys_tenant_policies` (`apps/api/internal/modules/sys`), tetapi belum ada background worker untuk mengubah `APPROVED` → `AUTO_RELEASED`.
- **Carpool / Ride-Sharing Matching (`Missing`):** Belum ada skema maupun logika pencocokan rute/waktu searah antar peminjam.
- **Internal Charge-Out / Department Billing (`Partial`):** Booking dan pengeluaran baru menyimpan tag `cost_center_code`, belum ada tarif charge-out internal (per jam / per KM) maupun buku besar tagihan antar departemen.
- **Recurring Booking Expansion (`Partial`):** Kolom `recurrence_rule` tersimpan sebagai string mentah; backend belum melakukan ekspansi seri otomatis dengan validasi anti-bentrok di tiap jadwal.

### B. Fleetio (Fleet Maintenance & Asset Operations)
- **Service Program PM Prediktif (`Partial`):** `flt_maintenance_programs` (`apps/api/internal/modules/flt/medical_care.go`) menghitung status `DUE_SOON`/`OVERDUE` secara dinamis saat `GET`, tetapi belum memprediksi tanggal jatuh tempo dari rata-rata KM harian unit, belum membuat alert proaktif, dan belum meng-auto-generate draf Work Order.
- **Issue Triage vs Work Order Detail (`Done`):** Pemisahan `ops_issues` dari `ops_work_orders` + `ops_work_order_items` telah diimplementasikan penuh di `apps/api/internal/modules/ops/issue_service.go`, `/issues`, dan `/maintenance`.
- **Anti-Pencil-Whipping Inspection (`Partial`):** Backend (`ops/service.go`) mencatat `inspection_duration_sec`, `client_submitted_at`, dan `offline_queued` ke `aud_audit_logs`, namun belum ada validasi durasi minimum atau flagging anomali; checklist Mobile masih di-default ke `true` dan belum ada burn-in watermark (timestamp/GPS/plat) pada foto kamera.
- **Tire, Equipment, Warranty, Parts, PO & Lifecycle (`Missing` API/Web):** Seluruh tabel (`flt_tires`, `flt_tire_logs`, `flt_equipment`, `flt_warranties`, `flt_lifecycle_policies`, `ops_parts_inventory`, `ops_purchase_orders`) sudah tersedia di `migrations/000004_fleetio_enterprise_modules.up.sql`, tetapi belum ada endpoint CRUD Go maupun halaman Web `/tires`, `/parts`, `/equipment` (selain sebagian kelas `EQUIPMENT` di `/assets` dan *read-only join* garansi di `ops`).
- **Workflow Automations (`Missing`):** Tabel `sys_workflow_rules` belum memiliki rule engine Go maupun UI `/settings/automations`.
- **Smart Uploads AI OCR (`Missing`):** Tabel `ops_smart_uploads` belum memiliki pipeline OCR/ekstraksi nota maupun UI `/smart-uploads`.

### C. Samsara (Connected Operations & Telematics)
- **Actionable Interactive Fleet Map (`Partial`):** Halaman `/map` (`apps/web/src/app/map/page.tsx`) memanggil API PostGIS nyata, namun belum memiliki kanvas peta interaktif (Leaflet / MapLibre) dengan marker status, rute breadcrumb, dan poligon geofence visual.
- **Geofencing (`Partial`):** `apps/api/internal/modules/geo/service.go` hanya mengecek `EXIT_ZONE` secara sinkron saat `IngestTelemetry`. Tipe alert `AFTER_HOURS` dan `OVERDUE` serta endpoint `acknowledge` alert belum tersedia.
- **GPS Watchdog 10 Menit (`Partial`):** `apps/api/internal/modules/sopflow/watchdog.go` berjalan tiap 60 detik dan menulis `GPS_SIGNAL_LOST_10M` & `KEY_RETURN_OVERDUE` ke DB, tetapi belum mengirim notifikasi WA/Telegram/Email karena modul `comm` belum di-wire.
- **Hardware GPS Tracker & DTC Adapter (`Missing`):** Tabel `flt_vehicle_tracker_config` tersedia, tetapi belum ada adapter ingest protokol tracker eksternal/OBD-II DTC.
- **Driver Compliance & Safety Score (`Partial`):** Tersedia riwayat kepatuhan GPS/kunci 90 hari (`aud_user_compliance_logs`), tetapi belum ada skor keselamatan berkendara berbasis telemetri (*speeding*, *harsh braking*, *idle time*).

### D. Odoo Fleet (Lifecycle & Financial Clarity)
- **Status Siklus Hidup Unit (`Done`):** Status `AVAILABLE`, `BOOKED`, `IN_USE`, `MAINTENANCE`, `OVERDUE`, `OUT_OF_SERVICE`, beserta pemisahan `OWNED` vs `RENTED` berjalan baik.
- **True TCO per KM (`Partial`):** Halaman `/expenses` menampilkan perbandingan penyusutan, sewa, dan WO, tetapi belum memiliki endpoint agregasi backend terpadu (`True TCO/KM`) yang menyatukan penyusutan aset (`ast_assets`/`flt_vehicles`) + biaya sewa + BBM + E-Toll + WO/Parts + biaya ban + tilang dibagi total jarak tempuh odometer aktual periode berjalan.

### E. McEasy / TransTRACK (Kepatuhan & Konteks Operasional Indonesia)
- **STNK / KIR / Asuransi / Kontrak / SIM (`Partial`):** Dashboard menampilkan peringatan H-45, tetapi belum ada cron pengingat proaktif (H-30 / H-7 / H-1) ke WA/Email GA & PIC vendor.
- **BBM / E-Toll & Deteksi Anomali (`Missing`):** Input biaya BBM/E-Toll sudah aktif (`/fuel`, `/expenses`, Driver App), namun belum ada rekonsiliasi mutasi kartu dan deteksi anomali (penurunan drastis km/L, odometer mundur, pengisian BBM saat unit terdeteksi di dalam radius *pool*).
- **Penelusuran Tilang E-TLE (`Done`):** `ops_traffic_fines` mendukung pelacakan otomatis ke booking berdasarkan `violation_at`.
- **Supir Lintas Entitas (`Missing`):** Belum ada pemodelan cakupan multi-entitas (`en_id` HRIS) pada `emp_driver` untuk penugasan lintas anak perusahaan.

---

## 3. Batas Tanggung Jawab ERP (SYSPRO) vs Pool Station

Untuk menjaga integritas akuntansi perusahaan dan mencegah duplikasi proses pengadaan, **Pool Station tidak menggantikan ERP SYSPRO**. Seluruh siklus finansial dan pengadaan formal tetap dikendalikan ERP:

- **ERP SYSPRO (Financial & Procurement System of Record):** `PR -> PO -> Receipt -> AP`, pencatatan jurnal/GL, pembayaran vendor, nilai buku & jadwal penyusutan akuntansi aset tetap (`assbk_mstr`).
- **Pool Station (Operational Execution Layer — Motor Pool, Fleet, & Operational EAM):** Ketersediaan armada & supir, reservasi anti-bentrok, serah-terima QR, inspeksi, `ops_issues` → `ops_work_orders`, stok suku cadang operasional (`ops_parts_inventory`), QR Stock Opname (`ast_opname_*`), dan pengiriman perintah *Business Object* ke ERP melalui **Transactional Outbox (`sys_erp_outbox`)**.

```mermaid
flowchart LR
  subgraph PS["Pool Station (Operational Execution Layer)"]
    MP["Motor Pool & Handover QR"]
    WO["Issues, Work Orders & Parts"]
    EAM["Operational EAM & Opname QR"]
    OB["sys_erp_outbox (Transactional Outbox)"]
    MP --> EAM
    WO --> OB
    EAM --> OB
  end

  subgraph ERP["ERP SYSPRO (System of Record)"]
    PR["PR (Requisition)"]
    PO["PO (Purchase Order)"]
    RCV["Receipt / GRN"]
    AP["AP & Payment"]
    FA["Fixed Asset & GL (assbk_mstr)"]
    PR --> PO --> RCV --> AP
  end

  OB -- "PR_CREATE, ASSET_TRANSFER, ASSET_RETURN, ASSET_RETIRE" --> PR
  OB -- "Asset Lifecycle Events" --> FA
  FA -. "Read-only Snapshot: erp_ass_oid/id, erp_ref_*, book_value" .-> EAM
```

| Domain Data / Proses | Pemilik Utama (Source of Truth) | Arah Sinkronisasi |
| :--- | :--- | :--- |
| Booking, jadwal supir, QR Gate Pass, GPS, inspeksi | **Pool Station** | Internal |
| `ops_issues`, `ops_work_orders`, jadwal PM, kondisi fisik | **Pool Station** | Menghasilkan pemicu `PR_CREATE` bila butuh suku cadang/jasa eksternal |
| `PR -> PO -> Receipt -> AP` & pembayaran bengkel/vendor | **ERP SYSPRO** | Referensi `erp_ref_reqd_oid/pod/rcvd/ap` ditarik *read-only* ke Pool Station |
| Nilai perolehan, nilai buku, penyusutan bulanan, GL | **ERP SYSPRO** | Snapshot *read-only* ke `ast_assets` |
| QR Stock Opname fisik & usulan transfer/retur/retire | **Pool Station** | Mengantre ke `sys_erp_outbox` (`ASSET_TRANSFER`/`RETURN`/`RETIRE`) |

**Temuan Kritis ERP Bridge (`Broken — P0`):**
1. Di `apps/api/internal/modules/asset/repository.go:778-787`, fungsi `GetActiveERPConnector` melakukan query kolom `config_json, secrets_encrypted` pada `sys_integration_connectors`. Kolom tersebut **tidak ada** di migrasi `000003` (nama kolom aktual: `endpoints_json`, `field_mapping_json`, `auth_config_encrypted`, dan `CHECK` `connector_type` hanya mengizinkan `'ERP'`). Akibatnya `OutboxWorker.ProcessTenantOnce` gagal dengan error PostgreSQL *undefined column* setiap kali terdapat baris pending.
2. Pembuatan `PR_CREATE` belum terhubung otomatis dari `ops_work_orders` maupun `ops_purchase_orders` ke `sys_erp_outbox`.
3. `apps/api/internal/modules/asset/worker.go:220-270` menduplikasi logika dekripsi AES-GCM (seharusnya memakai `pkg.DecryptAESGCM`) dan melakukan *silent fallback* ke JSON plaintext bila gagal mendekripsi.

---

## 4. Gap Matrix Detail (Merujuk File Aktual)

| Domain / Benchmark | Fitur | Referensi File Aktual | Status | Prioritas |
| :--- | :--- | :--- | :--- | :--- |
| Smartrak PoolCar | Pool Board & Kiosk Mode | `apps/web/src/app/board/page.tsx`, `apps/api/internal/modules/rbac/handler.go` | `Done` | — |
| Smartrak PoolCar | No-Show Auto-Release Worker | `apps/api/internal/modules/sys` (kolom policy saja, tanpa worker) | `Missing` | **P0** |
| Smartrak PoolCar | Recurring Booking Series Expansion | `apps/api/internal/modules/bkg/service.go` (`recurrence_rule` mentah) | `Partial` | **P1** |
| Smartrak PoolCar | Internal Charge-Out / Dept Billing | `bkg/model.go` (hanya tag `cost_center_code`) | `Partial` | **P1** |
| Smartrak PoolCar | Carpool / Ride-Sharing Matching | Belum ada file | `Missing` | **P2** |
| Fleetio | Issue Triage & Work Order Line Items | `apps/api/internal/modules/ops/issue_service.go`, `apps/web/src/app/issues/page.tsx`, `apps/web/src/app/maintenance/page.tsx` | `Done` | — |
| Fleetio | Predictive PM & Auto-Reminder/WO | `apps/api/internal/modules/flt/medical_care.go` (`GET` saja) | `Partial` | **P1** |
| Fleetio | Anti-Pencil-Whipping (Timer, Watermark, Default Unchecked) | `apps/api/internal/modules/ops/service.go:205,307`, `apps/mobile/lib/features/handover/handover_screen.dart`, `driver_tasks_screen.dart` | `Partial` | **P1** |
| Fleetio | Tires, Warranties, Equipment, Parts, PO, Lifecycle | Tabel di `migrations/000004_fleetio_enterprise_modules.up.sql`; belum ada API Go/Web (kecuali `EQUIPMENT` di `/assets` & join warranty read-only di `ops`) | `Missing` | **P1** |
| Fleetio | Workflow Automation Engine | Tabel `sys_workflow_rules` di `000004`; 0 kode Go/Web | `Missing` | **P2** |
| Fleetio | Smart Uploads AI OCR | Tabel `ops_smart_uploads` di `000004`; 0 kode Go/Web | `Missing` | **P2** |
| Samsara | Interactive Fleet Map (Leaflet/MapLibre) | `apps/web/src/app/map/page.tsx` (kartu koordinat saja, tanpa peta) | `Partial` | **P1** |
| Samsara | Geofence `AFTER_HOURS`, `OVERDUE`, & Acknowledge | `apps/api/internal/modules/geo/service.go` (`EXIT_ZONE` saja) | `Partial` | **P1** |
| Samsara | GPS Watchdog 10m + Notifikasi WA/Telegram | `apps/api/internal/modules/sopflow/watchdog.go`, `internal/modules/comm/` (unwired) | `Broken` | **P0** |
| Samsara | Hardware GPS Tracker & DTC Adapter | Tabel `flt_vehicle_tracker_config` di `000010`; tanpa adapter ingest | `Missing` | **P2** |
| Samsara | Driver Safety / Compliance Score | `aud_user_compliance_logs` (90 hari GPS/kunci saja) | `Partial` | **P2** |
| Odoo Fleet | Lifecycle Status & True TCO per KM | `apps/web/src/app/expenses/page.tsx` (belum ada endpoint agregasi TCO/KM penuh) | `Partial` | **P1** |
| McEasy/TransTRACK | STNK/KIR/Asuransi/Kontrak/SIM Proactive Alerts | `apps/web/src/app/dashboard/page.tsx` (tampilan H-45 saja, tanpa cron) | `Partial` | **P1** |
| McEasy/TransTRACK | BBM km/L & E-Toll Anomaly Detection | `apps/web/src/app/fuel/page.tsx`, `apps/api/internal/modules/ops` | `Missing` | **P1** |
| McEasy/TransTRACK | E-TLE Fine Auto-Tracing | `apps/api/internal/modules/ops/service.go` (`ops_traffic_fines`) | `Done` | — |
| McEasy/TransTRACK | Supir Lintas Entitas (`en_id`) | `emp_driver` (`migrations/` & `apps/api/internal/modules/emp`) | `Missing` | **P2** |
| Core Infra | ERP Outbox Worker (`sys_erp_outbox`) | `apps/api/internal/modules/asset/repository.go:778-787` | `Broken` | **P0** |
| Core Infra | Public Booking Route Registration | `apps/api/cmd/server/main.go:94` (dipanggil di dalam handler `/health`) | `Broken` | **P0** |
| Core Infra | Fresh DB Bootstrap (`000001` & `000002`) | `migrations/000001_init_schema.up.sql`, `000002_seed_dev.sql` (0 byte) | `Broken` | **P0** |
| Core Mobile | Real Camera QR Scanner (`mobile_scanner`) | `apps/mobile/lib/shared/widgets/qr_scanner_sheet.dart` (stub input manual) | `Missing` | **P1** |
| Core Mobile | Persistent Offline Queue (Handover/Forms) | `apps/mobile/lib/features/handover/handover_screen.dart:32,246` (counter in-memory) | `Partial` | **P1** |
| Core UX | Help Center & Manual Pengguna (Docs/Web/Mobile) | Belum ada (diimplementasikan di iterasi ini) | `Done` (pasca eksekusi) | **P0** |

---

## 5. Audit Keamanan, Performa, Reliabilitas & Background Workers

### A. Bug Kritis Runtime (P0)
1. **Route Publik Terpasang di Dalam Handler `/health` (`apps/api/cmd/server/main.go:94`):** `sopHandler.RegisterPublicRoutes(api, "")` dipanggil saat ada request `GET /api/v1/health`, bukan saat inisialisasi router. Ini menyebabkan endpoint `/api/v1/public/booking/*` belum ada hingga `/health` diakses, serta berisiko *data race* pada mutasi `chi.Router`.
2. **Query Kolom Salah pada ERP Outbox Worker (`apps/api/internal/modules/asset/repository.go:778-787`):** `GetActiveERPConnector` wajib disesuaikan ke `endpoints_json`, `field_mapping_json`, `auth_config_encrypted`, dan `connector_type = 'ERP'`.
3. **Modul `comm` Tidak Di-wire (`apps/api/internal/modules/comm/`):** Gateway SMTP/WA/Telegram/CRM Engine merupakan *dead code* (tidak di-import `main.go`), ditambah error kompilasi *pre-existing* `crm_engine.go:35:29: undefined: SettingsRecord` (terdeteksi oleh `go vet ./...`), bug duplikasi pemanggilan `createCRMEngineTicketIfEnabled` di `comm/dispatcher.go:625-626,638-639`, dan file `apps/web/src/lib/commApi.ts` yang kosong (0 byte).
4. **Migrasi Baseline Kosong:** `000001_init_schema.up.sql` & `000002_seed_dev.sql` harus segera diekspor/dipulihkan dari database referensi `pool_station_db` agar lingkungan staging/CI/DR dapat melakukan bootstrap bersih.

### B. Temuan Keamanan & RBAC (P0–P1)
1. **Helper Anti-IDOR 3.5D Tidak Terpakai:** `VehicleScopeClause`, `BookingScopeClause` (`middleware/scope_sql.go`), `HasPoolAccess`, `HasOwnershipAccess`, `HasDepartmentAccess`, dan `CanApproveForAction` (`middleware/rbac.go`) memiliki **0 pemanggil** di seluruh modul. Pengguna dengan scope *Pool A* masih dapat mengakses record *Pool B* dalam tenant yang sama.
2. **Trust Raw Header & Route Tanpa `RequirePermission`:**
   - `sopflow/handler.go:159` masih fallback ke header `X-User-ID`/`X-User-Role`; seluruh 24 route terproteksi `sopflow` dipasang tanpa `appmw.RequirePermission`.
   - `comm/handler.go:75-97` sepenuhnya mempercayai raw header dan endpoint inbound webhook/CRM waiver confirmation tidak memiliki verifikasi signature HMAC.
   - `GET /pool/report/image/*` (`main.go:88,91`) terbuka publik tanpa autentikasi atau *signed URL* berumur pendek.
   - Beberapa route di `main.go` (`GET /employees`, `GET /vehicles`, `GET /bookings`, `GET /work-orders`, `GET /incidents`, `GET /traffic-fines`, `POST /telemetry/ingest`, `PATCH /driver-assignments/{id}/status`) belum memakai `RequirePermission`.
3. **Hardening Autentikasi & Lockout:**
   - `rbac/service.go:29-35` mengizinkan password fallback `poolstation123` atau `employee_id` jika `password_hash` NULL (berbahaya di produksi).
   - Kolom `failed_login_count` dan `locked_until` belum dicek/diperbarui saat `Login`.
   - `config/config.go:53` tidak melakukan *fail-fast* saat `JWT_SECRET` kosong di lingkungan `staging`/`production`.
4. **CORS, Idempotency & Dekripsi:**
   - `middleware/cors.go:6-13` merefleksikan sembarang `Origin` tanpa allowlist produksi.
   - `middleware/idempotency.go` masih memakai map in-memory per proses (hilang saat restart, tidak aman untuk multi-replica, rawan *race condition* tanpa *in-flight lock*).
   - `asset/worker.go` harus menggunakan `pkg.DecryptAESGCM` dan menghapus fallback JSON plaintext.
5. **Hardening `services/hris-bridge`:**
   - `internal/config/config.go:53` hanya mewajibkan `BRIDGE_API_KEY` saat `APP_ENV == "production"` (seharusnya wajib di semua non-`development`).
   - `HRIS_DB_SSLMODE` default `disable` (gunakan `verify-full`/`require` untuk produksi).
   - `internal/hris/repository.go:137-138` memfilter `emp_active = 'Y'` sehingga karyawan *resign* hilang diam-diam dari respons dan tidak memicu *auto-offboarding* pada pull sync.
6. **Frontend Hygiene (`apps/web`):** `/dashboard`, `/board`, `/fleet`, dan `/settings/rbac` belum dibungkus `<RouteGuard>`. Komponen `SopPolicySettingsCard.tsx` dan `ApprovalSopRiskPanel.tsx` sudah tersedia tetapi belum di-mount di `/master/policies` dan `/approvals`.

### C. Status Matriks Background Workers

| Worker / Job | Status Aktual | Masalah / Kebutuhan Optimasi |
| :--- | :--- | :--- |
| Webhook Retry Worker (`integration/dispatcher.go`) | **Berjalan (30s)** | `DispatchEvent` memiliki **0 pemanggil** di seluruh backend — hanya manual test/replay yang masuk antrean. |
| SOP Watchdog (`sopflow/watchdog.go`) | **Berjalan (60s)** | Hanya menulis `aud_user_compliance_logs`; belum mengirim notifikasi WA/Telegram/Email. |
| ERP Outbox Worker (`asset/worker.go`) | **Berjalan (15s) — `Broken`** | Gagal karena bug nama kolom di `GetActiveERPConnector`. |
| HRIS Periodic Cron Sync | **Tidak Ada** | Kolom `sync_cron` tersimpan tetapi tidak pernah dijadwalkan; hanya sync manual dari UI. |
| Auto-Offboarding (Pull & Complete) | **Parsial** | Hanya jalan via push webhook; belum mencabut sesi, suspend `sys_user_accounts`, atau membatalkan booking supir. |
| No-Show Auto-Release | **Tidak Ada** | Flag `noshow_auto_release_enabled` / `noshow_release_minutes` belum dieksekusi. |
| Approval SLA Escalation / Expiry | **Tidak Ada** | Kolom `sla_due_at` terisi di `bkg/service.go:478` namun tidak dipantau. |
| UU PDP PII & Telemetry Auto-Purge | **Tidak Ada** | `pii_expires_at` hanya dicek saat read (`aud/service.go:88`), belum dihapus terjadwal. |
| PM / STNK / KIR / Asuransi / Kontrak / SIM Cron | **Tidak Ada** | Belum ada notifikasi proaktif H-30/H-7/H-1 maupun auto-draft Work Order. |
| Geofence `AFTER_HOURS` / `OVERDUE` Worker | **Tidak Ada** | Hanya `EXIT_ZONE` sinkron yang aktif saat ingest telemetri. |
| Workflow Automation Engine (`sys_workflow_rules`) | **Tidak Ada** | 0 kode Go untuk mengeksekusi aturan `IF -> THEN`. |
| ERP Inbound Pull Sync Cron | **Tidak Ada** | `POST /assets/sync-erp` hanya push manual. |

---

## 6. Roadmap Bertahap & Rencana Migrasi SQL Aditif

### Fase A — Quick Wins & Stabilisasi Kritis (Minggu 1–4)
1. **Perbaikan Bug P0:**
   - Pulihkan dump skema aktual `000001_init_schema.up.sql` & `000002_seed_dev.sql` agar fresh bootstrap berjalan.
   - Pindahkan `sopHandler.RegisterPublicRoutes` dari handler `/health` ke startup `main.go`.
   - Perbaiki `asset/repository.go:778-787` (`GetActiveERPConnector`) dan satukan dekripsi memakai `pkg.DecryptAESGCM`.
   - Wire `internal/modules/comm` di `main.go`, hapus duplikasi `createCRMEngineTicketIfEnabled`, dan lengkapi `apps/web/src/lib/commApi.ts` dengan auth HMAC/JWT yang benar.
2. **Hardening Keamanan & RBAC 3.5D:**
   - Terapkan `VehicleScopeClause`, `BookingScopeClause`, dan `CanApproveForAction` pada modul `flt`, `bkg`, `ops`, `asset`.
   - Tambahkan `RequirePermission` pada seluruh route `sopflow` dan route sensitif di `main.go`; hapus raw header fallback; ubah `/pool/report/image/*` menjadi *signed URL* berautentikasi.
   - Hapus fallback password `poolstation123`, aktifkan lockout `failed_login_count`/`locked_until`, *fail-fast* `JWT_SECRET` & `BRIDGE_API_KEY`, perketat CORS allowlist, dan pasang `<RouteGuard>` pada halaman Web yang tersisa.
3. **Aktivasi Worker Kritis & Event Hooks:**
   - Panggil `integration.DispatchEvent` pada aksi penting (`booking.approved`, `booking.overdue`, `vehicle.checked_out`, `work_order.created`, `geofence.violated`).
   - Aktifkan scheduler internal (`sys_job_runs`): HRIS cron sync (+ deteksi resign & offboarding menyeluruh), No-Show Auto-Release, Approval SLA Escalation, dan UU PDP PII/Telemetry Auto-Purge.
   - Mount komponen Web orphan (`SopPolicySettingsCard`, `ApprovalSopRiskPanel`) dan luncurkan modul **Help Center** (Docs, Web, Mobile).

### Fase B — Core Enterprise Parity (Minggu 5–10)
1. **True TCO per KM & BBM/E-Toll Anomaly Detection:** Endpoint agregasi `True TCO/KM` terpadu (Odoo Fleet), deteksi anomali km/L, odometer mundur, dan pengisian BBM di dalam radius *pool* (McEasy/TransTRACK).
2. **Interactive Fleet Map & Geofencing Lengkap:** Integrasi Leaflet/MapLibre di `/map` dengan marker real-time, *breadcrumb* trip history, poligon geofence interaktif, worker `AFTER_HOURS`/`OVERDUE`, dan endpoint *acknowledge*.
3. **Implementasi API & Web Modul Fleetio (`000004`):** Bangun CRUD + halaman Web untuk `/tires`, `/equipment` (terintegrasi `/assets`), `flt_warranties`, `/parts` (`ops_parts_inventory` + `ops_purchase_orders` yang otomatis mengantre **`PR_CREATE`** ke `sys_erp_outbox`), serta `flt_lifecycle_policies`.
4. **Mobile Field Excellence:** Integrasi `mobile_scanner` di `qr_scanner_sheet.dart`, persistent offline queue (`sqflite`/JSON lokal + retry otomatis) untuk Handover/Check-Out/In, serta anti-pencil-whipping penuh (burn-in watermark waktu+GPS+plat, checklist default *unchecked*, validasi durasi minimum).
5. **Motor Pool & Reminder Lanjutan:** Internal charge-out ledger, ekspansi `recurrence_rule` anti-bentrok, dan cron pengingat proaktif PM/STNK/KIR/Asuransi/Kontrak/SIM (H-30/H-7/H-1 via WA/Email).

### Fase C — Advanced Fleet Intelligence (Minggu 11–18)
1. **Workflow Automation Engine (`sys_workflow_rules`):** Rule engine tanpa kode + halaman Web `/settings/automations`.
2. **Smart Uploads AI OCR (`ops_smart_uploads`):** Pipeline ekstraksi nota bengkel/BBM/STNK + halaman review `/smart-uploads`.
3. **Carpool / Ride-Sharing Matching (Smartrak):** Rekomendasi gabung perjalanan searah & pembagian biaya antar unit kerja.
4. **Hardware GPS Tracker, DTC & Driver Safety Score (Samsara):** Adapter ingest tracker eksternal, segmentasi trip otomatis, serta skor keselamatan & kepatuhan supir.
5. **Executive Analytics (`/reports`), Supir Lintas Entitas & Skalabilitas:** Scheduled PDF/CSV reports, multi-`en_id` driver pool, serta migrasi antrean idempotency/worker ke Redis + live board SSE.

### Daftar Rancangan Migrasi SQL Aditif (`000016`–`000020`)

> **Aturan Non-Negosiasi:** Seluruh migrasi baru bersifat **100% aditif** — dilarang mengubah DDL 23 tabel inti (`000001`) maupun merusak migrasi `000003`–`000015`. Setiap tabel tenant-scoped wajib mendeklarasikan `ENABLE ROW LEVEL SECURITY`, `FORCE ROW LEVEL SECURITY`, dan `CREATE POLICY` **secara eksplisit** (dilarang menggunakan blok dinamis `DO $$` / `EXECUTE format`).

| No | File Migrasi Aditif | Tabel Baru yang Ditambahkan | Tujuan Fase |
| :--- | :--- | :--- | :--- |
| **16** | `000016_scheduler_idempotency_and_offboarding.up.sql` | `sys_idempotency_keys`, `sys_job_runs`, `emp_offboarding_events` | **Fase A:** Idempotency multi-replica persisten, audit eksekusi cron/worker, dan antrean offboarding HRIS menyeluruh (revoke sesi + cancel booking). |
| **17** | `000017_fuel_anomaly_and_tco_snapshots.up.sql` | `ops_fuel_anomalies`, `flt_tco_monthly_snapshots`, `ops_internal_chargeouts` | **Fase B:** Deteksi anomali BBM/odometer, snapshot TCO per KM bulanan (Odoo Fleet), dan internal charge-out departemen (Smartrak). |
| **18** | `000018_carpool_and_recurring_series.up.sql` | `bkg_carpool_offers`, `bkg_carpool_passengers`, `bkg_recurring_series` | **Fase B/C:** Ekspansi jadwal rutin anti-bentrok dan pencocokan carpool/ride-sharing searah. |
| **19** | `000019_driver_safety_and_cross_entity.up.sql` | `emp_driver_entity_scopes`, `ops_driver_safety_scores`, `geo_trip_segments` | **Fase C:** Supir lintas entitas (`en_id`), segmentasi perjalanan GPS, dan skor keselamatan pengemudi (Samsara/McEasy). |
| **20** | `000020_scheduled_reports_and_workflow_runs.up.sql` | `sys_scheduled_reports`, `sys_workflow_executions` | **Fase C:** Penjadwalan pengiriman laporan analitik eksekutif dan riwayat eksekusi rule engine `sys_workflow_rules`. |
