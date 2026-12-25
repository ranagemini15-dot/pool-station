# Panduan Pemakaian — Driver / Supir (`DRIVER`)

**Platform Utama:** Aplikasi Mobile (`apps/mobile`) — Tab **`Tugas`**, **`Jadwal`**, **`Biaya`**, **`Insiden`**  
**Kembali ke:** [Indeks & Glosarium](00-INDEX-DAN-GLOSARIUM.md)

---

## 1. Navigasi Utama Supir di Mobile

Setelah login sebagai `DRIVER`, Anda melihat 4 tab bawah:
1. **`Tugas` (`/driver`):** Pusat penugasan aktif (Booking Pool & Tugas Non-Pool/Direksi), status pelacakan GPS, lonceng notifikasi, dan banner kepatuhan GPS 90 hari.
2. **`Jadwal` (`/driver/schedule`):** Timeline gabungan **Booking Pool**, **Penugasan Direksi/Non-Pool**, dan **Jadwal Shift/Cuti HRIS** dengan filter `ALL`, `POOL`, `ASSIGNMENT`, `HRIS`.
3. **`Biaya` (`/driver/expenses`):** Pencatatan & unggah foto nota pengeluaran (BBM, E-Toll, Parkir, Cuci, Tambal Ban, Makan, Denda, Lainnya).
4. **`Insiden` (`/incident`):** Formulir pelaporan cepat kecelakaan, mogok, atau kerusakan kendaraan.

---

## 2. Konfirmasi Tugas Baru & Banding (*Ack / Appeal*)

Setiap kali Anda ditugaskan oleh GA (baik perjalanan Pool maupun Non-Pool/Direksi):
1. Aplikasi menampilkan kartu **Menunggu Konfirmasi** (lengkap dengan notifikasi & getaran).
2. Periksa tanggal, jam, lokasi jemput/tujuan, dan nama penumpang.
3. Pilih salah satu tindakan:
   - **`Konfirmasi Terima`:** Menyatakan Anda siap menjalankan tugas. Status berubah menjadi **`TERJADWALKAN`** dan **otomatis terkunci** di Web Admin GA (`/board` & `/drivers/schedule`) agar tidak tergeser sembarangan. Tombol *Mulai Tugas* **belum aktif sebelum tanggal jadwal (Hari-H) tiba**.
   - **`Banding`:** Jika bentrok jadwal, kondisi sakit, atau kendala darurat. Pilih kategori alasan (`LEAVE_PLAN`, `OTHER_TASK`, `HEALTH`, `PERSONAL_URGENT`, `OTHER`) dan isi penjelasan **minimal 5 karakter**. Banding langsung masuk ke tab **`Banding Supir`** milik Admin GA (`/drivers/schedule?tab=appeals`) untuk disetujui (pengalihan supir pengganti) atau ditolak (Anda diminta tetap bertugas).

---

## 3. Alur 5 Tahap Perjalanan Pool (SOP v2.7)

Pada tab **`Tugas`**, setiap tiket perjalanan menampilkan progres 5 tahap:

### Tahap 1 — `Persiapan` (*Mulai Tugas — Ceklist Kesiapan Kendaraan*)
- Sebelum tanggal jadwal tiba, tombol terkunci dengan status **`TERJADWALKAN · [Tanggal]`**.
- Begitu **Hari-H tanggal jadwal bertemu** (dan tugas sudah dikonfirmasi terima; atau segera terbuka untuk penugasan *Break-Glass* darurat), status otomatis berubah menjadi siap jalan dan tombol **`Mulai Tugas — Ceklist Kesiapan Kendaraan`** aktif.
- Isi urutan ceklist:
  1. **Odometer awal (KM)**, **saldo awal kartu E-Toll**, dan **level BBM (%)**.
  2. **Checklist kesiapan kendaraan** (pastikan semua item fisik dicek sungguhan).
  3. **Foto kamera langsung 4 sisi kendaraan** (depan, belakang, kiri, kanan; minimal 1 foto untuk *Break-Glass*).
- Setelah menekan **`Selesai Ceklist & Terbitkan QR Security`**, dialog **QR Gate Pass** langsung terbuka otomatis untuk di-scan oleh Pos Security.

### Tahap 2 — `Pos Keluar`
- Tunjukkan **QR Gate Pass** (atau **Surat Jalan PDF**) kepada petugas Pos Security.
- Terima **kunci utama, STNK asli, dan kartu E-Toll**.
- Begitu Security menekan konfirmasi keluar, status berubah menjadi **`CHECKED_OUT`** dan kendaraan resmi jalan.

