import '../../core/state/session_provider.dart';

class MobileSopStep {
  const MobileSopStep({
    required this.step,
    required this.title,
    required this.detail,
    this.tip,
  });

  final int step;
  final String title;
  final String detail;
  final String? tip;
}

class MobileSopGuide {
  const MobileSopGuide({
    required this.id,
    required this.title,
    required this.summary,
    required this.steps,
  });

  final String id;
  final String title;
  final String summary;
  final List<MobileSopStep> steps;
}

class MobileRoleGuide {
  const MobileRoleGuide({
    required this.role,
    required this.shortLabel,
    required this.title,
    required this.tabsSummary,
    required this.summary,
    required this.guides,
  });

  final AppRole role;
  final String shortLabel;
  final String title;
  final String tabsSummary;
  final String summary;
  final List<MobileSopGuide> guides;
}

class MobileStatusLegend {
  const MobileStatusLegend({
    required this.status,
    required this.group,
    required this.meaning,
    required this.action,
  });

  final String status;
  final String group;
  final String meaning;
  final String action;
}

class MobileFaqItem {
  const MobileFaqItem({
    required this.id,
    required this.category,
    required this.question,
    required this.answer,
  });

  final String id;
  final String category;
  final String question;
  final String answer;
}

class SupportContactItem {
  const SupportContactItem({
    required this.team,
    required this.scope,
    required this.hours,
    required this.contactValue,
  });

  final String team;
  final String scope;
  final String hours;
  final String contactValue;
}

