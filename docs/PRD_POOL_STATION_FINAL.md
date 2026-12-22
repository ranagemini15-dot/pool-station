# Product Requirements Document (PRD) — Pool Station

**Sistem Pengelolaan Aset Kendaraan (Milik & Rental), Peminjaman, Penjadwalan, Perawatan, Geolocation & Enterprise Fleet Intelligence**

| Informasi Dokumen | Detail |
| :--- | :--- |
| **Versi Dokumen** | `v2.6` (Master Final — Enterprise Fleetio Adaptation, Dynamic Master & Integration Hub) |
| **Status** | Acuan Utama Tim Produk, Bisnis (GA/HR/Finance/Legal) & Engineering |
| **Target Platform** | Web (Command Center & Mode Kiosk) + Mobile (1 App Multi-Role) |
| **Acuan Benchmark** | Fleetio, Smartrak PoolCar, Samsara, Odoo Fleet, McEasy / TransTRACK |
| **Prinsip UI/UX** | Modern Enterprise Anti-Slop, **Atomic & Reusable Component Architecture** (`docs/DESIGN.md`) |

---

## 1. Visi Produk & Tujuan Bisnis

**Pool Station** adalah pusat kendali armada operasional (*Corporate Fleet & Car Pool Command Center*) yang memberikan visibilitas penuh secara *real-time*: **kapan** mobil digunakan, **siapa** peminjam dan pengemudi aktualnya, **di mana** posisinya, **kapan** jadwal perbaikan/pajak/kontrak/garansi berakhir, serta **berapa** biaya operasional aktualnya (*True TCO*).

### Masalah Utama yang Diselesaikan
1. **Minim visibilitas status & posisi unit:** Tidak tahu pasti mobil yang sedang di *pool*, di luar, di bengkel, atau sedang digantikan unit rental sementara.
2. **Bentrok jadwal (*double booking*):** Konflik antara peminjaman antar divisi, jadwal servis bengkel, dan jadwal *shift*/cuti supir.
3. **Keterlambatan kepatuhan legal, garansi & perawatan:** Jatuh tempo servis berkala (KM/waktu), STNK, uji KIR, asuransi, garansi komponen, dan kontrak sewa sering terlewat.
4. **Data tidak sinkron dengan HR & ERP:** Karyawan *resign* masih bisa meminjam, supir cuti masih dijadwalkan jalan, serta transaksi bengkel/BBM harus diinput ulang ke sistem akuntansi.
5. **Transparansi biaya & pemisahan penggunaan:** Sulit memisahkan biaya dinas vs peminjaman pribadi, kartu e-toll/BBM inventaris, deteksi anomali konsumsi BBM, serta perbandingan efisiensi unit milik sendiri vs unit rental vendor.

### Target KPI Keberhasilan Bisnis (6 Bulan Pasca Go-Live)
* **$0\%$ *double booking*** pada seluruh unit dan supir internal (dijaga di level PostgreSQL).
* **Penurunan $\ge 50\%$ keterlambatan** perpanjangan STNK, KIR, asuransi, dan servis berkala.
* **Waktu proses approval & serah-terima** (*request* $\rightarrow$ `APPROVED` $\rightarrow$ `CHECKED_OUT`) rata-rata **$< 15$ menit**.
* **$100\%$ keterlacakan biaya** e-toll, BBM, servis, ban, dan tilang E-TLE per *Cost Center* maupun peminjam.
* **$0$ insiden kebocoran data PII** (KTP/SIM `EXTERNAL_DRIVER`) berkat enkripsi dan *auto-purge* terjadwal.

---

## 2. Pengguna & Role-Based Access Control (RBAC 3 Dimensi)

Pool Station memisahkan **Master Karyawan/Kontak (`emp_employees`)** dari **Akun Akses Aplikasi (`sys_users` / `sys_user_sessions`)** agar seluruh karyawan, supir, mekanik, dan PIC vendor tetap tercatat sebagai *source of truth* meskipun belum diberi akses login.

