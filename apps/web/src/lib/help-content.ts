import type { Permission } from "./rbac";
import type { UserRole } from "./types";

export interface SopStep {
  step: number;
  title: string;
  detail: string;
  tip?: string;
}

export interface SopWorkflow {
  id: string;
  title: string;
  summary: string;
  platform: "WEB" | "MOBILE" | "WEB_MOBILE" | "KIOSK";
  route?: string;
  routeLabel?: string;
  permission?: Permission;
  steps: SopStep[];
}

export interface RoleGuide {
  role: UserRole;
  shortLabel: string;
  title: string;
  summary: string;
  primaryPlatform: string;
  quickLinks: Array<{ label: string; href: string; permission?: Permission }>;
  workflows: SopWorkflow[];
}

export interface StatusLegendEntry {
  status: string;
  group: "Armada" | "Peminjaman" | "Perawatan & Insiden" | "Integrasi & Sistem";
  meaning: string;
  action: string;
}

export interface FaqItem {
  id: string;
  category:
    | "Peminjaman"
    | "QR & Pos Security"
    | "Supir & GPS"
    | "Biaya & Inspeksi"
    | "Admin & IT";
  question: string;
  answer: string;
  roles?: UserRole[];
}

export interface GlossaryItem {
  term: string;
  definition: string;
}

export interface SupportContact {
  team: string;
  scope: string;
  hours: string;
  channel: string;
}

export interface ContextualPageHelp {
  pathPattern: string;
  title: string;
  summary: string;
  steps: string[];
  tips: string[];
  relevantStatuses: string[];
}

