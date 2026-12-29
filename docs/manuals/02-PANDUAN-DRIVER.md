# Panduan Pemakaian — Driver / Supir (`DRIVER`) — v2.8

**Platform Utama:** Aplikasi Mobile (`apps/mobile`) — Tab **`Tugas`**, **`Jadwal`**, **`Biaya`**, **`Insiden`**  
**Isolasi Akses:** Akun `DRIVER` hanya menampilkan **penugasan, jadwal, riwayat pekerjaan, dan catatan biaya milik Anda sendiri** (tidak melihat jadwal supir lain).  
**Kembali ke:** [Indeks & Glosarium](00-INDEX-DAN-GLOSARIUM.md)

---

## 1. Navigasi Utama Supir di Mobile

Setelah login sebagai `DRIVER`, Anda melihat 4 tab bawah:
1. **`Tugas` (`/driver`):** Pusat penugasan aktif (Booking Pool & Tugas Non-Pool/Direksi), tab **`Riwayat`** pekerjaan yang sudah selesai/dibatalkan, status pelacakan GPS + baterai, banner sinkronisasi offline, lonceng notifikasi, dan banner kepatuhan GPS 90 hari.
2. **`Jadwal` (`/driver/schedule`):** Timeline gabungan **Booking Pool**, **Penugasan Direksi/Non-Pool**, dan **Jadwal Shift/Cuti HRIS** pribadi dengan filter `ALL`, `POOL`, `ASSIGNMENT`, `HRIS`.
3. **`Biaya` (`/driver/expenses`):** Pencatatan & unggah foto nota pengeluaran yang **terikat pada kode perjalanan** (BBM, E-Toll, Parkir, Cuci, Tambal Ban, Makan, Denda, Lainnya).
4. **`Insiden` (`/incident`):** Formulir pelaporan cepat kecelakaan, mogok, atau kerusakan kendaraan (mendukung antrean offline SQLite).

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

### Tahap 1 — `Persiapan` (*Wizard Pre-Flight 2 Langkah + Auto-Draft*)
- Sebelum tanggal jadwal tiba, tombol terkunci dengan status **`TERJADWALKAN · [Tanggal]`**.
- Begitu **Hari-H tanggal jadwal bertemu** (dan tugas sudah dikonfirmasi terima; atau segera terbuka untuk penugasan *Break-Glass* darurat), ketuk **`Mulai Tugas`**. Timer durasi pengisian (`MM:SS`) langsung berjalan di pojok atas (*anti-pencil-whipping*; pengisian `< 20` detik ditandai di laporan GA).
- **Auto-Draft SQLite Otomatis:** Setiap perubahan checklist, angka KM/BBM, catatan, pin kerusakan, dan foto langsung tersimpan otomatis di HP (`offline_form_drafts`). Jika HP sempat mati atau tertutup, draft otomatis dipulihkan saat wizard dibuka kembali.
- **Langkah 1/2 — Dokumen, Unit, Open Defects & Verifikasi WO:**
  - Bila unit memiliki temuan aktif (`ops_issues`), **Banner Open Defects** tampil di atas — Anda **wajib mencentang *Acknowledge*** sebelum melanjutkan.
  - Bila ada perbaikan *Work Order* yang baru selesai, gunakan tombol **`Konfirmasi OK`** pada kartu **Verifikasi Perbaikan Work Order**.
  - Centang seluruh item **Checklist Dokumen** (STNK, SIM, Kunci/E-Toll, Surat Jalan) & **Checklist Kesiapan Kendaraan** (Ban, Rem, Lampu, Wiper, Kit Darurat).
- **Langkah 2/2 — 5 Foto Kamera Terpandu (Anti-Galeri) + Peta Kerusakan 2D + Pernyataan:**
  1. Isi **Odometer awal (KM)**, **saldo awal kartu E-Toll**, dan geser **Indikator BBM Bar (%)**.
  2. Ambil **5 foto wajib kamera langsung** (tidak bisa ambil dari galeri) mengikuti **bingkai panduan (*Guided Camera Overlay*)**: **Depan (+ Plat)**, **Samping Kiri**, **Belakang (+ Plat)**, **Samping Kanan**, serta **Odometer & BBM Bar**. Setiap foto otomatis diberi **burn-in watermark** permanen (*Pool Station · Plat · Sudut · Waktu WIB · GPS*).
  3. *(Opsional)* Ketuk **Peta Kerusakan Bodi 2D** untuk melihat pin lama (**abu-abu**) dan menandai baret/penyok baru (**pin merah** + catatan singkat).
  4. Isi **Catatan Kondisi Awal** (min. 3 karakter) dan centang **Pernyataan Kelayakan Jalan**.
- Setelah selesai menekan **`Mulai & Terbitkan QR`**, dialog **QR Gate Pass** (`GP-BKG-...`) langsung terbuka otomatis dan **dapat dibuka ulang kapan saja dari kartu tugas yang berjalan**.

### Tahap 2 — `Pos Keluar`
- Tunjukkan **QR Gate Pass** (atau **Surat Jalan PDF**) kepada petugas Pos Security untuk mencatat jam resmi mobil keluar pool.
- Terima **kunci utama, STNK asli, dan kartu E-Toll**.
- Begitu Security menekan konfirmasi keluar, status berubah menjadi **`CHECKED_OUT`** dan kendaraan resmi jalan.