Hak akses menerapkan **RBAC 3 Dimensi**: `Role` + `Permission` + `Data Scope (Record Set)` (pembatasan jangkauan data per *pool*, divisi, atau tipe kepemilikan unit), dilengkapi dukungan **Multi-Role** dan **Delegasi Acting/Plt** berbatas waktu.

| Role | Platform Utama | Hak Akses & Tanggung Jawab |
| :--- | :--- | :--- |
| **Super Admin / IT** | Web | Konfigurasi global, *multi-tenant*/entitas, *User Management & Record Sets*, *Integration Hub* (HRIS/ERP/WA/Webhooks), *Dynamic Master & Custom Fields*, *Workflow Automations*, dan *Audit Log*. |
| **Admin / GA (Pool Manager)** | Web + Mobile | *Command Center* Pool Board, approval final, *break-glass/override* (wajib alasan), kelola aset (`OWNED`/`RENTED`), *Tools/Tires/Warranty*, *Issue Triage*, *Work Order*, *Parts/PO*, *swap/reassignment* unit, laporan TCO, dan kontrol lapangan. |
| **Atasan Langsung / Acting (Approver)** | Mobile + Web | Menyetujui/menolak pengajuan peminjaman tim sesuai struktur hierarki HRIS atau delegasi (*Plt/Acting*). |
| **Security / Pos Pool** | Web (Kiosk) + Mobile | Memantau layar status unit keluar/masuk (via *Kiosk Device Token read-only*) dan memvalidasi *QR Gate Pass* di gerbang. |
| **Driver (Supir Internal / Vendor)** | Mobile | Melihat jadwal tugas harian, *Check-Out/In*, unggah struk BBM/e-toll (*Smart Upload*), lapor *Issue* & insiden lapangan. |
| **User Terdaftar (Karyawan)** | Mobile + Web (Opsional) | Cek unit tersedia, ajukan pinjam (*Dinas / Pribadi / Recurring*), scan QR serah terima, catat saldo e-toll, *extend* waktu, batalkan sebelum `CHECKED_OUT`, dan *Issue/Incident Report*. |

*(Matriks izin detail per halaman & aksi tersedia di `docs/DESIGN.md` Bagian 7.)*

---

## 3. Arsitektur UI/UX & 7 Grup Navigasi Command Center

Aplikasi wajib dibangun di atas **Design System & Atomic Reusable Components** (`docs/DESIGN.md`) dengan *design tokens* terpusat (`theme/tokens.ts` di Web dan `lib/core/theme/app_tokens.dart` di Mobile). **Dilarang menulis *hardcoded hex color* di halaman fitur.**

* **Semantic Status Colors (Konsisten Web & Mobile):**
  * `Available` (Emerald `#10B981`): Siap dipinjam.
  * `Due Soon` (Amber `#F59E0B`): Bisa dipinjam dengan peringatan servis/STNK/kontrak/garansi.
  * `Booked / In-Use` (Blue `#3B82F6`): Tidak bisa dipilih di slot tersebut.
  * `Maintenance` (Orange `#F97316`): Diblokir bengkel / *Issue* kritis.
  * `Overdue / Alert` (Rose `#EF4444`): Terlambat kembali, anomali BBM, atau pelanggaran *geofence*.
  * `Out of Service` (Slate `#64748B`): Nonaktif / kontrak sewa berakhir / *remarketing*.