export const ROLE_GUIDES: RoleGuide[] = [
  {
    role: "USER",
    shortLabel: "Karyawan",
    title: "Panduan User / Karyawan",
    summary:
      "Pengajuan peminjaman kendaraan via Portal Mandiri /book atau aplikasi Mobile, Pre-Check-Out, cetak dokumen, pembatalan, dan pelaporan insiden.",
    primaryPlatform: "Portal Web /book & Mobile",
    quickLinks: [
      { label: "Portal Booking Mandiri", href: "/book" },
      { label: "Daftar Bookings", href: "/bookings", permission: "view:bookings" },
      { label: "Insiden & E-TLE", href: "/incidents", permission: "view:incidents" },
    ],
    workflows: [
      {
        id: "user-booking",
        title: "Mengajukan Peminjaman Kendaraan",
        summary: "Gunakan Portal /book (tanpa install aplikasi) atau Mobile tab Armada.",
        platform: "WEB_MOBILE",
        route: "/book",
        routeLabel: "Buka /book",
        steps: [
          {
            step: 1,
            title: "Pilih Identitas & Lokasi Pool",
            detail:
              "Pada /book, cari nama/NIK karyawan HRIS. Pilih pool pengambilan dan pool pengembalian (one-way trip memerlukan persetujuan GA).",
          },
          {
            step: 2,
            title: "Tentukan Jadwal & Tujuan Perjalanan",
            detail:
              "Isi waktu berangkat/kembali lalu pilih OPERASIONAL (dinas, beban Cost Center) atau PRIBADI (prioritas di bawah dinas, selalu 2 lapis approval).",
            tip: "Sistem memvalidasi anti-bentrok 3 arah termasuk buffer time antar peminjaman.",
          },
          {
            step: 3,
            title: "Pilih Mode Pengemudi",
            detail:
              "SELF (validasi SIM HRIS), INTERNAL_DRIVER (supir kantor sesuai shift), atau EXTERNAL_DRIVER (wajib KTP/SIM & centang Digital Waiver UU PDP).",
          },
          {
            step: 4,
            title: "Pantau Jalur Approval Otomatis",
            detail:
              "Jalur Cepat (1 lapis langsung GA) untuk dinas dalam kota <= 12 jam di hari kerja; Jalur Ketat (Atasan -> GA) untuk luar kota, > 1 hari, akhir pekan, PRIBADI, atau EXTERNAL_DRIVER.",
          },
        ],
      },
      {
        id: "user-handover",
        title: "Pre-Check-Out, Pengambilan Kunci & Post-Check-In",
        summary: "Tahap serah terima kendaraan agar QR Gate Pass aktif dan tiket tertutup rapi.",
        platform: "WEB_MOBILE",
        steps: [
          {
            step: 1,
            title: "Isi Pre-Check-Out Sebelum Berangkat",
            detail:
              "Pengemudi aktual (SELF/EXTERNAL via link status /book, INTERNAL_DRIVER via Mobile) wajib mengisi KM awal, BBM, saldo E-Toll, checklist, dan foto 4 sisi.",
          },
          {
            step: 2,
            title: "Tunjukkan QR Gate Pass di Pos Security",
            detail:
              "Serahkan verifikasi QR Gate Pass untuk menerima kunci fisik, STNK asli, dan kartu E-Toll dari lemari kunci Pos Security.",
          },
          {
            step: 3,
            title: "Kembali & Isi Post-Check-In",
            detail:
              "Berhenti di gerbang agar Security memindai stiker QR mobil, parkirkan unit, isi KM/BBM/E-Toll/foto akhir, laporkan Issue bila ada, lalu serahkan kunci < 30 menit.",
          },
        ],
      },
    ],
  },
  {
    role: "DRIVER",
    shortLabel: "Driver",
    title: "Panduan Driver / Supir",
    summary:
      "Operasional harian supir melalui aplikasi Mobile: konfirmasi tugas, 5 tahap SOP v2.7, GPS Watchdog 10 menit, tugas Direksi, dan unggah nota biaya.",
    primaryPlatform: "Aplikasi Mobile (Tab Tugas, Jadwal, Biaya, Insiden)",
    quickLinks: [
      { label: "Jadwal Supir (Web)", href: "/drivers/schedule", permission: "view:drivers" },
    ],
    workflows: [
      {
        id: "driver-ack",
        title: "Konfirmasi Tugas Baru & Banding",
        summary: "Respons setiap penugasan Pool maupun Non-Pool Direksi di tab Tugas.",
        platform: "MOBILE",
        steps: [
          {
            step: 1,
            title: "Periksa Detail Penugasan",
            detail:
              "Buka kartu Menunggu Konfirmasi di tab Tugas untuk memeriksa jadwal, rute, dan penumpang.",
          },
          {
            step: 2,
            title: "Pilih Konfirmasi Terima atau Banding",
            detail:
              "Ketuk Konfirmasi Terima jika siap jalan. Jika berhalangan, pilih Banding, tentukan kategori, dan isi alasan minimal 5 karakter.",
          },
        ],
      },
      {
        id: "driver-5stage",
        title: "5 Tahap Perjalanan Pool & Direksi (SOP v2.8)",
        summary: "Alur Pre-Flight 2 Langkah, 5 foto berwatermark, Peta Kerusakan 2D, MEL Post-Flight & Offline Queue.",
        platform: "MOBILE",
        steps: [
          {
            step: 1,
            title: "Pre-Flight 2 Langkah + Auto-Draft SQLite",
            detail:
              "Pada Hari-H, ketuk Mulai Tugas (timer durasi anti-pencil-whipping langsung berjalan). Bila ada temuan aktif, centang Acknowledge pada Banner Open Defects & verifikasi perbaikan WO bila tersedia. Lengkapi checklist dokumen/unit, 5 foto kamera terpandu (Anti-Galeri) dengan burn-in watermark, Peta Kerusakan Bodi 2D, dan Pernyataan Kelayakan Jalan.",
            tip: "Seluruh isian & foto tersimpan otomatis di draft lokal SQLite agar tidak hilang bila HP sempat mati baterai.",
          },
          {
            step: 2,
            title: "Pos Keluar (QR Gate Pass GP-BKG / GP-DRV)",
            detail:
              "Tunjukkan QR Gate Pass yang terbit otomatis (dapat dibuka ulang dari kartu tugas berjalan) ke Pos Security untuk mencatat jam keluar pool & menerima kunci/STNK/E-Toll.",
          },
          {
            step: 3,
            title: "Jalan (GPS + Baterai & Offline Queue v2)",
            detail:
              "GPS Foreground, telemetri baterai/charging, dan timer persisten otomatis aktif saat CHECKED_OUT. Area blank spot ditangani SQLite Offline Queue dengan sync 2-tahap (Idempotency-Key).",
            tip: "Jika HP mati total 0%, Admin GA / Security dapat menutup perjalanan melalui Tutup Darurat (Fallback Close) di /reports.",
          },
          {
            step: 4,
            title: "Pos Masuk",
            detail:
              "Security memindai stiker QR permanen mobil (RETURNED_AT_GATE) sehingga timer perjalanan & GPS berhenti otomatis demi privasi.",
          },
          {
            step: 5,
            title: "Post-Flight (5 Foto Akhir, 2D Pin & Status MEL)",
            detail:
              "Isi KM akhir (>= KM awal), BBM, E-Toll, 5 foto akhir berwatermark, Peta Kerusakan Bodi 2D, lalu pilih status MEL: GO, GO_WITH_DEFECT (auto-tiket MEDIUM/LOW), atau NO_GO (auto-tiket CRITICAL & kunci MAINTENANCE) + 6 quick chips teknis. Serahkan kunci < 30 menit.",
          },
        ],
      },
      {
        id: "driver-expense",
        title: "Pelaporan Biaya BBM, E-Toll & Lainnya",
        summary: "Catat setiap pengeluaran operasional langsung dengan bukti nota.",
        platform: "MOBILE",
        steps: [
          {
            step: 1,
            title: "Buka Tab Biaya & Pilih Tugas Terkait",
            detail:
              "Hubungkan nota ke Booking Pool atau Penugasan Direksi yang sedang berjalan/selesai.",
          },
          {
            step: 2,
            title: "Pilih Kategori & Unggah Foto Struk",
            detail:
              "Pilih kategori (FUEL, ETOLL, TIRE_REPAIR, PARKING, WASH, MEAL, FINE, OTHER), isi nominal, dan wajib lampirkan foto struk jelas.",
          },
        ],
      },
    ],
  },
  {
    role: "SECURITY",
    shortLabel: "Security",
    title: "Panduan Security / Pos Pool",
    summary:
      "Pengawasan kunci/STNK/E-Toll di pos gerbang, layar monitor Mode Kiosk read-only, verifikasi QR keluar/masuk 3 detik, dan Stock Opname QR.",
    primaryPlatform: "Web Kiosk, /handover & Mobile Gate QR",
    quickLinks: [
      { label: "Serah Terima QR", href: "/handover", permission: "view:handover" },
      { label: "Mode Kiosk Board", href: "/board?kiosk=true", permission: "view:board" },
    ],
    workflows: [
      {
        id: "sec-gate-3step",
        title: "SOP 3 Langkah Pos Gerbang",
        summary: "Gunakan panel Security SOP di Web /handover atau tab Gate QR di Mobile.",
        platform: "WEB_MOBILE",
        route: "/handover",
        routeLabel: "Buka /handover",
        permission: "view:handover",
        steps: [
          {
            step: 1,
            title: "Keluar + Serah Kunci (GP-BKG / GP-DRV)",
            detail:
              "Verifikasi QR Gate Pass (Pool GP-BKG-... maupun Direksi GP-DRV-...) harus berstatus SAH. Pastikan Pre-Flight selesai, serahkan kunci/STNK/E-Toll, lalu konfirmasi keluar.",
            tip: "Untuk EXTERNAL_DRIVER, wajib cocokkan KTP & SIM asli dengan data di tiket.",
          },
          {
            step: 2,
            title: "Masuk Gerbang — Scan Stiker QR Mobil (~3 Detik)",
            detail:
              "Pilih mode Masuk (QR Mobil) dan pindai stiker QR permanen di kaca dalam/gantungan kunci. Status menjadi RETURNED_AT_GATE dan GPS supir otomatis berhenti.",
          },
          {
            step: 3,
            title: "Konfirmasi Terima Kunci Fisik (< 30 Menit)",
            detail:
              "Setelah pengemudi parkir dan Post-Flight, cek fisik Kunci Utama, STNK, dan kartu E-Toll lalu konfirmasi terima agar status menjadi COMPLETED. Bila HP supir mati total 0%, gunakan Tutup Darurat (Fallback Close) di Web /reports.",
          },
        ],
      },
      {
        id: "sec-kiosk",
        title: "Memantau Layar Mode Kiosk",
        summary: "Display 3 kolom besar (Di Pool, Sedang Di Luar, Di Bengkel) dengan auto-refresh 30 detik.",
        platform: "KIOSK",
        route: "/board?kiosk=true",
        routeLabel: "Buka Kiosk",
        permission: "view:board",
        steps: [
          {
            step: 1,
            title: "Gunakan Kiosk Device Token Read-Only",
            detail:
              "Layar pos berjalan terpisah dari akun admin. Hubungi IT/Super Admin jika token kedaluwarsa atau dicabut.",
          },
          {
            step: 2,
            title: "Pantau Warna Status Armada",
            detail:
              "Segera koordinasikan dengan Admin GA apabila terdapat unit bertanda OVERDUE (merah) atau alert keluar/masuk yang belum tervalidasi.",
          },
        ],
      },
    ],
  },
  {
    role: "APPROVER",
    shortLabel: "Approver",
    title: "Panduan Atasan / Approver",
    summary:
      "Persetujuan pengajuan peminjaman Jalur Ketat 2 Lapis di Web /approvals dan Mobile, serta pengaturan delegasi Plt/Acting saat cuti.",
    primaryPlatform: "Web /approvals & Mobile Tab Approval",
    quickLinks: [
      { label: "Antrean Approvals", href: "/approvals", permission: "view:approvals" },
      { label: "Pool Board", href: "/board", permission: "view:board" },
    ],
    workflows: [
      {
        id: "approver-review",
        title: "Menyetujui atau Menolak Pengajuan Tim",
        summary: "Proses tiket PENDING_APPROVAL yang memenuhi kriteria risiko 2 lapis.",
        platform: "WEB_MOBILE",
        route: "/approvals",
        routeLabel: "Buka /approvals",
        permission: "view:approvals",
        steps: [
          {
            step: 1,
            title: "Tinjau Kriteria Jalur Ketat",
            detail:
              "Periksa alasan pengajuan masuk Lapis 1: luar kota, durasi > 1 hari, akhir pekan/libur, PRIBADI, EXTERNAL_DRIVER, atau catatan pelanggaran GPS 90 hari.",
          },
          {
            step: 2,
            title: "Validasi Kebutuhan, Jadwal & Skor Kepatuhan 90 Hari",
            detail:
              "Periksa tujuan, tanggal/jam, penumpang, Cost Center, serta ringkasan Skor Kepatuhan 90 Hari (Sangat Baik / Baik / Perlu Pembinaan) pada header & kartu pengajuan di /approvals.",
          },
          {
            step: 3,
            title: "Pilih Setujui atau Tolak",
            detail:
              "Setujui meneruskan tiket ke Admin GA untuk penetapan akhir. Tolak wajib menyertakan alasan yang jelas bagi peminjam.",
          },
        ],
      },
      {
        id: "approver-delegation",
        title: "Delegasi Approval Sementara (Plt / Acting)",
        summary: "Pastikan SLA persetujuan tetap berjalan ketika Anda cuti atau dinas.",
        platform: "WEB",
        route: "/settings/users",
        routeLabel: "Kelola Delegasi",
        permission: "view:settings_users",
        steps: [
          {
            step: 1,
            title: "Tetapkan Pejabat Pengganti",
            detail:
              "Hubungi Admin GA/IT (atau buka tab Delegasi jika berwenang) untuk menunjuk pejabat pengganti beserta tanggal mulai & selesai (tidak boleh ke diri sendiri).",
          },
          {
            step: 2,
            title: "Akuntabilitas Audit Log",
            detail:
              "Seluruh keputusan selama masa Plt tetap tercatat atas nama eksekutor aktual pada Audit Log immutable.",
          },
        ],
      },
    ],
  },
  {
    role: "ADMIN_GA",
    shortLabel: "Admin GA",
    title: "Panduan Admin / GA (Pool Manager)",
    summary:
      "Kendali penuh operasional 6 grup alur proses: Pantau Harian, Pemesanan & Perjalanan, Biaya & Laporan, Perawatan & Insiden, Armada & Master Data, serta Pengaturan Sistem.",
    primaryPlatform: "Web Command Center & Mobile Admin",
    quickLinks: [
      { label: "Dashboard", href: "/dashboard", permission: "view:dashboard" },
      { label: "Pool Board", href: "/board", permission: "view:board" },
      { label: "Approvals & Dispatch", href: "/approvals", permission: "view:approvals" },
      { label: "Laporan Pre/Post-Flight", href: "/reports", permission: "view:expenses" },
      { label: "Asset Register (EAM)", href: "/assets", permission: "view:assets" },
      { label: "Issue Triage", href: "/issues", permission: "view:issues" },
      { label: "Work Orders & PM", href: "/maintenance", permission: "view:maintenance" },
    ],
    workflows: [
      {
        id: "ga-dispatch",
        title: "Dispatch, Swap Unit & Break-Glass Override",
        summary: "Atur alokasi akhir unit/supir dan tangani situasi darurat secara teraudit.",
        platform: "WEB",
        route: "/approvals",
        routeLabel: "Buka /approvals",
        permission: "view:approvals",
        steps: [
          {
            step: 1,
            title: "GA Dispatch Unit & Supir",
            detail:
              "Di /approvals, buka drawer Dispatch untuk mengecek ketersediaan real-time kendaraan dan supir sebelum finalisasi APPROVED.",
          },
          {
            step: 2,
            title: "Swap Unit Tanpa Membatalkan Tiket",
            detail:
              "Jika unit mendadak masuk bengkel atau diganti unit rental sementara, gunakan fitur Swap Unit dengan alasan tercatat.",
          },
          {
            step: 3,
            title: "Emergency Override (Break-Glass)",
            detail:
              "Gunakan hanya untuk kondisi darurat dari /bookings atau /board. Alasan override wajib diisi dan masuk Audit Log secara permanen.",
          },
        ],
      },
      {
        id: "ga-maintenance",
        title: "Issue Triage -> Work Order & PM Program",
        summary: "Kelola keluhan awal, perawatan berkala, dan kesehatan armada.",
        platform: "WEB",
        route: "/issues",
        routeLabel: "Buka /issues",
        permission: "view:issues",
        steps: [
          {
            step: 1,
            title: "Triage Issue dari Inspeksi & Lapangan",
            detail:
              "Di /issues, tinjau prioritas (LOW/MEDIUM/HIGH/CRITICAL). Penanda Unsafe to Drive langsung mengunci unit menjadi MAINTENANCE.",
          },
          {
            step: 2,
            title: "Konversi ke Work Order",
            detail:
              "Gabungkan beberapa Issue ringan menjadi satu Work Order di /maintenance lengkap dengan line item Jasa (Labor) dan Suku Cadang (Parts).",
          },
          {
            step: 3,
            title: "Pantau Medical History & PM Due",
            detail:
              "Buka Medical History Drawer dari /fleet atau /maintenance untuk meninjau riwayat servis, dokumen legal, dan jadwal PM.",
          },
        ],
      },
      {
        id: "ga-eam",
        title: "Asset Register (EAM), Stock Opname QR & ERP Outbox",
        summary: "Kelola aset operasional selaras dengan batas tanggung jawab ERP SYSPRO.",
        platform: "WEB",
        route: "/assets",
        routeLabel: "Buka /assets",
        permission: "view:assets",
        steps: [
          {
            step: 1,
            title: "Kelola Sesi Stock Opname QR",
            detail:
              "Buat sesi opname di tab Stock Opname, pantau hasil scan fisik dari Mobile, lalu tutup sesi menjadi COMPLETED.",
          },
          {
            step: 2,
            title: "Pantau Antrean ERP Outbox",
            detail:
              "Periksa tab ERP Outbox untuk pengiriman perintah PR_CREATE, ASSET_TRANSFER, ASSET_RETURN, atau ASSET_RETIRE. Proses PR -> PO -> Receipt -> AP tetap berada di ERP SYSPRO.",
          },
        ],
      },
      {
        id: "ga-trip-reports",
        title: "Laporan Perjalanan Pre/Post-Flight & MEL (v2.8)",
        summary: "Audit exception-first, Peta Kerusakan 2D, Garansi Aktif, Swap 48 Jam & Fallback Close.",
        platform: "WEB",
        route: "/reports",
        routeLabel: "Buka /reports",
        permission: "view:expenses",
        steps: [
          {
            step: 1,
            title: "Filter 1-Klik Perlu Tinjauan GA & Status MEL",
            detail:
              "Aktifkan filter Perlu Tinjauan GA (exceptions_only) dan filter GO / GO_WITH_DEFECT / NO_GO untuk fokus pada trip beranomali (Low-Battery, Cek <20d, Anomali BBM, Fatigue, Fallback Close).",
          },
          {
            step: 2,
            title: "Tinjau Trip Dossier & Peta Kerusakan Bodi 2D",
            detail:
              "Klik baris untuk memeriksa Moving vs Standby Time, % Telemetry Coverage, komparasi 5 foto Pre vs Post, Peta Kerusakan 2D (pin abu-abu vs merah), Pernyataan Kelayakan, serta km/L & Rp/km.",
          },
          {
            step: 3,
            title: "Tindak Lanjut NO_GO, Garansi & Tutup Darurat",
            detail:
              "Pada tiket NO_GO, tinjau banner Garansi Aktif dan Booking Terdampak 48 Jam untuk langsung Swap Unit atau Buat Work Order. Gunakan Tutup Darurat (Fallback Close) bila HP supir mati total.",
          },
        ],
      },
      {
        id: "ga-master",
        title: "Pengelolaan Master Data & Kebijakan",
        summary: "Konfigurasi pool, jadwal supir, template inspeksi QR, dan referensi dinamis.",
        platform: "WEB",
        route: "/master/policies",
        routeLabel: "Buka Policies",
        permission: "view:master",
        steps: [
          {
            step: 1,
            title: "Lokasi Pool & Kebijakan Tenant",
            detail:
              "Atur koordinat PostGIS dan radius check-in di /master/pools, serta buffer time, SLA approval, dan retensi PII di /master/policies.",
          },
          {
            step: 2,
            title: "Template Checklist & Referensi Dinamis",
            detail:
              "Sesuaikan item inspeksi per kategori unit di /master/inspection-templates dan 6 kategori dropdown di /master/references.",
          },
        ],
      },
    ],
  },
  {
    role: "SUPER_ADMIN",
    shortLabel: "Super Admin / IT",
    title: "Panduan Super Admin / IT",
    summary:
      "Administrasi RBAC 3.5D, penerbitan Kiosk Device Token, Integration Hub (HRIS/ERP/WA/GPS), Webhooks, Custom Fields, dan Audit Log immutable.",
    primaryPlatform: "Web — Grup Pengaturan Sistem",
    quickLinks: [
      { label: "User, Scopes & Kiosk", href: "/settings/users", permission: "view:settings_users" },
      { label: "Matriks RBAC", href: "/settings/rbac", permission: "view:settings_users" },
      { label: "Integration Hub", href: "/settings/integrations", permission: "view:settings_integrations" },
      { label: "Webhooks", href: "/settings/webhooks", permission: "view:settings_webhooks" },
      { label: "Custom Fields", href: "/settings/custom-fields", permission: "view:settings_custom_fields" },
      { label: "Audit Log", href: "/audit", permission: "view:audit" },
    ],
    workflows: [
      {
        id: "it-rbac",
        title: "RBAC 3.5D Scopes, Custom Roles & Kiosk Token",
        summary: "Kontrol akses granular per pool, divisi, dan kepemilikan armada.",
        platform: "WEB",
        route: "/settings/users",
        routeLabel: "Buka /settings/users",
        permission: "view:settings_users",
        steps: [
          {
            step: 1,
            title: "Tetapkan Data Scope Pengguna",
            detail:
              "Gunakan kombinasi Role + Scope (ALL_TENANT, POOL, DEPARTMENT, OWNERSHIP) beserta Extra Allow atau Explicit Deny bila diperlukan.",
          },
          {
            step: 2,
            title: "Terbitkan Kiosk Device Token",
            detail:
              "Pada tab Sessions & Kiosk Tokens, pilih pool lalu terbitkan token read-only. Salin plaintext token segera karena hanya tampil 1 kali.",
          },
          {
            step: 3,
            title: "Cabut Sesi & Reset Password",
            detail:
              "Lakukan Force Logout / Revoke sesi untuk perangkat hilang atau karyawan resign dengan menyertakan alasan wajib.",
          },
        ],
      },
      {
        id: "it-integration",
        title: "Integration Hub, Object Storage Dinamis & Webhooks",
        summary: "Kelola konektor HRIS/ERP/WA/GPS, hot-swap MinIO/RustFS/GCS/S3, serta delivery log webhook.",
        platform: "WEB",
        route: "/settings/integrations",
        routeLabel: "Buka Integrations",
        permission: "view:settings_integrations",
        steps: [
          {
            step: 1,
            title: "Konfigurasi Konektor Aman",
            detail:
              "Kredensial dienkripsi AES-256-GCM dan selalu tampil [REDACTED] pada API maupun Audit Log. Gunakan Test Connection & Dry-Run Field Mapping sebelum sync.",
          },
          {
            step: 2,
            title: "Object Storage Dinamis (Hot-Swap Tanpa Restart)",
            detail:
              "Pada tab Object Storage, atur provider aktif (MinIO, RustFS, GCS, AWS S3, Cloudflare R2, atau Local Disk). Media memakai Signed URL & server menolak path lokal HP (HTTP 422 LOCAL_MEDIA_PATH_FORBIDDEN).",
          },
          {
            step: 3,
            title: "Manual Sync HRIS",
            detail:
              "Jalankan sinkronisasi karyawan, hierarki approval, supir, dan rentang tanggal kehadiran dari HRIS Bridge.",
          },
          {
            step: 4,
            title: "Rotasi Secret & Replay Webhook",
            detail:
              "Di /settings/webhooks, gunakan Rotate Secret (grace window 24 jam) dan Replay pada item DELIVERY/FAILED/DEAD_LETTER.",
          },
        ],
      },
      {
        id: "it-audit",
        title: "Pemeriksaan Audit Log & Akses PII",
        summary: "Penelusuran perubahan data yang bersifat append-only / immutable.",
        platform: "WEB",
        route: "/audit",
        routeLabel: "Buka /audit",
        permission: "view:audit",
        steps: [
          {
            step: 1,
            title: "Bandingkan Diff Sebelum & Sesudah",
            detail:
              "Gunakan filter modul/aksi/tanggal lalu klik baris untuk membuka AuditDiffViewer (before_data vs after_data).",
          },
          {
            step: 2,
            title: "Audit Akses PII & Ekspor CSV",
            detail:
              "Pembukaan data KTP/SIM EXTERNAL_DRIVER tercatat sebagai PII_VIEWED; unduhan CSV Audit Log juga dicatat otomatis.",
          },
        ],
      },
    ],
  },
];