### Tahap 3 — `Jalan` (*Timer Persisten, GPS + Baterai & Offline Queue*)
- **Timer Perjalanan Live** (`HH:MM:SS` atau `X hari HH:MM:SS` untuk perjalanan multi-hari) mulai berjalan otomatis dan **disimpan secara persisten** di perangkat Anda.
- Walaupun aplikasi **ditutup (*close/kill*)** selama perjalanan berjam-jam atau berhari-hari, saat aplikasi dibuka kembali banner **`PERJALANAN SEDANG BERJALAN`** tetap tampil dengan durasi akurat, dan **GPS Foreground** langsung dipulihkan otomatis.
- **Kesadaran Baterai & Anti-Mock Location:** Aplikasi ikut mengirim `battery_level`, `is_charging`, `speed_kmh`, dan indikator `is_mock_location` ke server. Jika sinyal hilang saat baterai `<= 10%`, laporan GA menampilkan penanda *Low-Battery Signal Loss*.
- **HP Mati Total 0% Baterai:** Jangan panik — jam berangkat tetap tercatat di server dan draft lokal aman. Setelah kembali di pool, petugas **Pos Security / Admin GA** dapat menutup perjalanan melalui fitur **Tutup Darurat (*Fallback Close*)** di `/reports`.
- **Aturan Kritis GPS:**
  - Jangan mematikan GPS/Lokasi atau menggunakan aplikasi *fake GPS* selama perjalanan dinas.
  - Jika sinyal internet hilang sementara (misal di basement/pegunungan), antrean **SQLite Offline Queue** menyimpan transaksi, foto lokal, dan titik GPS untuk otomatis disinkronkan (*backfill*) saat sinyal kembali.
  - Jika muncul banner sinkronisasi offline (mis. *"2 data menunggu sinyal"* atau *"1 konflik perlu ditinjau"*), ketuk **Sinkronkan Sekarang** atau tinjau item **`CONFLICT` (HTTP 409)** / **`FAILED`**.
- Anda dapat mencatat pengeluaran BBM/E-Toll di tengah perjalanan langsung lewat tombol pintas **`BBM/Tol`**.

### Tahap 4 — `Pos Masuk` (*Check-In & Timer Berhenti*)
- Setibanya di gerbang pool, berhenti sejenak agar petugas Security memindai **stiker QR permanen mobil**.
- Status berubah menjadi **`RETURNED_AT_GATE`**, **timer perjalanan otomatis berhenti**, dan **pelacakan GPS berhenti otomatis** (privasi Anda terjaga setelah tugas selesai).

### Tahap 5 — `Selesai` (*Post-Flight, 2D Damage Pin & MEL*)
- Parkirkan mobil, lalu isi formulir **Post-Flight (Post-Check-In)**:
  - **KM akhir** (≥ KM awal), **Level BBM Bar akhir**, dan **saldo akhir kartu E-Toll**.
  - **5 foto kondisi akhir kamera terpandu (berwatermark)** untuk dibandingkan berdampingan dengan foto awal di Web `/reports`.
  - **Peta Kerusakan Bodi 2D:** Pin lama tampil abu-abu; ketuk area bodi untuk menambah pin kerusakan baru (**merah**) bila ada temuan di jalan.
  - **Pilih Status MEL Eksplisit (`GO` / `GO_WITH_DEFECT` / `NO_GO`):**
    - **`GO` — Layak Jalan:** Penutupan normal, unit siap dipakai kembali.
    - **`GO_WITH_DEFECT` — Ada Catatan:** Unit tetap tersedia; tiket `ops_issues` (`MEDIUM`/`LOW`) dibuat otomatis untuk GA.
    - **`NO_GO` — Tidak Layak Jalan:** Tiket `ops_issues` (`CRITICAL`) dibuat otomatis dan **unit dikunci ke `MAINTENANCE`**.
  - Gunakan **6 Quick Chips Teknis** (*Rem Perlu Dicek*, *Oli Terasa Kasar*, *Ban/Tekanan*, *AC/Kabin*, *Lampu/Wiper*, *Bunyi Kaki-Kaki*) untuk mengisi catatan teknis dengan cepat (otomatis menaikkan `GO` → `GO_WITH_DEFECT`).
- Serahkan **kunci fisik, STNK, dan kartu E-Toll** ke Pos Security **maksimal 30 menit** setelah masuk gerbang.

---

## 4. Menjalankan Tugas Non-Pool / Direksi

Penugasan antar-jemput tanpa peminjaman kendaraan pool muncul di bagian khusus di tab **`Tugas`** dan **`Jadwal`**:
1. Lakukan **`Konfirmasi Terima`** (atau **`Banding`** jika berhalangan). Status berubah menjadi **`TERJADWALKAN · TERKUNCI`**.
2. Pada **Hari-H** tanggal jadwal, ketuk **`Mulai Tugas`** → jalankan **Wizard Pre-Flight 2 Langkah** (Checklist dokumen & unit, 5 foto kamera terpandu berwatermark, Peta Kerusakan Bodi 2D, catatan & pernyataan kelayakan) → terbit **QR Gate Pass (`GP-DRV-...`)** untuk di-scan Pos Security saat keluar pool (dapat dibuka kembali dari kartu tugas berjalan).
3. Selama bertugas, **timer perjalanan persisten** terus berjalan walau aplikasi ditutup.
4. Setelah selesai, ketuk **`Selesai & Tutup Tugas`** → lengkapi **5 foto akhir berwatermark**, Peta Kerusakan 2D, status **MEL (`GO` / `GO_WITH_DEFECT` / `NO_GO`)** + *quick chips*, dan catatan akhir (`COMPLETED`) untuk menghentikan timer.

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