* **Struktur 7 Grup Navigasi Sidebar Web (`apps/web`):**
  1. **Command Center:** `/dashboard` *(Exception-first)*, `/board` *(Pool Timeline + Kiosk)*, `/map` *(Live Fleet Map & Trip History)*.
  2. **Motor Pool & Penugasan:** `/bookings`, `/approvals`, `/handover` *(Check-Out/In QR)*, `/drivers/schedule` *(Kalender Supir)*.
  3. **Armada & Aset:** `/fleet` *(Kendaraan `OWNED`/`RENTED`, Garansi & Lifecycle)*, `/tires` *(Ban)*, `/equipment` *(Tools & Perlengkapan)*, `/vendors` *(Rental & Bengkel)*.
  4. **Perawatan & Insiden:** `/issues` *(Triage Temuan, DTC, Recall)*, `/maintenance` *(Work Orders & PM Programs)*, `/parts` *(Stok Suku Cadang & PO)*, `/incidents` *(Kecelakaan, Asuransi & E-TLE)*.
  5. **BBM, Biaya & Analitik:** `/fuel` *(BBM, Kartu E-Toll & Anomali)*, `/expenses` *(TCO & Cost Center)*, `/smart-uploads` *(AI OCR Struk/Nota)*, `/reports` *(Advanced Analytics & Scheduled Reports)*.
  6. **Master Data:** `/master/pools`, `/master/employees`, `/master/policies`, `/master/inspection-templates`, `/master/references`.
  7. **Sistem & Integrasi:** `/settings/users`, `/settings/automations`, `/settings/integrations`, `/settings/webhooks`, `/settings/custom-fields`, `/audit`.

---

## 4. Spesifikasi Modul & Fitur Lengkap

### 4.1. Fleet Management: Aset Milik (`OWNED`) & Rental Vendor (`RENTED`)

| Aspek | Milik Sendiri (`OWNED`) | Rental Vendor (`RENTED`) |
| :--- | :--- | :--- |
| **Master & Kontrak** | Nilai aset, tanggal beli, penyusutan, & VIN/No. Rangka Decoder + Template Model Lokal. | Data vendor rental, nomor kontrak/PO, periode sewa, biaya sewa, & batas kuota KM. |
| **Status Ketersediaan** | Aktif selama layak jalan & tidak servis. | **Otomatis terkunci** `Out of Service` saat kontrak berakhir (pengingat **H-30 / H-7**). |
| **Perawatan & Servis** | *Work Order* internal (biaya ditanggung perusahaan, cek garansi otomatis). | **Servis Vendor** (pantau *downtime*, SLA vendor, & klaim **unit pengganti**). |
| **Unit Pengganti** | Tidak berlaku. | Mendukung plat nomor pengganti sementara pada slot kontrak yang sama agar booking tidak batal. |
| **Dokumen Legal** | Pengingat STNK, KIR, pajak & asuransi internal. | Tetap dipantau jatuh temponya sebagai pengingat ke vendor. |
| **Biaya & TCO** | Penyusutan + Pajak + Asuransi + Servis + Ban + BBM/E-toll $-$ Nilai Jual. | Biaya Sewa Kontrak + BBM/E-toll (+ klaim di luar polis / denda *over-mileage*). |
| **Supir & Restriksi** | `SELF`, `INTERNAL_DRIVER`, atau `EXTERNAL_DRIVER`. | Opsi **All-In supir vendor** (*bypass* HRIS) + flag `allow_personal_trip` & `allow_external_driver`. |
| **Kunci & Pool** | `current_pool_id` & lokasi simpan kunci utama/cadangan (`key_location_note`). | Sama seperti `OWNED`, ditambah kontak darurat PIC vendor. |

### 4.2. Pool Station Board & Mode Kiosk (Web)
* **Timeline / Gantt Chart Interaktif:** Sumbu vertikal = daftar unit & kalender supir; sumbu horizontal = jam/hari/minggu, lengkap dengan arsir *buffer time* dan blok *Work Order*.
* **Mode Kiosk (`/board?kiosk=true`):** Menggunakan **Kiosk Device Token** (*read-only*, terpisah dari akun admin), tampilan layar penuh 3 kolom besar (**Di Pool**, **Sedang Di Luar**, **Di Bengkel**) dengan *live sync* SSE/auto-refresh.

