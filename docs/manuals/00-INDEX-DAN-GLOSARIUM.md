# Pusat Dokumentasi & Glosarium Pool Station

**Versi Manual:** v2.8 (Selaras dengan Menu Aktual Web `apps/web`, Mobile `apps/mobile`, `docs/DESIGN.md` v2.7, `docs/SOP_FINAL_v2.7.md` & **[RELEASE_NOTES_v2.8.md](../RELEASE_NOTES_v2.8.md)**)

Selamat datang di panduan operasional resmi **Pool Station** — sistem manajemen peminjaman kendaraan (*Motor Pool*), penjadwalan supir, serah terima QR, perawatan armada, dan aset operasional (*Operational EAM*).

---

## 1. Daftar Isi Manual per Role

| File | Target Pengguna | Cakupan Utama |
| :--- | :--- | :--- |
| **[00-INDEX-DAN-GLOSARIUM.md](00-INDEX-DAN-GLOSARIUM.md)** | Semua Role | Peta menu aktual Web & Mobile, matriks hak akses, arti warna status, alur tiket, dan glosarium. |
| **[01-PANDUAN-USER-KARYAWAN.md](01-PANDUAN-USER-KARYAWAN.md)** | `USER` (Karyawan) | Pengajuan pinjam via Portal Web `/book` & Mobile, Fast-Track vs 2 Lapis, Pre-Check-Out, cetak PDF, pembatalan, lapor insiden. |
| **[02-PANDUAN-DRIVER.md](02-PANDUAN-DRIVER.md)** | `DRIVER` (Supir) | Mobile Supir (`Tugas`, `Jadwal`, `Biaya`, `Insiden`), 5 tahap SOP v2.7, GPS Watchdog 10 menit, tugas Non-Pool Direksi, klaim nota. |
| **[03-PANDUAN-SECURITY-POS-POOL.md](03-PANDUAN-SECURITY-POS-POOL.md)** | `SECURITY` (Pos Pool) | Mode Kiosk (`/board?kiosk=true`), Web `/handover`, Mobile `Gate QR` & `Opname QR`, SOP 3 langkah pos gerbang & serah kunci. |
| **[04-PANDUAN-APPROVER-ATASAN.md](04-PANDUAN-APPROVER-ATASAN.md)** | `APPROVER` (Atasan / Plt) | Web `/approvals` & Mobile `Approval`, kriteria Jalur Ketat 2 Lapis, persetujuan/penolakan, delegasi `Plt/Acting`. |
| **[05-PANDUAN-ADMIN-GA.md](05-PANDUAN-ADMIN-GA.md)** | `ADMIN_GA` (Pool Manager) | 7 grup menu Command Center, Dispatch, Swap Unit, Break-Glass Override, EAM/Opname, Issues/WO, TCO, dan Master Data. |
| **[06-PANDUAN-SUPER-ADMIN-IT.md](06-PANDUAN-SUPER-ADMIN-IT.md)** | `SUPER_ADMIN` (IT) | RBAC 3.5D Scopes, Custom Roles, Kiosk Tokens, Integration Hub (HRIS/ERP/WA/GPS), Webhooks, Custom Fields, dan Audit Log. |
| **[07-FAQ-DAN-TROUBLESHOOTING.md](07-FAQ-DAN-TROUBLESHOOTING.md)** | Semua Role | 20+ tanya jawab kendala lapangan, arti kode error, batas waktu SOP, dan jalur eskalasi GA/IT. |

> **Akses Cepat di Aplikasi:**
> - **Web:** Klik ikon **`?`** di kanan atas header untuk membuka *Contextual Help Drawer* sesuai halaman aktif, atau buka menu **`/help`** di bagian bawah sidebar.
> - **Mobile:** Ketuk ikon **`?`** di kanan atas AppBar atau pilih **Pusat Bantuan & Panduan** di menu profil.

---

## 2. Peta Menu Aktual Aplikasi Web (`apps/web`)

Sidebar memiliki 2 mode (**Ciut 72px** dan **Terbuka 252px**) dengan 7 grup navigasi:

