# Panduan Pemakaian — Admin / GA / Pool Manager (`ADMIN_GA`)

**Platform Utama:** Web Command Center (7 Grup Navigasi) + Aplikasi Mobile (`Armada`, `Approval`, `QR Pool`, `Opname QR`, `Insiden`)  
**Kembali ke:** [Indeks & Glosarium](00-INDEX-DAN-GLOSARIUM.md)

---

## 1. Command Center (Pemantauan Harian)

1. **`/dashboard` (Dashboard — Exception-First):**
   - Ringkasan KPI armada, jadwal hari ini, antrean QR serah terima, *Work Order*, *Issue* kritis, alert *geofence*, dokumen legal jatuh tempo dalam **H-45**, dan **banner peringatan `Banding Supir`** bila ada antrean banding yang menunggu review (tautan langsung ke `/drivers/schedule?tab=appeals`).
2. **`/board` (Pool Station Board — Gantt Timeline Interaktif):**
   - Pilih tampilan **Day / Week / Month** untuk memantau kepadatan unit dan garis waktu *real-time*.
   - **Klik kolom tanggal/jam kosong** pada baris unit untuk langsung membuka form **Buat Booking** terisi otomatis sesuai kendaraan & waktu yang diklik (termasuk baris yang bebas jadwal).
   - **Drag blok jadwal** secara horizontal untuk *reschedule* waktu/hari (snap 30 mnt di *Day*, 1 jam di *Week*, 1 hari di *Month*), atau vertikal antar baris unit aktif (khusus `ADMIN_GA`/`SUPER_ADMIN`). **Geser tepi kiri/kanan blok** untuk menambah/mengurangi durasi atau hari (`CHECKED_OUT` hanya dapat mengubah waktu kembali). Seluruh perubahan tetap melalui validasi anti-bentrok 3 arah (`PATCH /bookings/{id}/reschedule`) & dicatat di Audit Log.
   - **Indikator Kunci & Banding:**
     - **`TERKUNCI` (ikon gembok):** supir sudah mengonfirmasi terima tugas (berstatus *Terjadwalkan*) — jadwal otomatis terkunci dari *drag-and-drop*.
     - **`BANDING`:** supir mengajukan banding atas penugasan; klik tautan **`Tinjau Banding →`** untuk memproses di `/drivers/schedule?tab=appeals`.
   - Area berarsir diagonal menandakan **buffer time** pengaman antar peminjaman.
   - Klik balok jadwal (tanpa drag) untuk membuka drawer detail: **Approve, Reject, Cancel (wajib alasan), GA Dispatch, Swap Unit, dan Lihat PII Teraudit (`PII_VIEWED`)**.
   - Klik **`/board?kiosk=true`** untuk membuka pratinjau Mode Kiosk layar penuh (seluruh fitur klik-booking & drag otomatis nonaktif).
3. **`/map` (Live Fleet Map & Geofence):**
   - Pantau koordinat GPS terbaru tiap unit, buka drawer riwayat posisi, buat zona **geofence** (koordinat poligon), dan pantau daftar `EXIT_ZONE` / `AFTER_HOURS`.

---

## 2. Motor Pool & Penugasan

1. **`/bookings` (Daftar & Pembuatan Booking):**
   - Filter status, cari tiket, buat booking atas nama karyawan via tombol **`+ Booking`**.
   - Cetak dokumen resmi di `/bookings/[id]/print` (**Surat Jalan A4**, **Gate Pass Thermal 80mm**, **Waiver**).
   - **Break-Glass Emergency Override:** Untuk kebutuhan darurat pimpinan/operasional kritis, gunakan tombol *Emergency Override* — **wajib mengisi alasan** karena tercatat di Audit Log dan dapat membatalkan jadwal yang bentrok secara terkontrol.
2. **`/approvals` (Approvals, GA Dispatch & Swap Unit):**
   - Tinjau antrean **Kanban / List** dan panel **Skor Kepatuhan 90 Hari** (rata-rata & lencana per kartu).
   - Untuk tiket yang butuh penentuan akhir, buka **GA Dispatch Drawer** untuk mengecek ketersediaan unit & supir secara *real-time* lalu finalisasi.
   - Gunakan **Swap Unit** apabila kendaraan perlu diganti (misal masuk bengkel atau unit pengganti vendor rental) tanpa membatalkan tiket peminjam.
3. **`/handover` (Serah Terima QR):**
   - Pantau panel **Verifikasi QR Dokumen** dan **Konsol Pos Security SOP v2.7** (Check-Out, Masuk Gerbang, Terima Kunci).
   - Gunakan form *Check-Out / Check-In* langsung apabila GA membantu serah terima lapangan.