### 4.3. Smart Reservation, Anti-Bentrok 3 Arah & Peminjaman Pribadi
* **Tujuan Perjalanan (`trip_purpose`):** `OPERASIONAL` (beban *Cost Center* + dukungan *internal charge-out rate*) dan `PRIBADI` (prioritas di bawah dinas, biaya tanggungan pribadi, kuota terkonfigurasi).
* **Mode Pengemudi (`driver_mode`):** `SELF` (validasi SIM HRIS), `INTERNAL_DRIVER` (kontrol *shift*/cuti & *fatigue limit*), dan `EXTERNAL_DRIVER` (wajib identitas, foto KTP+SIM terenkripsi, & *Digital Waiver*).
* **Multi-Pool & One-Way Trip:** Ambil dan kembali di *pool* berbeda dengan approval GA; `current_pool_id` otomatis berubah saat `CHECKED_IN`.
* **Validasi Anti-Bentrok 3 Arah** (pada rentang `[start_time - buffer, end_time + buffer]`): Unit kendaraan (`bkg_` + `ops_work_orders`), jadwal kerja/cuti supir HRIS (`emp_driver_schedules`), dan penugasan supir lain.
* **Routing Approval, Delegasi SLA & Break-Glass:** Approval berjenjang dengan eskalasi otomatis ke pejabat `Plt/Acting` (`sys_approval_delegations`), booking darurat (`is_emergency`), dan *Swap/Reassignment* unit (`bkg_booking_vehicle_history`) yang wajib menyertakan `reason`.

### 4.4. Serah Terima 4 Tahap (QR Check-Out / Check-In) & Anti-Pencil-Whipping
1. **`APPROVED`:** Jadwal terkunci & **QR Gate Pass** terbit (toleransi *No-Show* 30–60 menit $\rightarrow$ `AUTO_RELEASED`).
2. **`CHECKED_OUT`:** Scan QR, KM awal, level BBM, saldo awal **kartu e-toll/BBM**, foto bodi 4 sisi, **checklist dinamis** per kategori unit, dan **GPS Tagging** radius *pool*.
3. **`CHECKED_IN`:** Scan QR, KM akhir, level BBM akhir, saldo akhir kartu (+ foto struk), foto kembali, **GPS Tagging**, dan opsi lapor *Issue* / Insiden.
4. **`COMPLETED`:** Akumulasi odometer memperbarui jadwal servis & kuota KM kontrak rental; selisih saldo terhubung ke *Cost Center*.
* **Anti-Pencil-Whipping & Offline Queue:** Catat durasi pengisian inspeksi, wajib *live camera capture* ber-watermark waktu+GPS untuk item berstatus `FAIL`, serta dukungan **Offline Queue** di Mobile untuk area parkiran/basement.

### 4.5. Issue Triage, Maintenance, Work Order, Insiden & E-TLE
* **Vehicle Issue Management (`ops_issues`):** Memisahkan **temuan/keluhan awal** (*backlog* berprioritas `LOW`/`MEDIUM`/`HIGH`/`CRITICAL` dari inspeksi, laporan mobile, kode error mesin DTC, atau *recall bulletin*) dari eksekusi bengkel. Beberapa *Issue* ringan dapat digabung ke satu *Work Order*, sedangkan *Issue* kritis (*Unsafe to Drive*) langsung mengunci unit menjadi `Maintenance`.
* **Preventive Maintenance (PM) & Service Program:** *Trigger* berbasis odometer dan kalender (H-30/H-7) dengan prediksi tanggal jatuh tempo berdasarkan rata-rata KM harian unit.
* **Work Order Detail (`ops_work_order_items`):** Memecah *line item* menjadi **Jasa (*Labor*)**, **Suku Cadang (*Parts*)**, dan pajak/diskon, lengkap dengan alur persetujuan estimasi bengkel, *tracking downtime*, serta pengecekan **Garansi** otomatis.
* **Accident Management, Asuransi & E-TLE:** Kronologi, koordinat GPS, foto 4 sisi, estimasi bengkel, status klaim asuransi & *own risk*, *shareable link* paket bukti untuk asuransi, serta retensi *trip history* $\ge 1$ tahun untuk penelusuran surat tilang **E-TLE**.

