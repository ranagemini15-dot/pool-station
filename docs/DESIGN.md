# Pool Station — Design System Specification (`DESIGN.md`)

**Versi:** `v2.6` (Selaras dengan `docs/PRD_POOL_STATION_FINAL.md` v2.6)

Dokumen ini menjadi acuan visual resmi untuk **Pool Station Web Command Center** (`apps/web`) dan panduan konsistensi lintas platform (**Flutter Mobile** di `apps/mobile`). Dirancang dengan prinsip **Clean Enterprise Operational UI** (mengutamakan keterbacaan cepat, presisi data, dan nol *AI slop*).

---

## 1. Visual Direction & Anti-Slop Principles

* **Karakter Visual:** *High-clarity operational workspace* (referensi: Linear, Fleetio, Samsara).
* **Fokus Pengguna:** Super Admin, Admin GA, Approver, dan Petugas Pos Security yang memindai status puluhan kendaraan, tiket perbaikan, serta anomali biaya dalam hitungan detik.
* **Larangan Tegas (Anti-Slop):**
  * Dilarang menggunakan gradien ungu/biru generik AI, efek *glassmorphism* berlebihan, atau *drop-shadow* tebal.
  * Dilarang menulis *hardcoded hex color* di halaman fitur—seluruh warna wajib diambil dari `src/theme/tokens.ts` (Web) atau `lib/core/theme/app_tokens.dart` (Mobile).
  * Dilarang menampilkan teks pemasaran (*marketing fluff*) pada *empty state*, header, maupun modal.

---

## 2. Color System & Semantic Tokens

### A. Surface & Neutral Palette

| Token | Hex | Kegunaan |
| :--- | :--- | :--- |
| `bg-canvas` | `#F8FAFC` (Slate 50) | Latar belakang utama halaman |
| `bg-surface` | `#FFFFFF` | Kartu, tabel, modal, dan *drawer* |
| `bg-subtle` | `#F1F5F9` (Slate 100) | Header tabel, *hover row*, *input disabled* |
| `border-default` | `#E2E8F0` (Slate 200) | Garis tepi kartu & pemisah (`1px solid`) |
| `text-primary` | `#0F172A` (Slate 900) | Judul, plat nomor, angka KPI utama |
| `text-secondary` | `#475569` (Slate 600) | Label form, metadata sekunder |
| `text-muted` | `#94A3B8` (Slate 400) | Placeholder, timestamp tidak aktif |
| `brand-primary` | `#1E293B` (Slate 800) | Tombol aksi utama & *active nav indicator* |
| `brand-accent` | `#2563EB` (Blue 600) | Tautan interaktif, fokus *input*, aksi primer sekunder |

### B. Semantic Status Colors (Wajib Konsisten Web & Mobile)

| Status Sistem | Background Pill | Text / Dot | Kegunaan |
| :--- | :--- | :--- | :--- |
| `AVAILABLE` | `#ECFDF5` | `#10B981` (Emerald) | Unit siap pakai, tepat waktu, koneksi integrasi sehat |
| `DUE_SOON` | `#FFFBEB` | `#F59E0B` (Amber) | Servis/STNK/kontrak/garansi mendekati jatuh tempo |
| `BOOKED` / `IN_USE` | `#EFF6FF` | `#3B82F6` (Blue) | Terjadwal atau sedang dalam perjalanan |
| `MAINTENANCE` | `#FFF7ED` | `#F97316` (Orange) | Unit sedang dalam *Work Order* aktif atau *Issue* kritis |
| `OVERDUE` / `ALERT` | `#FEF2F2` | `#EF4444` (Rose) | Terlambat kembali, anomali BBM, keluar *geofence*, *override* |
| `OUT_OF_SERVICE` | `#F1F5F9` | `#64748B` (Slate) | Unit nonaktif, kontrak berakhir, *remarketing*, *disabled* |

---

## 3. Typography & Numeric Precision

