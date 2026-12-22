---
trigger: model_decision
description: "Aturan arsitektur Mobile App Flutter (apps/mobile) 1 codebase multi-role dengan Riverpod, GoRouter, offline queue, QR Check-Out/In, checklist dinamis, dan GPS tracking."
---

# Aturan Mobile App Flutter (`apps/mobile`)

## Arsitektur & State Management
- 1 *codebase* untuk Android & iOS multi-role (`USER`, `APPROVER`, `DRIVER`, `SECURITY`, `ADMIN_GA`).
- Gunakan **Riverpod** untuk state management dan **GoRouter** untuk navigasi.
- Simpan *design tokens* di `lib/core/theme/app_tokens.dart` dan widget *reusable* di `lib/shared/widgets/`:
  - `AppStatusChip`, `AppCard`, `KpiTile`, `AppBottomSheet`, `AppConfirmDialog`, `AppPhotoPicker`, `InspectionPhotoGrid`, `VehicleSelectTile`, `BookingTimelineStep`, `ChecklistItemTile`, `QrScannerSheet`.

## Aturan Lapangan & Privasi
- **Offline Queue:** Form serah terima (*Check-Out/In*), checklist dinamis, dan unggah foto 4 sisi wajib mendukung penyimpanan lokal sementara jika sinyal lemah (misal di *basement* parkiran).
- **GPS Tracking:** Pengiriman koordinat *background/foreground* ke `/api/v1/telemetry/ingest` **hanya aktif sejak `CHECKED_OUT` hingga `CHECKED_IN`** demi privasi dan hemat baterai.
- **QR & Checklist Dinamis:** Render item checklist secara dinamis dari `/api/v1/inspection-templates?vehicle_category=...` (misalnya kabel *charger* khusus `EV`).