### 4.6. Integrasi HRIS, ERP, WA Gateway & Telematics (UI-Driven)
* **Integration Hub (`sys_integration_connectors`):** Seluruh koneksi API eksternal (**HRIS**, **ERP SYSPro**, **WhatsApp Evolution API**, **GPS Tracker**) dikonfigurasi melalui UI tanpa mengubah `.env`, dengan kredensial terenkripsi AES-256-GCM, **Dynamic Field Mapping** (*JSON path* + *value transforms*), tombol **Test Connection**, **Dry-Run Preview**, dan *scheduled sync*.
* **Inbound & Outbound Webhooks (`sys_webhooks` & `sys_webhook_deliveries`):**
  * *Inbound:* Endpoint unik per tenant dengan verifikasi HMAC & *idempotency* untuk event HRIS (*offboarding/resign*, cuti/shift) dan telematika GPS/DTC.
  * *Outbound:* Pengiriman event (`booking.approved`, `booking.overdue`, `vehicle.checked_out`, `work_order.created`, `geofence.violated`, dll.) ke WA/n8n/ERP dengan *HMAC secret rotation*, timeout 10 detik, *exponential backoff retry* hingga 5x, *Delivery Logs*, dan tombol **Replay**.

### 4.7. Geolocation, Live Tracking, Geofencing & Kepatuhan Privasi (UU PDP)
* **Actionable Fleet Map & Trip History:** Peta *real-time* PostGIS (`SRID 4326`) dengan pin interaktif (langsung lihat booking atau buat *Issue/WO*), *breadcrumb* rute harian, *geofence alerts*, dan *After-Hours Alert*.
* **Privasi & UU PDP:** GPS Mobile aktif hanya antara `CHECKED_OUT` hingga `CHECKED_IN`. Foto KTP/SIM `EXTERNAL_DRIVER` dienkripsi di Object Storage (diakses via *presigned URL* berumur pendek) dan dihapus otomatis (*auto-purge*) oleh job `retention_cleanup` pasca masa retensi (30–90 hari tanpa sengketa).

### 4.8. Master Data Dinamis & Custom Fields
* **Dynamic Reference Lists (`sys_reference_items`):** Dropdown yang dapat dikelola mandiri per tenant (`VEHICLE_CATEGORY`, `EXPENSE_TYPE`, `LEGAL_DOC_TYPE`, `INCIDENT_TYPE`, `OVERRIDE_REASON`, `FUEL_TYPE`, `RECALL_BULLETIN`).
* **Custom Fields (`sys_custom_field_defs` & `sys_custom_field_values`):** Admin tenant dapat menambah field kustom (`TEXT`, `NUMBER`, `DATE`, `SELECT`, `MULTI_SELECT`, `BOOLEAN`) pada entitas `VEHICLE`, `EMPLOYEE`, `BOOKING`, `WORK_ORDER`, `VENDOR`, dan `INCIDENT` yang otomatis di-render oleh `DynamicFieldRenderer` di Web & Mobile tanpa mengubah skema tabel inti.

### 4.9. Ekstensi Enterprise Adaptasi Fleetio (Aset, Biaya & Intelligence)
* **Tool & Equipment Management (`flt_equipment`):** Pelacakan perlengkapan operasional (APAR, dongkrak, P3K, kabel EV charger, alat lapangan) yang menempel pada kendaraan atau dipinjam terpisah via QR.
* **Tire Management (`flt_tires` & `flt_tire_logs`):** Denah posisi ban (`FL`/`FR`/`RL`/`RR`/`SPARE`), merek/seri, ketebalan alur (*tread depth* mm), riwayat rotasi/spooring/tambal, dan *cost per km* ban.
* **Warranty Management (`flt_warranties`):** Pencatatan garansi kendaraan dan komponen (*sparepart*); menampilkan peringatan klaim garansi otomatis saat pembuatan *Issue* atau *Work Order*.
* **Parts Inventory & Purchase Orders (`ops_parts_inventory` & `ops_purchase_orders`):** Stok suku cadang habis pakai per *pool* dengan *low-stock alert*, pemotongan stok otomatis dari *Work Order*, serta modul PO terhubung ke ERP (**SYSPro**).
* **Fuel Efficiency & Anomaly Detection:** Perhitungan otomatis $\text{km/liter}$ dan $\text{Rp/km}$, import/rekonsiliasi mutasi kartu BBM/E-Toll, serta deteksi anomali (odometer mundur atau pengisian saat unit berada di *pool*).
* **Vehicle Lifecycle & Replacement Policy (`flt_lifecycle_policies`):** Aturan batas umur aset, batas KM, dan rasio biaya servis tahunan untuk menandai unit berstatus `EVALUATE_REPLACEMENT` / `REMARKETING`.
* **Workflow Automations (`sys_workflow_rules`):** *Rule engine* tanpa kode (`IF Trigger + Condition` $\rightarrow$ `Action`) untuk otomasi eskalasi GA, penguncian unit, atau pengiriman webhook/WA.
* **Smart Uploads & Advanced Analytics (`ops_smart_uploads`):** Ekstraksi AI/OCR foto nota bengkel, struk BBM, dan STNK menjadi draf transaksi siap verifikasi, serta *Scheduled Reports* & analitik *outlier* biaya armada.

