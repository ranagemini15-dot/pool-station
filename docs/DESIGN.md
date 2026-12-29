# Pool Station — Design System Specification (`DESIGN.md`)

**Versi:** v2.7 — MedServ Deep Teal Enterprise Edition (Selaras dengan `docs/PRD_POOL_STATION_FINAL.md` v2.6 & 43 tabel DB)
**Cakupan:** Web Command Center & Mode Kiosk (`apps/web`) serta Aplikasi Mobile Multi-Role (`apps/mobile`).

Dokumen ini menjadi satu-satunya acuan visual resmi Pool Station dengan pendekatan **Clean Clinical-Precision Enterprise ERP** (mengadaptasi arsitektur modular *MedServ* dan kepadatan operasional *Fleetio*): keterbacaan tinggi di bawah tekanan operasional, kontras status armada tegas, dan nol *AI slop*.

---

## 1. Visual Direction & Aturan Anti-Slop

* **Karakter Visual:** Kanvas terang bersih (`#F6F9FA`) dengan permukaan putih (`#FFFFFF`), border tipis `1px` (`#E2ECEF`), aksen primer **Deep Teal (`#0E7C86`)**, serta *active state* **Ice Teal (`#E8F5F7`)** agar mata tidak lelah saat memantau operasional panjang.
* **Target Pengguna:** `SUPER_ADMIN`, `ADMIN_GA`, `APPROVER`, `SECURITY`, `DRIVER`, dan `USER` (RBAC 3 Dimensi: *Role + Permission + Data Scope*).
* **Larangan Tegas (Anti-Slop):**
  1. Dilarang menggunakan gradien ungu/biru generik AI, efek *glassmorphism* berlebihan, atau *drop-shadow* gelap tebal.
  2. Dilarang menulis *hardcoded hex color* di halaman fitur. Seluruh warna wajib bersumber dari `apps/web/src/theme/tokens.ts` (Web) dan `apps/mobile/lib/core/theme/app_tokens.dart` (Mobile).
  3. Dilarang menampilkan teks pemasaran (*marketing fluff*) pada *empty state*, header, maupun modal.
  4. Dilarang menaruh elemen *debug* (`DevRoleSwitcher`, `Tenant UUID`, *API raw URL*) langsung di permukaan workspace—wajib ditempatkan di dalam **User Profile Popover**.

---

## 2. Design Tokens (Sumber Tunggal `tokens.ts` & `app_tokens.dart`)

### A. Brand & Surface Tokens

| Token | Nilai Hex | Penggunaan Wajib |
| --- | --- | --- |
| `brand.primary` | `#0E7C86` | Tombol CTA utama, Deep Teal Hero Banner, panel detail kiri, ikon aktif saat sidebar ciut, garis bawah tab aktif, *header* mobile |
| `brand.primaryHover` | `#0B666F` | State hover/pressed tombol CTA primer |
| `brand.primaryTint` | `#E8F5F7` | Latar item menu aktif di sidebar terbuka, lingkaran ikon modal konfirmasi, badge info |
| `brand.decline` | `#E04F26` | Border & teks tombol `Tolak` / `Decline` (*outline*) pada kartu approval & triage |
| `surface.canvas` | `#F6F9FA` | Latar utama halaman workspace |
| `surface.card` | `#FFFFFF` | Kartu, sidebar, tabel utama, modal, dan drawer |
| `surface.subtle` | `#F8FAFB` | Header tabel, kotak catatan internal, slot waktu terpakai (*muted*) |
| `border.default` | `#E2ECEF` | Border `1px` kartu, input, pemisah header/footer, dan garis tabel |
| `text.primary` | `#0F172A` | Judul halaman, plat nomor, nama karyawan, nilai utama |
| `text.secondary` | `#475569` | Label tabel, metadata sekunder, keterangan waktu |
| `text.muted` | `#94A3B8` | *Inline count* judul (`48 unit`), placeholder input, timestamp pembaruan |
| `tooltip.dark` | `#111827` | Tooltip grafik tren (teks `#FFFFFF`) |

### B. Semantic Status Tokens (Terpisah Tegas dari Brand Teal)