* **Heading Font:** `Plus Jakarta Sans` (Weight `600`–`700`, *tight tracking* `-0.02em`).
* **Body & Table Font:** `Inter` (Weight `400`–`500`).
* **Monospace / Tabular Data:** Wajib memakai `font-variant-numeric: tabular-nums` (`tabular-nums` di Tailwind) untuk:
  * Plat nomor (`D 1001 SYG`), odometer (`24,500 km`), jam jadwal (`08:00–12:00`), konsumsi BBM (`12.4 km/L`), saldo kartu E-Toll, latensi webhook (`142 ms`), dan ID transaksi.

### Type Scale

* **Page Title:** `20px` / `28px` (`text-xl font-semibold`)
* **Section Heading:** `16px` / `24px` (`text-base font-semibold`)
* **KPI Metric Value:** `28px` / `32px` (`text-3xl font-bold tabular-nums`)
* **Table Header:** `12px` / `16px` (`text-xs font-medium uppercase tracking-wider text-slate-500`)
* **Body / Table Cell:** `14px` / `20px` (`text-sm`)
* **Caption / Badge:** `12px` / `16px` (`text-xs font-medium`)

---

## 4. Layout, Grid, Spacing & 7 Grup Navigasi Sidebar

### A. Grid & Spacing (4px Base Scale)
* **Sidebar Navigasi:** Lebar tetap `240px` di desktop (`64px` saat *collapsed*), otomatis menjadi *drawer* di bawah `1024px`. Grup menu mendukung *collapsible section* agar tetap ringkas.
* **Top Bar:** Tinggi `56px`, memuat *breadcrumb*, pemilih **Pool / Scope aktif**, **Alert Center** (ikon lonceng dengan badge angka kritis), `DevRoleSwitcher` (khusus mode dev), dan 1 tombol CTA kontekstual.
* **Content Container:** Padding `24px` (`p-6`) di desktop, `16px` (`p-4`) di mobile, *gap* antar bagian `20px` (`gap-5`).
* **Radius & Elevation:** `rounded-lg` (`8px`) untuk kartu/modal, `rounded-md` (`6px`) untuk tombol/input, `rounded-full` untuk *status pill*. Gunakan `border border-slate-200` tanpa shadow berat; `shadow-sm` hanya untuk *dropdown*, *popover*, dan *sticky header*.

### B. Struktur 7 Grup Navigasi Sidebar (`apps/web`)
Setiap grup dan item menu otomatis disaring berdasarkan **RBAC 3 Dimensi** (Bagian 7):

1. **Command Center**
   * `/dashboard` — *Exception-First Operational Dashboard*
   * `/board` — *Pool Station Board* (+ tombol *Launch Kiosk Mode*)
   * `/map` — *Actionable Live Fleet Map & Trip History*
2. **Motor Pool & Penugasan**
   * `/bookings` — Daftar & Pengajuan Booking
   * `/approvals` — Antrean Persetujuan & Delegasi SLA
   * `/handover` — Panel Serah-Terima QR (`Check-Out` / `Check-In`)
   * `/drivers/schedule` — Kalender Shift, Cuti & *Fatigue Guard* Supir
3. **Armada & Aset**
   * `/fleet` — Master Kendaraan (`OWNED`/`RENTED`), Dokumen Legal, Garansi & Lifecycle
   * `/tires` — Manajemen Ban & Rotasi
   * `/equipment` — *Tools* & Perlengkapan Operasional
   * `/vendors` — Vendor Rental & Jaringan Bengkel Rekanan
4. **Perawatan & Insiden**
   * `/issues` — *Issue Triage* (Temuan Inspeksi, Mobile, DTC, Recall)
   * `/maintenance` — *Work Orders* (Jasa/Parts) & *PM Service Programs*
   * `/parts` — Inventaris Suku Cadang & *Purchase Orders* (ERP Bridge)
   * `/incidents` — Kecelakaan, Klaim Asuransi & Tilang E-TLE