---

## 5. Arsitektur Data (43 Tabel Aditif) & Domain Prefix

Database **`pool_station_db`** berjalan di **PostgreSQL 16 + PostGIS 3.7.0** (`pgcrypto`, `btree_gist`) dengan isolasi **Row-Level Security (RLS)** aktif pada seluruh tabel:

1. **23 Tabel Inti (`migrations/000001_init_schema.up.sql` — Dilindungi / Tidak Diubah):**
   * `sys_` (tenant, kebijakan, pool PostGIS), `emp_` (karyawan, jadwal *shift*/cuti), `flt_` (kendaraan `OWNED`/`RENTED`, vendor, dokumen legal, *replacement*, *fleet cards*), `bkg_` (booking + `EXCLUDE USING gist`, riwayat *swap*, *external driver*), `ops_` (template inspeksi, *handover*, pengeluaran, *Work Order*, insiden, E-TLE), `geo_` (*geofence*, telemetri, *alerts*), `aud_` (*audit log append-only*).
2. **9 Tabel Enterprise User, Integration Hub & Dynamic Master (`migrations/000003_integration_dynamic_master.up.sql`):**
   * `sys_user_sessions`, `sys_user_scopes`, `sys_approval_delegations`, `sys_reference_items`, `sys_custom_field_defs`, `sys_custom_field_values`, `sys_integration_connectors`, `sys_webhooks`, `sys_webhook_deliveries`.
3. **11 Tabel Ekstensi Enterprise Adaptasi Fleetio (`migrations/000004_fleetio_enterprise_modules.up.sql`):**
   * `flt_equipment`, `flt_tires`, `flt_tire_logs`, `flt_warranties`, `flt_lifecycle_policies`, `ops_issues`, `ops_work_order_items`, `ops_parts_inventory`, `ops_purchase_orders`, `sys_workflow_rules`, `ops_smart_uploads`.

---

## 6. Kebutuhan Non-Fungsional (NFR), Keamanan & Audit

1. **Multi-Tenant Isolation (RLS):** Setiap transaksi database backend wajib diawali `SELECT set_config('app.current_tenant_id', $1, true)`.
2. **Audit Log Immutable:** Trigger database menolak `UPDATE` dan `DELETE` pada `aud_audit_logs`. Seluruh aksi kritis (*approve/reject*, *swap* unit, *override*, perubahan konektor/webhook dengan rahasia *redacted*, dan akses PII) wajib mencatat `before_data`, `after_data`, dan `reason`.
3. **Konkurensi & Idempotency:** Error bentrok `23P01` diterjemahkan menjadi HTTP `409 Conflict`. Endpoint mutasi lapangan dan webhook wajib mendukung `Idempotency-Key`.
4. **Enkripsi Kredensial & Auth Produksi:** Rahasia konektor API dan *webhook secret* dienkripsi AES-256-GCM (`INTEGRATION_ENC_KEY`). Auth produksi memakai **JWT + *refresh token rotation*** dengan validasi RBAC 3D penuh di *middleware* backend.
5. **Target Performa & Ketahanan:** Latensi transaksi inti `p95 < 300ms`, *Mobile Offline Queue* terenkripsi, dan backup harian PostgreSQL + Object Storage teruji.