export const STATUS_LEGEND_ENTRIES: StatusLegendEntry[] = [
  {
    status: "AVAILABLE",
    group: "Armada",
    meaning: "Unit layak jalan, berada di pool, dan siap dipinjam.",
    action: "Dapat langsung dipilih saat pengajuan booking.",
  },
  {
    status: "BOOKED",
    group: "Armada",
    meaning: "Slot waktu sudah terisi oleh peminjaman terjadwal.",
    action: "Pilih slot waktu atau unit lain agar tidak bentrok.",
  },
  {
    status: "IN_USE",
    group: "Armada",
    meaning: "Unit sedang digunakan di luar pool.",
    action: "Pantau estimasi jam kembali pada /board atau /map.",
  },
  {
    status: "DUE_SOON",
    group: "Armada",
    meaning: "Mendekati jatuh tempo servis PM, STNK, KIR, asuransi, atau kontrak sewa.",
    action: "Masih dapat dipakai dengan peringatan; GA perlu menjadwalkan tindak lanjut.",
  },
  {
    status: "MAINTENANCE",
    group: "Armada",
    meaning: "Unit diblokir bengkel atau terkunci oleh Issue kritis (Unsafe to Drive).",
    action: "Tidak dapat dibooking hingga Work Order diselesaikan.",
  },
  {
    status: "OVERDUE",
    group: "Armada",
    meaning: "Kendaraan terlambat kembali melewati jadwal.",
    action: "Hubungi peminjam/supir segera; pertimbangkan Swap Unit untuk booking berikutnya.",
  },
  {
    status: "OUT_OF_SERVICE",
    group: "Armada",
    meaning: "Unit nonaktif sementara/permanen atau kontrak sewa vendor berakhir.",
    action: "Evaluasi perpanjangan kontrak atau remarketing di /master/fleet.",
  },
  {
    status: "PENDING_APPROVAL",
    group: "Peminjaman",
    meaning: "Tiket menunggu persetujuan Atasan Langsung dan/atau Admin GA.",
    action: "Proses segera di /approvals agar target SLA < 15 menit tercapai.",
  },
  {
    status: "APPROVED",
    group: "Peminjaman",
    meaning: "Pengajuan disetujui; menunggu pengemudi mengisi Pre-Check-Out.",
    action: "Selesaikan Pre-Check-Out agar QR Gate Pass aktif di Pos Security.",
  },
  {
    status: "CHECKED_OUT",
    group: "Peminjaman",
    meaning: "Kunci diserahkan Pos Security; unit resmi keluar gerbang & GPS aktif.",
    action: "Pastikan kembali sesuai jadwal dan serahkan kunci < 30 menit pasca masuk.",
  },
  {
    status: "COMPLETED",
    group: "Peminjaman",
    meaning: "Post-Check-In selesai dan kunci/STNK/E-Toll sudah diterima Pos Security.",
    action: "Tidak ada tindakan lanjutan; odometer telah memperbarui jadwal PM.",
  },
  {
    status: "AUTO_RELEASED",
    group: "Peminjaman",
    meaning: "Tiket dilepas otomatis karena melewati batas toleransi No-Show.",
    action: "Ajukan pemesanan baru bila kendaraan masih diperlukan.",
  },
  {
    status: "CRITICAL",
    group: "Perawatan & Insiden",
    meaning: "Issue prioritas tertinggi atau insiden berdampak keselamatan.",
    action: "Segera lakukan triage di /issues dan jadwalkan penanganan darurat.",
  },
  {
    status: "IN_PROGRESS",
    group: "Perawatan & Insiden",
    meaning: "Work Order atau pekerjaan bengkel sedang dikerjakan.",
    action: "Pantau estimasi selesai dan catatan biaya Jasa/Parts.",
  },
  {
    status: "WAITING_PARTS",
    group: "Perawatan & Insiden",
    meaning: "Pengerjaan tertunda menunggu ketersediaan suku cadang.",
    action: "Koordinasikan pengadaan PR di ERP SYSPRO bila stok belum tersedia.",
  },
  {
    status: "FAILED",
    group: "Integrasi & Sistem",
    meaning: "Pengiriman webhook atau antrean ERP Outbox mengalami kegagalan.",
    action: "Periksa log error lalu gunakan tombol Replay setelah endpoint pulih.",
  },
  {
    status: "CONNECTED",
    group: "Integrasi & Sistem",
    meaning: "Konektor eksternal aktif dan lulus uji koneksi.",
    action: "Pantau jadwal sinkronisasi berkala dan log pengiriman.",
  },
  {
    status: "GO",
    group: "Perawatan & Insiden",
    meaning: "Hasil Post-Flight MEL: kendaraan layak jalan penuh.",
    action: "Unit siap langsung kembali berstatus AVAILABLE.",
  },
  {
    status: "GO_WITH_DEFECT",
    group: "Perawatan & Insiden",
    meaning: "Hasil Post-Flight MEL: ada catatan teknis ringan/sedang.",
    action: "Unit tetap AVAILABLE; tiket ops_issues otomatis dibuat untuk ditinjau GA.",
  },
  {
    status: "NO_GO",
    group: "Perawatan & Insiden",
    meaning: "Hasil Post-Flight MEL: kendaraan tidak layak jalan.",
    action: "Unit dikunci MAINTENANCE, tiket CRITICAL dibuat, segera cek Garansi & Booking Terdampak 48 Jam.",
  },
];