5. **BBM, Biaya & Analitik**
   * `/fuel` — Log BBM, Efisiensi (`km/L`), Mutasi Kartu E-Toll & Anomali
   * `/expenses` — Rekap Biaya, *Cost Center* & *True TCO*
   * `/smart-uploads` — AI Ekstraksi Nota Bengkel, Struk BBM & STNK
   * `/reports` — *Advanced Analytics* & *Scheduled Reports*
6. **Master Data**
   * `/master/pools` — Lokasi Pool & Koordinat PostGIS
   * `/master/employees` — Master Karyawan, Supir & SIM (Sync HRIS)
   * `/master/policies` — 10 Kebijakan Terkonfigurasi Tenant
   * `/master/inspection-templates` — Template Checklist Dinamis per Kategori
   * `/master/references` — Master Referensi Dropdown Dinamis
7. **Sistem & Integrasi**
   * `/settings/users` — *User Access*, *Record Set Scopes*, Delegasi Plt & Sesi/Kiosk Token
   * `/settings/automations` — *Workflow Automations* (`IF Trigger -> Action`)
   * `/settings/integrations` — *Integration Hub* (HRIS, ERP SYSPro, WA Evolution, GPS)
   * `/settings/webhooks` — *Inbound & Outbound Webhooks* + *Delivery Logs*
   * `/settings/custom-fields` — *Custom Field Builder*
   * `/audit` — *Immutable Security & Audit Log* (`Read-Only`)

---

## 5. Anatomy Halaman Inti

### A. `/dashboard` — Exception-First Operational Command Center
1. **KPI Strip (4 Kolom):** Total Armada Aktif, Sedang Dipakai (`IN_USE`), Menunggu Approval, dan Peringatan Kritis (`OVERDUE` / Servis / STNK / Anomali BBM).
2. **Main Split Grid (8:4):**
   * Kiri: Ringkasan jadwal hari ini & unit yang menunggu serah-terima QR.
   * Kanan: Panel **Actionable Exceptions** (unit *overdue*, *Issue* kritis, garansi mau habis, STNK/KIR H-30, *geofence alert*, dan kegagalan sync/webhook).

### B. `/board` — Pool Station Board (Timeline Gantt)
* **Sumbu Y (Sticky Left, `220px`):** Plat nomor (bold), model kendaraan, badge kepemilikan (`OWNED` / `RENTED`), dan dot status terkini.
* **Sumbu X (Scrollable Horizontal):** Rentang jam `06:00`–`22:00` (garis vertikal tipis per 1 jam + garis merah penanda waktu *Now*).
* **Blok Jadwal (`TimelineSlotBlock`):**
  * Isi blok: Nama peminjam, tujuan singkat, dan ikon mode supir (`SELF` / `INTERNAL` / `EXTERNAL`).
  * **Buffer 30 Menit:** Ditampilkan sebagai ekor arsir diagonal (*hatched pattern*) di sisi kanan blok jadwal.
  * **Blok Work Order:** Warna *Orange* (`#F97316`) dengan ikon kunci pas.
* **Interaksi:** Klik blok membuka *Right Slide-Over Drawer* berisi detail booking, tombol **Approve/Reject**, **Swap Unit (`SwapVehicleModal`)**, dan **QR Check-Out/In**.

### C. `/board?kiosk=true` — Mode Kiosk (Monitor Pos Security)
* **Autentikasi Terpisah:** Berjalan menggunakan **Kiosk Device Token** (*read-only*, diikat ke `pool_id` tertentu), bukan akun login pribadi.
* **Tanpa Sidebar & Tanpa Form Input:** Layar penuh (`100vh`) dengan 3 kolom besar (**Di Pool**, **Sedang Di Luar**, **Di Bengkel**), kontras tinggi, font minimal `16px` (`24px` untuk plat nomor), dan indikator *Live Sync* (SSE / auto-refresh 30 detik + *auto-reconnect*).