### Tahap 3 — `Jalan` (*Timer Perjalanan Persisten & GPS Watchdog 10 Menit*)
- **Timer Perjalanan Live** (`HH:MM:SS` atau `X hari HH:MM:SS` untuk perjalanan multi-hari) mulai berjalan otomatis dan **disimpan secara persisten** di perangkat Anda.
- Walaupun aplikasi **ditutup (*close/kill*)** selama perjalanan berjam-jam atau berhari-hari, saat aplikasi dibuka kembali banner **`PERJALANAN SEDANG BERJALAN`** tetap tampil dengan durasi yang terus berjalan akurat, dan **GPS Foreground** langsung dipulihkan otomatis.
- **Aturan Kritis:**
  - Jangan mematikan GPS/Lokasi atau mode hemat daya ekstrem selama perjalanan dinas.
  - Jika sinyal internet hilang sementara (misal di basement/pegunungan), aplikasi menyimpan hingga **300 titik koordinat** di antrean offline dan mengirimkannya otomatis (*backfill*) saat sinyal kembali.
  - Jika GPS mati **≥ 10 menit** tanpa *backfill* rute, sistem otomatis mencatat pelanggaran di **Log Kepatuhan 90 Hari** (`aud_user_compliance_logs`).
- Anda dapat mencatat pengeluaran BBM/E-Toll di tengah perjalanan langsung lewat tombol pintas **`BBM/Tol`**.

### Tahap 4 — `Pos Masuk` (*Check-In & Timer Berhenti*)
- Setibanya di gerbang pool, berhenti sejenak agar petugas Security memindai **stiker QR permanen mobil**.
- Status berubah menjadi **`RETURNED_AT_GATE`**, **timer perjalanan otomatis berhenti** (menampilkan total durasi perjalanan), dan **pelacakan GPS berhenti otomatis** (privasi Anda terjaga setelah tugas selesai).

### Tahap 5 — `Selesai` (*Post-Check-In & Batas 30 Menit*)
- Parkirkan mobil, lalu segera isi formulir **Post-Check-In**:
  - **KM akhir** (tidak boleh lebih kecil dari KM awal).
  - **Level BBM akhir** dan **saldo akhir kartu E-Toll**.
  - **Foto kondisi akhir 4 sisi**.
  - Centang **`Laporkan Kerusakan / Issue Unit`** jika menemukan lampu mati, ban kempes, goresan baru, atau suara mesin tidak wajar (tandai *Unsafe to Drive* bila berbahaya dikendarai).
- Serahkan **kunci fisik, STNK, dan kartu E-Toll** ke Pos Security **maksimal 30 menit** setelah masuk gerbang agar alarm keterlambatan tidak menyala.

---

## 4. Menjalankan Tugas Non-Pool / Direksi

Penugasan antar-jemput tanpa peminjaman kendaraan pool muncul di bagian khusus di tab **`Tugas`** dan **`Jadwal`**:
1. Lakukan **`Konfirmasi Terima`** (atau **`Banding`** jika berhalangan). Status berubah menjadi **`TERJADWALKAN · TERKUNCI`**.
2. Pada **Hari-H** tanggal jadwal, ketuk **`Mulai Tugas`** → centang **ceklist kesiapan singkat** (SIM aktif & fit, kesiapan kendaraan, titik jemput) → status menjadi `IN_PROGRESS` dan **timer perjalanan persisten** berjalan walau aplikasi ditutup.
3. Setelah selesai, ketuk **`Check-In / Selesai Tugas`** (`COMPLETED`) untuk menghentikan timer.

---

## 5. Mencatat Biaya & Unggah Struk (`/driver/expenses`)

1. Buka tab **`Biaya`** → ketuk tombol tambah pengeluaran.
2. Hubungkan transaksi dengan **Booking Pool** atau **Tugas Direksi** terkait.
3. Pilih kategori: `FUEL` (BBM), `ETOLL`, `TIRE_REPAIR` (Tambal Ban), `PARKING`, `WASH`, `MEAL`, `FINE`, atau `OTHER`.
4. Masukkan nominal Rupiah sesuai nota dan **wajib unggah foto struk yang jelas terbaca** (kamera atau galeri).
5. Ketuk simpan. Nota akan tampil di riwayat lengkap dengan status verifikasi.

---

## 6. Klarifikasi Pelanggaran GPS (Riwayat 90 Hari)

Jika banner peringatan kepatuhan GPS muncul di bagian atas tab **`Tugas`**:
1. Ketuk **`Klarifikasi`**.
2. Jelaskan penyebab teknis (contoh: *basement RS*, HP *low-battery*, atau gangguan sinyal operator).
3. Admin GA akan meninjau klarifikasi Anda. Perhatikan bahwa akumulasi pelanggaran tanpa klarifikasi yang sah dapat mengalihkan pengajuan berikutnya ke **Jalur Ketat 2 Lapis**.