export const FAQ_ITEMS: FaqItem[] = [
  {
    id: "faq-409",
    category: "Peminjaman",
    question: "Mengapa muncul error 409 Conflict padahal jam di kalender terlihat kosong?",
    answer:
      "Validasi Anti-Bentrok 3 Arah menghitung buffer time (default 30 menit sesudah selesai), bentrok jadwal Work Order bengkel, serta jadwal cuti/shift supir HRIS. Cek tampilan detail di /board.",
    roles: ["USER", "APPROVER", "ADMIN_GA"],
  },
  {
    id: "faq-routing",
    category: "Peminjaman",
    question: "Kapan booking masuk 1 lapis (langsung GA) vs 2 lapis (Atasan -> GA)?",
    answer:
      "Jalur Cepat 1 lapis berlaku untuk dinas OPERASIONAL dalam kota, hari kerja, durasi <= 12 jam, dan riwayat GPS bersih. Luar kota, > 1 hari, akhir pekan, PRIBADI, EXTERNAL_DRIVER, atau pelanggaran GPS 90 hari masuk Jalur Ketat 2 lapis.",
    roles: ["USER", "APPROVER", "ADMIN_GA"],
  },
  {
    id: "faq-cancel",
    category: "Peminjaman",
    question: "Apakah tiket yang sudah disetujui bisa dibatalkan?",
    answer:
      "Pembatalan dapat dilakukan sebelum status CHECKED_OUT. Jika unit sudah keluar gerbang, hubungi Admin GA untuk penyesuaian dengan alasan tercatat di Audit Log.",
    roles: ["USER", "ADMIN_GA"],
  },
  {
    id: "faq-grace",
    category: "QR & Pos Security",
    question: "Mengapa formulir Pre-Check-Out di HP supir belum terbuka?",
    answer:
      "Sistem menerapkan Grace Time Pre-Check-Out (default 60 menit sebelum jam keberangkatan). Untuk penugasan darurat, Admin GA dapat menggunakan mekanisme Break-Glass.",
    roles: ["DRIVER", "USER", "ADMIN_GA"],
  },
  {
    id: "faq-qr-invalid",
    category: "QR & Pos Security",
    question: "Mengapa QR Gate Pass ditolak di Pos Security?",
    answer:
      "Pastikan tiket berstatus APPROVED (bukan PENDING_APPROVAL/AUTO_RELEASED), Pre-Check-Out sudah selesai beserta foto, dan kode QR yang dipindai adalah milik tiket terbaru.",
    roles: ["SECURITY", "USER", "DRIVER", "ADMIN_GA"],
  },
  {
    id: "faq-key-30",
    category: "QR & Pos Security",
    question: "Mengapa muncul alarm batas waktu serah kunci 30 menit?",
    answer:
      "Setelah mobil melewati gerbang masuk (RETURNED_AT_GATE), kunci fisik, STNK, dan kartu E-Toll wajib diterima kembali oleh Pos Security maksimal dalam 30 menit untuk menutup tiket menjadi COMPLETED.",
    roles: ["SECURITY", "DRIVER", "USER", "ADMIN_GA"],
  },
  {
    id: "faq-kiosk",
    category: "QR & Pos Security",
    question: "Apa yang harus dilakukan jika layar Mode Kiosk menampilkan error token?",
    answer:
      "Mode Kiosk (/board?kiosk=true) memakai Kiosk Device Token read-only yang terpisah dari akun admin. Minta IT/Super Admin menerbitkan token baru di /settings/users.",
    roles: ["SECURITY", "ADMIN_GA", "SUPER_ADMIN"],
  },
  {
    id: "faq-gps-10",
    category: "Supir & GPS",
    question: "Bagaimana aturan GPS Watchdog 10 menit dan sinyal di basement?",
    answer:
      "GPS HP operasional supir wajib aktif sejak CHECKED_OUT hingga RETURNED_AT_GATE. Sinyal hilang sementara tersimpan hingga 300 titik untuk backfill otomatis. Jika tetap tercatat pelanggaran, ajukan Klarifikasi dari banner tab Tugas.",
    roles: ["DRIVER", "ADMIN_GA"],
  },
  {
    id: "faq-gps-privacy",
    category: "Supir & GPS",
    question: "Apakah GPS tetap aktif setelah tugas selesai?",
    answer:
      "Tidak. Begitu petugas Security memindai stiker QR mobil saat masuk gerbang (RETURNED_AT_GATE), pelacakan GPS di aplikasi Mobile berhenti otomatis.",
    roles: ["DRIVER", "SECURITY"],
  },
  {
    id: "faq-appeal",
    category: "Supir & GPS",
    question: "Apa yang dilakukan jika supir sedang sakit/bentrok saat mendapat tugas baru?",
    answer:
      "Jangan abaikan tiket. Tekan Banding pada kartu tugas di tab Tugas, pilih kategori, dan isi alasan minimal 5 karakter agar Admin GA segera mengalihkan tugas ke supir pengganti.",
    roles: ["DRIVER", "ADMIN_GA"],
  },
  {
    id: "faq-issue",
    category: "Biaya & Inspeksi",
    question: "Bagaimana cara melaporkan kerusakan mobil saat pengembalian?",
    answer:
      "Pada formulir Post-Check-In, centang Laporkan Kerusakan / Issue Unit. Tandai Unsafe to Drive hanya jika mobil berbahaya dikendarai agar unit langsung dikunci MAINTENANCE.",
    roles: ["USER", "DRIVER", "ADMIN_GA"],
  },
  {
    id: "faq-hris",
    category: "Admin & IT",
    question: "Mengapa karyawan baru belum muncul di pencarian /book atau /master/employees?",
    answer:
      "Data karyawan berasal dari sinkronisasi HRIS Bridge. Minta Super Admin / IT menjalankan Manual Sync HRIS di /settings/integrations.",
    roles: ["ADMIN_GA", "SUPER_ADMIN"],
  },
  {
    id: "faq-erp",
    category: "Admin & IT",
    question: "Di mana proses PR -> PO -> Receipt -> AP dan pembayaran bengkel dilakukan?",
    answer:
      "Seluruh siklus pengadaan formal (PR -> PO -> Receipt -> AP) dan akuntansi aset tetap berada di ERP SYSPRO. Pool Station berfungsi sebagai Operational Execution Layer dan mengirim perintah melalui ERP Outbox di /assets.",
    roles: ["ADMIN_GA", "SUPER_ADMIN"],
  },
  {
    id: "faq-webhook",
    category: "Admin & IT",
    question: "Bagaimana menangani Webhook atau ERP Outbox berstatus FAILED?",
    answer:
      "Periksa log respons error pada /settings/webhooks atau tab ERP Outbox di /assets. Setelah sistem tujuan pulih, tekan tombol Replay untuk mengirim ulang.",
    roles: ["SUPER_ADMIN", "ADMIN_GA"],
  },
  {
    id: "faq-mel",
    category: "Biaya & Inspeksi",
    question: "Apa arti status MEL GO, GO_WITH_DEFECT, dan NO_GO pada Post-Flight?",
    answer:
      "GO berarti unit siap jalan kembali. GO_WITH_DEFECT menjaga unit AVAILABLE sambil membuat tiket ops_issues (MEDIUM/LOW). NO_GO membuat tiket CRITICAL, mengunci unit ke MAINTENANCE, dan memunculkan Garansi Aktif serta Booking Terdampak 48 Jam.",
    roles: ["DRIVER", "SECURITY", "ADMIN_GA"],
  },
  {
    id: "faq-fallback",
    category: "Supir & GPS",
    question: "Bagaimana jika HP supir mati total 0% baterai sebelum menutup tugas?",
    answer:
      "Isian & foto sebelumnya aman di offline_form_drafts SQLite. Setelah kembali di pool, Admin GA atau Security dapat menutup perjalanan melalui tombol Tutup Darurat (Fallback Close) di /reports dengan wajib mengisi alasan.",
    roles: ["DRIVER", "SECURITY", "ADMIN_GA"],
  },
  {
    id: "faq-anti-gallery",
    category: "Biaya & Inspeksi",
    question: "Mengapa 5 foto Pre/Post-Flight tidak bisa diunggah dari galeri HP?",
    answer:
      "Demi integritas bukti inspeksi (Anti-Galeri), kamera dikunci ke ImageSource.camera dengan bingkai panduan dan burn-in watermark permanen (plat nomor, sudut, waktu WIB, koordinat GPS).",
    roles: ["DRIVER", "ADMIN_GA"],
  },
  {
    id: "faq-storage",
    category: "Admin & IT",
    question: "Bagaimana cara memindahkan server penyimpanan foto (MinIO / RustFS / GCS / S3)?",
    answer:
      "Buka /settings/integrations -> tab Object Storage. Pilih provider baru, isi endpoint S3 API & bucket, simpan kredensial terenkripsi AES-256-GCM, lalu uji koneksi tanpa restart server.",
    roles: ["SUPER_ADMIN"],
  },
];

