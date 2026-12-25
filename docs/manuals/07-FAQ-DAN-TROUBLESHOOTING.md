# FAQ & Troubleshooting Lapangan Pool Station

**Cakupan:** Semua Role (`USER`, `DRIVER`, `SECURITY`, `APPROVER`, `ADMIN_GA`, `SUPER_ADMIN`)  
**Kembali ke:** [Indeks & Glosarium](00-INDEX-DAN-GLOSARIUM.md)

---

## A. Peminjaman & Konflik Jadwal (`409 Conflict`)

**1. Mengapa pengajuan booking ditolak dengan error `409 Conflict` padahal di jam tersebut mobil terlihat kosong?**  
Sistem menerapkan **Anti-Bentrok 3 Arah** termasuk **buffer time** (default 30 menit sesudah jadwal selesai). Periksa di `/board`: (a) apakah ada booking lain yang *buffer time*-nya beririsan, (b) apakah unit sedang masuk jadwal `Work Order` bengkel, atau (c) apakah supir internal sedang cuti/sakit/tidak dalam shift HRIS.

**2. Mengapa opsi `PRIBADI` atau `EXTERNAL_DRIVER` tidak bisa dipilih pada unit tertentu?**  
Unit tersebut dinonaktifkan izinnya (`allow_personal_trip = false` atau `allow_external_driver = false`) oleh Admin GA di `/master/fleet`. Pilih unit lain yang mengizinkan atau hubungi Admin GA.

**3. Mengapa pengajuan dinas saya masuk ke Atasan Langsung, tidak langsung ke GA?**  
Pengajuan otomatis masuk **Jalur Ketat 2 Lapis** jika: luar kota, durasi > 1 hari / menginap, jatuh di akhir pekan/hari libur, `PRIBADI`, memakai `EXTERNAL_DRIVER`, atau ada riwayat pelanggaran GPS 90 hari terakhir.

**4. Bagaimana cara membatalkan booking yang sudah disetujui?**  
Pembatalan mandiri hanya tersedia **sebelum status `CHECKED_OUT`**. Jika kendaraan sudah keluar gerbang atau Anda tidak menemukan tombol batal, hubungi Admin GA untuk penyesuaian dengan alasan tercatat.

**5. Saya karyawan yang jarang meminjam — apakah wajib install aplikasi Mobile?**  
Tidak wajib. Gunakan **Portal Web Mandiri `/book`** lewat browser HP atau laptop untuk mengajukan pinjam, melacak status, dan mengisi Pre-Check-Out / Post-Check-In.

---

## B. Pre-Check-Out, QR Gate Pass & Pos Security

**6. Mengapa tombol `Mulai Tugas` di HP supir masih berstatus `TERJADWALKAN` atau terkunci?**  
Dua penyebab utama: (a) supir belum menekan **`Konfirmasi Terima`** pada kartu tugas baru, atau (b) tanggal jadwal (**Hari-H**) belum tiba. Setelah dikonfirmasi, status berubah menjadi **`TERJADWALKAN`** dan terkunci di Web; begitu tanggal jadwal tiba, tombol **`Mulai Tugas`** otomatis aktif untuk mengisi ceklist kesiapan & menerbitkan QR Security. *(Khusus penugasan darurat Break-Glass, tombol langsung terbuka.)*

**7. Mengapa QR Gate Pass belum bisa discan / ditolak di Pos Security?**  
Periksa 3 hal: (a) tiket sudah berstatus `APPROVED` (bukan `PENDING_APPROVAL` atau `AUTO_RELEASED`), (b) pengemudi aktual sudah menyelesaikan **Pre-Check-Out** beserta foto, dan (c) QR yang ditunjukkan sesuai kode booking terbaru (bukan tiket lama yang sudah dibatalkan).

**8. Apa yang harus dilakukan saat Security memindai stiker QR mobil di gerbang masuk?**  
Petugas memilih mode **`Masuk (QR Mobil)`** (bukan `Keluar`). Setelah berhasil, status berubah menjadi **`RETURNED_AT_GATE`** dan **pelacakan GPS HP supir berhenti otomatis**.

**9. Mengapa muncul alarm keterlambatan serah kunci 30 menit?**  
Setelah kendaraan melewati gerbang masuk (`RETURNED_AT_GATE`), kunci fisik, STNK, dan kartu E-Toll wajib diserahkan kembali ke Pos Security maksimal dalam **30 menit** agar status menjadi `COMPLETED`. Segera selesaikan Post-Check-In dan serahkan kunci ke petugas pos.

