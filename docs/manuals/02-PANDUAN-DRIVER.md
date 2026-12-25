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

Setiap kali Anda ditugaskan oleh GA (baik perjalanan Pool maupun Non-Pool Direksi):
1. Aplikasi menampilkan kartu **Menunggu Konfirmasi** (lengkap dengan notifikasi & getaran).
2. Periksa tanggal, jam, lokasi jemput/tujuan, dan nama penumpang.
3. Pilih salah satu tindakan:
   - **`Konfirmasi Terima`:** Menyatakan Anda siap menjalankan tugas sesuai jadwal.
   - **`Banding`:** Jika bentrok jadwal, kondisi sakit, atau kendala darurat. Pilih kategori alasan dan isi penjelasan **minimal 5 karakter**. GA akan menerima pemberitahuan untuk mencari supir pengganti.

---

## 3. Alur 5 Tahap Perjalanan Pool (SOP v2.7)

Pada tab **`Tugas`**, setiap tiket perjalanan menampilkan progres 5 tahap:

### Tahap 1 — `Persiapan` (*Pre-Check-Out*)
- Formulir Pre-Check-Out terbuka sesuai **Grace Time** (default 60 menit sebelum jam berangkat; khusus penugasan *Break-Glass* darurat langsung terbuka).
- Isi wajib:
  - **Odometer awal (KM)** sesuai angka di dashboard mobil.
  - **Saldo awal kartu E-Toll** dan **level BBM (%)**.
  - **Checklist inspeksi dinamis** (pastikan semua item fisik dicek sungguhan).
  - **Foto kamera langsung 4 sisi kendaraan** (depan, belakang, kiri, kanan; minimal 1 foto untuk *Break-Glass*).
- Setelah tersimpan, tombol **QR Gate Pass** menjadi aktif.

### Tahap 2 — `Pos Keluar`
- Tunjukkan **QR Gate Pass** (atau **Surat Jalan PDF**) kepada petugas Pos Security.
- Terima **kunci utama, STNK asli, dan kartu E-Toll**.
- Begitu Security menekan konfirmasi keluar, status berubah menjadi **`CHECKED_OUT`**.

### Tahap 3 — `Jalan` (*On-Trip & GPS Watchdog 10 Menit*)
- **GPS Foreground** di HP operasional Anda **otomatis aktif** begitu status `CHECKED_OUT`.
- **Aturan Kritis:**
  - Jangan mematikan GPS/Lokasi, mode hemat daya ekstrem, atau menutup paksa aplikasi selama perjalanan dinas.
  - Jika sinyal internet hilang sementara (misal di basement/pegunungan), aplikasi menyimpan hingga **300 titik koordinat** di antrean offline dan mengirimkannya otomatis (*backfill*) saat sinyal kembali.
  - Jika GPS mati **≥ 10 menit** tanpa *backfill* rute, sistem otomatis mencatat pelanggaran di **Log Kepatuhan 90 Hari** (`aud_user_compliance_logs`).
- Anda dapat mencatat pengeluaran BBM/E-Toll di tengah perjalanan langsung lewat tombol pintas **`BBM/Tol`**.

### Tahap 4 — `Pos Masuk`
- Setibanya di gerbang pool, berhenti sejenak agar petugas Security memindai **stiker QR permanen mobil**.
- Status berubah menjadi **`RETURNED_AT_GATE`** dan **pelacakan GPS berhenti otomatis** (privasi Anda terjaga setelah tugas selesai).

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
1. Lakukan **`Konfirmasi Terima`** (atau **`Banding`** jika berhalangan).
2. Saat mulai jalan, ketuk **`Mulai Tugas`** (`IN_PROGRESS`).
3. Setelah selesai, ketuk **`Selesai Tugas`** (`COMPLETED`).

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
