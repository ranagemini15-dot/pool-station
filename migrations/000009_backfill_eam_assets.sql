-- ============================================================================
-- Migration 000009: Backfill flt_vehicles & flt_equipment -> ast_assets
--                   + Seed 6 Canonical Permissions EAM & ERP Bridge
-- Target DB       : pool_station_db (PostgreSQL 16, RLS-Safe, Idempotent)
-- ============================================================================

BEGIN;

SELECT set_config('app.current_tenant_id', '11111111-1111-1111-1111-111111111111', true);

-- 1. Backfill flt_vehicles -> ast_assets (asset_class = 'VEHICLE')
INSERT INTO ast_assets (
    tenant_id,
    asset_code,
    qr_code,
    name,
    asset_class,
    operational_status,
    condition_status,
    pool_id,
    location_note,
    vehicle_id,
    acquisition_cost,
    book_value,
    monthly_depreciation,
    notes,
    is_active
)
SELECT
    v.tenant_id,
    'VEH-' || UPPER(REGEXP_REPLACE(v.plate_number, '[^A-Za-z0-9]', '', 'g')),
    v.qr_code,
    TRIM(
        v.brand || ' ' || v.model ||
        COALESCE(' (' || v.year::text || ')', '') ||
        '  ' || v.plate_number
    ),
    'VEHICLE',
    CASE v.status::text
        WHEN 'AVAILABLE'      THEN 'ACTIVE'
        WHEN 'BOOKED'         THEN 'ACTIVE'
        WHEN 'IN_USE'         THEN 'IN_USE'
        WHEN 'OVERDUE'        THEN 'IN_USE'
        WHEN 'MAINTENANCE'    THEN 'MAINTENANCE'
        WHEN 'OUT_OF_SERVICE' THEN 'RETIRED'
        ELSE 'ACTIVE'
    END,
    CASE v.status::text
        WHEN 'MAINTENANCE'    THEN 'MINOR_DAMAGE'
        WHEN 'OUT_OF_SERVICE' THEN 'UNUSABLE'
        ELSE 'GOOD'
    END,
    v.current_pool_id,
    v.key_location_note,
    v.id,
    COALESCE((to_jsonb(v)->>'purchase_price')::numeric, 0),
    COALESCE((to_jsonb(v)->>'purchase_price')::numeric, 0),
    COALESCE((to_jsonb(v)->>'monthly_depreciation')::numeric, 0),
    'Backfill otomatis dari flt_vehicles (' || v.ownership_type::text || ')',
    v.is_active
FROM flt_vehicles v
WHERE v.tenant_id = '11111111-1111-1111-1111-111111111111'
ON CONFLICT DO NOTHING;

-- 2. Backfill flt_equipment -> ast_assets (asset_class = 'EQUIPMENT')
INSERT INTO ast_assets (
    tenant_id,
    asset_code,
    qr_code,
    name,
    asset_class,
    operational_status,
    condition_status,
    pool_id,
    custodian_user_id,
    equipment_id,
    acquisition_cost,
    book_value,
    notes,
    is_active
)
SELECT
    e.tenant_id,
    'EQP-' || UPPER(REGEXP_REPLACE(e.code, '[^A-Za-z0-9_-]', '', 'g')),
    COALESCE(
        NULLIF(TRIM(e.qr_code), ''),
        'QR-EQP-' || UPPER(REGEXP_REPLACE(e.code, '[^A-Za-z0-9]', '', 'g'))
    ),
    e.name,
    'EQUIPMENT',
    CASE e.condition_status
        WHEN 'GOOD'         THEN 'ACTIVE'
        WHEN 'NEEDS_REPAIR' THEN 'MAINTENANCE'
        WHEN 'DAMAGED'      THEN 'MAINTENANCE'
        WHEN 'LOST'         THEN 'LOST'
        WHEN 'RETIRED'      THEN 'RETIRED'
        ELSE 'ACTIVE'
    END,
    CASE e.condition_status
        WHEN 'GOOD'         THEN 'GOOD'
        WHEN 'NEEDS_REPAIR' THEN 'MINOR_DAMAGE'
        WHEN 'DAMAGED'      THEN 'MAJOR_DAMAGE'
        ELSE 'UNUSABLE'
    END,
    e.assigned_pool_id,
    (SELECT u.id FROM emp_user u WHERE u.tenant_id = e.tenant_id AND u.id = e.assigned_employee_id LIMIT 1),
    e.id,
    COALESCE(e.purchase_cost, 0),
    COALESCE(e.purchase_cost, 0),
    COALESCE(e.notes, 'Backfill otomatis dari flt_equipment (' || e.category || ')'),
    e.is_active
