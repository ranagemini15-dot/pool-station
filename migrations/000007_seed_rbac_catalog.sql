-- ============================================================================
-- Migration 000007: Seed Katalog Permission Kanonik & 6 System Roles (SYGMA)
-- Target DB       : pool_station_db (PostgreSQL 16, RLS-Safe, Idempotent)
-- Cakupan         : 48 permissions, 6 system roles, pemetaan role-permission,
--                   backfill sys_user_accounts & sys_user_scopes dari emp_user.
-- ============================================================================

BEGIN;

SELECT set_config('app.current_tenant_id', '11111111-1111-1111-1111-111111111111', true);

-- 1. Seed 48 Permission Kanonik Global
INSERT INTO sys_permissions (code, module, label, description, is_sensitive)
VALUES
    -- Command Center (4)
    ('dashboard:view', 'command_center', 'Lihat Dashboard', 'Akses ringkasan operasional sesuai data scope', FALSE),
    ('board:view', 'command_center', 'Lihat Pool Board', 'Akses timeline jadwal kendaraan harian', FALSE),
    ('board:kiosk', 'command_center', 'Akses Mode Kiosk', 'Akses layar monitor pos security read-only', FALSE),
    ('map:view', 'command_center', 'Lihat Live Fleet Map', 'Akses lokasi GPS dan peringatan geofence', FALSE),

    -- Booking & Dispatch (8)
    ('booking:view', 'booking', 'Lihat Bookings', 'Lihat daftar dan detail pengajuan booking', FALSE),
    ('booking:create', 'booking', 'Buat Booking', 'Ajukan peminjaman kendaraan self-service', FALSE),
    ('booking:create_on_behalf', 'booking', 'Booking On-Behalf', 'Ajukan booking atas nama karyawan lain atau direktur', FALSE),
    ('booking:approve', 'booking', 'Approve / Reject Booking', 'Setujui atau tolak tahap approval sesuai tim/Plt', FALSE),
    ('booking:dispatch', 'booking', 'Dispatch Unit & Supir', 'Tetapkan atau ubah unit kendaraan dan supir oleh GA', FALSE),
    ('booking:swap_vehicle', 'booking', 'Swap Unit Kendaraan', 'Tukar unit pada booking aktif dengan alasan wajib', FALSE),
    ('booking:cancel', 'booking', 'Batalkan Booking', 'Batalkan pengajuan booking dengan alasan wajib', FALSE),
    ('booking:override', 'booking', 'Override & Emergency', 'Break-glass approval darurat dan bypass tahap user lain', TRUE),

    -- Handover QR (2)
    ('handover:view', 'handover', 'Lihat Antrean Serah Terima', 'Lihat daftar tiket Check-Out dan Check-In QR', FALSE),
    ('handover:execute', 'handover', 'Eksekusi Check-Out/In QR', 'Proses serah terima kendaraan, checklist dinamis, dan foto', FALSE),

    -- Driver (2)
    ('driver:view', 'driver', 'Lihat Jadwal Supir', 'Lihat status SHIFT, LEAVE, dan ketersediaan supir', FALSE),
    ('driver:manage', 'driver', 'Kelola Supir & Jadwal', 'Ubah penempatan pool dan jadwal manual supir', FALSE),

    -- Fleet & Vendor (4)
    ('fleet:view', 'fleet', 'Lihat Armada & Aset', 'Lihat daftar kendaraan, dokumen, ban, equipment, dan garansi', FALSE),
    ('fleet:manage', 'fleet', 'Kelola Armada & Aset', 'CRUD kendaraan, dokumen legal, ban, equipment, dan lifecycle', FALSE),
    ('vendor:view', 'fleet', 'Lihat Vendor & Bengkel', 'Lihat direktori vendor rental dan bengkel rekanan', FALSE),
    ('vendor:manage', 'fleet', 'Kelola Vendor & Bengkel', 'CRUD data vendor rental, kontrak, dan bengkel', FALSE),

    -- Maintenance, Issues & Incidents (8)
    ('issue:view', 'maintenance', 'Lihat Issue Triage', 'Lihat daftar temuan inspeksi, DTC, dan recall', FALSE),
    ('issue:report', 'maintenance', 'Lapor Issue', 'Kirim laporan temuan kerusakan atau masalah unit', FALSE),
    ('issue:manage', 'maintenance', 'Kelola & Konversi Issue', 'Triage issue dan gabungkan ke Work Order', FALSE),
    ('maintenance:view', 'maintenance', 'Lihat Work Orders & PM', 'Lihat riwayat servis dan jadwal PM jatuh tempo', FALSE),
    ('maintenance:manage', 'maintenance', 'Kelola Work Orders & PM', 'CRUD Work Order, line item jasa/part, stok part, dan PO', FALSE),
    ('incident:view', 'maintenance', 'Lihat Insiden & E-TLE', 'Lihat laporan kecelakaan, mogok, kerusakan, dan tilang', FALSE),
    ('incident:report', 'maintenance', 'Lapor Insiden', 'Kirim laporan insiden lapangan dari web atau mobile', FALSE),
    ('incident:manage', 'maintenance', 'Kelola Insiden & E-TLE', 'Proses klaim, tindak lanjut, dan status tilang E-TLE', FALSE),

    -- BBM, Biaya & Analitik (5)
    ('fuel:view', 'finance', 'Lihat BBM & Fleet Cards', 'Lihat saldo kartu E-Toll/BBM dan log pengisian', FALSE),
    ('fuel:manage', 'finance', 'Input BBM & Kelola Kartu', 'Catat pengisian BBM dan kelola kartu inventaris', FALSE),
    ('expense:view', 'finance', 'Lihat Biaya & TCO', 'Lihat rekap biaya operasional dan analitik TCO', FALSE),
    ('expense:manage', 'finance', 'Input Biaya Operasional', 'Catat biaya tol, parkir, cuci, denda, dan biaya perjalanan', FALSE),
    ('report:view', 'finance', 'Lihat Laporan', 'Akses laporan utilisasi, beban supir, dan analitik armada', FALSE),

    -- Master Data (2)
    ('master:view', 'master', 'Lihat Master Data', 'Lihat pool, karyawan, kebijakan tenant, checklist, dan referensi', FALSE),
    ('master:manage', 'master', 'Kelola Master Data', 'CRUD pool, karyawan, kebijakan tenant, checklist, dan referensi', FALSE),

    -- Sistem, RBAC & Integrasi (10)
    ('users:view', 'system', 'Lihat User, Scope & Plt', 'Lihat daftar user, scope akses, delegasi Plt, dan sesi', FALSE),
    ('users:manage', 'system', 'Kelola User, Scope & Kiosk', 'Atur scope akses, revoke sesi, dan terbitkan token kiosk', TRUE),
    ('delegation:manage_self', 'system', 'Kelola Delegasi Plt Sendiri', 'Atur pelaksana tugas approval untuk diri sendiri', FALSE),
    ('rbac:manage', 'system', 'Kelola Role & Matriks RBAC', 'Buat custom role dan ubah pemetaan role-permission', TRUE),
    ('integration:view', 'system', 'Lihat Integration Hub', 'Lihat status konektor HRIS, ERP, WA, GPS, dan SSO', FALSE),
    ('integration:manage', 'system', 'Kelola Konektor Integrasi', 'Ubah konfigurasi, secret, dan mapping konektor integrasi', TRUE),
    ('webhook:view', 'system', 'Lihat Webhooks & Log', 'Lihat daftar webhook dan log pengiriman', FALSE),
    ('webhook:manage', 'system', 'Kelola Webhooks & Replay', 'Buat/ubah webhook, rotasi secret, dan replay delivery', TRUE),
    ('custom_field:view', 'system', 'Lihat Custom Fields', 'Lihat definisi custom field dinamis', FALSE),
    ('custom_field:manage', 'system', 'Kelola Custom Fields', 'Buat/ubah definisi custom field lintas modul', FALSE),

    -- Audit & Privasi UU PDP (3)
    ('audit:view', 'audit', 'Lihat Audit Log', 'Lihat riwayat immutable aud_audit_logs sesuai scope', FALSE),
    ('audit:export', 'audit', 'Ekspor Audit Log CSV', 'Unduh ekspor CSV aud_audit_logs untuk audit resmi', TRUE),
    ('pii:view', 'audit', 'Akses Data PII KTP/SIM', 'Buka dokumen KTP/SIM supir eksternal (mencatat PII_VIEWED)', TRUE)
