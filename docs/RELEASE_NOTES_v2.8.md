# Catatan Rilis & Dokumentasi Teknis — Pool Station v2.8

**Versi:** `v2.8` (Commit `20ee63e`, Branch `feat/on-behalf-dispatch`)  
**Produksi Web & API:** `https://pool.rananugraha.online` (`API: /api/v1`)  
**Object Storage Produksi:** MinIO (`https://s3.rananugraha.site`, bucket `pool-station-media`)  
**Database:** PostgreSQL 16 + PostGIS 3.7.0 (`shared_pg`, total migrasi s.d. `000020`)

Dokumen ini merangkum seluruh perubahan arsitektur, database aditif, endpoint API, Web Command Center, dan Aplikasi Mobile Flutter yang telah **diimplementasikan dan live di produksi**.

---

## 1. Ringkasan Eksekutif

Rilis **v2.8** menuntaskan transformasi Pool Station dari pencatatan serah terima dasar menjadi **Operational Execution Layer standar aviasi (*Pre-Flight / Post-Flight & MEL*)** yang tahan area *blank spot* sinyal maupun HP kehabisan baterai:

1. **Object Storage Dinamis (Hot-Swap tanpa Restart)** & **HMAC Signed Media URL** terikat kode perjalanan.
2. **SQLite Offline Queue v2 + Auto-Draft Form** (tahan *blank spot* basement & HP mati 0%).
3. **Alur Pre/Post-Flight 7 Langkah** dengan **5 Foto Kamera Terpandu (Anti-Galeri) + Burn-in Watermark**, **Peta Kerusakan Bodi 2D** selaras Web–Mobile, dan **MEL Closed-Loop (`GO` / `GO_WITH_DEFECT` / `NO_GO`)**.
4. **Battery Resilience, Fallback Close, Odometer/Fuel Anomaly Guard, dan Driver Fatigue Guard**.
5. **Web Command Center `/reports`, `/drivers/schedule`, & `/approvals`** dengan filter *Exception-First* (**Perlu Tinjauan GA**), lencana anomali, banner **Garansi Aktif**, dan banner **Booking Terdampak 48 Jam** dengan tombol cepat **Swap Unit** & **Buat Work Order**.

---

## 2. Skema Migrasi Aditif (23 Tabel Inti `000001` Tidak Diubah)

Seluruh perubahan skema bersifat **aditif** dengan **`ENABLE ROW LEVEL SECURITY`**, **`FORCE ROW LEVEL SECURITY`**, dan **`CREATE POLICY` eksplisit** (tanpa blok dinamis `DO $$`):

| Migrasi | Status Produksi | Ringkasan Perubahan |
| :--- | :---: | :--- |
| `000018` | Live | Kolom Gate Pass QR (`GP-BKG-...` / `GP-DRV-...`) & timestamp Check-Out Pos Security. |
| `000019` | Live | Kolom *Trip Dossier* Pre/Post-Flight pada `bkg_driver_assignments` + *backfill* riwayat dari `aud_audit_logs`. |
| `000020_trip_mel_battery_fatigue_and_damage_map.{up,down}.sql` | Live (`20ee63e`) | 16 kolom aditif pada `bkg_driver_assignments` & `bkg_sop_workflows`, 3 kolom verifikasi pasca-WO pada `ops_issues`, dan 3 indeks pendukung. |

### Detail Kolom `000020`
- **MEL & Anti-Pencil-Whipping (`bkg_driver_assignments` & `bkg_sop_workflows`):**
  - `preflight_duration_sec INT` — Durasi aktual pengisian Pre-Flight (ditandai *pencil-whipping suspected* bila `< 20` detik).
  - `preflight_declaration BOOLEAN NOT NULL DEFAULT FALSE` & `preflight_declared_at TIMESTAMPTZ` — Pernyataan kelayakan jalan supir.
  - `acknowledged_open_issue_ids JSONB NOT NULL DEFAULT '[]'::jsonb` — ID `ops_issues` terbuka yang sudah diakui supir sebelum berangkat.
  - `driver_clearance_status VARCHAR(20)` — Status MEL (`GO`, `GO_WITH_DEFECT`, `NO_GO`).
  - `preflight_damage_pins JSONB` & `postflight_damage_pins JSONB` — Koordinat (`x, y` ternormalisasi `0..1`), sisi (`TOP`/`FRONT`/`BACK`/`LEFT`/`RIGHT`), dan catatan kerusakan bodi 2D.