const List<MobileRoleGuide> kMobileRoleGuides = [
  MobileRoleGuide(
    role: AppRole.user,
    shortLabel: 'Karyawan',
    title: 'Panduan Karyawan',
    tabsSummary: 'Tab: Armada · Insiden (+ tombol Booking)',
    summary:
        'Ajukan peminjaman kendaraan, lacak status QR Gate Pass, unduh Surat Jalan PDF, dan lapor insiden.',
    guides: [
      MobileSopGuide(
        id: 'm-user-book',
        title: 'Ajukan Peminjaman Kendaraan',
        summary: 'Dari tab Armada, ketuk tombol + Booking atau unit Tersedia.',
        steps: [
          MobileSopStep(
            step: 1,
            title: 'Pilih Unit & Lokasi Pool',
            detail:
                'Tentukan kendaraan, pool pengambilan, dan pool pengembalian.',
          ),
          MobileSopStep(
            step: 2,
            title: 'Tentukan Jadwal & Tujuan',
            detail:
                'Pilih tanggal dan slot jam kosong (07:00–18:00), lalu pilih OPERASIONAL atau PRIBADI.',
            tip: 'Slot biru/abu menandakan unit sudah dipesan atau diblokir buffer time.',
          ),
          MobileSopStep(
            step: 3,
            title: 'Pilih Mode Pengemudi',
            detail:
                'SELF (SIM aktif HRIS), INTERNAL_DRIVER, atau EXTERNAL_DRIVER (wajib KTP/SIM & Digital Waiver UU PDP).',
          ),
          MobileSopStep(
            step: 4,
            title: 'Pantau Jalur Approval',
            detail:
                'Dinas dalam kota ≤ 12 jam hari kerja langsung ke GA (1 lapis); luar kota, > 1 hari, akhir pekan, PRIBADI, atau supir luar melalui Atasan → GA (2 lapis).',
          ),
        ],
      ),
      MobileSopGuide(
        id: 'm-user-doc',
        title: 'Cetak PDF & Lapor Insiden',
        summary: 'Unduh Surat Jalan / Gate Pass atau laporkan kejadian darurat.',
        steps: [
          MobileSopStep(
            step: 1,
            title: 'Unduh Dokumen PDF',
            detail:
                'Buka kartu booking aktif untuk melihat QR Gate Pass dan mencetak Surat Jalan (A4) atau Gate Pass (Thermal 80mm).',
          ),
          MobileSopStep(
            step: 2,
            title: 'Lapor Insiden Lapangan',
            detail:
                'Buka tab Insiden, pilih unit, jenis kejadian (ACCIDENT, BREAKDOWN, DAMAGE, THEFT), kronologi, dan koordinat lokasi.',
          ),
        ],
      ),
    ],
  ),
  MobileRoleGuide(
    role: AppRole.driver,
    shortLabel: 'Supir',
    title: 'Panduan Supir (SOP v2.8)',
    tabsSummary: 'Tab: Tugas (+ Riwayat) · Jadwal · Biaya · Insiden',
    summary:
        'Akun Anda hanya menampilkan jadwal & tugas milik sendiri. Jalankan Pre/Post-Flight 2 langkah (5 foto berwatermark, Peta Kerusakan 2D, MEL), Auto-Draft SQLite, dan catat nota terikat kode trip.',
    guides: [
      MobileSopGuide(
        id: 'm-drv-ack',
        title: 'Konfirmasi Tugas & Banding',
        summary: 'Wajib direspons setiap ada penugasan Pool atau Direksi.',
        steps: [
          MobileSopStep(
            step: 1,
            title: 'Buka Kartu Menunggu Konfirmasi',
            detail:
                'Cek tanggal, jam, penumpang, dan lokasi tujuan pada tab Tugas atau Jadwal.',
          ),
          MobileSopStep(
            step: 2,
            title: 'Terima (Terjadwalkan) atau Banding',
            detail:
                'Ketuk Konfirmasi Terima agar tugas masuk jadwal & berstatus TERJADWALKAN (terkunci di web Admin GA). Tombol Mulai Tugas aktif saat Hari-H tanggal jadwal tiba. Jika sakit/bentrok, pilih Banding (min. 5 karakter alasan) untuk ditinjau Admin GA.',
          ),
        ],
      ),
      MobileSopGuide(
        id: 'm-drv-5step',
        title: '5 Tahap Pre/Post-Flight & MEL (Pool & Direksi)',
        summary: 'Kamera terpandu Anti-Galeri, Peta Kerusakan 2D, Offline Queue & status MEL.',
        steps: [
          MobileSopStep(
            step: 1,
            title: 'Pre-Flight 2 Langkah + Auto-Draft SQLite',
            detail:
                'Pada Hari-H, ketuk Mulai Tugas (timer anti-pencil-whipping berjalan). Bila ada temuan aktif, centang Acknowledge pada Banner Open Defects & ketuk Konfirmasi OK jika ada perbaikan WO. Lengkapi checklist dokumen/unit, 5 foto kamera terpandu (Anti-Galeri) dengan watermark otomatis, Peta Kerusakan Bodi 2D, dan Pernyataan Kelayakan Jalan.',
            tip: 'Semua isian & foto tersimpan otomatis di draft lokal SQLite agar tidak hilang bila HP sempat mati baterai.',
          ),
          MobileSopStep(
            step: 2,
            title: 'Pos Keluar (QR Gate Pass GP-BKG / GP-DRV)',
            detail:
                'QR Gate Pass langsung terbuka otomatis (dan bisa dibuka ulang dari kartu tugas berjalan). Tunjukkan ke Pos Security untuk mencatat jam keluar pool & serah kunci/STNK/E-Toll.',
          ),
          MobileSopStep(
            step: 3,
            title: 'Jalan (Timer Persisten, GPS + Baterai & Offline)',
            detail:
                'Timer perjalanan, GPS Foreground, dan telemetri baterai/charging berjalan otomatis walau aplikasi ditutup. Sinyal lemah/basement ditangani SQLite Offline Queue dengan sinkronisasi 2-tahap (Idempotency-Key).',
            tip: 'Jika HP mati total 0%, Admin GA / Security dapat menutup perjalanan via Tutup Darurat (Fallback Close) di Web /reports.',
          ),
          MobileSopStep(
            step: 4,
            title: 'Pos Masuk (Check-In & Timer Berhenti)',
            detail:
                'Security memindai stiker QR permanen mobil (RETURNED_AT_GATE) sehingga timer perjalanan & GPS berhenti otomatis.',
          ),
          MobileSopStep(
            step: 5,
            title: 'Post-Flight (5 Foto, 2D Pin & Status MEL)',
            detail:
                'Isi KM akhir (≥ KM awal), BBM, E-Toll, 5 foto akhir berwatermark, Peta Kerusakan Bodi 2D, lalu pilih status MEL: GO, GO_WITH_DEFECT (auto-tiket MEDIUM/LOW), atau NO_GO (auto-tiket CRITICAL & kunci MAINTENANCE) + 6 quick chips teknis. Serahkan kunci < 30 menit.',
          ),
        ],
      ),
      MobileSopGuide(
        id: 'm-drv-exp',
        title: 'Catat Biaya BBM & E-Toll (Terikat Kode Trip)',
        summary: 'Unggah setiap struk transaksi dari tab Biaya.',
        steps: [
          MobileSopStep(
            step: 1,
            title: 'Pilih Booking / Tugas Terkait',
            detail: 'Tautkan pengeluaran ke kode perjalanan Pool atau Tugas Direksi agar terhitung di laporan biaya & deteksi anomali BBM.',
          ),
          MobileSopStep(
            step: 2,
            title: 'Pilih Kategori & Foto Nota',
            detail:
                'Pilih FUEL, ETOLL, TIRE_REPAIR, PARKING, WASH, MEAL, FINE, atau OTHER dan wajib lampirkan foto struk jelas (kamera/galeri).',
          ),
        ],
      ),
    ],
  ),
  MobileRoleGuide(
    role: AppRole.security,
    shortLabel: 'Security',
    title: 'Panduan Security Pos Pool',
    tabsSummary: 'Tab: Gate QR · Opname QR · Armada',
    summary:
        'Validasi keberangkatan & serah kunci, scan stiker QR masuk 3 detik, penerimaan kunci fisik < 30 menit, dan Opname QR.',
    guides: [
      MobileSopGuide(
        id: 'm-sec-gate',
        title: 'SOP 3 Langkah Pos Gerbang',
        summary: 'Gunakan kartu Security SOP di tab Gate QR.',
        steps: [
          MobileSopStep(
            step: 1,
            title: 'Keluar + Kunci (GP-BKG / GP-DRV)',
            detail:
                'Verifikasi QR Gate Pass (Pool GP-BKG-... maupun Direksi GP-DRV-...) harus SAH dan Pre-Flight selesai. Serahkan Kunci, STNK, dan E-Toll lalu konfirmasi keluar.',
            tip: 'Khusus EXTERNAL_DRIVER, wajib cocokkan KTP & SIM asli di gerbang.',
          ),
          MobileSopStep(
            step: 2,
            title: 'Masuk — Scan QR Mobil (~3 Detik)',
            detail:
                'Pilih Masuk (QR Mobil) dan pindai stiker QR permanen mobil. Status menjadi RETURNED_AT_GATE dan GPS supir berhenti otomatis.',
          ),
          MobileSopStep(
            step: 3,
            title: 'Terima Kunci (< 30 Menit) & Fallback Close',
            detail:
                'Periksa fisik Kunci Utama, STNK asli, dan kartu E-Toll lalu konfirmasi terima agar COMPLETED. Jika HP supir mati total 0%, tutup perjalanan via Tutup Darurat (Fallback Close) di Web /reports.',
          ),
        ],
      ),
      MobileSopGuide(
        id: 'm-sec-opname',
        title: 'Stock Opname QR',
        summary: 'Pencocokan fisik aset pada sesi opname aktif.',
        steps: [
          MobileSopStep(
            step: 1,
            title: 'Pilih Sesi Opname Aktif',
            detail: 'Buka tab Opname QR lalu pilih sesi dari Admin GA.',
          ),
          MobileSopStep(
            step: 2,
            title: 'Scan & Catat Kondisi',
            detail:
                'Masukkan/scan kode QR aset dan catat status keberadaan serta kondisi fisiknya.',
          ),
        ],
      ),
    ],
  ),
  MobileRoleGuide(
    role: AppRole.approver,
    shortLabel: 'Approver',
    title: 'Panduan Atasan / Approver',
    tabsSummary: 'Tab: Approval · Armada · Opname QR',
    summary:
        'Setujui atau tolak pengajuan Jalur Ketat 2 Lapis milik tim dengan cepat agar SLA < 15 menit tercapai.',
    guides: [
      MobileSopGuide(
        id: 'm-app-review',
        title: 'Proses Persetujuan Tim',
        summary: 'Tinjau tiket PENDING_APPROVAL pada tab Approval.',
        steps: [
          MobileSopStep(
            step: 1,
            title: 'Cek Detail Perjalanan, Risiko & Skor 90 Hari',
            detail:
                'Periksa tanggal, durasi, tujuan, mode pengemudi, banner EXTERNAL_DRIVER bila ada, serta Skor Kepatuhan 90 Hari di Web /approvals.',
          ),
          MobileSopStep(
            step: 2,
            title: 'Setujui atau Tolak',
            detail:
                'Ketuk Setujui untuk meneruskan ke Admin GA, atau Tolak dengan catatan alasan yang jelas.',
          ),
        ],
      ),
    ],
  ),
  MobileRoleGuide(
    role: AppRole.adminGa,
    shortLabel: 'Admin GA',
    title: 'Panduan Admin / GA',
    tabsSummary: 'Tab: Armada · Approval · QR Pool · Opname QR · Insiden',
    summary:
        'Kontrol operasional lapangan cepat melalui Mobile; manajemen lengkap (Board, Issue, WO, TCO, Master) tersedia di Web Command Center.',
    guides: [
      MobileSopGuide(
        id: 'm-ga-ops',
        title: 'Monitoring & Eksekusi Cepat Lapangan',
        summary: 'Gunakan 5 tab terpadu untuk approval, gerbang QR, opname, dan insiden.',
        steps: [
          MobileSopStep(
            step: 1,
            title: 'Approval & Verifikasi QR Pool',
            detail:
                'Setujui antrean mendesak di tab Approval dan bantu verifikasi gerbang di tab QR Pool bila diperlukan.',
          ),
          MobileSopStep(
            step: 2,
            title: 'Sesi Stock Opname QR',
            detail:
                'Buat atau tutup sesi opname di tab Opname QR serta pantau hasil scan fisik aset.',
          ),
          MobileSopStep(
            step: 3,
            title: 'Fitur Lanjutan di Web Command Center',
            detail:
                'Untuk Pool Board Gantt, Swap Unit, Laporan Pre/Post-Flight (/reports + filter Perlu Tinjauan GA & Fallback Close), Fatigue Guard (/drivers/schedule), Issue Triage, Work Order, dan Master Data gunakan Web.',
          ),
        ],
      ),
    ],
  ),
  MobileRoleGuide(
    role: AppRole.superAdmin,
    shortLabel: 'Super Admin',
    title: 'Panduan Super Admin / IT',
    tabsSummary: 'Tab: Armada · Approval · QR Pool · Opname QR · Insiden',
    summary:
        'Akses penuh Mobile untuk uji operasional lapangan. Pengaturan RBAC, Kiosk Token, Integrasi, Webhook, dan Audit Log berada di Web.',
    guides: [
      MobileSopGuide(
        id: 'm-it-sync',
        title: 'Verifikasi Sinkronisasi RBAC & Sesi',
        summary: 'Gunakan ikon profil di AppBar untuk memeriksa versi izin efektif.',
        steps: [
          MobileSopStep(
            step: 1,
            title: 'Periksa Profil, RBAC & Sesi',
            detail:
                'Ketuk ikon profil kanan atas untuk melihat role aktif, jumlah izin efektif, dan menekan Sync (/auth/me).',
          ),
          MobileSopStep(
            step: 2,
            title: 'Konfigurasi Sistem di Web',
            detail:
                'Kelola Scope RBAC 3.5D, Kiosk Device Token, HRIS/ERP/WA Connectors, Object Storage Dinamis (MinIO/RustFS/GCS/S3), Webhook, dan Audit Log di Web /settings/*.',
          ),
        ],
      ),
    ],
  ),
];