**10. Bagaimana jika foto KTP/SIM `EXTERNAL_DRIVER` tidak sesuai dengan orang yang datang di gerbang?**  
Pos Security **wajib menahan keberangkatan** dan segera menghubungi Admin GA. Data identitas asli hanya dapat dibuka melalui akses teraudit (`PII_VIEWED`).

**11. Apakah layar Mode Kiosk (`/board?kiosk=true`) perlu akun login admin?**  
Tidak. Mode Kiosk berjalan memakai **Kiosk Device Token** (*read-only*) yang terikat ke satu pool. Jika layar menampilkan error token dicabut/tidak valid, laporkan ke IT/Super Admin untuk menerbitkan token baru di `/settings/users`.

---

## C. Supir, GPS Watchdog & Sinyal Lemah

**12. Mengapa saya mendapat peringatan pelanggaran GPS 10 menit?**  
Saat status `CHECKED_OUT`, GPS HP operasional supir wajib aktif. Jika lokasi mati atau aplikasi berhenti mengirim koordinat selama **≥ 10 menit** tanpa *backfill* rute, sistem mencatat pelanggaran di Log Kepatuhan 90 Hari. Pastikan izin lokasi *Always Allow*, GPS aktif, dan mode hemat daya tidak mematikan aplikasi.

**13. Bagaimana jika GPS hilang karena masuk basement rumah sakit atau daerah pegunungan?**  
Aplikasi Mobile otomatis menyimpan hingga **300 titik koordinat** di antrean offline dan mengirimkannya (*backfill*) begitu sinyal kembali. Jika pelanggaran tetap tercatat, tekan tombol **`Klarifikasi`** di banner atas tab **`Tugas`** dan tuliskan lokasi/penyebabnya untuk ditinjau Admin GA.

**14. Apakah GPS terus melacak HP saya setelah selesai bertugas atau saat jam pulang?**  
Tidak. Pelacakan GPS di Mobile **otomatis berhenti** segera setelah petugas Security memindai stiker QR mobil saat kembali ke gerbang (`RETURNED_AT_GATE`) atau saat Anda melakukan logout.

**15. Apa bedanya tugas `Pool` dan tugas `Direksi / Non-Pool` di tab `Tugas`?**  
Tugas `Pool` memakai kendaraan pool dengan alur 5 tahap SOP (Pre-Check-Out, Gate Pass, GPS, Post-Check-In, Terima Kunci). Tugas `Direksi / Non-Pool` adalah penugasan supir saja (`Mulai Tugas` → `Selesai Tugas`).

**16. Bagaimana jika saya sedang sakit/bentrok saat menerima tugas baru di Mobile, dan di mana Admin GA melihatnya?**  
Jangan abaikan tiket. Tekan **`Banding`** pada kartu tugas baru di Mobile, pilih kategori alasan, dan isi keterangan minimal 5 karakter. **Admin GA** dapat langsung melihat dan memprosesnya melalui tab **`Banding Supir`** di **`/drivers/schedule?tab=appeals`** (juga ditandai banner peringatan di **`/dashboard`** dan label **`BANDING`** di **`/board`**).

**16b. Mengapa jadwal di `/board` atau `/drivers/schedule` tidak bisa di-drag atau tanggal tidak bisa diklik?**  
- **Jadwal tidak bisa di-drag:** biasanya karena tugas sudah dikonfirmasi supir (**`TERKUNCI` / `Terjadwal · Terkunci`**), status sudah berjalan/selesai, atau user bukan `ADMIN_GA`/`SUPER_ADMIN`.
- **Tanggal di `/drivers/schedule` tidak bisa diklik:** tanggal (dan jam yang sudah berlalu di mode Hari) otomatis dikunci agar tidak ada tugas baru atau *reschedule* ke masa lalu.

**16c. Apakah timer perjalanan & status tetap berjalan jika aplikasi supir ditutup selama perjalanan berjam-jam atau berhari-hari?**  
Ya. Sesi & **Timer Perjalanan Persisten** (`HH:MM:SS` atau `X hari HH:MM:SS`) disimpan lokal dan disinkronkan dengan waktu berangkat aktual. Saat aplikasi dibuka kembali, banner **`PERJALANAN SEDANG BERJALAN`** tetap tampil dengan durasi akurat serta GPS aktif, lalu **otomatis berhenti** saat **Check-In masuk pool** / selesai tugas.