### D. `/issues` vs `/maintenance` — Issue Triage & Work Order Detail
* **`/issues`:** Tampilan tabel *backlog* berprioritas (`CRITICAL` di atas) dengan sumber temuan (`INSPECTION`, `MOBILE`, `DTC`, `RECALL`). Mendukung *multi-select* beberapa *Issue* ringan pada unit yang sama lalu klik **"Gabung ke Work Order"**.
* **`/maintenance`:** Drawer detail *Work Order* memisahkan sub-tabel **Jasa (*Labor*)** dan **Suku Cadang (*Parts*)**; jika komponen masih tercakup `flt_warranties`, tampilkan banner informasi **Emerald/Amber: "Masih Dalam Garansi — Klaim Dealer/Vendor"**.

---

## 6. Component Standards & States

Setiap halaman fitur wajib menangani 4 kondisi secara eksplisit:
1. **Loading:** *Skeleton loader* yang mengikuti bentuk tabel/kartu (bukan *spinner* penuh layar).
2. **Empty State:** Ikon netral, 1 kalimat penjelasan faktual, dan 1 tombol aksi (mis. *"Belum ada jadwal untuk tanggal ini"* + *"Buat Booking"*).
3. **Conflict / Error (`409`):** Banner inline berwarna *Rose* (`#FEF2F2` / `#EF4444`) yang menampilkan kode & pesan bentrok dari API secara jelas (kendaraan, *Work Order*, atau jadwal supir HRIS).
4. **Destructive / Critical Action:** Wajib memakai `ConfirmDialog` dengan kolom `reason` wajib isi (untuk *Swap Unit*, *Cancel*, *Emergency Override*, dan *Revoke Session*).

---

## 7. Matriks RBAC 3 Dimensi (6 Role) & Aturan Proteksi UI

Seluruh navigasi sidebar, *route guard*, dan tombol aksi di `apps/web` maupun `apps/mobile` merujuk pada matriks berikut, dikombinasikan dengan **Data Scope (`Record Set`)** per *pool* / divisi (`sys_user_scopes`). Dalam mode *development*, gunakan **`DevRoleSwitcher`** di pojok kanan Top Bar untuk mengganti header `X-User-Role` dan `X-User-ID`.

| Modul / Aksi | `SUPER_ADMIN` | `ADMIN_GA` | `APPROVER` | `SECURITY` | `DRIVER` | `USER` |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| `/dashboard` — Ringkasan Operasional | Full Tenant | Scoped Pool | Scoped Tim | Shift Pool | Tugas Sendiri | Booking Sendiri |
| `/board` & `/map` — Board & Live Map | Full | Full + Swap | View + Approve | View + Kiosk | View Jadwal | View Ketersediaan |
| **Buat Booking** (`SELF`/`INTERNAL`/`EXTERNAL`) | Ya | Ya | Ya | Tidak | Tidak | Ya |
| `/approvals` — **Approve / Reject & Swap** | Ya (Override) | Ya (Override) | Ya (Tim/Plt) | Tidak | Tidak | Tidak |
| `/handover` — **Check-Out / Check-In QR** | Ya | Ya | Tidak | Ya (Utama) | Ya (Self-Log) | Tidak |
| `/fleet`, `/tires`, `/equipment`, `/vendors` | Full CRUD | Full CRUD (Scope) | Read-Only | View Ringkas | Tidak | Tidak |
| `/issues`, `/maintenance`, `/parts` | Full CRUD | Full CRUD (Scope) | View | View | Lapor Issue | Lapor Issue |
| `/fuel`, `/expenses`, `/incidents`, `/smart-uploads` | Full CRUD | Full CRUD (Scope) | View / Approve | Lapor Insiden | Input Biaya/Insiden | Lapor Insiden |
| `/master/*` — **CRUD Master Data & Referensi** | Full CRUD | Full CRUD | Read-Only | Tidak | Tidak | Tidak |
| `/settings/users` — **User, Scopes, Plt & Kiosk** | Full | Scoped Pool | View Plt Sendiri | Tidak | Tidak | Tidak |
| `/settings/integrations`, `/webhooks`, `/automations`, `/custom-fields` | Full CRUD | Read-Only / Test | Tidak | Tidak | Tidak | Tidak |
| `/audit` — **Audit Log (`Read-Only`)** | View + Export | View Scoped | View Scoped | Tidak | Tidak | Tidak |
| **Akses PII (KTP/SIM External Driver)** | Ya (`PII_VIEWED`) | Ya (`PII_VIEWED`) | Ya (`PII_VIEWED`) | Verifikasi Pos | Tidak | Tidak |