export const GLOSSARY_ITEMS: GlossaryItem[] = [
  {
    term: "Anti-Bentrok 3 Arah",
    definition:
      "Validasi otomatis untuk mencegah tumpang tindih pada unit kendaraan (+ buffer time), jadwal Work Order bengkel, dan shift/cuti supir HRIS.",
  },
  {
    term: "Break-Glass / Override",
    definition:
      "Aksi darurat khusus ADMIN_GA / SUPER_ADMIN untuk menerbitkan tiket atau memindahkan jadwal dengan wajib mengisi alasan yang tercatat permanen di Audit Log.",
  },
  {
    term: "Buffer Time",
    definition:
      "Jeda waktu pengaman antar peminjaman (default 30 menit, tampil berarsir diagonal di Pool Board).",
  },
  {
    term: "EAM (Operational EAM)",
    definition:
      "Pengelolaan aset operasional (ast_assets) termasuk kendaraan, mesin, IT device, dan perlengkapan beserta QR Stock Opname di menu /assets.",
  },
  {
    term: "Gate Pass QR",
    definition:
      "Kode QR tiket perjalanan yang terbit setelah Pre-Check-Out selesai dan divalidasi oleh Pos Security saat keberangkatan.",
  },
  {
    term: "Grace Time Pre-Check-Out",
    definition:
      "Batas waktu paling awal pengemudi boleh membuka form Pre-Check-Out sebelum jadwal berangkat (default 60 menit).",
  },
  {
    term: "Issue Triage",
    definition:
      "Antrean temuan kerusakan awal (/issues) sebelum digabungkan atau dikonversi menjadi Work Order bengkel (/maintenance).",
  },
  {
    term: "Kiosk Device Token",
    definition:
      "Token read-only terikat satu pool untuk layar monitor Pos Security (/board?kiosk=true), terpisah dari akun login admin.",
  },
  {
    term: "RBAC 3.5D",
    definition:
      "Model hak akses berbasis Role + Permission + Data Scope (Pool/Department/Ownership) + Extra Allow dan Explicit Deny.",
  },
  {
    term: "Swap Unit",
    definition:
      "Pengalihan unit kendaraan pada tiket yang sudah disetujui/berjalan tanpa membatalkan tiket peminjam.",
  },
  {
    term: "True TCO",
    definition:
      "Total biaya operasional armada: penyusutan atau sewa + BBM + E-Toll + perawatan/Work Order + insiden/tilang.",
  },
  {
    term: "UU PDP & PII_VIEWED",
    definition:
      "Perlindungan data pribadi KTP/SIM EXTERNAL_DRIVER dengan Digital Waiver, enkripsi, dan pencatatan audit setiap kali data asli dibuka.",
  },
  {
    term: "MEL (GO / GO_WITH_DEFECT / NO_GO)",
    definition:
      "Status kelaikan kendaraan pasca-trip (Minimum Equipment List). NO_GO otomatis membuat tiket CRITICAL dan mengunci unit ke MAINTENANCE.",
  },
  {
    term: "Anti-Pencil-Whipping",
    definition:
      "Timer durasi pengisian Pre-Flight & pernyataan kelayakan jalan. Pengisian kurang dari 20 detik ditandai Cek <20d di /reports.",
  },
  {
    term: "Auto-Draft SQLite & Fallback Close",
    definition:
      "Auto-save form Pre/Post-Flight ke SQLite lokal (tahan HP mati) serta penutupan darurat oleh GA/Security bila HP supir mati total 0%.",
  },
  {
    term: "Driver Fatigue Guard",
    definition:
      "Peringatan keselamatan bila akumulasi jam kerja supir 24 jam terakhir > 10 jam atau jeda istirahat < 8 jam.",
  },
  {
    term: "Object Storage Dinamis & Signed URL",
    definition:
      "Hot-swap provider media (MinIO, RustFS, GCS, S3, R2, Local) tanpa restart dengan akses aman via HMAC Signed URL.",
  },
];

export const SUPPORT_CONTACTS: SupportContact[] = [
  {
    team: "Pos Security Pool",
    scope: "Serah terima kunci fisik, STNK, E-Toll, verifikasi QR Gate Pass & gerbang masuk.",
    hours: "24 Jam (Pos Gerbang Utama)",
    channel: "Intercom / Pos Gerbang Pool",
  },
  {
    team: "Admin GA / Pool Manager",
    scope: "Dispatch darurat, swap unit, banding supir, E-TLE, klaim nota & dokumen kendaraan.",
    hours: "Senin–Jumat, 08:00–17:00 WIB (+ Hotline Darurat)",
    channel: "Grup Operasional GA / Ext. Pool",
  },
  {
    team: "IT Support / Super Admin",
    scope: "Akun login, reset password, hak akses RBAC, Kiosk Token, HRIS Sync, ERP Outbox & Webhook.",
    hours: "Senin–Jumat, 08:00–17:00 WIB",
    channel: "Ticket Helpdesk IT (sertakan NIK / Kode Booking)",
  },
];

