---
trigger: model_decision
description: "Aturan arsitektur backend Golang (apps/api), pgxpool, RLS multi-tenant, validasi anti-bentrok 3 arah pada bkg_bookings, integrasi HRIS, dan audit log append-only."
---

# Aturan Backend Golang (`apps/api`)

## Stack & Library Wajib
- **HTTP Router:** `github.com/go-chi/chi/v5`
- **Database Driver:** `github.com/jackc/pgx/v5` (`pgxpool`)
- **Env Loader:** `github.com/joho/godotenv`
- **UUID:** `github.com/google/uuid`

## Standar Respons JSON
- **Sukses:** `{"success": true, "message": "...", "data": ..., "meta": ...}`
- **Error:** `{"success": false, "error": {"code": "...", "message": "..."}}`

## Transaksi & Tenant RLS
- Selalu gunakan helper `WithTenantTx(ctx, pool, tenantID, fn)` yang membuka transaksi (`Begin`), mengeksekusi `SELECT set_config('app.current_tenant_id', $1, true)`, menjalankan query bisnis, lalu `Commit`/`Rollback`.
- Header wajib (selain `/api/v1/health`): `X-Tenant-ID` (UUID valid), `X-User-ID`, `X-User-Role`, dan `X-Platform` (`WEB | MOBILE | API`).

## Validasi Anti-Bentrok 3 Arah (`POST /api/v1/bookings`)
1. Pastikan `end_time > start_time`.
2. Ambil `default_buffer_minutes` dari `sys_tenant_policies` untuk membentuk `blocked_range = tstzrange(start_time, end_time + buffer)`.
3. Validasi `flt_vehicles`: `is_active = true`, status bukan `MAINTENANCE`/`OUT_OF_SERVICE`, serta cek `allow_personal_trip` dan `allow_external_driver`.
4. **Cek Work Order:** Tolak (`409 BOOKING_CONFLICT_MAINTENANCE`) jika ada `ops_work_orders` dengan status `OPEN`/`IN_PROGRESS`/`WAITING_PARTS` yang `blocked_range && $booking_blocked_range`.
5. **Cek Jadwal Supir HRIS:** Jika `driver_mode = 'INTERNAL_DRIVER'`, pastikan ada `SHIFT` di `emp_driver_schedules` yang mencakup `[start_time, end_time]` dan tidak beririsan dengan `LEAVE`/`SICK`/`PERMIT`/`OFF`. Jika gagal, kembalikan `409 BOOKING_CONFLICT_DRIVER_SCHEDULE`.
6. **Tangkap Exclusion Constraint DB:** Tangkap PostgreSQL error code `23P01` dari `excl_bkg_vehicle_overlap` atau `excl_bkg_driver_overlap` dan terjemahkan menjadi HTTP `409 Conflict`.
7. **External Driver & UU PDP:** Jika `driver_mode = 'EXTERNAL_DRIVER'`, wajibkan nama, hubungan, telepon, nomor SIM, URL KTP/SIM, dan `waiver_accepted = true`. Hitung `pii_expires_at` dari `pii_retention_days`.
8. **Audit Log:** Catat setiap mutasi penting ke `aud_audit_logs` dalam transaksi yang sama.

## Verifikasi Wajib
- Setiap perubahan kode backend harus lulus `go mod tidy` dan `go build ./...`.