4. **`/drivers/schedule` (Kalender, Jadwal & Banding Supir):**
   - **Indikator Fatigue Guard:** Kartu ringkasan supir & detail drawer otomatis menampilkan peringatan **`Fatigue · X.Xj/24j`** jika akumulasi kerja 24 jam terakhir **`> 10` jam** atau jeda istirahat **`< 8` jam**.
   - **Pintasan Laporan Pre/Post-Flight:** Klik tombol **`Laporan Pre/Post-Flight`** di dalam drawer detail tugas untuk langsung membuka **Trip Dossier Drawer** lengkap.
   - Tersedia **6 tab operasional**:
     - **Timeline Supir (`Hari` / `Minggu` / `Bulan`):** klik sel kosong pada baris supir untuk menjadwalkan tugas terisi otomatis supir & tanggal/jam, drag untuk *reschedule* (penugasan non-pool dapat digeser antar baris supir), dan geser tepi kiri/kanan untuk ubah durasi/hari. Pita absensi HRIS (`LEAVE`/`SICK`/`PERMIT`/`OFF`) tampil sebagai latar pengingat.
     - **Kalender Bulanan (7-kolom Senin–Minggu):** arahkan kursor ke tanggal lalu klik **`+`** untuk menambah penugasan supir, drag kartu jadwal antar tanggal (jam otomatis terjaga), dan klik `+N jadwal lainnya` bila padat.
     - **Agenda Tabel:** daftar gabungan booking pool + tugas supir saja beserta badge **`Terjadwal · Terkunci`** untuk tugas yang sudah dikonfirmasi supir.
     - **Riwayat Pekerjaan:** rekap tugas supir yang sudah selesai/dibatalkan lengkap dengan jarak tempuh & durasi.
     - **Banding Supir (`?tab=appeals`):** antrean banding penolakan dari aplikasi mobile supir lengkap dengan badge jumlah menunggu review. Klik **`Proses Banding`** untuk:
       - **Setujui & Alihkan:** memilih supir pengganti yang bebas bentrok (khusus `POOL_BOOKING`, dapat dilepas dulu ke antrean dispatch) + kirim notifikasi otomatis ke supir lama & pengganti.
       - **Tolak Banding:** wajib mengisi alasan penolakan; sistem mengirim notifikasi balik agar supir kembali mengonfirmasi tugas.
       - Semua keputusan tercatat permanen di Audit Log (`DRIVER_APPEAL_APPROVED` / `DRIVER_APPEAL_REJECTED`).
     - **Log Jadwal HRIS:** riwayat `SHIFT`, `LEAVE`, `SICK`, `PERMIT`, `OFF` dari HRIS Bridge.
   - **Kunci Tanggal Lampau:** tanggal (dan jam di mode Hari) yang sudah lewat otomatis diredupkan dan dikunci sehingga tidak dapat ditambahkan tugas baru maupun menjadi tujuan *drag-and-drop*.
   - **Kunci Jadwal Terkonfirmasi:** penugasan/booking yang sudah dikonfirmasi supir menampilkan ikon gembok **`Terjadwal · Terkunci`** dan dikunci dari *drag-and-drop*.
   - Gunakan drawer **`Tugaskan Supir Saja`** untuk penugasan Non-Pool / Direksi (termasuk pintasan untuk langsung beralih ke form **Booking Mobil Pool + Supir** bila dibutuhkan unit).

---

## 3. Armada & Aset (Fleet & Operational EAM)

1. **`/assets` (Asset Register EAM, Stock Opname QR & ERP Outbox):**
   - Tab **Asset Register:** Kelola daftar aset operasional lintas kelas (`VEHICLE`, `MACHINERY`, `IT_DEVICE`, `EQUIPMENT`, `FURNITURE`) beserta referensi finansial read-only dari ERP SYSPRO (`erp_ass_oid`, `erp_ass_id`, nilai buku).
   - Tab **Stock Opname QR:** Buat sesi opname, pantau hasil scan fisik dari Mobile, dan tutup sesi (`COMPLETED`).
   - Tab **ERP Outbox:** Pantau antrean perintah ke ERP (`PR_CREATE`, `ASSET_TRANSFER`, `ASSET_RETURN`, `ASSET_RETIRE`), jalankan *Process Now*, atau *Replay* item gagal. *(Proses `PR -> PO -> Receipt -> AP` tetap berlangsung di ERP SYSPRO.)*
2. **`/fleet` (Armada & Dokumen):**
   - Filter unit `OWNED` vs `RENTED`, lokasi pool, dan status.
   - Klik unit untuk membuka **Medical History Drawer** (riwayat *Work Order*, *Issue*, dokumen legal, program PM, dan skor kesehatan kendaraan).
   - Klik tombol menuju **`/master/fleet`** untuk CRUD lengkap 5 tab: **Kendaraan (+ Custom Fields)**, **Program Maintenance**, **Dokumen Legal (STNK/KIR/Asuransi/Kontrak)**, **Kartu E-Toll/BBM**, dan **Vendor Rental**.
3. **`/vendors` (Vendor Rental & Bengkel):**
   - Pantau daftar vendor, jumlah unit sewa aktif, peringatan kontrak jatuh tempo ≤ 60 hari, dan tambah vendor baru.

