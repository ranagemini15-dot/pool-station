---
trigger: model_decision
description: "Aturan skema database PostgreSQL 16 + PostGIS 3.7.0 (pool_station_db), daftar 23 tabel, prefix kelompok, exclusion constraint, dan seed development."
---

# Aturan Database PostgreSQL 16 + PostGIS 3.7.0

- **Nama Database Lokal:** `pool_station_db`
- **Ekstensi Aktif:** `pgcrypto`, `postgis` (3.7.0), `btree_gist` (1.7).
- **Total 23 Tabel (7 Kelompok Prefix):**
  - `sys_` (3): `sys_tenants`, `sys_tenant_policies`, `sys_pools`
  - `emp_` (3): `emp_user`, `emp_driver`, `emp_driver_schedules`
  - `flt_` (4): `flt_rental_vendors`, `flt_vehicles`, `flt_vehicle_documents`, `flt_fleet_cards`
  - `bkg_` (3): `bkg_bookings`, `bkg_booking_approvals`, `bkg_booking_vehicle_history`
  - `ops_` (6): `ops_inspection_templates`, `ops_vehicle_handovers`, `ops_trip_expenses`, `ops_work_orders`, `ops_incident_reports`, `ops_traffic_fines`
  - `geo_` (3): `geo_geofences`, `geo_telemetry_locations`, `geo_geofence_alerts`
  - `aud_` (1): `aud_audit_logs` (*immutable / append-only* dengan trigger `trg_aud_audit_logs_immutable`).

## Data Seed Development (`pool_station_db`)
- Tenant ID: `11111111-1111-1111-1111-111111111111` (`SYGMA`)
- Pool HQ Bandung: `22222222-2222-2222-2222-222222222201`
- User Admin: `33333333-3333-3333-3333-333333333301` (`SUPER_ADMIN`)
- User Staff (tanpa SIM): `33333333-3333-3333-3333-333333333305` (`USER`)
- Kendaraan Owned (`D 1001 SYG`): `66666666-6666-6666-6666-666666666601`
- Kendaraan Rented (`D 1002 RNT`): `66666666-6666-6666-6666-666666666602`