### Aturan Perilaku UI untuk RBAC
* **Sembunyikan vs Disable:** Grup atau item menu sidebar yang tidak boleh diakses harus **disembunyikan** (*hidden*). Tombol aksi kontekstual di dalam halaman (mis. *Swap Unit* saat status `COMPLETED` atau di luar *Record Set* pool) ditampilkan **`disabled`** dengan *tooltip* alasan singkat.
* **Route Guard:** Akses langsung via URL ke halaman terlarang menampilkan komponen `AccessDeniedState` (kode `403`, informasi role & scope aktif, dan tombol kembali ke `/dashboard`).

---

## 8. Standar Pola Form Master Data & Dynamic Fields

### A. Kapan Menggunakan Drawer vs Modal
* **Right Slide-Over Drawer (`max-w-xl` / `576px`):** Wajib untuk **Form Master Kompleks** (> 5 field atau multi-section: Kendaraan `OWNED`/`RENTED`, Pool PostGIS, Karyawan, Konektor HRIS, Work Order). Header dan footer tombol (`Batal` / `Simpan`) wajib **`sticky`**.
* **Centered Modal (`max-w-md` / `448px`):** Hanya untuk **aksi cepat/fokus tunggal** (1–4 field: `ConfirmDialog` dengan `reason`, *Swap Unit*, tambah *Fleet Card*, *Rotate Secret*, atau *Approve/Reject* cepat).

### B. Standar Validasi & Feedback Form
* Gunakan **Zod + React Hook Form**; pesan error tampil inline di bawah field (`text-rose-600 text-xs`, border `border-rose-500`).
* Tombol submit wajib menampilkan state *loading* (`Menyimpan...`) untuk mencegah *double-submit*.
* Error backend (`400`, `409 Conflict`, `422`) dipetakan ke banner inline di atas form tanpa menghapus isian pengguna.

### C. Pola Khusus Input Koordinat PostGIS (`sys_pools` & `geo_geofences`)
* Pasangan input **`Latitude`** (`-90` s.d. `90`, *step* `0.000001`) dan **`Longitude`** (`-180` s.d. `180`, *step* `0.000001`) dengan `tabular-nums`, ditambah **`Radius Check-In (meter)`** (default `150` m).
* Sediakan tombol **"Gunakan Lokasi Saat Ini"** dan pratinjau *read-only* format **SRID 4326** (`POINT(lng lat)`) agar urutan `lng lat` tidak tertukar.

### D. Pola `DynamicFieldRenderer` (Master Referensi & Custom Fields)
* Halaman `/master/references` dan `/settings/custom-fields` menggunakan layout **Split-Pane** (daftar kategori/entitas di kiri `260px`, tabel item/field di kanan dengan *drag/order* dan *toggle* aktif).
* Komponen bersama **`DynamicFieldRenderer`** (`apps/web/src/components/domain/DynamicFieldRenderer.tsx` & `apps/mobile/lib/shared/widgets/dynamic_field_renderer.dart`) otomatis me-render section **"Informasi Tambahan"** pada form Kendaraan, Karyawan, Booking, Work Order, Vendor, dan Insiden sesuai skema `sys_custom_field_defs`.

---

## 9. Pola UI Sistem & Integrasi (Enterprise Hub)