**17. Sinyal di parkiran basement hilang saat mengisi Check-Out/In — apa yang harus dilakukan?**  
Jangan menutup halaman sebelum data terkirim. Bila koneksi terputus, pastikan Anda keluar ke area bersinyal untuk memastikan notifikasi sukses tersimpan; jika darurat, catat manual KM/BBM/foto lalu koordinasikan dengan Pos Security & Admin GA.

---

## D. Foto, Biaya & Laporan

**18. Mengapa gagal mengunggah foto 4 sisi di Pre-Check-Out / Post-Check-In?**  
Pastikan izin **Kamera** aktif pada pengaturan HP dan tersedia ruang penyimpanan. Pada jalur `/book` web, sistem otomatis mengompres ukuran foto sebelum dikirim; tunggu hingga proses unggah selesai sebelum menekan tombol simpan.

**19. Foto nota BBM/E-Toll sudah diunggah tetapi nominal tidak sesuai?**  
Pastikan Anda memilih kategori yang benar (`FUEL`, `ETOLL`, `PARKING`, `WASH`, `TIRE_REPAIR`, `MEAL`, `FINE`, `OTHER`) dan hubungkan ke ID Booking / Tugas yang tepat. Gunakan fitur edit nota pada tab **`Biaya`** jika masih bisa diperbarui, atau lapor ke Admin GA.

**20. Bagaimana cara melapor lampu mati, ban kempes, atau AC kurang dingin saat pengembalian?**  
Pada formulir **Post-Check-In**, centang opsi **`Laporkan Kerusakan / Issue Unit`**, pilih kategori dan prioritas. Tandai **`Unsafe to Drive`** hanya jika kendaraan benar-benar tidak aman dikendarai agar unit langsung dikunci `MAINTENANCE`.

---

## E. Admin, HRIS, Integrasi & Akun

**21. Mengapa nama karyawan baru belum muncul saat dicari di `/book` atau `/master/employees`?**  
Data karyawan bersumber dari sinkronisasi **HRIS Bridge**. Minta Super Admin / IT menjalankan **Manual Sync HRIS** di `/settings/integrations` dan pastikan status karyawan aktif di sistem HRIS.

**22. Saya tidak bisa membuka menu tertentu (muncul halaman 403 / akses ditolak)?**  
Hak akses mengikuti kombinasi **RBAC 3.5D** (*Role*, *Permission*, *Data Scope Pool/Division/Ownership*, serta *Explicit Deny*). Hubungi Super Admin / IT untuk meninjau konfigurasi scope di `/settings/users`.

**23. Sesi login sering keluar sendiri atau muncul pesan token kedaluwarsa?**  
Pastikan jam perangkat Anda sinkron (*automatic date & time*). Jika sesi baru saja dicabut oleh IT atau password direset, login ulang dengan password terbaru.

**24. Bagaimana cara melaporkan antrean ERP Outbox atau Webhook yang berstatus `FAILED`?**  
- Untuk Webhook: periksa log respons di `/settings/webhooks`, pastikan server tujuan aktif, lalu tekan **`Replay`**.
- Untuk ERP Outbox: periksa tab **ERP Outbox** di `/assets`. Karena `PR -> PO -> Receipt -> AP` tetap dikelola di ERP SYSPRO, eskalasi kegagalan persisten ke tim IT Integrasi beserta ID Outbox & pesan error.

---

## F. Kontak Eskalasi & Dukungan Operasional

| Kebutuhan Bantuan | Tim Tujuan | Jam Layanan & Catatan |
| :--- | :--- | :--- |
| Kunci fisik, QR Gate Pass, antrean keluar/masuk | **Pos Security Pool** | 24 Jam (Pos Gerbang Utama Pool) |
| Dispatch darurat, swap unit, banding supir, E-TLE, klaim nota | **Admin GA / Pool Manager** | Jam kerja operasional (eskalasi darurat via hotline GA) |
| Akun login, reset password, Kiosk Token, RBAC, HRIS/ERP/Webhook | **IT Support / Super Admin** | Sertakan Kode Booking / NIK / screenshot pesan error |
