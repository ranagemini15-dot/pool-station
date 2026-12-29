# Panduan Pemakaian — Security / Pos Pool (`SECURITY`)

**Platform Utama:** Mode Kiosk Web (**`/board?kiosk=true`**), Web **`/handover`**, & Aplikasi Mobile (**`Gate QR`**, **`Opname QR`**, **`Armada`**)  
**Kembali ke:** [Indeks & Glosarium](00-INDEX-DAN-GLOSARIUM.md)

---

## 1. Peran Pos Security dalam SOP v2.7

Di Pool Station, lemari **kunci fisik, STNK asli, dan kartu E-Toll** berada di bawah pengawasan **Pos Security (`SECURITY_POST`)**. Tugas utama Anda meliputi:
1. Memantau status pergerakan armada pada layar **Mode Kiosk** di pos jaga.
2. Memvalidasi **QR Gate Pass** saat kendaraan keluar pool dan menyerahkan kunci/STNK/E-Toll.
3. Memindai **stiker QR permanen kendaraan** saat unit kembali ke gerbang (proses 3 detik).
4. Menerima kembali kunci fisik/STNK/E-Toll dalam batas waktu **30 menit** setelah unit masuk gerbang.
5. Membantu verifikasi fisik saat **Stock Opname QR** (bila izin `opname:execute` aktif).

---

## 2. Menggunakan Layar Monitor Mode Kiosk (`/board?kiosk=true`)

- Layar monitor Pos Security berjalan menggunakan **Kiosk Device Token** (*read-only*, terpisah dari akun login admin) yang diterbitkan oleh IT/Super Admin di `/settings/users`.
- Mode Kiosk tidak memiliki sidebar dan menampilkan **3 kolom besar kontras tinggi**:
  - **Di Pool:** Unit yang tersedia & siap dipakai.
  - **Sedang Di Luar:** Unit yang sedang berjalan (termasuk penanda terlambat/overdue).
  - **Di Bengkel:** Unit berstatus `MAINTENANCE` atau tidak layak jalan.
- Layar memperbarui data otomatis setiap 30 detik. Jika layar menampilkan pesan token kedaluwarsa/dicabut, laporkan ke **IT / Super Admin** untuk penerbitan token baru.

---

## 3. SOP 3 Langkah Pos Gerbang (Web `/handover` & Mobile `Gate QR`)

Pada Web **`/handover`**, gunakan panel **Verifikasi QR Dokumen** (`SecurityQrVerifyPanel`) dan **Konsol Pos Security SOP v2.7** (`SecurityGateSopConsole`). Pada Mobile tab **`Gate QR`**, gunakan kartu **`SecuritySopGateCard`** dan **`SecurityQrVerifyCard`**.

### Langkah 1 — Keberangkatan (`Keluar + Kunci`)
1. Minta pengemudi menunjukkan **QR Gate Pass** (**`GP-BKG-...`** untuk unit pool atau **`GP-DRV-...`** untuk tugas Direksi/non-pool di layar HP atau cetak *Thermal 80mm*) atau **Surat Jalan**.
2. Pindai atau masukkan kode QR pada panel **Verifikasi QR Dokumen**.
3. Pastikan hasil verifikasi berwarna hijau (**`SAH`**) — jika muncul merah (**`DITOLAK`**), tahan kendaraan dan hubungi Admin GA.
4. **Khusus `EXTERNAL_DRIVER`:** Perhatikan banner peringatan — wajib cocokkan **KTP & SIM asli** pengemudi dengan data yang tertera pada tiket.
5. Pastikan pengemudi sudah menyelesaikan **Pre-Flight** (5 foto berwatermark & pernyataan kelayakan jalan).
6. Centang konfirmasi penyerahan **Kunci Utama + STNK + Kartu E-Toll**, lalu klik/ketuk **`Konfirmasi Keluar`** → jam resmi mobil keluar pool tercatat & status berubah menjadi **`CHECKED_OUT`**.

### Langkah 2 — Kedatangan Gerbang (`Masuk — QR Mobil`, ~3 Detik)
1. Begitu kendaraan tiba di gerbang masuk, pilih tab/aksi **`Masuk (QR Mobil)`**.
2. Pindai **stiker QR permanen** yang tertempel di kaca dalam / gantungan kunci kendaraan (`flt_vehicles.qr_code`).
3. Simpan → status otomatis berubah menjadi **`RETURNED_AT_GATE`** dan **pelacakan GPS HP supir berhenti otomatis**.

### Langkah 3 — Penerimaan Kunci Fisik (`Terima Kunci`, Batas < 30 Menit)
1. Setelah pengemudi memarkir kendaraan dan menyelesaikan **Post-Check-In**, pengemudi menyerahkan kembali kelengkapan fisik ke pos.
2. Pada daftar antrean **`Terima Kunci`**, pilih kendaraan terkait.
3. Periksa secara fisik dan centang ketiga item:
   - **Kunci Utama** (tidak rusak/hilang).
   - **STNK Asli** (sesuai plat nomor).
   - **Kartu E-Toll / BBM** (sesuai unit).
4. Klik/ketuk **`Konfirmasi Terima Kunci`** → status menjadi **`COMPLETED`** dan unit kembali **`AVAILABLE`**.

> **Alarm Keterlambatan 30 Menit:** Jika kunci fisik belum diserahkan lebih dari 30 menit setelah Langkah 2 (`RETURNED_AT_GATE`), sistem memicu catatan pelanggaran kepatuhan. Segera hubungi pengemudi atau Admin GA.

---

## 4. Stock Opname QR (Mobile Tab `Opname QR`)

Jika Anda memiliki akses **`Opname QR`** (`/opname`):
1. Pilih sesi opname aktif yang dibuat Admin GA.
2. Pindai / masukkan kode QR aset fisik yang terparkir di pool (kendaraan atau perlengkapan operasional).
3. Catat status keberadaan (`FOUND` / `MISSING`), kondisi fisik, dan simpan.

---

## 5. Penanganan Situasi Khusus di Gerbang & Fallback Close

- **HP Supir Mati Total (0% Baterai) Saat Kembali:** Buka Web **`/reports`**, pilih perjalanan terkait untuk membuka **Trip Dossier Drawer**, lalu klik **`Tutup Darurat (Fallback Close)`**. Wajib isi **alasan darurat**, odometer/BBM aktual bila terbaca, catatan, dan status MEL (`GO` / `GO_WITH_DEFECT` / `NO_GO`). Aksi tercatat permanen di Audit Log.
- **Tiket Belum Disetujui / Sudah `AUTO_RELEASED` / `CANCELLED`:** Jangan serahkan kunci. Arahkan peminjam untuk menghubungi **Admin GA**.
- **Pengemudi Memaksa Keluar Kondisi Darurat:** Minta persetujuan **Admin GA** untuk membuat tiket *Break-Glass Emergency* di sistem sebelum palang dibuka.
- **Layar Verifikasi QR Tidak Terhubung / API Offline:** Periksa indikator awan koneksi di kanan atas Web (atau indikator sync Mobile). Catat manual plat nomor, nama pengemudi, jam keluar/masuk, KM, dan foto kunci, lalu segera lapor ke IT/GA untuk rekonsiliasi.
