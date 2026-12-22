-- ============================================================================
-- Migration 000005: Seed Awal Master Referensi Dinamis (sys_reference_items)
-- Target DB   : pool_station_db (PostgreSQL 16 + PostGIS, RLS Multi-Tenant)
-- Cakupan     : VEHICLE_CATEGORY, EXPENSE_TYPE, LEGAL_DOC_TYPE,
--               OVERRIDE_REASON, ISSUE_CATEGORY, FUEL_TYPE
-- Sifat       : Idempotent (ON CONFLICT DO UPDATE) & RLS-Safe per tenant_id
-- ============================================================================

BEGIN;

DO $seed$
DECLARE
    v_tenant        RECORD;
    v_tenant_count  INT := 0;
BEGIN
    FOR v_tenant IN
        SELECT id FROM sys_tenants
    LOOP
        v_tenant_count := v_tenant_count + 1;

        -- Wajib set konteks tenant di awal transaksi agar lolos FORCE RLS
        PERFORM set_config('app.current_tenant_id', v_tenant.id::text, true);

        -- ====================================================================
        -- 1. VEHICLE_CATEGORY (Kategori Armada & Profil Checklist Dinamis)
        -- ====================================================================
        INSERT INTO sys_reference_items (
            tenant_id, category, code, label, description, sort_order, is_system, is_active, metadata
        )
        VALUES
            (v_tenant.id, 'VEHICLE_CATEGORY', 'MPV', 'MPV / Mobil Keluarga',
             'Kendaraan penumpang standar operasional (Avanza, Innova, Xpander, dll.)', 10, TRUE, TRUE,
             '{"seat_capacity": 7, "requires_kir": false, "is_ev": false, "checklist_profile": "PASSENGER_STD"}'::jsonb),

            (v_tenant.id, 'VEHICLE_CATEGORY', 'SUV', 'SUV / Medan Berat',
             'Kendaraan sport utility untuk kunjungan proyek atau jalan non-aspal', 20, TRUE, TRUE,
             '{"seat_capacity": 7, "requires_kir": false, "is_ev": false, "checklist_profile": "PASSENGER_STD"}'::jsonb),

            (v_tenant.id, 'VEHICLE_CATEGORY', 'SEDAN', 'Sedan / Direksi',
             'Kendaraan eksekutif untuk operasional manajemen & tamu VIP', 30, TRUE, TRUE,
             '{"seat_capacity": 5, "requires_kir": false, "is_ev": false, "checklist_profile": "PASSENGER_STD"}'::jsonb),

            (v_tenant.id, 'VEHICLE_CATEGORY', 'MINIBUS', 'Minibus / Commuter',
             'Kendaraan rombongan kapasitas besar (HiAce, Elf, dll.)', 40, TRUE, TRUE,
             '{"seat_capacity": 15, "requires_kir": true, "is_ev": false, "checklist_profile": "COMMERCIAL_PASSENGER"}'::jsonb),

            (v_tenant.id, 'VEHICLE_CATEGORY', 'PICKUP', 'Pick-Up / Bak Terbuka',
             'Kendaraan angkut barang operasional jarak dekat/menengah', 50, TRUE, TRUE,
             '{"seat_capacity": 3, "requires_kir": true, "is_ev": false, "checklist_profile": "CARGO_UTILITY"}'::jsonb),

            (v_tenant.id, 'VEHICLE_CATEGORY', 'BOX_TRUCK', 'Mobil Box / Engkel',
             'Kendaraan logistik tertutup untuk distribusi produk & inventaris', 60, TRUE, TRUE,
             '{"seat_capacity": 3, "requires_kir": true, "is_ev": false, "checklist_profile": "CARGO_BOX"}'::jsonb),

            (v_tenant.id, 'VEHICLE_CATEGORY', 'MOTORCYCLE', 'Sepeda Motor Operasional',
             'Kendaraan roda dua untuk kurir dokumen dan mobilitas cepat dalam kota', 70, TRUE, TRUE,
             '{"seat_capacity": 2, "requires_kir": false, "is_ev": false, "checklist_profile": "TWO_WHEELER"}'::jsonb),

            (v_tenant.id, 'VEHICLE_CATEGORY', 'EV_PASSENGER', 'Mobil Listrik (EV)',
             'Kendaraan penumpang berbasis baterai (wajib cek kabel charger & SoC)', 80, TRUE, TRUE,
             '{"seat_capacity": 5, "requires_kir": false, "is_ev": true, "checklist_profile": "EV_PASSENGER"}'::jsonb),

            (v_tenant.id, 'VEHICLE_CATEGORY', 'EV_COMMERCIAL', 'Kendaraan Niaga Listrik (EV)',
             'Kendaraan logistik/niaga berbasis baterai', 90, TRUE, TRUE,
             '{"seat_capacity": 2, "requires_kir": true, "is_ev": true, "checklist_profile": "EV_CARGO"}'::jsonb)
        ON CONFLICT (tenant_id, category, code) DO UPDATE
        SET label       = EXCLUDED.label,
            description = EXCLUDED.description,
            sort_order  = EXCLUDED.sort_order,
            is_system   = EXCLUDED.is_system,
            metadata    = EXCLUDED.metadata,
            updated_at  = NOW();

        -- ====================================================================
        -- 2. EXPENSE_TYPE (Kategori Biaya Perjalanan & Operasional Armada)
        -- ====================================================================
        INSERT INTO sys_reference_items (
            tenant_id, category, code, label, description, sort_order, is_system, is_active, metadata
        )
        VALUES
            (v_tenant.id, 'EXPENSE_TYPE', 'FUEL', 'Pengisian BBM / EV Charging',
             'Biaya pengisian bahan bakar minyak atau stasiun pengisian daya listrik', 10, TRUE, TRUE,
             '{"requires_receipt": true, "requires_odometer": true, "supports_fleet_card": true, "chargeable_to_cost_center": true}'::jsonb),

            (v_tenant.id, 'EXPENSE_TYPE', 'TOLL', 'Tarif Tol / Top-Up E-Toll',
             'Biaya jalan tol termasuk pengisian saldo kartu e-toll inventaris', 20, TRUE, TRUE,
             '{"requires_receipt": true, "requires_odometer": false, "supports_fleet_card": true, "chargeable_to_cost_center": true}'::jsonb),

            (v_tenant.id, 'EXPENSE_TYPE', 'PARKING', 'Parkir Operasional',
             'Biaya parkir harian di lokasi kunjungan, bandara, atau gedung', 30, TRUE, TRUE,
             '{"requires_receipt": true, "requires_odometer": false, "supports_fleet_card": true, "chargeable_to_cost_center": true}'::jsonb),

            (v_tenant.id, 'EXPENSE_TYPE', 'OVERNIGHT_PARKING', 'Parkir Inap / Pengamanan',
             'Biaya parkir menginap saat perjalanan dinas luar kota', 40, TRUE, TRUE,
             '{"requires_receipt": true, "requires_odometer": false, "supports_fleet_card": false, "chargeable_to_cost_center": true}'::jsonb),

            (v_tenant.id, 'EXPENSE_TYPE', 'CAR_WASH', 'Cuci Kendaraan & Kebersihan',
             'Biaya pencucian bodi dan pembersihan interior kendaraan', 50, TRUE, TRUE,
             '{"requires_receipt": true, "requires_odometer": false, "supports_fleet_card": false, "chargeable_to_cost_center": true}'::jsonb),

            (v_tenant.id, 'EXPENSE_TYPE', 'TIRE_PATCH', 'Tambal Ban / Isi Nitrogen',
             'Biaya penanganan darurat ban bocor atau pengisian tekanan ban di jalan', 60, TRUE, TRUE,
             '{"requires_receipt": true, "requires_odometer": true, "supports_fleet_card": false, "chargeable_to_cost_center": true}'::jsonb),

            (v_tenant.id, 'EXPENSE_TYPE', 'DRIVER_ALLOWANCE', 'Uang Jalan / Makan Supir',
             'Biaya konsumsi atau uang saku operasional supir untuk tugas luar kota', 70, TRUE, TRUE,
             '{"requires_receipt": false, "requires_odometer": false, "supports_fleet_card": false, "chargeable_to_cost_center": true}'::jsonb),

            (v_tenant.id, 'EXPENSE_TYPE', 'MISC_OPERATIONAL', 'Biaya Operasional Lainnya',
             'Pengeluaran insidental di lapangan (ferry, retribusi kawasan, dll.)', 80, TRUE, TRUE,
             '{"requires_receipt": true, "requires_odometer": false, "supports_fleet_card": false, "chargeable_to_cost_center": true}'::jsonb)
        ON CONFLICT (tenant_id, category, code) DO UPDATE
        SET label       = EXCLUDED.label,
            description = EXCLUDED.description,
            sort_order  = EXCLUDED.sort_order,
            is_system   = EXCLUDED.is_system,
            metadata    = EXCLUDED.metadata,
            updated_at  = NOW();

        -- ====================================================================
        -- 3. LEGAL_DOC_TYPE (Dokumen Legal, Pajak, Asuransi & Kontrak)
        -- ====================================================================
        INSERT INTO sys_reference_items (
            tenant_id, category, code, label, description, sort_order, is_system, is_active, metadata
        )
        VALUES
            (v_tenant.id, 'LEGAL_DOC_TYPE', 'STNK_ANNUAL', 'Pajak STNK Tahunan',
             'Pengesahan dan pembayaran pajak kendaraan bermotor (PKB) tahunan', 10, TRUE, TRUE,
             '{"renewal_cycle_months": 12, "reminder_days_before": [30, 14, 7], "applies_to": ["OWNED", "RENTED"]}'::jsonb),

            (v_tenant.id, 'LEGAL_DOC_TYPE', 'STNK_5YEAR', 'Ganti Plat / STNK 5 Tahunan',
             'Perpanjangan STNK dan penggantian TNKB (plat nomor) setiap 5 tahun', 20, TRUE, TRUE,
             '{"renewal_cycle_months": 60, "reminder_days_before": [60, 30, 7], "applies_to": ["OWNED", "RENTED"]}'::jsonb),

            (v_tenant.id, 'LEGAL_DOC_TYPE', 'KIR', 'Uji Berkala Kendaraan (KIR)',
             'Sertifikat uji kelayakan kendaraan niaga/angkutan setiap 6 bulan', 30, TRUE, TRUE,
             '{"renewal_cycle_months": 6, "reminder_days_before": [30, 14, 7], "applies_to": ["OWNED", "RENTED"], "commercial_only": true}'::jsonb),

            (v_tenant.id, 'LEGAL_DOC_TYPE', 'INSURANCE_ALL_RISK', 'Asuransi Comprehensive (All-Risk)',
             'Polis asuransi pertanggungan menyeluruh termasuk perluasan pihak ketiga', 40, TRUE, TRUE,
             '{"renewal_cycle_months": 12, "reminder_days_before": [30, 14, 7], "applies_to": ["OWNED", "RENTED"]}'::jsonb),

            (v_tenant.id, 'LEGAL_DOC_TYPE', 'INSURANCE_TLO', 'Asuransi Total Loss Only (TLO)',
             'Polis asuransi untuk kehilangan atau kerusakan di atas 75 persen', 50, TRUE, TRUE,
             '{"renewal_cycle_months": 12, "reminder_days_before": [30, 14, 7], "applies_to": ["OWNED", "RENTED"]}'::jsonb),

            (v_tenant.id, 'LEGAL_DOC_TYPE', 'RENTAL_CONTRACT', 'Kontrak / PO Sewa Vendor',
             'Dokumen perjanjian sewa kendaraan rental beserta batas kuota KM', 60, TRUE, TRUE,
             '{"renewal_cycle_months": 12, "reminder_days_before": [45, 30, 7], "applies_to": ["RENTED"], "auto_lock_on_expiry": true}'::jsonb),

            (v_tenant.id, 'LEGAL_DOC_TYPE', 'BRANDING_TAX', 'Izin / Pajak Reklame Branding Mobil',
             'Izin penempelan stiker atau branding perusahaan pada bodi kendaraan', 70, FALSE, TRUE,
             '{"renewal_cycle_months": 12, "reminder_days_before": [30, 7], "applies_to": ["OWNED", "RENTED"]}'::jsonb)
        ON CONFLICT (tenant_id, category, code) DO UPDATE
        SET label       = EXCLUDED.label,
            description = EXCLUDED.description,
            sort_order  = EXCLUDED.sort_order,
            is_system   = EXCLUDED.is_system,
            metadata    = EXCLUDED.metadata,
            updated_at  = NOW();

        -- ====================================================================
        -- 4. OVERRIDE_REASON (Alasan Break-Glass, Force Release & Swap Unit)
        -- ====================================================================
        INSERT INTO sys_reference_items (
            tenant_id, category, code, label, description, sort_order, is_system, is_active, metadata
        )
        VALUES
            (v_tenant.id, 'OVERRIDE_REASON', 'EXECUTIVE_URGENT', 'Kebutuhan Mendesak Direksi / Pimpinan',
             'Pengalihan prioritas unit untuk agenda strategis pimpinan yang mendadak', 10, TRUE, TRUE,
             '{"requires_audit_note": true, "notify_affected_user": true, "severity": "HIGH"}'::jsonb),

            (v_tenant.id, 'OVERRIDE_REASON', 'VEHICLE_BREAKDOWN', 'Unit Utama Mogok / Tidak Layak Jalan',
             'Penggantian unit karena kerusakan teknis mendadak atau temuan inspeksi kritis', 20, TRUE, TRUE,
             '{"requires_audit_note": true, "notify_affected_user": true, "severity": "HIGH"}'::jsonb),

            (v_tenant.id, 'OVERRIDE_REASON', 'PREVIOUS_TRIP_OVERDUE', 'Peminjam Sebelumnya Terlambat Kembali',
             'Relokasi ke unit setara karena kendaraan sebelumnya masih berstatus overdue', 30, TRUE, TRUE,
             '{"requires_audit_note": true, "notify_affected_user": true, "severity": "MEDIUM"}'::jsonb),

            (v_tenant.id, 'OVERRIDE_REASON', 'EMERGENCY_LOGISTICS', 'Operasional / Pengiriman Darurat',
             'Kebutuhan darurat operasional lapangan atau distribusi mendesak', 40, TRUE, TRUE,
             '{"requires_audit_note": true, "notify_affected_user": true, "severity": "HIGH"}'::jsonb),

            (v_tenant.id, 'OVERRIDE_REASON', 'VENDOR_REPLACEMENT', 'Penukaran Unit Pengganti Rental Vendor',
             'Unit rental diganti sementara oleh vendor saat servis atau klaim garansi', 50, TRUE, TRUE,
             '{"requires_audit_note": true, "notify_affected_user": true, "severity": "LOW"}'::jsonb),

            (v_tenant.id, 'OVERRIDE_REASON', 'SAFETY_EMERGENCY', 'Keadaan Darurat Medis / Keselamatan',
             'Penggunaan instan (break-glass) untuk situasi darurat kesehatan atau keamanan', 60, TRUE, TRUE,
             '{"requires_audit_note": true, "notify_affected_user": true, "notify_super_admin": true, "severity": "CRITICAL"}'::jsonb),

            (v_tenant.id, 'OVERRIDE_REASON', 'CAPACITY_OPTIMIZATION', 'Optimasi Kapasitas / Efisiensi Pool',
             'Penyesuaian tipe kendaraan agar kapasitas penumpang/barang lebih sesuai', 70, FALSE, TRUE,
             '{"requires_audit_note": true, "notify_affected_user": true, "severity": "LOW"}'::jsonb)
        ON CONFLICT (tenant_id, category, code) DO UPDATE
        SET label       = EXCLUDED.label,
            description = EXCLUDED.description,
            sort_order  = EXCLUDED.sort_order,
            is_system   = EXCLUDED.is_system,
            metadata    = EXCLUDED.metadata,
            updated_at  = NOW();

        -- ====================================================================
        -- 5. ISSUE_CATEGORY (Kategori Temuan Lapangan, DTC & Safety Recall)
        -- ====================================================================
        INSERT INTO sys_reference_items (
            tenant_id, category, code, label, description, sort_order, is_system, is_active, metadata
        )
        VALUES
            (v_tenant.id, 'ISSUE_CATEGORY', 'BRAKE_SYSTEM', 'Sistem Pengereman',
             'Kampas rem tipis, rem berbunyi/blong, minyak rem bocor, atau rem parkir lemah', 10, TRUE, TRUE,
             '{"default_priority": "CRITICAL", "auto_unsafe_to_drive": true, "warranty_component": "BRAKE"}'::jsonb),

            (v_tenant.id, 'ISSUE_CATEGORY', 'ENGINE_TRANSMISSION', 'Mesin & Transmisi',
             'Mesin overheat, kebocoran oli, perpindahan gigi kasar, atau indikator check engine menyala', 20, TRUE, TRUE,
             '{"default_priority": "HIGH", "auto_unsafe_to_drive": true, "warranty_component": "POWERTRAIN"}'::jsonb),

            (v_tenant.id, 'ISSUE_CATEGORY', 'STEERING_SUSPENSION', 'Kemudi & Kaki-Kaki',
             'Setir berat/bergetar, bunyi kaki-kaki, shockbreaker bocor, atau spooring miring', 30, TRUE, TRUE,
             '{"default_priority": "HIGH", "auto_unsafe_to_drive": false, "warranty_component": "SUSPENSION"}'::jsonb),

            (v_tenant.id, 'ISSUE_CATEGORY', 'TIRE_WHEEL', 'Ban & Velg',
             'Ban gundul/benjol, tekanan kurang, bocor halus, atau ban cadangan tidak siap pakai', 40, TRUE, TRUE,
             '{"default_priority": "HIGH", "auto_unsafe_to_drive": false, "warranty_component": "TIRE"}'::jsonb),

            (v_tenant.id, 'ISSUE_CATEGORY', 'ELECTRICAL_BATTERY', 'Kelistrikan & Aki / Baterai EV',
             'Aki lemah/soak, alternator bermasalah, power window macet, atau kendala charging EV', 50, TRUE, TRUE,
             '{"default_priority": "HIGH", "auto_unsafe_to_drive": false, "warranty_component": "BATTERY"}'::jsonb),

            (v_tenant.id, 'ISSUE_CATEGORY', 'LIGHTS_SIGNALS', 'Lampu & Klakson',
             'Lampu utama, lampu rem, lampu sein, hazard, atau klakson mati/redup', 60, TRUE, TRUE,
             '{"default_priority": "MEDIUM", "auto_unsafe_to_drive": false, "warranty_component": "ELECTRICAL"}'::jsonb),

            (v_tenant.id, 'ISSUE_CATEGORY', 'AC_COOLING', 'AC & Pendingin Kabin',
             'AC kurang dingin, bau tidak sedap, blower bising, atau kebocoran freon', 70, TRUE, TRUE,
             '{"default_priority": "MEDIUM", "auto_unsafe_to_drive": false, "warranty_component": "AC"}'::jsonb),

            (v_tenant.id, 'ISSUE_CATEGORY', 'BODY_GLASS', 'Bodi, Kaca & Wiper',
             'Baret/penyok baru, kaca retak, spion rusak, atau karet wiper getas', 80, TRUE, TRUE,
             '{"default_priority": "LOW", "auto_unsafe_to_drive": false, "warranty_component": "BODY"}'::jsonb),

            (v_tenant.id, 'ISSUE_CATEGORY', 'CABIN_INTERIOR', 'Interior & Kebersihan Kabin',
             'Jok rusak, seatbelt macet, karpet basah, atau kabin kotor/berbau', 90, TRUE, TRUE,
             '{"default_priority": "LOW", "auto_unsafe_to_drive": false, "warranty_component": "INTERIOR"}'::jsonb),

            (v_tenant.id, 'ISSUE_CATEGORY', 'SAFETY_EQUIPMENT', 'Perlengkapan Keselamatan & Tools',
             'APAR kedaluwarsa/kosong, dongkrak hilang, segitiga pengaman atau P3K tidak lengkap', 100, TRUE, TRUE,
             '{"default_priority": "MEDIUM", "auto_unsafe_to_drive": false, "warranty_component": "EQUIPMENT"}'::jsonb),

            (v_tenant.id, 'ISSUE_CATEGORY', 'OBD_DTC_FAULT', 'Kode Error Telematika (OBD-II DTC)',
             'Temuan otomatis dari integrasi GPS/telematika pembacaan ECU kendaraan', 110, TRUE, TRUE,
             '{"default_priority": "HIGH", "auto_unsafe_to_drive": false, "warranty_component": "ENGINE"}'::jsonb),

            (v_tenant.id, 'ISSUE_CATEGORY', 'SAFETY_RECALL', 'Buletin Recall Pabrikan',
             'Penarikan perbaikan resmi dari ATPM/pabrikan berdasarkan model & nomor rangka', 120, TRUE, TRUE,
             '{"default_priority": "CRITICAL", "auto_unsafe_to_drive": false, "warranty_component": "VEHICLE"}'::jsonb)
        ON CONFLICT (tenant_id, category, code) DO UPDATE
        SET label       = EXCLUDED.label,
            description = EXCLUDED.description,
            sort_order  = EXCLUDED.sort_order,
            is_system   = EXCLUDED.is_system,
            metadata    = EXCLUDED.metadata,
            updated_at  = NOW();

        -- ====================================================================
        -- 6. FUEL_TYPE (Jenis BBM & Energi Listrik untuk Analitik Efisiensi)
        -- ====================================================================
        INSERT INTO sys_reference_items (
            tenant_id, category, code, label, description, sort_order, is_system, is_active, metadata
        )
        VALUES
            (v_tenant.id, 'FUEL_TYPE', 'PERTALITE', 'Bensin RON 90 (Pertalite)',
             'Bahan bakar bensin standar RON 90', 10, TRUE, TRUE,
             '{"unit": "LITER", "grade": "RON_90", "is_electric": false, "normal_km_per_unit_min": 6, "normal_km_per_unit_max": 22}'::jsonb),

            (v_tenant.id, 'FUEL_TYPE', 'PERTAMAX', 'Bensin RON 92 (Pertamax / Setara)',
             'Bahan bakar bensin non-subsidi RON 92 (Pertamax, Shell Super, BP 92)', 20, TRUE, TRUE,
             '{"unit": "LITER", "grade": "RON_92", "is_electric": false, "normal_km_per_unit_min": 7, "normal_km_per_unit_max": 24}'::jsonb),

            (v_tenant.id, 'FUEL_TYPE', 'PERTAMAX_TURBO', 'Bensin RON 95/98 (Pertamax Green/Turbo)',
             'Bahan bakar bensin oktan tinggi untuk mesin kompresi tinggi', 30, TRUE, TRUE,
             '{"unit": "LITER", "grade": "RON_98", "is_electric": false, "normal_km_per_unit_min": 6, "normal_km_per_unit_max": 22}'::jsonb),

            (v_tenant.id, 'FUEL_TYPE', 'BIOSOLAR', 'Solar CN 48 (Biosolar)',
             'Bahan bakar diesel standar CN 48 untuk kendaraan niaga tertentu', 40, TRUE, TRUE,
             '{"unit": "LITER", "grade": "CN_48", "is_electric": false, "normal_km_per_unit_min": 5, "normal_km_per_unit_max": 18}'::jsonb),

            (v_tenant.id, 'FUEL_TYPE', 'DEXLITE', 'Diesel CN 51 (Dexlite)',
             'Bahan bakar diesel non-subsidi CN 51 untuk MPV/SUV & niaga modern', 50, TRUE, TRUE,
             '{"unit": "LITER", "grade": "CN_51", "is_electric": false, "normal_km_per_unit_min": 6, "normal_km_per_unit_max": 20}'::jsonb),

            (v_tenant.id, 'FUEL_TYPE', 'PERTAMINA_DEX', 'Diesel CN 53 (Pertamina Dex / V-Power Diesel)',
             'Bahan bakar diesel sulfur rendah Euro 4 untuk mesin common-rail', 60, TRUE, TRUE,
             '{"unit": "LITER", "grade": "CN_53", "is_electric": false, "normal_km_per_unit_min": 7, "normal_km_per_unit_max": 20}'::jsonb),

            (v_tenant.id, 'FUEL_TYPE', 'EV_AC_CHARGING', 'Listrik EV — AC Charging (Pool / SPKLU)',
             'Pengisian daya arus bolak-balik (AC) standar di pool kantor atau SPKLU', 70, TRUE, TRUE,
             '{"unit": "KWH", "grade": "AC", "is_electric": true, "normal_km_per_unit_min": 4, "normal_km_per_unit_max": 10}'::jsonb),

            (v_tenant.id, 'FUEL_TYPE', 'EV_DC_FAST', 'Listrik EV — DC Fast Charging (SPKLU)',
             'Pengisian daya cepat arus searah (DC) di SPKLU publik/rest area', 80, TRUE, TRUE,
             '{"unit": "KWH", "grade": "DC_FAST", "is_electric": true, "normal_km_per_unit_min": 4, "normal_km_per_unit_max": 10}'::jsonb)
        ON CONFLICT (tenant_id, category, code) DO UPDATE
        SET label       = EXCLUDED.label,
            description = EXCLUDED.description,
            sort_order  = EXCLUDED.sort_order,
            is_system   = EXCLUDED.is_system,
            metadata    = EXCLUDED.metadata,
            updated_at  = NOW();
    END LOOP;

    IF v_tenant_count = 0 THEN
        RAISE NOTICE 'Tidak ada tenant ditemukan di sys_tenants. Jalankan migrations/000002_seed_dev.sql terlebih dahulu.';
    ELSE
        RAISE NOTICE 'Seed sys_reference_items selesai untuk % tenant (6 kategori, 51 item per tenant).', v_tenant_count;
    END IF;
END
$seed$;

COMMIT;
