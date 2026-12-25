# Panduan Pemakaian — User / Karyawan (`USER`)

**Platform:** Portal Web **`/book`** (tanpa wajib install aplikasi) & Aplikasi Mobile (`Armada`, `Insiden`)  
**Kembali ke:** [Indeks & Glosarium](00-INDEX-DAN-GLOSARIUM.md)

---

## 1. Memilih Jalur Pengajuan

Anda dapat mengajukan peminjaman kendaraan dengan 2 cara:

- **Portal Web Mandiri (`/book`):** Dibuka lewat browser HP atau laptop tanpa login dashboard admin. Cocok untuk karyawan yang hanya sesekali meminjam mobil atau melacak status tiket.
- **Aplikasi Mobile (`Armada`):** Login menggunakan Email/NIK perusahaan → buka tab **`Armada`** → ketuk tombol **`+ Booking`** (di kanan bawah) atau ketuk unit bertanda `AVAILABLE`.

---

## 2. Mengisi Form Pengajuan Peminjaman

1. **Identitas Peminjam:**
   - Pada Portal Web `/book`, cari nama/NIK Anda pada kolom pencarian karyawan HRIS.
   - Pada Mobile, identitas otomatis diambil dari akun login Anda.
2. **Pilih Pool Ambil & Pool Kembali:**
   - Pilih lokasi *pool* asal (pickup) dan tujuan pengembalian (return). Jika berbeda lokasi (*one-way trip*), pengajuan memerlukan persetujuan GA.
3. **Pilih Tanggal, Jam & Slot Waktu:**
   - Pada Mobile, gunakan *date strip* 6 hari dan grid slot jam (`07:00`–`18:00`). Slot berwarna biru/abu berarti sedang terpakai.
   - Pastikan waktu selesai lebih besar dari waktu mulai. Sistem otomatis menolak jika berbenturan dengan booking lain, jadwal bengkel, atau cuti supir.
4. **Tujuan Perjalanan (`trip_purpose`):**
   - **`OPERASIONAL`:** Keperluan dinas kantor (dibebankan ke *Cost Center*).
   - **`PRIBADI`:** Keperluan pribadi (hanya berlaku pada unit dengan izin `allow_personal_trip`, prioritas di bawah dinas, selalu masuk Jalur Ketat 2 Lapis).
5. **Pilih Mode Pengemudi (`driver_mode`):**
   - **`SELF` (Mengemudi Sendiri):** Sistem memvalidasi kelengkapan/masa berlaku SIM Anda dari data HRIS.
   - **`INTERNAL_DRIVER` (Supir Kantor):** Pilih supir yang berstatus tersedia pada jam tersebut.
   - **`EXTERNAL_DRIVER` (Supir Luar / Keluarga):** Wajib mengisi nama lengkap, hubungan, nomor HP, nomor SIM, URL/lampiran foto KTP & SIM, serta mencentang **Digital Waiver UU PDP**.
6. **Submit Pengajuan:**
   - Setelah berhasil, Anda akan menerima **Kode Booking** (simpan kode ini untuk melacak status di `/book` atau mencetak Surat Jalan).

---

## 3. Jalur Approval (Cepat vs Ketat)

| Jalur | Kriteria Otomatis | Tahapan Persetujuan |
| :--- | :--- | :--- |
| **Jalur Cepat (1 Lapis)** | `OPERASIONAL` dalam kota, hari kerja, durasi ≤ 12 jam (1 hari kerja), dan riwayat kepatuhan GPS bersih. | Langsung ke **Admin GA**. |
| **Jalur Ketat (2 Lapis)** | Luar kota, menginap / > 1 hari, akhir pekan/hari libur, `PRIBADI`, `EXTERNAL_DRIVER`, atau ada catatan pelanggaran GPS 90 hari terakhir. | **Atasan Langsung** → **Admin GA**. |

---

## 4. Pre-Check-Out (Sebelum Mengambil Kunci di Pos Security)

> **Penting:** QR Gate Pass baru dapat dipakai keluar gerbang setelah **Pre-Check-Out** selesai.

- Jika memakai **`INTERNAL_DRIVER`**, Pre-Check-Out dilakukan oleh supir melalui aplikasi Mobile.
- Jika **`SELF`** atau **`EXTERNAL_DRIVER`**, buka tautan **Magic Link** (`/m/pre-checkout/[token]`) yang mengarah ke tab status **`/book`**.
- Isi data wajib:
  1. Angka **Odometer (KM awal)**.
  2. **Level BBM** (%) dan **Saldo awal kartu E-Toll**.
  3. **Checklist kondisi kendaraan** (rem, lampu, ban, STNK, segitiga pengaman, kabel charger untuk EV, dll.).
  4. **Foto kondisi bodi 4 sisi** langsung dari kamera.
- Setelah tersimpan, tunjukkan **QR Gate Pass** kepada petugas Pos Security untuk menerima **kunci fisik, STNK, dan kartu E-Toll**.

---

## 5. Cetak Dokumen & Pembatalan

- **Cetak / Simpan PDF:** Pada Mobile, buka detail booking untuk mengunduh **Surat Jalan (A4)**, **Gate Pass (Thermal 80mm)**, atau **Waiver**. Pada Web, staf admin dapat mencetak dari `/bookings/[id]/print`.
- **Pembatalan:** Tiket hanya dapat dibatalkan **sebelum status `CHECKED_OUT`**. Jika sudah keluar gerbang, hubungi Admin GA.

---

## 6. Saat Kembali ke Pool (Post-Check-In)

1. Saat tiba di gerbang pool, berhenti sebentar agar petugas Security memindai **stiker QR permanen di kaca mobil / gantungan kunci** (`RETURNED_AT_GATE`).
2. Parkirkan kendaraan di area pool, lalu buka tautan **`/m/post-checkin/[token]`** atau tab status **`/book`**.
3. Isi **KM akhir**, **level BBM akhir**, **saldo E-Toll akhir**, foto kondisi akhir, dan centang **Lapor Issue** jika menemukan kerusakan/bunyi tidak normal.
4. Serahkan **kunci fisik, STNK, dan kartu E-Toll** ke **Pos Security** dalam waktu **maksimal 30 menit** agar status menjadi `COMPLETED`.

---

## 7. Melaporkan Insiden Darurat

Jika terjadi kecelakaan, mogok, kerusakan, atau kehilangan di jalan:
1. Pada Mobile, buka tab **`Insiden`** (`/incident`).
2. Pilih kendaraan, jenis kejadian (`ACCIDENT`, `BREAKDOWN`, `DAMAGE`, atau `THEFT`), tulis kronologi singkat, dan pastikan koordinat lokasi terisi.
3. Kirim laporan lalu segera hubungi **Admin GA / Pos Pool** untuk bantuan towing atau unit pengganti.