---

## 4. Perawatan & Insiden

1. **`/issues` (Issue Triage):**
   - Tinjau keluhan lapangan/inspeksi/DTC dalam tampilan **Kanban / Table**.
   - Item dengan penanda *Unsafe to Drive* langsung memblokir unit menjadi `MAINTENANCE`.
   - Pilih beberapa *Issue* ringan sekaligus untuk digabungkan (**Convert to Work Order**).
2. **`/maintenance` (Work Orders & PM):**
   - Tab **Work Orders:** Buat WO baru, perbarui status (`OPEN` → `IN_PROGRESS` / `WAITING_PARTS` → `COMPLETED`), dan pecah *line item* Jasa (*Labor*) / Suku Cadang (*Parts*).
   - Tab **PM Due:** Pantau unit yang masuk ambang `DUE_SOON` atau `OVERDUE` berdasarkan program perawatan.
3. **`/incidents` (Insiden & Tilang E-TLE):**
   - Tab **Insiden Lapangan:** Catat kronologi kecelakaan, mogok, kerusakan, atau kehilangan.
   - Tab **Tilang E-TLE:** Input surat tilang beserta waktu pelanggaran (`violation_at`) agar sistem melacak otomatis booking & pengemudi penanggung jawab.

---

## 5. BBM, Biaya & Laporan Perjalanan Pre/Post-Flight (`/fuel`, `/expenses`, `/reports`)

- **`/fuel` (BBM & E-Toll):** Pantau daftar kartu inventaris BBM/E-Toll, saldo gabungan, dan input transaksi BBM (`FUEL`).
- **`/expenses` (Biaya & TCO):** Tinjau perbandingan beban unit `OWNED` (penyusutan) vs `RENTED` (biaya sewa) + akumulasi WO, peringkat biaya per unit, dan catat biaya perjalanan (`ETOLL`, `PARKING`, `WASH`, `FINE`, `OTHER`).
- **`/reports` — Tab `Laporan Perjalanan Pre/Post-Flight` (Exception-First):**
  - Gunakan tombol filter 1-klik **`Perlu Tinjauan GA`** (`exceptions_only=true`) dan filter status **MEL** (`ALL` / `GO` / `GO_WITH_DEFECT` / `NO_GO`).
  - Lencana anomali per baris: **`NO_GO`** (kritis), **`GO + Defect`**, **`Low-Battery`** (putus sinyal `<= 10%`), **`Cek <20d`** (*pencil-whipping*), **`Anomali BBM`** (odo mundur / konsumsi tak wajar / bon di luar jam trip), **`Fatigue`**, dan **`Fallback Close`**.
  - Klik baris untuk membuka **`TripFlightDossierDrawer`**:
    - **Waktu & Telemetri:** Breakdown *Moving vs Standby Time*, `% Telemetry Coverage`, status baterai terakhir, badge *Fatigue Guard*, dan tombol **`Tutup Darurat (Fallback Close)`** bila HP supir mati total.
    - **Komparasi 5 Foto & Peta Kerusakan Bodi 2D (`CarDamageMapSvg`):** Pin lama abu-abu vs pin baru merah (klik pin untuk catatan & foto *signed URL*), *Signed Roadworthiness Statement*, *Acknowledged Open Defects*, serta metrik `km/L` & `Rp/km`.
    - **Technical Logbook (MEL):** Banner **Garansi Aktif (`flt_warranties`)** dan banner **Booking Terdampak 48 Jam** dengan tombol cepat **`Swap Unit`** & **`Buat Work Order`**.
  - Tab analitik lain: **True TCO per KM**, **Rekomendasi Carpool**, **Skor Kepatuhan Supir 90 Hari**, dan **Anomali BBM**.

---

## 6. Master Data (`/master/*`)

- **`/master/pools`:** Kelola lokasi pool, koordinat PostGIS (Lat/Lng), dan radius validasi *check-in*.
- **`/master/employees`:** Pantau cache data karyawan HRIS, status SIM, dan jadwal *shift*/cuti supir (*read-only* karena HRIS adalah sumber utama).
- **`/master/policies`:** Atur kebijakan operasional tenant (*buffer time*, toleransi *No-Show*, SLA approval, batas jam kerja supir, izin pinjam pribadi / supir eksternal, masa retensi UU PDP).
- **`/master/inspection-templates`:** Kelola item checklist inspeksi QR dinamis per kategori unit (misal item kabel *charger* khusus `EV`).
- **`/master/references`:** Kelola 6 kategori dropdown dinamis (`VEHICLE_CATEGORY`, `EXPENSE_TYPE`, `LEGAL_DOC_TYPE`, `OVERRIDE_REASON`, `ISSUE_CATEGORY`, `FUEL_TYPE`). Item bawaan sistem (`is_system`) dilindungi agar tidak terhapus.
