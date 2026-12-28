-- 000019_driver_assignment_trip_dossier.up.sql
-- Additive Pre-Flight & Post-Flight dossier columns on bkg_driver_assignments.
-- Does NOT modify any of the 23 core tables from 000001_init_schema.

ALTER TABLE bkg_driver_assignments
    ADD COLUMN IF NOT EXISTS actual_started_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS actual_completed_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS start_odometer_km INTEGER,
    ADD COLUMN IF NOT EXISTS start_fuel_pct INTEGER,
    ADD COLUMN IF NOT EXISTS start_checklist_json JSONB NOT NULL DEFAULT '{}'::jsonb,
    ADD COLUMN IF NOT EXISTS start_photo_urls JSONB NOT NULL DEFAULT '[]'::jsonb,
    ADD COLUMN IF NOT EXISTS start_notes TEXT,
    ADD COLUMN IF NOT EXISTS start_ready_confirmed BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS end_odometer_km INTEGER,
    ADD COLUMN IF NOT EXISTS end_fuel_pct INTEGER,
    ADD COLUMN IF NOT EXISTS end_photo_urls JSONB NOT NULL DEFAULT '[]'::jsonb,
    ADD COLUMN IF NOT EXISTS end_notes TEXT,
    ADD COLUMN IF NOT EXISTS end_ready_confirmed BOOLEAN NOT NULL DEFAULT FALSE;

-- Idempotent backfill from aud_audit_logs for existing START inspections.
WITH latest_start AS (
    SELECT DISTINCT ON (tenant_id, entity_id)
        tenant_id,
        entity_id,
        created_at,
        after_data->'inspection' AS insp
    FROM aud_audit_logs
    WHERE action = 'DRIVER_ASSIGNMENT_STATUS_UPDATED'
      AND entity_type = 'bkg_driver_assignments'
      AND after_data ? 'inspection'
      AND UPPER(COALESCE(after_data->'inspection'->>'phase', '')) = 'START'
    ORDER BY tenant_id, entity_id, created_at DESC
)
UPDATE bkg_driver_assignments da
SET
    actual_started_at = COALESCE(da.actual_started_at, ls.created_at),
    start_odometer_km = COALESCE(da.start_odometer_km, NULLIF(ls.insp->>'odometer_km', '')::integer),
    start_fuel_pct = COALESCE(da.start_fuel_pct, NULLIF(ls.insp->>'fuel_level_pct', '')::integer),
    start_checklist_json = CASE
        WHEN da.start_checklist_json = '{}'::jsonb AND jsonb_typeof(ls.insp->'document_checklist') = 'object'
            THEN ls.insp->'document_checklist'
        ELSE da.start_checklist_json
    END,
    start_photo_urls = CASE
        WHEN da.start_photo_urls = '[]'::jsonb AND jsonb_typeof(ls.insp->'photo_urls') = 'array'
            THEN ls.insp->'photo_urls'
        ELSE da.start_photo_urls
    END,
    start_notes = COALESCE(NULLIF(da.start_notes, ''), NULLIF(ls.insp->>'notes', '')),
    start_ready_confirmed = da.start_ready_confirmed OR COALESCE((ls.insp->>'ready_confirmed')::boolean, FALSE)
FROM latest_start ls
WHERE da.tenant_id = ls.tenant_id
  AND da.id::text = ls.entity_id;

-- Idempotent backfill from aud_audit_logs for existing END inspections.
WITH latest_end AS (
    SELECT DISTINCT ON (tenant_id, entity_id)
        tenant_id,
        entity_id,
        created_at,
        after_data->'inspection' AS insp
    FROM aud_audit_logs
    WHERE action = 'DRIVER_ASSIGNMENT_STATUS_UPDATED'
      AND entity_type = 'bkg_driver_assignments'
      AND after_data ? 'inspection'
      AND UPPER(COALESCE(after_data->'inspection'->>'phase', '')) = 'END'
    ORDER BY tenant_id, entity_id, created_at DESC
)
UPDATE bkg_driver_assignments da
SET
    actual_completed_at = COALESCE(da.actual_completed_at, le.created_at),
    end_odometer_km = COALESCE(da.end_odometer_km, NULLIF(le.insp->>'odometer_km', '')::integer),
    end_fuel_pct = COALESCE(da.end_fuel_pct, NULLIF(le.insp->>'fuel_level_pct', '')::integer),
    end_photo_urls = CASE
        WHEN da.end_photo_urls = '[]'::jsonb AND jsonb_typeof(le.insp->'photo_urls') = 'array'
            THEN le.insp->'photo_urls'
        ELSE da.end_photo_urls
    END,
    end_notes = COALESCE(NULLIF(da.end_notes, ''), NULLIF(le.insp->>'notes', '')),
    end_ready_confirmed = da.end_ready_confirmed OR COALESCE((le.insp->>'ready_confirmed')::boolean, FALSE)
FROM latest_end le
WHERE da.tenant_id = le.tenant_id
  AND da.id::text = le.entity_id;