const CONTEXTUAL_HELP_MAP: Record<string, ContextualPageHelp> = {
  "/dashboard": {
    pathPattern: "/dashboard",
    title: "Dashboard (Exception-First)",
    summary:
      "Ringkasan KPI armada, antrean QR serah terima, Issue kritis, alert geofence, dan dokumen jatuh tempo H-45.",
    steps: [
      "Periksa kartu KPI dan daftar pengecualian (Overdue, Critical Issue, dokumen H-45).",
      "Gunakan tab Antrean QR atau Armada Cepat untuk tindakan langsung.",
      "Klik + Booking di header untuk membuat peminjaman baru.",
    ],
    tips: ["Gunakan pemilih cakupan Pool di kanan atas untuk memfokuskan metrik."],
    relevantStatuses: ["AVAILABLE", "OVERDUE", "DUE_SOON", "MAINTENANCE"],
  },
  "/board": {
    pathPattern: "/board",
    title: "Pool Station Board (Gantt Interaktif & Kiosk)",
    summary:
      "Timeline ketersediaan kendaraan dan supir real-time — klik tanggal untuk booking, drag untuk reschedule, resize untuk ubah durasi.",
    steps: [
      "Pilih skala tampilan Day, Week, atau Month di toolbar atas.",
      "Klik kolom tanggal/jam kosong pada baris unit untuk langsung membuat booking terisi otomatis.",
      "Drag blok jadwal untuk reschedule (atau pindah baris unit khusus GA/Admin), dan geser tepi kiri/kanan untuk ubah durasi/hari.",
      "Klik balok jadwal (tanpa drag) untuk membuka detail booking, Approve/Reject, Swap Unit, atau PII teraudit.",
      "Tambahkan ?kiosk=true pada URL untuk membuka tampilan monitor Pos Security 3 kolom (mode read-only).",
    ],
    tips: [
      "Area berarsir diagonal adalah buffer time pengaman agar tidak terjadi double booking.",
      "Blok berlabel TERKUNCI sudah dikonfirmasi supir; blok BANDING menandakan supir mengajukan banding (tinjau di /drivers/schedule?tab=appeals).",
    ],
    relevantStatuses: ["AVAILABLE", "BOOKED", "IN_USE", "MAINTENANCE", "OVERDUE"],
  },
  "/map": {
    pathPattern: "/map",
    title: "Live Fleet Map & Geofence",
    summary:
      "Pemantauan koordinat GPS terakhir, riwayat pergerakan unit, poligon geofence, dan alert keluar zona.",
    steps: [
      "Pilih unit untuk membuka drawer riwayat posisi GPS.",
      "Tambahkan zona geofence baru sesuai koordinat operasional.",
      "Tinjau daftar peringatan EXIT_ZONE dan AFTER_HOURS.",
    ],
    tips: ["GPS Mobile supir aktif otomatis antara CHECKED_OUT hingga RETURNED_AT_GATE."],
    relevantStatuses: ["IN_USE", "OVERDUE", "CRITICAL"],
  },
  "/bookings": {
    pathPattern: "/bookings",
    title: "Daftar Bookings",
    summary:
      "Pengelolaan seluruh tiket peminjaman kendaraan, cetak dokumen PDF, pembatalan, dan Emergency Override.",
    steps: [
      "Filter berdasarkan status atau cari kode booking / nama peminjam.",
      "Klik baris booking untuk melihat riwayat approval, akses PII teraudit, atau tautan cetak Surat Jalan / Gate Pass.",
      "Gunakan tombol Emergency Override hanya untuk kebutuhan darurat (wajib isi alasan).",
    ],
    tips: ["Pembatalan mandiri hanya dapat dilakukan sebelum status CHECKED_OUT."],
    relevantStatuses: ["PENDING_APPROVAL", "APPROVED", "CHECKED_OUT", "COMPLETED", "AUTO_RELEASED"],
  },
  "/approvals": {
    pathPattern: "/approvals",
    title: "Approvals, Delegasi, Skor 90 Hari & GA Dispatch",
    summary:
      "Antrean persetujuan Kanban/List, ringkasan Skor Kepatuhan 90 Hari, dan drawer Dispatch/Swap Unit.",
    steps: [
      "Tinjau Skor Kepatuhan 90 Hari (rata-rata & lencana per kartu) bersama catatan GPS pemohon.",
      "Klik Setujui untuk melanjutkan, atau Tolak dengan wajib menulis alasan.",
      "Admin GA dapat membuka drawer Dispatch atau Swap Unit dari kartu terkait.",
    ],
    tips: ["Target SLA waktu request -> APPROVED -> CHECKED_OUT adalah di bawah 15 menit."],
    relevantStatuses: ["PENDING_APPROVAL", "APPROVED", "CHECKED_OUT"],
  },
  "/handover": {
    pathPattern: "/handover",
    title: "Serah Terima QR & Pos Security",
    summary:
      "Konsol verifikasi QR Gate Pass, Check-Out/In dengan checklist dinamis, dan konfirmasi terima kunci fisik.",
    steps: [
      "Langkah 1 (Keluar): Verifikasi QR Gate Pass berstatus SAH, pastikan Pre-Check-Out selesai, lalu serah kunci/STNK/E-Toll.",
      "Langkah 2 (Masuk): Pindai stiker QR permanen mobil (RETURNED_AT_GATE) untuk menghentikan GPS supir.",
      "Langkah 3 (Terima Kunci): Konfirmasi fisik kunci, STNK, dan E-Toll dalam batas 30 menit.",
    ],
    tips: ["Untuk EXTERNAL_DRIVER, wajib cocokkan KTP & SIM asli di gerbang."],
    relevantStatuses: ["APPROVED", "CHECKED_OUT", "COMPLETED"],
  },
  "/drivers/schedule": {
    pathPattern: "/drivers/schedule",
    title: "Kalender, Jadwal, Fatigue Guard & Banding Supir",
    summary:
      "Timeline Supir, Kalender Bulanan, Agenda, Riwayat Pekerjaan, Banding Supir, dan indikator Fatigue Guard.",
    steps: [
      "Pantau badge Fatigue Guard (> 10 jam kerja/24j atau istirahat < 8 jam) pada kartu supir dan drawer detail.",
      "Klik sel tanggal/jam aktif untuk menjadwalkan supir, drag untuk reschedule, atau geser tepi untuk ubah durasi.",
      "Klik Laporan Pre/Post-Flight di drawer detail untuk membuka Trip Dossier Drawer lengkap.",
      "Buka tab Banding Supir (?tab=appeals) untuk menyetujui & mengalihkan supir pengganti atau menolak dengan alasan.",
    ],
    tips: [
      "Supir berstatus cuti/sakit/OFF di HRIS otomatis diblokir; tanggal lampau otomatis dikunci.",
      "Badge Terjadwal · Terkunci muncul begitu supir menekan Konfirmasi Terima di aplikasi mobile.",
    ],
    relevantStatuses: ["AVAILABLE", "BOOKED", "DUE_SOON", "OVERDUE"],
  },
  "/assets": {
    pathPattern: "/assets",
    title: "Asset Register (EAM), Opname & ERP Outbox",
    summary:
      "Pengelolaan aset operasional, sesi Stock Opname QR dari Mobile, dan antrean perintah ke ERP SYSPRO.",
    steps: [
      "Kelola data aset lintas kelas di tab Asset Register (snapshot finansial ERP bersifat read-only).",
      "Buat dan pantau sesi Stock Opname QR sebelum menutup sesi menjadi COMPLETED.",
      "Pantau tab ERP Outbox untuk status PR_CREATE / ASSET_TRANSFER / RETURN / RETIRE.",
    ],
    tips: ["Proses PR -> PO -> Receipt -> AP dan GL tetap dikelola di ERP SYSPRO."],
    relevantStatuses: ["AVAILABLE", "COMPLETED", "FAILED", "CONNECTED"],
  },
  "/fleet": {
    pathPattern: "/fleet",
    title: "Armada & Dokumen Kendaraan",
    summary:
      "Daftar unit OWNED dan RENTED, filter lokasi pool/status, serta akses cepat ke rekam medis perawatan.",
    steps: [
      "Filter unit berdasarkan kepemilikan, pool, atau status operasional.",
      "Klik unit untuk membuka Medical History Drawer (WO, Issue, dokumen legal, PM).",
      "Buka Master Armada (/master/fleet) untuk menambah/mengubah kendaraan, dokumen legal, atau kartu E-Toll.",
    ],
    tips: ["Unit RENTED otomatis terkunci nonaktif ketika kontrak sewa berakhir."],
    relevantStatuses: ["AVAILABLE", "DUE_SOON", "MAINTENANCE", "OUT_OF_SERVICE"],
  },
  "/master/fleet": {
    pathPattern: "/master/fleet",
    title: "Master Armada & Rental (5 Tab)",
    summary:
      "CRUD lengkap kendaraan (+ Custom Fields), program maintenance PM, dokumen legal, kartu BBM/E-Toll, dan vendor rental.",
    steps: [
      "Lengkapi data kepemilikan OWNED atau kontrak/kuota KM untuk unit RENTED.",
      "Atur izin allow_personal_trip dan allow_external_driver per kendaraan.",
      "Terapkan template program maintenance standar untuk memantau jatuh tempo PM.",
    ],
    tips: ["Isi kolom custom field tenant yang tampil otomatis di form kendaraan."],
    relevantStatuses: ["AVAILABLE", "DUE_SOON", "OUT_OF_SERVICE"],
  },
  "/vendors": {
    pathPattern: "/vendors",
    title: "Vendor Rental & Bengkel",
    summary:
      "Direktori rekanan rental kendaraan dan bengkel resmi lengkap dengan pantauan masa kontrak.",
    steps: [
      "Periksa banner kontrak sewa yang akan berakhir dalam <= 60 hari.",
      "Tambahkan vendor baru lengkap dengan kontak PIC darurat.",
    ],
    tips: ["Data vendor terhubung dengan unit RENTED dan Work Order."],
    relevantStatuses: ["DUE_SOON", "AVAILABLE"],
  },
  "/issues": {
    pathPattern: "/issues",
    title: "Issue Triage",
    summary:
      "Backlog temuan kerusakan/keluhan lapangan sebelum digabungkan menjadi Work Order bengkel.",
    steps: [
      "Tinjau daftar dalam tampilan Kanban atau Table sesuai prioritas.",
      "Gunakan penanda Unsafe to Drive hanya jika unit tidak aman jalan (otomatis MAINTENANCE).",
      "Pilih beberapa Issue sekaligus untuk dikonversi menjadi satu Work Order.",
    ],
    tips: ["Pisahkan temuan ringan agar penjadwalan bengkel lebih efisien."],
    relevantStatuses: ["CRITICAL", "MAINTENANCE", "IN_PROGRESS", "COMPLETED"],
  },
  "/maintenance": {
    pathPattern: "/maintenance",
    title: "Work Orders & PM Program",
    summary:
      "Eksekusi perbaikan bengkel dengan rincian Jasa (Labor) & Suku Cadang (Parts) serta pemantauan PM jatuh tempo.",
    steps: [
      "Buat Work Order baru atau hasil konversi dari Issue Triage.",
      "Perbarui status pengerjaan dan isi rincian line item Jasa/Parts di detail drawer.",
      "Periksa tab PM Due untuk menjadwalkan servis berkala unit DUE_SOON/OVERDUE.",
    ],
    tips: ["Unit dalam status WO aktif otomatis tidak bisa dibooking."],
    relevantStatuses: ["MAINTENANCE", "IN_PROGRESS", "WAITING_PARTS", "COMPLETED"],
  },
  "/incidents": {
    pathPattern: "/incidents",
    title: "Insiden & Tilang E-TLE",
    summary:
      "Pencatatan kecelakaan/mogok/kerusakan/kehilangan serta penelusuran otomatis penanggung jawab tilang E-TLE.",
    steps: [
      "Di tab Insiden, catat kronologi lengkap dan lokasi kejadian.",
      "Di tab E-TLE, masukkan waktu pelanggaran agar sistem melacak booking terkait.",
    ],
    tips: ["Riwayat perjalanan disimpan >= 1 tahun untuk mendukung pembuktian E-TLE."],
    relevantStatuses: ["CRITICAL", "OVERDUE", "COMPLETED"],
  },
  "/fuel": {
    pathPattern: "/fuel",
    title: "Log BBM & Kartu E-Toll",
    summary: "Pemantauan saldo kartu inventaris BBM/E-Toll dan pencatatan pengisian bahan bakar.",
    steps: [
      "Periksa ringkasan jumlah kartu aktif dan total saldo gabungan.",
      "Catat transaksi BBM baru sesuai struk dan kendaraan terkait.",
    ],
    tips: ["Pastikan odometer diisi akurat agar perbandingan efisiensi biaya valid."],
    relevantStatuses: ["AVAILABLE", "DUE_SOON"],
  },
  "/expenses": {
    pathPattern: "/expenses",
    title: "Biaya & True TCO",
    summary:
      "Analisis perbandingan beban unit OWNED vs RENTED, akumulasi Work Order, dan input biaya perjalanan.",
    steps: [
      "Bandingkan peringkat biaya per unit untuk evaluasi armada.",
      "Catat biaya ETOLL, PARKING, WASH, FINE, atau OTHER melalui formulir transaksi.",
    ],
    tips: ["Gunakan data TCO untuk meninjau kelayakan peremajaan kendaraan."],
    relevantStatuses: ["AVAILABLE", "BOOKED", "MAINTENANCE"],
  },
  "/master/pools": {
    pathPattern: "/master/pools",
    title: "Master Lokasi Pools",
    summary: "Kelola titik pool kendaraan beserta koordinat PostGIS (Lat/Lng) dan radius check-in.",
    steps: [
      "Pastikan koordinat Lat/Lng akurat agar validasi radius Check-Out/In tidak meleset.",
      "Nonaktifkan pool sementara tanpa menghapus riwayat transaksi.",
    ],
    tips: ["Radius check-in default menentukan peringatan di luar zona pool."],
    relevantStatuses: ["AVAILABLE", "OUT_OF_SERVICE"],
  },
  "/master/employees": {
    pathPattern: "/master/employees",
    title: "Karyawan & Status SIM (Cache HRIS)",
    summary: "Daftar karyawan, kelengkapan SIM, dan jadwal shift/cuti supir dari sinkronisasi HRIS.",
    steps: [
      "Gunakan pencarian atau filter divisi/status SIM untuk memeriksa kesiapan pengemudi.",
      "Buka tab Jadwal Supir untuk melihat data SHIFT/LEAVE/SICK/OFF dari HRIS.",
    ],
    tips: ["Data bersifat read-only; perubahan dilakukan di HRIS lalu disinkronkan ulang."],
    relevantStatuses: ["AVAILABLE", "DUE_SOON", "OUT_OF_SERVICE"],
  },
  "/master/policies": {
    pathPattern: "/master/policies",
    title: "Kebijakan Tenant",
    summary: "Parameter operasional tenant tanpa mengubah kode aplikasi.",
    steps: [
      "Atur buffer time, toleransi No-Show, SLA approval, batas jam kerja supir, dan retensi data PII.",
      "Tinjau perubahan melalui dialog konfirmasi sebelum menyimpan.",
    ],
    tips: ["Perubahan kebijakan berlaku langsung pada transaksi berikutnya."],
    relevantStatuses: ["CONNECTED"],
  },
  "/master/inspection-templates": {
    pathPattern: "/master/inspection-templates",
    title: "Template Checklist QR Dinamis",
    summary: "Daftar item inspeksi kendaraan berdasarkan kategori unit (misal EV vs MPV).",
    steps: [
      "Pilih atau tambah kategori kendaraan, lalu atur item pemeriksaan wajib.",
      "Perubahan otomatis tampil pada formulir Check-Out/In Web dan Mobile.",
    ],
    tips: ["Tambahkan item khusus seperti kabel charger untuk unit kategori EV."],
    relevantStatuses: ["AVAILABLE"],
  },
  "/master/references": {
    pathPattern: "/master/references",
    title: "Referensi Dropdown Dinamis",
    summary: "Pengelolaan mandiri 6 kategori opsi dropdown per tenant.",
    steps: [
      "Pilih kategori di panel kiri (VEHICLE_CATEGORY, EXPENSE_TYPE, LEGAL_DOC_TYPE, dll.).",
      "Tambah, edit label, atau urutkan opsi non-sistem sesuai kebutuhan bisnis.",
    ],
    tips: ["Item bawaan sistem (is_system) dilindungi agar tidak terhapus."],
    relevantStatuses: ["CONNECTED"],
  },
  "/settings/users": {
    pathPattern: "/settings/users",
    title: "User, Scopes, Delegasi Plt & Kiosk",
    summary: "Administrasi RBAC 3.5D, Custom Roles, delegasi approval, sesi aktif, dan Kiosk Device Token.",
    steps: [
      "Atur penugasan Role + Data Scope (Pool/Divisi/Ownership) di tab Users & Scopes.",
      "Buat delegasi Plt/Acting berbatas waktu di tab Approval Delegations.",
      "Terbitkan atau cabut Kiosk Device Token di tab Active Sessions & Kiosk Tokens.",
    ],
    tips: ["Token Kiosk plaintext hanya ditampilkan 1 kali saat diterbitkan."],
    relevantStatuses: ["CONNECTED", "FAILED"],
  },
  "/settings/rbac": {
    pathPattern: "/settings/rbac",
    title: "Matriks RBAC Database",
    summary: "Konfigurasi langsung izin kanonik per role dari tabel sys_roles dan sys_role_permissions.",
    steps: [
      "Buat Custom Role baru atau edit kombinasi izin pada role yang ada.",
      "Gunakan tab Referensi Statis UI untuk membandingkan pemetaan menu.",
    ],
    tips: ["Setiap perubahan izin otomatis menaikkan versi izin (perm_version)."],
    relevantStatuses: ["CONNECTED"],
  },
  "/settings/integrations": {
    pathPattern: "/settings/integrations",
    title: "Integration Hub & Object Storage Dinamis",
    summary: "Konektor HRIS/ERP/WA/GPS terenkripsi serta hot-swap Object Storage (MinIO, RustFS, GCS, S3, R2, Local) tanpa restart.",
    steps: [
      "Tambahkan/ubah kredensial konektor API (dienkripsi AES-256-GCM & tampil [REDACTED]).",
      "Gunakan tab Object Storage untuk mengganti provider penyimpanan media & menguji endpoint S3 API.",
      "Jalankan Test Connection, Dry-Run Field Mapping, dan Manual Sync HRIS bila diperlukan.",
    ],
    tips: ["Gunakan port S3 API (:9000 / URL API), bukan Web Console (:9001/browser)."],
    relevantStatuses: ["CONNECTED", "FAILED"],
  },
  "/settings/webhooks": {
    pathPattern: "/settings/webhooks",
    title: "Webhooks & Delivery Logs",
    summary: "Pengelolaan endpoint outbound/inbound, rotasi HMAC secret, dan replay kegagalan.",
    steps: [
      "Salin HMAC secret saat pembuatan baru atau gunakan Rotate Secret (grace 24 jam).",
      "Gunakan Send Test Event untuk memeriksa kesiapan server penerima.",
      "Pantau Delivery Logs dan klik Replay bila ada event berstatus FAILED.",
    ],
    tips: ["Endpoint penerima harus memverifikasi tanda tangan HMAC pada header."],
    relevantStatuses: ["CONNECTED", "FAILED", "IN_PROGRESS"],
  },
  "/settings/custom-fields": {
    pathPattern: "/settings/custom-fields",
    title: "Custom Field Builder",
    summary: "Penambahan atribut khusus tenant tanpa mengubah struktur tabel database inti.",
    steps: [
      "Pilih entitas target (Kendaraan, Karyawan, Booking, Work Order, Vendor, Insiden).",
      "Tentukan nama field, tipe data, dan opsi dropdown jika bertipe SELECT/MULTI_SELECT.",
    ],
    tips: ["Field aktif otomatis dirender oleh DynamicFieldRenderer pada formulir terkait."],
    relevantStatuses: ["CONNECTED"],
  },
  "/audit": {
    pathPattern: "/audit",
    title: "Security & Audit Log (Immutable)",
    summary: "Catatan aktivitas permanen (append-only), perbandingan diff data, akses PII, dan ekspor CSV.",
    steps: [
      "Filter berdasarkan modul, aksi, tanggal, atau penanda sensitif.",
      "Klik baris log untuk membuka AuditDiffViewer (before_data vs after_data).",
      "Gunakan tombol Ekspor CSV untuk keperluan audit internal/eksternal.",
    ],
    tips: ["Setiap akses data KTP/SIM asli tercatat otomatis sebagai PII_VIEWED."],
    relevantStatuses: ["CONNECTED", "CRITICAL"],
  },
  "/help": {
    pathPattern: "/help",
    title: "Pusat Bantuan & Panduan",
    summary: "Dokumentasi lengkap lintas 6 role, SOP langkah demi langkah, legenda status, FAQ, dan format siap cetak.",
    steps: [
      "Gunakan kotak pencarian instan untuk menemukan SOP, status, atau jawaban kendala.",
      "Pilih tab role di atas (default mengikuti role login Anda).",
      "Klik Cetak Panduan untuk mencetak SOP ke kertas atau simpan PDF.",
    ],
    tips: ["Gunakan ikon ? di header halaman mana pun untuk bantuan kontekstual cepat."],
    relevantStatuses: ["AVAILABLE", "DUE_SOON", "MAINTENANCE", "OVERDUE"],
  },
  "/tires": {
    pathPattern: "/tires",
    title: "Ban, Garansi & Lifecycle",
    summary: "Pemantauan denah posisi ban, rotasi/ketebalan alur, masa berlaku garansi komponen, dan evaluasi peremajaan armada.",
    steps: [
      "Pilih kendaraan pada tab Manajemen Ban untuk memeriksa posisi roda FL/FR/RL/RR/SPARE.",
      "Klik Log / Rotasi untuk mencatat inspeksi alur, rotasi, tambal, atau pensiun ban.",
      "Pantau tab Garansi (H-30) dan Lifecycle untuk mengevaluasi unit yang layak diremajakan.",
    ],
    tips: ["Ban dengan ketebalan alur <= batas minimum otomatis ditandai kritis."],
    relevantStatuses: ["AVAILABLE", "DUE_SOON", "CRITICAL", "OVERDUE"],
  },
  "/parts": {
    pathPattern: "/parts",
    title: "Suku Cadang & PO (ERP Bridge)",
    summary: "Kontrol stok suku cadang pool dengan peringatan Low Stock dan pengiriman PR_CREATE ke ERP SYSPRO.",
    steps: [
      "Kelola SKU suku cadang dan gunakan Sesuaikan untuk stok masuk/pemakaian bengkel.",
      "Pada tab Purchase Requests & ERP, buat permintaan pengadaan dan kirim PR_CREATE ke ERP Outbox.",
    ],
    tips: ["Siklus formal PR -> PO -> Receipt -> AP dan GL tetap berada di ERP SYSPRO."],
    relevantStatuses: ["AVAILABLE", "OVERDUE", "DUE_SOON", "CONNECTED"],
  },
  "/smart-uploads": {
    pathPattern: "/smart-uploads",
    title: "Smart Uploads (AI OCR)",
    summary: "Ekstraksi otomatis nominal Rupiah, liter BBM, plat nomor, tanggal, dan nomor nota dari struk atau dokumen legal.",
    steps: [
      "Klik Ekstrak Dokumen lalu pilih jenis dokumen dan tempel hasil teks scan/OCR.",
      "Tinjau hasil JSON pada drawer Verifikasi dan koreksi bila diperlukan.",
      "Klik Verifikasi atau Tandai Applied setelah data sesuai bukti asli.",
    ],
    tips: ["Confidence score dihitung berdasarkan jumlah atribut utama yang berhasil terbaca."],
    relevantStatuses: ["DUE_SOON", "AVAILABLE", "FAILED"],
  },
  "/reports": {
    pathPattern: "/reports",
    title: "Laporan Pre/Post-Flight (MEL) & Analitik Eksekutif",
    summary: "Dossier perjalanan dengan filter Perlu Tinjauan GA, Peta Kerusakan Bodi 2D, Garansi Aktif, Fallback Close, TCO, Carpool & Skor Supir.",
    steps: [
      "Gunakan tombol 1-klik Perlu Tinjauan GA (exceptions_only) dan filter status MEL (GO / GO_WITH_DEFECT / NO_GO).",
      "Klik baris trip untuk membuka TripFlightDossierDrawer (Moving vs Standby, % Coverage, Peta Kerusakan 2D, komparasi 5 foto, km/L & Rp/km).",
      "Pada tiket NO_GO, tinjau Garansi Aktif & Booking Terdampak 48 Jam untuk Swap Unit atau Buat WO; gunakan Tutup Darurat bila HP supir mati total.",
    ],
    tips: ["Lencana Cek <20d menandai indikasi pencil-whipping; Low-Battery menandai putus sinyal saat baterai <= 10%."],
    relevantStatuses: ["GO", "GO_WITH_DEFECT", "NO_GO", "OVERDUE"],
  },
  "/settings/automations": {
    pathPattern: "/settings/automations",
    title: "Workflow Automations",
    summary: "Rule engine tanpa kode (IF Trigger + Condition -> Action) yang terhubung ke event bus Pool Station.",
    steps: [
      "Buat aturan baru dengan memilih Trigger Event (mis. booking.overdue) dan kondisi opsional.",
      "Tentukan aksi: WRITE_AUDIT_ALERT, EMIT_WEBHOOK, atau LOCK_VEHICLE_MAINTENANCE.",
      "Gunakan tombol Test untuk simulasi dry-run sebelum mengaktifkan aturan.",
    ],
    tips: ["Event turunan workflow.* tidak memicu ulang rule lain agar bebas dari loop tak terbatas."],
    relevantStatuses: ["AVAILABLE", "OUT_OF_SERVICE", "CONNECTED"],
  },
};