1. **Command Center:** `/dashboard` (Dashboard), `/board` (Pool Board + `/board?kiosk=true`), `/map` (Live Fleet Map)
2. **Motor Pool & Penugasan:** `/bookings` (Bookings), `/approvals` (Approvals), `/handover` (Serah Terima QR), `/drivers/schedule` (Jadwal Supir)
3. **Armada & Aset:** `/assets` (Asset Register EAM & Opname QR), `/fleet` (Armada & Dokumen), `/tires` (Ban, Garansi & Lifecycle), `/vendors` (Vendor & Bengkel)
4. **Perawatan & Insiden:** `/issues` (Issue Triage), `/maintenance` (Work Orders & PM), `/parts` (Suku Cadang & PO ERP), `/incidents` (Insiden & E-TLE)
5. **BBM, Biaya & Analitik:** `/fuel` (BBM & E-Toll), `/expenses` (Biaya & TCO), `/smart-uploads` (AI OCR), `/reports` (Laporan Pre/Post-Flight & Analitik Eksekutif)
6. **Master Data:** `/master/pools`, `/master/employees`, `/master/policies`, `/master/inspection-templates`, `/master/references`
7. **Sistem & Integrasi:** `/settings/users`, `/settings/automations` (Workflow Automations), `/settings/integrations` (Konektor API & Object Storage Dinamis), `/settings/webhooks`, `/settings/custom-fields`, `/audit`

*Halaman tambahan & publik:* `/book` (Portal booking mandiri tanpa sidebar admin), `/m/pre-checkout/[token]` & `/m/post-checkin/[token]` (magic link pengalihan ke `/book`), `/master/fleet` (diakses dari `/fleet`), `/settings/rbac` (diakses dari `/settings/users`), `/bookings/[id]/print` (halaman cetak PDF), dan **`/help`** (Pusat Bantuan untuk semua role login).

---

## 3. Peta Tab Bawah Aktual Aplikasi Mobile (`apps/mobile`)

Tab ditampilkan otomatis mengikuti role dan izin efektif dari server (`/auth/me`):

| Role | Tab Bawah Utama |
| :--- | :--- |
| **`SUPER_ADMIN` / `ADMIN_GA`** | `Armada` (`/vehicles`), `Approval` (`/approval`), `QR Pool` (`/handover`), `Opname QR` (`/opname`), `Insiden` (`/incident`) |
| **`APPROVER`** | `Approval` (`/approval`), `Armada` (`/vehicles`), `Opname QR` (`/opname`) |
| **`SECURITY`** | `Gate QR` (`/handover`), `Opname QR` (`/opname`), `Armada` (`/vehicles`) |
| **`DRIVER`** | `Tugas` (`/driver`), `Jadwal` (`/driver/schedule`), `Biaya` (`/driver/expenses`), `Insiden` (`/incident`) |
| **`USER`** | `Armada` (`/vehicles`), `Insiden` (`/incident`) + tombol `+ Booking` di tab `Armada` |

---

## 4. Matriks Hak Akses Ringkas 6 Role

| Aktivitas Utama | `USER` | `DRIVER` | `SECURITY` | `APPROVER` | `ADMIN_GA` | `SUPER_ADMIN` |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| Ajukan booking (`/book` atau Mobile) | Ya | — | — | Ya | Ya | Ya |
| Pre-Check-Out & Post-Check-In kendaraan | Ya (`SELF`) | Ya (Mobile) | — | — | Ya | Ya |
| Approve/Tolak booking tim (Lapis 1) | — | — | — | Ya | Ya | Ya |
| GA Dispatch, Swap Unit & Override Darurat | — | — | — | — | Ya | Ya |
| Verifikasi QR Gerbang & Terima Kunci | — | — | Ya | — | Ya | Ya |
| Mode Kiosk Pool Board | — | — | Ya (Token) | — | Ya | Ya |
| Konfirmasi Tugas Supir & Klaim Biaya | — | Ya | — | — | — | — |
| Kelola Armada, PM, Issues, WO, EAM/Opname | — | — | Opname* | Opname* | Ya | Ya |
| Kelola User, RBAC, Integrasi, Webhook, Audit | — | — | — | — | Sebagian | Ya |

*\*Sesuai izin efektif (`opname:view` / `opname:execute`) yang diberikan administrator.*

---

## 5. Arti Warna & Status Resmi (`DESIGN.md` v2.7)