ON CONFLICT (code) DO UPDATE
SET module       = EXCLUDED.module,
    label        = EXCLUDED.label,
    description  = EXCLUDED.description,
    is_sensitive = EXCLUDED.is_sensitive;

-- 2. Seed 6 System Roles untuk Tenant SYGMA
INSERT INTO sys_roles (tenant_id, code, name, description, is_system, is_active)
VALUES
    ('11111111-1111-1111-1111-111111111111', 'SUPER_ADMIN', 'Super Admin', 'Akses penuh seluruh tenant, konfigurasi RBAC, integrasi, dan ekspor audit.', TRUE, TRUE),
    ('11111111-1111-1111-1111-111111111111', 'ADMIN_GA', 'Admin General Affairs', 'Pengelola operasional armada, dispatch, Work Order, dan master data sesuai scope.', TRUE, TRUE),
    ('11111111-1111-1111-1111-111111111111', 'APPROVER', 'Atasan / Approver', 'Penyetuju peminjaman tim/delegasi Plt dengan akses lihat armada dan biaya.', TRUE, TRUE),
    ('11111111-1111-1111-1111-111111111111', 'SECURITY', 'Security Pos / Gate', 'Petugas pos gerbang untuk serah terima QR, monitor kiosk, dan verifikasi PII.', TRUE, TRUE),
    ('11111111-1111-1111-1111-111111111111', 'DRIVER', 'Supir Internal', 'Eksekutor tugas perjalanan, log serah terima mandiri, biaya jalan, dan laporan insiden.', TRUE, TRUE),
    ('11111111-1111-1111-1111-111111111111', 'USER', 'Karyawan Peminjam', 'Pengaju booking kendaraan self-service serta pelapor issue dan insiden.', TRUE, TRUE)
