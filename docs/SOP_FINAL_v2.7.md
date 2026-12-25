# SOP Final v2.7 — Alur Peminjaman, Pos Security, GPS Supir & Landing Page Booking (`/book`)

## 1. Keputusan Operasional Terkunci
1. **Landing Page Web `/book` & WA Bot:** Portal web memiliki URL tetap `/book` (mobile-first tanpa sidebar admin) untuk pengajuan peminjaman & cek status oleh seluruh karyawan tanpa wajib install aplikasi. WA Bot (Evolution API) berfungsi sebagai jalur pintas kirim link & notifikasi transaksi (bukan *single point of failure*).
2. **Routing Approval Berbasis Risiko:**
   - **Jalur Cepat (1 Lapis — Langsung GA):** Dinas `OPERASIONAL` dalam kota, hari kerja, durasi ≤ 1 hari kerja (`fast_track_max_hours = 12`), riwayat kepatuhan GPS bersih.
   - **Jalur Ketat (2 Lapis — Atasan Langsung → GA):** Luar kota (`is_out_of_town = true`), durasi > 1 hari / menginap, akhir pekan/hari libur, `PRIBADI`, `EXTERNAL_DRIVER`, atau pelanggaran GPS ≥ ambang batas 90 hari.
3. **Cek Kondisi Awal (*Pre-Check-Out*) ke Pengemudi Aktual:**
   - `INTERNAL_DRIVER` → Aplikasi Mobile Flutter Supir.
   - `SELF` / `EXTERNAL_DRIVER` → Signed Web Link Checklist (`/m/pre-checkout/[token]`).
   - Wajib odometer, BBM, saldo E-Toll, checklist dinamis, dan foto kamera langsung sebelum QR Gate Pass aktif.
4. **Serah Terima Keluar & Kunci di Pos Security:** Lemari kunci fisik, STNK, dan kartu E-Toll berada di **Pos Security** (`SECURITY_POST`). Scan QR Gate Pass + serah kunci → status `CHECKED_OUT`.
5. **Pelacakan GPS & Watchdog 10 Menit:**
   - `INTERNAL_DRIVER`: Wajib aktif di HP operasional supir (`MOBILE_GPS`) sejak `CHECKED_OUT` hingga masuk gerbang. Mati ≥ 10 menit tanpa *backfill* rute → peringatan & masuk `aud_user_compliance_logs`.
   - `SELF` / `EXTERNAL_DRIVER`: Pelacakan latar belakang dimatikan sementara (`gps_tracking_required_self_drive = FALSE`) hingga *hardware* GPS tracker terpasang (`flt_vehicle_tracker_config.has_hardware_gps = TRUE`).
6. **Kembali ke Pool (Anti-Macet & Kontrol Kunci):**
   - Gerbang (3 detik): Security scan **Stiker QR permanen di kaca dalam / gantungan kunci** (`flt_vehicles.qr_code`) → `RETURNED_AT_GATE` & GPS Supir otomatis berhenti.
   - Parkiran: Pengemudi isi KM akhir, BBM akhir, saldo E-Toll, foto kondisi akhir, & opsi *Lapor Issue*.
   - Pos Security: Serah kunci/STNK/E-Toll → petugas klik konfirmasi terima kunci → `COMPLETED` & unit kembali `AVAILABLE` (alarm pengingat jika > 30 menit belum selesai).
