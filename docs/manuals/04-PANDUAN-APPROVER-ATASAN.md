# Panduan Pemakaian — Approver / Atasan Langsung (`APPROVER`)

**Platform:** Web (**`/approvals`**) & Aplikasi Mobile (**`Approval`**, **`Armada`**, **`Opname QR`**)  
**Kembali ke:** [Indeks & Glosarium](00-INDEX-DAN-GLOSARIUM.md)

---

## 1. Kapan Pengajuan Membutuhkan Persetujuan Anda?

Pool Station menerapkan **routing berbasis risiko (SOP v2.7)**:
- Pengajuan **Jalur Cepat** (dinas dalam kota, hari kerja, durasi ≤ 12 jam, riwayat GPS bersih) langsung diteruskan ke **Admin GA** tanpa membebani atasan.
- Pengajuan masuk ke antrean **Approver / Atasan Langsung (Jalur Ketat — 2 Lapis)** apabila memenuhi salah satu kriteria berikut:
  1. Perjalanan **luar kota**.
  2. Durasi **> 1 hari / menginap**.
  3. Jadwal pada **akhir pekan atau hari libur**.
  4. Tujuan perjalanan **`PRIBADI`**.
  5. Menggunakan **`EXTERNAL_DRIVER`** (supir luar / keluarga).
  6. Peminjam/pengemudi memiliki catatan **pelanggaran GPS dalam 90 hari terakhir**.

---

## 2. Memproses Antrean Approval di Web (`/approvals`)

1. Buka menu **Motor Pool & Penugasan → Approvals** (`/approvals`).
2. Periksa panel **Ringkasan Jalur Persetujuan & Audit Kepatuhan GPS**:
   - Jumlah pengajuan *Jalur Cepat* vs *2 Lapis* dan pemohon dengan catatan GPS 90 hari.
   - **Skor Kepatuhan 90 Hari** (rata-rata & jumlah *perlu pembinaan*), beserta lencana **`Skor X/100`** (`Sangat Baik` hijau, `Baik` kuning, `Perlu Pembinaan` merah) pada masing-masing kartu pengajuan.
3. Gunakan tombol sakelar tampilan **Kanban** atau **List** sesuai kenyamanan.
4. Pada setiap kartu tiket berstatus `PENDING_APPROVAL`, periksa:
   - Tanggal & jam berangkat/kembali serta durasi.
   - Nama peminjam, divisi, tujuan perjalanan, dan *Cost Center*.
   - Mode pengemudi (`SELF`, `INTERNAL_DRIVER`, atau peringatan `EXTERNAL_DRIVER`).
   - Status riwayat/alasan perjalanan.
5. Klik salah satu tombol aksi:
   - **`Setujui` (Deep Teal):** Tiket diteruskan ke **Admin GA** untuk penetapan akhir/dispatch unit & supir.
   - **`Tolak` (Outline Coral):** Dialog konfirmasi terbuka — **tuliskan alasan penolakan yang jelas** agar peminjam memahami tindakan perbaikan yang diperlukan.

---

## 3. Memproses Antrean Approval di Mobile (`Approval`)

1. Buka aplikasi Mobile Pool Station → tab **`Approval`** (`/approval`).
2. Lihat ringkasan jumlah tiket `PENDING_APPROVAL`.
3. Periksa detail jadwal, tujuan, kode booking, dan penanda `EXTERNAL_DRIVER` bila ada.
4. Ketuk **`Setujui`** atau **`Tolak`**, tambahkan catatan di kotak dialog konfirmasi, lalu simpan.

---

## 4. Delegasi Approval Sementara (`Plt / Acting`)

Jika Anda akan cuti, dinas luar, atau tidak dapat memantau sistem sementara waktu:
- Minta **Admin GA / Super Admin** (atau gunakan menu delegasi di `/settings/users` jika Anda memiliki izin `delegation:manage_self`) untuk mengatur **Delegasi Approval (`Plt / Acting`)**.
- Parameter wajib:
  - Pejabat pengganti (*delegate*) — tidak boleh menunjuk diri sendiri.
  - Rentang tanggal efektif (`valid_from` s.d. `valid_until`).
  - Alasan delegasi.
- Selama periode aktif, pejabat pengganti dapat menyetujui/menolak tiket tim Anda, dan seluruh keputusan tetap tercatat atas nama pelaku aktual di **Audit Log**.

---

## 5. Catatan Penting & SLA

- Usahakan memproses antrean approval sesegera mungkin agar waktu *request* → `APPROVED` → `CHECKED_OUT` tetap di bawah target **15 menit** pada kebutuhan operasional mendesak.
- Jangan menyetujui tiket **`EXTERNAL_DRIVER`** tanpa memastikan peminjam telah bertanggung jawab atas kelengkapan KTP/SIM dan persetujuan **Digital Waiver UU PDP**.
- Keputusan `Setujui`/`Tolak` tercatat permanen (*immutable*) di Audit Log dan tidak dapat diubah secara langsung.