- **Battery Resilience & Dekomposisi Waktu:**
  - `last_device_battery_pct SMALLINT`, `last_device_is_charging BOOLEAN`, `battery_loss_detected BOOLEAN NOT NULL DEFAULT FALSE`.
  - `moving_duration_sec INT NOT NULL DEFAULT 0`, `standby_duration_sec INT NOT NULL DEFAULT 0`, `telemetry_coverage_pct NUMERIC(5,2)`.
- **Fallback Close (HP Mati Total):**
  - `closed_by_fallback_user_id UUID`, `fallback_close_reason TEXT`.
- **Verifikasi Pasca-WO (`ops_issues`):**
  - `driver_verified_at TIMESTAMPTZ`, `driver_verified_by UUID`, `driver_verification_note TEXT`.

---

## 3. Object Storage Dinamis & Keamanan Media

- Pengaturan di **`/settings/integrations` → tab `Object Storage`** (*hot-swap* tanpa restart server): mendukung **MinIO (Self-Hosted)**, **RustFS (Self-Hosted)**, **Google Cloud Storage**, **Amazon AWS S3**, **Cloudflare R2**, dan **Penyimpanan Lokal Server**.
- Kredensial dienkripsi **AES-256-GCM** dan selalu disamarkan (`[REDACTED]`) pada respons API maupun Audit Log.
- Folder penyimpanan media terikat langsung pada **kode perjalanan / booking** (mis. foto Pre/Post-Flight 5 sudut dan foto bon BBM/E-Toll).
- Seluruh akses media melalui **HMAC Signed URL** (`/pool/report/image/...?exp=&sig=`).
- Backend menolak tegas payload inspeksi/dossier yang mengirim path lokal HP (`file://`, `content://`, `/data/user/`, `/storage/emulated/`) dengan HTTP `422 LOCAL_MEDIA_PATH_FORBIDDEN`.

---

## 4. Ketahanan Offline Mobile (SQLite v2 & Idempotensi)

Database lokal **`pool_station_offline.db` v2** di `apps/mobile` (`lib/core/storage/offline_db.dart`) — *token JWT / refresh tetap hanya disimpan di `flutter_secure_storage`*:

1. `offline_sync_queue` — Antrean transaksi (`PRE_CHECKOUT`, `CHECK_OUT`, `CHECK_IN`, `POST_CHECKIN`, `INCIDENT_REPORT`, `ISSUE_REPORT`) dengan `client_tx_id` (UUID v4), `retry_count`, dan `next_retry_at`.
2. `offline_media_queue` — Path file lokal di direktori dokumen aplikasi (bukan BLOB SQLite).
3. `offline_gps_buffer` — Buffer koordinat offline + kolom baru `battery_level`, `is_charging`, dan `is_mock_location` (batch backfill ke `/api/v1/telemetry/ingest`).
4. `cached_inspection_templates` — Cache checklist dinamis agar form tetap terbuka saat HP offline di basement.
5. `offline_form_drafts` *(baru v2)* — *Auto-save* isian wizard Pre/Post-Flight (checklist, odometer, BBM, catatan, status MEL, damage pins, serta referensi file foto lokal di folder `offline_drafts/`) agar data tidak hilang jika HP mendadak mati kehabisan baterai.

**Mekanisme Sync 2-Tahap (`OfflineSyncNotifier`):**
- *Single-flight lock* → unggah file media satu per satu → sisipkan `remote_url` ke payload → kirim request utama dengan header **`Idempotency-Key: <client_tx_id>`**.
- *Exponential backoff* untuk error jaringan/5xx/429 (maks. 8 percobaan); HTTP `409 Conflict` dipindah ke status `CONFLICT` untuk ditinjau manual oleh pengguna; file foto lokal sementara dihapus **hanya setelah transaksi terkonfirmasi `SYNCED`**.