FROM flt_equipment e
WHERE e.tenant_id = '11111111-1111-1111-1111-111111111111'
ON CONFLICT DO NOTHING;

-- 3. Seed 6 Canonical Permissions untuk Modul EAM & ERP Bridge (RBAC 3.5D)
INSERT INTO sys_permissions (code, module, label, description, is_sensitive)
VALUES
    ('asset:view',      'asset',  'Lihat Asset Register (EAM)',  'Lihat daftar seluruh aset operasional lintas kategori & snapshot finansial ERP', FALSE),
    ('asset:manage',    'asset',  'Kelola Asset Register (EAM)', 'Onboarding aset, ubah custodian/lokasi operasional, dan ajukan transfer/return/retire', FALSE),
    ('opname:view',     'asset',  'Lihat Stock Opname Aset',     'Lihat sesi audit fisik dan daftar exception hasil scan QR', FALSE),
    ('opname:execute',  'asset',  'Eksekusi Scan Opname QR',     'Lakukan scan QR opname fisik aset dari mobile/web beserta foto & GPS', FALSE),
    ('erp_sync:view',   'system', 'Lihat Status Sync ERP',       'Pantau antrean outbox transaksi ke ERP (PR, Transfer, Return, Retire)', FALSE),
    ('erp_sync:manage', 'system', 'Kelola & Replay Sync ERP',    'Trigger sinkronisasi manual ass_mstr/assbk_mstr dan replay outbox gagal', TRUE)
ON CONFLICT (code) DO UPDATE
SET module       = EXCLUDED.module,
    label        = EXCLUDED.label,
    description  = EXCLUDED.description,
    is_sensitive = EXCLUDED.is_sensitive;

-- 4. Petakan Permission EAM ke System Roles Tenant SYGMA
-- SUPER_ADMIN: semua 6 izin EAM
INSERT INTO sys_role_permissions (tenant_id, role_id, permission_code)
SELECT r.tenant_id, r.id, p.code
FROM sys_roles r
JOIN sys_permissions p ON p.code IN (
    'asset:view', 'asset:manage', 'opname:view', 'opname:execute', 'erp_sync:view', 'erp_sync:manage'
)
WHERE r.tenant_id = '11111111-1111-1111-1111-111111111111'
  AND r.code = 'SUPER_ADMIN'
ON CONFLICT (tenant_id, role_id, permission_code) DO NOTHING;

-- ADMIN_GA: operasional EAM + opname + lihat outbox ERP
INSERT INTO sys_role_permissions (tenant_id, role_id, permission_code)
SELECT r.tenant_id, r.id, p.code
FROM sys_roles r
JOIN sys_permissions p ON p.code IN (
    'asset:view', 'asset:manage', 'opname:view', 'opname:execute', 'erp_sync:view'
)
WHERE r.tenant_id = '11111111-1111-1111-1111-111111111111'
  AND r.code = 'ADMIN_GA'
ON CONFLICT (tenant_id, role_id, permission_code) DO NOTHING;

-- APPROVER: read-only aset & hasil opname
INSERT INTO sys_role_permissions (tenant_id, role_id, permission_code)
SELECT r.tenant_id, r.id, p.code
FROM sys_roles r
JOIN sys_permissions p ON p.code IN ('asset:view', 'opname:view')
WHERE r.tenant_id = '11111111-1111-1111-1111-111111111111'
  AND r.code = 'APPROVER'
ON CONFLICT (tenant_id, role_id, permission_code) DO NOTHING;

-- SECURITY: lihat aset & bantu scan opname QR lapangan
INSERT INTO sys_role_permissions (tenant_id, role_id, permission_code)
SELECT r.tenant_id, r.id, p.code
FROM sys_roles r
JOIN sys_permissions p ON p.code IN ('asset:view', 'opname:view', 'opname:execute')
WHERE r.tenant_id = '11111111-1111-1111-1111-111111111111'
  AND r.code = 'SECURITY'
ON CONFLICT (tenant_id, role_id, permission_code) DO NOTHING;

-- 5. Naikkan perm_version agar sesi aktif segera membaca izin EAM terbaru
UPDATE sys_user_accounts
SET perm_version = perm_version + 1,
    updated_at   = NOW()
WHERE tenant_id = '11111111-1111-1111-1111-111111111111';

COMMIT;