export function getContextualHelpForPath(pathname: string): ContextualPageHelp {
  if (CONTEXTUAL_HELP_MAP[pathname]) {
    return CONTEXTUAL_HELP_MAP[pathname];
  }
  if (pathname.startsWith("/bookings/") && pathname.endsWith("/print")) {
    return {
      pathPattern: "/bookings/[id]/print",
      title: "Cetak Dokumen Perjalanan",
      summary: "Pratinjau dan pencetakan Surat Jalan (A4), Gate Pass (Thermal 80mm), atau Waiver.",
      steps: [
        "Pilih jenis dokumen sesuai kebutuhan di pos gerbang atau arsip.",
        "Pastikan QR verifikasi terlihat jelas sebelum diserahkan ke Pos Security.",
      ],
      tips: ["Halaman ini sudah dioptimalkan untuk pencetakan langsung dari browser."],
      relevantStatuses: ["APPROVED", "CHECKED_OUT", "COMPLETED"],
    };
  }
  return {
    pathPattern: pathname,
    title: "Bantuan Operasional Pool Station",
    summary:
      "Gunakan panduan kontekstual ini untuk navigasi cepat, aturan status warna, dan tautan ke manual lengkap.",
    steps: [
      "Gunakan sidebar 6 grup alur proses atau Ctrl+K (pencarian berbasis intent) untuk berpindah antar modul.",
      "Klik Pusat Bantuan Lengkap (/help) untuk membaca SOP sesuai role Anda.",
    ],
    tips: ["Ikon ? di header selalu menampilkan panduan sesuai halaman yang sedang dibuka."],
    relevantStatuses: ["AVAILABLE", "BOOKED", "DUE_SOON", "MAINTENANCE", "OVERDUE"],
  };
}
