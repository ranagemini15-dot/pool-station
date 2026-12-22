# Pool Station — Project Context & Global Rules (v2.6)

- **Dokumen PRD Utama (`v2.6`):** @docs/PRD_POOL_STATION_FINAL.md
- **Kontrak REST API (OpenAPI 3.0.3 `v2.6.0`):** @docs/openapi.yaml
- **Spesifikasi Desain UI (`v2.6`, Anti-Slop & Kiosk):** @docs/DESIGN.md
- **Skill Audit & Poles UI:** `.agents/skills/pool-station-ui/SKILL.md` (panggil dengan `/pool-station-ui`)
- **Workspace Root:** `D:\Rana Nugraha\Documents\AntiGravity\pool-station`

## Arsitektur Monorepo & Skema Database (43 Tabel)
- `apps/api/` — Backend REST API (**Golang**, `pgx/v5`, `chi/v5`, `godotenv`, `google/uuid`)
- `apps/web/` — Frontend Admin Command Center & Mode Kiosk (**Next.js App Router**, TypeScript, Tailwind CSS, shadcn/ui, TanStack Table)
- `apps/mobile/` — Aplikasi Mobile 1 codebase multi-role (**Flutter**, Riverpod, GoRouter)
- `migrations/` — PostgreSQL 16 + PostGIS 3.7.0 (`pool_station_db`, total **43 tabel**):
  - `000001_init_schema.up.sql` — **23 tabel inti** (`sys_`, `emp_`, `flt_`, `bkg_`, `ops_`, `geo_`, `aud_`) — **DILARANG DIUBAH**
  - `000002_seed_dev.sql` — Seed tenant & data development (`SYGMA` `11111111-1111-1111-1111-111111111111`)
  - `000003_integration_dynamic_master.up.sql` — **9 tabel aditif `sys_` enterprise** (Sessions/Kiosk, RBAC 3D Scopes, Delegations, Dynamic References, Custom Fields, Integration Connectors, Webhooks & Delivery Logs) dengan **RLS eksplisit** & FK eksplisit ke tabel inti
  - `000004_fleetio_enterprise_modules.up.sql` — **11 tabel aditif adaptasi Fleetio** (Equipment, Tires, Tire Logs, Warranties, Lifecycle Policies, Issues, Parts Inventory, Work Order Items, Purchase Orders + ERP Bridge, Workflow Rules, Smart Uploads) dengan **RLS eksplisit** & FK eksplisit ke tabel inti
  - `000005_seed_enterprise_refs.sql` — Seed idempotent **51 item referensi dinamis awal per tenant** (`sys_reference_items`, 6 kategori: `VEHICLE_CATEGORY`, `EXPENSE_TYPE`, `LEGAL_DOC_TYPE`, `OVERRIDE_REASON`, `ISSUE_CATEGORY`, `FUEL_TYPE`)

## Struktur 7 Grup Navigasi Sidebar Web (`apps/web`)
1. **Command Center:** `/dashboard` *(Exception-first)*, `/board` *(Pool Timeline + `/board?kiosk=true`)*, `/map` *(Live Fleet Map & Trip History)*
2. **Motor Pool & Penugasan:** `/bookings`, `/approvals`, `/handover` *(QR Check-Out/In)*, `/drivers/schedule`
3. **Armada & Aset:** `/fleet` *(`OWNED`/`RENTED`, Garansi & Lifecycle)*, `/tires`, `/equipment`, `/vendors`
4. **Perawatan & Insiden:** `/issues` *(Issue Triage)*, `/maintenance` *(Work Orders & PM)*, `/parts` *(Inventory & PO)*, `/incidents` *(Kecelakaan, Asuransi & E-TLE)*
5. **BBM, Biaya & Analitik:** `/fuel`, `/expenses` *(TCO & Cost Center)*, `/smart-uploads` *(AI OCR)*, `/reports`
6. **Master Data:** `/master/pools`, `/master/employees`, `/master/policies`, `/master/inspection-templates`, `/master/references`
7. **Sistem & Integrasi:** `/settings/users`, `/settings/automations`, `/settings/integrations`, `/settings/webhooks`, `/settings/custom-fields`, `/audit`

## Model RBAC 3 Dimensi & Akses Kiosk
- **6 Role:** `SUPER_ADMIN`, `ADMIN_GA`, `APPROVER`, `SECURITY`, `DRIVER`, `USER` (mendukung *Multi-Role*).
- **3 Dimensi Otorisasi:** `Role` + `Permission` + `Data Scope (Record Set)` pada `sys_user_scopes` (`ALL_TENANT`, `POOL`, `DEPARTMENT`, `OWNERSHIP` dengan `pool_id`, `department_code`, `ownership_type`, `permissions_json`).
- **Delegasi Approval (`Plt / Acting`):** `sys_approval_delegations` berbatas waktu (`valid_from` s.d. `valid_until`, tidak boleh delegasi ke diri sendiri).
- **Kiosk Device Token:** `sys_user_sessions` dengan `session_type = 'KIOSK_DEVICE'` (`user_id` nullable, terikat `pool_id`, akses *read-only* terpisah dari akun login admin).

## Aturan Non-Negosiasi
1. **Proteksi 23 Tabel Inti & Gaya RLS Eksplisit:** Dilarang mengubah DDL 23 tabel inti (`000001`). Pada 20 tabel aditif (`000003` & `000004`), wajib mempertahankan pernyataan `ENABLE ROW LEVEL SECURITY`, `FORCE ROW LEVEL SECURITY`, dan `CREATE POLICY` **secara eksplisit** (dilarang menggantinya menjadi blok dinamis `DO $$` / `EXECUTE format`).
2. **Multi-Tenant Isolation (RLS):** Setiap transaksi database wajib menjalankan `SELECT set_config('app.current_tenant_id', $1, true)` di awal transaksi.
3. **Audit System Immutable & Kerahasiaan Kredensial:** Setiap aksi kritis (*override*, *swap* unit, *approve/reject*, perubahan konektor/webhook dengan rahasia `[REDACTED]`, edit manual KM/saldo, revoke sesi/kiosk, akses PII KTP/SIM `PII_VIEWED`) wajib dicatat via `INSERT` *append-only* ke `aud_audit_logs`. Dilarang melakukan `UPDATE` atau `DELETE` pada tabel audit.
4. **Reusable Components & UI (`apps/web` & `apps/mobile`):** Dilarang menulis *hardcoded hex color* di halaman fitur. Patuhi token warna semantik, tipografi (`Plus Jakarta Sans` / `Inter` + `tabular-nums`), komponen `DynamicFieldRenderer`, dan layout di @docs/DESIGN.md.
5. **Bahasa & Komunikasi:** Gunakan Bahasa Indonesia untuk teks UI, pesan error ke pengguna, dan dokumentasi; gunakan Bahasa Inggris standar untuk nama variabel, fungsi, struct, dan endpoint API.
