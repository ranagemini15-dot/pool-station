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
Aplikasi Mobile memakai **SQLite Offline Queue v2 (`pool_station_offline.db`)** yang menyimpan titik GPS (`offline_gps_buffer` lengkap dengan data baterai & mock location), foto lokal, dan transaksi serah terima. Begitu sinyal pulih, antrean otomatis disinkronkan secara 2-tahap dengan header `Idempotency-Key` (*backfill*). Jika pelanggaran tetap tercatat, tekan **`Klarifikasi`** di banner atas tab **`Tugas`**.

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

**17. Sinyal di parkiran basement hilang atau HP sempat mati saat mengisi Pre/Post-Flight — apakah data hilang?**  
Tidak. Seluruh isian formulir, checklist, pin kerusakan, dan foto tersimpan otomatis di **`offline_form_drafts` (Auto-Draft SQLite)**. Saat Anda menekan submit tanpa sinyal, transaksi masuk **`offline_sync_queue`** dengan status *Tersimpan Offline* dan otomatis diunggah saat koneksi pulih. Jika muncul status **`CONFLICT` (HTTP 409)**, tinjau pesan server di bottom sheet antrean offline sebelum mencoba ulang atau membuang item.

---

## D. Foto, Watermark, MEL & Laporan

**18. Mengapa foto inspeksi Pre/Post-Flight tidak bisa dipilih dari galeri HP?**  
Demi integritas bukti lapangan (**Anti-Galeri**), 5 foto wajib (`FRONT`+Plat, `LEFT`, `BACK`+Plat, `RIGHT`, `ODOMETER_FUEL`) dikunci ke **`ImageSource.camera`** dengan bingkai panduan dan otomatis diberi **burn-in watermark** (plat nomor, sudut, waktu WIB, koordinat GPS). *(Untuk unggah nota biaya di tab `Biaya`, opsi galeri tetap tersedia.)*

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

## E2. MEL, Baterai, Fatigue Guard & Object Storage (v2.8)

**25. Apa beda status `GO`, `GO_WITH_DEFECT`, dan `NO_GO` saat menutup tugas (Post-Flight)?**  
- **`GO`:** Unit layak jalan penuh & kembali `AVAILABLE`.
- **`GO_WITH_DEFECT`:** Unit tetap `AVAILABLE`, tetapi otomatis membuat tiket `ops_issues` (`MEDIUM`/`LOW`) untuk GA.
- **`NO_GO`:** Otomatis membuat tiket `ops_issues` (`CRITICAL`), **mengunci unit ke `MAINTENANCE`**, menampilkan **Garansi Aktif**, dan menampilkan **Booking Terdampak 48 Jam** agar GA dapat segera melakukan **Swap Unit** atau **Buat Work Order**.

**26. Bagaimana jika HP supir mati total (0% baterai) sebelum menyelesaikan Post-Flight?**  
Jam berangkat & data telemetri terakhir tetap aman di server (dengan penanda **`Low-Battery`** jika baterai `<= 10%`). Petugas **Pos Security / Admin GA** dapat menutup perjalanan dari **`/reports` → detail dossier → `Tutup Darurat (Fallback Close)`** dengan wajib mengisi alasan.

**27. Apa arti lencana `Cek <20d`, `Low-Battery`, `Fatigue`, dan `Anomali BBM` di `/reports`?**  
- **`Cek <20d`:** Pre-Flight diselesaikan kurang dari 20 detik (*indikasi pencil-whipping*).
- **`Low-Battery`:** Sinyal telemetri terputus saat baterai HP supir `<= 10%`.
- **`Fatigue`:** Akumulasi kerja supir 24 jam terakhir **`> 10` jam** atau jeda istirahat **`< 8` jam**.
- **`Anomali BBM`:** Odometer mundur tanpa override, konsumsi BBM (`km/L`) tidak wajar, atau bon di luar jam trip aktif.

**28. Bagaimana cara menindaklanjuti Banner Open Defects dan Verifikasi Perbaikan WO di Mobile?**  
Pada Pre-Flight Langkah 1, bila unit punya temuan terbuka, centang pernyataan *Acknowledge* sebelum lanjut. Bila ada perbaikan Work Order yang baru selesai, periksa kondisi fisik lalu ketuk **`Konfirmasi OK`** agar tercatat ke `ops_issues`.

**29. Bagaimana cara pindah provider penyimpanan gambar (MinIO → RustFS / GCS / S3 / R2)?**  
Super Admin / IT dapat langsung membuka **`/settings/integrations` → tab `Object Storage`**, memilih provider baru, mengisi endpoint S3 API & bucket, menyimpan kredensial terenkripsi AES-256-GCM, dan menguji koneksi tanpa perlu restart server.

**30. Mengapa muncul error HTTP 422 `LOCAL_MEDIA_PATH_FORBIDDEN`?**  
Server menolak URL media yang masih berupa path lokal perangkat (`file://`, `content://`, `/data/user/`, `/storage/emulated/`). Pastikan foto sudah selesai diunggah ke Object Storage sebelum transaksi dikirim.

---

## F. Kontak Eskalasi & Dukungan Operasional

| Kebutuhan Bantuan | Tim Tujuan | Jam Layanan & Catatan |
| :--- | :--- | :--- |
| Kunci fisik, QR Gate Pass, antrean keluar/masuk | **Pos Security Pool** | 24 Jam (Pos Gerbang Utama Pool) |
| Dispatch darurat, swap unit, banding supir, E-TLE, klaim nota | **Admin GA / Pool Manager** | Jam kerja operasional (eskalasi darurat via hotline GA) |
| Akun login, reset password, Kiosk Token, RBAC, HRIS/ERP/Webhook | **IT Support / Super Admin** | Sertakan Kode Booking / NIK / screenshot pesan error |