ON CONFLICT (tenant_id, code) DO UPDATE
SET name        = EXCLUDED.name,
    description = EXCLUDED.description,
    is_system   = TRUE,
    updated_at  = NOW();

-- 3. Pemetaan Role -> Permission (Idempotent)

-- 3A. SUPER_ADMIN (48 permissions)
INSERT INTO sys_role_permissions (tenant_id, role_id, permission_code)
SELECT r.tenant_id, r.id, p.code
FROM sys_roles r
CROSS JOIN sys_permissions p
WHERE r.tenant_id = '11111111-1111-1111-1111-111111111111'
  AND r.code = 'SUPER_ADMIN'
ON CONFLICT (tenant_id, role_id, permission_code) DO NOTHING;

-- 3B. ADMIN_GA (43 permissions: tanpa rbac:manage, integration/webhook/custom_field:manage, audit:export)
INSERT INTO sys_role_permissions (tenant_id, role_id, permission_code)
SELECT r.tenant_id, r.id, p.code
FROM sys_roles r
CROSS JOIN sys_permissions p
WHERE r.tenant_id = '11111111-1111-1111-1111-111111111111'
  AND r.code = 'ADMIN_GA'
  AND p.code NOT IN (
      'rbac:manage',
      'integration:manage',
      'webhook:manage',
      'custom_field:manage',
      'audit:export'
  )
ON CONFLICT (tenant_id, role_id, permission_code) DO NOTHING;

-- 3C. APPROVER (23 permissions)
INSERT INTO sys_role_permissions (tenant_id, role_id, permission_code)
SELECT r.tenant_id, r.id, p.code
FROM sys_roles r
JOIN sys_permissions p ON p.code IN (
    'dashboard:view', 'board:view', 'map:view',
    'booking:view', 'booking:create', 'booking:approve', 'booking:cancel',
    'driver:view', 'fleet:view', 'vendor:view',
    'issue:view', 'issue:report', 'maintenance:view',
    'incident:view', 'incident:report',
    'fuel:view', 'expense:view', 'report:view',
    'master:view', 'users:view', 'delegation:manage_self',
    'audit:view', 'pii:view'
)
WHERE r.tenant_id = '11111111-1111-1111-1111-111111111111'
  AND r.code = 'APPROVER'
ON CONFLICT (tenant_id, role_id, permission_code) DO NOTHING;