---

## 5. Alur Pre/Post-Flight, MEL Closed-Loop & Kamera Terpandu

### Pre-Flight (Pool & Penugasan Direksi)
1. **Konteks Pra-Terbang (`GET /api/v1/sop/preflight-context`):** Menampilkan **Banner Open Defects** (`ops_issues` aktif yang wajib dicentang *Acknowledge*), **Verifikasi Perbaikan Work Order** (`POST /api/v1/issues/{id}/driver-verify`), serta pin kerusakan lama (abu-abu).
2. **Checklist 2 Tahap:** Dokumen (STNK, SIM, Kunci/E-Toll, Surat Jalan) & Kesiapan Kendaraan (Ban, Rem, Lampu, Wiper, Kit Darurat).
3. **5 Foto Kamera Terpandu (Anti-Galeri) + Burn-in Watermark:** Hanya menerima **`ImageSource.camera`**. Bingkai panduan *CustomPainter* untuk 5 sudut (`FRONT`+Plat, `LEFT`, `BACK`+Plat, `RIGHT`, `ODOMETER_FUEL`). Watermark permanen (*canvas `dart:ui`*) berisi: **Pool Station · Plat Nomor · Sudut Foto · Waktu WIB · Koordinat GPS** (atau `Offline / Basement`).
4. **Peta Kerusakan Bodi 2D (`CarDamagePinPad`):** Koordinat ternormalisasi (`0..1`) identik dengan Web `CarDamageMapSvg`. Pin lama tampil abu-abu (*read-only*); tap area kosong menambah pin merah baru + catatan singkat.
5. **Pernyataan Kelayakan Jalan & Timer Anti-Pencil-Whipping:** Supir wajib mencentang pernyataan kelayakan jalan; `preflight_duration_sec < 20` detik otomatis diberi penanda `pencil_whipping_suspected`.
6. **QR Gate Pass (`GP-BKG-...` / `GP-DRV-...`):** Terbit otomatis setelah Pre-Flight selesai dan dapat dibuka kembali dari kartu tugas berjalan untuk di-scan Pos Security.

### Post-Flight & Otomasi MEL
- 5 Foto Akhir Berwatermark + Peta Kerusakan Bodi 2D + pilihan eksplisit **`GO` / `GO_WITH_DEFECT` / `NO_GO`** dan 6 *quick chips* teknis (*Rem Perlu Dicek*, *Oli Terasa Kasar*, *Ban/Tekanan*, *AC/Kabin*, *Lampu/Wiper*, *Bunyi Kaki-Kaki* — memilih chip otomatis mengisi catatan & menaikkan `GO` → `GO_WITH_DEFECT`).
- **`GO`:** Penutupan normal, unit siap kembali `AVAILABLE`.
- **`GO_WITH_DEFECT`:** Unit tetap `AVAILABLE`, otomatis membuat tiket `ops_issues` (`MEDIUM`/`LOW`).
- **`NO_GO`:** Otomatis membuat tiket `ops_issues` (`CRITICAL`), **mengunci unit ke `MAINTENANCE`**, mencatat `aud_audit_logs`, dan mengembalikan **`impacted_bookings`** (48 jam ke depan) serta **`active_warranties`** (`flt_warranties`).

---

## 6. Telemetri Baterai, Fallback Close, Anomaly & Fatigue Guard