---

## 7. Rekomendasi Tech Stack

| Layer | Teknologi | Peran |
| :--- | :--- | :--- |
| **Backend API** | **Golang (`chi/v5`, `pgx/v5`)** | API cepat, aman untuk konkurensi anti-bentrok, *webhook dispatcher*, & SSE/WebSocket. |
| **Database** | **PostgreSQL 16 + PostGIS 3.7.0** | Transaksional kuat, `EXCLUDE USING gist`, RLS multi-tenant, & query geospasial. |
| **Cache & Queue** | **Redis** + **Worker/Scheduler** | Antrean *retry webhook*, sync HRIS, *workflow automation*, *auto-purge*, & *live board*. |
| **Web Frontend** | **Next.js (App Router) + TypeScript** | Modular & *type-safe* untuk Admin Command Center & Mode Kiosk. |
| **Web UI & Map** | **Tailwind CSS + shadcn/ui + TanStack Table + Leaflet/MapLibre** | Fondasi *Reusable Component Library* & peta interaktif *geofence*. |
| **Mobile App** | **Flutter (Dart)** — *Riverpod + GoRouter* | 1 *codebase* multi-role, QR/Barcode, kamera *watermark*, & *offline queue*. |
| **Storage** | **S3-Compatible (MinIO / Cloudflare R2)** | Foto inspeksi, KTP/SIM terenkripsi (*presigned URL* + *auto-purge*), & dokumen *Smart Uploads*. |
| **Notifikasi** | **FCM (Push)** + **WhatsApp (Evolution API / n8n)** | Notifikasi approval, eskalasi SLA, pengingat H-15 kembali, & *alert* kritis. |

---

## 8. Kriteria Penerimaan Inti (*Acceptance Criteria*)

1. **Anti-Bentrok Serentak:** 2 permintaan `POST /api/v1/bookings` paralel pada unit & waktu beririsan menghasilkan tepat 1 `201 Created` dan 1 `409 Conflict`.
2. **Validasi Radius Check-In:** `POST /check-in` di luar radius `sys_pools` menandai status *out-of-radius* atau meminta persetujuan/alasan `ADMIN_GA`.
3. **Audit Immutable & Akses PII:** `UPDATE`/`DELETE` pada `aud_audit_logs` ditolak DB; setiap `GET /api/v1/bookings/{id}/pii-access` wajib menulis event `PII_VIEWED` sebelum mengembalikan data asli.
4. **Isolasi Multi-Tenant & Record Set:** Tenant A tidak dapat membaca data Tenant B, dan `ADMIN_GA` dengan *scope* Pool A tidak dapat mengubah unit Pool B.
5. **Keandalan Webhook & Integrasi:** Kredensial API tidak pernah tampil dalam *plain text* di respons API; kegagalan pengiriman webhook otomatis masuk antrean *retry* dan dapat di-*replay* dari UI.

---

## 9. Roadmap Implementasi (3 Gelombang)

* **Gelombang 1 — Fondasi Operasional & Enterprise Core (Prioritas Sekarang):**
  * Design System & 7 Grup Navigasi, 23 tabel inti (`000001`) + 9 tabel *Enterprise User/Integration/Dynamic Master* (`000003`), *Motor Pool* anti-bentrok 3 arah, Mode Kiosk, QR *Check-Out/In* (*Anti-Pencil-Whipping* + *Offline Queue*), **Issue Management (`ops_issues`)** terpisah dari **Work Order Detail (Labor/Parts)**, *Integration Hub* (HRIS/WA/Webhooks), & *Audit Diff Viewer*.