| Kategori / Warna | Token / Hex | Status Terkait | Makna Operasional |
| :--- | :--- | :--- | :--- |
| **Hijau (Available)** | `#16A34A` | `AVAILABLE`, `CHECKED_IN`, `COMPLETED`, `RESOLVED`, `OWNED`, `CONNECTED` | Unit sehat & siap dipakai, atau transaksi/serah kunci sudah tuntas. |
| **Biru (Booked / In-Use)** | `#2563EB` | `BOOKED`, `IN_USE`, `APPROVED`, `CHECKED_OUT`, `SCHEDULED`, `RENTED` | Slot terjadwal atau unit sedang berada di luar pool. |
| **Kuning/Amber (Due Soon)** | `#F59E0B` | `DUE_SOON`, `PENDING_APPROVAL`, `IN_PROGRESS`, `WAITING_PARTS`, `LEAVE`, `MEDIUM` | Perlu perhatian: menunggu persetujuan, pengerjaan bengkel, atau jatuh tempo dekat. |
| **Oranye (Maintenance)** | `#F97316` | `MAINTENANCE`, `OPEN`, `AUTO_RELEASED`, `HIGH`, `BREAKDOWN` | Unit diblokir bengkel / Issue prioritas tinggi / tiket rilis otomatis. |
| **Merah (Overdue / Alert)** | `#DC2626` | `OVERDUE`, `CRITICAL`, `REJECTED`, `EXIT_ZONE`, `AFTER_HOURS`, `FAILED`, `UNPAID` | Kondisi kritis: terlambat kembali, pelanggaran geofence, gagal kirim, atau ditolak. |
| **Abu Slate (Out of Service)** | `#64748B` | `OUT_OF_SERVICE`, `DRAFT`, `CANCELLED`, `CLOSED`, `OFF`, `RESIGNED` | Nonaktif sementara/permanen, dibatalkan, atau kontrak sewa berakhir. |
| **MEL `GO` (Hijau)** | `#16A34A` | `GO` | Hasil Post-Flight: unit layak jalan penuh & siap dipakai kembali (`AVAILABLE`). |
| **MEL `GO_WITH_DEFECT` (Amber)** | `#F59E0B` | `GO_WITH_DEFECT` | Unit tetap `AVAILABLE` namun otomatis menerbitkan tiket `ops_issues` (`MEDIUM`/`LOW`). |
| **MEL `NO_GO` (Merah)** | `#DC2626` | `NO_GO` | Unit **dikunci `MAINTENANCE`**, auto-tiket `CRITICAL`, tampil Garansi & Booking Terdampak 48 Jam. |

---

## 6. Alur Hidup Peminjaman End-to-End (SOP v2.7)

```text
Pengajuan (/book atau Mobile)
  └─> PENDING_APPROVAL
        ├─ Jalur Cepat (1 Lapis): Langsung ke GA
        └─ Jalur Ketat (2 Lapis): Atasan Langsung → GA
  └─> APPROVED (QR Gate Pass disiapkan)
  └─> Pre-Flight oleh Pengemudi (Open Defects Ack, Verifikasi WO, Checklist,
        5 Foto Kamera Terpandu + Watermark, Peta Kerusakan 2D, Pernyataan Kelayakan)
  └─> Pos Security Keluar (Verifikasi QR GP-BKG / GP-DRV + Serah Kunci/STNK/E-Toll)
        └─> CHECKED_OUT (GPS + Baterai/Mock Awareness aktif; SQLite Offline Queue siap)
  └─> Pos Security Masuk (Scan Stiker QR Kaca Mobil 3 detik)
        └─> RETURNED_AT_GATE (GPS Supir berhenti otomatis)
  └─> Post-Flight oleh Pengemudi (KM akhir, BBM, E-Toll, 5 Foto Berwatermark,
        Peta Kerusakan 2D, Status MEL: GO / GO_WITH_DEFECT / NO_GO + Quick Chips)
        *Bila HP mati total 0%: Admin GA / Security menjalankan Fallback Close di /reports*
  └─> Pos Security Terima Kunci (Batas 30 menit)
        └─> COMPLETED (Unit AVAILABLE, atau MAINTENANCE bila NO_GO)
```

---

## 7. Glosarium Istilah