### A. `/settings/users` — User Access, Record Sets & Kiosk Tokens
* **3 Tab Utama:** `Daftar Pengguna`, `Delegasi Approval (Plt)`, dan `Sesi Aktif & Perangkat Kiosk`.
* Tombol **"Tautkan dari Master Karyawan"** memilih dari `emp_employees` (mencegah duplikasi input).
* Tab Sesi menampilkan perangkat aktif (`WEB`/`MOBILE`/`KIOSK_DEVICE`), IP, `last_used_at`, tombol merah **Force Logout / Revoke**, dan modal **Generate Kiosk Token** (hanya tampil 1 kali saat dibuat dengan tombol *Copy*).

### B. `/settings/integrations` — HRIS, ERP & WA Gateway Hub
* Kartu konektor menampilkan *status pill* (`Connected`, `Sync Error`, `Disabled`), `last_sync_at`, dan ringkasan `tabular-nums` (`+12 created / 3 updated / 0 failed`).
* Di dalam *Detail Drawer* konektor:
  1. **Tab Koneksi & Auth:** Field token/password selalu *masked* (`••••••••`), tidak pernah menampilkan plain text lama, dilengkapi tombol **Test Connection**.
  2. **Tab Dynamic Field Mapping:** Tabel pemetaan *JSON Path Sumber* $\rightarrow$ *Field Pool Station* + tombol **Dry-Run Preview** (menampilkan 5 baris hasil transformasi sebelum disimpan).
  3. **Tab Jadwal & Riwayat Sync:** Pengaturan cron, tombol **Sync Now**, dan tabel error per record.

### C. `/settings/webhooks` — Inbound & Outbound Webhooks
* **2 Tab:** `Inbound (HRIS / GPS)` dan `Outbound (WA / n8n / ERP)`.
* Menampilkan **Signing Secret** *masked* + tombol **Copy** dan **Rotate Secret (Grace Period 24 Jam)**, *checklist* event, filter scope (`pool_id`/`vehicle_id`), serta tombol **Send Test Event**.
* **Delivery Log Drawer:** Menampilkan tabel riwayat pengiriman (status HTTP, latensi `ms`, percobaan `1/5`), viewer JSON *request/response* (header sensitif *redacted*), dan tombol **Replay** untuk payload yang gagal.

---

## 10. Pola `AuditDiffViewer` & Akses PII (`/audit`)

Karena tabel `aud_audit_logs` bersifat **append-only / immutable**, antarmuka `/audit` difokuskan pada investigasi dan transparansi:

### A. Struktur `AuditDiffViewer` (Right Slide-Over Drawer `max-w-2xl`)
1. **Metadata Header:** `event_id` (copyable, `tabular-nums`), `timestamp` (WIB), `module` badge, `action` badge (merah untuk `OVERRIDE`, `DELETE_ATTEMPT`, `PII_VIEWED`), `actor_name` + `actor_role`, `platform`, dan `ip_address`.
2. **Alasan Perubahan (`reason`):** Kotak sorotan (`bg-amber-50 border-amber-200`) di atas diff untuk aksi *Swap Unit*, *Cancel*, atau *Emergency Override*.
3. **Side-by-Side JSON Diff:** Kolom kiri `Before Data` vs kolom kanan `After Data` (monospace + `tabular-nums`, nilai rahasia konektor/webhook selalu tampil `[REDACTED]`):
   * Field ditambah: latar `#ECFDF5` (prefix `+`).
   * Field dihapus: latar `#FEF2F2` (prefix `-`).
   * Field diubah: latar `#FFFBEB` (nilai lama $\rightarrow$ baru).
   * Default aktif: *toggle* **"Hanya Tampilkan Field Berubah"**.

### B. Pola Masking & Audit Akses PII (KTP / SIM External Driver)
* Secara default, nomor KTP/SIM dan foto dokumen `EXTERNAL_DRIVER` ditampilkan **tersamar (*masked*)** (contoh: `3204••••••••0001`).
* Tombol **"Lihat Data PII"** membuka konfirmasi singkat, memanggil `GET /api/v1/bookings/{id}/pii-access`, lalu membuka data asli (via *presigned URL* berumur pendek) sambil otomatis mencatat event **`PII_VIEWED`** ke `aud_audit_logs`.