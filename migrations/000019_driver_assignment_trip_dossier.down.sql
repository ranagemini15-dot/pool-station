-- 000019_driver_assignment_trip_dossier.down.sql
ALTER TABLE bkg_driver_assignments
    DROP COLUMN IF EXISTS end_ready_confirmed,
    DROP COLUMN IF EXISTS end_notes,
    DROP COLUMN IF EXISTS end_photo_urls,
    DROP COLUMN IF EXISTS end_fuel_pct,
    DROP COLUMN IF EXISTS end_odometer_km,
    DROP COLUMN IF EXISTS start_ready_confirmed,
    DROP COLUMN IF EXISTS start_notes,
    DROP COLUMN IF EXISTS start_photo_urls,
    DROP COLUMN IF EXISTS start_checklist_json,
    DROP COLUMN IF EXISTS start_fuel_pct,
    DROP COLUMN IF EXISTS start_odometer_km,
    DROP COLUMN IF EXISTS actual_completed_at,
    DROP COLUMN IF EXISTS actual_started_at;