- **Anti-Bentrok 3 Arah:** Validasi otomatis sistem agar tidak terjadi tumpang tindih jadwal pada (1) unit kendaraan + *buffer time*, (2) jadwal servis/*Work Order*, dan (3) *shift*/cuti supir HRIS.
- **Anti-Pencil-Whipping:** Pengukuran durasi pengisian Pre-Flight (`preflight_duration_sec`) beserta pernyataan kelayakan jalan. Pengisian kurang dari **20 detik** otomatis ditandai `Cek <20d` di `/reports`.
- **Auto-Draft SQLite & Offline Queue:** Penyimpanan lokal otomatis (`pool_station_offline.db` v2) di Mobile yang mengamankan isian wizard, foto lokal, serta antrean sinkronisasi 2-tahap (`Idempotency-Key`) saat *blank spot* sinyal atau HP mendadak mati baterai.
- **Battery Resilience & Fallback Close:** Pemantauan level baterai & status charging pada telemetri perjalanan (flag *Low-Battery* bila sinyal putus di `<= 10%`), ditambah mekanisme **Tutup Darurat (`Fallback Close`)** oleh Admin GA / Security jika HP supir mati total 0%.
- **Driver Fatigue Guard:** Indikator keselamatan yang menandai supir bila akumulasi jam tugas 24 jam terakhir **`> 10` jam** atau jeda istirahat **`< 8` jam**.
- **Guided Camera (Anti-Galeri) & Watermark:** Kamera inspeksi khusus Pre/Post-Flight yang dikunci ke `ImageSource.camera` dengan bingkai panduan 5 sudut dan *burn-in watermark* (plat nomor, sudut, waktu WIB, koordinat GPS).
- **MEL (*Minimum Equipment List*):** Penetapan kelaikan pasca-perjalanan (`GO`, `GO_WITH_DEFECT`, `NO_GO`) yang otomatis membuat tiket `ops_issues` dan mengunci unit ke `MAINTENANCE` bila `NO_GO`.
- **Object Storage Dinamis & Signed Media URL:** Pengaturan penyimpanan media *hot-swap* tanpa restart di `/settings/integrations` (MinIO, RustFS, GCS, AWS S3, Cloudflare R2, Local Disk) dengan akses berbatas waktu melalui HMAC Signed URL.
- **Odometer & Fuel Anomaly Guard:** Deteksi otomatis odometer mundur (`ODOMETER_ROLLBACK`), konsumsi BBM tidak wajar (`UNREALISTIC_CONSUMPTION`), serta bon di luar jam trip aktif (`RECEIPT_OUTSIDE_TRIP_WINDOW`).
- **Peta Kerusakan Bodi 2D:** Siluet kendaraan interaktif (`CarDamagePinPad` di Mobile & `CarDamageMapSvg` di Web) yang menampilkan pin lama abu-abu dan pin temuan baru merah.
- **Break-Glass / Override Darurat:** Hak khusus `ADMIN_GA` / `SUPER_ADMIN` untuk menerbitkan booking darurat atau mengganti unit dengan wajib mengisi alasan yang tercatat permanen di Audit Log.
- **Buffer Time:** Jeda waktu pengaman sebelum/sesudah peminjaman (diatur di `/master/policies`, tampil sebagai area arsir diagonal di `/board`).
- **EAM (Enterprise Asset Management):** Pencatatan aset operasional perusahaan (`ast_assets`) termasuk kendaraan, mesin, IT device, dan perlengkapan serta Stock Opname QR.
- **E-TLE:** Tilang elektronik dari kepolisian yang dapat ditelusuri penanggung jawabnya berdasarkan waktu kejadian (`violation_at`) pada menu `/incidents`.
- **Gate Pass QR:** Kode QR tiket peminjaman yang digunakan Pos Security untuk memvalidasi keberangkatan unit.
- **Grace Time Pre-Check-Out:** Batas waktu paling awal pengemudi boleh membuka formulir Pre-Check-Out sebelum jadwal berangkat (default 60 menit).
- **Issue Triage:** Antrean temuan kerusakan/keluhan awal (`/issues`) sebelum digabungkan atau dikonversi menjadi *Work Order* bengkel (`/maintenance`).
- **Kiosk Device Token:** Token khusus *read-only* terikat ke satu *pool* untuk layar monitor Pos Security (`/board?kiosk=true`), terpisah dari akun login admin.
- **Own Risk:** Biaya risiko sendiri saat pengajuan klaim asuransi kecelakaan.
- **Plt / Acting (Delegasi):** Pelimpahan sementara wewenang approval dari atasan ke pejabat pengganti dalam rentang tanggal tertentu.
- **RBAC 3.5D:** Kendali akses berbasis *Role* + *Permission* + *Data Scope* (*Pool*, *Department*, *Ownership*) + *Explicit Deny* dan *Extra Allow*.
- **Swap Unit:** Pemindahan alokasi kendaraan pada booking yang sudah berjalan/disetujui tanpa membatalkan tiket peminjam.
- **True TCO:** Total biaya kepemilikan/operasional armada (penyusutan atau biaya sewa + BBM + E-Toll + servis/parts + insiden/tilang).
- **UU PDP:** Undang-Undang Pelindungan Data Pribadi; melandasi enkripsi, pembatasan akses teraudit (`PII_VIEWED`), dan *Digital Waiver* untuk data KTP/SIM `EXTERNAL_DRIVER`.
- **Watchdog GPS 10 Menit:** Mekanisme pemantauan yang mencatat pelanggaran kepatuhan jika sinyal GPS HP supir mati ≥ 10 menit saat status perjalanan `CHECKED_OUT`.