const List<MobileStatusLegend> kMobileStatusLegends = [
  MobileStatusLegend(
    status: 'AVAILABLE',
    group: 'Armada',
    meaning: 'Unit sehat, berada di pool, dan siap dipakai.',
    action: 'Dapat langsung dibooking.',
  ),
  MobileStatusLegend(
    status: 'BOOKED',
    group: 'Armada',
    meaning: 'Slot sudah terjadwal untuk peminjaman lain.',
    action: 'Pilih slot waktu atau unit lain.',
  ),
  MobileStatusLegend(
    status: 'DUE_SOON',
    group: 'Armada',
    meaning: 'Mendekati jatuh tempo servis PM, STNK, KIR, atau kontrak.',
    action: 'Masih dapat digunakan dengan catatan.',
  ),
  MobileStatusLegend(
    status: 'MAINTENANCE',
    group: 'Armada',
    meaning: 'Unit sedang servis bengkel atau dikunci Issue kritis.',
    action: 'Tidak bisa dipilih hingga Work Order selesai.',
  ),
  MobileStatusLegend(
    status: 'OVERDUE',
    group: 'Armada',
    meaning: 'Unit terlambat kembali melewati jadwal.',
    action: 'Segera koordinasikan dengan GA / Pos Pool.',
  ),
  MobileStatusLegend(
    status: 'OUT_OF_SERVICE',
    group: 'Armada',
    meaning: 'Unit nonaktif atau kontrak rental berakhir.',
    action: 'Tidak dapat dipinjam.',
  ),
  MobileStatusLegend(
    status: 'PENDING_APPROVAL',
    group: 'Peminjaman',
    meaning: 'Menunggu persetujuan Atasan dan/atau Admin GA.',
    action: 'Pantau notifikasi approval.',
  ),
  MobileStatusLegend(
    status: 'APPROVED',
    group: 'Peminjaman',
    meaning: 'Tiket disetujui; menunggu Pre-Check-Out.',
    action: 'Isi Pre-Check-Out agar QR Gate Pass aktif.',
  ),
  MobileStatusLegend(
    status: 'CHECKED_OUT',
    group: 'Peminjaman',
    meaning: 'Unit resmi keluar gerbang (GPS supir aktif).',
    action: 'Jaga GPS tetap menyala selama perjalanan.',
  ),
  MobileStatusLegend(
    status: 'COMPLETED',
    group: 'Peminjaman',
    meaning: 'Post-Check-In & serah kunci ke Pos Security selesai.',
    action: 'Perjalanan telah ditutup.',
  ),
  MobileStatusLegend(
    status: 'AUTO_RELEASED',
    group: 'Peminjaman',
    meaning: 'Slot dilepas otomatis karena melewati batas No-Show.',
    action: 'Buat pengajuan baru jika masih diperlukan.',
  ),
  MobileStatusLegend(
    status: 'GO',
    group: 'MEL Post-Flight',
    meaning: 'Kendaraan layak jalan penuh setelah perjalanan selesai.',
    action: 'Unit siap langsung digunakan kembali (AVAILABLE).',
  ),
  MobileStatusLegend(
    status: 'GO_WITH_DEFECT',
    group: 'MEL Post-Flight',
    meaning: 'Ada catatan teknis ringan/sedang saat penutupan tugas.',
    action: 'Unit tetap AVAILABLE; tiket ops_issues dibuat otomatis untuk GA.',
  ),
  MobileStatusLegend(
    status: 'NO_GO',
    group: 'MEL Post-Flight',
    meaning: 'Kendaraan tidak layak jalan / berbahaya dikendarai.',
    action: 'Unit dikunci MAINTENANCE & tiket CRITICAL dibuat otomatis.',
  ),
];