- **Telemetri Baterai & Mock Location:** `driver_gps_tracker_service.dart` (memakai `battery_plus`) dan `offline_sync_service.dart` mengirim `battery_level`, `is_charging`, `speed_kmh`, dan `is_mock_location` ke `/api/v1/sop/telemetry/heartbeat` & `/api/v1/telemetry/ingest`. Backend menghitung inkremental `moving_duration_sec` (`speed_kmh > 5`), `standby_duration_sec`, `telemetry_coverage_pct`, menandai `battery_loss_detected` jika sinyal putus saat baterai `<= 10%`, dan menulis audit `MOCK_LOCATION_DETECTED`.
- **Fallback Close (HP Mati Total):** Endpoint `POST /api/v1/reports/trips/{kind}/{id}/fallback-close` khusus `ADMIN_GA`, `SUPER_ADMIN`, dan `SECURITY` (wajib `fallback_close_reason`, tercatat di `aud_audit_logs`).
- **Odometer & Fuel Anomaly Guard:** Menghitung `delta_km`, `km_per_liter`, `cost_per_km`, dan mendeteksi `ODOMETER_ROLLBACK`, `UNREALISTIC_CONSUMPTION`, serta `RECEIPT_OUTSIDE_TRIP_WINDOW`.
- **Driver Fatigue Guard:** Akumulasi jam tugas 24 jam terakhir & jeda istirahat sejak trip terakhir; bendera **`fatigue_warning`** aktif bila kerja `> 10` jam atau istirahat `< 8` jam (`GET /api/v1/drivers/fatigue-summary`).

---

## 7. Ringkasan Endpoint API Baru / Diperluas (`docs/openapi.yaml`)

| Method & Endpoint | Fungsi |
| :--- | :--- |
| `GET /api/v1/sop/preflight-context` | Mengambil `open_defects`, `existing_damage_pins`, `pending_repair_verifications`, & `active_warranties`. |
| `POST /api/v1/issues/{id}/driver-verify` | Konfirmasi supir bahwa perbaikan pasca-WO sudah baik. |
| `POST /api/v1/reports/trips/{kind}/{id}/fallback-close` | Tutup darurat Post-Flight saat HP supir mati total (`ADMIN_GA`/`SUPER_ADMIN`/`SECURITY`). |
| `GET /api/v1/drivers/fatigue-summary` | Ringkasan jam kerja 24 jam, jeda istirahat, & `fatigue_warning` per supir. |
| `GET /api/v1/reports/trips` *(diperluas)* | Filter `exceptions_only=true` (**Perlu Tinjauan GA**), filter `mel_status`, serta field anomali & baterai lengkap. |
| `POST /api/v1/telemetry/ingest` *(diperluas)* | Terlindungi `Idempotency-Key`; menerima `battery_level`, `is_charging`, `speed_kmh`, `is_mock_location`. |

---

## 8. Pembaruan Web Command Center & Manual Terkait

- **Web (`apps/web`):**
  - `/reports` Tab 1 (`TripFlightReportTab.tsx`, `TripFlightDossierDrawer.tsx`, `CarDamageMapSvg.tsx`) — Filter 1-klik **Perlu Tinjauan GA**, filter MEL, lencana anomali, breakdown *Moving vs Standby*, *% Coverage*, Peta Kerusakan Bodi 2D, banner Garansi Aktif & Booking Terdampak 48 Jam (**Swap Unit** / **Buat Work Order**), serta modal **Fallback Close**.
  - `/drivers/schedule` — Badge **Fatigue Guard**, tab **Riwayat Pekerjaan**, dan tombol **Laporan Pre/Post-Flight** pada drawer detail. *(Isolasi akun: supir hanya melihat jadwal & tugas miliknya sendiri.)*
  - `/approvals` (`ApprovalSopRiskPanel.tsx`) — Ringkasan & lencana **Skor Kepatuhan 90 Hari** berbasis token semantik.
  - `/board` & `/drivers/schedule` interaktif — Klik tanggal kosong untuk booking baru, drag untuk *reschedule*, resize tepi untuk durasi, penguncian tanggal lampau & jadwal `TERKUNCI`.
- **Panduan Operasional:** Seluruh manual di [docs/manuals/00-INDEX-DAN-GLOSARIUM.md](manuals/00-INDEX-DAN-GLOSARIUM.md) s.d. [07-FAQ-DAN-TROUBLESHOOTING.md](manuals/07-FAQ-DAN-TROUBLESHOOTING.md), Web `/help` + `?` *Contextual Help Drawer*, dan Mobile **Pusat Bantuan & Panduan** telah disinkronkan ke **v2.8**.