* **Gelombang 2 — Kontrol Aset, Biaya & Otomasi (`000004`):**
  * *Tool & Equipment Management*, *Tire Management*, *Warranty Management*, *Fuel Efficiency + Anomaly Detection*, *Accident & Insurance Claim*, *Live Map + Geofencing + Trip History*, *No-Show Auto-Release*, *Recurring Booking*, *Driver Fatigue Guard*, *Auto-Purge UU PDP*, dan **Workflow Automations**.
* **Gelombang 3 — Skala Enterprise & Fleet Intelligence:**
  * *Parts Inventory & Purchase Orders* (**Bridge ERP SYSPro**), *Vehicle Lifecycle & Replacement Policy*, **Smart Uploads (AI OCR Nota/Struk/STNK)**, integrasi *Hardware GPS Tracker* & kode error **DTC**, *Scheduled Reports*, *Advanced Analytics* (*outlier* TCO), dan *AI Fleet Advisor*.
* **Out-of-Scope Awal:** Pengadaan hardware fisik (HP/GPS/loker kunci), modifikasi kode inti HRIS/ERP pihak ketiga, dan *payment gateway* penyelesaian klaim biaya pribadi.

---

## 10. Matriks 10 Kebijakan Terkonfigurasi (*Configurable Policies*)

Seluruh kebijakan operasional dapat disesuaikan per `tenant_id` tanpa mengubah kode aplikasi:

| No | Area Kebijakan | Parameter Konfigurasi & Perilaku Sistem | Struktur Data Utama |
| :--- | :--- | :--- | :--- |
| **1** | **Multi-Pool & Lintas Lokasi** | Mendukung `one-way trip` dengan approval GA; `current_pool_id` otomatis berubah saat `CHECKED_IN`. | `sys_pools`, `pickup_pool_id`, `return_pool_id` |
| **2** | **Booking Darurat (*Break-Glass*)** | Admin/GA dapat membuat booking instan atau *force release* bentrok; **wajib isi alasan** dan tercatat di *Audit Log*. | `is_emergency`, `override_reason`, `aud_audit_logs` |
| **3** | **Booking Berulang & Pembatalan** | Jadwal rutin (harian/mingguan/bulanan) dengan cek bentrok di tiap seri; batal sebelum `CHECKED_OUT` buka slot. | `recurrence_rule`, `parent_booking_id` |
| **4** | **Insiden, E-TLE & Klaim Asuransi** | Laporan insiden lapangan, pelacakan penanggung jawab tilang **E-TLE** / *own risk* asuransi (retensi $\ge 1$ tahun). | `ops_incident_reports`, `ops_traffic_fines`, `ops_work_orders` |
| **5** | **Kartu E-Toll, BBM & Anomali** | Pelacakan saldo awal/akhir kartu inventaris, struk *top-up* ke *Cost Center*, & peringatan anomali KM/liter. | `flt_fleet_cards`, `ops_trip_expenses` |
| **6** | **Batas Jam Kerja Supir (*Driver Guard*)** | Batas jam mengemudi harian, jeda istirahat minimum, dan penanda lembur/uang makan ke HRIS. | `max_driver_hours_per_day`, `min_rest_minutes`, `driver_overtime_flags` |
| **7** | **Prioritas & Pemindahan Unit (*Swap*)** | Relokasi unit ke mobil setara atau *replacement car* vendor tanpa membatalkan tiket peminjam. | `reassign_vehicle`, `bkg_booking_vehicle_history` |
| **8** | **Delegasi Approval (*Acting / Plt*)** | Eskalasi otomatis bila atasan cuti atau melewati SLA approval ke pejabat pengganti berbatas waktu. | `sys_approval_delegations`, SLA timer |
| **9** | **Checklist Dinamis & Kunci Cadangan** | Item inspeksi mengikuti kategori unit (`sys_reference_items`), *live photo* item `FAIL`, & catatan lokasi kunci. | `ops_inspection_templates`, `key_location_note` |
| **10** | **Retensi Data & Privasi (UU PDP)** | Enkripsi & *auto-purge* foto KTP/SIM `EXTERNAL_DRIVER` pasca masa retensi (30–90 hari); agregasi GPS berkala. | Job `retention_cleanup`, `pii_expires_at` |