const List<MobileFaqItem> kMobileFaqItems = [
  MobileFaqItem(
    id: 'mf-1',
    category: 'Offline & Baterai',
    question: 'Bagaimana jika sinyal hilang di basement atau HP sempat mati?',
    answer:
        'Aplikasi memakai SQLite Offline Queue v2 & Auto-Draft Form. Semua isian checklist, pin kerusakan, foto lokal, dan titik GPS disimpan aman lalu disinkronkan 2-tahap (Idempotency-Key) saat sinyal pulih. Jika muncul status CONFLICT (409), tinjau pesan server di banner antrean offline.',
  ),
  MobileFaqItem(
    id: 'mf-9',
    category: 'Offline & Baterai',
    question: 'Bagaimana jika HP supir mati total 0% baterai saat kembali ke pool?',
    answer:
        'Jam berangkat & telemetri baterai terakhir tetap tersimpan di server (lencana Low-Battery bila <= 10%). Admin GA atau Pos Security dapat menutup tugas melalui Tutup Darurat (Fallback Close) di Web /reports.',
  ),
  MobileFaqItem(
    id: 'mf-10',
    category: 'MEL & Inspeksi',
    question: 'Mengapa 5 foto Pre/Post-Flight tidak bisa diambil dari galeri HP?',
    answer:
        'Demi keaslian bukti lapangan (Anti-Galeri), kamera dikunci ke kamera langsung dengan bingkai panduan 5 sudut & burn-in watermark permanen (plat nomor, sudut, waktu WIB, GPS).',
  ),
  MobileFaqItem(
    id: 'mf-11',
    category: 'MEL & Inspeksi',
    question: 'Apa beda status MEL GO, GO_WITH_DEFECT, dan NO_GO?',
    answer:
        'GO = siap jalan kembali. GO_WITH_DEFECT = unit tetap AVAILABLE + tiket ops_issues otomatis. NO_GO = unit dikunci MAINTENANCE + tiket CRITICAL otomatis & muncul Garansi serta Booking Terdampak 48 Jam di Web /reports.',
  ),
  MobileFaqItem(
    id: 'mf-12',
    category: 'MEL & Inspeksi',
    question: 'Apa yang harus dilakukan jika muncul Banner Open Defects / Verifikasi WO?',
    answer:
        'Saat Pre-Flight, centang Acknowledge pada Banner Open Defects bila unit punya temuan aktif. Jika ada perbaikan Work Order yang baru selesai, ketuk Konfirmasi OK setelah memeriksa fisik kendaraan.',
  ),
  MobileFaqItem(
    id: 'mf-2',
    category: 'GPS & Sinyal',
    question: 'Kenapa muncul peringatan GPS mati ≥ 10 menit?',
    answer:
        'Saat status CHECKED_OUT, GPS HP operasional supir wajib aktif. Jika tercatat pelanggaran akibat kendala teknis, ketuk Klarifikasi di banner atas tab Tugas untuk ditinjau Admin GA.',
  ),
  MobileFaqItem(
    id: 'mf-3',
    category: 'GPS & Sinyal',
    question: 'Apakah GPS terus melacak setelah selesai kerja?',
    answer:
        'Tidak. Pelacakan GPS berhenti otomatis segera setelah Pos Security memindai stiker QR mobil saat masuk gerbang (RETURNED_AT_GATE) atau saat logout.',
  ),
  MobileFaqItem(
    id: 'mf-4',
    category: 'QR & Kunci',
    question: 'Kenapa QR Gate Pass belum bisa dipakai di pos gerbang?',
    answer:
        'Pastikan status tiket sudah APPROVED, pengemudi sudah mengisi Pre-Check-Out beserta 4 foto kamera, dan QR yang ditampilkan berasal dari tiket terbaru.',
  ),
  MobileFaqItem(
    id: 'mf-5',
    category: 'QR & Kunci',
    question: 'Kenapa ada batas waktu 30 menit saat kembali ke pool?',
    answer:
        'Setelah melewati gerbang masuk (RETURNED_AT_GATE), kunci fisik, STNK, dan kartu E-Toll wajib diserahkan ke Pos Security maksimal 30 menit agar status menjadi COMPLETED.',
  ),
  MobileFaqItem(
    id: 'mf-6',
    category: 'Tugas & Foto',
    question: 'Kenapa tombol Pre-Check-Out masih terkunci?',
    answer:
        'Formulir Pre-Check-Out terbuka sesuai Grace Time (default 60 menit sebelum jam berangkat). Hubungi Admin GA jika membutuhkan pelepasan darurat (Break-Glass).',
  ),
  MobileFaqItem(
    id: 'mf-7',
    category: 'Tugas & Foto',
    question: 'Apa beda Tugas Pool dan Tugas Direksi?',
    answer:
        'Tugas Pool menggunakan unit pool dengan 5 tahap SOP (Pre-Check-Out, QR Gate, GPS, Post-Check-In, Terima Kunci). Tugas Direksi hanya penugasan supir (Mulai Tugas → Selesai Tugas).',
  ),
  MobileFaqItem(
    id: 'mf-8',
    category: 'Tugas & Foto',
    question: 'Gagal unggah foto 4 sisi atau nota biaya?',
    answer:
        'Periksa izin Kamera pada pengaturan HP dan pastikan koneksi internet stabil. Jika berulang, laporkan ke Admin GA dengan mencantumkan Kode Booking.',
  ),
];

const List<SupportContactItem> kSupportContacts = [
  SupportContactItem(
    team: 'Pos Security Pool',
    scope: 'Kunci fisik, STNK, kartu E-Toll, verifikasi QR keluar/masuk gerbang.',
    hours: '24 Jam (Pos Gerbang Utama)',
    contactValue: 'Pos Gerbang Utama Pool',
  ),
  SupportContactItem(
    team: 'Admin GA / Pool Manager',
    scope: 'Dispatch darurat, swap unit, banding supir, E-TLE, klaim nota & dokumen.',
    hours: 'Senin–Jumat, 08:00–17:00 WIB (+ Hotline Darurat)',
    contactValue: 'ga-pool@poolstation.local',
  ),
  SupportContactItem(
    team: 'IT Support / Super Admin',
    scope: 'Login, reset password, hak akses RBAC, Kiosk Token, dan kendala aplikasi.',
    hours: 'Senin–Jumat, 08:00–17:00 WIB',
    contactValue: 'it-support@poolstation.local',
  ),
];