-- 3D. SECURITY (14 permissions)
INSERT INTO sys_role_permissions (tenant_id, role_id, permission_code)
SELECT r.tenant_id, r.id, p.code
FROM sys_roles r
JOIN sys_permissions p ON p.code IN (
    'dashboard:view', 'board:view', 'board:kiosk', 'map:view',
    'booking:view', 'handover:view', 'handover:execute',
    'fleet:view', 'issue:view', 'issue:report', 'maintenance:view',
    'incident:view', 'incident:report', 'pii:view'
)
WHERE r.tenant_id = '11111111-1111-1111-1111-111111111111'
  AND r.code = 'SECURITY'
ON CONFLICT (tenant_id, role_id, permission_code) DO NOTHING;

-- 3E. DRIVER (10 permissions)
INSERT INTO sys_role_permissions (tenant_id, role_id, permission_code)
SELECT r.tenant_id, r.id, p.code
FROM sys_roles r
JOIN sys_permissions p ON p.code IN (
    'dashboard:view', 'board:view', 'booking:view',
    'handover:view', 'handover:execute', 'driver:view',
    'issue:report', 'fuel:manage', 'expense:manage', 'incident:report'
)
WHERE r.tenant_id = '11111111-1111-1111-1111-111111111111'
  AND r.code = 'DRIVER'
ON CONFLICT (tenant_id, role_id, permission_code) DO NOTHING;

-- 3F. USER (7 permissions)
INSERT INTO sys_role_permissions (tenant_id, role_id, permission_code)
SELECT r.tenant_id, r.id, p.code
FROM sys_roles r
JOIN sys_permissions p ON p.code IN (
    'dashboard:view', 'board:view',
    'booking:view', 'booking:create', 'booking:cancel',
    'issue:report', 'incident:report'
)
WHERE r.tenant_id = '11111111-1111-1111-1111-111111111111'
  AND r.code = 'USER'
ON CONFLICT (tenant_id, role_id, permission_code) DO NOTHING;

-- 4. Backfill sys_user_accounts dari emp_user (Tenant SYGMA)
INSERT INTO sys_user_accounts (
    tenant_id, user_id, auth_provider, access_status, perm_version, activated_at
)
SELECT
    e.tenant_id,
    e.id,
    'LOCAL',
    CASE WHEN e.status = 'ACTIVE' THEN 'ACTIVE' ELSE 'SUSPENDED' END,
    1,
    CASE WHEN e.status = 'ACTIVE' THEN NOW() ELSE NULL END
FROM emp_user e
WHERE e.tenant_id = '11111111-1111-1111-1111-111111111111'
ON CONFLICT (tenant_id, user_id) DO NOTHING;

-- 5. Sinkronkan role_id pada baris sys_user_scopes lama (bila ada)
UPDATE sys_user_scopes s
SET role_id = r.id
FROM sys_roles r
WHERE s.tenant_id = r.tenant_id
  AND s.role_code = r.code
  AND s.role_id IS NULL;

-- 6. Backfill sys_user_scopes untuk user seed yang belum memiliki scope aktif
INSERT INTO sys_user_scopes (
    tenant_id, user_id, role_code, role_id, scope_type,
    pool_id, department_code, ownership_type, permissions_json, is_active
)
SELECT
    e.tenant_id,
    e.id,
    e.role::text,
    r.id,
    CASE
        WHEN e.role IN ('SUPER_ADMIN', 'ADMIN_GA') THEN 'ALL_TENANT'
        WHEN e.role IN ('SECURITY', 'DRIVER') THEN 'POOL'
        ELSE 'DEPARTMENT'
    END,
    CASE
        WHEN e.role IN ('SECURITY', 'DRIVER') THEN '22222222-2222-2222-2222-222222222201'::uuid
        ELSE NULL
    END,
    CASE
        WHEN e.role IN ('APPROVER', 'USER') THEN COALESCE(NULLIF(trim(e.department), ''), 'GENERAL')
        ELSE NULL
    END,
    NULL,
    '[]'::jsonb,
    TRUE
FROM emp_user e
JOIN sys_roles r
  ON r.tenant_id = e.tenant_id
 AND r.code = e.role::text
WHERE e.tenant_id = '11111111-1111-1111-1111-111111111111'
  AND NOT EXISTS (
      SELECT 1
      FROM sys_user_scopes s
      WHERE s.tenant_id = e.tenant_id
        AND s.user_id = e.id
        AND s.is_active = TRUE
  )
ON CONFLICT DO NOTHING;

COMMIT;