* `AVAILABLE` / Sehat: `#16A34A` (soft `#ECFDF5`)
* `BOOKED` / `IN_USE`: `#2563EB` (soft `#EFF6FF`)
* `DUE_SOON`: `#F59E0B` (soft `#FFFBEB`)
* `MAINTENANCE`: `#F97316` (soft `#FFF7ED`)
* `OVERDUE` / `CRITICAL`: `#DC2626` (soft `#FEF2F2`)
* `OUT_OF_SERVICE`: `#64748B` (soft `#F1F5F7`)

### C. Tipografi, Radius & Elevasi

* **Heading & Angka KPI:** `Plus Jakarta Sans` (600–700).
* **Body, Tabel & Form:** `Inter` (400–600).
* **Data Numerik:** Wajib kelas `tabular-nums` pada seluruh plat nomor, odometer KM, jam jadwal, latensi, dan nominal Rupiah.
* **Radius:** Kartu & modal `12px` (`rounded-xl`), tombol/input/tab `8px` (`rounded-lg`), status pill `9999px` (`rounded-full`).

---

## 3. Arsitektur Shell & Navigasi 6 Grup Berbasis Alur Proses (`nav-config.ts` + `AppShell.tsx`)

* **Satu Sumber Kebenaran Navigasi (`apps/web/src/lib/nav-config.ts`):**
  * Memuat 6 grup yang dibagi menjadi **Zona Operasional Harian** *(1. Pantau Harian, 2. Pemesanan & Perjalanan, 3. Biaya & Laporan, 4. Perawatan & Insiden)* dan **Zona Data Master & Pengaturan** *(5. Armada & Master Data, 6. Pengaturan Sistem)*.
  * Grup berurutan (Grup 2 & Grup 4) menampilkan penanda nomor langkah (`1`–`4`, `tabular-nums`) langsung di sidebar agar urutan proses jelas tanpa menambah *step bar* di kanvas halaman.
* **Sidebar Dual-Mode (`sticky top-14 h-[calc(100vh-3.5rem)]`):**
  * Mode terbuka (`252px`, **default desktop**): tombol `Sembunyikan sidebar` ber-border tipis, **Smart Accordion** (grup Operasional terbuka otomatis, grup Administrasi terlipat otomatis dan auto-open saat halaman di dalamnya aktif), menu aktif berlatar **Ice Teal (`#E8F5F7`)** teks `#0E7C86`, badge counter halus untuk Approvals, Banding Supir, & Issues.
  * Mode ciut (`72px`): **6 ikon sinkron 1-ke-1** dengan 6 grup mode terbuka, pemisah garis tipis antara Zona Operasional dan Administrasi, serta flyout hover dengan urutan item dan badge yang identik.
* **Top Bar (`h-14`):** Breadcrumb otomatis di kiri; kanan berisi ikon cloud status API, pill **Pencarian Cepat berbasis Intent (`Ctrl+K`)** yang mencocokkan nama menu, deskripsi, dan kata kunci tugas (`gps`, `tangki`, `bon`, `banding`, `minio`, `tco`), bantuan kontekstual (`?`), Pool Scope Popover, Alert Center, User Profile Popover, dan 1 tombol CTA utama (`+ Booking`).

---

## 4. Pola Layar & Komponen Reusable Wajib

* **List & Table (`FilterToolbar` + `DataTable`):** Judul + *inline count*, bar pencarian, tombol *outline* Deep Teal (`Kolom`, `Filter`), 1 CTA solid Deep Teal, serta *elevated row hover*.
* **Kanban Action Queue (`ActionQueueCard`):** Header tanggal/jam, ID Deep Teal clickable, pasangan tombol `Tolak` (*outline* `#E04F26`) + `Setujui` (*solid* `#0E7C86`).
* **Detail Entitas (`EntityHeroBanner`):** Banner solid Deep Teal (`#0E7C86`), 2 kartu putih menumpang (`-mt-9`), tab bergaris bawah Deep Teal (`2px`), KPI tiles berwarna semantik, dan tooltip grafik gelap (`#111827`).
* **Mode Kiosk (`/board?kiosk=true`):** Tanpa sidebar, header solid Deep Teal `#0E7C86`, 3 kolom kontras tinggi, font besar (min `16px`, plat `24px`), berjalan dengan Kiosk Device Token *read-only*.
* **Mobile (`apps/mobile`):** Token identik di `lib/core/theme/app_tokens.dart`, header Deep Teal, kartu *overlapping* trip aktif, pemilih slot waktu, `ChecklistItemTile` (`×` / `✓`), dan modal konfirmasi ber-ikon lingkaran Ice Teal.
