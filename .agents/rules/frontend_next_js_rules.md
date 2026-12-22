---
trigger: model_decision
description: "Aturan arsitektur Frontend Next.js (apps/web), Tailwind CSS, shadcn/ui, TanStack Table, Design Tokens, Semantic Status Colors, Pool Station Board, dan tab Audit Log."
---

# Aturan Frontend Next.js (`apps/web`)

## Arsitektur & Komponen Wajib Pakai Ulang
- Gunakan **Next.js (App Router) + TypeScript + Tailwind CSS + shadcn/ui + TanStack Table**.
- Simpan seluruh warna semantik, *spacing* (skala 4px), radius, dan tipografi (`Inter` / `Plus Jakarta Sans`) di `src/theme/tokens.ts`.
- **Dilarang menulis *hardcoded hex color* di halaman fitur.**
- Gunakan komponen standar di `src/components/ui` dan `src/components/domain`:
  - `StatusBadge`, `MetricStatCard`, `DataTable`, `DrawerModal`, `ConfirmDialog`
  - `VehicleSummaryCard`, `DriverAvailabilityPill`, `TimelineSlotBlock`, `QrPreviewModal`, `MapStatusPin`, `SwapVehicleModal`, `IncidentTimeline`, `AuditDiffViewer`.

## Semantic Status Colors (Wajib Konsisten)
- `AVAILABLE`: Emerald (`#10B981`)
- `DUE_SOON`: Amber (`#F59E0B`)
- `BOOKED` / `IN_USE`: Blue (`#3B82F6`)
- `MAINTENANCE`: Orange (`#F97316`)
- `OVERDUE` / `ALERT`: Rose (`#EF4444`)
- `OUT_OF_SERVICE`: Slate (`#64748B`)

## Halaman Inti
- `/dashboard` — ringkasan KPI armada, jadwal hari ini, peringatan servis/STNK/kontrak.
- `/board` — *Pool Station Board* (Timeline/Gantt chart) & **Mode Kiosk** layar penuh.
- `/fleet` — master aset `OWNED` vs `RENTED`, vendor rental, *replacement unit*, dokumen legal, & kartu e-toll/BBM.
- `/maintenance` — *Work Order*, laporan insiden, & tilang E-TLE.
- `/audit` — tab khusus **Security & Audit Log** (*read-only*), filter modul/aksi/pelaku/override, dan `AuditDiffViewer` (`before_data` vs `after_data`).