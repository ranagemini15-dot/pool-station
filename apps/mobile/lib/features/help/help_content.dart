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
    title: 'Panduan Supir (SOP v2.7)',
    tabsSummary: 'Tab: Tugas · Jadwal · Biaya · Insiden',
    summary:
        'Konfirmasi tugas baru, jalankan 5 tahap perjalanan Pool, patuhi GPS Watchdog 10 menit, dan unggah nota biaya.',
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
        title: '5 Tahap Perjalanan Pool',
        summary: 'Dari Terjadwalkan, Ceklist & QR, Timer Persisten, hingga Check-In.',
        steps: [
          MobileSopStep(
            step: 1,
            title: 'Mulai Tugas di Hari-H (Ceklist Kesiapan)',
            detail:
                'Pada tanggal jadwal, ketuk Mulai Tugas. Isi KM awal, saldo E-Toll, BBM, checklist kesiapan kendaraan, dan 4 foto kamera langsung. Setelah selesai, QR Gate Pass langsung terbuka otomatis.',
          ),
          MobileSopStep(
            step: 2,
            title: 'Pos Keluar (Scan Security)',
            detail:
                'Tunjukkan QR Gate Pass ke Pos Security untuk di-scan & menerima kunci fisik, STNK, serta kartu E-Toll.',
          ),
          MobileSopStep(
            step: 3,
            title: 'Jalan (Timer Persisten & GPS Watchdog)',
            detail:
                'Timer perjalanan (HH:MM:SS / X hari HH:MM:SS) & GPS Foreground aktif otomatis. Meski aplikasi ditutup berjam-jam atau berhari-hari, status & timer tetap berjalan saat app dibuka kembali. Offline queue menyimpan hingga 300 titik GPS.',
            tip: 'GPS mati ≥ 10 menit tanpa backfill tercatat pada kepatuhan 90 hari (ajukan Klarifikasi di banner tab Tugas).',
          ),
          MobileSopStep(
            step: 4,
            title: 'Pos Masuk (Check-In & Timer Berhenti)',
            detail:
                'Security memindai stiker QR permanen mobil (RETURNED_AT_GATE) sehingga timer perjalanan & GPS berhenti otomatis.',
          ),
          MobileSopStep(
            step: 5,
            title: 'Post-Check-In & Kunci < 30 Menit',
            detail:
                'Isi KM akhir (≥ KM awal), BBM, E-Toll, foto 4 sisi, lapor Issue bila ada, lalu serahkan kunci ke Pos Security maksimal 30 menit.',
          ),
        ],
      ),
      MobileSopGuide(
        id: 'm-drv-exp',
        title: 'Catat Biaya BBM & E-Toll',
        summary: 'Unggah setiap struk transaksi dari tab Biaya.',
        steps: [
          MobileSopStep(
            step: 1,
            title: 'Pilih Booking / Tugas Terkait',
            detail: 'Tautkan pengeluaran ke tiket Pool atau Tugas Direksi.',
          ),
          MobileSopStep(
            step: 2,
            title: 'Pilih Kategori & Foto Nota',
            detail:
                'Pilih FUEL, ETOLL, TIRE_REPAIR, PARKING, WASH, MEAL, FINE, atau OTHER dan wajib unggah foto struk.',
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
            title: 'Keluar + Kunci (CHECKED_OUT)',
            detail:
                'Verifikasi QR Gate Pass harus SAH dan Pre-Check-Out selesai. Serahkan Kunci, STNK, dan E-Toll lalu konfirmasi keluar.',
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
            title: 'Terima Kunci (< 30 Menit)',
            detail:
                'Periksa fisik Kunci Utama, STNK asli, dan kartu E-Toll lalu konfirmasi terima agar status menjadi COMPLETED.',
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
            title: 'Cek Detail Perjalanan & Risiko',
            detail:
                'Periksa tanggal, durasi, tujuan, mode pengemudi, serta banner EXTERNAL_DRIVER bila ada.',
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
                'Untuk Pool Board Gantt, Swap Unit, Emergency Override, Issue Triage, Work Order, dan Master Data gunakan aplikasi Web.',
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
                'Kelola Scope RBAC 3.5D, Kiosk Device Token, HRIS/ERP/WA Connectors, Webhook, dan Audit Log di Web /settings/*.',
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
];

const List<MobileFaqItem> kMobileFaqItems = [
  MobileFaqItem(
    id: 'mf-1',
    category: 'GPS & Sinyal',
    question: 'Bagaimana jika sinyal hilang di basement saat bertugas?',
    answer:
        'Untuk GPS supir, aplikasi menyimpan otomatis hingga 300 titik koordinat di antrean offline dan mengirimnya saat sinyal pulih. Untuk unggah form serah terima, pastikan indikator koneksi aktif sebelum menutup layar.',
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
