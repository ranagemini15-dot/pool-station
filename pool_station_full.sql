--
-- PostgreSQL database dump
--

-- Dumped from database version 16.4
-- Dumped by pg_dump version 16.4

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: adminpack; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS adminpack WITH SCHEMA pg_catalog;


--
-- Name: EXTENSION adminpack; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION adminpack IS 'administrative functions for PostgreSQL';


--
-- Name: btree_gist; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS btree_gist WITH SCHEMA public;


--
-- Name: EXTENSION btree_gist; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION btree_gist IS 'support for indexing common datatypes in GiST';


--
-- Name: pgcrypto; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA public;


--
-- Name: EXTENSION pgcrypto; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION pgcrypto IS 'cryptographic functions';


--
-- Name: postgis; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS postgis WITH SCHEMA public;


--
-- Name: EXTENSION postgis; Type: COMMENT; Schema: -; Owner: -
--

COMMENT ON EXTENSION postgis IS 'PostGIS geometry and geography spatial types and functions';


--
-- Name: approval_decision; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.approval_decision AS ENUM (
    'PENDING',
    'APPROVED',
    'REJECTED',
    'ESCALATED'
);


--
-- Name: audit_actor_type; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.audit_actor_type AS ENUM (
    'USER',
    'SYSTEM_CRON',
    'HRIS_WEBHOOK',
    'TELEMATICS_WEBHOOK'
);


--
-- Name: booking_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.booking_status AS ENUM (
    'DRAFT',
    'PENDING_APPROVAL',
    'APPROVED',
    'REJECTED',
    'CHECKED_OUT',
    'CHECKED_IN',
    'COMPLETED',
    'CANCELLED',
    'AUTO_RELEASED'
);


--
-- Name: cost_bearer_type; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.cost_bearer_type AS ENUM (
    'COMPANY',
    'PERSONAL'
);


--
-- Name: driver_mode; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.driver_mode AS ENUM (
    'SELF',
    'INTERNAL_DRIVER',
    'EXTERNAL_DRIVER',
    'VENDOR_DRIVER'
);


--
-- Name: driver_schedule_type; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.driver_schedule_type AS ENUM (
    'SHIFT',
    'LEAVE',
    'SICK',
    'PERMIT',
    'OFF'
);


--
-- Name: employee_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.employee_status AS ENUM (
    'ACTIVE',
    'RESIGNED',
    'INACTIVE',
    'SUSPENDED'
);


--
-- Name: expense_type; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.expense_type AS ENUM (
    'FUEL',
    'ETOLL',
    'PARKING',
    'WASH',
    'FINE',
    'OTHER'
);


--
-- Name: fine_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.fine_status AS ENUM (
    'UNPAID',
    'PAID',
    'DISPUTED'
);


--
-- Name: fleet_card_type; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.fleet_card_type AS ENUM (
    'ETOLL',
    'FUEL_CARD'
);


--
-- Name: geofence_alert_type; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.geofence_alert_type AS ENUM (
    'EXIT_ZONE',
    'AFTER_HOURS',
    'OVERDUE'
);


--
-- Name: geofence_type; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.geofence_type AS ENUM (
    'POOL',
    'OPERATIONAL_ZONE',
    'WORKSHOP'
);


--
-- Name: handover_type; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.handover_type AS ENUM (
    'CHECK_OUT',
    'CHECK_IN'
);


--
-- Name: incident_type; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.incident_type AS ENUM (
    'ACCIDENT',
    'BREAKDOWN',
    'DAMAGE',
    'THEFT'
);


--
-- Name: telemetry_source; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.telemetry_source AS ENUM (
    'MOBILE_GPS',
    'HARDWARE_GPS'
);


--
-- Name: trip_purpose; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.trip_purpose AS ENUM (
    'OPERASIONAL',
    'PRIBADI'
);


--
-- Name: user_role; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.user_role AS ENUM (
    'SUPER_ADMIN',
    'ADMIN_GA',
    'APPROVER',
    'SECURITY',
    'DRIVER',
    'USER'
);


--
-- Name: vehicle_category; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.vehicle_category AS ENUM (
    'MPV',
    'SUV',
    'SEDAN',
    'PICKUP',
    'BOX',
    'MOTORCYCLE',
    'EV'
);


--
-- Name: vehicle_doc_type; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.vehicle_doc_type AS ENUM (
    'STNK_ANNUAL',
    'STNK_5YEAR',
    'KIR',
    'INSURANCE',
    'TAX',
    'CONTRACT'
);


--
-- Name: vehicle_ownership; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.vehicle_ownership AS ENUM (
    'OWNED',
    'RENTED'
);


--
-- Name: vehicle_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.vehicle_status AS ENUM (
    'AVAILABLE',
    'DUE_SOON',
    'BOOKED',
    'IN_USE',
    'MAINTENANCE',
    'OVERDUE',
    'OUT_OF_SERVICE'
);


--
-- Name: work_order_status; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.work_order_status AS ENUM (
    'OPEN',
    'IN_PROGRESS',
    'WAITING_PARTS',
    'COMPLETED',
    'CANCELLED'
);


--
-- Name: work_order_type; Type: TYPE; Schema: public; Owner: -
--

CREATE TYPE public.work_order_type AS ENUM (
    'PREVENTIVE',
    'CORRECTIVE',
    'VENDOR_SERVICE'
);


--
-- Name: fn_prevent_audit_mutation(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_prevent_audit_mutation() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    RAISE EXCEPTION 'Tabel aud_audit_logs bersifat immutable (append-only): operasi % ditolak.', TG_OP;
END;
$$;


--
-- Name: fn_set_updated_at(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.fn_set_updated_at() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.updated_at := NOW();
    RETURN NEW;
END;
$$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: ast_assets; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ast_assets (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    asset_code character varying(60) NOT NULL,
    qr_code character varying(120) NOT NULL,
    name character varying(180) NOT NULL,
    asset_class character varying(30) DEFAULT 'EQUIPMENT'::character varying NOT NULL,
    operational_status character varying(30) DEFAULT 'PENDING_ONBOARDING'::character varying NOT NULL,
    condition_status character varying(20) DEFAULT 'GOOD'::character varying NOT NULL,
    pool_id uuid,
    location_note character varying(180),
    custodian_user_id uuid,
    vehicle_id uuid,
    erp_ass_oid uuid,
    erp_ass_id bigint,
    erp_dom_id smallint,
    erp_en_id integer,
    erp_pt_id bigint,
    erp_ptnr_id integer,
    erp_its_id integer,
    erp_loc_id integer,
    erp_st_purc_id integer,
    erp_lic_type_id integer,
    erp_emp_dept_id integer,
    erp_emp_rg_id integer,
    erp_cost_center_id integer,
    erp_ref_reqd_oid uuid,
    erp_ref_pod_oid uuid,
    erp_ref_rcvd_oid uuid,
    erp_ref_ap_oid uuid,
    erp_assbk_oid uuid,
    erp_fabk_id bigint,
    erp_famt_id bigint,
    acquisition_cost numeric(18,2) DEFAULT 0 NOT NULL,
    book_value numeric(18,2) DEFAULT 0 NOT NULL,
    monthly_depreciation numeric(18,2) DEFAULT 0 NOT NULL,
    erp_mch_oid uuid,
    erp_mch_meta_json jsonb DEFAULT '{}'::jsonb NOT NULL,
    erp_synced_at timestamp with time zone,
    last_opname_at timestamp with time zone,
    notes text,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    equipment_id uuid,
    CONSTRAINT ast_assets_asset_class_check CHECK (((asset_class)::text = ANY ((ARRAY['VEHICLE'::character varying, 'MACHINERY'::character varying, 'IT_DEVICE'::character varying, 'EQUIPMENT'::character varying, 'FURNITURE'::character varying, 'BUILDING'::character varying])::text[]))),
    CONSTRAINT ast_assets_condition_status_check CHECK (((condition_status)::text = ANY ((ARRAY['GOOD'::character varying, 'MINOR_DAMAGE'::character varying, 'MAJOR_DAMAGE'::character varying, 'UNUSABLE'::character varying])::text[]))),
    CONSTRAINT ast_assets_operational_status_check CHECK (((operational_status)::text = ANY ((ARRAY['PENDING_ONBOARDING'::character varying, 'ACTIVE'::character varying, 'IN_USE'::character varying, 'MAINTENANCE'::character varying, 'RETURNED'::character varying, 'RETIRED'::character varying, 'LOST'::character varying])::text[])))
);

ALTER TABLE ONLY public.ast_assets FORCE ROW LEVEL SECURITY;


--
-- Name: ast_opname_scans; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ast_opname_scans (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    session_id uuid NOT NULL,
    asset_id uuid NOT NULL,
    scanned_by uuid NOT NULL,
    scanned_at timestamp with time zone DEFAULT now() NOT NULL,
    found_status character varying(20) DEFAULT 'MATCH'::character varying NOT NULL,
    condition_status character varying(20) DEFAULT 'GOOD'::character varying NOT NULL,
    actual_pool_id uuid,
    actual_custodian_user_id uuid,
    gps_lat double precision,
    gps_lon double precision,
    photo_urls jsonb DEFAULT '[]'::jsonb NOT NULL,
    recommended_erp_action character varying(25) DEFAULT 'NONE'::character varying NOT NULL,
    notes text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ast_opname_scans_condition_status_check CHECK (((condition_status)::text = ANY ((ARRAY['GOOD'::character varying, 'MINOR_DAMAGE'::character varying, 'MAJOR_DAMAGE'::character varying, 'UNUSABLE'::character varying])::text[]))),
    CONSTRAINT ast_opname_scans_found_status_check CHECK (((found_status)::text = ANY ((ARRAY['MATCH'::character varying, 'WRONG_LOCATION'::character varying, 'WRONG_CUSTODIAN'::character varying, 'DAMAGED'::character varying, 'MISSING'::character varying])::text[]))),
    CONSTRAINT ast_opname_scans_recommended_erp_action_check CHECK (((recommended_erp_action)::text = ANY ((ARRAY['NONE'::character varying, 'ASSET_TRANSFER'::character varying, 'ASSET_RETURN'::character varying, 'ASSET_RETIRE'::character varying])::text[])))
);

ALTER TABLE ONLY public.ast_opname_scans FORCE ROW LEVEL SECURITY;


--
-- Name: ast_opname_sessions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ast_opname_sessions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    session_code character varying(40) NOT NULL,
    title character varying(160) NOT NULL,
    pool_id uuid,
    erp_loc_id integer,
    erp_emp_dept_id integer,
    status character varying(20) DEFAULT 'OPEN'::character varying NOT NULL,
    started_at timestamp with time zone DEFAULT now() NOT NULL,
    completed_at timestamp with time zone,
    created_by uuid NOT NULL,
    notes text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ast_opname_sessions_status_check CHECK (((status)::text = ANY ((ARRAY['OPEN'::character varying, 'IN_PROGRESS'::character varying, 'COMPLETED'::character varying, 'CANCELLED'::character varying])::text[])))
);

ALTER TABLE ONLY public.ast_opname_sessions FORCE ROW LEVEL SECURITY;


--
-- Name: aud_audit_logs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.aud_audit_logs (
    id bigint NOT NULL,
    tenant_id uuid NOT NULL,
    actor_type public.audit_actor_type NOT NULL,
    actor_id uuid,
    actor_role character varying(30),
    module character varying(30) NOT NULL,
    action character varying(60) NOT NULL,
    entity_type character varying(50) NOT NULL,
    entity_id character varying(80),
    before_data jsonb,
    after_data jsonb,
    reason text,
    ip_address inet,
    user_agent text,
    platform character varying(20),
    device_id character varying(100),
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: aud_audit_logs_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.aud_audit_logs_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: aud_audit_logs_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.aud_audit_logs_id_seq OWNED BY public.aud_audit_logs.id;


--
-- Name: aud_user_compliance_logs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.aud_user_compliance_logs (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    user_id uuid NOT NULL,
    booking_id uuid,
    vehicle_id uuid,
    violation_type character varying(40) NOT NULL,
    severity character varying(15) DEFAULT 'HIGH'::character varying NOT NULL,
    silence_minutes integer DEFAULT 0 NOT NULL,
    last_lat double precision,
    last_lon double precision,
    detected_at timestamp with time zone DEFAULT now() NOT NULL,
    resolved_at timestamp with time zone,
    user_explanation text,
    audit_status character varying(30) DEFAULT 'OPEN'::character varying NOT NULL,
    reviewed_by uuid,
    reviewed_at timestamp with time zone,
    review_notes text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT aud_user_compliance_logs_audit_status_check CHECK (((audit_status)::text = ANY ((ARRAY['OPEN'::character varying, 'AUTO_VERIFIED_BLANK_SPOT'::character varying, 'VALID_VIOLATION'::character varying, 'EXCUSED'::character varying])::text[]))),
    CONSTRAINT aud_user_compliance_logs_severity_check CHECK (((severity)::text = ANY ((ARRAY['LOW'::character varying, 'MEDIUM'::character varying, 'HIGH'::character varying])::text[]))),
    CONSTRAINT aud_user_compliance_logs_violation_type_check CHECK (((violation_type)::text = ANY ((ARRAY['GPS_SIGNAL_LOST_10M'::character varying, 'GPS_DISABLED_BY_USER'::character varying, 'PERMISSION_REVOKED'::character varying, 'KEY_RETURN_OVERDUE'::character varying])::text[])))
);

ALTER TABLE ONLY public.aud_user_compliance_logs FORCE ROW LEVEL SECURITY;


--
-- Name: bkg_booking_approvals; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.bkg_booking_approvals (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    booking_id uuid NOT NULL,
    step_order integer NOT NULL,
    approver_id uuid NOT NULL,
    decision public.approval_decision DEFAULT 'PENDING'::public.approval_decision NOT NULL,
    comment text,
    decided_at timestamp with time zone,
    sla_due_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT bkg_booking_approvals_step_order_check CHECK ((step_order > 0))
);


--
-- Name: bkg_booking_vehicle_history; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.bkg_booking_vehicle_history (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    booking_id uuid NOT NULL,
    old_vehicle_id uuid NOT NULL,
    new_vehicle_id uuid NOT NULL,
    reason text NOT NULL,
    changed_by uuid NOT NULL,
    changed_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: bkg_bookings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.bkg_bookings (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    booking_code character varying(40) NOT NULL,
    requester_id uuid NOT NULL,
    vehicle_id uuid NOT NULL,
    driver_mode public.driver_mode DEFAULT 'SELF'::public.driver_mode NOT NULL,
    internal_driver_id uuid,
    trip_purpose public.trip_purpose DEFAULT 'OPERASIONAL'::public.trip_purpose NOT NULL,
    cost_center_code character varying(50),
    pickup_pool_id uuid,
    return_pool_id uuid,
    destination text NOT NULL,
    passenger_count integer DEFAULT 1 NOT NULL,
    notes text,
    start_time timestamp with time zone NOT NULL,
    end_time timestamp with time zone NOT NULL,
    blocked_range tstzrange NOT NULL,
    is_overtime boolean DEFAULT false NOT NULL,
    overtime_minutes integer DEFAULT 0 NOT NULL,
    overtime_synced_to_hris boolean DEFAULT false NOT NULL,
    parent_booking_id uuid,
    recurrence_rule character varying(100),
    is_emergency boolean DEFAULT false NOT NULL,
    override_reason text,
    override_by uuid,
    external_driver_name character varying(150),
    external_driver_relation character varying(80),
    external_driver_phone character varying(32),
    external_driver_license_no character varying(64),
    external_driver_license_expiry date,
    external_driver_ktp_url text,
    external_driver_sim_url text,
    pii_expires_at timestamp with time zone,
    waiver_accepted_at timestamp with time zone,
    status public.booking_status DEFAULT 'PENDING_APPROVAL'::public.booking_status NOT NULL,
    gate_pass_qr character varying(120),
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT bkg_bookings_blocked_range_check CHECK (((NOT isempty(blocked_range)) AND (NOT lower_inf(blocked_range)) AND (NOT upper_inf(blocked_range)))),
    CONSTRAINT bkg_bookings_check CHECK ((end_time > start_time)),
    CONSTRAINT bkg_bookings_check1 CHECK (((status = 'DRAFT'::public.booking_status) OR (driver_mode <> 'INTERNAL_DRIVER'::public.driver_mode) OR (internal_driver_id IS NOT NULL))),
    CONSTRAINT bkg_bookings_overtime_minutes_check CHECK ((overtime_minutes >= 0)),
    CONSTRAINT bkg_bookings_passenger_count_check CHECK ((passenger_count > 0))
);


--
-- Name: bkg_driver_assignments; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.bkg_driver_assignments (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    assignment_code character varying(40) NOT NULL,
    driver_id uuid NOT NULL,
    requester_id uuid NOT NULL,
    assigned_by uuid NOT NULL,
    assignment_type character varying(30) DEFAULT 'DRIVER_ONLY'::character varying NOT NULL,
    vehicle_note character varying(200) DEFAULT 'Kendaraan Pribadi / Non-Pool'::character varying NOT NULL,
    destination text NOT NULL,
    trip_purpose character varying(20) DEFAULT 'OPERASIONAL'::character varying NOT NULL,
    start_time timestamp with time zone NOT NULL,
    end_time timestamp with time zone NOT NULL,
    blocked_range tstzrange NOT NULL,
    status character varying(20) DEFAULT 'SCHEDULED'::character varying NOT NULL,
    notes text,
    cancel_reason text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT bkg_driver_assignments_purpose_ck CHECK (((trip_purpose)::text = 'OPERASIONAL'::text)),
    CONSTRAINT bkg_driver_assignments_range_ck CHECK (((NOT isempty(blocked_range)) AND (NOT lower_inf(blocked_range)) AND (NOT upper_inf(blocked_range)))),
    CONSTRAINT bkg_driver_assignments_status_ck CHECK (((status)::text = ANY ((ARRAY['SCHEDULED'::character varying, 'IN_PROGRESS'::character varying, 'COMPLETED'::character varying, 'CANCELLED'::character varying])::text[]))),
    CONSTRAINT bkg_driver_assignments_time_ck CHECK ((end_time > start_time)),
    CONSTRAINT bkg_driver_assignments_type_ck CHECK (((assignment_type)::text = ANY ((ARRAY['DRIVER_ONLY'::character varying, 'STANDBY_EVENT'::character varying])::text[])))
);

ALTER TABLE ONLY public.bkg_driver_assignments FORCE ROW LEVEL SECURITY;


--
-- Name: bkg_sop_workflows; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.bkg_sop_workflows (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    booking_id uuid NOT NULL,
    is_out_of_town boolean DEFAULT false NOT NULL,
    approval_track character varying(30) DEFAULT 'FAST_TRACK_GA'::character varying NOT NULL,
    requires_gps_tracking boolean DEFAULT false NOT NULL,
    sop_stage character varying(35) DEFAULT 'REQUESTED'::character varying NOT NULL,
    pre_checkout_by uuid,
    pre_checkout_channel character varying(25),
    pre_checkout_completed_at timestamp with time zone,
    pre_checkout_odometer_km integer,
    pre_checkout_fuel_pct integer,
    pre_checkout_etoll_balance numeric(12,2),
    pre_checkout_checklist_json jsonb DEFAULT '{}'::jsonb NOT NULL,
    pre_checkout_photo_urls jsonb DEFAULT '[]'::jsonb NOT NULL,
    gate_checkout_at timestamp with time zone,
    gate_checkout_by uuid,
    keys_handed_out_at timestamp with time zone,
    gate_returned_at timestamp with time zone,
    gate_returned_by uuid,
    gate_return_qr_scanned character varying(120),
    post_checkin_by uuid,
    post_checkin_completed_at timestamp with time zone,
    post_checkin_odometer_km integer,
    post_checkin_fuel_pct integer,
    post_checkin_etoll_balance numeric(12,2),
    post_checkin_photo_urls jsonb DEFAULT '[]'::jsonb NOT NULL,
    post_checkin_notes text,
    keys_returned_at timestamp with time zone,
    keys_received_by uuid,
    last_telemetry_at timestamp with time zone,
    gps_offline_incidents_count integer DEFAULT 0 NOT NULL,
    gps_alert_last_sent_at timestamp with time zone,
    key_timeout_alert_sent_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT bkg_sop_workflows_approval_track_check CHECK (((approval_track)::text = ANY ((ARRAY['FAST_TRACK_GA'::character varying, 'TWO_STEP_SUPERVISOR_GA'::character varying])::text[]))),
    CONSTRAINT bkg_sop_workflows_pre_checkout_channel_check CHECK (((pre_checkout_channel)::text = ANY ((ARRAY['DRIVER_APP'::character varying, 'WEB_MAGIC_LINK'::character varying, 'WEB_PORTAL'::character varying])::text[]))),
    CONSTRAINT bkg_sop_workflows_sop_stage_check CHECK (((sop_stage)::text = ANY ((ARRAY['REQUESTED'::character varying, 'APPROVED_AWAITING_PRECHECK'::character varying, 'PRECHECK_READY_FOR_GATE'::character varying, 'CHECKED_OUT_ON_TRIP'::character varying, 'RETURNED_AT_GATE'::character varying, 'POSTCHECK_DONE_AWAITING_KEY'::character varying, 'COMPLETED'::character varying, 'CANCELLED'::character varying])::text[])))
);

ALTER TABLE ONLY public.bkg_sop_workflows FORCE ROW LEVEL SECURITY;


--
-- Name: emp_driver; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.emp_driver (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    user_id uuid NOT NULL,
    home_pool_id uuid,
    sim_type character varying(20),
    is_available boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: emp_driver_schedules; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.emp_driver_schedules (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    driver_id uuid NOT NULL,
    schedule_type public.driver_schedule_type NOT NULL,
    time_range tstzrange NOT NULL,
    hris_ref_id character varying(100),
    notes text,
    synced_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT emp_driver_schedules_time_range_check CHECK (((NOT isempty(time_range)) AND (NOT lower_inf(time_range)) AND (NOT upper_inf(time_range))))
);


--
-- Name: emp_user; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.emp_user (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    employee_id character varying(64) NOT NULL,
    full_name character varying(150) NOT NULL,
    email character varying(150) NOT NULL,
    phone character varying(32),
    department character varying(100),
    cost_center_code character varying(50),
    job_title character varying(100),
    role public.user_role DEFAULT 'USER'::public.user_role NOT NULL,
    status public.employee_status DEFAULT 'ACTIVE'::public.employee_status NOT NULL,
    supervisor_id uuid,
    delegate_approver_id uuid,
    sim_number character varying(64),
    sim_expiry_date date,
    hris_synced_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: flt_equipment; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.flt_equipment (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    code character varying(60) NOT NULL,
    name character varying(150) NOT NULL,
    category character varying(60) NOT NULL,
    serial_number character varying(100),
    qr_code character varying(120),
    assigned_vehicle_id uuid,
    assigned_pool_id uuid,
    assigned_employee_id uuid,
    condition_status character varying(20) DEFAULT 'GOOD'::character varying NOT NULL,
    purchase_date date,
    purchase_cost numeric(15,2) DEFAULT 0 NOT NULL,
    notes text,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT flt_equipment_condition_status_check CHECK (((condition_status)::text = ANY ((ARRAY['GOOD'::character varying, 'NEEDS_REPAIR'::character varying, 'DAMAGED'::character varying, 'LOST'::character varying, 'RETIRED'::character varying])::text[])))
);

ALTER TABLE ONLY public.flt_equipment FORCE ROW LEVEL SECURITY;


--
-- Name: flt_fleet_cards; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.flt_fleet_cards (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    vehicle_id uuid,
    card_type public.fleet_card_type NOT NULL,
    card_number character varying(64) NOT NULL,
    provider character varying(50),
    last_balance numeric(12,2) DEFAULT 0 NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: flt_lifecycle_policies; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.flt_lifecycle_policies (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    name character varying(120) NOT NULL,
    vehicle_category character varying(60) NOT NULL,
    ownership_type character varying(20) DEFAULT 'OWNED'::character varying NOT NULL,
    max_age_months integer DEFAULT 60 NOT NULL,
    max_odometer_km integer DEFAULT 150000 NOT NULL,
    max_annual_maint_ratio numeric(5,2) DEFAULT 25.00 NOT NULL,
    target_disposal_value_pct numeric(5,2) DEFAULT 30.00 NOT NULL,
    warning_threshold_pct numeric(5,2) DEFAULT 85.00 NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT flt_lifecycle_policies_ownership_type_check CHECK (((ownership_type)::text = ANY ((ARRAY['OWNED'::character varying, 'RENTED'::character varying, 'ALL'::character varying])::text[])))
);

ALTER TABLE ONLY public.flt_lifecycle_policies FORCE ROW LEVEL SECURITY;


--
-- Name: flt_maintenance_programs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.flt_maintenance_programs (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    vehicle_id uuid NOT NULL,
    program_type character varying(40) NOT NULL,
    title character varying(160) NOT NULL,
    cadence_type character varying(20) NOT NULL,
    interval_months integer,
    interval_km integer,
    reminder_days_before integer DEFAULT 14 NOT NULL,
    reminder_km_before integer DEFAULT 1000 NOT NULL,
    responsibility character varying(20) DEFAULT 'INTERNAL_GA'::character varying NOT NULL,
    vendor_id uuid,
    requires_replacement_unit boolean DEFAULT false NOT NULL,
    checklist_items_json jsonb DEFAULT '[]'::jsonb NOT NULL,
    last_done_date date,
    last_done_km integer,
    next_due_date date,
    next_due_km integer,
    status character varying(25) DEFAULT 'SCHEDULED'::character varying NOT NULL,
    vendor_ticket_ref character varying(100),
    notes text,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT flt_maintenance_programs_cadence_type_check CHECK (((cadence_type)::text = ANY ((ARRAY['MONTHLY'::character varying, 'ANNUAL'::character varying, 'ODOMETER'::character varying, 'HYBRID'::character varying, 'CONTRACT_END'::character varying])::text[]))),
    CONSTRAINT flt_maintenance_programs_program_type_check CHECK (((program_type)::text = ANY ((ARRAY['OIL_CHANGE'::character varying, 'PERIODIC_SERVICE'::character varying, 'TIRE_REPLACEMENT'::character varying, 'MONTHLY_INSPECTION'::character varying, 'ANNUAL_SERVICE'::character varying, 'RENTAL_MAINTENANCE'::character varying, 'CONTRACT_RENEWAL'::character varying])::text[]))),
    CONSTRAINT flt_maintenance_programs_responsibility_check CHECK (((responsibility)::text = ANY ((ARRAY['INTERNAL_GA'::character varying, 'RENTAL_VENDOR'::character varying])::text[]))),
    CONSTRAINT flt_maintenance_programs_status_check CHECK (((status)::text = ANY ((ARRAY['SCHEDULED'::character varying, 'DUE_SOON'::character varying, 'OVERDUE'::character varying, 'VENDOR_COORDINATING'::character varying, 'IN_SERVICE'::character varying, 'COMPLETED'::character varying, 'PAUSED'::character varying])::text[])))
);

ALTER TABLE ONLY public.flt_maintenance_programs FORCE ROW LEVEL SECURITY;


--
-- Name: flt_rental_vendors; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.flt_rental_vendors (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    name character varying(150) NOT NULL,
    pic_name character varying(120),
    pic_phone character varying(32),
    emergency_phone character varying(32),
    sla_notes text,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: flt_tire_logs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.flt_tire_logs (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    tire_id uuid NOT NULL,
    vehicle_id uuid,
    action_type character varying(20) NOT NULL,
    from_position character varying(20),
    to_position character varying(20),
    odometer_km integer,
    tread_depth_mm numeric(4,1),
    psi_pressure numeric(5,1),
    cost numeric(15,2) DEFAULT 0 NOT NULL,
    performed_at timestamp with time zone DEFAULT now() NOT NULL,
    performed_by uuid,
    notes text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT flt_tire_logs_action_type_check CHECK (((action_type)::text = ANY ((ARRAY['INSTALL'::character varying, 'ROTATE'::character varying, 'INSPECT'::character varying, 'PATCH'::character varying, 'ALIGNMENT'::character varying, 'RETIRE'::character varying])::text[])))
);

ALTER TABLE ONLY public.flt_tire_logs FORCE ROW LEVEL SECURITY;


--
-- Name: flt_tires; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.flt_tires (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    vehicle_id uuid,
    position_code character varying(20) NOT NULL,
    brand character varying(80) NOT NULL,
    model character varying(80),
    size_spec character varying(40) NOT NULL,
    serial_no character varying(100),
    dot_code character varying(20),
    installed_at date,
    installed_km integer DEFAULT 0 NOT NULL,
    initial_tread_mm numeric(4,1) DEFAULT 8.0 NOT NULL,
    current_tread_mm numeric(4,1) DEFAULT 8.0 NOT NULL,
    min_tread_mm numeric(4,1) DEFAULT 2.0 NOT NULL,
    purchase_cost numeric(15,2) DEFAULT 0 NOT NULL,
    status character varying(20) DEFAULT 'MOUNTED'::character varying NOT NULL,
    notes text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT flt_tires_position_code_check CHECK (((position_code)::text = ANY ((ARRAY['FL'::character varying, 'FR'::character varying, 'RL'::character varying, 'RR'::character varying, 'RL_IN'::character varying, 'RL_OUT'::character varying, 'RR_IN'::character varying, 'RR_OUT'::character varying, 'SPARE'::character varying, 'STOCK'::character varying])::text[]))),
    CONSTRAINT flt_tires_status_check CHECK (((status)::text = ANY ((ARRAY['MOUNTED'::character varying, 'IN_STOCK'::character varying, 'IN_REPAIR'::character varying, 'RETIRED'::character varying])::text[])))
);

ALTER TABLE ONLY public.flt_tires FORCE ROW LEVEL SECURITY;


--
-- Name: flt_vehicle_documents; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.flt_vehicle_documents (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    vehicle_id uuid NOT NULL,
    doc_type public.vehicle_doc_type NOT NULL,
    doc_number character varying(100),
    expiry_date date NOT NULL,
    cost_amount numeric(14,2) DEFAULT 0,
    file_url text,
    reminder_h30_sent boolean DEFAULT false NOT NULL,
    reminder_h7_sent boolean DEFAULT false NOT NULL,
    reminder_h1_sent boolean DEFAULT false NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: flt_vehicle_medical_records; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.flt_vehicle_medical_records (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    vehicle_id uuid NOT NULL,
    program_id uuid,
    work_order_id uuid,
    vendor_id uuid,
    record_type character varying(40) NOT NULL,
    performed_date date NOT NULL,
    odometer_km integer,
    provider_name character varying(150),
    responsibility character varying(20) DEFAULT 'INTERNAL_GA'::character varying NOT NULL,
    covered_by_rental boolean DEFAULT false NOT NULL,
    cost_amount numeric(15,2) DEFAULT 0 NOT NULL,
    summary character varying(220) NOT NULL,
    findings text,
    checklist_result_json jsonb DEFAULT '[]'::jsonb NOT NULL,
    next_recommended_date date,
    next_recommended_km integer,
    replacement_plate character varying(30),
    performed_by uuid,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT flt_vehicle_medical_records_record_type_check CHECK (((record_type)::text = ANY ((ARRAY['OIL_CHANGE'::character varying, 'PERIODIC_SERVICE'::character varying, 'TIRE_REPLACEMENT'::character varying, 'MONTHLY_CHECKLIST'::character varying, 'ANNUAL_CHECKLIST'::character varying, 'REPAIR'::character varying, 'RENTAL_VENDOR_SERVICE'::character varying, 'CONTRACT_RENEWAL'::character varying, 'INSPECTION'::character varying])::text[]))),
    CONSTRAINT flt_vehicle_medical_records_responsibility_check CHECK (((responsibility)::text = ANY ((ARRAY['INTERNAL_GA'::character varying, 'RENTAL_VENDOR'::character varying])::text[])))
);

ALTER TABLE ONLY public.flt_vehicle_medical_records FORCE ROW LEVEL SECURITY;


--
-- Name: flt_vehicle_tracker_config; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.flt_vehicle_tracker_config (
    vehicle_id uuid NOT NULL,
    tenant_id uuid NOT NULL,
    has_hardware_gps boolean DEFAULT false NOT NULL,
    tracker_imei character varying(64),
    key_cabinet_slot character varying(60),
    key_custody_location character varying(30) DEFAULT 'SECURITY_POST'::character varying NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT flt_vehicle_tracker_config_key_custody_location_check CHECK (((key_custody_location)::text = ANY ((ARRAY['SECURITY_POST'::character varying, 'GA_DESK'::character varying, 'SMART_CABINET'::character varying])::text[])))
);

ALTER TABLE ONLY public.flt_vehicle_tracker_config FORCE ROW LEVEL SECURITY;


--
-- Name: flt_vehicles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.flt_vehicles (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    current_pool_id uuid,
    plate_number character varying(20) NOT NULL,
    qr_code character varying(100) NOT NULL,
    chassis_no character varying(64),
    engine_no character varying(64),
    brand character varying(60) NOT NULL,
    model character varying(80) NOT NULL,
    year integer,
    color character varying(40),
    category public.vehicle_category DEFAULT 'MPV'::public.vehicle_category NOT NULL,
    transmission character varying(20) DEFAULT 'AT'::character varying,
    fuel_type character varying(30) DEFAULT 'BENSIN'::character varying,
    seat_capacity integer DEFAULT 5 NOT NULL,
    current_odometer_km integer DEFAULT 0 NOT NULL,
    service_interval_km integer DEFAULT 10000 NOT NULL,
    next_service_km integer,
    next_service_date date,
    key_location_note character varying(150),
    status public.vehicle_status DEFAULT 'AVAILABLE'::public.vehicle_status NOT NULL,
    purchase_date date,
    purchase_cost numeric(14,2) DEFAULT 0,
    monthly_depreciation numeric(14,2) DEFAULT 0,
    ownership_type public.vehicle_ownership DEFAULT 'OWNED'::public.vehicle_ownership NOT NULL,
    vendor_id uuid,
    contract_no character varying(100),
    contract_start_date date,
    contract_end_date date,
    monthly_rental_cost numeric(14,2) DEFAULT 0,
    km_quota_limit integer,
    allow_personal_trip boolean DEFAULT true NOT NULL,
    allow_external_driver boolean DEFAULT true NOT NULL,
    includes_vendor_driver boolean DEFAULT false NOT NULL,
    is_replacement_unit boolean DEFAULT false NOT NULL,
    replaces_vehicle_id uuid,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT flt_vehicles_check CHECK (((contract_end_date IS NULL) OR (contract_start_date IS NULL) OR (contract_end_date >= contract_start_date))),
    CONSTRAINT flt_vehicles_current_odometer_km_check CHECK ((current_odometer_km >= 0)),
    CONSTRAINT flt_vehicles_km_quota_limit_check CHECK (((km_quota_limit IS NULL) OR (km_quota_limit > 0))),
    CONSTRAINT flt_vehicles_seat_capacity_check CHECK ((seat_capacity > 0)),
    CONSTRAINT flt_vehicles_service_interval_km_check CHECK ((service_interval_km > 0)),
    CONSTRAINT flt_vehicles_year_check CHECK (((year IS NULL) OR ((year >= 1980) AND (year <= 2100))))
);


--
-- Name: flt_warranties; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.flt_warranties (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    vehicle_id uuid NOT NULL,
    coverage_type character varying(20) NOT NULL,
    component_category character varying(80) NOT NULL,
    policy_number character varying(100),
    provider_name character varying(150) NOT NULL,
    provider_contact character varying(100),
    valid_from_date date NOT NULL,
    valid_until_date date NOT NULL,
    valid_until_km integer,
    terms_notes text,
    document_url text,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT chk_warranty_dates CHECK ((valid_until_date >= valid_from_date)),
    CONSTRAINT flt_warranties_coverage_type_check CHECK (((coverage_type)::text = ANY ((ARRAY['VEHICLE'::character varying, 'POWERTRAIN'::character varying, 'PART'::character varying, 'BATTERY'::character varying, 'TIRE'::character varying])::text[])))
);

ALTER TABLE ONLY public.flt_warranties FORCE ROW LEVEL SECURITY;


--
-- Name: geo_geofence_alerts; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.geo_geofence_alerts (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    vehicle_id uuid NOT NULL,
    booking_id uuid,
    geofence_id uuid,
    alert_type public.geofence_alert_type NOT NULL,
    message text,
    "position" public.geography(Point,4326),
    acknowledged_by uuid,
    acknowledged_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: geo_geofences; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.geo_geofences (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    name character varying(120) NOT NULL,
    fence_type public.geofence_type NOT NULL,
    area public.geography(Polygon,4326) NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: geo_telemetry_locations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.geo_telemetry_locations (
    id bigint NOT NULL,
    tenant_id uuid NOT NULL,
    vehicle_id uuid NOT NULL,
    booking_id uuid,
    source public.telemetry_source NOT NULL,
    "position" public.geography(Point,4326) NOT NULL,
    speed_kmh numeric(6,2),
    heading numeric(5,2),
    accuracy_m numeric(6,2),
    ignition_on boolean,
    odometer_km integer,
    recorded_at timestamp with time zone NOT NULL,
    received_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: geo_telemetry_locations_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.geo_telemetry_locations_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: geo_telemetry_locations_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.geo_telemetry_locations_id_seq OWNED BY public.geo_telemetry_locations.id;


--
-- Name: ops_driver_acknowledgements; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ops_driver_acknowledgements (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    task_kind character varying(25) NOT NULL,
    task_id uuid NOT NULL,
    driver_user_id uuid NOT NULL,
    ack_status character varying(20) DEFAULT 'PENDING'::character varying NOT NULL,
    is_emergency boolean DEFAULT false NOT NULL,
    confirmed_at timestamp with time zone,
    appeal_category character varying(30),
    appeal_reason text,
    appealed_at timestamp with time zone,
    reviewed_by uuid,
    reviewed_at timestamp with time zone,
    review_notes text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ops_driver_acknowledgements_ack_status_check CHECK (((ack_status)::text = ANY ((ARRAY['PENDING'::character varying, 'CONFIRMED'::character varying, 'APPEALED'::character varying, 'APPEAL_APPROVED'::character varying, 'APPEAL_REJECTED'::character varying])::text[]))),
    CONSTRAINT ops_driver_acknowledgements_appeal_category_check CHECK (((appeal_category IS NULL) OR ((appeal_category)::text = ANY ((ARRAY['LEAVE_PLAN'::character varying, 'OTHER_TASK'::character varying, 'HEALTH'::character varying, 'PERSONAL_URGENT'::character varying, 'OTHER'::character varying])::text[])))),
    CONSTRAINT ops_driver_acknowledgements_task_kind_check CHECK (((task_kind)::text = ANY ((ARRAY['POOL_BOOKING'::character varying, 'DRIVER_ASSIGNMENT'::character varying])::text[])))
);

ALTER TABLE ONLY public.ops_driver_acknowledgements FORCE ROW LEVEL SECURITY;


--
-- Name: ops_driver_expense_reports; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ops_driver_expense_reports (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    task_kind character varying(25) NOT NULL,
    booking_id uuid,
    driver_assignment_id uuid,
    trip_expense_id uuid,
    driver_user_id uuid NOT NULL,
    expense_category character varying(30) NOT NULL,
    amount numeric(14,2) NOT NULL,
    liters numeric(10,2),
    merchant_name character varying(120),
    description text,
    receipt_image_url text NOT NULL,
    billed_to character varying(20) DEFAULT 'COMPANY'::character varying NOT NULL,
    status character varying(20) DEFAULT 'SUBMITTED'::character varying NOT NULL,
    expense_date timestamp with time zone DEFAULT now() NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ops_driver_expense_reports_amount_check CHECK ((amount >= (0)::numeric)),
    CONSTRAINT ops_driver_expense_reports_billed_to_check CHECK (((billed_to)::text = ANY ((ARRAY['COMPANY'::character varying, 'PERSONAL'::character varying])::text[]))),
    CONSTRAINT ops_driver_expense_reports_expense_category_check CHECK (((expense_category)::text = ANY ((ARRAY['FUEL'::character varying, 'ETOLL'::character varying, 'PARKING'::character varying, 'TIRE_REPAIR'::character varying, 'WASH'::character varying, 'MEAL'::character varying, 'FINE'::character varying, 'OTHER'::character varying])::text[]))),
    CONSTRAINT ops_driver_expense_reports_status_check CHECK (((status)::text = ANY ((ARRAY['SUBMITTED'::character varying, 'VERIFIED'::character varying, 'REJECTED'::character varying])::text[]))),
    CONSTRAINT ops_driver_expense_reports_task_kind_check CHECK (((task_kind)::text = ANY ((ARRAY['POOL_BOOKING'::character varying, 'DRIVER_ASSIGNMENT'::character varying])::text[]))),
    CONSTRAINT ops_driver_expense_task_ref_ck CHECK (((((task_kind)::text = 'POOL_BOOKING'::text) AND (booking_id IS NOT NULL)) OR (((task_kind)::text = 'DRIVER_ASSIGNMENT'::text) AND (driver_assignment_id IS NOT NULL))))
);

ALTER TABLE ONLY public.ops_driver_expense_reports FORCE ROW LEVEL SECURITY;


--
-- Name: ops_incident_reports; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ops_incident_reports (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    booking_id uuid,
    vehicle_id uuid NOT NULL,
    incident_type public.incident_type NOT NULL,
    chronology text NOT NULL,
    location public.geography(Point,4326),
    photo_urls jsonb DEFAULT '[]'::jsonb NOT NULL,
    insurance_claim_no character varying(80),
    own_risk_amount numeric(14,2) DEFAULT 0,
    billed_to public.cost_bearer_type,
    work_order_id uuid,
    reported_by uuid NOT NULL,
    occurred_at timestamp with time zone NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ops_incident_reports_own_risk_amount_check CHECK ((own_risk_amount >= (0)::numeric))
);


--
-- Name: ops_inspection_templates; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ops_inspection_templates (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    vehicle_category public.vehicle_category NOT NULL,
    item_code character varying(40) NOT NULL,
    item_label character varying(120) NOT NULL,
    is_required boolean DEFAULT true NOT NULL,
    sort_order integer DEFAULT 0 NOT NULL,
    is_active boolean DEFAULT true NOT NULL
);


--
-- Name: ops_issues; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ops_issues (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    issue_number character varying(40) NOT NULL,
    vehicle_id uuid NOT NULL,
    booking_id uuid,
    source character varying(20) NOT NULL,
    category character varying(60) NOT NULL,
    title character varying(180) NOT NULL,
    description text,
    dtc_code character varying(30),
    priority character varying(15) DEFAULT 'MEDIUM'::character varying NOT NULL,
    is_unsafe_to_drive boolean DEFAULT false NOT NULL,
    status character varying(20) DEFAULT 'OPEN'::character varying NOT NULL,
    odometer_km integer,
    photo_urls jsonb DEFAULT '[]'::jsonb NOT NULL,
    work_order_id uuid,
    reported_by uuid,
    assigned_to uuid,
    resolved_at timestamp with time zone,
    resolution_notes text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ops_issues_priority_check CHECK (((priority)::text = ANY ((ARRAY['LOW'::character varying, 'MEDIUM'::character varying, 'HIGH'::character varying, 'CRITICAL'::character varying])::text[]))),
    CONSTRAINT ops_issues_source_check CHECK (((source)::text = ANY ((ARRAY['INSPECTION'::character varying, 'MOBILE'::character varying, 'WEB'::character varying, 'DTC'::character varying, 'RECALL'::character varying, 'DRIVER_REPORT'::character varying])::text[]))),
    CONSTRAINT ops_issues_status_check CHECK (((status)::text = ANY ((ARRAY['OPEN'::character varying, 'TRIAGED'::character varying, 'IN_WORK_ORDER'::character varying, 'RESOLVED'::character varying, 'CLOSED'::character varying, 'WONT_FIX'::character varying])::text[])))
);

ALTER TABLE ONLY public.ops_issues FORCE ROW LEVEL SECURITY;


--
-- Name: ops_parts_inventory; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ops_parts_inventory (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    sku character varying(60) NOT NULL,
    name character varying(150) NOT NULL,
    category character varying(60) NOT NULL,
    unit_of_measure character varying(20) DEFAULT 'PCS'::character varying NOT NULL,
    pool_id uuid,
    stock_qty numeric(12,2) DEFAULT 0 NOT NULL,
    min_stock_qty numeric(12,2) DEFAULT 0 NOT NULL,
    avg_unit_cost numeric(15,2) DEFAULT 0 NOT NULL,
    preferred_vendor_id uuid,
    storage_location character varying(100),
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);

ALTER TABLE ONLY public.ops_parts_inventory FORCE ROW LEVEL SECURITY;


--
-- Name: ops_purchase_orders; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ops_purchase_orders (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    po_number character varying(50) NOT NULL,
    vendor_id uuid NOT NULL,
    pool_id uuid,
    work_order_id uuid,
    status character varying(25) DEFAULT 'DRAFT'::character varying NOT NULL,
    currency character varying(10) DEFAULT 'IDR'::character varying NOT NULL,
    subtotal_amount numeric(15,2) DEFAULT 0 NOT NULL,
    tax_amount numeric(15,2) DEFAULT 0 NOT NULL,
    total_amount numeric(15,2) DEFAULT 0 NOT NULL,
    items_json jsonb DEFAULT '[]'::jsonb NOT NULL,
    notes text,
    requested_by uuid NOT NULL,
    approved_by uuid,
    approved_at timestamp with time zone,
    erp_sync_status character varying(20) DEFAULT 'NOT_SYNCED'::character varying NOT NULL,
    erp_external_ref character varying(100),
    erp_synced_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ops_purchase_orders_erp_sync_status_check CHECK (((erp_sync_status)::text = ANY ((ARRAY['NOT_SYNCED'::character varying, 'PENDING'::character varying, 'SYNCED'::character varying, 'FAILED'::character varying])::text[]))),
    CONSTRAINT ops_purchase_orders_status_check CHECK (((status)::text = ANY ((ARRAY['DRAFT'::character varying, 'PENDING_APPROVAL'::character varying, 'APPROVED'::character varying, 'ORDERED'::character varying, 'PARTIAL_RECEIVED'::character varying, 'RECEIVED'::character varying, 'CANCELLED'::character varying])::text[])))
);

ALTER TABLE ONLY public.ops_purchase_orders FORCE ROW LEVEL SECURITY;


--
-- Name: ops_smart_uploads; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ops_smart_uploads (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    doc_type character varying(30) NOT NULL,
    file_url text NOT NULL,
    file_name character varying(200) NOT NULL,
    mime_type character varying(80),
    status character varying(20) DEFAULT 'UPLOADED'::character varying NOT NULL,
    extracted_json jsonb DEFAULT '{}'::jsonb NOT NULL,
    confidence_score numeric(5,2),
    error_message text,
    linked_entity_type character varying(30),
    linked_entity_id uuid,
    uploaded_by uuid NOT NULL,
    verified_by uuid,
    verified_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ops_smart_uploads_doc_type_check CHECK (((doc_type)::text = ANY ((ARRAY['WORK_ORDER_INVOICE'::character varying, 'FUEL_RECEIPT'::character varying, 'TOLL_RECEIPT'::character varying, 'STNK'::character varying, 'KIR'::character varying, 'INSURANCE'::character varying, 'FINE_TICKET'::character varying])::text[]))),
    CONSTRAINT ops_smart_uploads_status_check CHECK (((status)::text = ANY ((ARRAY['UPLOADED'::character varying, 'PROCESSING'::character varying, 'EXTRACTED'::character varying, 'VERIFIED'::character varying, 'APPLIED'::character varying, 'FAILED'::character varying])::text[])))
);

ALTER TABLE ONLY public.ops_smart_uploads FORCE ROW LEVEL SECURITY;


--
-- Name: ops_traffic_fines; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ops_traffic_fines (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    vehicle_id uuid NOT NULL,
    booking_id uuid,
    violation_at timestamp with time zone NOT NULL,
    ticket_number character varying(80),
    amount numeric(14,2) NOT NULL,
    billed_to public.cost_bearer_type NOT NULL,
    status public.fine_status DEFAULT 'UNPAID'::public.fine_status NOT NULL,
    driver_note text,
    receipt_url text,
    paid_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ops_traffic_fines_amount_check CHECK ((amount >= (0)::numeric))
);


--
-- Name: ops_trip_expenses; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ops_trip_expenses (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    booking_id uuid NOT NULL,
    vehicle_id uuid NOT NULL,
    fleet_card_id uuid,
    expense_type public.expense_type NOT NULL,
    amount numeric(14,2) NOT NULL,
    liters numeric(8,2),
    cost_center_code character varying(50),
    receipt_url text,
    billed_to public.cost_bearer_type NOT NULL,
    submitted_by uuid NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ops_trip_expenses_amount_check CHECK ((amount >= (0)::numeric)),
    CONSTRAINT ops_trip_expenses_liters_check CHECK (((liters IS NULL) OR (liters >= (0)::numeric)))
);


--
-- Name: ops_vehicle_handovers; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ops_vehicle_handovers (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    booking_id uuid NOT NULL,
    handover_type public.handover_type NOT NULL,
    actor_id uuid NOT NULL,
    odometer_km integer NOT NULL,
    fuel_level_pct integer,
    fleet_card_id uuid,
    card_balance numeric(12,2),
    checklist_result jsonb DEFAULT '{}'::jsonb NOT NULL,
    photo_urls jsonb DEFAULT '[]'::jsonb NOT NULL,
    gps_point public.geography(Point,4326),
    distance_from_pool_m integer,
    security_verified_by uuid,
    security_gate_at timestamp with time zone,
    notes text,
    recorded_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ops_vehicle_handovers_distance_from_pool_m_check CHECK (((distance_from_pool_m IS NULL) OR (distance_from_pool_m >= 0))),
    CONSTRAINT ops_vehicle_handovers_fuel_level_pct_check CHECK (((fuel_level_pct IS NULL) OR ((fuel_level_pct >= 0) AND (fuel_level_pct <= 100)))),
    CONSTRAINT ops_vehicle_handovers_odometer_km_check CHECK ((odometer_km >= 0))
);


--
-- Name: ops_work_order_items; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ops_work_order_items (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    work_order_id uuid NOT NULL,
    item_type character varying(20) NOT NULL,
    part_id uuid,
    description character varying(200) NOT NULL,
    qty numeric(12,2) DEFAULT 1 NOT NULL,
    unit_cost numeric(15,2) DEFAULT 0 NOT NULL,
    tax_amount numeric(15,2) DEFAULT 0 NOT NULL,
    subtotal numeric(15,2) DEFAULT 0 NOT NULL,
    warranty_id uuid,
    warranty_claimed boolean DEFAULT false NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ops_work_order_items_item_type_check CHECK (((item_type)::text = ANY ((ARRAY['LABOR'::character varying, 'PART'::character varying, 'SUBLET'::character varying, 'FEE'::character varying, 'DISCOUNT'::character varying])::text[])))
);

ALTER TABLE ONLY public.ops_work_order_items FORCE ROW LEVEL SECURITY;


--
-- Name: ops_work_orders; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.ops_work_orders (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    vehicle_id uuid NOT NULL,
    vendor_id uuid,
    order_type public.work_order_type NOT NULL,
    status public.work_order_status DEFAULT 'OPEN'::public.work_order_status NOT NULL,
    is_unsafe_to_drive boolean DEFAULT false NOT NULL,
    workshop_name character varying(150),
    odometer_at_service integer,
    issue_summary text NOT NULL,
    blocked_range tstzrange,
    parts_cost numeric(14,2) DEFAULT 0,
    labor_cost numeric(14,2) DEFAULT 0,
    warranty_until date,
    estimated_finish_at timestamp with time zone,
    reported_by uuid,
    completed_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT ops_work_orders_blocked_range_check CHECK (((blocked_range IS NULL) OR ((NOT isempty(blocked_range)) AND (NOT lower_inf(blocked_range)) AND (NOT upper_inf(blocked_range))))),
    CONSTRAINT ops_work_orders_labor_cost_check CHECK ((labor_cost >= (0)::numeric)),
    CONSTRAINT ops_work_orders_odometer_at_service_check CHECK (((odometer_at_service IS NULL) OR (odometer_at_service >= 0))),
    CONSTRAINT ops_work_orders_parts_cost_check CHECK ((parts_cost >= (0)::numeric))
);


--
-- Name: sys_approval_delegations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sys_approval_delegations (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    delegator_user_id uuid NOT NULL,
    delegate_user_id uuid NOT NULL,
    valid_from timestamp with time zone NOT NULL,
    valid_until timestamp with time zone NOT NULL,
    reason text NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_by uuid NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    allowed_actions text[] DEFAULT ARRAY['booking:approve'::text, 'booking:reject'::text] NOT NULL,
    scope_filter_json jsonb DEFAULT '{}'::jsonb NOT NULL,
    CONSTRAINT chk_delegation_not_self CHECK ((delegator_user_id <> delegate_user_id)),
    CONSTRAINT chk_delegation_range CHECK ((valid_until > valid_from))
);

ALTER TABLE ONLY public.sys_approval_delegations FORCE ROW LEVEL SECURITY;


--
-- Name: sys_comm_delivery_logs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sys_comm_delivery_logs (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    channel character varying(20) NOT NULL,
    direction character varying(15) DEFAULT 'OUTBOUND'::character varying NOT NULL,
    event_name character varying(60) NOT NULL,
    recipient character varying(160) NOT NULL,
    message_preview text,
    status character varying(25) NOT NULL,
    http_status integer DEFAULT 0 NOT NULL,
    provider_response text,
    error_message text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT sys_comm_delivery_logs_channel_check CHECK (((channel)::text = ANY ((ARRAY['WHATSAPP'::character varying, 'EMAIL'::character varying, 'TELEGRAM'::character varying, 'WA_INBOUND'::character varying])::text[]))),
    CONSTRAINT sys_comm_delivery_logs_direction_check CHECK (((direction)::text = ANY ((ARRAY['OUTBOUND'::character varying, 'INBOUND'::character varying])::text[]))),
    CONSTRAINT sys_comm_delivery_logs_status_check CHECK (((status)::text = ANY ((ARRAY['SENT'::character varying, 'FAILED'::character varying, 'FALLBACK_WAME'::character varying, 'SKIPPED'::character varying, 'RECEIVED'::character varying])::text[])))
);

ALTER TABLE ONLY public.sys_comm_delivery_logs FORCE ROW LEVEL SECURITY;


--
-- Name: sys_communication_settings; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sys_communication_settings (
    tenant_id uuid NOT NULL,
    smtp_host character varying(160) DEFAULT ''::character varying NOT NULL,
    smtp_port integer DEFAULT 587 NOT NULL,
    smtp_user character varying(160) DEFAULT ''::character varying NOT NULL,
    smtp_pass_enc text DEFAULT ''::text NOT NULL,
    sender_name character varying(120) DEFAULT 'Pool Station Official'::character varying NOT NULL,
    is_ssl boolean DEFAULT true NOT NULL,
    wa_send_mode character varying(20) DEFAULT 'wa_me'::character varying NOT NULL,
    wa_fallback_to_wame boolean DEFAULT true NOT NULL,
    wa_api_url character varying(255) DEFAULT 'http://localhost:3001'::character varying NOT NULL,
    wa_auth_mode character varying(20) DEFAULT 'waha'::character varying NOT NULL,
    wa_api_token_enc text DEFAULT ''::text NOT NULL,
    wa_session_name character varying(80) DEFAULT 'default'::character varying NOT NULL,
    wa_default_number character varying(40) DEFAULT ''::character varying NOT NULL,
    wa_bot_enabled boolean DEFAULT true NOT NULL,
    portal_base_url character varying(255) DEFAULT 'http://localhost:3000'::character varying NOT NULL,
    telegram_bot_token_enc text DEFAULT ''::text NOT NULL,
    telegram_chat_id character varying(80) DEFAULT ''::character varying NOT NULL,
    telegram_alerts_enabled boolean DEFAULT true NOT NULL,
    support_whatsapp_enabled boolean DEFAULT true NOT NULL,
    support_whatsapp_ga_number character varying(40) DEFAULT '081200000002'::character varying NOT NULL,
    support_whatsapp_security_number character varying(40) DEFAULT '081200000004'::character varying NOT NULL,
    support_whatsapp_helpdesk_number character varying(40) DEFAULT '081200000001'::character varying NOT NULL,
    updated_by uuid,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT sys_communication_settings_wa_auth_mode_check CHECK (((wa_auth_mode)::text = ANY ((ARRAY['waha'::character varying, 'raw'::character varying, 'bearer'::character varying, 'x-api-key'::character varying, 'body'::character varying])::text[]))),
    CONSTRAINT sys_communication_settings_wa_send_mode_check CHECK (((wa_send_mode)::text = ANY ((ARRAY['gateway'::character varying, 'wa_me'::character varying])::text[])))
);

ALTER TABLE ONLY public.sys_communication_settings FORCE ROW LEVEL SECURITY;


--
-- Name: sys_custom_field_defs; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sys_custom_field_defs (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    entity_type character varying(30) NOT NULL,
    field_key character varying(60) NOT NULL,
    label character varying(120) NOT NULL,
    data_type character varying(20) NOT NULL,
    options_json jsonb DEFAULT '[]'::jsonb NOT NULL,
    validation_json jsonb DEFAULT '{}'::jsonb NOT NULL,
    is_required boolean DEFAULT false NOT NULL,
    show_in_table boolean DEFAULT false NOT NULL,
    show_in_mobile boolean DEFAULT true NOT NULL,
    sort_order integer DEFAULT 0 NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT sys_custom_field_defs_data_type_check CHECK (((data_type)::text = ANY ((ARRAY['TEXT'::character varying, 'NUMBER'::character varying, 'DATE'::character varying, 'SELECT'::character varying, 'MULTI_SELECT'::character varying, 'BOOLEAN'::character varying])::text[]))),
    CONSTRAINT sys_custom_field_defs_entity_type_check CHECK (((entity_type)::text = ANY ((ARRAY['VEHICLE'::character varying, 'EMPLOYEE'::character varying, 'BOOKING'::character varying, 'WORK_ORDER'::character varying, 'VENDOR'::character varying, 'INCIDENT'::character varying, 'ISSUE'::character varying, 'EQUIPMENT'::character varying])::text[])))
);

ALTER TABLE ONLY public.sys_custom_field_defs FORCE ROW LEVEL SECURITY;


--
-- Name: sys_custom_field_values; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sys_custom_field_values (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    entity_type character varying(30) NOT NULL,
    entity_id uuid NOT NULL,
    values_json jsonb DEFAULT '{}'::jsonb NOT NULL,
    updated_by uuid,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT sys_custom_field_values_entity_type_check CHECK (((entity_type)::text = ANY ((ARRAY['VEHICLE'::character varying, 'EMPLOYEE'::character varying, 'BOOKING'::character varying, 'WORK_ORDER'::character varying, 'VENDOR'::character varying, 'INCIDENT'::character varying, 'ISSUE'::character varying, 'EQUIPMENT'::character varying])::text[])))
);

ALTER TABLE ONLY public.sys_custom_field_values FORCE ROW LEVEL SECURITY;


--
-- Name: sys_driver_notifications; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sys_driver_notifications (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    driver_user_id uuid NOT NULL,
    notif_type character varying(35) NOT NULL,
    task_kind character varying(25),
    task_id uuid,
    title character varying(180) NOT NULL,
    body text NOT NULL,
    requires_ack boolean DEFAULT false NOT NULL,
    is_read boolean DEFAULT false NOT NULL,
    read_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT sys_driver_notifications_notif_type_check CHECK (((notif_type)::text = ANY ((ARRAY['NEW_POOL_TASK'::character varying, 'NEW_DRIVER_ASSIGNMENT'::character varying, 'EMERGENCY_ASSIGNMENT'::character varying, 'TASK_CANCELLED'::character varying, 'APPEAL_REVIEWED'::character varying, 'SYSTEM_INFO'::character varying])::text[]))),
    CONSTRAINT sys_driver_notifications_task_kind_check CHECK (((task_kind IS NULL) OR ((task_kind)::text = ANY ((ARRAY['POOL_BOOKING'::character varying, 'DRIVER_ASSIGNMENT'::character varying])::text[]))))
);

ALTER TABLE ONLY public.sys_driver_notifications FORCE ROW LEVEL SECURITY;


--
-- Name: sys_erp_outbox; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sys_erp_outbox (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    idempotency_key character varying(120) NOT NULL,
    event_type character varying(40) NOT NULL,
    source_entity_type character varying(40) NOT NULL,
    source_entity_id uuid NOT NULL,
    erp_ass_oid uuid,
    erp_ass_id bigint,
    payload_json jsonb NOT NULL,
    status character varying(20) DEFAULT 'PENDING'::character varying NOT NULL,
    attempt_count integer DEFAULT 0 NOT NULL,
    next_retry_at timestamp with time zone DEFAULT now() NOT NULL,
    erp_response_json jsonb,
    erp_external_ref character varying(120),
    last_error text,
    created_by uuid,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT sys_erp_outbox_event_type_check CHECK (((event_type)::text = ANY ((ARRAY['PR_CREATE'::character varying, 'ASSET_TRANSFER'::character varying, 'ASSET_RETURN'::character varying, 'ASSET_RETIRE'::character varying])::text[]))),
    CONSTRAINT sys_erp_outbox_status_check CHECK (((status)::text = ANY ((ARRAY['PENDING'::character varying, 'PROCESSING'::character varying, 'SUCCEEDED'::character varying, 'FAILED'::character varying, 'DEAD_LETTER'::character varying])::text[])))
);

ALTER TABLE ONLY public.sys_erp_outbox FORCE ROW LEVEL SECURITY;


--
-- Name: sys_integration_connectors; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sys_integration_connectors (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    code character varying(60) NOT NULL,
    name character varying(120) NOT NULL,
    connector_type character varying(30) NOT NULL,
    base_url text NOT NULL,
    auth_type character varying(30) NOT NULL,
    auth_config_encrypted text NOT NULL,
    endpoints_json jsonb DEFAULT '{}'::jsonb NOT NULL,
    field_mapping_json jsonb DEFAULT '{}'::jsonb NOT NULL,
    sync_enabled boolean DEFAULT false NOT NULL,
    sync_cron character varying(60) DEFAULT '0 */6 * * *'::character varying,
    last_sync_at timestamp with time zone,
    last_sync_status character varying(20),
    last_sync_summary jsonb DEFAULT '{}'::jsonb NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT sys_integration_connectors_auth_type_check CHECK (((auth_type)::text = ANY ((ARRAY['NONE'::character varying, 'API_KEY'::character varying, 'BEARER'::character varying, 'BASIC'::character varying, 'OAUTH2_CLIENT'::character varying])::text[]))),
    CONSTRAINT sys_integration_connectors_connector_type_check CHECK (((connector_type)::text = ANY ((ARRAY['HRIS'::character varying, 'ERP'::character varying, 'WHATSAPP'::character varying, 'GPS_TRACKER'::character varying, 'SSO_OIDC'::character varying])::text[]))),
    CONSTRAINT sys_integration_connectors_last_sync_status_check CHECK (((last_sync_status)::text = ANY ((ARRAY['SUCCESS'::character varying, 'PARTIAL'::character varying, 'FAILED'::character varying])::text[])))
);

ALTER TABLE ONLY public.sys_integration_connectors FORCE ROW LEVEL SECURITY;


--
-- Name: sys_magic_links; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sys_magic_links (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    token_hash character varying(128) NOT NULL,
    purpose character varying(30) NOT NULL,
    user_id uuid,
    booking_id uuid,
    expires_at timestamp with time zone NOT NULL,
    used_at timestamp with time zone,
    revoked_at timestamp with time zone,
    created_by uuid,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT sys_magic_links_purpose_check CHECK (((purpose)::text = ANY ((ARRAY['PUBLIC_BOOKING'::character varying, 'PRE_CHECKOUT'::character varying, 'POST_CHECKIN'::character varying, 'STATUS_TRACKING'::character varying])::text[])))
);

ALTER TABLE ONLY public.sys_magic_links FORCE ROW LEVEL SECURITY;


--
-- Name: sys_permissions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sys_permissions (
    code character varying(80) NOT NULL,
    module character varying(40) NOT NULL,
    label character varying(120) NOT NULL,
    description text,
    is_sensitive boolean DEFAULT false NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: sys_pools; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sys_pools (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    code character varying(32) NOT NULL,
    name character varying(120) NOT NULL,
    address text,
    location public.geography(Point,4326) NOT NULL,
    radius_meters integer DEFAULT 150 NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT sys_pools_radius_meters_check CHECK ((radius_meters > 0))
);


--
-- Name: sys_reference_items; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sys_reference_items (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    category character varying(50) NOT NULL,
    code character varying(60) NOT NULL,
    label character varying(120) NOT NULL,
    description text,
    sort_order integer DEFAULT 0 NOT NULL,
    is_system boolean DEFAULT false NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    metadata jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);

ALTER TABLE ONLY public.sys_reference_items FORCE ROW LEVEL SECURITY;


--
-- Name: sys_role_permissions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sys_role_permissions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    role_id uuid NOT NULL,
    permission_code character varying(80) NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL
);

ALTER TABLE ONLY public.sys_role_permissions FORCE ROW LEVEL SECURITY;


--
-- Name: sys_roles; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sys_roles (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    code character varying(40) NOT NULL,
    name character varying(100) NOT NULL,
    description text,
    is_system boolean DEFAULT false NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);

ALTER TABLE ONLY public.sys_roles FORCE ROW LEVEL SECURITY;


--
-- Name: sys_sop_policies; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sys_sop_policies (
    tenant_id uuid NOT NULL,
    fast_track_max_hours integer DEFAULT 12 NOT NULL,
    fast_track_in_town_only boolean DEFAULT true NOT NULL,
    require_pre_checkout_inspection boolean DEFAULT true NOT NULL,
    gps_tracking_required_internal_driver boolean DEFAULT true NOT NULL,
    gps_tracking_required_self_drive boolean DEFAULT false NOT NULL,
    gps_silence_alert_minutes integer DEFAULT 10 NOT NULL,
    gps_violation_escalation_threshold integer DEFAULT 2 NOT NULL,
    key_custody_location character varying(30) DEFAULT 'SECURITY_POST'::character varying NOT NULL,
    key_return_timeout_minutes integer DEFAULT 30 NOT NULL,
    public_booking_enabled boolean DEFAULT true NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    pre_checkout_grace_minutes integer DEFAULT 60 NOT NULL,
    CONSTRAINT sys_sop_policies_fast_track_max_hours_check CHECK ((fast_track_max_hours > 0)),
    CONSTRAINT sys_sop_policies_gps_silence_alert_minutes_check CHECK ((gps_silence_alert_minutes > 0)),
    CONSTRAINT sys_sop_policies_gps_violation_escalation_threshold_check CHECK ((gps_violation_escalation_threshold > 0)),
    CONSTRAINT sys_sop_policies_key_custody_location_check CHECK (((key_custody_location)::text = ANY ((ARRAY['SECURITY_POST'::character varying, 'GA_DESK'::character varying, 'SMART_CABINET'::character varying])::text[]))),
    CONSTRAINT sys_sop_policies_key_return_timeout_minutes_check CHECK ((key_return_timeout_minutes > 0)),
    CONSTRAINT sys_sop_policies_pre_checkout_grace_minutes_check CHECK (((pre_checkout_grace_minutes >= 0) AND (pre_checkout_grace_minutes <= 720)))
);

ALTER TABLE ONLY public.sys_sop_policies FORCE ROW LEVEL SECURITY;


--
-- Name: sys_tenant_policies; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sys_tenant_policies (
    tenant_id uuid NOT NULL,
    default_buffer_minutes integer DEFAULT 30 NOT NULL,
    noshow_autorelease_enabled boolean DEFAULT true NOT NULL,
    noshow_release_minutes integer DEFAULT 45 NOT NULL,
    approval_sla_hours integer DEFAULT 4 NOT NULL,
    max_driver_hours_per_day integer DEFAULT 10 NOT NULL,
    min_driver_rest_minutes integer DEFAULT 30 NOT NULL,
    pool_checkin_radius_meters integer DEFAULT 200 NOT NULL,
    pii_purge_enabled boolean DEFAULT true NOT NULL,
    pii_retention_days integer DEFAULT 60 NOT NULL,
    telemetry_retention_days integer DEFAULT 180 NOT NULL,
    allow_personal_trip_global boolean DEFAULT true NOT NULL,
    allow_external_driver_global boolean DEFAULT true NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT sys_tenant_policies_approval_sla_hours_check CHECK ((approval_sla_hours > 0)),
    CONSTRAINT sys_tenant_policies_default_buffer_minutes_check CHECK ((default_buffer_minutes >= 0)),
    CONSTRAINT sys_tenant_policies_max_driver_hours_per_day_check CHECK ((max_driver_hours_per_day > 0)),
    CONSTRAINT sys_tenant_policies_min_driver_rest_minutes_check CHECK ((min_driver_rest_minutes >= 0)),
    CONSTRAINT sys_tenant_policies_noshow_release_minutes_check CHECK ((noshow_release_minutes > 0)),
    CONSTRAINT sys_tenant_policies_pii_retention_days_check CHECK ((pii_retention_days >= 0)),
    CONSTRAINT sys_tenant_policies_pool_checkin_radius_meters_check CHECK ((pool_checkin_radius_meters > 0)),
    CONSTRAINT sys_tenant_policies_telemetry_retention_days_check CHECK ((telemetry_retention_days >= 0))
);


--
-- Name: sys_tenants; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sys_tenants (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    code character varying(32) NOT NULL,
    name character varying(150) NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);


--
-- Name: sys_user_accounts; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sys_user_accounts (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    user_id uuid NOT NULL,
    auth_provider character varying(20) DEFAULT 'LOCAL'::character varying NOT NULL,
    external_subject character varying(160),
    password_hash text,
    access_status character varying(20) DEFAULT 'ACTIVE'::character varying NOT NULL,
    perm_version integer DEFAULT 1 NOT NULL,
    mfa_enabled boolean DEFAULT false NOT NULL,
    failed_login_count integer DEFAULT 0 NOT NULL,
    locked_until timestamp with time zone,
    last_login_at timestamp with time zone,
    invited_at timestamp with time zone,
    activated_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT sys_user_accounts_access_status_check CHECK (((access_status)::text = ANY ((ARRAY['INVITED'::character varying, 'ACTIVE'::character varying, 'LOCKED'::character varying, 'SUSPENDED'::character varying])::text[]))),
    CONSTRAINT sys_user_accounts_auth_provider_check CHECK (((auth_provider)::text = ANY ((ARRAY['LOCAL'::character varying, 'SSO_OIDC'::character varying])::text[])))
);

ALTER TABLE ONLY public.sys_user_accounts FORCE ROW LEVEL SECURITY;


--
-- Name: sys_user_scopes; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sys_user_scopes (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    user_id uuid NOT NULL,
    role_code character varying(40) NOT NULL,
    scope_type character varying(20) NOT NULL,
    pool_id uuid,
    department_code character varying(60),
    ownership_type character varying(20),
    permissions_json jsonb DEFAULT '[]'::jsonb NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    role_id uuid,
    scope_filter_json jsonb DEFAULT '{}'::jsonb NOT NULL,
    denied_permissions_json jsonb DEFAULT '[]'::jsonb NOT NULL,
    valid_from timestamp with time zone,
    valid_until timestamp with time zone,
    CONSTRAINT chk_sys_user_scopes_role_code_fmt CHECK (((role_code)::text ~ '^[A-Z0-9_]{2,40}$'::text)),
    CONSTRAINT chk_sys_user_scopes_target_consistency CHECK (((((scope_type)::text = 'ALL_TENANT'::text) AND (pool_id IS NULL) AND (department_code IS NULL) AND (ownership_type IS NULL)) OR (((scope_type)::text = 'POOL'::text) AND (pool_id IS NOT NULL)) OR (((scope_type)::text = 'DEPARTMENT'::text) AND (department_code IS NOT NULL) AND (length(TRIM(BOTH FROM department_code)) > 0)) OR (((scope_type)::text = 'OWNERSHIP'::text) AND (ownership_type IS NOT NULL)))),
    CONSTRAINT chk_sys_user_scopes_valid_window CHECK (((valid_until IS NULL) OR (valid_from IS NULL) OR (valid_until > valid_from))),
    CONSTRAINT sys_user_scopes_ownership_type_check CHECK (((ownership_type)::text = ANY ((ARRAY['OWNED'::character varying, 'RENTED'::character varying])::text[]))),
    CONSTRAINT sys_user_scopes_scope_type_check CHECK (((scope_type)::text = ANY ((ARRAY['ALL_TENANT'::character varying, 'POOL'::character varying, 'DEPARTMENT'::character varying, 'OWNERSHIP'::character varying])::text[])))
);

ALTER TABLE ONLY public.sys_user_scopes FORCE ROW LEVEL SECURITY;


--
-- Name: sys_user_sessions; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sys_user_sessions (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    user_id uuid,
    session_type character varying(20) NOT NULL,
    device_name character varying(120) NOT NULL,
    pool_id uuid,
    token_hash character varying(128) NOT NULL,
    ip_address inet,
    user_agent text,
    last_used_at timestamp with time zone,
    expires_at timestamp with time zone NOT NULL,
    revoked_at timestamp with time zone,
    revoked_reason text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    token_family_id uuid DEFAULT gen_random_uuid() NOT NULL,
    replaced_by_session_id uuid,
    allowed_scopes jsonb DEFAULT '[]'::jsonb NOT NULL,
    CONSTRAINT chk_sys_user_sessions_subject_binding CHECK (((((session_type)::text = 'KIOSK_DEVICE'::text) AND (user_id IS NULL) AND (pool_id IS NOT NULL)) OR (((session_type)::text = ANY ((ARRAY['WEB'::character varying, 'MOBILE'::character varying])::text[])) AND (user_id IS NOT NULL)) OR ((session_type)::text = 'API_TOKEN'::text))),
    CONSTRAINT sys_user_sessions_session_type_check CHECK (((session_type)::text = ANY ((ARRAY['WEB'::character varying, 'MOBILE'::character varying, 'KIOSK_DEVICE'::character varying, 'API_TOKEN'::character varying])::text[])))
);

ALTER TABLE ONLY public.sys_user_sessions FORCE ROW LEVEL SECURITY;


--
-- Name: sys_webhook_deliveries; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sys_webhook_deliveries (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    webhook_id uuid NOT NULL,
    direction character varying(15) NOT NULL,
    event_name character varying(80) NOT NULL,
    idempotency_key character varying(120) NOT NULL,
    request_headers jsonb DEFAULT '{}'::jsonb NOT NULL,
    request_payload jsonb DEFAULT '{}'::jsonb NOT NULL,
    response_status integer,
    response_body text,
    duration_ms integer,
    attempt_count integer DEFAULT 1 NOT NULL,
    status character varying(20) NOT NULL,
    next_retry_at timestamp with time zone,
    error_message text,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    completed_at timestamp with time zone,
    CONSTRAINT sys_webhook_deliveries_direction_check CHECK (((direction)::text = ANY ((ARRAY['INBOUND'::character varying, 'OUTBOUND'::character varying])::text[]))),
    CONSTRAINT sys_webhook_deliveries_status_check CHECK (((status)::text = ANY ((ARRAY['PENDING'::character varying, 'DELIVERED'::character varying, 'RETRYING'::character varying, 'FAILED'::character varying, 'DEAD_LETTER'::character varying])::text[])))
);

ALTER TABLE ONLY public.sys_webhook_deliveries FORCE ROW LEVEL SECURITY;


--
-- Name: sys_webhooks; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sys_webhooks (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    connector_id uuid,
    direction character varying(15) NOT NULL,
    name character varying(120) NOT NULL,
    endpoint_token character varying(80),
    target_url text,
    events text[] DEFAULT '{}'::text[] NOT NULL,
    scope_filter_json jsonb DEFAULT '{}'::jsonb NOT NULL,
    custom_headers_encrypted text,
    signing_secret_encrypted text NOT NULL,
    previous_secret_encrypted text,
    secret_grace_until timestamp with time zone,
    timeout_ms integer DEFAULT 10000 NOT NULL,
    max_retries integer DEFAULT 5 NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT sys_webhooks_direction_check CHECK (((direction)::text = ANY ((ARRAY['INBOUND'::character varying, 'OUTBOUND'::character varying])::text[])))
);

ALTER TABLE ONLY public.sys_webhooks FORCE ROW LEVEL SECURITY;


--
-- Name: sys_workflow_rules; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sys_workflow_rules (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    tenant_id uuid NOT NULL,
    name character varying(140) NOT NULL,
    description text,
    trigger_event character varying(80) NOT NULL,
    conditions_json jsonb DEFAULT '[]'::jsonb NOT NULL,
    actions_json jsonb DEFAULT '[]'::jsonb NOT NULL,
    priority integer DEFAULT 100 NOT NULL,
    is_active boolean DEFAULT true NOT NULL,
    last_triggered_at timestamp with time zone,
    trigger_count integer DEFAULT 0 NOT NULL,
    created_by uuid,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL
);

ALTER TABLE ONLY public.sys_workflow_rules FORCE ROW LEVEL SECURITY;


--
-- Name: aud_audit_logs id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.aud_audit_logs ALTER COLUMN id SET DEFAULT nextval('public.aud_audit_logs_id_seq'::regclass);


--
-- Name: geo_telemetry_locations id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.geo_telemetry_locations ALTER COLUMN id SET DEFAULT nextval('public.geo_telemetry_locations_id_seq'::regclass);


--
-- Data for Name: ast_assets; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ast_assets (id, tenant_id, asset_code, qr_code, name, asset_class, operational_status, condition_status, pool_id, location_note, custodian_user_id, vehicle_id, erp_ass_oid, erp_ass_id, erp_dom_id, erp_en_id, erp_pt_id, erp_ptnr_id, erp_its_id, erp_loc_id, erp_st_purc_id, erp_lic_type_id, erp_emp_dept_id, erp_emp_rg_id, erp_cost_center_id, erp_ref_reqd_oid, erp_ref_pod_oid, erp_ref_rcvd_oid, erp_ref_ap_oid, erp_assbk_oid, erp_fabk_id, erp_famt_id, acquisition_cost, book_value, monthly_depreciation, erp_mch_oid, erp_mch_meta_json, erp_synced_at, last_opname_at, notes, is_active, created_at, updated_at, equipment_id) FROM stdin;
69a85adf-8c3f-4bfb-9aa1-d378710f0908	11111111-1111-1111-1111-111111111111	VEH-D1001SYG	QR-VEH-D1001SYG	Toyota Innova Zenix (2024)  D 1001 SYG	VEHICLE	ACTIVE	GOOD	22222222-2222-2222-2222-222222222201	Lemari Kunci GA - Slot A1	\N	66666666-6666-6666-6666-666666666601	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	0.00	0.00	0.00	\N	{}	\N	\N	Backfill otomatis dari flt_vehicles (OWNED)	t	2026-12-24 02:44:25.396533+07	2026-12-24 02:44:25.396533+07	\N
36d35fe8-cc32-4304-b59f-b58b2fbcdc95	11111111-1111-1111-1111-111111111111	VEH-D1002RNT	QR-VEH-D1002RNT	Toyota Avanza (2025)  D 1002 RNT	VEHICLE	ACTIVE	GOOD	22222222-2222-2222-2222-222222222201	Lemari Kunci GA - Slot A2	\N	66666666-6666-6666-6666-666666666602	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	0.00	0.00	0.00	\N	{}	\N	\N	Backfill otomatis dari flt_vehicles (RENTED)	t	2026-12-24 02:44:25.396533+07	2026-12-24 02:44:25.396533+07	\N
18eed041-a158-48fd-baf7-a86f7b6c5cc1	11111111-1111-1111-1111-111111111111	VEH-D8801BOX	QR-VEH-D8801BOX	Daihatsu Gran Max Box (2023)  D 8801 BOX	VEHICLE	MAINTENANCE	MINOR_DAMAGE	22222222-2222-2222-2222-222222222202	Pos Security Gudang - Slot B1	\N	66666666-6666-6666-6666-666666666603	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	0.00	0.00	0.00	\N	{}	\N	\N	Backfill otomatis dari flt_vehicles (OWNED)	t	2026-12-24 02:44:25.396533+07	2026-12-24 02:44:25.396533+07	\N
d8280766-52ff-43cb-ae0a-80529e36c5a5	11111111-1111-1111-1111-111111111111	MCH-GENSET-001	QR-AST-MCH-GENSET-001	Genset Cummins 150 KVA (Gedung Pusat)	MACHINERY	PENDING_ONBOARDING	GOOD	\N	\N	\N	\N	99999999-9999-9999-9999-999999990001	104501	1	10	\N	\N	\N	201	\N	\N	30	\N	\N	\N	\N	\N	\N	\N	1	\N	325000000.00	260000000.00	5416667.00	\N	{}	2026-12-26 01:16:21.857108+07	\N	Sync contoh dari ass_mstr + assbk_mstr + mch_mstr	t	2026-12-26 01:16:21.857809+07	2026-12-26 01:16:21.857809+07	\N
\.


--
-- Data for Name: ast_opname_scans; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ast_opname_scans (id, tenant_id, session_id, asset_id, scanned_by, scanned_at, found_status, condition_status, actual_pool_id, actual_custodian_user_id, gps_lat, gps_lon, photo_urls, recommended_erp_action, notes, created_at) FROM stdin;
\.


--
-- Data for Name: ast_opname_sessions; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ast_opname_sessions (id, tenant_id, session_code, title, pool_id, erp_loc_id, erp_emp_dept_id, status, started_at, completed_at, created_by, notes, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: aud_audit_logs; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.aud_audit_logs (id, tenant_id, actor_type, actor_id, actor_role, module, action, entity_type, entity_id, before_data, after_data, reason, ip_address, user_agent, platform, device_id, created_at) FROM stdin;
1	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	SYSTEM	SEED_DATA_INITIALIZED	sys_tenants	11111111-1111-1111-1111-111111111111	\N	{"pools": 2, "users": 6, "vehicles": 3}	Inisialisasi data dummy environment development	\N	\N	API	\N	2026-12-22 16:51:49.260777+07
2	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	SYSTEM	SEED_DATA_INITIALIZED	sys_tenants	11111111-1111-1111-1111-111111111111	\N	{"pools": 2, "users": 6, "vehicles": 3}	Inisialisasi data dummy environment development	\N	\N	API	\N	2026-12-22 16:52:15.055142+07
3	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333302	ADMIN_GA	bkg	BOOKING_CREATED	bkg_bookings	975db127-9305-4d66-bd21-70ed5f89f765	\N	{"id": "975db127-9305-4d66-bd21-70ed5f89f765", "notes": "Uji Skenario 2: Input GA atas nama Direktur + langsung siapkan unit & supir", "status": "PENDING_APPROVAL", "end_time": "2026-12-23T16:00:00+07:00", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-23T02:46:06.738439+07:00", "start_time": "2026-12-23T13:30:00+07:00", "updated_at": "2026-12-23T02:46:06.738439+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "Kota A - Kunjungan Dinas Direksi", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20261223-F23D0B", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333302", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-23 13:30:00+07\\",\\"2026-12-23 16:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 2, "cost_center_code": "CC-GA", "overtime_minutes": 0, "internal_driver_id": "44444444-4444-4444-4444-444444444401", "overtime_synced_to_hris": false}	Uji Skenario 2: Input GA atas nama Direktur + langsung siapkan unit & supir	::1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	API	\N	2026-12-23 02:46:06.738439+07
4	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	BOOKING_APPROVED	bkg_bookings	975db127-9305-4d66-bd21-70ed5f89f765	{"id": "975db127-9305-4d66-bd21-70ed5f89f765", "notes": "Uji Skenario 2: Input GA atas nama Direktur + langsung siapkan unit & supir", "status": "PENDING_APPROVAL", "end_time": "2026-12-23T16:00:00+07:00", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-23T02:46:06.738439+07:00", "start_time": "2026-12-23T13:30:00+07:00", "updated_at": "2026-12-23T02:46:06.738439+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "Kota A - Kunjungan Dinas Direksi", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20261223-F23D0B", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333302", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-23 13:30:00+07\\",\\"2026-12-23 16:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 2, "cost_center_code": "CC-GA", "overtime_minutes": 0, "internal_driver_id": "44444444-4444-4444-4444-444444444401", "overtime_synced_to_hris": false}	{"id": "975db127-9305-4d66-bd21-70ed5f89f765", "notes": "Uji Skenario 2: Input GA atas nama Direktur + langsung siapkan unit & supir", "status": "APPROVED", "end_time": "2026-12-23T16:00:00+07:00", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-23T02:46:06.738439+07:00", "start_time": "2026-12-23T13:30:00+07:00", "updated_at": "2026-12-23T02:46:06.90773+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "Kota A - Kunjungan Dinas Direksi", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20261223-F23D0B", "gate_pass_qr": "GP-BKG-20261223-F23D0B-1246F7C9", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333302", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-23 13:30:00+07\\",\\"2026-12-23 16:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 2, "cost_center_code": "CC-GA", "overtime_minutes": 0, "internal_driver_id": "44444444-4444-4444-4444-444444444401", "overtime_synced_to_hris": false}	OK, unit Innova dan supir Asep sudah sesuai	::1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	API	\N	2026-12-23 02:46:06.90773+07
5	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333305	USER	bkg	BOOKING_CREATED	bkg_bookings	b5064bc7-5bfc-4ff8-a54c-487740497867	\N	{"id": "b5064bc7-5bfc-4ff8-a54c-487740497867", "status": "PENDING_APPROVAL", "end_time": "2026-12-27T11:00:00+07:00", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-23T02:46:07.062357+07:00", "start_time": "2026-12-27T09:00:00+07:00", "updated_at": "2026-12-23T02:46:07.062357+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666602", "destination": "Tes ilegal atas nama Direktur", "driver_mode": "SELF", "is_overtime": false, "booking_code": "BKG-20261227-A7C450", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333305", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-27 09:00:00+07\\",\\"2026-12-27 11:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 1, "cost_center_code": "CC-MKT", "overtime_minutes": 0, "overtime_synced_to_hris": false}	\N	::1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	API	\N	2026-12-23 02:46:07.062357+07
6	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333302	ADMIN_GA	bkg	BOOKING_CREATED	bkg_bookings	5aa7c938-f25a-4a84-859c-092cafa4d0c5	\N	{"id": "5aa7c938-f25a-4a84-859c-092cafa4d0c5", "status": "PENDING_APPROVAL", "end_time": "2026-12-23T10:30:00+07:00", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-23T02:46:07.300201+07:00", "start_time": "2026-12-23T09:00:00+07:00", "updated_at": "2026-12-23T02:46:07.300201+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "Tes tabrakan jadwal", "driver_mode": "SELF", "is_overtime": false, "booking_code": "BKG-20261223-DDC753", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333302", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-23 09:00:00+07\\",\\"2026-12-23 11:00:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 2, "cost_center_code": "CC-GA", "overtime_minutes": 0, "overtime_synced_to_hris": false}	\N	::1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	API	\N	2026-12-23 02:46:07.300201+07
12	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	integration	CONNECTOR_CREATED	sys_integration_connectors	e1c8e603-1565-4a87-ac88-5f482ceeac03	\N	{"id": "e1c8e603-1565-4a87-ac88-5f482ceeac03", "code": "HRIS-SYGMA", "name": "HRIS Bridge Sygma", "base_url": "http://127.0.0.1:8081/api/v1/hris", "auth_type": "API_KEY", "is_active": true, "sync_cron": "0 */6 * * *", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T19:04:28.799272+07:00", "updated_at": "2026-12-25T19:04:28.799272+07:00", "sync_enabled": true, "connector_type": "HRIS", "endpoints_json": {}, "auth_config_mask": "[REDACTED]", "last_sync_summary": {}, "field_mapping_json": {}}	HRIS Bridge Sygma	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 19:04:28.799272+07
107	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	USER_SCOPE_DELETED	sys_user_scopes	5ddf366a-dae2-4852-a63a-a796d4c84a54	{"id": "5ddf366a-dae2-4852-a63a-a796d4c84a54", "role_id": "ecc6ad77-1eef-4ddf-993c-5ca303bf7980", "user_id": "33333333-3333-3333-3333-333333333305", "is_active": false, "role_code": "USER", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-24T02:47:00.355165+07:00", "scope_type": "DEPARTMENT", "updated_at": "2026-12-25T23:17:13.00481+07:00", "department_code": "Marketing", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	\N	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 01:00:18.154466+07
7	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	BOOKING_CANCELLED	bkg_bookings	975db127-9305-4d66-bd21-70ed5f89f765	{"id": "975db127-9305-4d66-bd21-70ed5f89f765", "notes": "Uji Skenario 2: Input GA atas nama Direktur + langsung siapkan unit & supir", "status": "APPROVED", "end_time": "2026-12-23T16:00:00+07:00", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-23T02:46:06.738439+07:00", "start_time": "2026-12-23T13:30:00+07:00", "updated_at": "2026-12-23T02:46:06.90773+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "Kota A - Kunjungan Dinas Direksi", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20261223-F23D0B", "gate_pass_qr": "GP-BKG-20261223-F23D0B-1246F7C9", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333302", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-23 13:30:00+07\\",\\"2026-12-23 16:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 2, "cost_center_code": "CC-GA", "overtime_minutes": 0, "internal_driver_id": "44444444-4444-4444-4444-444444444401", "overtime_synced_to_hris": false}	{"id": "975db127-9305-4d66-bd21-70ed5f89f765", "notes": "Uji Skenario 2: Input GA atas nama Direktur + langsung siapkan unit & supir", "status": "CANCELLED", "end_time": "2026-12-23T16:00:00+07:00", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-23T02:46:06.738439+07:00", "start_time": "2026-12-23T13:30:00+07:00", "updated_at": "2026-12-23T02:48:15.160491+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "Kota A - Kunjungan Dinas Direksi", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20261223-F23D0B", "gate_pass_qr": "GP-BKG-20261223-F23D0B-1246F7C9", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333302", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-23 13:30:00+07\\",\\"2026-12-23 16:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 2, "cost_center_code": "CC-GA", "overtime_minutes": 0, "internal_driver_id": "44444444-4444-4444-4444-444444444401", "overtime_synced_to_hris": false}	Cleanup uji PowerShell sebelum update On-Behalf	::1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	API	\N	2026-12-23 02:48:15.160491+07
8	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	BOOKING_CANCELLED	bkg_bookings	b5064bc7-5bfc-4ff8-a54c-487740497867	{"id": "b5064bc7-5bfc-4ff8-a54c-487740497867", "status": "PENDING_APPROVAL", "end_time": "2026-12-27T11:00:00+07:00", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-23T02:46:07.062357+07:00", "start_time": "2026-12-27T09:00:00+07:00", "updated_at": "2026-12-23T02:46:07.062357+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666602", "destination": "Tes ilegal atas nama Direktur", "driver_mode": "SELF", "is_overtime": false, "booking_code": "BKG-20261227-A7C450", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333305", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-27 09:00:00+07\\",\\"2026-12-27 11:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 1, "cost_center_code": "CC-MKT", "overtime_minutes": 0, "overtime_synced_to_hris": false}	{"id": "b5064bc7-5bfc-4ff8-a54c-487740497867", "status": "CANCELLED", "end_time": "2026-12-27T11:00:00+07:00", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-23T02:46:07.062357+07:00", "start_time": "2026-12-27T09:00:00+07:00", "updated_at": "2026-12-23T02:48:15.169795+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666602", "destination": "Tes ilegal atas nama Direktur", "driver_mode": "SELF", "is_overtime": false, "booking_code": "BKG-20261227-A7C450", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333305", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-27 09:00:00+07\\",\\"2026-12-27 11:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 1, "cost_center_code": "CC-MKT", "overtime_minutes": 0, "overtime_synced_to_hris": false}	Cleanup uji PowerShell sebelum update On-Behalf	::1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	API	\N	2026-12-23 02:48:15.169795+07
9	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	BOOKING_CANCELLED	bkg_bookings	5aa7c938-f25a-4a84-859c-092cafa4d0c5	{"id": "5aa7c938-f25a-4a84-859c-092cafa4d0c5", "status": "PENDING_APPROVAL", "end_time": "2026-12-23T10:30:00+07:00", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-23T02:46:07.300201+07:00", "start_time": "2026-12-23T09:00:00+07:00", "updated_at": "2026-12-23T02:46:07.300201+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "Tes tabrakan jadwal", "driver_mode": "SELF", "is_overtime": false, "booking_code": "BKG-20261223-DDC753", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333302", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-23 09:00:00+07\\",\\"2026-12-23 11:00:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 2, "cost_center_code": "CC-GA", "overtime_minutes": 0, "overtime_synced_to_hris": false}	{"id": "5aa7c938-f25a-4a84-859c-092cafa4d0c5", "status": "CANCELLED", "end_time": "2026-12-23T10:30:00+07:00", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-23T02:46:07.300201+07:00", "start_time": "2026-12-23T09:00:00+07:00", "updated_at": "2026-12-23T02:48:15.175256+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "Tes tabrakan jadwal", "driver_mode": "SELF", "is_overtime": false, "booking_code": "BKG-20261223-DDC753", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333302", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-23 09:00:00+07\\",\\"2026-12-23 11:00:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 2, "cost_center_code": "CC-GA", "overtime_minutes": 0, "overtime_synced_to_hris": false}	Cleanup uji PowerShell sebelum update On-Behalf	::1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	API	\N	2026-12-23 02:48:15.175256+07
10	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	integration	CONNECTOR_CREATED	sys_integration_connectors	e835e359-ac7e-40a5-bf59-07e10b1037b4	\N	{"id": "e835e359-ac7e-40a5-bf59-07e10b1037b4", "code": "HRIS-SYGMA", "name": "HRIS Bridge Syaamil Group", "base_url": "https://[http://127.0.0.1:8081/api/v1/hris]", "auth_type": "API_KEY", "is_active": true, "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T18:38:50.20572+07:00", "updated_at": "2026-12-25T18:38:50.20572+07:00", "sync_enabled": true, "connector_type": "HRIS", "endpoints_json": {}, "auth_config_mask": "[REDACTED]", "last_sync_summary": {}, "field_mapping_json": {}}	HRIS Bridge Syaamil Group	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 18:38:50.20572+07
11	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	integration	CONNECTOR_DELETED	sys_integration_connectors	e835e359-ac7e-40a5-bf59-07e10b1037b4	{"id": "e835e359-ac7e-40a5-bf59-07e10b1037b4", "code": "HRIS-SYGMA", "name": "HRIS Bridge Syaamil Group", "base_url": "https://[http://127.0.0.1:8081/api/v1/hris]", "auth_type": "API_KEY", "is_active": true, "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T18:38:50.20572+07:00", "updated_at": "2026-12-25T18:38:50.20572+07:00", "sync_enabled": true, "connector_type": "HRIS", "endpoints_json": {}, "auth_config_mask": "[REDACTED]", "last_sync_summary": {}, "field_mapping_json": {}}	\N	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 19:03:08.466396+07
56	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	ROLE_CREATED	sys_roles	21add43e-6d26-47c2-9452-2271fdde7e39	\N	{"id": "21add43e-6d26-47c2-9452-2271fdde7e39", "code": "QA_TEMP_ROLE", "name": "QA Temporary Role", "is_active": true, "is_system": false, "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T23:12:00.12965+07:00", "updated_at": "2026-12-25T23:12:00.12965+07:00", "user_count": 0, "description": "Smoke test full CRUD Role", "permissions": ["board:view", "dashboard:view"]}	\N	::1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	WEB	\N	2026-12-25 23:12:00.12965+07
13	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	integration	CONNECTOR_UPDATED	sys_integration_connectors	e1c8e603-1565-4a87-ac88-5f482ceeac03	{"id": "e1c8e603-1565-4a87-ac88-5f482ceeac03", "code": "HRIS-SYGMA", "name": "HRIS Bridge Sygma", "base_url": "http://127.0.0.1:8081/api/v1/hris", "auth_type": "API_KEY", "is_active": true, "sync_cron": "0 */6 * * *", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T19:04:28.799272+07:00", "updated_at": "2026-12-25T19:04:28.799272+07:00", "sync_enabled": true, "connector_type": "HRIS", "endpoints_json": {}, "auth_config_mask": "[REDACTED]", "last_sync_summary": {}, "field_mapping_json": {}}	{"id": "e1c8e603-1565-4a87-ac88-5f482ceeac03", "code": "HRIS-SYGMA", "name": "HRIS Bridge Sygma", "base_url": "http://127.0.0.1:8081/api/v1/hris", "auth_type": "API_KEY", "is_active": true, "sync_cron": "0 */6 * * *", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T19:04:28.799272+07:00", "updated_at": "2026-12-25T19:06:06.122271+07:00", "sync_enabled": true, "connector_type": "HRIS", "endpoints_json": {}, "auth_config_mask": "[REDACTED]", "last_sync_summary": {}, "field_mapping_json": {}}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 19:06:06.122271+07
14	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	integration	CONNECTOR_UPDATED	sys_integration_connectors	e1c8e603-1565-4a87-ac88-5f482ceeac03	{"id": "e1c8e603-1565-4a87-ac88-5f482ceeac03", "code": "HRIS-SYGMA", "name": "HRIS Bridge Sygma", "base_url": "http://127.0.0.1:8081/api/v1/hris", "auth_type": "API_KEY", "is_active": true, "sync_cron": "0 */6 * * *", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T19:04:28.799272+07:00", "updated_at": "2026-12-25T19:06:06.122271+07:00", "sync_enabled": true, "connector_type": "HRIS", "endpoints_json": {}, "auth_config_mask": "[REDACTED]", "last_sync_summary": {}, "field_mapping_json": {}}	{"id": "e1c8e603-1565-4a87-ac88-5f482ceeac03", "code": "HRIS-SYGMA", "name": "HRIS Bridge Sygma", "base_url": "http://127.0.0.1:8081/api/v1/hris", "auth_type": "API_KEY", "is_active": true, "sync_cron": "0 */6 * * *", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T19:04:28.799272+07:00", "updated_at": "2026-12-25T19:08:54.896027+07:00", "sync_enabled": true, "connector_type": "HRIS", "endpoints_json": {}, "auth_config_mask": "[REDACTED]", "last_sync_summary": {}, "field_mapping_json": {}}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 19:08:54.896027+07
15	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	integration	CONNECTOR_UPDATED	sys_integration_connectors	e1c8e603-1565-4a87-ac88-5f482ceeac03	{"id": "e1c8e603-1565-4a87-ac88-5f482ceeac03", "code": "HRIS-SYGMA", "name": "HRIS Bridge Sygma", "base_url": "http://127.0.0.1:8081/api/v1/hris", "auth_type": "API_KEY", "is_active": true, "sync_cron": "0 */6 * * *", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T19:04:28.799272+07:00", "updated_at": "2026-12-25T19:08:54.896027+07:00", "sync_enabled": true, "connector_type": "HRIS", "endpoints_json": {}, "auth_config_mask": "[REDACTED]", "last_sync_summary": {}, "field_mapping_json": {}}	{"id": "e1c8e603-1565-4a87-ac88-5f482ceeac03", "code": "HRIS-SYGMA", "name": "HRIS Bridge Sygma", "base_url": "http://127.0.0.1:8081/api/v1/hris", "auth_type": "API_KEY", "is_active": true, "sync_cron": "0 */6 * * *", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T19:04:28.799272+07:00", "updated_at": "2026-12-25T19:10:18.864293+07:00", "sync_enabled": true, "connector_type": "HRIS", "endpoints_json": {}, "auth_config_mask": "[REDACTED]", "last_sync_summary": {}, "field_mapping_json": {"email": "email", "status": "normalized_status", "full_name": "full_name", "department": "emp_departemen", "employee_id": "employee_id"}}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 19:10:18.864293+07
16	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	integration	CONNECTOR_SYNC_EXECUTED	sys_integration_connectors	e1c8e603-1565-4a87-ac88-5f482ceeac03	\N	{"total": 0, "failed": 0, "created": 0, "updated": 0}	SUCCESS	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 19:10:21.739699+07
17	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	integration	CONNECTOR_SYNC_EXECUTED	sys_integration_connectors	e1c8e603-1565-4a87-ac88-5f482ceeac03	\N	{"total": 0, "failed": 0, "created": 0, "updated": 0}	SUCCESS	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 19:10:29.698428+07
18	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	integration	CONNECTOR_UPDATED	sys_integration_connectors	e1c8e603-1565-4a87-ac88-5f482ceeac03	{"id": "e1c8e603-1565-4a87-ac88-5f482ceeac03", "code": "HRIS-SYGMA", "name": "HRIS Bridge Sygma", "base_url": "http://127.0.0.1:8081/api/v1/hris", "auth_type": "API_KEY", "is_active": true, "sync_cron": "0 */6 * * *", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T19:04:28.799272+07:00", "updated_at": "2026-12-25T19:10:29.698428+07:00", "last_sync_at": "2026-12-25T19:10:29.698428+07:00", "sync_enabled": true, "connector_type": "HRIS", "endpoints_json": {}, "auth_config_mask": "[REDACTED]", "last_sync_status": "SUCCESS", "last_sync_summary": {"total": 0, "failed": 0, "created": 0, "updated": 0}, "field_mapping_json": {"email": "email", "status": "normalized_status", "full_name": "full_name", "department": "emp_departemen", "employee_id": "employee_id"}}	{"id": "e1c8e603-1565-4a87-ac88-5f482ceeac03", "code": "HRIS-SYGMA", "name": "HRIS Bridge Sygma", "base_url": "http://127.0.0.1:8081/api/v1/hris", "auth_type": "API_KEY", "is_active": true, "sync_cron": "0 */6 * * *", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T19:04:28.799272+07:00", "updated_at": "2026-12-25T19:10:42.600121+07:00", "last_sync_at": "2026-12-25T19:10:29.698428+07:00", "sync_enabled": true, "connector_type": "HRIS", "endpoints_json": {}, "auth_config_mask": "[REDACTED]", "last_sync_status": "SUCCESS", "last_sync_summary": {"total": 0, "failed": 0, "created": 0, "updated": 0}, "field_mapping_json": {"email": "email", "status": "normalized_status", "full_name": "full_name", "department": "emp_departemen", "employee_id": "employee_id"}}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 19:10:42.600121+07
19	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	integration	CONNECTOR_SYNC_EXECUTED	sys_integration_connectors	e1c8e603-1565-4a87-ac88-5f482ceeac03	\N	{"total": 0, "failed": 0, "created": 0, "updated": 0}	SUCCESS	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 19:11:01.559473+07
20	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	integration	CONNECTOR_SYNC_EXECUTED	sys_integration_connectors	e1c8e603-1565-4a87-ac88-5f482ceeac03	\N	{"total": 0, "failed": 0, "created": 0, "updated": 0}	SUCCESS	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 19:11:04.540219+07
21	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	integration	CONNECTOR_SYNC_EXECUTED	sys_integration_connectors	e1c8e603-1565-4a87-ac88-5f482ceeac03	\N	{"mode": "HRIS_BRIDGE_PULL", "total": 550, "errors": [], "failed": 0, "created": 537, "drivers": {"failed": 0, "created": 6, "fetched": 6, "skipped": 0, "updated": 0}, "updated": 462, "warnings": ["10 pengajuan cuti (LEAVE_REQ) dilewati karena LEAVE_APPROVED_CODES belum diisi di services/hris-bridge/.env"], "employees": {"failed": 0, "created": 468, "fetched": 468, "updated": 0}, "hierarchy": {"failed": 0, "fetched": 468, "skipped": 6, "updated": 462}, "attendance": {"to": "2027-01-08", "from": "2026-12-18", "failed": 0, "created": 63, "fetched": 76, "skipped": 13, "updated": 0, "leave_filter_active": false, "permit_filter_active": false}}	SUCCESS	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 19:22:18.747752+07
22	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	integration	CONNECTOR_SYNC_EXECUTED	sys_integration_connectors	e1c8e603-1565-4a87-ac88-5f482ceeac03	\N	{"mode": "HRIS_BRIDGE_PULL", "total": 550, "errors": [], "failed": 0, "created": 0, "drivers": {"failed": 0, "created": 0, "fetched": 6, "skipped": 0, "updated": 6}, "updated": 537, "warnings": ["10 pengajuan cuti (LEAVE_REQ) dilewati karena LEAVE_APPROVED_CODES belum diisi di services/hris-bridge/.env"], "employees": {"failed": 0, "created": 0, "fetched": 468, "updated": 468}, "hierarchy": {"failed": 0, "fetched": 468, "skipped": 6, "updated": 0}, "attendance": {"to": "2027-01-08", "from": "2026-12-18", "failed": 0, "created": 0, "fetched": 76, "skipped": 13, "updated": 63, "leave_filter_active": false, "permit_filter_active": false}}	SUCCESS	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 19:22:30.371346+07
23	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	integration	CONNECTOR_SYNC_EXECUTED	sys_integration_connectors	e1c8e603-1565-4a87-ac88-5f482ceeac03	\N	{"mode": "HRIS_BRIDGE_PULL", "total": 550, "errors": [], "failed": 0, "created": 0, "drivers": {"failed": 0, "created": 0, "fetched": 6, "skipped": 0, "updated": 6}, "updated": 537, "warnings": ["10 pengajuan cuti (LEAVE_REQ) dilewati karena LEAVE_APPROVED_CODES belum diisi di services/hris-bridge/.env"], "employees": {"failed": 0, "created": 0, "fetched": 468, "updated": 468}, "hierarchy": {"failed": 0, "fetched": 468, "skipped": 6, "updated": 0}, "attendance": {"to": "2027-01-08", "from": "2026-12-18", "failed": 0, "created": 0, "fetched": 76, "skipped": 13, "updated": 63, "leave_filter_active": false, "permit_filter_active": false}}	SUCCESS	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 19:32:21.516207+07
24	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	integration	CONNECTOR_SYNC_EXECUTED	sys_integration_connectors	e1c8e603-1565-4a87-ac88-5f482ceeac03	\N	{"mode": "HRIS_BRIDGE_PULL", "total": 648, "errors": [], "failed": 0, "created": 98, "drivers": {"failed": 0, "created": 0, "fetched": 6, "skipped": 0, "updated": 6}, "updated": 537, "warnings": ["10 pengajuan cuti (LEAVE_REQ) dilewati karena LEAVE_APPROVED_CODES belum diisi di services/hris-bridge/.env"], "employees": {"failed": 0, "created": 0, "fetched": 468, "updated": 468}, "hierarchy": {"failed": 0, "fetched": 468, "skipped": 6, "updated": 0}, "attendance": {"to": "2027-01-08", "from": "2026-12-18", "failed": 0, "created": 98, "fetched": 174, "skipped": 13, "updated": 63, "leave_filter_active": false, "permit_filter_active": false}}	SUCCESS	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 19:51:00.128009+07
25	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	integration	CONNECTOR_SYNC_EXECUTED	sys_integration_connectors	e1c8e603-1565-4a87-ac88-5f482ceeac03	\N	{"mode": "HRIS_BRIDGE_PULL", "total": 648, "errors": [], "failed": 0, "created": 0, "drivers": {"failed": 0, "created": 0, "fetched": 6, "skipped": 0, "updated": 6}, "updated": 635, "warnings": ["10 pengajuan cuti (LEAVE_REQ) dilewati karena LEAVE_APPROVED_CODES belum diisi di services/hris-bridge/.env"], "employees": {"failed": 0, "created": 0, "fetched": 468, "updated": 468}, "hierarchy": {"failed": 0, "fetched": 468, "skipped": 6, "updated": 0}, "attendance": {"to": "2027-01-08", "from": "2026-12-18", "failed": 0, "created": 0, "fetched": 174, "skipped": 13, "updated": 161, "leave_filter_active": false, "permit_filter_active": false}}	SUCCESS	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 19:51:27.079758+07
26	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	BOOKING_CREATED	bkg_bookings	8dec85ec-527a-40a6-883a-147d20d18f9d	\N	{"id": "8dec85ec-527a-40a6-883a-147d20d18f9d", "notes": "Meeting", "status": "PENDING_APPROVAL", "end_time": "2027-01-02T12:00:00+07:00", "approvals": [{"id": "fbb7c0ed-19bb-4a51-822c-5d5402776c69", "decision": "PENDING", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "8dec85ec-527a-40a6-883a-147d20d18f9d", "created_at": "2026-12-25T20:09:45.431941+07:00", "sla_due_at": "2026-12-26T00:09:45.451279+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}], "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T20:09:45.431941+07:00", "start_time": "2027-01-01T09:00:00+07:00", "updated_at": "2026-12-25T20:09:45.431941+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "Jakarta Raya", "driver_mode": "SELF", "is_overtime": false, "booking_code": "BKG-20270101-2D28F3", "is_emergency": false, "pending_step": {"id": "fbb7c0ed-19bb-4a51-822c-5d5402776c69", "decision": "PENDING", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "8dec85ec-527a-40a6-883a-147d20d18f9d", "created_at": "2026-12-25T20:09:45.431941+07:00", "sla_due_at": "2026-12-26T00:09:45.451279+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2027-01-01 09:00:00+07\\",\\"2027-01-02 12:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 3, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "overtime_synced_to_hris": false}	Meeting	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 20:09:45.431941+07
105	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	USER_SCOPE_DELETED	sys_user_scopes	326590d3-f597-42c5-909c-16bee1ab81b6	{"id": "326590d3-f597-42c5-909c-16bee1ab81b6", "role_id": "0d0a0260-c8e9-44fe-8f6b-be82c7178bc5", "user_id": "33333333-3333-3333-3333-333333333302", "is_active": false, "role_code": "ADMIN_GA", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-24T02:47:00.355165+07:00", "scope_type": "ALL_TENANT", "updated_at": "2026-12-25T23:16:56.810243+07:00", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	\N	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 01:00:04.610542+07
27	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	BOOKING_CREATED	bkg_bookings	5ef16d61-4305-4d40-af5a-ccc990f3422e	\N	{"id": "5ef16d61-4305-4d40-af5a-ccc990f3422e", "notes": "Lorem Ipsum", "status": "PENDING_APPROVAL", "end_time": "2027-01-30T12:00:00+07:00", "approvals": [{"id": "23fc64f7-6607-4f47-8deb-bee405e0626d", "decision": "PENDING", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "5ef16d61-4305-4d40-af5a-ccc990f3422e", "created_at": "2026-12-25T20:11:15.631945+07:00", "sla_due_at": "2026-12-26T00:11:15.635478+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}], "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T20:11:15.631945+07:00", "start_time": "2026-12-27T09:00:00+07:00", "updated_at": "2026-12-25T20:11:15.631945+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "SOLO", "driver_mode": "SELF", "is_overtime": false, "booking_code": "BKG-20261227-2A61FE", "is_emergency": false, "pending_step": {"id": "23fc64f7-6607-4f47-8deb-bee405e0626d", "decision": "PENDING", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "5ef16d61-4305-4d40-af5a-ccc990f3422e", "created_at": "2026-12-25T20:11:15.631945+07:00", "sla_due_at": "2026-12-26T00:11:15.635478+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-27 09:00:00+07\\",\\"2027-01-30 12:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 3, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "overtime_synced_to_hris": false}	Lorem Ipsum	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 20:11:15.631945+07
28	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	BOOKING_REJECTED	bkg_bookings	5ef16d61-4305-4d40-af5a-ccc990f3422e	{"id": "5ef16d61-4305-4d40-af5a-ccc990f3422e", "notes": "Lorem Ipsum", "status": "PENDING_APPROVAL", "end_time": "2027-01-30T12:00:00+07:00", "approvals": [{"id": "23fc64f7-6607-4f47-8deb-bee405e0626d", "decision": "PENDING", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "5ef16d61-4305-4d40-af5a-ccc990f3422e", "created_at": "2026-12-25T20:11:15.631945+07:00", "sla_due_at": "2026-12-26T00:11:15.635478+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}], "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T20:11:15.631945+07:00", "start_time": "2026-12-27T09:00:00+07:00", "updated_at": "2026-12-25T20:11:15.631945+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "SOLO", "driver_mode": "SELF", "is_overtime": false, "booking_code": "BKG-20261227-2A61FE", "is_emergency": false, "pending_step": {"id": "23fc64f7-6607-4f47-8deb-bee405e0626d", "decision": "PENDING", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "5ef16d61-4305-4d40-af5a-ccc990f3422e", "created_at": "2026-12-25T20:11:15.631945+07:00", "sla_due_at": "2026-12-26T00:11:15.635478+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-27 09:00:00+07\\",\\"2027-01-30 12:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 3, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "overtime_synced_to_hris": false}	{"id": "5ef16d61-4305-4d40-af5a-ccc990f3422e", "notes": "Lorem Ipsum", "status": "REJECTED", "end_time": "2027-01-30T12:00:00+07:00", "approvals": [{"id": "23fc64f7-6607-4f47-8deb-bee405e0626d", "decision": "REJECTED", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "5ef16d61-4305-4d40-af5a-ccc990f3422e", "created_at": "2026-12-25T20:11:15.631945+07:00", "decided_at": "2026-12-25T20:37:23.205629+07:00", "sla_due_at": "2026-12-26T00:11:15.635478+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}], "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T20:11:15.631945+07:00", "start_time": "2026-12-27T09:00:00+07:00", "updated_at": "2026-12-25T20:37:23.205629+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "SOLO", "driver_mode": "SELF", "is_overtime": false, "booking_code": "BKG-20261227-2A61FE", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-27 09:00:00+07\\",\\"2027-01-30 12:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 3, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "overtime_synced_to_hris": false}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 20:37:23.205629+07
29	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	BOOKING_APPROVED	bkg_bookings	8dec85ec-527a-40a6-883a-147d20d18f9d	{"id": "8dec85ec-527a-40a6-883a-147d20d18f9d", "notes": "Meeting", "status": "PENDING_APPROVAL", "end_time": "2027-01-02T12:00:00+07:00", "approvals": [{"id": "fbb7c0ed-19bb-4a51-822c-5d5402776c69", "decision": "PENDING", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "8dec85ec-527a-40a6-883a-147d20d18f9d", "created_at": "2026-12-25T20:09:45.431941+07:00", "sla_due_at": "2026-12-26T00:09:45.451279+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}], "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T20:09:45.431941+07:00", "start_time": "2027-01-01T09:00:00+07:00", "updated_at": "2026-12-25T20:09:45.431941+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "Jakarta Raya", "driver_mode": "SELF", "is_overtime": false, "booking_code": "BKG-20270101-2D28F3", "is_emergency": false, "pending_step": {"id": "fbb7c0ed-19bb-4a51-822c-5d5402776c69", "decision": "PENDING", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "8dec85ec-527a-40a6-883a-147d20d18f9d", "created_at": "2026-12-25T20:09:45.431941+07:00", "sla_due_at": "2026-12-26T00:09:45.451279+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2027-01-01 09:00:00+07\\",\\"2027-01-02 12:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 3, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "overtime_synced_to_hris": false}	{"id": "8dec85ec-527a-40a6-883a-147d20d18f9d", "notes": "Meeting", "status": "APPROVED", "end_time": "2027-01-02T12:00:00+07:00", "approvals": [{"id": "fbb7c0ed-19bb-4a51-822c-5d5402776c69", "decision": "APPROVED", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "8dec85ec-527a-40a6-883a-147d20d18f9d", "created_at": "2026-12-25T20:09:45.431941+07:00", "decided_at": "2026-12-25T20:38:01.842214+07:00", "sla_due_at": "2026-12-26T00:09:45.451279+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}], "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T20:09:45.431941+07:00", "start_time": "2027-01-01T09:00:00+07:00", "updated_at": "2026-12-25T20:38:01.842214+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "Jakarta Raya", "driver_mode": "SELF", "is_overtime": false, "booking_code": "BKG-20270101-2D28F3", "gate_pass_qr": "GP-BKG-20270101-2D28F3-7F000D4B", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2027-01-01 09:00:00+07\\",\\"2027-01-02 12:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 3, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "overtime_synced_to_hris": false}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 20:38:01.842214+07
30	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333302	ADMIN_GA	bkg	DRIVER_ASSIGNMENT_CREATED	bkg_driver_assignments	1b948b0c-6ce0-4299-a1fa-13efb4804192	\N	{"id": "1b948b0c-6ce0-4299-a1fa-13efb4804192", "notes": "Smoke test penugasan supir terpisah", "status": "SCHEDULED", "end_time": "2027-01-12T18:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T20:57:58.773167+07:00", "start_time": "2027-01-10T21:00:00+07:00", "updated_at": "2026-12-25T20:57:58.773167+07:00", "assigned_by": "33333333-3333-3333-3333-333333333302", "destination": "Solo - Perjalanan Dinas", "driver_name": "Enjang Mida mida", "requester_id": "33333333-3333-3333-3333-333333333303", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direktur Riza", "blocked_range": "[\\"2027-01-10 21:00:00+07\\",\\"2027-01-12 18:30:00+07\\")", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "Dewi Kartika", "assignment_code": "DRV-20270110-467762", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Budi Santoso", "driver_employee_id": "1.05.0028", "requester_department": "Marketing"}	Penugasan supir terpisah (Mobil Pribadi Direktur Riza) untuk Dewi Kartika — Solo - Perjalanan Dinas	::1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	WEB	\N	2026-12-25 20:57:58.773167+07
31	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333302	ADMIN_GA	bkg	DRIVER_ASSIGNMENT_STATUS_UPDATED	bkg_driver_assignments	1b948b0c-6ce0-4299-a1fa-13efb4804192	{"id": "1b948b0c-6ce0-4299-a1fa-13efb4804192", "notes": "Smoke test penugasan supir terpisah", "status": "SCHEDULED", "end_time": "2027-01-12T18:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T20:57:58.773167+07:00", "start_time": "2027-01-10T21:00:00+07:00", "updated_at": "2026-12-25T20:57:58.773167+07:00", "assigned_by": "33333333-3333-3333-3333-333333333302", "destination": "Solo - Perjalanan Dinas", "driver_name": "Enjang Mida mida", "requester_id": "33333333-3333-3333-3333-333333333303", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direktur Riza", "blocked_range": "[\\"2027-01-10 21:00:00+07\\",\\"2027-01-12 18:30:00+07\\")", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "Dewi Kartika", "assignment_code": "DRV-20270110-467762", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Budi Santoso", "driver_employee_id": "1.05.0028", "requester_department": "Marketing"}	{"id": "1b948b0c-6ce0-4299-a1fa-13efb4804192", "notes": "Smoke test penugasan supir terpisah", "status": "CANCELLED", "end_time": "2027-01-12T18:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T20:57:58.773167+07:00", "start_time": "2027-01-10T21:00:00+07:00", "updated_at": "2026-12-25T20:57:58.941347+07:00", "assigned_by": "33333333-3333-3333-3333-333333333302", "destination": "Solo - Perjalanan Dinas", "driver_name": "Enjang Mida mida", "requester_id": "33333333-3333-3333-3333-333333333303", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direktur Riza", "blocked_range": "[\\"2027-01-10 21:00:00+07\\",\\"2027-01-12 18:30:00+07\\")", "cancel_reason": "Cleanup smoke test", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "Dewi Kartika", "assignment_code": "DRV-20270110-467762", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Budi Santoso", "driver_employee_id": "1.05.0028", "requester_department": "Marketing"}	Cleanup smoke test	::1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	WEB	\N	2026-12-25 20:57:58.941347+07
32	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	DRIVER_ASSIGNMENT_CREATED	bkg_driver_assignments	a1b3bd34-1965-43d9-bad8-314f464c9cc1	\N	{"id": "a1b3bd34-1965-43d9-bad8-314f464c9cc1", "status": "SCHEDULED", "end_time": "2027-01-01T18:00:00+07:00", "driver_id": "44444444-4444-4444-4444-444444444401", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:04:41.576805+07:00", "start_time": "2026-12-31T21:00:00+07:00", "updated_at": "2026-12-25T21:04:41.576805+07:00", "assigned_by": "33333333-3333-3333-3333-333333333301", "destination": "Kodangan", "driver_name": "Asep Supriatna", "requester_id": "5b030c67-6653-4ae7-8767-90a9f87b436b", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2026-12-31 21:00:00+07\\",\\"2027-01-01 18:30:00+07\\")", "driver_user_id": "33333333-3333-3333-3333-333333333306", "requester_name": "A Jodi Edi", "assignment_code": "DRV-20261231-9B210D", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Rana Admin", "driver_employee_id": "EMP-0006", "requester_department": "Production"}	Penugasan supir terpisah (Mobil Pribadi Direksi) untuk A Jodi Edi — Kodangan	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 21:04:41.576805+07
133	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	flt	MAINTENANCE_STANDARD_APPLIED	flt_vehicles	66666666-6666-6666-6666-666666666603	\N	{"plate_number": "D 8801 BOX", "created_count": 0, "ownership_type": "OWNED"}	Terapkan paket standar jadwal perawatan rutin	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 02:01:19.295782+07
33	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333302	ADMIN_GA	bkg	DRIVER_ASSIGNMENT_CREATED	bkg_driver_assignments	bea03e2c-6d78-4b59-8015-c2bd88d317e4	\N	{"id": "bea03e2c-6d78-4b59-8015-c2bd88d317e4", "status": "SCHEDULED", "end_time": "2026-12-28T18:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:17:14.765626+07:00", "start_time": "2026-12-26T21:00:00+07:00", "updated_at": "2026-12-25T21:17:14.765626+07:00", "assigned_by": "33333333-3333-3333-3333-333333333302", "destination": "Solo - Dinas Akhir Pekan", "driver_name": "Enjang Mida mida", "requester_id": "33333333-3333-3333-3333-333333333303", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direktur Riza", "blocked_range": "[\\"2026-12-26 21:00:00+07\\",\\"2026-12-28 18:30:00+07\\")", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "Dewi Kartika", "assignment_code": "DRV-20261226-CBC210", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Budi Santoso", "driver_employee_id": "1.05.0028", "requester_department": "Marketing"}	Penugasan supir terpisah (Mobil Pribadi Direktur Riza) untuk Dewi Kartika — Solo - Dinas Akhir Pekan	::1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	WEB	\N	2026-12-25 21:17:14.765626+07
34	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333302	ADMIN_GA	bkg	DRIVER_ASSIGNMENT_STATUS_UPDATED	bkg_driver_assignments	bea03e2c-6d78-4b59-8015-c2bd88d317e4	{"id": "bea03e2c-6d78-4b59-8015-c2bd88d317e4", "status": "SCHEDULED", "end_time": "2026-12-28T18:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:17:14.765626+07:00", "start_time": "2026-12-26T21:00:00+07:00", "updated_at": "2026-12-25T21:17:14.765626+07:00", "assigned_by": "33333333-3333-3333-3333-333333333302", "destination": "Solo - Dinas Akhir Pekan", "driver_name": "Enjang Mida mida", "requester_id": "33333333-3333-3333-3333-333333333303", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direktur Riza", "blocked_range": "[\\"2026-12-26 21:00:00+07\\",\\"2026-12-28 18:30:00+07\\")", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "Dewi Kartika", "assignment_code": "DRV-20261226-CBC210", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Budi Santoso", "driver_employee_id": "1.05.0028", "requester_department": "Marketing"}	{"id": "bea03e2c-6d78-4b59-8015-c2bd88d317e4", "status": "CANCELLED", "end_time": "2026-12-28T18:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:17:14.765626+07:00", "start_time": "2026-12-26T21:00:00+07:00", "updated_at": "2026-12-25T21:17:14.78386+07:00", "assigned_by": "33333333-3333-3333-3333-333333333302", "destination": "Solo - Dinas Akhir Pekan", "driver_name": "Enjang Mida mida", "requester_id": "33333333-3333-3333-3333-333333333303", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direktur Riza", "blocked_range": "[\\"2026-12-26 21:00:00+07\\",\\"2026-12-28 18:30:00+07\\")", "cancel_reason": "Cleanup weekend probe", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "Dewi Kartika", "assignment_code": "DRV-20261226-CBC210", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Budi Santoso", "driver_employee_id": "1.05.0028", "requester_department": "Marketing"}	Cleanup weekend probe	::1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	WEB	\N	2026-12-25 21:17:14.78386+07
35	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	BOOKING_CREATED	bkg_bookings	f0d16806-21dd-4b2b-aae4-34ee2c297d8d	\N	{"id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "status": "PENDING_APPROVAL", "end_time": "2026-12-31T12:00:00+07:00", "approvals": [{"id": "a072739d-f713-4c28-8b86-9bcba6246a9f", "decision": "PENDING", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "created_at": "2026-12-25T21:21:56.936963+07:00", "sla_due_at": "2026-12-26T01:21:56.960888+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}], "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:21:56.936963+07:00", "start_time": "2026-12-31T09:00:00+07:00", "updated_at": "2026-12-25T21:21:56.936963+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "Kantor Cabang", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20261231-47B71B", "is_emergency": false, "pending_step": {"id": "a072739d-f713-4c28-8b86-9bcba6246a9f", "decision": "PENDING", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "created_at": "2026-12-25T21:21:56.936963+07:00", "sla_due_at": "2026-12-26T01:21:56.960888+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-31 09:00:00+07\\",\\"2026-12-31 12:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 3, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "internal_driver_id": "86b39e96-abd5-40a2-af82-ec0ba9826911", "overtime_synced_to_hris": false}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 21:21:56.936963+07
37	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	booking	DOCUMENT_PRINTED	bkg_bookings	8dec85ec-527a-40a6-883a-147d20d18f9d	\N	{"doc_type": "SURAT_JALAN", "booking_code": "BKG-20270101-2D28F3", "document_number": "SJ/SYGMA/BKG-20270101-2D28F3", "printed_by_role": "SUPER_ADMIN"}	Cetak SURAT_JALAN (SJ/SYGMA/BKG-20270101-2D28F3)	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 21:22:19.62063+07
36	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	booking	DOCUMENT_PRINTED	bkg_bookings	8dec85ec-527a-40a6-883a-147d20d18f9d	\N	{"doc_type": "SURAT_JALAN", "booking_code": "BKG-20270101-2D28F3", "document_number": "SJ/SYGMA/BKG-20270101-2D28F3", "printed_by_role": "SUPER_ADMIN"}	Cetak SURAT_JALAN (SJ/SYGMA/BKG-20270101-2D28F3)	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 21:22:19.62058+07
38	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	BOOKING_DISPATCH_APPROVED	bkg_bookings	f0d16806-21dd-4b2b-aae4-34ee2c297d8d	{"id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "status": "PENDING_APPROVAL", "end_time": "2026-12-31T12:00:00+07:00", "approvals": [{"id": "a072739d-f713-4c28-8b86-9bcba6246a9f", "decision": "PENDING", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "created_at": "2026-12-25T21:21:56.936963+07:00", "sla_due_at": "2026-12-26T01:21:56.960888+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}], "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:21:56.936963+07:00", "start_time": "2026-12-31T09:00:00+07:00", "updated_at": "2026-12-25T21:21:56.936963+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "Kantor Cabang", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20261231-47B71B", "is_emergency": false, "pending_step": {"id": "a072739d-f713-4c28-8b86-9bcba6246a9f", "decision": "PENDING", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "created_at": "2026-12-25T21:21:56.936963+07:00", "sla_due_at": "2026-12-26T01:21:56.960888+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-31 09:00:00+07\\",\\"2026-12-31 12:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 3, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "internal_driver_id": "86b39e96-abd5-40a2-af82-ec0ba9826911", "overtime_synced_to_hris": false}	{"id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "status": "APPROVED", "end_time": "2026-12-31T12:00:00+07:00", "approvals": [{"id": "a072739d-f713-4c28-8b86-9bcba6246a9f", "comment": "Dispatch unit dan supir selesai oleh GA", "decision": "APPROVED", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "created_at": "2026-12-25T21:21:56.936963+07:00", "decided_at": "2026-12-25T21:23:27.776729+07:00", "sla_due_at": "2026-12-26T01:21:56.960888+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}], "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:21:56.936963+07:00", "start_time": "2026-12-31T09:00:00+07:00", "updated_at": "2026-12-25T21:23:27.776729+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "Kantor Cabang", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20261231-47B71B", "gate_pass_qr": "GP-BKG-20261231-47B71B-22714F53", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-31 09:00:00+07\\",\\"2026-12-31 12:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 3, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "internal_driver_id": "3e03252f-ca96-4693-ad6f-382310ce5817", "overtime_synced_to_hris": false}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 21:23:27.776729+07
39	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	booking	DOCUMENT_PRINTED	bkg_bookings	8dec85ec-527a-40a6-883a-147d20d18f9d	\N	{"doc_type": "GATE_PASS", "booking_code": "BKG-20270101-2D28F3", "document_number": "GP/SYGMA/BKG-20270101-2D28F3", "printed_by_role": "SUPER_ADMIN"}	Cetak GATE_PASS (GP/SYGMA/BKG-20270101-2D28F3)	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 21:23:41.287805+07
40	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	booking	DOCUMENT_PRINTED	bkg_bookings	8dec85ec-527a-40a6-883a-147d20d18f9d	\N	{"doc_type": "GATE_PASS", "booking_code": "BKG-20270101-2D28F3", "document_number": "GP/SYGMA/BKG-20270101-2D28F3", "printed_by_role": "SUPER_ADMIN"}	Cetak GATE_PASS (GP/SYGMA/BKG-20270101-2D28F3)	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 21:23:41.287808+07
41	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333305	USER	bkg	BOOKING_CREATED	bkg_bookings	2c5700d7-c971-4937-8028-024c446cbe2a	\N	{"id": "2c5700d7-c971-4937-8028-024c446cbe2a", "status": "PENDING_APPROVAL", "end_time": "2027-01-15T15:00:00+07:00", "approvals": [{"id": "4c1ce42e-5d10-4ea2-8898-1559b33f6750", "decision": "PENDING", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "2c5700d7-c971-4937-8028-024c446cbe2a", "created_at": "2026-12-25T21:49:36.144892+07:00", "sla_due_at": "2026-12-26T01:49:36.189807+07:00", "stage_type": "SUPERVISOR_APPROVAL", "step_label": "Approval Atasan", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333303", "approver_name": "Dewi Kartika", "approver_role": "APPROVER"}, {"id": "454b9475-9238-4ef0-b31b-8e97bc339aa7", "decision": "PENDING", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "2c5700d7-c971-4937-8028-024c446cbe2a", "created_at": "2026-12-25T21:49:36.144892+07:00", "sla_due_at": "2026-12-26T01:49:36.189807+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 2, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}], "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:49:36.144892+07:00", "start_time": "2027-01-15T09:00:00+07:00", "updated_at": "2026-12-25T21:49:36.144892+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "Meeting Klien Reguler", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20270115-72517C", "is_emergency": false, "pending_step": {"id": "4c1ce42e-5d10-4ea2-8898-1559b33f6750", "decision": "PENDING", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "2c5700d7-c971-4937-8028-024c446cbe2a", "created_at": "2026-12-25T21:49:36.144892+07:00", "sla_due_at": "2026-12-26T01:49:36.189807+07:00", "stage_type": "SUPERVISOR_APPROVAL", "step_label": "Approval Atasan", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333303", "approver_name": "Dewi Kartika", "approver_role": "APPROVER"}, "requester_id": "33333333-3333-3333-3333-333333333305", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2027-01-15 09:00:00+07\\",\\"2027-01-15 15:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 2, "cost_center_code": "CC-MKT", "overtime_minutes": 0, "internal_driver_id": "44444444-4444-4444-4444-444444444401", "overtime_synced_to_hris": false}	\N	::1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	WEB	\N	2026-12-25 21:49:36.144892+07
42	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333302	ADMIN_GA	bkg	DRIVER_ASSIGNMENT_CREATED	bkg_driver_assignments	d1e5e5d9-1731-4d22-bd44-3aa60eba068e	\N	{"id": "d1e5e5d9-1731-4d22-bd44-3aa60eba068e", "status": "SCHEDULED", "end_time": "2027-01-15T16:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:49:36.21574+07:00", "start_time": "2027-01-15T08:00:00+07:00", "updated_at": "2026-12-25T21:49:36.21574+07:00", "assigned_by": "33333333-3333-3333-3333-333333333302", "destination": "Kunjungan Reguler", "driver_name": "Enjang Mida mida", "requester_id": "33333333-3333-3333-3333-333333333303", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2027-01-15 08:00:00+07\\",\\"2027-01-15 16:30:00+07\\")", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "Dewi Kartika", "assignment_code": "DRV-20270115-45C2F5", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Budi Santoso", "driver_employee_id": "1.05.0028", "requester_department": "Marketing"}	Penugasan supir terpisah (Mobil Pribadi Direksi) untuk Dewi Kartika — Kunjungan Reguler	::1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	WEB	\N	2026-12-25 21:49:36.21574+07
134	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	flt	MAINTENANCE_STANDARD_APPLIED	flt_vehicles	66666666-6666-6666-6666-666666666601	\N	{"plate_number": "D 1001 SYG", "created_count": 0, "ownership_type": "OWNED"}	Terapkan paket standar jadwal perawatan rutin	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 02:01:19.295774+07
43	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333302	ADMIN_GA	bkg	BOOKING_CANCELLED_BY_EMERGENCY	bkg_bookings	2c5700d7-c971-4937-8028-024c446cbe2a	{"id": "2c5700d7-c971-4937-8028-024c446cbe2a", "status": "PENDING_APPROVAL", "end_time": "2027-01-15T15:00:00+07:00", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:49:36.144892+07:00", "start_time": "2027-01-15T09:00:00+07:00", "updated_at": "2026-12-25T21:49:36.144892+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "Meeting Klien Reguler", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20270115-72517C", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333305", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2027-01-15 09:00:00+07\\",\\"2027-01-15 15:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 2, "cost_center_code": "CC-MKT", "overtime_minutes": 0, "internal_driver_id": "44444444-4444-4444-4444-444444444401", "overtime_synced_to_hris": false}	{"id": "2c5700d7-c971-4937-8028-024c446cbe2a", "status": "CANCELLED", "end_time": "2027-01-15T15:00:00+07:00", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:49:36.144892+07:00", "start_time": "2027-01-15T09:00:00+07:00", "updated_at": "2026-12-25T21:49:36.144892+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "Meeting Klien Reguler", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20270115-72517C", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333305", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2027-01-15 09:00:00+07\\",\\"2027-01-15 15:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 2, "cost_center_code": "CC-MKT", "overtime_minutes": 0, "internal_driver_id": "44444444-4444-4444-4444-444444444401", "overtime_synced_to_hris": false}	Dibatalkan otomatis oleh Emergency Override (BKG-20270115-FEBA81): Perintah langsung Direktur Riza - kunjungan darurat	::1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	WEB	\N	2026-12-25 21:49:36.226959+07
44	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333302	ADMIN_GA	bkg	DRIVER_ASSIGNMENT_CANCELLED_BY_EMERGENCY	bkg_driver_assignments	d1e5e5d9-1731-4d22-bd44-3aa60eba068e	{"id": "d1e5e5d9-1731-4d22-bd44-3aa60eba068e", "status": "SCHEDULED", "end_time": "2027-01-15T16:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:49:36.21574+07:00", "start_time": "2027-01-15T08:00:00+07:00", "updated_at": "2026-12-25T21:49:36.21574+07:00", "assigned_by": "33333333-3333-3333-3333-333333333302", "destination": "Kunjungan Reguler", "driver_name": "Enjang Mida mida", "requester_id": "33333333-3333-3333-3333-333333333303", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2027-01-15 08:00:00+07\\",\\"2027-01-15 16:30:00+07\\")", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "Dewi Kartika", "assignment_code": "DRV-20270115-45C2F5", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Budi Santoso", "driver_employee_id": "1.05.0028", "requester_department": "Marketing"}	{"id": "d1e5e5d9-1731-4d22-bd44-3aa60eba068e", "status": "CANCELLED", "end_time": "2027-01-15T16:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:49:36.21574+07:00", "start_time": "2027-01-15T08:00:00+07:00", "updated_at": "2026-12-25T21:49:36.21574+07:00", "assigned_by": "33333333-3333-3333-3333-333333333302", "destination": "Kunjungan Reguler", "driver_name": "Enjang Mida mida", "requester_id": "33333333-3333-3333-3333-333333333303", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2027-01-15 08:00:00+07\\",\\"2027-01-15 16:30:00+07\\")", "cancel_reason": "[EMERGENCY OVERRIDE BKG-20270115-FEBA81] Perintah langsung Direktur Riza - kunjungan darurat", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "Dewi Kartika", "assignment_code": "DRV-20270115-45C2F5", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Budi Santoso", "driver_employee_id": "1.05.0028", "requester_department": "Marketing"}	Dibatalkan otomatis oleh Emergency Override (BKG-20270115-FEBA81): Perintah langsung Direktur Riza - kunjungan darurat	::1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	WEB	\N	2026-12-25 21:49:36.226959+07
45	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333302	ADMIN_GA	bkg	BOOKING_EMERGENCY_CREATED	bkg_bookings	65cb89f8-d81f-4cd8-9101-70ffbeb3e4a0	\N	{"id": "65cb89f8-d81f-4cd8-9101-70ffbeb3e4a0", "status": "APPROVED", "end_time": "2027-01-15T15:00:00+07:00", "approvals": [{"id": "287393af-6e56-4a8c-84c1-042e48889232", "comment": "[OVERRIDE] Perintah langsung Direktur Riza - kunjungan darurat", "decision": "APPROVED", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "65cb89f8-d81f-4cd8-9101-70ffbeb3e4a0", "created_at": "2026-12-25T21:49:36.226959+07:00", "decided_at": "2026-12-25T21:49:36.226959+07:00", "stage_type": "REQUESTER_CONFIRMATION", "step_label": "Konfirmasi Pemohon (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333303", "approver_name": "Dewi Kartika", "approver_role": "APPROVER"}], "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:49:36.226959+07:00", "start_time": "2027-01-15T09:00:00+07:00", "updated_at": "2026-12-25T21:49:36.226959+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "Kunjungan Darurat Pabrik", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "override_by": "33333333-3333-3333-3333-333333333302", "booking_code": "BKG-20270115-FEBA81", "gate_pass_qr": "GP-BKG-20270115-FEBA81-824403E5", "is_emergency": true, "requester_id": "33333333-3333-3333-3333-333333333303", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2027-01-15 09:00:00+07\\",\\"2027-01-15 15:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "override_reason": "Perintah langsung Direktur Riza - kunjungan darurat", "passenger_count": 3, "cost_center_code": "CC-MKT", "overtime_minutes": 0, "internal_driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "preempted_bookings": [{"id": "2c5700d7-c971-4937-8028-024c446cbe2a", "end_time": "2027-01-15T15:00:00+07:00", "start_time": "2027-01-15T09:00:00+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "Meeting Klien Reguler", "booking_code": "BKG-20270115-72517C", "requester_id": "33333333-3333-3333-3333-333333333305", "requester_name": "Siti Rahma", "previous_status": "PENDING_APPROVAL"}], "overtime_synced_to_hris": false, "preempted_driver_assignments": [{"id": "d1e5e5d9-1731-4d22-bd44-3aa60eba068e", "end_time": "2027-01-15T16:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "start_time": "2027-01-15T08:00:00+07:00", "destination": "Kunjungan Reguler", "driver_name": "Enjang Mida mida", "vehicle_note": "Mobil Pribadi Direksi", "requester_name": "Dewi Kartika", "assignment_code": "DRV-20270115-45C2F5"}]}	Perintah langsung Direktur Riza - kunjungan darurat [Preempted: 1 booking, 1 penugasan supir]	::1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	WEB	\N	2026-12-25 21:49:36.226959+07
46	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333302	ADMIN_GA	bkg	BOOKING_CANCELLED	bkg_bookings	65cb89f8-d81f-4cd8-9101-70ffbeb3e4a0	{"id": "65cb89f8-d81f-4cd8-9101-70ffbeb3e4a0", "status": "APPROVED", "end_time": "2027-01-15T15:00:00+07:00", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:49:36.226959+07:00", "start_time": "2027-01-15T09:00:00+07:00", "updated_at": "2026-12-25T21:49:36.226959+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "Kunjungan Darurat Pabrik", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "override_by": "33333333-3333-3333-3333-333333333302", "booking_code": "BKG-20270115-FEBA81", "gate_pass_qr": "GP-BKG-20270115-FEBA81-824403E5", "is_emergency": true, "requester_id": "33333333-3333-3333-3333-333333333303", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2027-01-15 09:00:00+07\\",\\"2027-01-15 15:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "override_reason": "Perintah langsung Direktur Riza - kunjungan darurat", "passenger_count": 3, "cost_center_code": "CC-MKT", "overtime_minutes": 0, "internal_driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "overtime_synced_to_hris": false}	{"id": "65cb89f8-d81f-4cd8-9101-70ffbeb3e4a0", "status": "CANCELLED", "end_time": "2027-01-15T15:00:00+07:00", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:49:36.226959+07:00", "start_time": "2027-01-15T09:00:00+07:00", "updated_at": "2026-12-25T21:49:36.347877+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "Kunjungan Darurat Pabrik", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "override_by": "33333333-3333-3333-3333-333333333302", "booking_code": "BKG-20270115-FEBA81", "gate_pass_qr": "GP-BKG-20270115-FEBA81-824403E5", "is_emergency": true, "requester_id": "33333333-3333-3333-3333-333333333303", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2027-01-15 09:00:00+07\\",\\"2027-01-15 15:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "override_reason": "Perintah langsung Direktur Riza - kunjungan darurat", "passenger_count": 3, "cost_center_code": "CC-MKT", "overtime_minutes": 0, "internal_driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "overtime_synced_to_hris": false}	Cleanup smoke test	::1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	WEB	\N	2026-12-25 21:49:36.347877+07
135	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	flt	MAINTENANCE_STANDARD_APPLIED	flt_vehicles	66666666-6666-6666-6666-666666666603	\N	{"plate_number": "D 8801 BOX", "created_count": 0, "ownership_type": "OWNED"}	Terapkan paket standar jadwal perawatan rutin	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 02:01:36.669218+07
47	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	BOOKING_CREATED	bkg_bookings	966d38b1-de8b-49eb-9eeb-aa6f4b44aded	\N	{"id": "966d38b1-de8b-49eb-9eeb-aa6f4b44aded", "notes": "Optimasi area kerja", "status": "PENDING_APPROVAL", "end_time": "2027-01-16T23:30:00+07:00", "approvals": [{"id": "2453c3e8-a762-47f2-9038-43ae2e489697", "decision": "PENDING", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "966d38b1-de8b-49eb-9eeb-aa6f4b44aded", "created_at": "2026-12-25T21:58:06.062179+07:00", "sla_due_at": "2026-12-26T01:58:06.075081+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}], "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:58:06.062179+07:00", "start_time": "2027-01-11T22:00:00+07:00", "updated_at": "2026-12-25T21:58:06.062179+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666602", "destination": "KAWANE", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20270111-CBEBD1", "is_emergency": false, "pending_step": {"id": "2453c3e8-a762-47f2-9038-43ae2e489697", "decision": "PENDING", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "966d38b1-de8b-49eb-9eeb-aa6f4b44aded", "created_at": "2026-12-25T21:58:06.062179+07:00", "sla_due_at": "2026-12-26T01:58:06.075081+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2027-01-11 22:00:00+07\\",\\"2027-01-17 00:00:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 6, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "internal_driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "overtime_synced_to_hris": false}	Optimasi area kerja	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 21:58:06.062179+07
48	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	BOOKING_CREATED	bkg_bookings	54200eb3-0d3d-487a-aa5f-310c2ee317fe	\N	{"id": "54200eb3-0d3d-487a-aa5f-310c2ee317fe", "notes": "KELUARGA", "status": "PENDING_APPROVAL", "end_time": "2027-01-13T23:30:00+07:00", "approvals": [{"id": "9f130b06-3656-4ee3-bc7b-691dbeb924ce", "decision": "PENDING", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "54200eb3-0d3d-487a-aa5f-310c2ee317fe", "created_at": "2026-12-25T22:02:32.021998+07:00", "sla_due_at": "2026-12-26T02:02:32.043101+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}], "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T22:02:32.021998+07:00", "start_time": "2027-01-11T22:00:00+07:00", "updated_at": "2026-12-25T22:02:32.021998+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "GARUT", "driver_mode": "SELF", "is_overtime": false, "booking_code": "BKG-20270111-A5D960", "is_emergency": false, "pending_step": {"id": "9f130b06-3656-4ee3-bc7b-691dbeb924ce", "decision": "PENDING", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "54200eb3-0d3d-487a-aa5f-310c2ee317fe", "created_at": "2026-12-25T22:02:32.021998+07:00", "sla_due_at": "2026-12-26T02:02:32.043101+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "PRIBADI", "blocked_range": "[\\"2027-01-11 22:00:00+07\\",\\"2027-01-14 00:00:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 6, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "overtime_synced_to_hris": false}	KELUARGA	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 22:02:32.021998+07
49	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	BOOKING_DISPATCHED	bkg_bookings	f0d16806-21dd-4b2b-aae4-34ee2c297d8d	{"id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "status": "APPROVED", "end_time": "2026-12-31T12:00:00+07:00", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:21:56.936963+07:00", "start_time": "2026-12-31T09:00:00+07:00", "updated_at": "2026-12-25T21:23:27.776729+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "Kantor Cabang", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20261231-47B71B", "gate_pass_qr": "GP-BKG-20261231-47B71B-22714F53", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-31 09:00:00+07\\",\\"2026-12-31 12:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 3, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "internal_driver_id": "3e03252f-ca96-4693-ad6f-382310ce5817", "overtime_synced_to_hris": false}	{"id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "status": "APPROVED", "end_time": "2026-12-31T12:00:00+07:00", "approvals": [{"id": "a072739d-f713-4c28-8b86-9bcba6246a9f", "comment": "Dispatch unit dan supir selesai oleh GA", "decision": "APPROVED", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "created_at": "2026-12-25T21:21:56.936963+07:00", "decided_at": "2026-12-25T21:23:27.776729+07:00", "sla_due_at": "2026-12-26T01:21:56.960888+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}], "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:21:56.936963+07:00", "start_time": "2026-12-31T09:00:00+07:00", "updated_at": "2026-12-25T22:03:52.027113+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "Kantor Cabang", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20261231-47B71B", "gate_pass_qr": "GP-BKG-20261231-47B71B-22714F53", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-31 09:00:00+07\\",\\"2026-12-31 12:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 3, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "internal_driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "overtime_synced_to_hris": false}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 22:03:52.027113+07
50	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	BOOKING_DISPATCHED	bkg_bookings	f0d16806-21dd-4b2b-aae4-34ee2c297d8d	{"id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "status": "APPROVED", "end_time": "2026-12-31T12:00:00+07:00", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:21:56.936963+07:00", "start_time": "2026-12-31T09:00:00+07:00", "updated_at": "2026-12-25T22:03:52.027113+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "Kantor Cabang", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20261231-47B71B", "gate_pass_qr": "GP-BKG-20261231-47B71B-22714F53", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-31 09:00:00+07\\",\\"2026-12-31 12:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 3, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "internal_driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "overtime_synced_to_hris": false}	{"id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "status": "APPROVED", "end_time": "2026-12-31T12:00:00+07:00", "approvals": [{"id": "a072739d-f713-4c28-8b86-9bcba6246a9f", "comment": "Dispatch unit dan supir selesai oleh GA", "decision": "APPROVED", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "created_at": "2026-12-25T21:21:56.936963+07:00", "decided_at": "2026-12-25T21:23:27.776729+07:00", "sla_due_at": "2026-12-26T01:21:56.960888+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}], "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:21:56.936963+07:00", "start_time": "2026-12-31T09:00:00+07:00", "updated_at": "2026-12-25T22:04:21.502383+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666602", "destination": "Kantor Cabang", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20261231-47B71B", "gate_pass_qr": "GP-BKG-20261231-47B71B-22714F53", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-31 09:00:00+07\\",\\"2026-12-31 12:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 3, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "internal_driver_id": "7f963492-fd36-4a3e-86f8-6b4954187c0d", "overtime_synced_to_hris": false}	LO	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 22:04:21.502383+07
51	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333306	DRIVER	EXPENSE	DRIVER_EXPENSE_REPORTED	ops_driver_expense_reports	ca3fd749-17fc-463d-a845-0fec7b83dfd4	\N	{"amount": 45000, "billed_to": "COMPANY", "task_kind": "DRIVER_ASSIGNMENT", "expense_category": "TIRE_REPAIR", "receipt_image_url": "/pool/report/image/202612/3d663158-e681-4e35-8f3f-7a36781a90ab.jpg"}	Tes simpan nota /pool/report/image	\N	\N	MOBILE	\N	2026-12-25 22:56:01.755434+07
52	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333306	DRIVER	EXPENSE	DRIVER_EXPENSE_UPDATED	ops_driver_expense_reports	ca3fd749-17fc-463d-a845-0fec7b83dfd4	\N	{"amount": 55000, "billed_to": "COMPANY", "expense_category": "TIRE_REPAIR", "receipt_image_url": "/pool/report/image/202612/3d663158-e681-4e35-8f3f-7a36781a90ab.jpg"}	Tes update nota	\N	\N	MOBILE	\N	2026-12-25 22:56:01.777667+07
53	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333306	DRIVER	DRIVER	DRIVER_TASK_CONFIRMED	ops_driver_acknowledgements	a1b3bd34-1965-43d9-bad8-314f464c9cc1	\N	{"task_code": "DRV-20261231-9B210D", "task_kind": "DRIVER_ASSIGNMENT", "ack_status": "CONFIRMED", "confirmed_at": "2026-12-25T22:56:01.789553+07:00", "driver_user_id": "33333333-3333-3333-3333-333333333306"}	Supir mengonfirmasi telah menerima penugasan	\N	\N	MOBILE	\N	2026-12-25 22:56:01.789553+07
54	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333306	DRIVER	DRIVER	DRIVER_TASK_APPEALED	ops_driver_acknowledgements	a1b3bd34-1965-43d9-bad8-314f464c9cc1	\N	{"task_code": "DRV-20261231-9B210D", "task_kind": "DRIVER_ASSIGNMENT", "ack_status": "APPEALED", "appealed_at": "2026-12-25T22:56:01.817136+07:00", "appeal_reason": "Tes pengajuan banding penugasan dari API", "driver_user_id": "33333333-3333-3333-3333-333333333306", "appeal_category": "OTHER_TASK"}	Tes pengajuan banding penugasan dari API	\N	\N	MOBILE	\N	2026-12-25 22:56:01.817136+07
55	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	sys	POOL_UPDATED	sys_pools	22222222-2222-2222-2222-222222222202	{"id": "22222222-2222-2222-2222-222222222202", "code": "POOL-BDG-WH", "name": "Pool Gudang & Operasional", "address": "Kawasan Gedebage, Bandung", "latitude": -6.9522, "is_active": true, "longitude": 107.6948, "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-22T16:51:46.70173+07:00", "updated_at": "2026-12-22T16:51:46.70173+07:00", "radius_meters": 200}	{"id": "22222222-2222-2222-2222-222222222202", "code": "POOL-BDG-WH", "name": "Pool Gudang & Operasional", "address": "Kawasan Gedebage, Bandung", "latitude": -6.9522, "is_active": false, "longitude": 107.6948, "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-22T16:51:46.70173+07:00", "updated_at": "2026-12-25T22:56:10.159335+07:00", "radius_meters": 200}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 22:56:10.159335+07
57	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	ROLE_PERMISSIONS_UPDATED	sys_role_permissions	21add43e-6d26-47c2-9452-2271fdde7e39	{"id": "21add43e-6d26-47c2-9452-2271fdde7e39", "code": "QA_TEMP_ROLE", "name": "QA Temporary Role", "is_active": true, "is_system": false, "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T23:12:00.12965+07:00", "updated_at": "2026-12-25T23:12:00.12965+07:00", "user_count": 0, "description": "Smoke test full CRUD Role", "permissions": ["board:view", "dashboard:view"]}	{"id": "21add43e-6d26-47c2-9452-2271fdde7e39", "code": "QA_TEMP_ROLE", "name": "QA Temporary Role", "is_active": true, "is_system": false, "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T23:12:00.12965+07:00", "updated_at": "2026-12-25T23:12:00.12965+07:00", "user_count": 0, "description": "Smoke test full CRUD Role", "permissions": ["board:view", "booking:view", "dashboard:view"]}	\N	::1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	WEB	\N	2026-12-25 23:12:00.154081+07
58	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	ROLE_UPDATED	sys_roles	21add43e-6d26-47c2-9452-2271fdde7e39	{"id": "21add43e-6d26-47c2-9452-2271fdde7e39", "code": "QA_TEMP_ROLE", "name": "QA Temporary Role", "is_active": true, "is_system": false, "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T23:12:00.12965+07:00", "updated_at": "2026-12-25T23:12:00.12965+07:00", "user_count": 0, "description": "Smoke test full CRUD Role", "permissions": ["board:view", "booking:view", "dashboard:view"]}	{"id": "21add43e-6d26-47c2-9452-2271fdde7e39", "code": "QA_TEMP_ROLE", "name": "QA Temporary Role Updated", "is_active": true, "is_system": false, "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T23:12:00.12965+07:00", "updated_at": "2026-12-25T23:12:00.164382+07:00", "user_count": 0, "description": "Smoke test full CRUD Role", "permissions": ["board:view", "booking:view", "dashboard:view"]}	\N	::1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	WEB	\N	2026-12-25 23:12:00.164382+07
59	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	ROLE_DELETED	sys_roles	21add43e-6d26-47c2-9452-2271fdde7e39	{"id": "21add43e-6d26-47c2-9452-2271fdde7e39", "code": "QA_TEMP_ROLE", "name": "QA Temporary Role Updated", "is_active": true, "is_system": false, "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T23:12:00.12965+07:00", "updated_at": "2026-12-25T23:12:00.164382+07:00", "user_count": 0, "description": "Smoke test full CRUD Role", "permissions": ["board:view", "booking:view", "dashboard:view"]}	\N	\N	::1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	WEB	\N	2026-12-25 23:12:00.169979+07
60	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	USER_SCOPE_CREATED	sys_user_scopes	f0936a2d-df3f-43c6-ae2e-0ae7a4c83a1d	\N	{"id": "f0936a2d-df3f-43c6-ae2e-0ae7a4c83a1d", "role_id": "ecc6ad77-1eef-4ddf-993c-5ca303bf7980", "user_id": "c55216b5-245c-4e59-b21d-6d7dc5f63a69", "is_active": true, "role_code": "USER", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T23:16:37.822089+07:00", "scope_type": "ALL_TENANT", "updated_at": "2026-12-25T23:16:37.822089+07:00", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 23:16:37.822089+07
61	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	USER_SCOPE_UPDATED	sys_user_scopes	326590d3-f597-42c5-909c-16bee1ab81b6	{"id": "326590d3-f597-42c5-909c-16bee1ab81b6", "role_id": "0d0a0260-c8e9-44fe-8f6b-be82c7178bc5", "user_id": "33333333-3333-3333-3333-333333333302", "is_active": true, "role_code": "ADMIN_GA", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-24T02:47:00.355165+07:00", "scope_type": "ALL_TENANT", "updated_at": "2026-12-24T02:47:00.355165+07:00", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	{"id": "326590d3-f597-42c5-909c-16bee1ab81b6", "role_id": "0d0a0260-c8e9-44fe-8f6b-be82c7178bc5", "user_id": "33333333-3333-3333-3333-333333333302", "is_active": false, "role_code": "ADMIN_GA", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-24T02:47:00.355165+07:00", "scope_type": "ALL_TENANT", "updated_at": "2026-12-25T23:16:56.810243+07:00", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 23:16:56.810243+07
62	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	USER_SCOPE_UPDATED	sys_user_scopes	342311fb-e438-41a8-a67d-22bd61d9f494	{"id": "342311fb-e438-41a8-a67d-22bd61d9f494", "role_id": "faeabdd1-bc57-4f64-9b1f-275cdd5d6b08", "user_id": "33333333-3333-3333-3333-333333333303", "is_active": true, "role_code": "APPROVER", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-24T02:47:00.355165+07:00", "scope_type": "DEPARTMENT", "updated_at": "2026-12-24T02:47:00.355165+07:00", "department_code": "Marketing", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	{"id": "342311fb-e438-41a8-a67d-22bd61d9f494", "role_id": "faeabdd1-bc57-4f64-9b1f-275cdd5d6b08", "user_id": "33333333-3333-3333-3333-333333333303", "is_active": false, "role_code": "APPROVER", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-24T02:47:00.355165+07:00", "scope_type": "DEPARTMENT", "updated_at": "2026-12-25T23:17:01.797308+07:00", "department_code": "Marketing", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 23:17:01.797308+07
63	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	USER_SCOPE_UPDATED	sys_user_scopes	5ddf366a-dae2-4852-a63a-a796d4c84a54	{"id": "5ddf366a-dae2-4852-a63a-a796d4c84a54", "role_id": "ecc6ad77-1eef-4ddf-993c-5ca303bf7980", "user_id": "33333333-3333-3333-3333-333333333305", "is_active": true, "role_code": "USER", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-24T02:47:00.355165+07:00", "scope_type": "DEPARTMENT", "updated_at": "2026-12-24T02:47:00.355165+07:00", "department_code": "Marketing", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	{"id": "5ddf366a-dae2-4852-a63a-a796d4c84a54", "role_id": "ecc6ad77-1eef-4ddf-993c-5ca303bf7980", "user_id": "33333333-3333-3333-3333-333333333305", "is_active": false, "role_code": "USER", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-24T02:47:00.355165+07:00", "scope_type": "DEPARTMENT", "updated_at": "2026-12-25T23:17:13.00481+07:00", "department_code": "Marketing", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 23:17:13.00481+07
64	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	USER_SCOPE_UPDATED	sys_user_scopes	8e54985b-9b4e-49de-b5e5-5a234256b264	{"id": "8e54985b-9b4e-49de-b5e5-5a234256b264", "pool_id": "22222222-2222-2222-2222-222222222201", "role_id": "c044c103-d310-437a-b35e-848af8fe5b4e", "user_id": "33333333-3333-3333-3333-333333333306", "is_active": true, "role_code": "DRIVER", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-24T02:47:00.355165+07:00", "scope_type": "POOL", "updated_at": "2026-12-24T02:47:00.355165+07:00", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	{"id": "8e54985b-9b4e-49de-b5e5-5a234256b264", "pool_id": "22222222-2222-2222-2222-222222222201", "role_id": "c044c103-d310-437a-b35e-848af8fe5b4e", "user_id": "33333333-3333-3333-3333-333333333306", "is_active": false, "role_code": "DRIVER", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-24T02:47:00.355165+07:00", "scope_type": "POOL", "updated_at": "2026-12-25T23:17:18.960814+07:00", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 23:17:18.960814+07
65	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	USER_SCOPE_UPDATED	sys_user_scopes	647a4d9d-3bc9-48b7-ab52-904785d2fcc9	{"id": "647a4d9d-3bc9-48b7-ab52-904785d2fcc9", "pool_id": "22222222-2222-2222-2222-222222222201", "role_id": "dfc8ef5f-2d7d-455a-92fc-ae322ba31382", "user_id": "33333333-3333-3333-3333-333333333304", "is_active": true, "role_code": "SECURITY", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-24T02:47:00.355165+07:00", "scope_type": "POOL", "updated_at": "2026-12-24T02:47:00.355165+07:00", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	{"id": "647a4d9d-3bc9-48b7-ab52-904785d2fcc9", "pool_id": "22222222-2222-2222-2222-222222222201", "role_id": "dfc8ef5f-2d7d-455a-92fc-ae322ba31382", "user_id": "33333333-3333-3333-3333-333333333304", "is_active": false, "role_code": "SECURITY", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-24T02:47:00.355165+07:00", "scope_type": "POOL", "updated_at": "2026-12-25T23:17:28.111977+07:00", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 23:17:28.111977+07
66	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	USER_SCOPE_UPDATED	sys_user_scopes	f0936a2d-df3f-43c6-ae2e-0ae7a4c83a1d	{"id": "f0936a2d-df3f-43c6-ae2e-0ae7a4c83a1d", "role_id": "ecc6ad77-1eef-4ddf-993c-5ca303bf7980", "user_id": "c55216b5-245c-4e59-b21d-6d7dc5f63a69", "is_active": true, "role_code": "USER", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T23:16:37.822089+07:00", "scope_type": "ALL_TENANT", "updated_at": "2026-12-25T23:16:37.822089+07:00", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	{"id": "f0936a2d-df3f-43c6-ae2e-0ae7a4c83a1d", "role_id": "d55fc2e8-10e9-43ea-add5-7cb2e66b8d94", "user_id": "c55216b5-245c-4e59-b21d-6d7dc5f63a69", "is_active": true, "role_code": "SUPER_ADMIN", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T23:16:37.822089+07:00", "scope_type": "ALL_TENANT", "updated_at": "2026-12-25T23:17:49.168319+07:00", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 23:17:49.168319+07
67	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	USER_SCOPE_CREATED	sys_user_scopes	df314745-c1f8-471d-a716-243af09d1699	\N	{"id": "df314745-c1f8-471d-a716-243af09d1699", "role_id": "c044c103-d310-437a-b35e-848af8fe5b4e", "user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "is_active": true, "role_code": "DRIVER", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T23:18:06.907799+07:00", "scope_type": "ALL_TENANT", "updated_at": "2026-12-25T23:18:06.907799+07:00", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 23:18:06.907799+07
68	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	USER_SCOPE_CREATED	sys_user_scopes	e365baf1-61cc-494a-aa0f-fbe16ba7f56e	\N	{"id": "e365baf1-61cc-494a-aa0f-fbe16ba7f56e", "role_id": "c044c103-d310-437a-b35e-848af8fe5b4e", "user_id": "a6f53740-adf3-4717-b71d-8ad705be1fb8", "is_active": true, "role_code": "DRIVER", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T23:18:21.428086+07:00", "scope_type": "ALL_TENANT", "updated_at": "2026-12-25T23:18:21.428086+07:00", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 23:18:21.428086+07
69	11111111-1111-1111-1111-111111111111	USER	5babb254-5f42-4fc0-9d52-92801c9c6f0d	APPROVER	rbac	AUTH_LOGIN	sys_user_sessions	dd0dd65b-a017-4ca9-87be-67465e4422ec	\N	{"device_name": "SmokeTest", "perm_version": 1, "session_type": "WEB"}	\N	::1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	WEB	\N	2026-12-25 23:28:48.608244+07
70	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	USER_PASSWORD_RESET	sys_user_accounts	5babb254-5f42-4fc0-9d52-92801c9c6f0d	\N	{"password": "[REDACTED]", "employee_id": "1.00.0006"}	Admin mengatur ulang password pengguna	::1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	WEB	\N	2026-12-25 23:28:48.747011+07
71	11111111-1111-1111-1111-111111111111	USER	5babb254-5f42-4fc0-9d52-92801c9c6f0d	APPROVER	rbac	AUTH_LOGIN	sys_user_sessions	6ec0a3fd-df18-496b-adae-c1447a1d0b79	\N	{"device_name": "WEB Client", "perm_version": 2, "session_type": "WEB"}	\N	::1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	WEB	\N	2026-12-25 23:28:48.764288+07
72	11111111-1111-1111-1111-111111111111	USER	5babb254-5f42-4fc0-9d52-92801c9c6f0d	APPROVER	rbac	AUTH_PASSWORD_CHANGED	sys_user_accounts	5babb254-5f42-4fc0-9d52-92801c9c6f0d	\N	{"password": "[REDACTED]"}	Pengguna mengganti password sendiri	::1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	WEB	\N	2026-12-25 23:28:48.785681+07
73	11111111-1111-1111-1111-111111111111	USER	5babb254-5f42-4fc0-9d52-92801c9c6f0d	APPROVER	rbac	AUTH_LOGIN	sys_user_sessions	914f637a-3d95-4cd9-8fb4-fdcfe47bab63	\N	{"device_name": "Pool Station Web Console", "perm_version": 3, "session_type": "WEB"}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 23:37:00.107502+07
74	11111111-1111-1111-1111-111111111111	USER	5babb254-5f42-4fc0-9d52-92801c9c6f0d	APPROVER	rbac	AUTH_LOGOUT	sys_user_sessions	914f637a-3d95-4cd9-8fb4-fdcfe47bab63	\N	{"id": "914f637a-3d95-4cd9-8fb4-fdcfe47bab63", "user_id": "5babb254-5f42-4fc0-9d52-92801c9c6f0d", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T23:37:00.107502+07:00", "expires_at": "2027-01-01T23:37:00.129488+07:00", "ip_address": "::1", "revoked_at": "2026-12-25T23:39:04.827634+07:00", "user_agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36", "device_name": "Pool Station Web Console", "last_used_at": "2026-12-25T23:37:00.107502+07:00", "session_type": "WEB", "allowed_scopes": [], "revoked_reason": "User logout", "token_family_id": "[REDACTED]"}	User logout	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 23:39:04.827634+07
75	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	AUTH_LOGIN	sys_user_sessions	5cc1bd2c-d6db-48d3-943e-178d6c00f076	\N	{"device_name": "Pool Station Web Console", "perm_version": 2, "session_type": "WEB"}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-25 23:39:17.397123+07
76	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	booking	DOCUMENT_PRINTED	bkg_bookings	8dec85ec-527a-40a6-883a-147d20d18f9d	\N	{"doc_type": "SURAT_JALAN", "booking_code": "BKG-20270101-2D28F3", "document_number": "SJ/SYGMA/BKG-20270101-2D28F3", "printed_by_role": "SUPER_ADMIN"}	Cetak SURAT_JALAN (SJ/SYGMA/BKG-20270101-2D28F3)	127.0.0.1	Dart/3.14 (dart:io)	MOBILE	\N	2026-12-25 23:52:37.619391+07
77	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	AUTH_LOGOUT	sys_user_sessions	5cc1bd2c-d6db-48d3-943e-178d6c00f076	\N	{"id": "5cc1bd2c-d6db-48d3-943e-178d6c00f076", "user_id": "33333333-3333-3333-3333-333333333301", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T23:39:17.397123+07:00", "expires_at": "2027-01-01T23:39:17.400211+07:00", "ip_address": "::1", "revoked_at": "2026-12-26T00:00:14.576583+07:00", "user_agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36", "device_name": "Pool Station Web Console", "last_used_at": "2026-12-25T23:39:17.397123+07:00", "session_type": "WEB", "allowed_scopes": [], "revoked_reason": "User logout", "token_family_id": "[REDACTED]"}	User logout	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 00:00:14.576583+07
78	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	AUTH_LOGIN	sys_user_sessions	cf1cb737-91a7-47a7-9149-bef7df23910d	\N	{"device_name": "Pool Station Web Console", "perm_version": 2, "session_type": "WEB"}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 00:00:36.147857+07
79	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	AUTH_LOGOUT	sys_user_sessions	cf1cb737-91a7-47a7-9149-bef7df23910d	\N	{"id": "cf1cb737-91a7-47a7-9149-bef7df23910d", "user_id": "33333333-3333-3333-3333-333333333301", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T00:00:36.147857+07:00", "expires_at": "2027-01-02T00:00:36.157301+07:00", "ip_address": "::1", "revoked_at": "2026-12-26T00:00:43.233544+07:00", "user_agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36", "device_name": "Pool Station Web Console", "last_used_at": "2026-12-26T00:00:36.147857+07:00", "session_type": "WEB", "allowed_scopes": [], "revoked_reason": "User logout", "token_family_id": "[REDACTED]"}	User logout	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 00:00:43.233544+07
80	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	AUTH_LOGIN	sys_user_sessions	e7f31eeb-5360-40b3-bd7c-d99669250543	\N	{"device_name": "Pool Station Web Console", "perm_version": 2, "session_type": "WEB"}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 00:14:18.606575+07
81	11111111-1111-1111-1111-111111111111	USER	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	rbac	AUTH_LOGIN	sys_user_sessions	ff9f5719-482c-4394-9063-4c511b754844	\N	{"device_name": "Pool Station Flutter Mobile", "perm_version": 2, "session_type": "MOBILE"}	\N	192.168.1.12	Dart/3.14 (dart:io)	MOBILE	\N	2026-12-26 00:26:22.60745+07
82	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	booking	DOCUMENT_PRINTED	bkg_bookings	8dec85ec-527a-40a6-883a-147d20d18f9d	\N	{"doc_type": "SURAT_JALAN", "booking_code": "BKG-20270101-2D28F3", "document_number": "SJ/SYGMA/BKG-20270101-2D28F3", "printed_by_role": "SUPER_ADMIN"}	Cetak SURAT_JALAN (SJ/SYGMA/BKG-20270101-2D28F3)	192.168.1.12	Dart/3.14 (dart:io)	MOBILE	\N	2026-12-26 00:30:22.129925+07
83	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333306	DRIVER	DRIVER	DRIVER_TASK_CONFIRMED	ops_driver_acknowledgements	a1b3bd34-1965-43d9-bad8-314f464c9cc1	\N	{"task_code": "DRV-20261231-9B210D", "task_kind": "DRIVER_ASSIGNMENT", "ack_status": "CONFIRMED", "confirmed_at": "2026-12-26T00:31:15.242811+07:00", "driver_user_id": "33333333-3333-3333-3333-333333333306"}	Supir mengonfirmasi telah menerima penugasan	\N	\N	MOBILE	\N	2026-12-26 00:31:15.242811+07
84	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333306	DRIVER	bkg	DRIVER_ASSIGNMENT_STATUS_UPDATED	bkg_driver_assignments	a1b3bd34-1965-43d9-bad8-314f464c9cc1	{"id": "a1b3bd34-1965-43d9-bad8-314f464c9cc1", "status": "SCHEDULED", "end_time": "2027-01-01T18:00:00+07:00", "driver_id": "44444444-4444-4444-4444-444444444401", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:04:41.576805+07:00", "start_time": "2026-12-31T21:00:00+07:00", "updated_at": "2026-12-25T21:04:41.576805+07:00", "assigned_by": "33333333-3333-3333-3333-333333333301", "destination": "Kodangan", "driver_name": "Asep Supriatna", "requester_id": "5b030c67-6653-4ae7-8767-90a9f87b436b", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2026-12-31 21:00:00+07\\",\\"2027-01-01 18:30:00+07\\")", "driver_ack_at": "2026-12-26T00:31:15.242811+07:00", "driver_user_id": "33333333-3333-3333-3333-333333333306", "requester_name": "A Jodi Edi", "assignment_code": "DRV-20261231-9B210D", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Rana Admin", "driver_ack_status": "CONFIRMED", "driver_employee_id": "EMP-0006", "requester_department": "Production"}	{"id": "a1b3bd34-1965-43d9-bad8-314f464c9cc1", "status": "IN_PROGRESS", "end_time": "2027-01-01T18:00:00+07:00", "driver_id": "44444444-4444-4444-4444-444444444401", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:04:41.576805+07:00", "start_time": "2026-12-31T21:00:00+07:00", "updated_at": "2026-12-26T00:32:50.014611+07:00", "assigned_by": "33333333-3333-3333-3333-333333333301", "destination": "Kodangan", "driver_name": "Asep Supriatna", "requester_id": "5b030c67-6653-4ae7-8767-90a9f87b436b", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2026-12-31 21:00:00+07\\",\\"2027-01-01 18:30:00+07\\")", "driver_ack_at": "2026-12-26T00:31:15.242811+07:00", "driver_user_id": "33333333-3333-3333-3333-333333333306", "requester_name": "A Jodi Edi", "assignment_code": "DRV-20261231-9B210D", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Rana Admin", "driver_ack_status": "CONFIRMED", "driver_employee_id": "EMP-0006", "requester_department": "Production"}	Status penugasan supir diubah: SCHEDULED -> IN_PROGRESS	192.168.1.12	Dart/3.14 (dart:io)	MOBILE	\N	2026-12-26 00:32:50.014611+07
85	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333306	DRIVER	bkg	DRIVER_ASSIGNMENT_STATUS_UPDATED	bkg_driver_assignments	a1b3bd34-1965-43d9-bad8-314f464c9cc1	{"id": "a1b3bd34-1965-43d9-bad8-314f464c9cc1", "status": "IN_PROGRESS", "end_time": "2027-01-01T18:00:00+07:00", "driver_id": "44444444-4444-4444-4444-444444444401", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:04:41.576805+07:00", "start_time": "2026-12-31T21:00:00+07:00", "updated_at": "2026-12-26T00:32:50.014611+07:00", "assigned_by": "33333333-3333-3333-3333-333333333301", "destination": "Kodangan", "driver_name": "Asep Supriatna", "requester_id": "5b030c67-6653-4ae7-8767-90a9f87b436b", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2026-12-31 21:00:00+07\\",\\"2027-01-01 18:30:00+07\\")", "driver_ack_at": "2026-12-26T00:31:15.242811+07:00", "driver_user_id": "33333333-3333-3333-3333-333333333306", "requester_name": "A Jodi Edi", "assignment_code": "DRV-20261231-9B210D", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Rana Admin", "driver_ack_status": "CONFIRMED", "driver_employee_id": "EMP-0006", "requester_department": "Production"}	{"id": "a1b3bd34-1965-43d9-bad8-314f464c9cc1", "status": "COMPLETED", "end_time": "2027-01-01T18:00:00+07:00", "driver_id": "44444444-4444-4444-4444-444444444401", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:04:41.576805+07:00", "start_time": "2026-12-31T21:00:00+07:00", "updated_at": "2026-12-26T00:33:00.429663+07:00", "assigned_by": "33333333-3333-3333-3333-333333333301", "destination": "Kodangan", "driver_name": "Asep Supriatna", "requester_id": "5b030c67-6653-4ae7-8767-90a9f87b436b", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2026-12-31 21:00:00+07\\",\\"2027-01-01 18:30:00+07\\")", "driver_ack_at": "2026-12-26T00:31:15.242811+07:00", "driver_user_id": "33333333-3333-3333-3333-333333333306", "requester_name": "A Jodi Edi", "assignment_code": "DRV-20261231-9B210D", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Rana Admin", "driver_ack_status": "CONFIRMED", "driver_employee_id": "EMP-0006", "requester_department": "Production"}	Status penugasan supir diubah: IN_PROGRESS -> COMPLETED	192.168.1.12	Dart/3.14 (dart:io)	MOBILE	\N	2026-12-26 00:33:00.429663+07
86	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	BOOKING_REJECTED	bkg_bookings	966d38b1-de8b-49eb-9eeb-aa6f4b44aded	{"id": "966d38b1-de8b-49eb-9eeb-aa6f4b44aded", "notes": "Optimasi area kerja", "status": "PENDING_APPROVAL", "end_time": "2027-01-16T23:30:00+07:00", "approvals": [{"id": "2453c3e8-a762-47f2-9038-43ae2e489697", "decision": "PENDING", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "966d38b1-de8b-49eb-9eeb-aa6f4b44aded", "created_at": "2026-12-25T21:58:06.062179+07:00", "sla_due_at": "2026-12-26T01:58:06.075081+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}], "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:58:06.062179+07:00", "start_time": "2027-01-11T22:00:00+07:00", "updated_at": "2026-12-25T21:58:06.062179+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666602", "destination": "KAWANE", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20270111-CBEBD1", "is_emergency": false, "pending_step": {"id": "2453c3e8-a762-47f2-9038-43ae2e489697", "decision": "PENDING", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "966d38b1-de8b-49eb-9eeb-aa6f4b44aded", "created_at": "2026-12-25T21:58:06.062179+07:00", "sla_due_at": "2026-12-26T01:58:06.075081+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2027-01-11 22:00:00+07\\",\\"2027-01-17 00:00:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 6, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "internal_driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "overtime_synced_to_hris": false}	{"id": "966d38b1-de8b-49eb-9eeb-aa6f4b44aded", "notes": "Optimasi area kerja", "status": "REJECTED", "end_time": "2027-01-16T23:30:00+07:00", "approvals": [{"id": "2453c3e8-a762-47f2-9038-43ae2e489697", "decision": "REJECTED", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "966d38b1-de8b-49eb-9eeb-aa6f4b44aded", "created_at": "2026-12-25T21:58:06.062179+07:00", "decided_at": "2026-12-26T00:34:07.863234+07:00", "sla_due_at": "2026-12-26T01:58:06.075081+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}], "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:58:06.062179+07:00", "start_time": "2027-01-11T22:00:00+07:00", "updated_at": "2026-12-26T00:34:07.863234+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666602", "destination": "KAWANE", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20270111-CBEBD1", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2027-01-11 22:00:00+07\\",\\"2027-01-17 00:00:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 6, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "internal_driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "overtime_synced_to_hris": false}	\N	192.168.1.12	Dart/3.14 (dart:io)	MOBILE	\N	2026-12-26 00:34:07.863234+07
106	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	USER_SCOPE_DELETED	sys_user_scopes	8e54985b-9b4e-49de-b5e5-5a234256b264	{"id": "8e54985b-9b4e-49de-b5e5-5a234256b264", "pool_id": "22222222-2222-2222-2222-222222222201", "role_id": "c044c103-d310-437a-b35e-848af8fe5b4e", "user_id": "33333333-3333-3333-3333-333333333306", "is_active": false, "role_code": "DRIVER", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-24T02:47:00.355165+07:00", "scope_type": "POOL", "updated_at": "2026-12-25T23:17:18.960814+07:00", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	\N	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 01:00:15.162102+07
87	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	BOOKING_REJECTED	bkg_bookings	54200eb3-0d3d-487a-aa5f-310c2ee317fe	{"id": "54200eb3-0d3d-487a-aa5f-310c2ee317fe", "notes": "KELUARGA", "status": "PENDING_APPROVAL", "end_time": "2027-01-13T23:30:00+07:00", "approvals": [{"id": "9f130b06-3656-4ee3-bc7b-691dbeb924ce", "decision": "PENDING", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "54200eb3-0d3d-487a-aa5f-310c2ee317fe", "created_at": "2026-12-25T22:02:32.021998+07:00", "sla_due_at": "2026-12-26T02:02:32.043101+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}], "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T22:02:32.021998+07:00", "start_time": "2027-01-11T22:00:00+07:00", "updated_at": "2026-12-25T22:02:32.021998+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "GARUT", "driver_mode": "SELF", "is_overtime": false, "booking_code": "BKG-20270111-A5D960", "is_emergency": false, "pending_step": {"id": "9f130b06-3656-4ee3-bc7b-691dbeb924ce", "decision": "PENDING", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "54200eb3-0d3d-487a-aa5f-310c2ee317fe", "created_at": "2026-12-25T22:02:32.021998+07:00", "sla_due_at": "2026-12-26T02:02:32.043101+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "PRIBADI", "blocked_range": "[\\"2027-01-11 22:00:00+07\\",\\"2027-01-14 00:00:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 6, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "overtime_synced_to_hris": false}	{"id": "54200eb3-0d3d-487a-aa5f-310c2ee317fe", "notes": "KELUARGA", "status": "REJECTED", "end_time": "2027-01-13T23:30:00+07:00", "approvals": [{"id": "9f130b06-3656-4ee3-bc7b-691dbeb924ce", "decision": "REJECTED", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "54200eb3-0d3d-487a-aa5f-310c2ee317fe", "created_at": "2026-12-25T22:02:32.021998+07:00", "decided_at": "2026-12-26T00:34:11.422049+07:00", "sla_due_at": "2026-12-26T02:02:32.043101+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}], "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T22:02:32.021998+07:00", "start_time": "2027-01-11T22:00:00+07:00", "updated_at": "2026-12-26T00:34:11.422049+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666601", "destination": "GARUT", "driver_mode": "SELF", "is_overtime": false, "booking_code": "BKG-20270111-A5D960", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "PRIBADI", "blocked_range": "[\\"2027-01-11 22:00:00+07\\",\\"2027-01-14 00:00:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 6, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "overtime_synced_to_hris": false}	\N	192.168.1.12	Dart/3.14 (dart:io)	MOBILE	\N	2026-12-26 00:34:11.422049+07
88	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333306	DRIVER	rbac	AUTH_LOGIN	sys_user_sessions	c9aebfb2-a63f-453e-b79b-0928820876ab	\N	{"device_name": "MOBILE Client", "perm_version": 3, "session_type": "MOBILE"}	\N	127.0.0.1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	MOBILE	\N	2026-12-26 00:35:49.112853+07
89	11111111-1111-1111-1111-111111111111	USER	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	rbac	AUTH_LOGOUT	sys_user_sessions	ff9f5719-482c-4394-9063-4c511b754844	\N	{"id": "ff9f5719-482c-4394-9063-4c511b754844", "user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T00:26:22.60745+07:00", "expires_at": "2027-01-02T00:26:22.616856+07:00", "ip_address": "192.168.1.12", "revoked_at": "2026-12-26T00:38:50.559312+07:00", "user_agent": "Dart/3.14 (dart:io)", "device_name": "Pool Station Flutter Mobile", "last_used_at": "2026-12-26T00:26:22.60745+07:00", "session_type": "MOBILE", "allowed_scopes": [], "revoked_reason": "User logout", "token_family_id": "[REDACTED]"}	User logout	127.0.0.1	Dart/3.14 (dart:io)	MOBILE	\N	2026-12-26 00:38:50.559312+07
90	11111111-1111-1111-1111-111111111111	USER	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	rbac	AUTH_LOGIN	sys_user_sessions	ee956007-72f2-4180-bbf7-d8fb0ca9b12a	\N	{"device_name": "Pool Station Flutter Mobile", "perm_version": 2, "session_type": "MOBILE"}	\N	127.0.0.1	Dart/3.14 (dart:io)	MOBILE	\N	2026-12-26 00:39:12.183381+07
91	11111111-1111-1111-1111-111111111111	USER	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	rbac	AUTH_LOGIN	sys_user_sessions	49375377-8620-447a-921c-54576b92358b	\N	{"device_name": "Pool Station Flutter Mobile", "perm_version": 2, "session_type": "MOBILE"}	\N	192.168.1.12	Dart/3.14 (dart:io)	MOBILE	\N	2026-12-26 00:42:02.472007+07
92	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	USER_SCOPE_DELETED	sys_user_scopes	e365baf1-61cc-494a-aa0f-fbe16ba7f56e	{"id": "e365baf1-61cc-494a-aa0f-fbe16ba7f56e", "role_id": "c044c103-d310-437a-b35e-848af8fe5b4e", "user_id": "a6f53740-adf3-4717-b71d-8ad705be1fb8", "is_active": true, "role_code": "DRIVER", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T23:18:21.428086+07:00", "scope_type": "ALL_TENANT", "updated_at": "2026-12-25T23:18:21.428086+07:00", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	\N	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 00:42:27.923008+07
93	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	USER_SCOPE_DELETED	sys_user_scopes	df314745-c1f8-471d-a716-243af09d1699	{"id": "df314745-c1f8-471d-a716-243af09d1699", "role_id": "c044c103-d310-437a-b35e-848af8fe5b4e", "user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "is_active": true, "role_code": "DRIVER", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T23:18:06.907799+07:00", "scope_type": "ALL_TENANT", "updated_at": "2026-12-25T23:18:06.907799+07:00", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	\N	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 00:42:29.977897+07
94	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	USER_SCOPE_CREATED	sys_user_scopes	07d3218d-2063-4d83-b3eb-259880f394f2	\N	{"id": "07d3218d-2063-4d83-b3eb-259880f394f2", "role_id": "c044c103-d310-437a-b35e-848af8fe5b4e", "user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "is_active": true, "role_code": "DRIVER", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T00:42:53.924279+07:00", "scope_type": "ALL_TENANT", "updated_at": "2026-12-26T00:42:53.924279+07:00", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 00:42:53.924279+07
95	11111111-1111-1111-1111-111111111111	USER	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	rbac	AUTH_LOGIN	sys_user_sessions	5ecdd12b-be9c-4d7a-b898-5ac145622697	\N	{"device_name": "Pool Station Flutter Mobile", "perm_version": 4, "session_type": "MOBILE"}	\N	192.168.1.12	Dart/3.14 (dart:io)	MOBILE	\N	2026-12-26 00:43:29.209533+07
96	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	AUTH_LOGOUT	sys_user_sessions	e7f31eeb-5360-40b3-bd7c-d99669250543	\N	{"id": "e7f31eeb-5360-40b3-bd7c-d99669250543", "user_id": "33333333-3333-3333-3333-333333333301", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T00:14:18.606575+07:00", "expires_at": "2027-01-02T00:14:18.612169+07:00", "ip_address": "::1", "revoked_at": "2026-12-26T00:46:35.796613+07:00", "user_agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36", "device_name": "Pool Station Web Console", "last_used_at": "2026-12-26T00:14:18.606575+07:00", "session_type": "WEB", "allowed_scopes": [], "revoked_reason": "User logout", "token_family_id": "[REDACTED]"}	User logout	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 00:46:35.796613+07
97	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	AUTH_LOGIN	sys_user_sessions	f166dc22-8135-426b-91f6-90367c4e5b85	\N	{"device_name": "Pool Station Web Console", "perm_version": 2, "session_type": "WEB"}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 00:49:21.128495+07
98	11111111-1111-1111-1111-111111111111	USER	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	rbac	AUTH_LOGIN	sys_user_sessions	de431e40-2346-49d6-8e9f-33ca7c1f8e86	\N	{"device_name": "MOBILE Client", "perm_version": 4, "session_type": "MOBILE"}	\N	127.0.0.1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	MOBILE	\N	2026-12-26 00:50:30.060698+07
99	11111111-1111-1111-1111-111111111111	USER	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	rbac	AUTH_LOGIN	sys_user_sessions	221297d9-c93e-4605-8b83-28a5ea9e78fb	\N	{"device_name": "MOBILE Client", "perm_version": 4, "session_type": "MOBILE"}	\N	127.0.0.1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	MOBILE	\N	2026-12-26 00:54:59.996129+07
100	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	AUTH_LOGOUT	sys_user_sessions	f166dc22-8135-426b-91f6-90367c4e5b85	\N	{"id": "f166dc22-8135-426b-91f6-90367c4e5b85", "user_id": "33333333-3333-3333-3333-333333333301", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T00:49:21.128495+07:00", "expires_at": "2027-01-02T00:49:21.133776+07:00", "ip_address": "::1", "revoked_at": "2026-12-26T00:59:10.706868+07:00", "user_agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36", "device_name": "Pool Station Web Console", "last_used_at": "2026-12-26T00:49:21.128495+07:00", "session_type": "WEB", "allowed_scopes": [], "revoked_reason": "User logout", "token_family_id": "[REDACTED]"}	User logout	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 00:59:10.706868+07
101	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	AUTH_LOGIN	sys_user_sessions	11808d12-b334-4b0f-a415-4f0b84b229e5	\N	{"device_name": "Pool Station Web Console", "perm_version": 2, "session_type": "WEB"}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 00:59:14.895092+07
102	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	USER_SCOPE_UPDATED	sys_user_scopes	07d3218d-2063-4d83-b3eb-259880f394f2	{"id": "07d3218d-2063-4d83-b3eb-259880f394f2", "role_id": "c044c103-d310-437a-b35e-848af8fe5b4e", "user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "is_active": true, "role_code": "DRIVER", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T00:42:53.924279+07:00", "scope_type": "ALL_TENANT", "updated_at": "2026-12-26T00:42:53.924279+07:00", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	{"id": "07d3218d-2063-4d83-b3eb-259880f394f2", "role_id": "c044c103-d310-437a-b35e-848af8fe5b4e", "user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "is_active": true, "role_code": "DRIVER", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T00:42:53.924279+07:00", "scope_type": "ALL_TENANT", "updated_at": "2026-12-26T00:59:37.598443+07:00", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 00:59:37.598443+07
103	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	USER_SCOPE_DELETED	sys_user_scopes	342311fb-e438-41a8-a67d-22bd61d9f494	{"id": "342311fb-e438-41a8-a67d-22bd61d9f494", "role_id": "faeabdd1-bc57-4f64-9b1f-275cdd5d6b08", "user_id": "33333333-3333-3333-3333-333333333303", "is_active": false, "role_code": "APPROVER", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-24T02:47:00.355165+07:00", "scope_type": "DEPARTMENT", "updated_at": "2026-12-25T23:17:01.797308+07:00", "department_code": "Marketing", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	\N	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 00:59:56.725917+07
104	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	USER_SCOPE_DELETED	sys_user_scopes	647a4d9d-3bc9-48b7-ab52-904785d2fcc9	{"id": "647a4d9d-3bc9-48b7-ab52-904785d2fcc9", "pool_id": "22222222-2222-2222-2222-222222222201", "role_id": "dfc8ef5f-2d7d-455a-92fc-ae322ba31382", "user_id": "33333333-3333-3333-3333-333333333304", "is_active": false, "role_code": "SECURITY", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-24T02:47:00.355165+07:00", "scope_type": "POOL", "updated_at": "2026-12-25T23:17:28.111977+07:00", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	\N	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 01:00:01.331989+07
110	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	USER_SCOPE_UPDATED	sys_user_scopes	f0936a2d-df3f-43c6-ae2e-0ae7a4c83a1d	{"id": "f0936a2d-df3f-43c6-ae2e-0ae7a4c83a1d", "role_id": "d55fc2e8-10e9-43ea-add5-7cb2e66b8d94", "user_id": "c55216b5-245c-4e59-b21d-6d7dc5f63a69", "is_active": true, "role_code": "SUPER_ADMIN", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T23:16:37.822089+07:00", "scope_type": "ALL_TENANT", "updated_at": "2026-12-25T23:17:49.168319+07:00", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	{"id": "f0936a2d-df3f-43c6-ae2e-0ae7a4c83a1d", "role_id": "d55fc2e8-10e9-43ea-add5-7cb2e66b8d94", "user_id": "c55216b5-245c-4e59-b21d-6d7dc5f63a69", "is_active": true, "role_code": "SUPER_ADMIN", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T23:16:37.822089+07:00", "scope_type": "ALL_TENANT", "updated_at": "2026-12-26T01:00:28.082261+07:00", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 01:00:28.082261+07
108	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	USER_SCOPE_UPDATED	sys_user_scopes	aa715f6d-7c40-4278-9916-f88615b71b69	{"id": "aa715f6d-7c40-4278-9916-f88615b71b69", "role_id": "d55fc2e8-10e9-43ea-add5-7cb2e66b8d94", "user_id": "33333333-3333-3333-3333-333333333301", "is_active": true, "role_code": "SUPER_ADMIN", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-24T02:47:00.355165+07:00", "scope_type": "ALL_TENANT", "updated_at": "2026-12-24T02:47:00.355165+07:00", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	{"id": "aa715f6d-7c40-4278-9916-f88615b71b69", "role_id": "d55fc2e8-10e9-43ea-add5-7cb2e66b8d94", "user_id": "33333333-3333-3333-3333-333333333301", "is_active": true, "role_code": "SUPER_ADMIN", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-24T02:47:00.355165+07:00", "scope_type": "ALL_TENANT", "updated_at": "2026-12-26T01:00:21.005508+07:00", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 01:00:21.005508+07
109	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	AUTH_LOGIN	sys_user_sessions	66b52ab4-df24-4d14-b547-83923818bb41	\N	{"device_name": "Pool Station Web Console", "perm_version": 3, "session_type": "WEB"}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 01:00:23.29261+07
111	11111111-1111-1111-1111-111111111111	USER	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	rbac	AUTH_LOGIN	sys_user_sessions	bbd02a24-8453-44d7-91f7-66b9128b7a42	\N	{"device_name": "Pool Station Flutter Mobile", "perm_version": 5, "session_type": "MOBILE"}	\N	127.0.0.1	Dart/3.14 (dart:io)	MOBILE	\N	2026-12-26 01:01:58.656886+07
112	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	DRIVER_ASSIGNMENT_CREATED	bkg_driver_assignments	cbe366f5-431e-40aa-a95a-ef712632a537	\N	{"id": "cbe366f5-431e-40aa-a95a-ef712632a537", "notes": "LOrem Ipsum", "status": "SCHEDULED", "end_time": "2026-12-29T17:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T01:03:42.586655+07:00", "start_time": "2026-12-28T08:00:00+07:00", "updated_at": "2026-12-26T01:03:42.586655+07:00", "assigned_by": "33333333-3333-3333-3333-333333333301", "destination": "SOlo", "driver_name": "Enjang Mida mida", "requester_id": "39fcc1f7-cdc7-4a51-a71b-6a5c2d651bbe", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2026-12-28 08:00:00+07\\",\\"2026-12-29 17:30:00+07\\")", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "Budi Santoso Budi", "assignment_code": "DRV-20261228-23A94A", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Rana Admin", "driver_ack_status": "PENDING", "driver_employee_id": "1.05.0028", "requester_department": "Production"}	Penugasan supir terpisah (Mobil Pribadi Direksi) untuk Budi Santoso Budi — SOlo	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 01:03:42.586655+07
113	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	DRIVER_ASSIGNMENT_CREATED	bkg_driver_assignments	492ed170-0ac0-4143-93d9-682994e994fc	\N	{"id": "492ed170-0ac0-4143-93d9-682994e994fc", "notes": "3edtet", "status": "SCHEDULED", "end_time": "2026-12-31T17:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T01:04:50.941044+07:00", "start_time": "2026-12-30T08:00:00+07:00", "updated_at": "2026-12-26T01:04:50.941044+07:00", "assigned_by": "33333333-3333-3333-3333-333333333301", "destination": "aaa", "driver_name": "Enjang Mida mida", "requester_id": "7051ff2f-e943-4368-8115-1e26c46f0e94", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2026-12-30 08:00:00+07\\",\\"2026-12-31 17:30:00+07\\")", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "Agus Sunarya Agus", "assignment_code": "DRV-20261230-1EDD4C", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Rana Admin", "driver_ack_status": "PENDING", "driver_employee_id": "1.05.0028", "requester_department": "Production"}	Penugasan supir terpisah (Mobil Pribadi Direksi) untuk Agus Sunarya Agus — aaa	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 01:04:50.941044+07
114	11111111-1111-1111-1111-111111111111	USER	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	bkg	DRIVER_ASSIGNMENT_STATUS_UPDATED	bkg_driver_assignments	492ed170-0ac0-4143-93d9-682994e994fc	{"id": "492ed170-0ac0-4143-93d9-682994e994fc", "notes": "3edtet", "status": "SCHEDULED", "end_time": "2026-12-31T17:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T01:04:50.941044+07:00", "start_time": "2026-12-30T08:00:00+07:00", "updated_at": "2026-12-26T01:04:50.941044+07:00", "assigned_by": "33333333-3333-3333-3333-333333333301", "destination": "aaa", "driver_name": "Enjang Mida mida", "requester_id": "7051ff2f-e943-4368-8115-1e26c46f0e94", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2026-12-30 08:00:00+07\\",\\"2026-12-31 17:30:00+07\\")", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "Agus Sunarya Agus", "assignment_code": "DRV-20261230-1EDD4C", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Rana Admin", "driver_ack_status": "PENDING", "driver_employee_id": "1.05.0028", "requester_department": "Production"}	{"id": "492ed170-0ac0-4143-93d9-682994e994fc", "notes": "3edtet", "status": "IN_PROGRESS", "end_time": "2026-12-31T17:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T01:04:50.941044+07:00", "start_time": "2026-12-30T08:00:00+07:00", "updated_at": "2026-12-26T01:06:21.973325+07:00", "assigned_by": "33333333-3333-3333-3333-333333333301", "destination": "aaa", "driver_name": "Enjang Mida mida", "requester_id": "7051ff2f-e943-4368-8115-1e26c46f0e94", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2026-12-30 08:00:00+07\\",\\"2026-12-31 17:30:00+07\\")", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "Agus Sunarya Agus", "assignment_code": "DRV-20261230-1EDD4C", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Rana Admin", "driver_ack_status": "PENDING", "driver_employee_id": "1.05.0028", "requester_department": "Production"}	Status penugasan supir diubah: SCHEDULED -> IN_PROGRESS	127.0.0.1	Dart/3.14 (dart:io)	MOBILE	\N	2026-12-26 01:06:21.973325+07
115	11111111-1111-1111-1111-111111111111	USER	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	bkg	DRIVER_ASSIGNMENT_STATUS_UPDATED	bkg_driver_assignments	492ed170-0ac0-4143-93d9-682994e994fc	{"id": "492ed170-0ac0-4143-93d9-682994e994fc", "notes": "3edtet", "status": "IN_PROGRESS", "end_time": "2026-12-31T17:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T01:04:50.941044+07:00", "start_time": "2026-12-30T08:00:00+07:00", "updated_at": "2026-12-26T01:06:21.973325+07:00", "assigned_by": "33333333-3333-3333-3333-333333333301", "destination": "aaa", "driver_name": "Enjang Mida mida", "requester_id": "7051ff2f-e943-4368-8115-1e26c46f0e94", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2026-12-30 08:00:00+07\\",\\"2026-12-31 17:30:00+07\\")", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "Agus Sunarya Agus", "assignment_code": "DRV-20261230-1EDD4C", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Rana Admin", "driver_ack_status": "PENDING", "driver_employee_id": "1.05.0028", "requester_department": "Production"}	{"id": "492ed170-0ac0-4143-93d9-682994e994fc", "notes": "3edtet", "status": "COMPLETED", "end_time": "2026-12-31T17:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T01:04:50.941044+07:00", "start_time": "2026-12-30T08:00:00+07:00", "updated_at": "2026-12-26T01:06:26.03248+07:00", "assigned_by": "33333333-3333-3333-3333-333333333301", "destination": "aaa", "driver_name": "Enjang Mida mida", "requester_id": "7051ff2f-e943-4368-8115-1e26c46f0e94", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2026-12-30 08:00:00+07\\",\\"2026-12-31 17:30:00+07\\")", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "Agus Sunarya Agus", "assignment_code": "DRV-20261230-1EDD4C", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Rana Admin", "driver_ack_status": "PENDING", "driver_employee_id": "1.05.0028", "requester_department": "Production"}	Status penugasan supir diubah: IN_PROGRESS -> COMPLETED	127.0.0.1	Dart/3.14 (dart:io)	MOBILE	\N	2026-12-26 01:06:26.03248+07
116	11111111-1111-1111-1111-111111111111	USER	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	DRIVER	DRIVER_TASK_CONFIRMED	ops_driver_acknowledgements	cbe366f5-431e-40aa-a95a-ef712632a537	\N	{"task_code": "DRV-20261228-23A94A", "task_kind": "DRIVER_ASSIGNMENT", "ack_status": "CONFIRMED", "confirmed_at": "2026-12-26T01:07:10.237059+07:00", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068"}	Supir mengonfirmasi telah menerima penugasan	\N	\N	MOBILE	\N	2026-12-26 01:07:10.237059+07
120	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	asset	ASSET_ERP_SYNCED	ast_assets	11111111-1111-1111-1111-111111111111	\N	{"created": 1, "updated": 0, "asset_ids": ["d8280766-52ff-43cb-ae0a-80529e36c5a5"], "processed": 1}	Sinkronisasi 1 aset ERP (baru=1, update=0)	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 01:16:21.857809+07
117	11111111-1111-1111-1111-111111111111	USER	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	bkg	DRIVER_ASSIGNMENT_STATUS_UPDATED	bkg_driver_assignments	cbe366f5-431e-40aa-a95a-ef712632a537	{"id": "cbe366f5-431e-40aa-a95a-ef712632a537", "notes": "LOrem Ipsum", "status": "SCHEDULED", "end_time": "2026-12-29T17:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T01:03:42.586655+07:00", "start_time": "2026-12-28T08:00:00+07:00", "updated_at": "2026-12-26T01:03:42.586655+07:00", "assigned_by": "33333333-3333-3333-3333-333333333301", "destination": "SOlo", "driver_name": "Enjang Mida mida", "requester_id": "39fcc1f7-cdc7-4a51-a71b-6a5c2d651bbe", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2026-12-28 08:00:00+07\\",\\"2026-12-29 17:30:00+07\\")", "driver_ack_at": "2026-12-26T01:07:10.237059+07:00", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "Budi Santoso Budi", "assignment_code": "DRV-20261228-23A94A", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Rana Admin", "driver_ack_status": "CONFIRMED", "driver_employee_id": "1.05.0028", "requester_department": "Production"}	{"id": "cbe366f5-431e-40aa-a95a-ef712632a537", "notes": "LOrem Ipsum", "status": "IN_PROGRESS", "end_time": "2026-12-29T17:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T01:03:42.586655+07:00", "start_time": "2026-12-28T08:00:00+07:00", "updated_at": "2026-12-26T01:07:13.846352+07:00", "assigned_by": "33333333-3333-3333-3333-333333333301", "destination": "SOlo", "driver_name": "Enjang Mida mida", "requester_id": "39fcc1f7-cdc7-4a51-a71b-6a5c2d651bbe", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2026-12-28 08:00:00+07\\",\\"2026-12-29 17:30:00+07\\")", "driver_ack_at": "2026-12-26T01:07:10.237059+07:00", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "Budi Santoso Budi", "assignment_code": "DRV-20261228-23A94A", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Rana Admin", "driver_ack_status": "CONFIRMED", "driver_employee_id": "1.05.0028", "requester_department": "Production"}	Status penugasan supir diubah: SCHEDULED -> IN_PROGRESS	127.0.0.1	Dart/3.14 (dart:io)	MOBILE	\N	2026-12-26 01:07:13.846352+07
118	11111111-1111-1111-1111-111111111111	USER	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	bkg	DRIVER_ASSIGNMENT_STATUS_UPDATED	bkg_driver_assignments	cbe366f5-431e-40aa-a95a-ef712632a537	{"id": "cbe366f5-431e-40aa-a95a-ef712632a537", "notes": "LOrem Ipsum", "status": "IN_PROGRESS", "end_time": "2026-12-29T17:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T01:03:42.586655+07:00", "start_time": "2026-12-28T08:00:00+07:00", "updated_at": "2026-12-26T01:07:13.846352+07:00", "assigned_by": "33333333-3333-3333-3333-333333333301", "destination": "SOlo", "driver_name": "Enjang Mida mida", "requester_id": "39fcc1f7-cdc7-4a51-a71b-6a5c2d651bbe", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2026-12-28 08:00:00+07\\",\\"2026-12-29 17:30:00+07\\")", "driver_ack_at": "2026-12-26T01:07:10.237059+07:00", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "Budi Santoso Budi", "assignment_code": "DRV-20261228-23A94A", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Rana Admin", "driver_ack_status": "CONFIRMED", "driver_employee_id": "1.05.0028", "requester_department": "Production"}	{"id": "cbe366f5-431e-40aa-a95a-ef712632a537", "notes": "LOrem Ipsum", "status": "COMPLETED", "end_time": "2026-12-29T17:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T01:03:42.586655+07:00", "start_time": "2026-12-28T08:00:00+07:00", "updated_at": "2026-12-26T01:07:21.36414+07:00", "assigned_by": "33333333-3333-3333-3333-333333333301", "destination": "SOlo", "driver_name": "Enjang Mida mida", "requester_id": "39fcc1f7-cdc7-4a51-a71b-6a5c2d651bbe", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2026-12-28 08:00:00+07\\",\\"2026-12-29 17:30:00+07\\")", "driver_ack_at": "2026-12-26T01:07:10.237059+07:00", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "Budi Santoso Budi", "assignment_code": "DRV-20261228-23A94A", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Rana Admin", "driver_ack_status": "CONFIRMED", "driver_employee_id": "1.05.0028", "requester_department": "Production"}	Status penugasan supir diubah: IN_PROGRESS -> COMPLETED	127.0.0.1	Dart/3.14 (dart:io)	MOBILE	\N	2026-12-26 01:07:21.36414+07
119	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	integration	CONNECTOR_SYNC_EXECUTED	sys_integration_connectors	e1c8e603-1565-4a87-ac88-5f482ceeac03	\N	{"mode": "HRIS_BRIDGE_PULL", "total": 641, "errors": [], "failed": 0, "created": 6, "drivers": {"failed": 0, "created": 0, "fetched": 6, "skipped": 0, "updated": 6}, "updated": 623, "warnings": ["9 pengajuan cuti (LEAVE_REQ) dilewati karena LEAVE_APPROVED_CODES belum diisi di services/hris-bridge/.env"], "employees": {"failed": 0, "created": 0, "fetched": 468, "updated": 468}, "hierarchy": {"failed": 0, "fetched": 468, "skipped": 6, "updated": 0}, "attendance": {"to": "2027-01-09", "from": "2026-12-19", "failed": 0, "created": 6, "fetched": 167, "skipped": 12, "updated": 149, "leave_filter_active": false, "permit_filter_active": false}}	SUCCESS	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 01:15:54.574333+07
121	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	flt	VEHICLE_UPDATED	flt_vehicles	66666666-6666-6666-6666-666666666603	{"id": "66666666-6666-6666-6666-666666666603", "year": 2023, "brand": "Daihatsu", "color": "Putih", "model": "Gran Max Box", "status": "MAINTENANCE", "qr_code": "QR-VEH-D8801BOX", "category": "BOX", "fuel_type": "BENSIN", "is_active": true, "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-22T16:51:47.954004+07:00", "updated_at": "2026-12-22T16:51:47.954004+07:00", "plate_number": "D 8801 BOX", "transmission": "MT", "purchase_cost": 0, "seat_capacity": 2, "ownership_type": "OWNED", "current_pool_id": "22222222-2222-2222-2222-222222222202", "next_service_km": 60000, "key_location_note": "Pos Security Gudang - Slot B1", "next_service_date": "2026-12-28", "allow_personal_trip": false, "current_odometer_km": 59800, "is_replacement_unit": false, "monthly_rental_cost": 0, "service_interval_km": 10000, "monthly_depreciation": 0, "allow_external_driver": false, "includes_vendor_driver": false}	{"id": "66666666-6666-6666-6666-666666666603", "year": 2023, "brand": "Daihatsu", "color": "Putih", "model": "Gran Max Box", "status": "AVAILABLE", "qr_code": "QR-VEH-D8801BOX", "category": "BOX", "fuel_type": "BENSIN", "is_active": true, "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-22T16:51:47.954004+07:00", "updated_at": "2026-12-26T01:17:26.16263+07:00", "plate_number": "D 8801 BOX", "transmission": "MT", "purchase_cost": 0, "seat_capacity": 2, "ownership_type": "OWNED", "current_pool_id": "22222222-2222-2222-2222-222222222202", "next_service_km": 60000, "key_location_note": "Pos Security Gudang - Slot B1", "next_service_date": "2026-12-28", "allow_personal_trip": true, "current_odometer_km": 59800, "is_replacement_unit": false, "monthly_rental_cost": 0, "service_interval_km": 10000, "monthly_depreciation": 0, "allow_external_driver": true, "includes_vendor_driver": false}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 01:17:26.16263+07
122	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	AUTH_LOGIN	sys_user_sessions	8b42f4a0-9696-49e5-b87f-62eda80582fc	\N	{"device_name": "WEB Client", "perm_version": 3, "session_type": "WEB"}	\N	127.0.0.1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	WEB	\N	2026-12-26 01:21:20.636287+07
123	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	USER_PASSWORD_SET	sys_user_accounts	e75c6300-a09d-46f4-8d4e-8e0c6ff90748	\N	{"password": "[REDACTED]"}	Set password awal saat tambah akses & role	127.0.0.1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	WEB	\N	2026-12-26 01:21:20.716475+07
124	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	USER_SCOPE_CREATED	sys_user_scopes	ff8e911d-97dd-497d-8d22-37d90cc6fee9	\N	{"id": "ff8e911d-97dd-497d-8d22-37d90cc6fee9", "role_id": "c044c103-d310-437a-b35e-848af8fe5b4e", "user_id": "e75c6300-a09d-46f4-8d4e-8e0c6ff90748", "is_active": true, "role_code": "DRIVER", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T01:21:20.716475+07:00", "scope_type": "ALL_TENANT", "updated_at": "2026-12-26T01:21:20.716475+07:00", "has_password": "[REDACTED]", "permissions_json": [], "scope_filter_json": {}, "denied_permissions_json": []}	\N	127.0.0.1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	WEB	\N	2026-12-26 01:21:20.716475+07
125	11111111-1111-1111-1111-111111111111	USER	e75c6300-a09d-46f4-8d4e-8e0c6ff90748	USER	rbac	AUTH_LOGIN	sys_user_sessions	65ab71f4-c6ba-4692-ba1d-3372f9e0b977	\N	{"device_name": "MOBILE Client", "perm_version": 3, "session_type": "MOBILE"}	\N	127.0.0.1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	MOBILE	\N	2026-12-26 01:21:20.982765+07
126	11111111-1111-1111-1111-111111111111	USER	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	rbac	AUTH_LOGIN	sys_user_sessions	b1b8c63a-f6cb-46b7-b758-c45e3af68769	\N	{"device_name": "MOBILE Client", "perm_version": 5, "session_type": "MOBILE"}	\N	127.0.0.1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	MOBILE	\N	2026-12-26 01:21:49.615686+07
127	11111111-1111-1111-1111-111111111111	USER	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	BOOKING	BREAK_GLASS_PRE_CHECKOUT_COMPLETED	bkg_bookings	b18ba85e-d3d3-4bc4-b596-32076bccbb96	\N	{"channel": "DRIVER_APP", "fuel_pct": 80, "odometer_km": 25000, "booking_code": "E2E-EMG-001", "is_emergency": true, "photos_count": 1}	Persiapan cepat Break-Glass: E2E Direksi Darurat	\N	\N	MOBILE	\N	2026-12-26 01:21:49.90722+07
128	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	AUTH_LOGIN	sys_user_sessions	04e3c0b8-04d0-4a49-b875-2f619f35cd52	\N	{"device_name": "WEB Client", "perm_version": 3, "session_type": "WEB"}	\N	127.0.0.1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	WEB	\N	2026-12-26 01:55:10.334206+07
129	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	flt	MAINTENANCE_STANDARD_APPLIED	flt_vehicles	66666666-6666-6666-6666-666666666601	\N	{"plate_number": "D 1001 SYG", "created_count": 5, "ownership_type": "OWNED"}	Terapkan paket standar jadwal perawatan rutin	127.0.0.1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	WEB	\N	2026-12-26 01:55:10.432671+07
130	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	flt	MAINTENANCE_STANDARD_APPLIED	flt_vehicles	66666666-6666-6666-6666-666666666602	\N	{"plate_number": "D 1002 RNT", "created_count": 4, "ownership_type": "RENTED"}	Terapkan paket standar jadwal perawatan rutin	127.0.0.1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	WEB	\N	2026-12-26 01:55:10.485352+07
131	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	flt	MAINTENANCE_STANDARD_APPLIED	flt_vehicles	66666666-6666-6666-6666-666666666603	\N	{"plate_number": "D 8801 BOX", "created_count": 5, "ownership_type": "OWNED"}	Terapkan paket standar jadwal perawatan rutin	127.0.0.1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	WEB	\N	2026-12-26 01:55:10.505183+07
132	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	flt	MAINTENANCE_STANDARD_APPLIED	flt_vehicles	66666666-6666-6666-6666-666666666602	\N	{"plate_number": "D 1002 RNT", "created_count": 0, "ownership_type": "RENTED"}	Terapkan paket standar jadwal perawatan rutin	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 02:01:19.295784+07
136	11111111-1111-1111-1111-111111111111	USER	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	rbac	AUTH_LOGOUT	sys_user_sessions	bbd02a24-8453-44d7-91f7-66b9128b7a42	\N	{"id": "bbd02a24-8453-44d7-91f7-66b9128b7a42", "user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T01:01:58.656886+07:00", "expires_at": "2027-01-02T01:01:58.682124+07:00", "ip_address": "127.0.0.1", "revoked_at": "2026-12-26T02:44:16.381085+07:00", "user_agent": "Dart/3.14 (dart:io)", "device_name": "Pool Station Flutter Mobile", "last_used_at": "2026-12-26T01:01:58.656886+07:00", "session_type": "MOBILE", "allowed_scopes": [], "revoked_reason": "User logout", "token_family_id": "[REDACTED]"}	User logout	127.0.0.1	Dart/3.14 (dart:io)	MOBILE	\N	2026-12-26 02:44:16.381085+07
137	11111111-1111-1111-1111-111111111111	USER	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	rbac	AUTH_LOGIN	sys_user_sessions	c5932e65-0443-4861-ab81-88fa52268941	\N	{"device_name": "Pool Station Flutter Mobile", "perm_version": 5, "session_type": "MOBILE"}	\N	127.0.0.1	Dart/3.14 (dart:io)	MOBILE	\N	2026-12-26 02:44:34.882035+07
138	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	AUTH_LOGIN	sys_user_sessions	d39939e8-9d14-4dcc-95b3-b563a067539f	\N	{"device_name": "Pool Station Web Console", "perm_version": 3, "session_type": "WEB"}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 03:13:20.63881+07
139	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	BOOKING_RESCHEDULED	bkg_bookings	f0d16806-21dd-4b2b-aae4-34ee2c297d8d	{"id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "status": "APPROVED", "end_time": "2026-12-31T12:00:00+07:00", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:21:56.936963+07:00", "start_time": "2026-12-31T09:00:00+07:00", "updated_at": "2026-12-25T22:04:21.502383+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666602", "destination": "Kantor Cabang", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20261231-47B71B", "gate_pass_qr": "GP-BKG-20261231-47B71B-22714F53", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-31 09:00:00+07\\",\\"2026-12-31 12:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 3, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "internal_driver_id": "7f963492-fd36-4a3e-86f8-6b4954187c0d", "overtime_synced_to_hris": false}	{"id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "status": "APPROVED", "end_time": "2027-01-04T00:00:00+07:00", "approvals": [{"id": "a072739d-f713-4c28-8b86-9bcba6246a9f", "comment": "Dispatch unit dan supir selesai oleh GA", "decision": "APPROVED", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "created_at": "2026-12-25T21:21:56.936963+07:00", "decided_at": "2026-12-25T21:23:27.776729+07:00", "sla_due_at": "2026-12-26T01:21:56.960888+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}], "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:21:56.936963+07:00", "start_time": "2026-12-31T09:00:00+07:00", "updated_at": "2026-12-26T03:15:03.935906+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666602", "destination": "Kantor Cabang", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20261231-47B71B", "gate_pass_qr": "GP-BKG-20261231-47B71B-22714F53", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-31 09:00:00+07\\",\\"2027-01-04 00:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 3, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "internal_driver_id": "7f963492-fd36-4a3e-86f8-6b4954187c0d", "overtime_synced_to_hris": false}	Reschedule jadwal via papan jadwal (31/12 02:00 - 03/01 17:00)	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 03:15:03.935906+07
140	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	BOOKING_RESCHEDULED	bkg_bookings	f0d16806-21dd-4b2b-aae4-34ee2c297d8d	{"id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "status": "APPROVED", "end_time": "2027-01-04T00:00:00+07:00", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:21:56.936963+07:00", "start_time": "2026-12-31T09:00:00+07:00", "updated_at": "2026-12-26T03:15:03.935906+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666602", "destination": "Kantor Cabang", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20261231-47B71B", "gate_pass_qr": "GP-BKG-20261231-47B71B-22714F53", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-31 09:00:00+07\\",\\"2027-01-04 00:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 3, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "internal_driver_id": "7f963492-fd36-4a3e-86f8-6b4954187c0d", "overtime_synced_to_hris": false}	{"id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "status": "APPROVED", "end_time": "2027-01-03T00:00:00+07:00", "approvals": [{"id": "a072739d-f713-4c28-8b86-9bcba6246a9f", "comment": "Dispatch unit dan supir selesai oleh GA", "decision": "APPROVED", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "created_at": "2026-12-25T21:21:56.936963+07:00", "decided_at": "2026-12-25T21:23:27.776729+07:00", "sla_due_at": "2026-12-26T01:21:56.960888+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}], "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:21:56.936963+07:00", "start_time": "2026-12-31T09:00:00+07:00", "updated_at": "2026-12-26T03:15:32.981533+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666602", "destination": "Kantor Cabang", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20261231-47B71B", "gate_pass_qr": "GP-BKG-20261231-47B71B-22714F53", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-31 09:00:00+07\\",\\"2027-01-03 00:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 3, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "internal_driver_id": "7f963492-fd36-4a3e-86f8-6b4954187c0d", "overtime_synced_to_hris": false}	Reschedule jadwal via papan jadwal (31/12 02:00 - 02/01 17:00)	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 03:15:32.981533+07
141	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	BOOKING_RESCHEDULED	bkg_bookings	f0d16806-21dd-4b2b-aae4-34ee2c297d8d	{"id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "status": "APPROVED", "end_time": "2027-01-03T00:00:00+07:00", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:21:56.936963+07:00", "start_time": "2026-12-31T09:00:00+07:00", "updated_at": "2026-12-26T03:15:32.981533+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666602", "destination": "Kantor Cabang", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20261231-47B71B", "gate_pass_qr": "GP-BKG-20261231-47B71B-22714F53", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-31 09:00:00+07\\",\\"2027-01-03 00:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 3, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "internal_driver_id": "7f963492-fd36-4a3e-86f8-6b4954187c0d", "overtime_synced_to_hris": false}	{"id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "status": "APPROVED", "end_time": "2027-01-03T00:00:00+07:00", "approvals": [{"id": "a072739d-f713-4c28-8b86-9bcba6246a9f", "comment": "Dispatch unit dan supir selesai oleh GA", "decision": "APPROVED", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "created_at": "2026-12-25T21:21:56.936963+07:00", "decided_at": "2026-12-25T21:23:27.776729+07:00", "sla_due_at": "2026-12-26T01:21:56.960888+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}], "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:21:56.936963+07:00", "start_time": "2026-12-30T23:00:00+07:00", "updated_at": "2026-12-26T03:15:40.84297+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666602", "destination": "Kantor Cabang", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20261231-47B71B", "gate_pass_qr": "GP-BKG-20261231-47B71B-22714F53", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-30 23:00:00+07\\",\\"2027-01-03 00:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 3, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "internal_driver_id": "7f963492-fd36-4a3e-86f8-6b4954187c0d", "overtime_synced_to_hris": false}	Reschedule jadwal via papan jadwal (30/12 16:00 - 02/01 17:00)	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 03:15:40.84297+07
142	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	BOOKING_RESCHEDULED	bkg_bookings	f0d16806-21dd-4b2b-aae4-34ee2c297d8d	{"id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "status": "APPROVED", "end_time": "2027-01-03T00:00:00+07:00", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:21:56.936963+07:00", "start_time": "2026-12-30T23:00:00+07:00", "updated_at": "2026-12-26T03:15:40.84297+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666602", "destination": "Kantor Cabang", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20261231-47B71B", "gate_pass_qr": "GP-BKG-20261231-47B71B-22714F53", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-30 23:00:00+07\\",\\"2027-01-03 00:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 3, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "internal_driver_id": "7f963492-fd36-4a3e-86f8-6b4954187c0d", "overtime_synced_to_hris": false}	{"id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "status": "APPROVED", "end_time": "2026-12-31T22:00:00+07:00", "approvals": [{"id": "a072739d-f713-4c28-8b86-9bcba6246a9f", "comment": "Dispatch unit dan supir selesai oleh GA", "decision": "APPROVED", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "created_at": "2026-12-25T21:21:56.936963+07:00", "decided_at": "2026-12-25T21:23:27.776729+07:00", "sla_due_at": "2026-12-26T01:21:56.960888+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}], "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:21:56.936963+07:00", "start_time": "2026-12-28T21:00:00+07:00", "updated_at": "2026-12-26T03:15:44.533507+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666602", "destination": "Kantor Cabang", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20261231-47B71B", "gate_pass_qr": "GP-BKG-20261231-47B71B-22714F53", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-28 21:00:00+07\\",\\"2026-12-31 22:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 3, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "internal_driver_id": "7f963492-fd36-4a3e-86f8-6b4954187c0d", "overtime_synced_to_hris": false}	Reschedule jadwal via papan jadwal (28/12 14:00 - 31/12 15:00)	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 03:15:44.533507+07
143	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	BOOKING_RESCHEDULED	bkg_bookings	f0d16806-21dd-4b2b-aae4-34ee2c297d8d	{"id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "status": "APPROVED", "end_time": "2026-12-31T22:00:00+07:00", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:21:56.936963+07:00", "start_time": "2026-12-28T21:00:00+07:00", "updated_at": "2026-12-26T03:15:44.533507+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666602", "destination": "Kantor Cabang", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20261231-47B71B", "gate_pass_qr": "GP-BKG-20261231-47B71B-22714F53", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-28 21:00:00+07\\",\\"2026-12-31 22:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 3, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "internal_driver_id": "7f963492-fd36-4a3e-86f8-6b4954187c0d", "overtime_synced_to_hris": false}	{"id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "status": "APPROVED", "end_time": "2027-01-01T11:00:00+07:00", "approvals": [{"id": "a072739d-f713-4c28-8b86-9bcba6246a9f", "comment": "Dispatch unit dan supir selesai oleh GA", "decision": "APPROVED", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "created_at": "2026-12-25T21:21:56.936963+07:00", "decided_at": "2026-12-25T21:23:27.776729+07:00", "sla_due_at": "2026-12-26T01:21:56.960888+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}], "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:21:56.936963+07:00", "start_time": "2026-12-29T10:00:00+07:00", "updated_at": "2026-12-26T03:16:00.020202+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666602", "destination": "Kantor Cabang", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20261231-47B71B", "gate_pass_qr": "GP-BKG-20261231-47B71B-22714F53", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-29 10:00:00+07\\",\\"2027-01-01 11:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 3, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "internal_driver_id": "7f963492-fd36-4a3e-86f8-6b4954187c0d", "overtime_synced_to_hris": false}	Reschedule jadwal via papan jadwal (29/12 03:00 - 01/01 04:00)	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 03:16:00.020202+07
160	11111111-1111-1111-1111-111111111111	USER	a6f53740-adf3-4717-b71d-8ad705be1fb8	DRIVER	DRIVER	DRIVER_TASK_CONFIRMED	ops_driver_acknowledgements	e504beb2-6482-4afb-b44f-cb7ea4576b68	\N	{"task_code": "DRV-20270104-91A32B", "task_kind": "DRIVER_ASSIGNMENT", "ack_status": "CONFIRMED", "confirmed_at": "2026-12-26T05:50:02.667452+07:00", "driver_user_id": "a6f53740-adf3-4717-b71d-8ad705be1fb8"}	Supir mengonfirmasi telah menerima penugasan	\N	\N	MOBILE	\N	2026-12-26 05:50:02.667452+07
144	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	DRIVER_ASSIGNMENT_CREATED	bkg_driver_assignments	2801db89-ba5a-449a-a6c5-c30c2a37dcec	\N	{"id": "2801db89-ba5a-449a-a6c5-c30c2a37dcec", "status": "SCHEDULED", "end_time": "2026-12-23T17:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T03:21:41.01367+07:00", "start_time": "2026-12-23T08:00:00+07:00", "updated_at": "2026-12-26T03:21:41.01367+07:00", "assigned_by": "33333333-3333-3333-3333-333333333301", "destination": "solo", "driver_name": "Enjang Mida", "requester_id": "33333333-3333-3333-3333-333333333302", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2026-12-23 08:00:00+07\\",\\"2026-12-23 17:30:00+07\\")", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "Budi Santoso", "assignment_code": "DRV-20261223-4FC731", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Rana Admin", "driver_ack_status": "PENDING", "driver_employee_id": "1.05.0028", "requester_department": "General Affairs"}	Penugasan supir terpisah (Mobil Pribadi Direksi) untuk Budi Santoso — solo	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 03:21:41.01367+07
145	11111111-1111-1111-1111-111111111111	USER	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	bkg	DRIVER_ASSIGNMENT_STATUS_UPDATED	bkg_driver_assignments	2801db89-ba5a-449a-a6c5-c30c2a37dcec	{"id": "2801db89-ba5a-449a-a6c5-c30c2a37dcec", "status": "SCHEDULED", "end_time": "2026-12-23T17:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T03:21:41.01367+07:00", "start_time": "2026-12-23T08:00:00+07:00", "updated_at": "2026-12-26T03:21:41.01367+07:00", "assigned_by": "33333333-3333-3333-3333-333333333301", "destination": "solo", "driver_name": "Enjang Mida", "requester_id": "33333333-3333-3333-3333-333333333302", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2026-12-23 08:00:00+07\\",\\"2026-12-23 17:30:00+07\\")", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "Budi Santoso", "assignment_code": "DRV-20261223-4FC731", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Rana Admin", "driver_ack_status": "PENDING", "driver_employee_id": "1.05.0028", "requester_department": "General Affairs"}	{"id": "2801db89-ba5a-449a-a6c5-c30c2a37dcec", "status": "IN_PROGRESS", "end_time": "2026-12-23T17:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T03:21:41.01367+07:00", "start_time": "2026-12-23T08:00:00+07:00", "updated_at": "2026-12-26T03:21:56.572092+07:00", "assigned_by": "33333333-3333-3333-3333-333333333301", "destination": "solo", "driver_name": "Enjang Mida", "requester_id": "33333333-3333-3333-3333-333333333302", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2026-12-23 08:00:00+07\\",\\"2026-12-23 17:30:00+07\\")", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "Budi Santoso", "assignment_code": "DRV-20261223-4FC731", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Rana Admin", "driver_ack_status": "PENDING", "driver_employee_id": "1.05.0028", "requester_department": "General Affairs"}	Status penugasan supir diubah: SCHEDULED -> IN_PROGRESS	192.168.1.12	Dart/3.14 (dart:io)	MOBILE	\N	2026-12-26 03:21:56.572092+07
146	11111111-1111-1111-1111-111111111111	USER	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	DRIVER	DRIVER_TASK_CONFIRMED	ops_driver_acknowledgements	2801db89-ba5a-449a-a6c5-c30c2a37dcec	\N	{"task_code": "DRV-20261223-4FC731", "task_kind": "DRIVER_ASSIGNMENT", "ack_status": "CONFIRMED", "confirmed_at": "2026-12-26T03:21:59.203731+07:00", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068"}	Supir mengonfirmasi telah menerima penugasan	\N	\N	MOBILE	\N	2026-12-26 03:21:59.203731+07
147	11111111-1111-1111-1111-111111111111	USER	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	bkg	DRIVER_ASSIGNMENT_STATUS_UPDATED	bkg_driver_assignments	2801db89-ba5a-449a-a6c5-c30c2a37dcec	{"id": "2801db89-ba5a-449a-a6c5-c30c2a37dcec", "status": "IN_PROGRESS", "end_time": "2026-12-23T17:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T03:21:41.01367+07:00", "start_time": "2026-12-23T08:00:00+07:00", "updated_at": "2026-12-26T03:21:56.572092+07:00", "assigned_by": "33333333-3333-3333-3333-333333333301", "destination": "solo", "driver_name": "Enjang Mida", "requester_id": "33333333-3333-3333-3333-333333333302", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2026-12-23 08:00:00+07\\",\\"2026-12-23 17:30:00+07\\")", "driver_ack_at": "2026-12-26T03:21:59.203731+07:00", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "Budi Santoso", "assignment_code": "DRV-20261223-4FC731", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Rana Admin", "driver_ack_status": "CONFIRMED", "driver_employee_id": "1.05.0028", "requester_department": "General Affairs"}	{"id": "2801db89-ba5a-449a-a6c5-c30c2a37dcec", "status": "COMPLETED", "end_time": "2026-12-23T17:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T03:21:41.01367+07:00", "start_time": "2026-12-23T08:00:00+07:00", "updated_at": "2026-12-26T03:22:01.547259+07:00", "assigned_by": "33333333-3333-3333-3333-333333333301", "destination": "solo", "driver_name": "Enjang Mida", "requester_id": "33333333-3333-3333-3333-333333333302", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2026-12-23 08:00:00+07\\",\\"2026-12-23 17:30:00+07\\")", "driver_ack_at": "2026-12-26T03:21:59.203731+07:00", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "Budi Santoso", "assignment_code": "DRV-20261223-4FC731", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Rana Admin", "driver_ack_status": "CONFIRMED", "driver_employee_id": "1.05.0028", "requester_department": "General Affairs"}	Status penugasan supir diubah: IN_PROGRESS -> COMPLETED	192.168.1.12	Dart/3.14 (dart:io)	MOBILE	\N	2026-12-26 03:22:01.547259+07
151	11111111-1111-1111-1111-111111111111	USER	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	bkg	DRIVER_ASSIGNMENT_STATUS_UPDATED	bkg_driver_assignments	11e39395-a7d0-47da-beec-e364152e02eb	{"id": "11e39395-a7d0-47da-beec-e364152e02eb", "notes": "aaa", "status": "IN_PROGRESS", "end_time": "2026-12-27T17:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T03:24:16.046456+07:00", "start_time": "2026-12-27T08:00:00+07:00", "updated_at": "2026-12-26T03:24:30.22507+07:00", "assigned_by": "33333333-3333-3333-3333-333333333301", "destination": "aa", "driver_name": "Enjang Mida", "requester_id": "5b030c67-6653-4ae7-8767-90a9f87b436b", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2026-12-27 08:00:00+07\\",\\"2026-12-27 17:30:00+07\\")", "driver_ack_at": "2026-12-26T03:24:26.799669+07:00", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "A Jodi", "assignment_code": "DRV-20261227-DBA04F", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Rana Admin", "driver_ack_status": "CONFIRMED", "driver_employee_id": "1.05.0028", "requester_department": "Production"}	{"id": "11e39395-a7d0-47da-beec-e364152e02eb", "notes": "aaa", "status": "COMPLETED", "end_time": "2026-12-27T17:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T03:24:16.046456+07:00", "start_time": "2026-12-27T08:00:00+07:00", "updated_at": "2026-12-26T03:24:34.378639+07:00", "assigned_by": "33333333-3333-3333-3333-333333333301", "destination": "aa", "driver_name": "Enjang Mida", "requester_id": "5b030c67-6653-4ae7-8767-90a9f87b436b", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2026-12-27 08:00:00+07\\",\\"2026-12-27 17:30:00+07\\")", "driver_ack_at": "2026-12-26T03:24:26.799669+07:00", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "A Jodi", "assignment_code": "DRV-20261227-DBA04F", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Rana Admin", "driver_ack_status": "CONFIRMED", "driver_employee_id": "1.05.0028", "requester_department": "Production"}	Status penugasan supir diubah: IN_PROGRESS -> COMPLETED	192.168.1.12	Dart/3.14 (dart:io)	MOBILE	\N	2026-12-26 03:24:34.378639+07
152	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	DRIVER_ASSIGNMENT_CREATED	bkg_driver_assignments	e504beb2-6482-4afb-b44f-cb7ea4576b68	\N	{"id": "e504beb2-6482-4afb-b44f-cb7ea4576b68", "notes": "AAA", "status": "SCHEDULED", "end_time": "2027-01-04T17:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T03:26:46.900039+07:00", "start_time": "2027-01-04T08:00:00+07:00", "updated_at": "2026-12-26T03:26:46.900039+07:00", "assigned_by": "33333333-3333-3333-3333-333333333301", "destination": "AAA", "driver_name": "Enjang Mida", "requester_id": "5b030c67-6653-4ae7-8767-90a9f87b436b", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2027-01-04 08:00:00+07\\",\\"2027-01-04 17:30:00+07\\")", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "A Jodi", "assignment_code": "DRV-20270104-91A32B", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Rana Admin", "driver_ack_status": "PENDING", "driver_employee_id": "1.05.0028", "requester_department": "Production"}	Penugasan supir terpisah (Mobil Pribadi Direksi) untuk A Jodi — AAA	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 03:26:46.900039+07
148	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	DRIVER_ASSIGNMENT_CREATED	bkg_driver_assignments	11e39395-a7d0-47da-beec-e364152e02eb	\N	{"id": "11e39395-a7d0-47da-beec-e364152e02eb", "notes": "aaa", "status": "SCHEDULED", "end_time": "2026-12-27T17:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T03:24:16.046456+07:00", "start_time": "2026-12-27T08:00:00+07:00", "updated_at": "2026-12-26T03:24:16.046456+07:00", "assigned_by": "33333333-3333-3333-3333-333333333301", "destination": "aa", "driver_name": "Enjang Mida", "requester_id": "5b030c67-6653-4ae7-8767-90a9f87b436b", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2026-12-27 08:00:00+07\\",\\"2026-12-27 17:30:00+07\\")", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "A Jodi", "assignment_code": "DRV-20261227-DBA04F", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Rana Admin", "driver_ack_status": "PENDING", "driver_employee_id": "1.05.0028", "requester_department": "Production"}	Penugasan supir terpisah (Mobil Pribadi Direksi) untuk A Jodi — aa	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 03:24:16.046456+07
149	11111111-1111-1111-1111-111111111111	USER	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	DRIVER	DRIVER_TASK_CONFIRMED	ops_driver_acknowledgements	11e39395-a7d0-47da-beec-e364152e02eb	\N	{"task_code": "DRV-20261227-DBA04F", "task_kind": "DRIVER_ASSIGNMENT", "ack_status": "CONFIRMED", "confirmed_at": "2026-12-26T03:24:26.799669+07:00", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068"}	Supir mengonfirmasi telah menerima penugasan	\N	\N	MOBILE	\N	2026-12-26 03:24:26.799669+07
150	11111111-1111-1111-1111-111111111111	USER	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	bkg	DRIVER_ASSIGNMENT_STATUS_UPDATED	bkg_driver_assignments	11e39395-a7d0-47da-beec-e364152e02eb	{"id": "11e39395-a7d0-47da-beec-e364152e02eb", "notes": "aaa", "status": "SCHEDULED", "end_time": "2026-12-27T17:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T03:24:16.046456+07:00", "start_time": "2026-12-27T08:00:00+07:00", "updated_at": "2026-12-26T03:24:16.046456+07:00", "assigned_by": "33333333-3333-3333-3333-333333333301", "destination": "aa", "driver_name": "Enjang Mida", "requester_id": "5b030c67-6653-4ae7-8767-90a9f87b436b", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2026-12-27 08:00:00+07\\",\\"2026-12-27 17:30:00+07\\")", "driver_ack_at": "2026-12-26T03:24:26.799669+07:00", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "A Jodi", "assignment_code": "DRV-20261227-DBA04F", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Rana Admin", "driver_ack_status": "CONFIRMED", "driver_employee_id": "1.05.0028", "requester_department": "Production"}	{"id": "11e39395-a7d0-47da-beec-e364152e02eb", "notes": "aaa", "status": "IN_PROGRESS", "end_time": "2026-12-27T17:00:00+07:00", "driver_id": "aa26c827-3d8f-42f1-8c30-81d99e2c803b", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T03:24:16.046456+07:00", "start_time": "2026-12-27T08:00:00+07:00", "updated_at": "2026-12-26T03:24:30.22507+07:00", "assigned_by": "33333333-3333-3333-3333-333333333301", "destination": "aa", "driver_name": "Enjang Mida", "requester_id": "5b030c67-6653-4ae7-8767-90a9f87b436b", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2026-12-27 08:00:00+07\\",\\"2026-12-27 17:30:00+07\\")", "driver_ack_at": "2026-12-26T03:24:26.799669+07:00", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "requester_name": "A Jodi", "assignment_code": "DRV-20261227-DBA04F", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Rana Admin", "driver_ack_status": "CONFIRMED", "driver_employee_id": "1.05.0028", "requester_department": "Production"}	Status penugasan supir diubah: SCHEDULED -> IN_PROGRESS	192.168.1.12	Dart/3.14 (dart:io)	MOBILE	\N	2026-12-26 03:24:30.22507+07
153	11111111-1111-1111-1111-111111111111	USER	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	DRIVER	DRIVER_TASK_CONFIRMED	ops_driver_acknowledgements	e504beb2-6482-4afb-b44f-cb7ea4576b68	\N	{"task_code": "DRV-20270104-91A32B", "task_kind": "DRIVER_ASSIGNMENT", "ack_status": "CONFIRMED", "confirmed_at": "2026-12-26T03:27:24.478358+07:00", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068"}	Supir mengonfirmasi telah menerima penugasan	\N	\N	MOBILE	\N	2026-12-26 03:27:24.478358+07
154	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	AUTH_LOGIN	sys_user_sessions	db801658-0302-4716-bb02-09c625dfd711	\N	{"device_name": "Pool Station Web Console", "perm_version": 3, "session_type": "WEB"}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 05:28:38.874053+07
155	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	DRIVER_ASSIGNMENT_CREATED	bkg_driver_assignments	5d67a2a1-e6dc-4ecf-a82e-8a0496702028	\N	{"id": "5d67a2a1-e6dc-4ecf-a82e-8a0496702028", "notes": "AAAAAA", "status": "SCHEDULED", "end_time": "2027-01-04T17:00:00+07:00", "driver_id": "7f963492-fd36-4a3e-86f8-6b4954187c0d", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T05:30:10.047508+07:00", "start_time": "2027-01-04T08:00:00+07:00", "updated_at": "2026-12-26T05:30:10.047508+07:00", "assigned_by": "33333333-3333-3333-3333-333333333301", "destination": "AAA", "driver_name": "Lili Somantri", "requester_id": "c0596de9-9b5f-4a75-a336-31143d8d9778", "trip_purpose": "OPERASIONAL", "vehicle_note": "Mobil Pribadi Direksi", "blocked_range": "[\\"2027-01-04 08:00:00+07\\",\\"2027-01-04 17:30:00+07\\")", "driver_user_id": "31cfc7fb-cb98-4837-aab9-09d7c8b37820", "requester_name": "Agus Syarifudin", "assignment_code": "DRV-20270104-5C6589", "assignment_type": "DRIVER_ONLY", "assigned_by_name": "Rana Admin", "driver_ack_status": "PENDING", "driver_employee_id": "1.11.0203", "requester_department": "Operation Excellence"}	Penugasan supir terpisah (Mobil Pribadi Direksi) untuk Agus Syarifudin — AAA	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 05:30:10.047508+07
156	11111111-1111-1111-1111-111111111111	USER	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	DRIVER	DRIVER_TASK_APPEALED	ops_driver_acknowledgements	e504beb2-6482-4afb-b44f-cb7ea4576b68	\N	{"task_code": "DRV-20270104-91A32B", "task_kind": "DRIVER_ASSIGNMENT", "ack_status": "APPEALED", "appealed_at": "2026-12-26T05:39:39.674464+07:00", "appeal_reason": "lorem ipsum", "driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "appeal_category": "OTHER_TASK"}	lorem ipsum	\N	\N	MOBILE	\N	2026-12-26 05:39:39.674464+07
157	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	DRIVER	DRIVER_APPEAL_APPROVED	ops_driver_acknowledgements	e504beb2-6482-4afb-b44f-cb7ea4576b68	\N	{"task_code": "DRV-20270104-91A32B", "task_kind": "DRIVER_ASSIGNMENT", "review_notes": "", "old_driver_user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "replacement_driver_id": "86b39e96-abd5-40a2-af82-ec0ba9826911"}		\N	\N	WEB	\N	2026-12-26 05:48:13.470107+07
158	11111111-1111-1111-1111-111111111111	USER	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	rbac	AUTH_LOGOUT	sys_user_sessions	b51492f2-8ff9-4cae-a360-cac817def75a	\N	{"id": "b51492f2-8ff9-4cae-a360-cac817def75a", "user_id": "65abe0c6-f934-4ed0-ad39-c12ede4e2068", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-26T05:26:42.438845+07:00", "expires_at": "2027-01-02T05:26:42.475457+07:00", "ip_address": "127.0.0.1", "revoked_at": "2026-12-26T05:48:57.058389+07:00", "user_agent": "Dart/3.14 (dart:io)", "device_name": "Pool Station Flutter Mobile", "last_used_at": "2026-12-26T05:26:42.438845+07:00", "session_type": "MOBILE", "allowed_scopes": [], "revoked_reason": "User logout", "token_family_id": "[REDACTED]"}	User logout	192.168.1.10	Dart/3.14 (dart:io)	MOBILE	\N	2026-12-26 05:48:57.058389+07
159	11111111-1111-1111-1111-111111111111	USER	a6f53740-adf3-4717-b71d-8ad705be1fb8	DRIVER	rbac	AUTH_LOGIN	sys_user_sessions	ad52d710-bf42-4aae-bb74-90fb5934fd20	\N	{"device_name": "Pool Station Flutter Mobile", "perm_version": 3, "session_type": "MOBILE"}	\N	192.168.1.10	Dart/3.14 (dart:io)	MOBILE	\N	2026-12-26 05:49:34.386108+07
161	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	bkg	BOOKING_RESCHEDULED	bkg_bookings	f0d16806-21dd-4b2b-aae4-34ee2c297d8d	{"id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "status": "APPROVED", "end_time": "2027-01-01T11:00:00+07:00", "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:21:56.936963+07:00", "start_time": "2026-12-29T10:00:00+07:00", "updated_at": "2026-12-26T03:16:00.020202+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666602", "destination": "Kantor Cabang", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20261231-47B71B", "gate_pass_qr": "GP-BKG-20261231-47B71B-22714F53", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-29 10:00:00+07\\",\\"2027-01-01 11:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 3, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "internal_driver_id": "7f963492-fd36-4a3e-86f8-6b4954187c0d", "is_schedule_locked": false, "overtime_synced_to_hris": false}	{"id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "status": "APPROVED", "end_time": "2027-01-03T11:00:00+07:00", "approvals": [{"id": "a072739d-f713-4c28-8b86-9bcba6246a9f", "comment": "Dispatch unit dan supir selesai oleh GA", "decision": "APPROVED", "tenant_id": "11111111-1111-1111-1111-111111111111", "booking_id": "f0d16806-21dd-4b2b-aae4-34ee2c297d8d", "created_at": "2026-12-25T21:21:56.936963+07:00", "decided_at": "2026-12-25T21:23:27.776729+07:00", "sla_due_at": "2026-12-26T01:21:56.960888+07:00", "stage_type": "GA_DISPATCH", "step_label": "Dispatch GA (Unit & Supir)", "step_order": 1, "approver_id": "33333333-3333-3333-3333-333333333302", "approver_name": "Budi Santoso", "approver_role": "ADMIN_GA"}], "tenant_id": "11111111-1111-1111-1111-111111111111", "created_at": "2026-12-25T21:21:56.936963+07:00", "start_time": "2026-12-31T10:00:00+07:00", "updated_at": "2026-12-26T06:12:08.146993+07:00", "vehicle_id": "66666666-6666-6666-6666-666666666602", "destination": "Kantor Cabang", "driver_mode": "INTERNAL_DRIVER", "is_overtime": false, "booking_code": "BKG-20261231-47B71B", "gate_pass_qr": "GP-BKG-20261231-47B71B-22714F53", "is_emergency": false, "requester_id": "33333333-3333-3333-3333-333333333301", "trip_purpose": "OPERASIONAL", "blocked_range": "[\\"2026-12-31 10:00:00+07\\",\\"2027-01-03 11:30:00+07\\")", "pickup_pool_id": "22222222-2222-2222-2222-222222222201", "return_pool_id": "22222222-2222-2222-2222-222222222201", "passenger_count": 3, "cost_center_code": "CC-ICT", "overtime_minutes": 0, "internal_driver_id": "7f963492-fd36-4a3e-86f8-6b4954187c0d", "is_schedule_locked": false, "overtime_synced_to_hris": false}	Reschedule jadwal via papan jadwal (31/12 03:00 - 03/01 04:00)	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 06:12:08.146993+07
168	11111111-1111-1111-1111-111111111111	USER	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	rbac	AUTH_LOGIN	sys_user_sessions	4a80386d-d219-4f36-b046-cd7ae8d7e7d4	\N	{"device_name": "Pool Station Flutter Mobile", "perm_version": 5, "session_type": "MOBILE"}	\N	192.168.1.10	Dart/3.14 (dart:io)	MOBILE	\N	2026-12-26 20:19:21.544238+07
172	11111111-1111-1111-1111-111111111111	USER	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	rbac	AUTH_LOGIN	sys_user_sessions	2acace25-e6b8-4034-9a2e-05c8fb56c08a	\N	{"device_name": "Pool Station Web Console", "perm_version": 3, "session_type": "WEB"}	\N	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	WEB	\N	2026-12-26 20:27:45.491974+07
\.


--
-- Data for Name: aud_user_compliance_logs; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.aud_user_compliance_logs (id, tenant_id, user_id, booking_id, vehicle_id, violation_type, severity, silence_minutes, last_lat, last_lon, detected_at, resolved_at, user_explanation, audit_status, reviewed_by, reviewed_at, review_notes, created_at) FROM stdin;
\.


--
-- Data for Name: bkg_booking_approvals; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.bkg_booking_approvals (id, tenant_id, booking_id, step_order, approver_id, decision, comment, decided_at, sla_due_at, created_at) FROM stdin;
4ba0c35d-155c-4899-a159-37e71314b3df	11111111-1111-1111-1111-111111111111	975db127-9305-4d66-bd21-70ed5f89f765	1	33333333-3333-3333-3333-333333333301	APPROVED	OK, unit Innova dan supir Asep sudah sesuai	2026-12-23 02:46:06.90773+07	2026-12-23 06:46:06.771035+07	2026-12-23 02:46:06.738439+07
2eab4558-e082-4441-8958-a92863b97a44	11111111-1111-1111-1111-111111111111	b5064bc7-5bfc-4ff8-a54c-487740497867	1	33333333-3333-3333-3333-333333333303	PENDING	\N	\N	2026-12-23 06:46:07.064496+07	2026-12-23 02:46:07.062357+07
1420556e-1c48-4507-a0d4-203ce9d566de	11111111-1111-1111-1111-111111111111	5aa7c938-f25a-4a84-859c-092cafa4d0c5	1	33333333-3333-3333-3333-333333333301	PENDING	\N	\N	2026-12-23 06:46:07.302436+07	2026-12-23 02:46:07.300201+07
23fc64f7-6607-4f47-8deb-bee405e0626d	11111111-1111-1111-1111-111111111111	5ef16d61-4305-4d40-af5a-ccc990f3422e	1	33333333-3333-3333-3333-333333333302	REJECTED	\N	2026-12-25 20:37:23.205629+07	2026-12-26 00:11:15.635478+07	2026-12-25 20:11:15.631945+07
fbb7c0ed-19bb-4a51-822c-5d5402776c69	11111111-1111-1111-1111-111111111111	8dec85ec-527a-40a6-883a-147d20d18f9d	1	33333333-3333-3333-3333-333333333302	APPROVED	\N	2026-12-25 20:38:01.842214+07	2026-12-26 00:09:45.451279+07	2026-12-25 20:09:45.431941+07
a072739d-f713-4c28-8b86-9bcba6246a9f	11111111-1111-1111-1111-111111111111	f0d16806-21dd-4b2b-aae4-34ee2c297d8d	1	33333333-3333-3333-3333-333333333302	APPROVED	Dispatch unit dan supir selesai oleh GA	2026-12-25 21:23:27.776729+07	2026-12-26 01:21:56.960888+07	2026-12-25 21:21:56.936963+07
4c1ce42e-5d10-4ea2-8898-1559b33f6750	11111111-1111-1111-1111-111111111111	2c5700d7-c971-4937-8028-024c446cbe2a	1	33333333-3333-3333-3333-333333333303	PENDING	\N	\N	2026-12-26 01:49:36.189807+07	2026-12-25 21:49:36.144892+07
454b9475-9238-4ef0-b31b-8e97bc339aa7	11111111-1111-1111-1111-111111111111	2c5700d7-c971-4937-8028-024c446cbe2a	2	33333333-3333-3333-3333-333333333302	PENDING	\N	\N	2026-12-26 01:49:36.189807+07	2026-12-25 21:49:36.144892+07
287393af-6e56-4a8c-84c1-042e48889232	11111111-1111-1111-1111-111111111111	65cb89f8-d81f-4cd8-9101-70ffbeb3e4a0	1	33333333-3333-3333-3333-333333333303	APPROVED	[OVERRIDE] Perintah langsung Direktur Riza - kunjungan darurat	2026-12-25 21:49:36.226959+07	\N	2026-12-25 21:49:36.226959+07
2453c3e8-a762-47f2-9038-43ae2e489697	11111111-1111-1111-1111-111111111111	966d38b1-de8b-49eb-9eeb-aa6f4b44aded	1	33333333-3333-3333-3333-333333333302	REJECTED	\N	2026-12-26 00:34:07.863234+07	2026-12-26 01:58:06.075081+07	2026-12-25 21:58:06.062179+07
9f130b06-3656-4ee3-bc7b-691dbeb924ce	11111111-1111-1111-1111-111111111111	54200eb3-0d3d-487a-aa5f-310c2ee317fe	1	33333333-3333-3333-3333-333333333302	REJECTED	\N	2026-12-26 00:34:11.422049+07	2026-12-26 02:02:32.043101+07	2026-12-25 22:02:32.021998+07
\.


--
-- Data for Name: bkg_booking_vehicle_history; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.bkg_booking_vehicle_history (id, tenant_id, booking_id, old_vehicle_id, new_vehicle_id, reason, changed_by, changed_at) FROM stdin;
5f2bbb7e-a7ea-4a6c-bbef-d0e0dc25aead	11111111-1111-1111-1111-111111111111	f0d16806-21dd-4b2b-aae4-34ee2c297d8d	66666666-6666-6666-6666-666666666601	66666666-6666-6666-6666-666666666602	LO	33333333-3333-3333-3333-333333333301	2026-12-25 22:04:21.502383+07
\.


--
-- Data for Name: bkg_bookings; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.bkg_bookings (id, tenant_id, booking_code, requester_id, vehicle_id, driver_mode, internal_driver_id, trip_purpose, cost_center_code, pickup_pool_id, return_pool_id, destination, passenger_count, notes, start_time, end_time, blocked_range, is_overtime, overtime_minutes, overtime_synced_to_hris, parent_booking_id, recurrence_rule, is_emergency, override_reason, override_by, external_driver_name, external_driver_relation, external_driver_phone, external_driver_license_no, external_driver_license_expiry, external_driver_ktp_url, external_driver_sim_url, pii_expires_at, waiver_accepted_at, status, gate_pass_qr, created_at, updated_at) FROM stdin;
975db127-9305-4d66-bd21-70ed5f89f765	11111111-1111-1111-1111-111111111111	BKG-20261223-F23D0B	33333333-3333-3333-3333-333333333302	66666666-6666-6666-6666-666666666601	INTERNAL_DRIVER	44444444-4444-4444-4444-444444444401	OPERASIONAL	CC-GA	22222222-2222-2222-2222-222222222201	22222222-2222-2222-2222-222222222201	Kota A - Kunjungan Dinas Direksi	2	Uji Skenario 2: Input GA atas nama Direktur + langsung siapkan unit & supir	2026-12-23 13:30:00+07	2026-12-23 16:00:00+07	["2026-12-23 13:30:00+07","2026-12-23 16:30:00+07")	f	0	f	\N	\N	f	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	CANCELLED	GP-BKG-20261223-F23D0B-1246F7C9	2026-12-23 02:46:06.738439+07	2026-12-23 02:48:15.160491+07
b5064bc7-5bfc-4ff8-a54c-487740497867	11111111-1111-1111-1111-111111111111	BKG-20261227-A7C450	33333333-3333-3333-3333-333333333305	66666666-6666-6666-6666-666666666602	SELF	\N	OPERASIONAL	CC-MKT	22222222-2222-2222-2222-222222222201	22222222-2222-2222-2222-222222222201	Tes ilegal atas nama Direktur	1	\N	2026-12-27 09:00:00+07	2026-12-27 11:00:00+07	["2026-12-27 09:00:00+07","2026-12-27 11:30:00+07")	f	0	f	\N	\N	f	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	CANCELLED	\N	2026-12-23 02:46:07.062357+07	2026-12-23 02:48:15.169795+07
5aa7c938-f25a-4a84-859c-092cafa4d0c5	11111111-1111-1111-1111-111111111111	BKG-20261223-DDC753	33333333-3333-3333-3333-333333333302	66666666-6666-6666-6666-666666666601	SELF	\N	OPERASIONAL	CC-GA	22222222-2222-2222-2222-222222222201	22222222-2222-2222-2222-222222222201	Tes tabrakan jadwal	2	\N	2026-12-23 09:00:00+07	2026-12-23 10:30:00+07	["2026-12-23 09:00:00+07","2026-12-23 11:00:00+07")	f	0	f	\N	\N	f	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	CANCELLED	\N	2026-12-23 02:46:07.300201+07	2026-12-23 02:48:15.175256+07
5ef16d61-4305-4d40-af5a-ccc990f3422e	11111111-1111-1111-1111-111111111111	BKG-20261227-2A61FE	33333333-3333-3333-3333-333333333301	66666666-6666-6666-6666-666666666601	SELF	\N	OPERASIONAL	CC-ICT	22222222-2222-2222-2222-222222222201	22222222-2222-2222-2222-222222222201	SOLO	3	Lorem Ipsum	2026-12-27 09:00:00+07	2027-01-30 12:00:00+07	["2026-12-27 09:00:00+07","2027-01-30 12:30:00+07")	f	0	f	\N	\N	f	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	REJECTED	\N	2026-12-25 20:11:15.631945+07	2026-12-25 20:37:23.205629+07
8dec85ec-527a-40a6-883a-147d20d18f9d	11111111-1111-1111-1111-111111111111	BKG-20270101-2D28F3	33333333-3333-3333-3333-333333333301	66666666-6666-6666-6666-666666666601	SELF	\N	OPERASIONAL	CC-ICT	22222222-2222-2222-2222-222222222201	22222222-2222-2222-2222-222222222201	Jakarta Raya	3	Meeting	2027-01-01 09:00:00+07	2027-01-02 12:00:00+07	["2027-01-01 09:00:00+07","2027-01-02 12:30:00+07")	f	0	f	\N	\N	f	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	APPROVED	GP-BKG-20270101-2D28F3-7F000D4B	2026-12-25 20:09:45.431941+07	2026-12-25 20:38:01.842214+07
2c5700d7-c971-4937-8028-024c446cbe2a	11111111-1111-1111-1111-111111111111	BKG-20270115-72517C	33333333-3333-3333-3333-333333333305	66666666-6666-6666-6666-666666666601	INTERNAL_DRIVER	44444444-4444-4444-4444-444444444401	OPERASIONAL	CC-MKT	22222222-2222-2222-2222-222222222201	22222222-2222-2222-2222-222222222201	Meeting Klien Reguler	2	\N	2027-01-15 09:00:00+07	2027-01-15 15:00:00+07	["2027-01-15 09:00:00+07","2027-01-15 15:30:00+07")	f	0	f	\N	\N	f	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	CANCELLED	\N	2026-12-25 21:49:36.144892+07	2026-12-25 21:49:36.226959+07
65cb89f8-d81f-4cd8-9101-70ffbeb3e4a0	11111111-1111-1111-1111-111111111111	BKG-20270115-FEBA81	33333333-3333-3333-3333-333333333303	66666666-6666-6666-6666-666666666601	INTERNAL_DRIVER	aa26c827-3d8f-42f1-8c30-81d99e2c803b	OPERASIONAL	CC-MKT	22222222-2222-2222-2222-222222222201	22222222-2222-2222-2222-222222222201	Kunjungan Darurat Pabrik	3	\N	2027-01-15 09:00:00+07	2027-01-15 15:00:00+07	["2027-01-15 09:00:00+07","2027-01-15 15:30:00+07")	f	0	f	\N	\N	t	Perintah langsung Direktur Riza - kunjungan darurat	33333333-3333-3333-3333-333333333302	\N	\N	\N	\N	\N	\N	\N	\N	\N	CANCELLED	GP-BKG-20270115-FEBA81-824403E5	2026-12-25 21:49:36.226959+07	2026-12-25 21:49:36.347877+07
966d38b1-de8b-49eb-9eeb-aa6f4b44aded	11111111-1111-1111-1111-111111111111	BKG-20270111-CBEBD1	33333333-3333-3333-3333-333333333301	66666666-6666-6666-6666-666666666602	INTERNAL_DRIVER	aa26c827-3d8f-42f1-8c30-81d99e2c803b	OPERASIONAL	CC-ICT	22222222-2222-2222-2222-222222222201	22222222-2222-2222-2222-222222222201	KAWANE	6	Optimasi area kerja	2027-01-11 22:00:00+07	2027-01-16 23:30:00+07	["2027-01-11 22:00:00+07","2027-01-17 00:00:00+07")	f	0	f	\N	\N	f	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	REJECTED	\N	2026-12-25 21:58:06.062179+07	2026-12-26 00:34:07.863234+07
54200eb3-0d3d-487a-aa5f-310c2ee317fe	11111111-1111-1111-1111-111111111111	BKG-20270111-A5D960	33333333-3333-3333-3333-333333333301	66666666-6666-6666-6666-666666666601	SELF	\N	PRIBADI	CC-ICT	22222222-2222-2222-2222-222222222201	22222222-2222-2222-2222-222222222201	GARUT	6	KELUARGA	2027-01-11 22:00:00+07	2027-01-13 23:30:00+07	["2027-01-11 22:00:00+07","2027-01-14 00:00:00+07")	f	0	f	\N	\N	f	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	REJECTED	\N	2026-12-25 22:02:32.021998+07	2026-12-26 00:34:11.422049+07
f0d16806-21dd-4b2b-aae4-34ee2c297d8d	11111111-1111-1111-1111-111111111111	BKG-20261231-47B71B	33333333-3333-3333-3333-333333333301	66666666-6666-6666-6666-666666666602	INTERNAL_DRIVER	7f963492-fd36-4a3e-86f8-6b4954187c0d	OPERASIONAL	CC-ICT	22222222-2222-2222-2222-222222222201	22222222-2222-2222-2222-222222222201	Kantor Cabang	3	\N	2026-12-31 10:00:00+07	2027-01-03 11:00:00+07	["2026-12-31 10:00:00+07","2027-01-03 11:30:00+07")	f	0	f	\N	\N	f	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	\N	APPROVED	GP-BKG-20261231-47B71B-22714F53	2026-12-25 21:21:56.936963+07	2026-12-26 06:12:08.146993+07
\.


--
-- Data for Name: bkg_driver_assignments; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.bkg_driver_assignments (id, tenant_id, assignment_code, driver_id, requester_id, assigned_by, assignment_type, vehicle_note, destination, trip_purpose, start_time, end_time, blocked_range, status, notes, cancel_reason, created_at, updated_at) FROM stdin;
1b948b0c-6ce0-4299-a1fa-13efb4804192	11111111-1111-1111-1111-111111111111	DRV-20270110-467762	aa26c827-3d8f-42f1-8c30-81d99e2c803b	33333333-3333-3333-3333-333333333303	33333333-3333-3333-3333-333333333302	DRIVER_ONLY	Mobil Pribadi Direktur Riza	Solo - Perjalanan Dinas	OPERASIONAL	2027-01-10 21:00:00+07	2027-01-12 18:00:00+07	["2027-01-10 21:00:00+07","2027-01-12 18:30:00+07")	CANCELLED	Smoke test penugasan supir terpisah	Cleanup smoke test	2026-12-25 20:57:58.773167+07	2026-12-25 20:57:58.941347+07
bea03e2c-6d78-4b59-8015-c2bd88d317e4	11111111-1111-1111-1111-111111111111	DRV-20261226-CBC210	aa26c827-3d8f-42f1-8c30-81d99e2c803b	33333333-3333-3333-3333-333333333303	33333333-3333-3333-3333-333333333302	DRIVER_ONLY	Mobil Pribadi Direktur Riza	Solo - Dinas Akhir Pekan	OPERASIONAL	2026-12-26 21:00:00+07	2026-12-28 18:00:00+07	["2026-12-26 21:00:00+07","2026-12-28 18:30:00+07")	CANCELLED	\N	Cleanup weekend probe	2026-12-25 21:17:14.765626+07	2026-12-25 21:17:14.78386+07
d1e5e5d9-1731-4d22-bd44-3aa60eba068e	11111111-1111-1111-1111-111111111111	DRV-20270115-45C2F5	aa26c827-3d8f-42f1-8c30-81d99e2c803b	33333333-3333-3333-3333-333333333303	33333333-3333-3333-3333-333333333302	DRIVER_ONLY	Mobil Pribadi Direksi	Kunjungan Reguler	OPERASIONAL	2027-01-15 08:00:00+07	2027-01-15 16:00:00+07	["2027-01-15 08:00:00+07","2027-01-15 16:30:00+07")	CANCELLED	\N	[EMERGENCY OVERRIDE BKG-20270115-FEBA81] Perintah langsung Direktur Riza - kunjungan darurat	2026-12-25 21:49:36.21574+07	2026-12-25 21:49:36.226959+07
492ed170-0ac0-4143-93d9-682994e994fc	11111111-1111-1111-1111-111111111111	DRV-20261230-1EDD4C	aa26c827-3d8f-42f1-8c30-81d99e2c803b	7051ff2f-e943-4368-8115-1e26c46f0e94	33333333-3333-3333-3333-333333333301	DRIVER_ONLY	Mobil Pribadi Direksi	aaa	OPERASIONAL	2026-12-30 08:00:00+07	2026-12-31 17:00:00+07	["2026-12-30 08:00:00+07","2026-12-31 17:30:00+07")	COMPLETED	3edtet	\N	2026-12-26 01:04:50.941044+07	2026-12-26 01:06:26.03248+07
cbe366f5-431e-40aa-a95a-ef712632a537	11111111-1111-1111-1111-111111111111	DRV-20261228-23A94A	aa26c827-3d8f-42f1-8c30-81d99e2c803b	39fcc1f7-cdc7-4a51-a71b-6a5c2d651bbe	33333333-3333-3333-3333-333333333301	DRIVER_ONLY	Mobil Pribadi Direksi	SOlo	OPERASIONAL	2026-12-28 08:00:00+07	2026-12-29 17:00:00+07	["2026-12-28 08:00:00+07","2026-12-29 17:30:00+07")	COMPLETED	LOrem Ipsum	\N	2026-12-26 01:03:42.586655+07	2026-12-26 01:07:21.36414+07
2801db89-ba5a-449a-a6c5-c30c2a37dcec	11111111-1111-1111-1111-111111111111	DRV-20261223-4FC731	aa26c827-3d8f-42f1-8c30-81d99e2c803b	33333333-3333-3333-3333-333333333302	33333333-3333-3333-3333-333333333301	DRIVER_ONLY	Mobil Pribadi Direksi	solo	OPERASIONAL	2026-12-23 08:00:00+07	2026-12-23 17:00:00+07	["2026-12-23 08:00:00+07","2026-12-23 17:30:00+07")	COMPLETED	\N	\N	2026-12-26 03:21:41.01367+07	2026-12-26 03:22:01.547259+07
11e39395-a7d0-47da-beec-e364152e02eb	11111111-1111-1111-1111-111111111111	DRV-20261227-DBA04F	aa26c827-3d8f-42f1-8c30-81d99e2c803b	5b030c67-6653-4ae7-8767-90a9f87b436b	33333333-3333-3333-3333-333333333301	DRIVER_ONLY	Mobil Pribadi Direksi	aa	OPERASIONAL	2026-12-27 08:00:00+07	2026-12-27 17:00:00+07	["2026-12-27 08:00:00+07","2026-12-27 17:30:00+07")	COMPLETED	aaa	\N	2026-12-26 03:24:16.046456+07	2026-12-26 03:24:34.378639+07
5d67a2a1-e6dc-4ecf-a82e-8a0496702028	11111111-1111-1111-1111-111111111111	DRV-20270104-5C6589	7f963492-fd36-4a3e-86f8-6b4954187c0d	c0596de9-9b5f-4a75-a336-31143d8d9778	33333333-3333-3333-3333-333333333301	DRIVER_ONLY	Mobil Pribadi Direksi	AAA	OPERASIONAL	2027-01-04 08:00:00+07	2027-01-04 17:00:00+07	["2027-01-04 08:00:00+07","2027-01-04 17:30:00+07")	SCHEDULED	AAAAAA	\N	2026-12-26 05:30:10.047508+07	2026-12-26 05:30:10.047508+07
e504beb2-6482-4afb-b44f-cb7ea4576b68	11111111-1111-1111-1111-111111111111	DRV-20270104-91A32B	86b39e96-abd5-40a2-af82-ec0ba9826911	5b030c67-6653-4ae7-8767-90a9f87b436b	33333333-3333-3333-3333-333333333301	DRIVER_ONLY	Mobil Pribadi Direksi	AAA	OPERASIONAL	2027-01-04 08:00:00+07	2027-01-04 17:00:00+07	["2027-01-04 08:00:00+07","2027-01-04 17:30:00+07")	SCHEDULED	AAA	\N	2026-12-26 03:26:46.900039+07	2026-12-26 05:48:13.470107+07
\.


--
-- Data for Name: bkg_sop_workflows; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.bkg_sop_workflows (id, tenant_id, booking_id, is_out_of_town, approval_track, requires_gps_tracking, sop_stage, pre_checkout_by, pre_checkout_channel, pre_checkout_completed_at, pre_checkout_odometer_km, pre_checkout_fuel_pct, pre_checkout_etoll_balance, pre_checkout_checklist_json, pre_checkout_photo_urls, gate_checkout_at, gate_checkout_by, keys_handed_out_at, gate_returned_at, gate_returned_by, gate_return_qr_scanned, post_checkin_by, post_checkin_completed_at, post_checkin_odometer_km, post_checkin_fuel_pct, post_checkin_etoll_balance, post_checkin_photo_urls, post_checkin_notes, keys_returned_at, keys_received_by, last_telemetry_at, gps_offline_incidents_count, gps_alert_last_sent_at, key_timeout_alert_sent_at, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: emp_driver; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.emp_driver (id, tenant_id, user_id, home_pool_id, sim_type, is_available, created_at, updated_at) FROM stdin;
86b39e96-abd5-40a2-af82-ec0ba9826911	11111111-1111-1111-1111-111111111111	a6f53740-adf3-4717-b71d-8ad705be1fb8	\N	\N	t	2026-12-25 19:22:18.747752+07	2026-12-26 01:15:54.574333+07
3e03252f-ca96-4693-ad6f-382310ce5817	11111111-1111-1111-1111-111111111111	655d3394-6ccd-43cf-9909-819d1995e870	\N	\N	t	2026-12-25 19:22:18.747752+07	2026-12-26 01:15:54.574333+07
5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	11111111-1111-1111-1111-111111111111	74fa6ac1-7fe7-417f-b7cc-5b8445bb2c19	\N	\N	t	2026-12-25 19:22:18.747752+07	2026-12-26 01:15:54.574333+07
33de40c1-4d3a-4a6b-b7a7-6298d029522a	11111111-1111-1111-1111-111111111111	1430cf68-cf7d-4337-9730-04cdadd533a2	\N	\N	t	2026-12-25 19:22:18.747752+07	2026-12-26 01:15:54.574333+07
7f963492-fd36-4a3e-86f8-6b4954187c0d	11111111-1111-1111-1111-111111111111	31cfc7fb-cb98-4837-aab9-09d7c8b37820	\N	\N	t	2026-12-25 19:22:18.747752+07	2026-12-26 01:15:54.574333+07
aa26c827-3d8f-42f1-8c30-81d99e2c803b	11111111-1111-1111-1111-111111111111	65abe0c6-f934-4ed0-ad39-c12ede4e2068	\N	\N	t	2026-12-25 19:22:18.747752+07	2026-12-26 01:15:54.574333+07
44444444-4444-4444-4444-444444444401	11111111-1111-1111-1111-111111111111	33333333-3333-3333-3333-333333333306	22222222-2222-2222-2222-222222222201	SIM A	f	2026-12-22 16:51:47.209783+07	2026-12-26 01:50:41.141144+07
\.


--
-- Data for Name: emp_driver_schedules; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.emp_driver_schedules (id, tenant_id, driver_id, schedule_type, time_range, hris_ref_id, notes, synced_at) FROM stdin;
6da7ff26-a07d-4287-a923-4badc9836834	11111111-1111-1111-1111-111111111111	7f963492-fd36-4a3e-86f8-6b4954187c0d	OFF	["2027-01-09 00:00:00+07","2027-01-10 00:00:00+07")	REG:13:20270109	Libur Akhir Pekan (Sabtu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
44cf92b0-e50a-44b3-b99b-aace3ee40a15	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	OFF	["2026-12-19 00:00:00+07","2026-12-20 00:00:00+07")	REG:99:20261219	Libur Akhir Pekan (Sabtu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
51548c59-f8e1-4aec-a9cf-c06b18a7983f	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	OFF	["2026-12-20 00:00:00+07","2026-12-21 00:00:00+07")	REG:99:20261220	Libur Akhir Pekan (Minggu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
e9b26749-0e4d-4133-9bf9-4390822406bb	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	SHIFT	["2026-12-21 07:33:01+07","2026-12-21 16:33:01+07")	ABS:72d3eb1d-4fe8-beab-52fb-f1eee1689ffd	Kelalaian Absensi	2026-12-26 01:15:54.574333+07
13276c9b-b66f-4d9f-a7e1-1387d3185c8e	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	SHIFT	["2026-12-21 08:00:00+07","2026-12-21 17:00:00+07")	REG:99:20261221	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
f2b2a63d-9ae2-436d-94a1-fb3e55b09433	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	SHIFT	["2026-12-22 07:28:01+07","2026-12-22 16:28:01+07")	ABS:40bc7852-d6c0-fd61-b7f0-2b0c74adccdf	Kelalaian Absensi	2026-12-26 01:15:54.574333+07
6ce704db-62b8-4e63-a01d-ac1bebc22e2d	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	SHIFT	["2027-01-07 08:00:00+07","2027-01-07 17:00:00+07")	REG:99:20270107	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
d1936149-eb94-465b-b897-945955caa674	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	SHIFT	["2027-01-08 08:00:00+07","2027-01-08 17:00:00+07")	REG:99:20270108	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
05437e26-425b-4c59-8210-b01e60515e60	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	OFF	["2027-01-09 00:00:00+07","2027-01-10 00:00:00+07")	REG:99:20270109	Libur Akhir Pekan (Sabtu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
c014d266-75bf-463f-ae99-ffdd192fe1cb	11111111-1111-1111-1111-111111111111	86b39e96-abd5-40a2-af82-ec0ba9826911	OFF	["2026-12-19 00:00:00+07","2026-12-20 00:00:00+07")	REG:224:20261219	Libur Akhir Pekan (Sabtu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
0eaffd05-7264-48fa-82d8-5f47f3ae0398	11111111-1111-1111-1111-111111111111	86b39e96-abd5-40a2-af82-ec0ba9826911	OFF	["2026-12-20 00:00:00+07","2026-12-21 00:00:00+07")	REG:224:20261220	Libur Akhir Pekan (Minggu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
41d5c0f0-0b86-4b5f-b476-0f730b8d3c1f	11111111-1111-1111-1111-111111111111	86b39e96-abd5-40a2-af82-ec0ba9826911	SHIFT	["2026-12-21 06:43:20+07","2026-12-21 15:43:20+07")	ABS:faeda160-1bad-c628-b3ff-b72891bee2bc	Kelalaian Absensi	2026-12-26 01:15:54.574333+07
ec4a5d64-1648-4ce2-817a-e7265c50a353	11111111-1111-1111-1111-111111111111	86b39e96-abd5-40a2-af82-ec0ba9826911	SHIFT	["2026-12-21 08:00:00+07","2026-12-21 17:00:00+07")	REG:224:20261221	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
7153f4bf-491e-45af-9db2-7b4358570c9e	11111111-1111-1111-1111-111111111111	86b39e96-abd5-40a2-af82-ec0ba9826911	SHIFT	["2026-12-22 08:00:00+07","2026-12-22 17:00:00+07")	REG:224:20261222	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
959c17d2-eea4-495c-9722-d72b05f87e7c	11111111-1111-1111-1111-111111111111	86b39e96-abd5-40a2-af82-ec0ba9826911	SHIFT	["2026-12-23 08:00:00+07","2026-12-23 17:00:00+07")	REG:224:20261223	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
84a2967a-f602-4323-b976-34b28b1c438a	11111111-1111-1111-1111-111111111111	86b39e96-abd5-40a2-af82-ec0ba9826911	OFF	["2026-12-24 00:00:00+07","2026-12-25 00:00:00+07")	REG:224:20261224	Cuti Bersama Libur Natal - Cuti Bersama Libur Natal	2026-12-26 01:15:54.574333+07
fefa91d8-4d9e-4452-9bcd-f18fa189e54a	11111111-1111-1111-1111-111111111111	86b39e96-abd5-40a2-af82-ec0ba9826911	OFF	["2026-12-25 00:00:00+07","2026-12-26 00:00:00+07")	REG:224:20261225	Hari Raya Natal - Hari Raya Natal	2026-12-26 01:15:54.574333+07
3826f0d9-aa10-4574-ab8e-27af11ac980b	11111111-1111-1111-1111-111111111111	86b39e96-abd5-40a2-af82-ec0ba9826911	OFF	["2026-12-26 00:00:00+07","2026-12-27 00:00:00+07")	REG:224:20261226	Libur Akhir Pekan (Sabtu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
e28a9a69-a33d-4b43-b695-ff9ee5b84807	11111111-1111-1111-1111-111111111111	86b39e96-abd5-40a2-af82-ec0ba9826911	OFF	["2026-12-27 00:00:00+07","2026-12-28 00:00:00+07")	REG:224:20261227	Libur Akhir Pekan (Minggu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
cde7b8e6-d4d5-472b-ae5e-fed7a340ad92	11111111-1111-1111-1111-111111111111	86b39e96-abd5-40a2-af82-ec0ba9826911	SHIFT	["2026-12-28 08:00:00+07","2026-12-28 17:00:00+07")	REG:224:20261228	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
05e2c2da-9e3f-49ec-abec-ff5de0f11d72	11111111-1111-1111-1111-111111111111	86b39e96-abd5-40a2-af82-ec0ba9826911	SHIFT	["2026-12-29 08:00:00+07","2026-12-29 17:00:00+07")	REG:224:20261229	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
a5a3eedd-666b-4730-9589-bbb4d604267e	11111111-1111-1111-1111-111111111111	86b39e96-abd5-40a2-af82-ec0ba9826911	SHIFT	["2026-12-30 08:00:00+07","2026-12-30 17:00:00+07")	REG:224:20261230	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
b52c7444-4381-4502-b49e-a5f5b4c5c119	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	SHIFT	["2026-12-18 07:43:33+07","2026-12-18 16:00:32+07")	ABS:733b5c7a-e1db-56c1-c669-061be22ce423	\N	2026-12-25 19:51:27.079758+07
118cb2c5-b1ef-4248-b3d6-31a3da4782c5	11111111-1111-1111-1111-111111111111	7f963492-fd36-4a3e-86f8-6b4954187c0d	SHIFT	["2026-12-18 07:40:24+07","2026-12-18 16:51:20+07")	ABS:0e38ec1d-a257-b7e5-a85c-3ddc57c0cb1d	\N	2026-12-25 19:51:27.079758+07
9c8edacc-148f-401f-a812-c4e6d089419a	11111111-1111-1111-1111-111111111111	7f963492-fd36-4a3e-86f8-6b4954187c0d	SHIFT	["2026-12-18 08:00:00+07","2026-12-18 17:00:00+07")	REG:13:20261218	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-25 19:51:27.079758+07
2e557679-1d1b-4b2a-b787-ea3f66e1046d	11111111-1111-1111-1111-111111111111	7f963492-fd36-4a3e-86f8-6b4954187c0d	OFF	["2026-12-19 00:00:00+07","2026-12-20 00:00:00+07")	REG:13:20261219	Libur Akhir Pekan (Sabtu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
1ddef942-90de-4919-a26f-955bfa085aa7	11111111-1111-1111-1111-111111111111	7f963492-fd36-4a3e-86f8-6b4954187c0d	OFF	["2026-12-20 00:00:00+07","2026-12-21 00:00:00+07")	REG:13:20261220	Libur Akhir Pekan (Minggu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
bf8f97bd-1a22-4729-b41c-4fd40d485385	11111111-1111-1111-1111-111111111111	7f963492-fd36-4a3e-86f8-6b4954187c0d	SHIFT	["2026-12-21 07:37:23+07","2026-12-21 17:11:20+07")	ABS:9fcbb272-ef0e-c954-8225-f2475d2a8019	\N	2026-12-26 01:15:54.574333+07
7b3fefeb-fb1d-47ee-bdf9-8ad5774c46ef	11111111-1111-1111-1111-111111111111	7f963492-fd36-4a3e-86f8-6b4954187c0d	SHIFT	["2026-12-21 08:00:00+07","2026-12-21 17:00:00+07")	REG:13:20261221	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
56ec6b67-3475-4332-96fb-cf64e22e3e99	11111111-1111-1111-1111-111111111111	7f963492-fd36-4a3e-86f8-6b4954187c0d	LEAVE	["2026-12-22 00:00:00+07","2026-12-23 00:00:00+07")	ABS:d3f21353-c4fb-00d4-ac98-42f9006109b7	Cuti Tahunan - ada keperluan keluarga	2026-12-26 01:15:54.574333+07
9828f2a9-78e7-4319-ac61-dd094a5d072f	11111111-1111-1111-1111-111111111111	7f963492-fd36-4a3e-86f8-6b4954187c0d	SHIFT	["2026-12-22 08:00:00+07","2026-12-22 17:00:00+07")	REG:13:20261222	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
a3475920-b8c6-4b5e-9ae6-7ab7d919e104	11111111-1111-1111-1111-111111111111	7f963492-fd36-4a3e-86f8-6b4954187c0d	SHIFT	["2026-12-23 07:39:28+07","2026-12-23 17:17:16+07")	ABS:59cd8772-cc2d-0f83-93e0-a49dc46cf550	\N	2026-12-26 01:15:54.574333+07
7a423df9-58e5-48cc-81f6-489c26d1c8dc	11111111-1111-1111-1111-111111111111	7f963492-fd36-4a3e-86f8-6b4954187c0d	SHIFT	["2026-12-23 08:00:00+07","2026-12-23 17:00:00+07")	REG:13:20261223	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
eb8a1bf8-4417-467c-82d1-2be9c792b0a6	11111111-1111-1111-1111-111111111111	7f963492-fd36-4a3e-86f8-6b4954187c0d	OFF	["2026-12-24 00:00:00+07","2026-12-25 00:00:00+07")	REG:13:20261224	Cuti Bersama Libur Natal - Cuti Bersama Libur Natal	2026-12-26 01:15:54.574333+07
6234c45f-5fd6-45e1-8823-70151682e75b	11111111-1111-1111-1111-111111111111	7f963492-fd36-4a3e-86f8-6b4954187c0d	OFF	["2026-12-25 00:00:00+07","2026-12-26 00:00:00+07")	REG:13:20261225	Hari Raya Natal - Hari Raya Natal	2026-12-26 01:15:54.574333+07
183f01f7-8ae1-4b5a-896f-3229bedb1d9c	11111111-1111-1111-1111-111111111111	86b39e96-abd5-40a2-af82-ec0ba9826911	SHIFT	["2026-12-31 08:00:00+07","2026-12-31 17:00:00+07")	REG:224:20261231	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
7eff3973-62f7-491a-86bb-c532ce1115b5	11111111-1111-1111-1111-111111111111	86b39e96-abd5-40a2-af82-ec0ba9826911	OFF	["2027-01-01 00:00:00+07","2027-01-02 00:00:00+07")	REG:224:20270101	Tahun Baru 2027 Masehi - Tahun Baru 2027 Masehi	2026-12-26 01:15:54.574333+07
fcd01a10-3dd6-4324-a7f1-58ad8a0d38de	11111111-1111-1111-1111-111111111111	86b39e96-abd5-40a2-af82-ec0ba9826911	OFF	["2027-01-02 00:00:00+07","2027-01-03 00:00:00+07")	REG:224:20270102	Libur Akhir Pekan (Sabtu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
f3457a3d-aeff-4564-90c1-f845106b370e	11111111-1111-1111-1111-111111111111	86b39e96-abd5-40a2-af82-ec0ba9826911	OFF	["2027-01-03 00:00:00+07","2027-01-04 00:00:00+07")	REG:224:20270103	Libur Akhir Pekan (Minggu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
77853622-608c-4cc0-9561-ff9329d4357b	11111111-1111-1111-1111-111111111111	86b39e96-abd5-40a2-af82-ec0ba9826911	SHIFT	["2027-01-04 08:00:00+07","2027-01-04 17:00:00+07")	REG:224:20270104	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
fd7679a7-9092-4d43-85d4-36efecf6ee88	11111111-1111-1111-1111-111111111111	86b39e96-abd5-40a2-af82-ec0ba9826911	OFF	["2027-01-05 00:00:00+07","2027-01-06 00:00:00+07")	REG:224:20270105	Isra Mikraj Nabi Muhammad S.A.W.\r\n1448 Hijirah - Isra Mikraj Nabi Muhammad S.A.W.\r\n1448 Hijirah	2026-12-26 01:15:54.574333+07
6e5544fe-a0c8-4493-b127-257d9aa783d8	11111111-1111-1111-1111-111111111111	86b39e96-abd5-40a2-af82-ec0ba9826911	SHIFT	["2027-01-06 08:00:00+07","2027-01-06 17:00:00+07")	REG:224:20270106	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
395a1f12-5980-4f84-b66b-d6af8285bd80	11111111-1111-1111-1111-111111111111	86b39e96-abd5-40a2-af82-ec0ba9826911	SHIFT	["2027-01-07 08:00:00+07","2027-01-07 17:00:00+07")	REG:224:20270107	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
3e301db2-ad8c-409b-8df7-3fa75f2f04a2	11111111-1111-1111-1111-111111111111	86b39e96-abd5-40a2-af82-ec0ba9826911	SHIFT	["2027-01-08 08:00:00+07","2027-01-08 17:00:00+07")	REG:224:20270108	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
7dbe99b2-3b9e-4366-9490-1d1e3618bb0e	11111111-1111-1111-1111-111111111111	86b39e96-abd5-40a2-af82-ec0ba9826911	OFF	["2027-01-09 00:00:00+07","2027-01-10 00:00:00+07")	REG:224:20270109	Libur Akhir Pekan (Sabtu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
4bcf45ba-add0-401d-a59d-3a5a2b6c3cc1	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	SHIFT	["2026-12-19 05:51:23+07","2026-12-19 14:53:49+07")	ABS:1caafacb-15cc-04ef-7765-c2362d68ac65	\N	2026-12-26 01:15:54.574333+07
1b70ae94-5ff5-4705-ab57-afca34ca1885	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	SHIFT	["2026-12-19 07:45:00+07","2026-12-19 12:15:00+07")	SHF:125611	AS | ADM SEG-S1	2026-12-26 01:15:54.574333+07
90db2e52-3cb7-4861-bc82-fccf67aa1c65	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	OFF	["2026-12-20 00:00:00+07","2026-12-21 00:00:00+07")	SHF:125612	Day Off	2026-12-26 01:15:54.574333+07
ed786d54-ee0a-4652-9202-1e25a30bd266	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	SHIFT	["2026-12-21 07:42:57+07","2026-12-21 16:01:04+07")	ABS:fdc8d1c5-4e57-bd60-fb68-7fe538486fcd	\N	2026-12-26 01:15:54.574333+07
435508dc-4822-4309-9f5e-0d70ccad482d	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	SHIFT	["2026-12-21 07:45:00+07","2026-12-21 16:00:00+07")	SHF:125613	AS | ADM SEG	2026-12-26 01:15:54.574333+07
1f9c147d-6936-4c06-8181-a2042b652df8	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	SHIFT	["2026-12-22 07:45:00+07","2026-12-22 16:00:00+07")	SHF:125614	AS | ADM SEG	2026-12-26 01:15:54.574333+07
d9c6f4b0-a44a-4897-b3bd-841518effed2	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	SHIFT	["2026-12-23 07:36:08+07","2026-12-23 16:00:11+07")	ABS:a9188332-b24f-e8ed-d10c-f78ddccd95d7	\N	2026-12-26 01:15:54.574333+07
8d7a9ab2-0555-43b2-9368-c5acd5438dec	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	SHIFT	["2026-12-23 07:45:00+07","2026-12-23 16:00:00+07")	SHF:125615	AS | ADM SEG	2026-12-26 01:15:54.574333+07
10c6998f-e672-4c02-9e7c-00862f87c8b5	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	SHIFT	["2026-12-24 06:42:20+07","2026-12-24 12:01:34+07")	ABS:3d5238b7-8511-da84-5e65-ca123650f437	\N	2026-12-26 01:15:54.574333+07
860938bf-d3a4-47c5-b7da-cf8b0a1fb61f	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	OFF	["2026-12-24 00:00:00+07","2026-12-25 00:00:00+07")	SHF:125616	AS | ADM SEG - Cuti Bersama Libur Natal	2026-12-26 01:15:54.574333+07
71b21435-0499-4b73-a7ae-1aa8217c70c2	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	SHIFT	["2026-12-25 06:44:40+07","2026-12-25 13:01:08+07")	ABS:1c1877ae-1f6f-193b-e89e-c0f23866e76c	\N	2026-12-26 01:15:54.574333+07
b71ddea4-b9ef-478c-bc78-706c8d0503e0	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	OFF	["2026-12-25 00:00:00+07","2026-12-26 00:00:00+07")	SHF:125617	AS | ADM SEG - Hari Raya Natal	2026-12-26 01:15:54.574333+07
0d0a4206-9ff0-4cab-ba96-c2073808b6be	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	SHIFT	["2026-12-26 07:45:00+07","2026-12-26 12:15:00+07")	SHF:125618	AS | ADM SEG-S1	2026-12-26 01:15:54.574333+07
b13c8ed4-0cb4-4707-9f90-eeeed891fdb0	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	OFF	["2026-12-27 00:00:00+07","2026-12-28 00:00:00+07")	SHF:125619	Day Off	2026-12-26 01:15:54.574333+07
8eb76346-c5dd-49b9-b5f5-a30848d7c5d0	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	SHIFT	["2026-12-28 07:45:00+07","2026-12-28 16:00:00+07")	SHF:144741	AS | ADM SEG	2026-12-26 01:15:54.574333+07
70d9a28a-1ec6-486d-be3a-21d246769028	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	SHIFT	["2026-12-29 07:45:00+07","2026-12-29 16:00:00+07")	SHF:144742	AS | ADM SEG	2026-12-26 01:15:54.574333+07
a39d44f2-4b5d-4ee8-a706-a67b17cf14af	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	SHIFT	["2026-12-22 08:00:00+07","2026-12-22 17:00:00+07")	REG:99:20261222	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
78892dce-a8aa-4a80-a6ad-935b11e2e3da	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	SHIFT	["2026-12-23 07:34:01+07","2026-12-23 17:00:30+07")	ABS:79762d7b-b46e-08d0-3a4f-991ffa9b2da1	\N	2026-12-26 01:15:54.574333+07
edfac3ea-d5d6-4592-afe1-0f8bbae8a44c	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	SHIFT	["2026-12-23 08:00:00+07","2026-12-23 17:00:00+07")	REG:99:20261223	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
f6308e97-2466-4983-b14b-1dca57e6dbd0	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	SHIFT	["2026-12-24 07:44:57+07","2026-12-24 19:48:46+07")	ABS:fa7bcc28-f9ee-4cfe-9754-a9421d0efffc	\N	2026-12-26 01:15:54.574333+07
6d39bc58-f2e8-4705-89a5-d52c06e403fd	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	OFF	["2026-12-24 00:00:00+07","2026-12-25 00:00:00+07")	REG:99:20261224	Cuti Bersama Libur Natal - Cuti Bersama Libur Natal	2026-12-26 01:15:54.574333+07
0f916988-d000-4f98-9966-931d0022ddc0	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	OFF	["2026-12-25 00:00:00+07","2026-12-26 00:00:00+07")	REG:99:20261225	Hari Raya Natal - Hari Raya Natal	2026-12-26 01:15:54.574333+07
279f75ef-d28f-4e4d-a0e8-9d8cb6c6a4ad	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	OFF	["2026-12-26 00:00:00+07","2026-12-27 00:00:00+07")	REG:99:20261226	Libur Akhir Pekan (Sabtu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
39278185-bd64-4c8f-bde7-2f4b90477468	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	OFF	["2026-12-27 00:00:00+07","2026-12-28 00:00:00+07")	REG:99:20261227	Libur Akhir Pekan (Minggu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
4e069d91-5a44-4c57-bc03-bff519f1f0ac	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	SHIFT	["2026-12-28 08:00:00+07","2026-12-28 17:00:00+07")	REG:99:20261228	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
95a37ab6-251e-4107-8905-2ab6c293e377	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	SHIFT	["2026-12-29 08:00:00+07","2026-12-29 17:00:00+07")	REG:99:20261229	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
ff360c15-de1c-40a1-8fbc-a887bde6e9fe	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	SHIFT	["2026-12-30 08:00:00+07","2026-12-30 17:00:00+07")	REG:99:20261230	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
1291977e-74e6-42cb-866a-2e97cdd3e27a	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	SHIFT	["2026-12-31 08:00:00+07","2026-12-31 17:00:00+07")	REG:99:20261231	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
4fde95b0-8f23-461e-bd81-49e7eb92899e	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	OFF	["2027-01-01 00:00:00+07","2027-01-02 00:00:00+07")	REG:99:20270101	Tahun Baru 2027 Masehi - Tahun Baru 2027 Masehi	2026-12-26 01:15:54.574333+07
f0af39c1-885e-4016-bf03-2e5a8a516baa	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	OFF	["2027-01-02 00:00:00+07","2027-01-03 00:00:00+07")	REG:99:20270102	Libur Akhir Pekan (Sabtu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
b322b96c-3347-46dd-bd08-92cb98ce38fe	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	OFF	["2027-01-03 00:00:00+07","2027-01-04 00:00:00+07")	REG:99:20270103	Libur Akhir Pekan (Minggu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
0548b4f2-d02a-4aec-ba44-31cd98f6e5b0	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	SHIFT	["2027-01-04 08:00:00+07","2027-01-04 17:00:00+07")	REG:99:20270104	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
8a5c8e72-47d4-481d-b31a-9b4a8b2e88f7	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	OFF	["2027-01-05 00:00:00+07","2027-01-06 00:00:00+07")	REG:99:20270105	Isra Mikraj Nabi Muhammad S.A.W.\r\n1448 Hijirah - Isra Mikraj Nabi Muhammad S.A.W.\r\n1448 Hijirah	2026-12-26 01:15:54.574333+07
bb12730c-902e-4842-9f51-276afd7de27c	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	SHIFT	["2027-01-06 08:00:00+07","2027-01-06 17:00:00+07")	REG:99:20270106	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
5e9366c4-2c7f-4a04-8947-03f8787036db	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	SHIFT	["2026-12-30 07:45:00+07","2026-12-30 16:00:00+07")	SHF:144743	AS | ADM SEG	2026-12-26 01:15:54.574333+07
812b3e55-9f3f-4b4f-83c6-c4a6a5852706	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	SHIFT	["2026-12-31 07:45:00+07","2026-12-31 16:00:00+07")	SHF:144744	AS | ADM SEG	2026-12-26 01:15:54.574333+07
1c07f48a-d1dd-4bf3-9cde-f9df7716e510	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	OFF	["2027-01-01 00:00:00+07","2027-01-02 00:00:00+07")	SHF:144745	AS | ADM SEG - Tahun Baru 2027 Masehi	2026-12-26 01:15:54.574333+07
2d412424-8cfe-40ca-9a9d-446ddc3ffbdc	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	SHIFT	["2027-01-02 07:45:00+07","2027-01-02 12:15:00+07")	SHF:144746	AS | ADM SEG-S1	2026-12-26 01:15:54.574333+07
fdad0d39-356d-4769-9b3b-75e46d683fd9	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	OFF	["2027-01-03 00:00:00+07","2027-01-04 00:00:00+07")	SHF:144747	Day Off	2026-12-26 01:15:54.574333+07
56e4931b-a983-4677-9eea-edbe5c2740e3	11111111-1111-1111-1111-111111111111	86b39e96-abd5-40a2-af82-ec0ba9826911	SHIFT	["2026-12-18 07:26:35+07","2026-12-18 16:26:35+07")	ABS:87e77867-ea7b-572a-e7fb-bb57505fd915	Kelalaian Absensi	2026-12-25 19:51:27.079758+07
d95fb701-9979-4bb1-b8d8-048cdc5dab8a	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	SHIFT	["2027-01-04 08:00:00+07","2027-01-04 17:00:00+07")	REG:1329:20270104	Jam Kerja Reguler (P3) - Admin Produksi	2026-12-26 01:15:54.574333+07
4af68c94-3e5f-4f74-b233-7174a9b18008	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	OFF	["2027-01-05 00:00:00+07","2027-01-06 00:00:00+07")	REG:1329:20270105	Isra Mikraj Nabi Muhammad S.A.W.\r\n1448 Hijirah - Isra Mikraj Nabi Muhammad S.A.W.\r\n1448 Hijirah	2026-12-26 01:15:54.574333+07
c77641b2-b46d-4766-ab0e-aeda94590517	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	SHIFT	["2027-01-06 08:00:00+07","2027-01-06 17:00:00+07")	REG:1329:20270106	Jam Kerja Reguler (P3) - Admin Produksi	2026-12-26 01:15:54.574333+07
4d499d91-1392-4c01-8e0a-46fb90606626	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	SHIFT	["2027-01-07 08:00:00+07","2027-01-07 17:00:00+07")	REG:1329:20270107	Jam Kerja Reguler (P3) - Admin Produksi	2026-12-26 01:15:54.574333+07
195ae5a3-3f7d-4ff7-9678-978c2f0afa0b	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	SHIFT	["2027-01-08 08:00:00+07","2027-01-08 17:00:00+07")	REG:1329:20270108	Jam Kerja Reguler (P3) - Admin Produksi	2026-12-26 01:15:54.574333+07
1d661b21-4de7-481f-be60-367ef3585354	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	SHIFT	["2027-01-09 08:00:00+07","2027-01-09 17:00:00+07")	REG:1329:20270109	Jam Kerja Reguler (P3) - Admin Produksi	2026-12-26 01:15:54.574333+07
2486c74e-2225-4ab0-aea7-682668e0402b	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	OFF	["2026-12-19 00:00:00+07","2026-12-20 00:00:00+07")	REG:2181:20261219	Libur Akhir Pekan (Sabtu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
61b64a95-522c-4558-8560-f330b0bf4d48	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	OFF	["2026-12-20 00:00:00+07","2026-12-21 00:00:00+07")	REG:2181:20261220	Libur Akhir Pekan (Minggu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
4f41fe45-3ac6-41dd-b560-f9c340d11974	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	SHIFT	["2026-12-21 07:09:22+07","2026-12-21 17:04:50+07")	ABS:67358250-c606-752d-dc8c-059971e29a5d	\N	2026-12-26 01:15:54.574333+07
ee8d1d85-8e9d-4af8-99be-2d10c845d2f6	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	SHIFT	["2026-12-21 08:00:00+07","2026-12-21 17:00:00+07")	REG:2181:20261221	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
8df40433-4071-42d3-b8f7-339e3b15a547	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	SHIFT	["2026-12-22 07:31:15+07","2026-12-22 17:04:36+07")	ABS:690f8682-7204-d4cd-3384-30cf188556b6	\N	2026-12-26 01:15:54.574333+07
993160e7-cd52-4312-9e06-5bf6b5b1fe51	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	SHIFT	["2026-12-22 08:00:00+07","2026-12-22 17:00:00+07")	REG:2181:20261222	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
eb063062-bcae-42e2-87ae-3e865468f21a	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	SHIFT	["2026-12-23 06:39:37+07","2026-12-23 17:13:31+07")	ABS:ebe55505-f5da-6b11-fc4b-b70e158d5947	\N	2026-12-26 01:15:54.574333+07
657f1a37-29e1-44ee-9f76-2cebdf9bb422	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	SHIFT	["2026-12-23 08:00:00+07","2026-12-23 17:00:00+07")	REG:2181:20261223	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
8e636cc6-d267-4632-bcf6-7e1dfd38e7da	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	SHIFT	["2026-12-24 07:17:51+07","2026-12-24 22:09:36+07")	ABS:637a0a2b-1f96-474f-b90d-4819d47f421d	\N	2026-12-26 01:15:54.574333+07
cb71bd55-c322-4a23-b96a-9e126d2eb8c3	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	SHIFT	["2026-12-28 08:00:00+07","2026-12-28 17:00:00+07")	REG:2181:20261228	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
a7c9fe6a-e8a1-4985-a766-cbd6c5c21c34	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	SHIFT	["2026-12-29 08:00:00+07","2026-12-29 17:00:00+07")	REG:2181:20261229	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
5275dbd5-eebe-4783-bca5-2881d3f5d69f	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	SHIFT	["2026-12-30 08:00:00+07","2026-12-30 17:00:00+07")	REG:2181:20261230	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
e1ce8396-3cb1-4af1-a809-ccd2f8980d32	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	SHIFT	["2026-12-31 08:00:00+07","2026-12-31 17:00:00+07")	REG:2181:20261231	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
ba694ea1-8020-4e7a-b6fb-3b4cd686d567	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	OFF	["2027-01-01 00:00:00+07","2027-01-02 00:00:00+07")	REG:2181:20270101	Tahun Baru 2027 Masehi - Tahun Baru 2027 Masehi	2026-12-26 01:15:54.574333+07
277adff2-032d-4c07-8bc2-25426e1433a8	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	OFF	["2027-01-02 00:00:00+07","2027-01-03 00:00:00+07")	REG:2181:20270102	Libur Akhir Pekan (Sabtu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
201c9c1d-1092-4395-993a-dbc6fc5ca5b0	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	OFF	["2027-01-03 00:00:00+07","2027-01-04 00:00:00+07")	REG:2181:20270103	Libur Akhir Pekan (Minggu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
54d0fcdf-5253-4e1d-9cb6-2060f1f7ece7	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	SHIFT	["2027-01-04 08:00:00+07","2027-01-04 17:00:00+07")	REG:2181:20270104	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
d6544e55-27d1-446a-ae08-1e76198b395a	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	OFF	["2027-01-05 00:00:00+07","2027-01-06 00:00:00+07")	REG:2181:20270105	Isra Mikraj Nabi Muhammad S.A.W.\r\n1448 Hijirah - Isra Mikraj Nabi Muhammad S.A.W.\r\n1448 Hijirah	2026-12-26 01:15:54.574333+07
9a1802fc-a329-40e9-9f2d-63560b25fdb0	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	SHIFT	["2027-01-06 08:00:00+07","2027-01-06 17:00:00+07")	REG:2181:20270106	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
b1acedb0-b284-4c49-a674-40ccea481466	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	SHIFT	["2027-01-07 08:00:00+07","2027-01-07 17:00:00+07")	REG:2181:20270107	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
56f798e6-f364-40ff-9a45-1d7bd4713a4e	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	SHIFT	["2027-01-08 08:00:00+07","2027-01-08 17:00:00+07")	REG:2181:20270108	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
48cdc8c9-6a4b-48e7-9186-e6bbd1dc13fd	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	OFF	["2027-01-09 00:00:00+07","2027-01-10 00:00:00+07")	REG:2181:20270109	Libur Akhir Pekan (Sabtu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
6b3ff306-24a8-4f1b-a537-7a7f682cd45d	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	SHIFT	["2026-12-19 06:53:45+07","2026-12-19 13:02:34+07")	ABS:cc5e9a7a-ae01-1db6-c196-905b34752a2e	\N	2026-12-26 01:15:54.574333+07
02d3b3fc-cf2a-48de-9152-0c2ba4f39ef6	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	SHIFT	["2026-12-19 07:00:00+07","2026-12-19 13:00:00+07")	SHF:142185	P1 | Produksi 1S	2026-12-26 01:15:54.574333+07
09329c97-6f49-4bad-853e-9ef68ddc73e5	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	OFF	["2026-12-20 00:00:00+07","2026-12-21 00:00:00+07")	SHF:127412	Day Off	2026-12-26 01:15:54.574333+07
64644c5d-3d70-4ee1-9776-566652b24f57	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	SICK	["2026-12-21 00:00:00+07","2026-12-22 00:00:00+07")	ABS:5ef09372-d416-a071-9d50-dabe0cd31502	Sakit dengan Keterangan Dokter	2026-12-26 01:15:54.574333+07
4f61ccd1-a704-48d5-9076-bdf80b1aad64	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	SHIFT	["2026-12-21 07:00:00+07","2026-12-21 15:00:00+07")	SHF:145947	P1 | Produksi 1	2026-12-26 01:15:54.574333+07
64305da5-7a41-49f3-be46-ce045a2e5789	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	SHIFT	["2026-12-22 06:54:02+07","2026-12-22 15:06:01+07")	ABS:b65b1b58-9d12-dabd-03fa-db603442662f	\N	2026-12-26 01:15:54.574333+07
57383a53-f6bd-4847-a464-72e96caaf5ea	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	SHIFT	["2026-12-22 07:00:00+07","2026-12-22 15:00:00+07")	SHF:145948	P1 | Produksi 1	2026-12-26 01:15:54.574333+07
3e721feb-edcd-4fac-bab5-29b179643467	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	SHIFT	["2026-12-23 06:55:51+07","2026-12-23 15:39:15+07")	ABS:72a0652a-e8d3-6276-a0a6-61aa43dac6e8	\N	2026-12-26 01:15:54.574333+07
0f7fff43-0696-4188-9eef-dd719a41f598	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	SHIFT	["2026-12-23 07:00:00+07","2026-12-23 15:00:00+07")	SHF:145949	P1 | Produksi 1	2026-12-26 01:15:54.574333+07
7c529d9e-e357-4614-b9f3-74ebc0aa6c81	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	SHIFT	["2026-12-24 06:55:54+07","2026-12-24 15:15:02+07")	ABS:e1cc11c6-8187-eb8d-718a-1d2c6e1b687a	\N	2026-12-26 01:15:54.574333+07
d4938f10-6b0c-4330-85a0-db91fc261123	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	OFF	["2026-12-24 00:00:00+07","2026-12-25 00:00:00+07")	SHF:145950	P1 | Produksi 1 - Cuti Bersama Libur Natal	2026-12-26 01:15:54.574333+07
ef7f1f2d-42e0-4c03-a280-a1a9d4f85dce	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	SHIFT	["2026-12-25 06:56:28+07","2026-12-25 15:06:31+07")	ABS:fd056c05-a8f4-ba9b-1660-e438fed3fb2e	\N	2026-12-26 01:15:54.574333+07
a3537492-5e74-4a2f-8aa8-09e682602b9f	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	OFF	["2026-12-25 00:00:00+07","2026-12-26 00:00:00+07")	SHF:145951	P1 | Produksi 1 - Hari Raya Natal	2026-12-26 01:15:54.574333+07
6e054ecf-dc28-4a83-b53b-095f7ed80c4e	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	SHIFT	["2026-12-26 07:00:00+07","2026-12-26 13:00:00+07")	SHF:145952	P1 | Produksi 1S	2026-12-26 01:15:54.574333+07
bb90e209-70a7-4f59-bc86-c8634405b416	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	OFF	["2026-12-27 00:00:00+07","2026-12-28 00:00:00+07")	SHF:127419	Day Off	2026-12-26 01:15:54.574333+07
6154175d-f150-4229-80a7-30e1bbfecacb	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	SHIFT	["2026-12-28 07:00:00+07","2026-12-28 15:00:00+07")	SHF:144993	P1 | Produksi 1	2026-12-26 01:15:54.574333+07
374941be-aebe-4d0e-9d4b-34f3787ca7ee	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	SHIFT	["2026-12-29 07:00:00+07","2026-12-29 15:00:00+07")	SHF:144994	P1 | Produksi 1	2026-12-26 01:15:54.574333+07
ec0c2f1b-e6fc-4ad4-9294-61132cfe3457	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	SHIFT	["2026-12-30 07:00:00+07","2026-12-30 15:00:00+07")	SHF:144995	P1 | Produksi 1	2026-12-26 01:15:54.574333+07
87bc2049-07b5-410d-84fb-edcfcae4ba0e	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	OFF	["2026-12-31 00:00:00+07","2027-01-01 00:00:00+07")	SHF:146195	Day Off	2026-12-26 01:15:54.574333+07
df918974-88fd-48d7-ac30-3c02240ea34e	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	OFF	["2027-01-01 00:00:00+07","2027-01-02 00:00:00+07")	SHF:144997	P1 | Produksi 1 - Tahun Baru 2027 Masehi	2026-12-26 01:15:54.574333+07
4cfc03bf-dcde-45d2-9886-faadf76c5ce2	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	SHIFT	["2027-01-02 07:00:00+07","2027-01-02 13:00:00+07")	SHF:144998	P1 | Produksi 1S	2026-12-26 01:15:54.574333+07
fb06d9cd-84b8-4695-80f1-5e0dcbd57bd9	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	OFF	["2027-01-03 00:00:00+07","2027-01-04 00:00:00+07")	SHF:144999	Day Off	2026-12-26 01:15:54.574333+07
c49c15a2-89ef-44c8-a8fe-124757055046	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	SHIFT	["2027-01-04 08:00:00+07","2027-01-04 17:00:00+07")	REG:2617:20270104	Jam Kerja Reguler (K1) - Produksi Kawane	2026-12-26 01:15:54.574333+07
68385e4b-22d0-487e-bcc2-e0a22013bed1	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	OFF	["2027-01-05 00:00:00+07","2027-01-06 00:00:00+07")	REG:2617:20270105	Isra Mikraj Nabi Muhammad S.A.W.\r\n1448 Hijirah - Isra Mikraj Nabi Muhammad S.A.W.\r\n1448 Hijirah	2026-12-26 01:15:54.574333+07
bffc1385-eeaa-438a-9370-fb7fd867bf02	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	SHIFT	["2027-01-06 08:00:00+07","2027-01-06 17:00:00+07")	REG:2617:20270106	Jam Kerja Reguler (K1) - Produksi Kawane	2026-12-26 01:15:54.574333+07
b1867858-276b-4d9d-bbb4-b3fe7f2d5498	11111111-1111-1111-1111-111111111111	7f963492-fd36-4a3e-86f8-6b4954187c0d	OFF	["2026-12-26 00:00:00+07","2026-12-27 00:00:00+07")	REG:13:20261226	Libur Akhir Pekan (Sabtu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
2e8ee278-0a63-4e0d-95ae-66b0a53b65a2	11111111-1111-1111-1111-111111111111	7f963492-fd36-4a3e-86f8-6b4954187c0d	OFF	["2026-12-27 00:00:00+07","2026-12-28 00:00:00+07")	REG:13:20261227	Libur Akhir Pekan (Minggu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
7f11363a-aed5-453f-b276-0b729c02f816	11111111-1111-1111-1111-111111111111	7f963492-fd36-4a3e-86f8-6b4954187c0d	SHIFT	["2026-12-28 08:00:00+07","2026-12-28 17:00:00+07")	REG:13:20261228	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
0613d45e-9ba8-42dc-a244-a72b6eb305e8	11111111-1111-1111-1111-111111111111	7f963492-fd36-4a3e-86f8-6b4954187c0d	SHIFT	["2026-12-29 08:00:00+07","2026-12-29 17:00:00+07")	REG:13:20261229	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
44253fe6-00e3-4746-9012-33d7b0990ac3	11111111-1111-1111-1111-111111111111	7f963492-fd36-4a3e-86f8-6b4954187c0d	SHIFT	["2026-12-30 08:00:00+07","2026-12-30 17:00:00+07")	REG:13:20261230	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
666215ce-1557-478b-be82-f419ad2608e6	11111111-1111-1111-1111-111111111111	7f963492-fd36-4a3e-86f8-6b4954187c0d	SHIFT	["2026-12-31 08:00:00+07","2026-12-31 17:00:00+07")	REG:13:20261231	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
0bd81afa-6f5b-4e5e-a47e-113ed0f57754	11111111-1111-1111-1111-111111111111	7f963492-fd36-4a3e-86f8-6b4954187c0d	OFF	["2027-01-01 00:00:00+07","2027-01-02 00:00:00+07")	REG:13:20270101	Tahun Baru 2027 Masehi - Tahun Baru 2027 Masehi	2026-12-26 01:15:54.574333+07
17116827-4410-44a6-a797-b2ba7babddea	11111111-1111-1111-1111-111111111111	7f963492-fd36-4a3e-86f8-6b4954187c0d	OFF	["2027-01-02 00:00:00+07","2027-01-03 00:00:00+07")	REG:13:20270102	Libur Akhir Pekan (Sabtu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
3919420e-3c5b-4579-bec4-90ddde558e08	11111111-1111-1111-1111-111111111111	7f963492-fd36-4a3e-86f8-6b4954187c0d	OFF	["2027-01-03 00:00:00+07","2027-01-04 00:00:00+07")	REG:13:20270103	Libur Akhir Pekan (Minggu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
f4a008b5-6897-4bd6-8ae2-d7f22f2c0563	11111111-1111-1111-1111-111111111111	7f963492-fd36-4a3e-86f8-6b4954187c0d	SHIFT	["2027-01-04 08:00:00+07","2027-01-04 17:00:00+07")	REG:13:20270104	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
23663cc2-4ca5-4983-b186-b77d40c30bac	11111111-1111-1111-1111-111111111111	7f963492-fd36-4a3e-86f8-6b4954187c0d	OFF	["2027-01-05 00:00:00+07","2027-01-06 00:00:00+07")	REG:13:20270105	Isra Mikraj Nabi Muhammad S.A.W.\r\n1448 Hijirah - Isra Mikraj Nabi Muhammad S.A.W.\r\n1448 Hijirah	2026-12-26 01:15:54.574333+07
6e49525e-9206-4b86-92f8-174daca878ed	11111111-1111-1111-1111-111111111111	7f963492-fd36-4a3e-86f8-6b4954187c0d	SHIFT	["2027-01-06 08:00:00+07","2027-01-06 17:00:00+07")	REG:13:20270106	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
c22059ce-7ddc-4c43-ad72-3c96c8da0526	11111111-1111-1111-1111-111111111111	7f963492-fd36-4a3e-86f8-6b4954187c0d	SHIFT	["2027-01-07 08:00:00+07","2027-01-07 17:00:00+07")	REG:13:20270107	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
e23123aa-a456-43a9-b5ab-88319fe9915d	11111111-1111-1111-1111-111111111111	7f963492-fd36-4a3e-86f8-6b4954187c0d	SHIFT	["2027-01-08 08:00:00+07","2027-01-08 17:00:00+07")	REG:13:20270108	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
5dfec3da-f6d2-4ad3-a9b7-6742ee89d1b3	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	SHIFT	["2027-01-07 08:00:00+07","2027-01-07 17:00:00+07")	REG:2617:20270107	Jam Kerja Reguler (K1) - Produksi Kawane	2026-12-26 01:15:54.574333+07
b5acdd42-350b-4f28-8a33-d378ab6263b4	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	SHIFT	["2027-01-08 08:00:00+07","2027-01-08 17:00:00+07")	REG:2617:20270108	Jam Kerja Reguler (K1) - Produksi Kawane	2026-12-26 01:15:54.574333+07
d5094981-669d-4f73-bb94-5504a6896a44	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	SHIFT	["2027-01-09 08:00:00+07","2027-01-09 17:00:00+07")	REG:2617:20270109	Jam Kerja Reguler (K1) - Produksi Kawane	2026-12-26 01:15:54.574333+07
4cc5f293-b9ed-4066-8667-c95b56b67f7b	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	SHIFT	["2026-12-18 07:45:00+07","2026-12-18 16:45:00+07")	ABS:2ca21f22-a8f1-28d6-2ec5-ea1ebb612a4b	dinas jogja (PA)	2026-12-25 19:51:27.079758+07
c9d3b6c7-e2db-4e4c-9a2d-e6be3c8d2adb	11111111-1111-1111-1111-111111111111	aa26c827-3d8f-42f1-8c30-81d99e2c803b	SHIFT	["2026-12-18 08:00:00+07","2026-12-18 17:00:00+07")	REG:99:20261218	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-25 19:51:27.079758+07
beffd54b-5f84-44b6-8ff3-35051f45c87f	11111111-1111-1111-1111-111111111111	86b39e96-abd5-40a2-af82-ec0ba9826911	SHIFT	["2026-12-18 08:00:00+07","2026-12-18 17:00:00+07")	REG:224:20261218	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-25 19:51:27.079758+07
4968370d-3d3a-4ced-bb6c-e5e5c92a56bb	11111111-1111-1111-1111-111111111111	3e03252f-ca96-4693-ad6f-382310ce5817	SHIFT	["2026-12-18 07:45:00+07","2026-12-18 16:00:00+07")	SHF:125610	AS | ADM SEG	2026-12-25 19:51:27.079758+07
15b6a72b-3593-4775-add8-0d825d105aad	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	SHIFT	["2026-12-18 07:30:07+07","2026-12-18 16:49:18+07")	ABS:69d634a7-c2e8-9b8d-d074-40d23c717dfc	\N	2026-12-25 19:51:27.079758+07
7cb087b7-cecc-4ae6-94e3-7e1c4a061fc7	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	SHIFT	["2026-12-18 08:00:00+07","2026-12-18 17:00:00+07")	REG:2181:20261218	Jam Kerja Reguler (N1) - Normal 1 Exclude Jakarta	2026-12-25 19:51:27.079758+07
7a18f91f-8176-45b2-8c09-598b22ddb2b1	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	SHIFT	["2026-12-18 06:53:56+07","2026-12-18 15:03:26+07")	ABS:88c2f32d-5cd3-0e6b-9f99-9471224882e9	\N	2026-12-25 19:51:27.079758+07
3579bbb7-736b-48b9-a7e5-e2605cc2ffbf	11111111-1111-1111-1111-111111111111	33de40c1-4d3a-4a6b-b7a7-6298d029522a	SHIFT	["2026-12-18 07:00:00+07","2026-12-18 15:00:00+07")	SHF:142184	P1 | Produksi 1	2026-12-25 19:51:27.079758+07
7dcf41b1-5bc2-415b-9fdd-0da58e29994d	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	OFF	["2026-12-24 00:00:00+07","2026-12-25 00:00:00+07")	REG:2181:20261224	Cuti Bersama Libur Natal - Cuti Bersama Libur Natal	2026-12-26 01:15:54.574333+07
5649ff72-5d8a-43aa-ab25-4b1867fe5e92	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	OFF	["2026-12-25 00:00:00+07","2026-12-26 00:00:00+07")	REG:2181:20261225	Hari Raya Natal - Hari Raya Natal	2026-12-26 01:15:54.574333+07
752dec59-7ad2-4a92-a26d-f926b9ab2fb0	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	OFF	["2026-12-26 00:00:00+07","2026-12-27 00:00:00+07")	REG:2181:20261226	Libur Akhir Pekan (Sabtu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
07e23f2a-0015-4023-93e8-acb774c3fda8	11111111-1111-1111-1111-111111111111	5cf38ae6-c9a0-4fb1-bccd-a326a497f8a7	OFF	["2026-12-27 00:00:00+07","2026-12-28 00:00:00+07")	REG:2181:20261227	Libur Akhir Pekan (Minggu) - Normal 1 Exclude Jakarta	2026-12-26 01:15:54.574333+07
\.


--
-- Data for Name: emp_user; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.emp_user (id, tenant_id, employee_id, full_name, email, phone, department, cost_center_code, job_title, role, status, supervisor_id, delegate_approver_id, sim_number, sim_expiry_date, hris_synced_at, created_at, updated_at) FROM stdin;
33333333-3333-3333-3333-333333333301	11111111-1111-1111-1111-111111111111	EMP-0001	Rana Admin	admin@poolstation.local	081200000001	ICT	CC-ICT	IT Manager	SUPER_ADMIN	ACTIVE	\N	\N	SIM-A-0001	2029-06-28	2026-12-22 16:51:46.958486+07	2026-12-22 16:51:46.958486+07	2026-12-22 16:51:46.958486+07
33333333-3333-3333-3333-333333333302	11111111-1111-1111-1111-111111111111	EMP-0002	Budi Santoso	ga@poolstation.local	081200000002	General Affairs	CC-GA	Pool Manager	ADMIN_GA	ACTIVE	33333333-3333-3333-3333-333333333301	\N	SIM-A-0002	2028-10-15	2026-12-22 16:51:46.958486+07	2026-12-22 16:51:46.958486+07	2026-12-22 16:51:46.958486+07
33333333-3333-3333-3333-333333333303	11111111-1111-1111-1111-111111111111	EMP-0003	Dewi Kartika	manager@poolstation.local	081200000003	Marketing	CC-MKT	Marketing Manager	APPROVER	ACTIVE	33333333-3333-3333-3333-333333333301	\N	SIM-A-0003	2029-02-20	2026-12-22 16:51:46.958486+07	2026-12-22 16:51:46.958486+07	2026-12-22 16:51:46.958486+07
33333333-3333-3333-3333-333333333304	11111111-1111-1111-1111-111111111111	EMP-0004	Dadan Security	security@poolstation.local	081200000004	General Affairs	CC-GA	Security Officer	SECURITY	ACTIVE	33333333-3333-3333-3333-333333333302	\N	\N	\N	2026-12-22 16:51:46.958486+07	2026-12-22 16:51:46.958486+07	2026-12-22 16:51:46.958486+07
33333333-3333-3333-3333-333333333305	11111111-1111-1111-1111-111111111111	EMP-0005	Siti Rahma	user@poolstation.local	081200000005	Marketing	CC-MKT	Staff Marketing	USER	ACTIVE	33333333-3333-3333-3333-333333333303	\N	\N	\N	2026-12-22 16:51:46.958486+07	2026-12-22 16:51:46.958486+07	2026-12-22 16:51:46.958486+07
dfa4c2a9-3382-45ff-8072-00f6273ab018	11111111-1111-1111-1111-111111111111	1.05.0031	Asep Samsu Romli	syamsu.arramly@yahoo.com	6282116807874	Syaamil Books	\N	Head of Research & Development	APPROVER	ACTIVE	cbf47966-8673-4052-b99a-fbf00859da71	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
33333333-3333-3333-3333-333333333306	11111111-1111-1111-1111-111111111111	EMP-0006	Asep Supriatna	driver@poolstation.local	081200000006	General Affairs	CC-GA	Driver Operasional	USER	ACTIVE	33333333-3333-3333-3333-333333333302	\N	SIM-A-0006	2028-05-12	2026-12-22 16:51:46.958486+07	2026-12-22 16:51:46.958486+07	2026-12-26 01:50:41.141144+07
de91eb82-6d4e-4aa2-8888-1afb33ebf6dc	11111111-1111-1111-1111-111111111111	1.08.0069	Haryanto	haryantodanutirto@gmail.com	6285743191154	ICT	\N	Data Specialist	APPROVER	ACTIVE	5babb254-5f42-4fc0-9d52-92801c9c6f0d	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
095938b1-a676-456e-a76b-306da0dbbe22	11111111-1111-1111-1111-111111111111	1.07.0005	Atep Kurniawan	atep.seg@gmail.com	6282120079325	Procurement	\N	Procurement Staff	USER	ACTIVE	2a339bb4-e859-499a-9701-8834bf72fa49	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
e75c6300-a09d-46f4-8d4e-8e0c6ff90748	11111111-1111-1111-1111-111111111111	1.01.0010	Carla Estherlita	carlasygma@gmail.com	6281380360056	Finance	\N	Finance Staff	USER	ACTIVE	3314293b-4d38-4557-971a-b44c6d2abbac	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
cf13d1e3-8f2b-4601-83d5-d401abd263a4	11111111-1111-1111-1111-111111111111	1.10.0050	Dhani Hadian Permana	hadiandhani@gmail.com	628122087552	Syaamil Books	\N	Designer	USER	ACTIVE	b6b29139-3e3a-4f53-b9b5-e531b80a74cf	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
aaafe71d-9f13-405d-97c2-b50a4c5917d7	11111111-1111-1111-1111-111111111111	1.08.0072	Eman Sulaeman	syafik_mans@yahoo.co.id	6281223176800	Syaamil Books	\N	Layouter	USER	ACTIVE	b6b29139-3e3a-4f53-b9b5-e531b80a74cf	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
49653259-0354-4ad9-98ef-b6a8e3fcd209	11111111-1111-1111-1111-111111111111	1.99.0001	Erik Komaruzaman	erik_zmn@yahoo.com	6285703453013	Syaamil Quran	\N	Head of Development for Quran	APPROVER	ACTIVE	dfa4c2a9-3382-45ff-8072-00f6273ab018	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
8ec33bfa-0403-430a-ada6-faa16efe07e1	11111111-1111-1111-1111-111111111111	1.12.0231	Hasan Asrori	asrorihasan45@gmail.com	6281263735713	National Sales	\N	Sales Whole Retail (WR)	USER	ACTIVE	e0840164-ec3e-4d20-a7d0-0f3c4839f771	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
f733ce5f-6bdd-46d6-8686-553cb980af72	11111111-1111-1111-1111-111111111111	5.13.0204	Ane Mariana	anemariana49@yahoo.com	628996902294	Finance & Accounting	\N	Finance Supervisor	APPROVER	ACTIVE	45dc0ad9-3b9a-4f8d-9e1e-cdda1ec4a311	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
39fcc1f7-cdc7-4a51-a71b-6a5c2d651bbe	11111111-1111-1111-1111-111111111111	5.17.0419	Budi Santoso	emp-675@hris.local	6285795145398	Production	\N	Operator Assembly (MC. Aster - 2)	USER	ACTIVE	19440add-21b8-4833-a15b-3a9011fc165c	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
ad8998c5-84ae-4a31-878c-97b671bb13b3	11111111-1111-1111-1111-111111111111	5.17.0425	Riski Feri Harpian	riski_feri_harpian@sygmacorp.com	6289528515992	Production	\N	Operator Assembly (MC. L-Bar)	USER	ACTIVE	e429cac4-1369-4324-9bf5-c928914ff923	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
31f241e1-9fb7-4964-a73b-d1edb07b5a8c	11111111-1111-1111-1111-111111111111	1.12.0228	Mamang Chairul Umam	mamang_chairul_umam@sygmacorp.com	628987805004	Syaamil Quran	\N	Designer	APPROVER	ACTIVE	7b9e2ede-bcd7-4958-8955-2cb9b8de3fc3	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
1b7dcda4-fd8a-4b02-8551-0a5e8576bab3	11111111-1111-1111-1111-111111111111	1.12.0205	Deny Fathoni	deny_fathoni@sygmacorp.com	6285322863594	PPIC	\N	Prepress	USER	ACTIVE	3e18a66f-1fee-4419-b163-32e7ff8a4c02	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
e94208e9-6970-443a-8e2f-fd35450260ab	11111111-1111-1111-1111-111111111111	1.12.0208	Bondan Murdani Soleh	murdani.bondan@gmail.com	6283831101027	Warehouse & Distribution	\N	Operator Logistic	USER	ACTIVE	f2c9daae-d98a-475b-a556-a0eac9c161b1	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
45dc0ad9-3b9a-4f8d-9e1e-cdda1ec4a311	11111111-1111-1111-1111-111111111111	1.12.0100	Arif Rachman	arifrachman0712@gmail.com	628161453305	FISCO	\N	Direktur Treasury, Finance, Portofolio Management	APPROVER	ACTIVE	7532f1f8-2f24-4304-95be-ef687666f728	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
8701ed13-6351-45b1-a338-b9dcff64cbfb	11111111-1111-1111-1111-111111111111	1.07.0177	Riki Robian	riki_robian@sygmacorp.com	6285722326444	Sales & Program	\N	Sales Personal Selling (PS)	USER	ACTIVE	8eca74c6-ca99-4d14-87b9-25710a9121a0	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
b92cb098-e2b9-4720-bac2-0e477891ae84	11111111-1111-1111-1111-111111111111	1.07.0178	Agus Muslim	agus_muslim_@sygmacorp.com	6285294957799	National Sales	\N	Sales Whole Retail (WR)	USER	ACTIVE	e0840164-ec3e-4d20-a7d0-0f3c4839f771	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
e767d2f8-7605-478f-97ed-e33567143909	11111111-1111-1111-1111-111111111111	5.17.0429	Ribut Solikin	ribut_solikin@sygmacorp.com	6285229808257	Production	\N	Operator Assembly (MC. Polar)	USER	ACTIVE	19440add-21b8-4833-a15b-3a9011fc165c	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
02b1e556-5c52-4b4e-a2cc-e978d6ec3442	11111111-1111-1111-1111-111111111111	5.14.0261	Sandry Ferdian Riswan	sandryferdian@gmail.com	6281222097455	NBOM	\N	Branch Operation Leader	USER	ACTIVE	e02348de-9093-4b68-876b-be6f0a062515	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
2f7fd18d-5e64-46d9-8e7b-23333610f40b	11111111-1111-1111-1111-111111111111	5.14.0265	Ipan Kartiwan	ipankartiwan347@gmail.com	6287726832805	Warehouse & Distribution	\N	Warehouse Staff	USER	ACTIVE	f2c9daae-d98a-475b-a556-a0eac9c161b1	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
3e18a66f-1fee-4419-b163-32e7ff8a4c02	11111111-1111-1111-1111-111111111111	5.14.0268	Oki Nurazizah	okinurazizah@gmail.com	6281214154214	Operation Excellence	\N	PPIC Supervisor	APPROVER	ACTIVE	8787531b-d02c-4e1d-bc9b-a3b1a7b4088e	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
e0840164-ec3e-4d20-a7d0-0f3c4839f771	11111111-1111-1111-1111-111111111111	1.14.0221	Akhmad Ali Fridi	alifridi@gmail.com	628122024544	National Sales	\N	National Sales Manager	APPROVER	ACTIVE	519c538e-2e9e-49ee-b430-e2dec58421cb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
09a185fc-d505-4b49-8681-108cdd18931e	11111111-1111-1111-1111-111111111111	5.14.0274	Sari Yuningsih	sariyuningsih.sy@gmail.com	6283821192555	General Affairs	\N	General Affairs Admin	USER	ACTIVE	c55216b5-245c-4e59-b21d-6d7dc5f63a69	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
ba6f3ec2-97d4-4dbd-921d-6a241bb94a53	11111111-1111-1111-1111-111111111111	5.14.0277	Asep Saepudin	emp-1043@hris.local	6287877254622	National Sales	\N	Admin & Logistic	USER	ACTIVE	03484793-b5fd-4447-9881-327e849605a4	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
8f7fbd9c-aa98-456a-a1ed-a229c01df11b	11111111-1111-1111-1111-111111111111	5.16.0376	Ghani Taufiqurrohman Sudrajat	ghanitaufiq23@gmail.com	6282117144411	Finance Planning & Analysis	\N	Head of Finance Planning & Analysis	APPROVER	ACTIVE	d5de455f-5730-42f8-b67a-bf9a4bb6e20a	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
5b8ba107-261c-46c3-a780-5eb514d85a5f	11111111-1111-1111-1111-111111111111	5.15.0318	Ahmad Syaifudin	ahmadsyaifudin1996@gmail.com	6285649961669	Digital Commerce	\N	Community Management	APPROVER	ACTIVE	0c25cf87-924d-47da-a1eb-1a5b378d16d3	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
fd8146da-7d83-40b2-a42d-3f79cc3d1d8e	11111111-1111-1111-1111-111111111111	5.15.0323	Jenal Suherman	karimjean291114@gmail.com	6289646502840	Production	\N	Operator Assembly (MC. Foil)	USER	ACTIVE	19440add-21b8-4833-a15b-3a9011fc165c	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
5312db69-f85d-419c-969e-1f2019d70fb9	11111111-1111-1111-1111-111111111111	5.15.0325	Arief Hidayat	arief_0783@yahoo.com	62895348852092	Operation	\N	Operator Assembly (MC. Foil)	USER	ACTIVE	e429cac4-1369-4324-9bf5-c928914ff923	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
55f567de-89a4-4fe4-9280-9e52023e9884	11111111-1111-1111-1111-111111111111	5.15.0326	Ridwan Lasmana	ridwanlasmana12@gmail.com	62895365929392	Production	\N	Operator Assembly (MC. Spot UV)	USER	ACTIVE	e429cac4-1369-4324-9bf5-c928914ff923	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
08ce272c-d423-4e2d-82d8-9690736ed319	11111111-1111-1111-1111-111111111111	5.15.0329	Komarawan	komarkomarawan@gmail.com	6282123441981	Business Commercial	\N	Strategic Account Officer	USER	ACTIVE	573409de-d56a-4858-989d-81a09591fce9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
0730e964-bf55-4b8d-a46d-37f0dcf0d425	11111111-1111-1111-1111-111111111111	5.15.0339	M. Yosep Padillah	yos.fadhil@gmail.com	6282240588687	Digital Commerce	\N	Data Analyst	USER	ACTIVE	0c25cf87-924d-47da-a1eb-1a5b378d16d3	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
25ea69b1-a7b3-4273-9ad5-20493bf78dce	11111111-1111-1111-1111-111111111111	9.15.0341	Putri Asti Febrianti	emp-1134@hris.local	6289667808109	Production	\N	Front of Line Helper	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
ee1216eb-faae-45c7-8eaf-f843264c5c18	11111111-1111-1111-1111-111111111111	9.15.0355	Sri Minarti	emp-1152@hris.local	6282324175258	Production	\N	Assembly Helper	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
f4f38a2f-0e74-4246-b8c0-d569cc61977c	11111111-1111-1111-1111-111111111111	5.18.0515	Irvan Yaqub Istigonah	emp-1157@hris.local	628156190192	PPIC	\N	Leader Warehouse	APPROVER	ACTIVE	3e18a66f-1fee-4419-b163-32e7ff8a4c02	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
4cacbea4-4631-4e17-b545-5cc0f765f010	11111111-1111-1111-1111-111111111111	5.16.0377	Arip	emp-1171@hris.local	6287879757564	General Affairs	\N	Leader Office Boy	APPROVER	ACTIVE	e5fb2ec0-bf8f-46e6-a031-688b11f11d39	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
e3abec33-bd1e-4935-b78e-b9df0d35b5e2	11111111-1111-1111-1111-111111111111	5.16.0387	M. Nur Ichsan	ichsansygma_jatim@yahoo.com	6282244453477	Sales & Program	\N	Sales Personal Selling (PS) SPV	APPROVER	ACTIVE	e02348de-9093-4b68-876b-be6f0a062515	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
586aa968-b2b2-4173-9835-5cba8bff68f0	11111111-1111-1111-1111-111111111111	9.16.0464	Andriana Juhana	emp-1308@hris.local	6287848148996	Production	\N	Assembly Helper (MC. Kolbus)	USER	ACTIVE	19440add-21b8-4833-a15b-3a9011fc165c	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
01fbcdd3-90fd-425a-9722-9c1d4bc21ebd	11111111-1111-1111-1111-111111111111	9.16.0466	Ridwan Baihaqi	emp-1310@hris.local	6283116784406	Production	\N	Front of Line Helper (MC. Stahl - 1)	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
2c7f605d-bf87-4c1b-9f49-9aa62b9447bd	11111111-1111-1111-1111-111111111111	5.16.0391	Aris Prasetyo	apso.prasetyo@gmail.com	6287728959452	Syaamil Kids	\N	Illustrator	USER	ACTIVE	a9fc3fc8-bb76-4e29-b2f8-c5b4102f34cc	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
17c9cdd3-c32c-4428-b05d-9994600a255f	11111111-1111-1111-1111-111111111111	5.16.0393	Chepi Berliana	gilangdimas978@gmail.com	62895354061133	Production	\N	Operator Assembly	USER	ACTIVE	19440add-21b8-4833-a15b-3a9011fc165c	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
701c113d-dae9-4109-bd74-a6dfaf746c21	11111111-1111-1111-1111-111111111111	5.16.0395	Ridwan Kurniawan	imassadiah@gmail.com	628986190118	Production	\N	Operator Front of Line (MC. Stahl - 2)	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
6d3a0b88-8de1-49e4-9282-b44bc434d157	11111111-1111-1111-1111-111111111111	5.16.0398	Dian Melani	dianmelani.smi@gmail.com	62895375460830	Finance	\N	Finance Staff	USER	ACTIVE	a4737649-734b-4a54-8646-f7758ca575c8	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
655d3394-6ccd-43cf-9909-819d1995e870	11111111-1111-1111-1111-111111111111	5.18.0517	M. Rhevaldi Kaichiziro	rhevaldikaichiziro22@gmail.com	6285950731811	PPIC	\N	Driver	DRIVER	ACTIVE	f4f38a2f-0e74-4246-b8c0-d569cc61977c	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
aec9ef1a-0430-4815-a68a-2a7e08093352	11111111-1111-1111-1111-111111111111	5.18.0513	Roni Mustofa	roni.mustopa07@gmail.com	6282288887695	Production	\N	Leader Maintenance	USER	ACTIVE	bc3a7e2e-9c3a-4d7e-a167-a0e3038b0f80	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
6bbfd807-7df1-421f-ab8e-4a7ac93093e9	11111111-1111-1111-1111-111111111111	5.16.0405	Ramdan Hidayat	ramdan.sygma@gmail.com	6281224444883	SDQ	\N	Mitra Management	USER	ACTIVE	e02348de-9093-4b68-876b-be6f0a062515	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
526391a1-2c62-47e8-89bd-fb1af4194cda	11111111-1111-1111-1111-111111111111	9.16.0508	Fattah Indra Wijaya	emp-1369@hris.local	6285294862756	Operation Excellence	\N	QC Helper	USER	ACTIVE	f5b7d5c9-9db3-4c4f-bb20-ad484609a5fd	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
a6ceca1d-4e5e-49dc-9bc6-d9a1133ee670	11111111-1111-1111-1111-111111111111	9.17.0521	Agus Islami	emp-1386@hris.local	6282273847654	Operation Excellence	\N	Quality Control Helper	USER	ACTIVE	f5b7d5c9-9db3-4c4f-bb20-ad484609a5fd	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
03484793-b5fd-4447-9881-327e849605a4	11111111-1111-1111-1111-111111111111	5.17.0411	Yuyun Wahyudi	ywsygma79@gmail.com	6281310305474	National Sales	\N	Sales Leader	APPROVER	ACTIVE	e0840164-ec3e-4d20-a7d0-0f3c4839f771	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
54f30839-44db-4512-b1c9-ac163fb628c7	11111111-1111-1111-1111-111111111111	9.17.0531	Muhammad Ary	emp-1402@hris.local	6281292915407	PPIC	\N	Warehouse Admin	USER	ACTIVE	f4f38a2f-0e74-4246-b8c0-d569cc61977c	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
bc112b9d-1552-466f-b632-42f93099aa3a	11111111-1111-1111-1111-111111111111	5.17.0447	Arista	emp-1411@hris.local	62859109865065	Household Purchasing	\N	Household Purchasing Staff	USER	ACTIVE	c55216b5-245c-4e59-b21d-6d7dc5f63a69	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
b015c2be-6b74-41ed-bbe3-625ff54cf4b1	11111111-1111-1111-1111-111111111111	5.17.0417	Muchamad Affan Fat Udin	affan.4alfarizi@gmail.com	6285607786935	Sales & Program	\N	Sales Personal Selling (PS)	USER	ACTIVE	e3abec33-bd1e-4935-b78e-b9df0d35b5e2	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
f88323e8-9e0d-4023-9b1c-282446049e3d	11111111-1111-1111-1111-111111111111	5.17.0430	M. Yasin	yasin.syaamilquran@gmail.com	6285217339217	Sales & Program	\N	Sales PS Staff	USER	ACTIVE	aacb6ef5-e519-4c49-9fe3-b8b866d97131	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
11fe3d57-e25c-4e83-81e2-a016d80daade	11111111-1111-1111-1111-111111111111	5.17.0433	Aji Dwi Pangestu	ajidwipangestu1@gmail.com	628972100886	Tax & AR	\N	Tax & AR Supervisor	APPROVER	ACTIVE	519c538e-2e9e-49ee-b430-e2dec58421cb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
8eca74c6-ca99-4d14-87b9-25710a9121a0	11111111-1111-1111-1111-111111111111	5.17.0438	Tantan Suhendar	tantansyaamil@gmail.com	6282116153239	Sales & Program	\N	SDQ Sales Supervisor	APPROVER	ACTIVE	e02348de-9093-4b68-876b-be6f0a062515	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
c05178a3-f280-40c6-a5c6-631caaec8880	11111111-1111-1111-1111-111111111111	1.05.0226	Halfino Berry	halfino2010@gmail.com	6281321621970	PT. SYGMA EXAMEDIA ARKANLEEMA (HOLDING)	\N	Co Chairman/ Presiden Komisaris	APPROVER	ACTIVE	7532f1f8-2f24-4304-95be-ef687666f728	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
55ebf29f-b1df-4aef-a1c6-ff1cdfaec9b9	11111111-1111-1111-1111-111111111111	5.18.0498	Zaenal Kafabih	zaenalkafabih1@gmail.com	6282226149706	National Sales	\N	Sales Leader	APPROVER	ACTIVE	e0840164-ec3e-4d20-a7d0-0f3c4839f771	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
aacb6ef5-e519-4c49-9fe3-b8b866d97131	11111111-1111-1111-1111-111111111111	5.18.0507	Heri Dwiro S	heri.syaamilquran@gmail.com	6281511224972	Sales & Program	\N	Sales Manager	APPROVER	ACTIVE	e02348de-9093-4b68-876b-be6f0a062515	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
b3d69bcc-6511-4eef-bb80-3c26ce19ac1d	11111111-1111-1111-1111-111111111111	5.18.0510	Ayi Setiana	ayisetiana5@gmail.com	6282218912060	Production	\N	Operator Assembly (MC. Kolbus)	USER	ACTIVE	e429cac4-1369-4324-9bf5-c928914ff923	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
2155c3c0-1adb-4002-9fa6-ee0ce788abef	11111111-1111-1111-1111-111111111111	5.18.0520	Arby Fadhil Abdillah	abby.arby@gamil.com	6282315419817	Business Commercial	\N	Sales Design Support	USER	ACTIVE	573409de-d56a-4858-989d-81a09591fce9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
573409de-d56a-4858-989d-81a09591fce9	11111111-1111-1111-1111-111111111111	1.12.0235	Agus Sunandar	agus.madina.quran@gmail.com	6281321667744	Business Commercial	\N	Head of Sales & Marketing	APPROVER	ACTIVE	cbf47966-8673-4052-b99a-fbf00859da71	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
daa52f96-f059-4076-a1d2-cf2c87e6cc91	11111111-1111-1111-1111-111111111111	1.12.0236	Belinda Ermafina	belinda.ermafina@gmail.com	6281221140010	MRM	\N	Head Of PT MRM	APPROVER	ACTIVE	7532f1f8-2f24-4304-95be-ef687666f728	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
c7535bb7-ffb6-4f95-a739-49d0b6db75fb	11111111-1111-1111-1111-111111111111	5.18.0529	Dina Hasna Fauziah	dinahasnafauziah@yahoo.com	6289656600470	Sales & Marketing	\N	Marketplace Specialist	USER	ACTIVE	b1947ea3-8cc6-42f0-9585-5abef9daa37e	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
4232a90d-dee9-4a6b-a005-089141e4165c	11111111-1111-1111-1111-111111111111	5.16.0530	Annisa Nailufar	annisa.nailufar99@gmail.com	6282141002989	Merchandiser	\N	Merchandiser Staff	USER	ACTIVE	e02348de-9093-4b68-876b-be6f0a062515	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
b1947ea3-8cc6-42f0-9585-5abef9daa37e	11111111-1111-1111-1111-111111111111	5.15.0537	Trias Abdullah Surjana	trias.abdullah@student.upi.edu	6281222209143	Sales & Marketing	\N	Head Of Sales & Marketing	APPROVER	ACTIVE	daa52f96-f059-4076-a1d2-cf2c87e6cc91	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
5f45d28b-8fbe-4cb1-98e9-65cc99a59066	11111111-1111-1111-1111-111111111111	9.18.0750	Ajeng Sri Rahayu	emp-1786@hris.local	6283821199318	Production	\N	Assembly Helper	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
3a2fd4f0-251a-4835-b5c6-58d1614bffe2	11111111-1111-1111-1111-111111111111	5.18.0546	Desti Nursanty	destinursanty@gmail.com	6282218325626	New Sygma Innovation	\N	Corporate Strategy Supervisor	APPROVER	ACTIVE	cbf47966-8673-4052-b99a-fbf00859da71	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
3a8e9fc8-030a-472b-9f78-ddfea89b815f	11111111-1111-1111-1111-111111111111	5.18.0549	Moch. Edy Prayitno	emp-1810@hris.local	6287729643311	Business Commercial	\N	Strategic Account Manager (SPV)	APPROVER	ACTIVE	573409de-d56a-4858-989d-81a09591fce9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
129c27b2-7397-4d5d-a16a-4ec805d11f00	11111111-1111-1111-1111-111111111111	9.18.0783	Cecep Burhanudin	emp-1829@hris.local	6283107884825	Production	\N	Assembly Helper (MC. Press Blok Lem)	USER	ACTIVE	e429cac4-1369-4324-9bf5-c928914ff923	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
b0735bec-ab44-4f3a-90cb-09cf37b4420d	11111111-1111-1111-1111-111111111111	5.18.0553	Sri Indriani	sriindri.madinaquran@gmail.com	6282262522797	Finance	\N	Commercial Accounts Payable	USER	ACTIVE	a4737649-734b-4a54-8646-f7758ca575c8	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
5bed9d55-64c2-4796-900e-f11657f7a9f8	11111111-1111-1111-1111-111111111111	5.19.0583	Novi Nuraini	novinuraini221194@gmaill.com	6285724417448	Procurement For Production	\N	Procurement Staff	USER	ACTIVE	2a339bb4-e859-499a-9701-8834bf72fa49	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
9bd64655-21f1-4123-9091-ef508205a587	11111111-1111-1111-1111-111111111111	9.19.0958	Nur Suhud	emp-1925@hris.local	6285754900344	General Affairs	\N	Office Boy	USER	ACTIVE	4cacbea4-4631-4e17-b545-5cc0f765f010	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
8647d645-72c5-4aeb-aeb6-ad423e8e9501	11111111-1111-1111-1111-111111111111	5.19.0586	Wafa Nailatunnajah Fauzi	wafa_naila21@yahoo.co.id	6287760749598	Syaamil Books	\N	Editor	USER	ACTIVE	b6b29139-3e3a-4f53-b9b5-e531b80a74cf	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
edc77384-3884-4728-bc69-7f6960be9e31	11111111-1111-1111-1111-111111111111	5.19.0596	Ayatullah Khomeiny	emp-1943@hris.local	6287726732512	Syaamil Books	\N	Content Writer	USER	ACTIVE	b6b29139-3e3a-4f53-b9b5-e531b80a74cf	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
28a54265-f4bc-4805-a7cf-15631a9b7a6c	11111111-1111-1111-1111-111111111111	9.19.0970	Suci Fitriyani	emp-1964@hris.local	6281284627694	Production	\N	Front of Line Helper (MC. Tipping)	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
e1420d2d-30b0-46a4-8d4d-8daef1d851d9	11111111-1111-1111-1111-111111111111	9.19.0973	Angga Anggara	emp-1967@hris.local	6285920366737	Production	\N	Assembly Helper (MC. Laminasi)	USER	ACTIVE	e429cac4-1369-4324-9bf5-c928914ff923	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
fc887a3b-533f-4452-9cd6-2bf0f5f987de	11111111-1111-1111-1111-111111111111	9.19.0992	Yudi Sutardi	emp-1989@hris.local	6282185483159	Operation Excellence	\N	Quality Control Helper	USER	ACTIVE	f5b7d5c9-9db3-4c4f-bb20-ad484609a5fd	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
24ba83e1-bb5a-4f78-a0bb-88ee46e51b8d	11111111-1111-1111-1111-111111111111	9.19.1000	Muhammad Yasfa Fauzan	emp-2000@hris.local	62881023012670	Operation Excellence	\N	Quality Control Helper	USER	ACTIVE	f5b7d5c9-9db3-4c4f-bb20-ad484609a5fd	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
ea6b2dc6-ab62-4bfa-b29e-816dde0d4d3a	11111111-1111-1111-1111-111111111111	9.19.1001	Alexanderia Al jabar Tirta Wahyudi	emp-2001@hris.local	6288808261971	Operation Excellence	\N	Quality Control Helper	USER	ACTIVE	f5b7d5c9-9db3-4c4f-bb20-ad484609a5fd	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
8d8ffca0-cd92-43e5-ae5c-076a78d49882	11111111-1111-1111-1111-111111111111	5.19.0621	Rifqi Nasirul Haq	rifqi.suhud.@gmail.com	6289666463210	Production	\N	Head of Operation	APPROVER	ACTIVE	daa52f96-f059-4076-a1d2-cf2c87e6cc91	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
4850e58a-b54c-4edc-b682-1617564a8f7c	11111111-1111-1111-1111-111111111111	5.19.0623	Yunita Sari	yunitasaaa20@gmail.com	6281214359775	Digital Marketing & Sales	\N	Admin Sales	USER	ACTIVE	97b3e656-1cd1-4f53-aabd-6fbfb144f56b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
aef3f32c-3f49-410e-a622-f575ac32e61b	11111111-1111-1111-1111-111111111111	5.20.0624	Aldi Satrio Aji	aldis85@yahoo.com	62895353013035	Digital Commerce	\N	Technical Developer	USER	ACTIVE	d521c230-18c2-4f2e-9b6e-edbda9ab18ad	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
7f384f2c-6aa7-4b5c-80e4-a92f88a90da3	11111111-1111-1111-1111-111111111111	9.20.1024	Anggita Melani Pancarani	emp-2034@hris.local	6281818450462	Production	\N	Front of Line Helper (MC. Gathering)	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
5934dc12-68ea-44f1-8e33-46d9b234d049	11111111-1111-1111-1111-111111111111	1.11.0233	Asep Sobari	asep_0203@yahoo.com	628562122050	Corporate Communication	\N	Internal Corcomm Leader	USER	ACTIVE	42a3de98-110d-4c8b-926a-77ea3918b935	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
e8276ed0-33c0-4e9b-a613-71af5def9ff6	11111111-1111-1111-1111-111111111111	1.11.0230	Mohammad Yusuf Nursidiq	myusufnursidiq@gmail.com	6285770228583	Syaamil Kids	\N	Content Writer	USER	ACTIVE	a9fc3fc8-bb76-4e29-b2f8-c5b4102f34cc	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
79b23138-e8f8-4103-820a-4f306093d1ee	11111111-1111-1111-1111-111111111111	5.10.0070	Aldisa Fitriannisa	dizav3@gmail.com	6287722252732	Business Commercial	\N	Marketing Support	USER	ACTIVE	573409de-d56a-4858-989d-81a09591fce9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
9f26e23c-57e3-4e65-89e5-68da3859c9ec	11111111-1111-1111-1111-111111111111	5.20.0641	Dodi, SE	emp-2100@hris.local	6285794164515	Production	\N	Procurement Staff	USER	ACTIVE	8d8ffca0-cd92-43e5-ae5c-076a78d49882	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
3314293b-4d38-4557-971a-b44c6d2abbac	11111111-1111-1111-1111-111111111111	5.20.0644	Ratna Pamuji Lestari	emp-2114@hris.local	6281802751397	Finance	\N	Head of Finance	APPROVER	ACTIVE	49aebd71-1841-4d99-ba10-936d3534b91c	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
b58dfecf-19d4-439d-a7ce-65001bc5c593	11111111-1111-1111-1111-111111111111	5.20.0646	Yayang Vindy Antika	yayangvindyantika@gmail.com	6285863729807	Finance	\N	Finance Staff	USER	ACTIVE	3314293b-4d38-4557-971a-b44c6d2abbac	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
82f29482-fc6c-40fd-afc1-d09c5abbe68f	11111111-1111-1111-1111-111111111111	5.20.0648	Samsudin	emp-2125@hris.local	6289530959627	General Affairs	\N	Building & Infrastructure Maintenance	USER	ACTIVE	c55216b5-245c-4e59-b21d-6d7dc5f63a69	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
221774b1-2c8f-4bc7-9353-615a4cd76aa7	11111111-1111-1111-1111-111111111111	5.20.0650	Wim Herwandi	wimherwandi05@gmail.com	628988168507	Production	\N	Operator Assembly (MC. Casemaker Semi Otomatis)	USER	ACTIVE	19440add-21b8-4833-a15b-3a9011fc165c	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
f7888cf3-e43c-4289-8d65-df8369f5741e	11111111-1111-1111-1111-111111111111	5.20.0651	Usmawan	emp-2128@hris.local	6287773081853	Production	\N	Operator Assembly (MC. Casemaker Semi Otomatis)	USER	ACTIVE	e429cac4-1369-4324-9bf5-c928914ff923	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
f178c9bd-80c7-4750-be61-37573096b7e9	11111111-1111-1111-1111-111111111111	5.20.0652	Indrayana	qnoyindrayana@yahoo.com	6281904723288	Production	\N	Operator Assembly (MC. Spot UV)	USER	ACTIVE	19440add-21b8-4833-a15b-3a9011fc165c	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
eb8cff0e-0a4f-465b-93eb-6c2b649df88c	11111111-1111-1111-1111-111111111111	5.20.0653	Oki Rahmat Saleh	okirahmat46@gmail.com	628996932462	Production	\N	Operator Front of Line (MC. SM-102 4P)	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
e682f11f-d609-46e5-b09e-000d2c5b3dc5	11111111-1111-1111-1111-111111111111	5.20.0654	Igun Gunawan	igungunawan96@gmail.com	6285793070380	Production	\N	Operator Front of Line (MC. SM-102 4P)	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
6ebd6043-2d77-46e1-a893-ad14fbac9572	11111111-1111-1111-1111-111111111111	5.20.0655	Lily Setiawan	lilikprinting46@gmail.com	6285722644950	Production	\N	Operator Front of Line (MC. SM-102 4P)	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
19769cd6-4be2-40d3-b19b-71b4ee3c135c	11111111-1111-1111-1111-111111111111	5.20.0658	Riki Hardiyanto	emp-2135@hris.local	62895707993000	Production	\N	Operator Front of Line (MC. SM-102 4P)	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
7bc0639c-c96c-4f82-993f-49265678cc1f	11111111-1111-1111-1111-111111111111	5.20.0660	Ridwan Gunawan	emp-2137@hris.local	6285721601728	Production	\N	Operator Front of Line (MC. SM-102 4P)	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
f5b7d5c9-9db3-4c4f-bb20-ad484609a5fd	11111111-1111-1111-1111-111111111111	5.20.0663	Muhammad Akbar Subekti	emp-2140@hris.local	6289673816247	Operation Excellence	\N	Leader Quality Control	APPROVER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
40ce6121-924a-434e-aa08-b6d126165a82	11111111-1111-1111-1111-111111111111	5.20.0675	Akbar Alfazari Indra	akbaralfazari.indra@gmail.com	6281282259394	Syaamil Kids	\N	Ilustrator	USER	ACTIVE	a9fc3fc8-bb76-4e29-b2f8-c5b4102f34cc	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
a9fc3fc8-bb76-4e29-b2f8-c5b4102f34cc	11111111-1111-1111-1111-111111111111	5.20.0677	Reza Maulana	maularezana@gmail.com	6282116858608	Syaamil Kids	\N	Syaamil Kids Project Leader	APPROVER	ACTIVE	f03133b8-a896-49d6-9777-da7c890d6e06	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
8f5d30f3-6f22-40c0-a7cf-42b03fb6ad74	11111111-1111-1111-1111-111111111111	9.20.1095	Luthfiah Bahriatul Ulumiah	emp-2157@hris.local	6287781333078	Production	\N	Front of Line  Helper (MC. Gathering)	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
8dfcb271-d729-4a1d-b3bb-6515d601e2cb	11111111-1111-1111-1111-111111111111	5.20.0681	Mauliena Khabiebatun Nurul Ainiyah	maulinaainiyah@gmail.com	628981441888	Marketing Syaamil Quran	\N	Content Supervisor	APPROVER	ACTIVE	27a42345-cdb9-48eb-8abc-e4481a705b3c	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
74fa6ac1-7fe7-417f-b7cc-5b8445bb2c19	11111111-1111-1111-1111-111111111111	5.20.0683	Agus Muchyidin	teacoy88@gmail.com	628128248224	Warehouse & Distribution	\N	Logistic Staff (Driver)	DRIVER	ACTIVE	f2c9daae-d98a-475b-a556-a0eac9c161b1	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
06844467-bbea-4947-8461-5e3cdc0426e0	11111111-1111-1111-1111-111111111111	5.20.0684	Dodo Rhomadhona	dodo.rhomadhona@gmail.com	6281367476488	Sales & Program	\N	Sales PS	USER	ACTIVE	e02348de-9093-4b68-876b-be6f0a062515	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
125534a0-04b2-4153-bf74-c54b0dff8334	11111111-1111-1111-1111-111111111111	5.21.0688	Fajar Dwi Yuliyanto	emp-2189@hris.local	6288980025659	Sales & Program	\N	Sales Personal Selling (PS)	USER	ACTIVE	46154d2b-34fd-4f97-9e00-7afa60f6ce43	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
6624b76e-4ac4-418a-8e0e-4288c4d8e7e8	11111111-1111-1111-1111-111111111111	5.21.0692	Neng Nopi Mayanti	nengnopimayanti@gmail.com	6281321114154	Accounting	\N	Accounting Staff	USER	ACTIVE	a4737649-734b-4a54-8646-f7758ca575c8	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
42a3de98-110d-4c8b-926a-77ea3918b935	11111111-1111-1111-1111-111111111111	5.21.0696	Muhammad Dzikri	mdzikri1991@gmail.com	6285117393172	Corporate Communication	\N	Head of Corporate Communication	APPROVER	ACTIVE	7532f1f8-2f24-4304-95be-ef687666f728	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
e8f827cf-8f86-4425-80f1-16ed82ffaf1a	11111111-1111-1111-1111-111111111111	5.21.0698	Egi Ahmeda	egiahmeda01@gmail.com	6285295494466	Warehouse & Distribution	\N	Warehaouse Staff	USER	ACTIVE	f2c9daae-d98a-475b-a556-a0eac9c161b1	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
97b3e656-1cd1-4f53-aabd-6fbfb144f56b	11111111-1111-1111-1111-111111111111	5.21.0699	Habib Abdullah	habibabdullahblue@gmail.com	6285162527913	Digital Marketing & Sales	\N	Head of Digital Marketing & Sales	APPROVER	ACTIVE	68cad849-c8b0-490b-a63d-703592698eb7	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
0429a4e3-b6cc-47eb-b3ff-c5ee24eac274	11111111-1111-1111-1111-111111111111	5.21.0715	Ahmad Faisal Pane	afpane23@gmail.com	628128844219	Digital Commerce	\N	Imers & CRM	USER	ACTIVE	46dd2a86-a213-4e9c-8034-31209008a2e1	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
64956ad5-6045-4a93-a35b-3705ef9dc3aa	11111111-1111-1111-1111-111111111111	9.21.1130	Mella Dwitra Nurike	emp-2233@hris.local	6282187548744	Digital Marketing & Sales	\N	Customer Service	USER	ACTIVE	97b3e656-1cd1-4f53-aabd-6fbfb144f56b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
15d7488f-34dc-4610-a8e5-78dcd6f042f7	11111111-1111-1111-1111-111111111111	5.21.0720	Arie Prayogi Satrio Utomo	yougie.nha@gmail.com	6285755060851	National Sales	\N	Sales Whole Retail (WR)	USER	ACTIVE	e0840164-ec3e-4d20-a7d0-0f3c4839f771	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
49aebd71-1841-4d99-ba10-936d3534b91c	11111111-1111-1111-1111-111111111111	5.21.0723	Arief Nasrullah AK	arief.nak@gmail.com	6282214428166	Finance & Accounting	\N	Head of Finance & Accounting	APPROVER	ACTIVE	cbf47966-8673-4052-b99a-fbf00859da71	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
f2c9daae-d98a-475b-a556-a0eac9c161b1	11111111-1111-1111-1111-111111111111	5.21.0726	Muhammad Ibnu Khaldun	m.i.khaldunz@gmail.com	6285294788702	Warehouse & Distribution	\N	Head of Warehouse & Distribution	APPROVER	ACTIVE	e93e160e-4f39-483e-ad16-ab16aa498859	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
0c25cf87-924d-47da-a1eb-1a5b378d16d3	11111111-1111-1111-1111-111111111111	5.21.0728	Redy Suhardiwijaya	redysuhardiwijaya@gmail.com	628112294244	Digital Commerce	\N	Head of Marketing & Digital Sales	APPROVER	ACTIVE	573409de-d56a-4858-989d-81a09591fce9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
c3707363-a283-403e-859a-60b57fa35483	11111111-1111-1111-1111-111111111111	1.00.0005	Casruni	casruni_mms@yahoo.co.id	6287825447722	Operation Excellence	\N	Research & Development	APPROVER	ACTIVE	8787531b-d02c-4e1d-bc9b-a3b1a7b4088e	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
e74fef27-bcb4-4d05-9868-89f928ad0563	11111111-1111-1111-1111-111111111111	1.99.0003	Dadan Purwariawan	emp-87@hris.local	6283100759523	PPIC	\N	Operator Warehouse	USER	ACTIVE	f4f38a2f-0e74-4246-b8c0-d569cc61977c	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
13c6c371-8796-444b-8b69-0ca7e1958ff5	11111111-1111-1111-1111-111111111111	1.04.0029	Dani Setiawan	ds0047016@gmail.com	6285794789431	Production	\N	Operator Assembly (MC. L-Bar)	USER	ACTIVE	19440add-21b8-4833-a15b-3a9011fc165c	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
6965896f-3e19-45b2-84f9-07ed7203f5cd	11111111-1111-1111-1111-111111111111	1.04.0019	Dedi Supriadi	dedirr10@gmail.com	6285795000344	PPIC	\N	Operator Platmaker	USER	ACTIVE	3e18a66f-1fee-4419-b163-32e7ff8a4c02	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
cc08793a-2ef3-48b3-b272-3d87351260ca	11111111-1111-1111-1111-111111111111	1.04.0028	Deni Ramdan	najib_sil@yahoo.com	6282118531928	Logistic	\N	Warehouse & Distribution	USER	ACTIVE	f2c9daae-d98a-475b-a556-a0eac9c161b1	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
f07b33ff-d6c6-4d83-8952-1082c1cb3e09	11111111-1111-1111-1111-111111111111	1.04.0026	Eki Gunawan	emp-97@hris.local	628157176668	Operation Excellence	\N	Operator Quality Control	USER	ACTIVE	f5b7d5c9-9db3-4c4f-bb20-ad484609a5fd	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
e71658fe-a934-4cf0-bb19-b0ed3148d3d9	11111111-1111-1111-1111-111111111111	5.09.0027	Iman Ismail	emp-104@hris.local	6287821939236	Production	\N	Operator Assembly (MC. Polar)	USER	ACTIVE	e429cac4-1369-4324-9bf5-c928914ff923	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
3e2ebb4b-b8cf-4984-afd2-9e3dd87dd012	11111111-1111-1111-1111-111111111111	1.04.0031	Jajang Wahyudin	omzang@ymail.com	6282214561453	General Affairs	\N	Office Boy	USER	ACTIVE	e5fb2ec0-bf8f-46e6-a031-688b11f11d39	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
46450faf-9188-4a5f-a8eb-e7f60b3f9f1a	11111111-1111-1111-1111-111111111111	1.08.0020	Peri Indrianto	periinrianto48@gmail.com	6283820866313	Production	\N	Operator Assembly (MC. Aster - 1)	USER	ACTIVE	e429cac4-1369-4324-9bf5-c928914ff923	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
bc3a7e2e-9c3a-4d7e-a167-a0e3038b0f80	11111111-1111-1111-1111-111111111111	1.07.0060	Suryadi	suryadiarek@gmail.com	6285220868155	Production	\N	Maintenance Supervisor	APPROVER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
b2806445-d464-4185-a56f-23a12b964fc5	11111111-1111-1111-1111-111111111111	1.00.0007	Ucu	ucu_personal@yahoo.com	6289504488836	Factory	\N	Head of Factory	APPROVER	ACTIVE	7532f1f8-2f24-4304-95be-ef687666f728	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
0b6215c6-7669-4735-9d8c-ebd4bc20c953	11111111-1111-1111-1111-111111111111	1.10.0193	Abdul Rahman	abdulrahman4217@gmail.com	628112249993	Business Alliances & Partnership	\N	Head of Business Alliances & Partnership	APPROVER	ACTIVE	573409de-d56a-4858-989d-81a09591fce9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
b6b29139-3e3a-4f53-b9b5-e531b80a74cf	11111111-1111-1111-1111-111111111111	1.05.0035	Ahmad Andriana	ahmad.andriana@gmail.com	6281222492088	Syaamil Books	\N	Syaamil Books Project Leader	APPROVER	ACTIVE	dfa4c2a9-3382-45ff-8072-00f6273ab018	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
46154d2b-34fd-4f97-9e00-7afa60f6ce43	11111111-1111-1111-1111-111111111111	1.10.0212	Ari Priyatno	aripriyatno18@gmail.com	6285743695600	Sales & Program	\N	Sales Personal Selling (PS) SPV	APPROVER	ACTIVE	e02348de-9093-4b68-876b-be6f0a062515	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
b3f51027-c8c7-41cb-b65e-fa23241a33a4	11111111-1111-1111-1111-111111111111	1.99.0002	Asep Rochman	nc.sygma@yahoo.co.id	6285779544025	National Sales	\N	Sales Whole Retail (WR)	USER	ACTIVE	03484793-b5fd-4447-9881-327e849605a4	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
dddde0c9-966e-4243-b11d-4788f218a25d	11111111-1111-1111-1111-111111111111	5.21.0731	Denny Ismanto	dennyismanto1@gmail.com	6285723489373	Digital Marketing & Sales	\N	Creative Design	USER	ACTIVE	97b3e656-1cd1-4f53-aabd-6fbfb144f56b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
8787531b-d02c-4e1d-bc9b-a3b1a7b4088e	11111111-1111-1111-1111-111111111111	5.22.0782	Yuda Anggara	anggara74jgj@gmail.com	6282115612111	Factory	\N	Head of Plant Operation	APPROVER	ACTIVE	cbf47966-8673-4052-b99a-fbf00859da71	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
d981f589-96e4-4abd-a668-ce444aca3713	11111111-1111-1111-1111-111111111111	5.22.0790	Iis Marwati	ismarwati11@gmail.com	6285794368304	Syaamil Books	\N	Proofreader	USER	ACTIVE	b6b29139-3e3a-4f53-b9b5-e531b80a74cf	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
1cff118d-b4b0-4a58-8379-d8c96838f994	11111111-1111-1111-1111-111111111111	5.22.0794	Denon Andi Prasetyo	emp-2413@hris.local	6287742206998	Production	\N	Operator Front of Line	USER	ACTIVE	5ee8ef4e-2ef8-4fcd-bf0c-550b7106cee9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
9f3ffe20-ca25-47a6-8e9d-74f1f2f0c2d1	11111111-1111-1111-1111-111111111111	5.22.0806	Anggi	putraanggi631@gmail.com	6282324313287	Production	\N	Operator Front of Line	USER	ACTIVE	5ee8ef4e-2ef8-4fcd-bf0c-550b7106cee9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
f7e10acc-2860-46e7-bdcd-23e9688dda9a	11111111-1111-1111-1111-111111111111	5.22.0807	Fikri Maulidani	fikrimaulidani1105@gmail.com	6282318900903	Production	\N	Leader Assembly	APPROVER	ACTIVE	bc48fea8-fdb7-4b8f-9963-6ef5a137a248	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
d2d01bc9-4a33-44fb-8533-3b56fc95b7f6	11111111-1111-1111-1111-111111111111	5.22.0813	Aldiansyah	emp-2432@hris.local	6285859982974	Production	\N	Leader Assembly	APPROVER	ACTIVE	bc48fea8-fdb7-4b8f-9963-6ef5a137a248	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
88faaaff-c3cc-4f8c-ab7f-be4ce8e70632	11111111-1111-1111-1111-111111111111	1.11.0076	Fahrudin	nduk_arazi@yahoo.co.id	6285722749132	Syaamil Quran	\N	Content Reviewer	APPROVER	ACTIVE	7b9e2ede-bcd7-4958-8955-2cb9b8de3fc3	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
58c5d0e8-8cde-449d-aa31-cc3b355e1cb3	11111111-1111-1111-1111-111111111111	1.08.0068	Heri Tohari	heritoha@gmail.com	6283854567273	Syaamil Quran	\N	Content Writer	APPROVER	ACTIVE	7b9e2ede-bcd7-4958-8955-2cb9b8de3fc3	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
8642a760-0dab-4803-9f33-41453e72fd42	11111111-1111-1111-1111-111111111111	1.09.0026	Heru Erlangga	heru.timolangga@gmail.com	6287821952495	Procurement	\N	Head of Procurement	APPROVER	ACTIVE	e93e160e-4f39-483e-ad16-ab16aa498859	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
68cad849-c8b0-490b-a63d-703592698eb7	11111111-1111-1111-1111-111111111111	1.03.0018	Indra Laksana	indrapersonal@gmail.com	6281317042891	SKI	\N	Director of PT Sygma Kaya Imaji	APPROVER	ACTIVE	7532f1f8-2f24-4304-95be-ef687666f728	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
73614a23-939e-4dfb-8547-dcdaf5a0c5f5	11111111-1111-1111-1111-111111111111	1.05.0029	Siswo Setio	tiobaleendah@gmail.com	6282117083826	Syaamil Quran	\N	Layouter	APPROVER	ACTIVE	7b9e2ede-bcd7-4958-8955-2cb9b8de3fc3	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
085caa07-e543-4898-9b81-55244afd54ac	11111111-1111-1111-1111-111111111111	1.08.0071	Yuniarti Nurikhsan	yuni.ihsan@gmail.com	6285721898788	Rahla	\N	Head Of Tourizy	APPROVER	ACTIVE	7532f1f8-2f24-4304-95be-ef687666f728	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
ab982245-992a-4c4b-a195-2dd06a9bcb7d	11111111-1111-1111-1111-111111111111	1.10.0206	Adih Supriatna	adih.supriatna85@gmail.com	6281322492785	Warehouse & Distribution	\N	Warehouse Staff	USER	ACTIVE	f2c9daae-d98a-475b-a556-a0eac9c161b1	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
c55216b5-245c-4e59-b21d-6d7dc5f63a69	11111111-1111-1111-1111-111111111111	1.04.0022	Angga Adhari	anggakudo2408@gmail.com	6285720460476	General Affairs	\N	Head Of General Affairs	APPROVER	ACTIVE	d5de455f-5730-42f8-b67a-bf9a4bb6e20a	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
8899bd75-cc83-4172-a506-7e038ac0f554	11111111-1111-1111-1111-111111111111	1.11.0213	Ansori	emp-282@hris.local	6281391235177	Sales & Program	\N	Sales Whole Retail (WR)	USER	ACTIVE	a8772e74-edda-49fc-84b2-e25e95fb3323	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
0eb08b87-cae9-45fe-9c58-fdd1749205f7	11111111-1111-1111-1111-111111111111	201108636	Ape Sukarno	emp-356@hris.local	6281394075111	HCGA & Legal	\N	External GA	USER	ACTIVE	c55216b5-245c-4e59-b21d-6d7dc5f63a69	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
d2202b0b-7946-46da-9bb5-410ca76514ef	11111111-1111-1111-1111-111111111111	5.17.0421	Suryana	emp-375@hris.local	6281222801622	Production	\N	Operator Assembly	USER	ACTIVE	19440add-21b8-4833-a15b-3a9011fc165c	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
bdb2b35a-f0ee-476a-b712-f1e755550e1d	11111111-1111-1111-1111-111111111111	1.11.0217	Tri Siswanto	trisyamil85@gmail.com	6285643394856	Sales & Program	\N	Sales Personal Selling (PS)	USER	ACTIVE	46154d2b-34fd-4f97-9e00-7afa60f6ce43	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
7f329e6c-aa3b-41f3-b2c3-2dbe866f29ea	11111111-1111-1111-1111-111111111111	5.12.0129	Saraswati Purboningrum	saraswati_11301035_piksi@yahoo.com	6282214191760	Finance & Accounting PT MAC	\N	Head of Finance & Accounting PT MAC	APPROVER	ACTIVE	49aebd71-1841-4d99-ba10-936d3534b91c	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
1322458a-fd6f-4c8f-95b6-e09811bd1dd1	11111111-1111-1111-1111-111111111111	5.12.0154	Yuyun Yuhana	yuyunyuhana@gmail.com	6282123033997	Production	\N	Leader Assembly	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
39565d2d-ded1-4de1-8d8c-670919e9b894	11111111-1111-1111-1111-111111111111	5.22.0815	Alfiah Nur Chasanah	emp-2434@hris.local	6285640322009	Finance & Accounting PT MAC	\N	Finance Staff	USER	ACTIVE	7f329e6c-aa3b-41f3-b2c3-2dbe866f29ea	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
5fca7333-8a43-44d6-802a-6db504fca32d	11111111-1111-1111-1111-111111111111	5.22.0818	Shafa Galuh Aprilia	emp-2437@hris.local	62895380010588	Production	\N	Operator Assembly (MC. Aster/Jahit)	USER	ACTIVE	d2d01bc9-4a33-44fb-8533-3b56fc95b7f6	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
804c0243-3100-4f0a-917f-bf117f94828b	11111111-1111-1111-1111-111111111111	5.22.0821	Muhamad Fahmi Fauzi	fahmifauzi77@gmail.com	6282117828463	Operation Excellence	\N	Leader QA	APPROVER	ACTIVE	b2806445-d464-4185-a56f-23a12b964fc5	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
b6f03026-dfe5-4b80-87b4-31c1d1790009	11111111-1111-1111-1111-111111111111	5.22.0823	Wulan Suci Rahmadani	wulansuci77@gmail.com	62895415442649	Operation Excellence	\N	Leader Warehouse	APPROVER	ACTIVE	5b61c753-aebb-454f-a785-08f55b07a295	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
3388bf7b-1793-40f7-867b-c8b700b608ca	11111111-1111-1111-1111-111111111111	5.22.0828	Ridwan Hafidt Mutaqin	emp-2448@hris.local	6285721376332	Production	\N	Operator Assembly	USER	ACTIVE	f7e10acc-2860-46e7-bdcd-23e9688dda9a	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
a6152c0f-7564-4fb3-9c6b-4e6e95854e09	11111111-1111-1111-1111-111111111111	5.22.0829	Emus Muslihuddin	emp-2449@hris.local	6285872893317	Production	\N	Operator Front of Line	USER	ACTIVE	5ee8ef4e-2ef8-4fcd-bf0c-550b7106cee9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
68b9230c-7aa8-4419-974a-1512a13f1806	11111111-1111-1111-1111-111111111111	5.22.0831	Irma Saputri	emp-2451@hris.local	6281578571900	Production	\N	Operator Front of Line	USER	ACTIVE	5ee8ef4e-2ef8-4fcd-bf0c-550b7106cee9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
75b2e98c-7c3d-4cd4-b80a-2dcee1a55c70	11111111-1111-1111-1111-111111111111	5.22.0832	Joko Sumartopo	emp-2452@hris.local	6285642685266	Operation Excellence	\N	Security	USER	ACTIVE	3f62303a-9f6d-443d-a448-3ce6232a2c7b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
9542b007-2b7c-458a-bf4c-9abaec0804c2	11111111-1111-1111-1111-111111111111	5.23.0834	Shania Margareta Setiadi	emp-2454@hris.local	62895620133621	Production	\N	Operator Assembly	USER	ACTIVE	d2d01bc9-4a33-44fb-8533-3b56fc95b7f6	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
519c538e-2e9e-49ee-b430-e2dec58421cb	11111111-1111-1111-1111-111111111111	1.12.0001	Arifin Purnomo	ipung.syaamilquran@gmail.com	628161437753	Risk & Legal	\N	Direktur Risk & Legal	APPROVER	ACTIVE	7532f1f8-2f24-4304-95be-ef687666f728	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
8e1d5ad5-1000-4d2d-a4c9-b4dc463cb293	11111111-1111-1111-1111-111111111111	5.18.0516	Eka Asriyati	eka_asriyati@sygmacorp.com	6289656863722	National Sales	\N	Merchandiser	USER	ACTIVE	41c11613-fca2-485a-b707-f48c480a7277	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
fde75121-c0bf-4c54-860a-0524f5512943	11111111-1111-1111-1111-111111111111	1.12.0238	Agus Rohman	agusbobos@gmail.com	6281321607722	Syaamil Kids	\N	Layouter	APPROVER	ACTIVE	a9fc3fc8-bb76-4e29-b2f8-c5b4102f34cc	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
1d99bcc5-0624-4508-9a6c-66479add8dfa	11111111-1111-1111-1111-111111111111	5.13.0190	Dani Dwi Satya	dani_dwi_satya@sygmacorp.com	6285722541000	National Sales	\N	Sales Whole Retail (WR)	USER	ACTIVE	e0840164-ec3e-4d20-a7d0-0f3c4839f771	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
dd4e9440-fffd-446f-9522-9a804ea7080c	11111111-1111-1111-1111-111111111111	1.11.0173	Budi Santoso	budi.0174@gmail.com	628562213330	Risk & Legal	\N	Risk & Legal Manager	APPROVER	ACTIVE	519c538e-2e9e-49ee-b430-e2dec58421cb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
818564ab-a815-425d-a433-694d8951e4fb	11111111-1111-1111-1111-111111111111	5.13.0216	Iyan Suryana	iyan_suryana@sygmacorp.com	6285220122251	General Affairs	\N	Office Boy	USER	ACTIVE	e5fb2ec0-bf8f-46e6-a031-688b11f11d39	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
95471292-ed19-45f5-a127-858dbe430009	11111111-1111-1111-1111-111111111111	5.13.0196	Asep Dadan Hamdani	asep_dadan_hamdani@sygmacorp.com	6281221966283	Syaamil Quran	\N	Content Reviewer	APPROVER	ACTIVE	7b9e2ede-bcd7-4958-8955-2cb9b8de3fc3	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
7532f1f8-2f24-4304-95be-ef687666f728	11111111-1111-1111-1111-111111111111	1.11.0176	Riza Zacharias	emp-787@hris.local	6281220457458	PT. SYGMA EXAMEDIA ARKANLEEMA (HOLDING)	\N	Chairman	APPROVER	ACTIVE	\N	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
28978e01-634d-4f94-aa35-e359e6053e9b	11111111-1111-1111-1111-111111111111	9.13.0154	Sri Mulyani	sri_mulyani_@sygmacorp.com	62895411832616	Production	\N	Assembly Helper	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
843660f3-b216-4212-b7a8-66112381f200	11111111-1111-1111-1111-111111111111	5.23.0835	Indah Kurnia Esti	emp-2455@hris.local	6289505309135	Operation Excellence	\N	Operator QC	USER	ACTIVE	804c0243-3100-4f0a-917f-bf117f94828b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
5398f545-7bc3-48ab-a571-761748cbf259	11111111-1111-1111-1111-111111111111	5.23.0836	Santi Lestari	emp-2456@hris.local	6287825419383	Human Capital	\N	OD & Performance	USER	ACTIVE	587ac7cf-272e-4a33-b7e2-2297c0e27f9a	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
59b80cf4-1b63-4cfc-8ef3-ea57183f2591	11111111-1111-1111-1111-111111111111	9.23.1235	Rian Febriansyah	rianfebrian.rio@gmail.com	628882354426	Production	\N	Quality Control	USER	ACTIVE	8d8ffca0-cd92-43e5-ae5c-076a78d49882	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
09b0adb3-97d1-428d-8e25-9aabc860b920	11111111-1111-1111-1111-111111111111	9.23.1238	Muhammad Rifki Agung Budi Laksana	moehammadrifkii@gmail.com	6285924086649	Operation Excellence	\N	Quality Control Helper	USER	ACTIVE	f5b7d5c9-9db3-4c4f-bb20-ad484609a5fd	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
16bdcb52-bf87-493b-9519-259935a559a3	11111111-1111-1111-1111-111111111111	5.23.0839	Ines Trisnawati	emp-2465@hris.local	6287705044513	Finance	\N	Finance Staff	USER	ACTIVE	3314293b-4d38-4557-971a-b44c6d2abbac	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
f1809002-b1ee-419b-bb5b-60ab708507ae	11111111-1111-1111-1111-111111111111	5.23.0840	Deden Ramdani	emp-2466@hris.local	6285766036282	Accounting	\N	Accounting Staff	USER	ACTIVE	38f12c37-d6c6-4230-a6f7-f59aae68191c	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
c028d262-61f6-4b03-8ca9-4d5ed4949d65	11111111-1111-1111-1111-111111111111	5.23.0841	Nurul Ilmi	emp-2467@hris.local	6287792179132	Digital Marketing & Sales	\N	Marketplace Specialist	USER	ACTIVE	97b3e656-1cd1-4f53-aabd-6fbfb144f56b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
bd4a12dc-a3fd-48aa-a4ca-171fc8ecd793	11111111-1111-1111-1111-111111111111	5.23.0853	Danar Manggala	123danaraja@gmail.com	6287766933946	Production	\N	Leader Maintenance	APPROVER	ACTIVE	b2806445-d464-4185-a56f-23a12b964fc5	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
150c19d7-f73a-44ae-9317-a72a122acfab	11111111-1111-1111-1111-111111111111	5.23.0856	Alty Handayani	emp-2500@hris.local	628121447994	Merchandiser	\N	Merchandiser Staff	USER	ACTIVE	e93e160e-4f39-483e-ad16-ab16aa498859	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
e9deddfb-4e61-45f3-9327-cf0866288333	11111111-1111-1111-1111-111111111111	5.23.0861	Nizma Assyifa	assyifanizma20@gmail.com	6285157500503	RND	\N	Creative Development	USER	ACTIVE	8d8ffca0-cd92-43e5-ae5c-076a78d49882	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
fd6c97d0-ebe1-4837-b8e9-3b8a79e36253	11111111-1111-1111-1111-111111111111	5.23.0867	Khania Teressa Gunawan Putri	khaniaputri73@gmail.com	6282114070695	Sales & Marketing	\N	Affiliator Specialist	USER	ACTIVE	b1947ea3-8cc6-42f0-9585-5abef9daa37e	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
671c1907-2891-45e8-8b31-95c1c6615ebf	11111111-1111-1111-1111-111111111111	9.23.1271	Sherly Cindo Morlina	emp-2528@hris.local	6283178936606	Production	\N	Assembly Helper	USER	ACTIVE	f7e10acc-2860-46e7-bdcd-23e9688dda9a	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
89244795-06fc-442d-93c4-69bc5a0ca98b	11111111-1111-1111-1111-111111111111	9.23.1276	Laila Dwi Kurniawati	emp-2534@hris.local	6287873553221	Operation Excellence	\N	QC Helper	USER	ACTIVE	804c0243-3100-4f0a-917f-bf117f94828b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
d7a9ba87-c33a-48b9-b7fb-9f9391d208c5	11111111-1111-1111-1111-111111111111	5.23.0873	Yusuf Mauludin	emp-2536@hris.local	6281320729186	Business Commercial	\N	Strategic Account Manager (SPV)	APPROVER	ACTIVE	573409de-d56a-4858-989d-81a09591fce9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
253d54d2-ee90-4e98-af73-d65b67938430	11111111-1111-1111-1111-111111111111	9.23.1278	Ocha Amelia Sihani	ochasihani023@gmail.com	62895422618290	Operation Excellence	\N	QC Helper	USER	ACTIVE	804c0243-3100-4f0a-917f-bf117f94828b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
ba67c16c-ca51-4aaf-96d3-d54f5b8893e0	11111111-1111-1111-1111-111111111111	9.23.1283	Hanifa Qoriah	emp-2546@hris.local	6281327731917	Operation Excellence	\N	QC Helper	USER	ACTIVE	804c0243-3100-4f0a-917f-bf117f94828b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
919b544b-149b-491f-bfac-6aa27a947de3	11111111-1111-1111-1111-111111111111	9.23.1286	Anisa Nur Hidayah	an816959@gmail.com	6288237196313	Production	\N	Assembly Helper	USER	ACTIVE	d2d01bc9-4a33-44fb-8533-3b56fc95b7f6	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
ec079f5a-7d48-414e-9ed3-e1308b590aac	11111111-1111-1111-1111-111111111111	5.23.0878	Hilmi Maulana Zaky	emp-2559@hris.local	6287866940435	Production	\N	Operator Front of Line	USER	ACTIVE	5ee8ef4e-2ef8-4fcd-bf0c-550b7106cee9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
8cd05d3e-3d7a-4ab5-a63f-8e7747652d7d	11111111-1111-1111-1111-111111111111	5.23.0879	Wisnu Kurniawan	emp-2561@hris.local	62895333332102	Production	\N	Warehouse Staff	USER	ACTIVE	8d8ffca0-cd92-43e5-ae5c-076a78d49882	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
7392a816-dc5d-483c-a489-c6f17769f1f5	11111111-1111-1111-1111-111111111111	5.16.0363	Zulfahmi Abdillah	spidolkantor@gmail.com	6285275283738	Sales & Program	\N	Sales Personal Selling (PS)	USER	ACTIVE	e02348de-9093-4b68-876b-be6f0a062515	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
2a339bb4-e859-499a-9701-8834bf72fa49	11111111-1111-1111-1111-111111111111	5.16.0367	Inez Saraswati	inezz.saraswatii@yahoo.com	628562258791	Procurement	\N	Procurement Supervisor	APPROVER	ACTIVE	8642a760-0dab-4803-9f33-41453e72fd42	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
4ea2b41a-d0a1-438d-b483-9fab332d3357	11111111-1111-1111-1111-111111111111	5.16.0368	Dedi Sumpena	sumpenadedi33@gmail.com	6288802020575	Production	\N	Office Boy	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
22e272e4-badc-4c1e-bbdd-c98f5564c31e	11111111-1111-1111-1111-111111111111	9.16.0380	Zeni Prigandi	emp-1192@hris.local	6282121349659	Production	\N	Assembly Helper (MC. Press Blok Lem)	USER	ACTIVE	19440add-21b8-4833-a15b-3a9011fc165c	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
9c0d87e5-666f-4687-b806-844f359c30fb	11111111-1111-1111-1111-111111111111	1.12.0195	Yusuf Sobari	arilianazla@gmail.com	6282230732751	Production	\N	Head Of Production	APPROVER	ACTIVE	8787531b-d02c-4e1d-bc9b-a3b1a7b4088e	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
c2c02300-d596-411f-83d8-e08a7135a168	11111111-1111-1111-1111-111111111111	1.12.0196	Septian Widiana	emp-1209@hris.local	6282120144472	Production	\N	Operator Printing	USER	ACTIVE	91e45656-2e6f-4bcf-936a-a04881f3b617	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
67e29e40-5b7d-4f29-b5bb-1c1cdef2ff6a	11111111-1111-1111-1111-111111111111	1.06.0198	Lili Supriadi	emp-1211@hris.local	6282129596449	Production	\N	Operator Front of Line (MC. Stahl - 1)	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
e02348de-9093-4b68-876b-be6f0a062515	11111111-1111-1111-1111-111111111111	5.16.0380	Dedi Wahyudi	dedi.wyd@gmail.com	6282216931689	SDQ	\N	Head Of PT SDQ	APPROVER	ACTIVE	7532f1f8-2f24-4304-95be-ef687666f728	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
a2cf858c-3d58-49f4-a3f4-d734e3b67f09	11111111-1111-1111-1111-111111111111	5.16.0382	Novi Nur Andhita	novinur200@gmail.com	6282217818805	Marketing Syaamil Quran	\N	Content Production	USER	ACTIVE	8dfcb271-d729-4a1d-b3bb-6515d601e2cb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
5ac4a7b0-1323-4492-b9bf-300a0cc85c7e	11111111-1111-1111-1111-111111111111	5.24.0880	Muhammad Andhika Rahmani	ranzdhika@gmail.com	6282124847648	Digital Commerce	\N	UI/UX Designer	USER	ACTIVE	6ff1d069-24e4-4436-894a-7742756d278d	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
5402e9b2-4645-4bf2-9623-722abd2be8d6	11111111-1111-1111-1111-111111111111	5.24.0881	Ruli Aftiani	emp-2564@hris.local	6285222271312	Digital Marketing & Sales	\N	KOL & Affiliate Specialist	USER	ACTIVE	97b3e656-1cd1-4f53-aabd-6fbfb144f56b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
294e5f1c-4239-4d7f-82da-d1204d90b369	11111111-1111-1111-1111-111111111111	9.23.1306	Mita Kurniawati	kurniawatimita13@gmail.com	6281617982623	Production	\N	Assembly Helper	USER	ACTIVE	f7e10acc-2860-46e7-bdcd-23e9688dda9a	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
8e5e2199-6c49-42fe-900b-6660866d1945	11111111-1111-1111-1111-111111111111	9.23.1310	Shinta Nur Fauzi	emp-2577@hris.local	6288980314745	Operation Excellence	\N	QC Helper	USER	ACTIVE	804c0243-3100-4f0a-917f-bf117f94828b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
b082da9d-6d9c-4cc1-8e26-b720f158a7e1	11111111-1111-1111-1111-111111111111	9.24.1315	Arlina Puspa Dewi	emp-2584@hris.local	6288239671669	Production	\N	Assembly Helper	USER	ACTIVE	f7e10acc-2860-46e7-bdcd-23e9688dda9a	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
587ac7cf-272e-4a33-b7e2-2297c0e27f9a	11111111-1111-1111-1111-111111111111	5.24.0884	Imamah Nur Maulina	ima.syaamilgroup@gmail.com	628170238018	Human Capital	\N	Head of Human Capital	APPROVER	ACTIVE	cbf47966-8673-4052-b99a-fbf00859da71	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
c08ae6ae-b37a-4a8e-96c4-fc25952747f4	11111111-1111-1111-1111-111111111111	5.24.0887	Reni Nuraeni	irennuraeni@yahoo.com	6285794937018	Finance & Accounting	\N	Finance Staff	USER	ACTIVE	3314293b-4d38-4557-971a-b44c6d2abbac	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
b29b6b93-21ab-4b92-94d9-def870e017f0	11111111-1111-1111-1111-111111111111	5.24.0890	Irham Naqibanussalam	emp-2596@hris.local	6285724365393	Finance Planning & Analysis	\N	Financial Planning & Analysis	USER	ACTIVE	8f7fbd9c-aa98-456a-a1ed-a229c01df11b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
aac1ceb8-85ad-48b3-880f-1b0ddc0a1663	11111111-1111-1111-1111-111111111111	5.24.0892	Indah Retno Sari	indahretnosari0212@gmail.com	62895410000744	Operation Excellence	\N	Admin Produksi	USER	ACTIVE	5b61c753-aebb-454f-a785-08f55b07a295	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
428e1ef2-add1-4f1c-9885-3f7f6ef709b8	11111111-1111-1111-1111-111111111111	5.24.0894	Khakim Rofida	kkhakim61@gmail.com	6288225375628	Production	\N	Operator Assembly	USER	ACTIVE	d2d01bc9-4a33-44fb-8533-3b56fc95b7f6	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
1430cf68-cf7d-4337-9730-04cdadd533a2	11111111-1111-1111-1111-111111111111	5.24.0895	Rahadian Nurudin	rahardianurudin@gmail.com	6281227186833	Operation Excellence	\N	Driver	DRIVER	ACTIVE	b6f03026-dfe5-4b80-87b4-31c1d1790009	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
9319007a-4304-446c-bce1-8cd5119f985d	11111111-1111-1111-1111-111111111111	5.24.0897	Razif Akmal Syarifain	razifakmal03@gmail.com	6287719156258	Production	\N	Operator Assembly	USER	ACTIVE	d2d01bc9-4a33-44fb-8533-3b56fc95b7f6	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
48312f08-9963-4384-8b27-b29dad186393	11111111-1111-1111-1111-111111111111	9.24.1340	Dewi Widiana	emp-2628@hris.local	6283135267502	Production	\N	Assembly Helper	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
78082b2f-5367-40f4-8b62-8dda970ed172	11111111-1111-1111-1111-111111111111	5.24.0904	Ina Munica	emp-2634@hris.local	6285864040295	Digital Commerce	\N	Content Production	USER	ACTIVE	46dd2a86-a213-4e9c-8034-31209008a2e1	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
8e34b460-3084-46a0-bbfa-64ff8b1b7086	11111111-1111-1111-1111-111111111111	5.24.0907	Rifhaldy Fadhlur Jamaludin	emp-2638@hris.local	6282261851815	Merchandiser	\N	Merchandiser Staff	USER	ACTIVE	97b3e656-1cd1-4f53-aabd-6fbfb144f56b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
e93e160e-4f39-483e-ad16-ab16aa498859	11111111-1111-1111-1111-111111111111	5.24.0909	Tris Kristiawan	emp-2640@hris.local	628122772529	Merchandiser	\N	Head of SCM	APPROVER	ACTIVE	cbf47966-8673-4052-b99a-fbf00859da71	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
4a0403ca-f749-4367-8307-b138fa03f419	11111111-1111-1111-1111-111111111111	9.24.1346	Juniandi Saputra	emp-2641@hris.local	6289530067901	NBOM	\N	Operator Logistic	USER	ACTIVE	e0840164-ec3e-4d20-a7d0-0f3c4839f771	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
b72829fc-60d1-46ee-b321-c6f1c8e6a92a	11111111-1111-1111-1111-111111111111	5.24.0911	Silvia Nur Yuniasari	silvinurs7@gmail.com	6283195008258	New Sygma Innovation	\N	Executive Operation Officer	USER	ACTIVE	cbf47966-8673-4052-b99a-fbf00859da71	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
78e5caff-5c71-490b-a5c5-fb0863f44099	11111111-1111-1111-1111-111111111111	5.24.0912	Isharianto Syahputra Sinambela	ari81maimun@gmail.com	6281265400955	National Sales	\N	Sales Whole Retail (WR)	USER	ACTIVE	e0840164-ec3e-4d20-a7d0-0f3c4839f771	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
4538e5c3-ddfe-4289-b939-c4f77d14b201	11111111-1111-1111-1111-111111111111	5.17.0456	Sutarmin	emp-1537@hris.local	6287737732469	National Sales	\N	Sales Whole Retail (WR)	USER	ACTIVE	03484793-b5fd-4447-9881-327e849605a4	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
f03133b8-a896-49d6-9777-da7c890d6e06	11111111-1111-1111-1111-111111111111	5.17.0458	Safitri Lusiana Diastuti	fit.lusi@gmail.com	6285322715551	Syaamil Kids	\N	Head of Development for Kids	APPROVER	ACTIVE	dfa4c2a9-3382-45ff-8072-00f6273ab018	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
897815c1-1ce5-49d9-8767-b536268427be	11111111-1111-1111-1111-111111111111	5.17.0465	Amirotul Lailia	amirotullailia@gmail.com	6285708588444	Sales & Program	\N	Sales Personal Selling (PS)	USER	ACTIVE	e3abec33-bd1e-4935-b78e-b9df0d35b5e2	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
13af943f-afae-425f-9256-82afae2effa8	11111111-1111-1111-1111-111111111111	9.17.0617	Jesi Rosalina	emp-1563@hris.local	6285158336854	Operation Excellence	\N	Quality Control Helper	USER	ACTIVE	f5b7d5c9-9db3-4c4f-bb20-ad484609a5fd	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
c90f358d-1f07-4e46-b869-a8c2562083e9	11111111-1111-1111-1111-111111111111	9.17.0619	Wulan Eka Sari	emp-1565@hris.local	6285793347281	Production	\N	Assembly Helper	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
5bac8bae-df04-429f-98dc-78b8f664866d	11111111-1111-1111-1111-111111111111	5.17.0473	Mustika Kelana	kelanamustika09@gmail.com	6287786556966	Warehouse & Distribution	\N	Warehouse Staff	USER	ACTIVE	f2c9daae-d98a-475b-a556-a0eac9c161b1	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
42b48270-0ce6-4aab-b1da-1f3d92fc429b	11111111-1111-1111-1111-111111111111	9.17.0639	Bella Sriandini	emp-1593@hris.local	6282129258789	Production	\N	Front of Line Helper	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
df917387-7da9-4318-9982-64c28bad07cf	11111111-1111-1111-1111-111111111111	9.17.0640	Fuza Amalya Rachmat	emp-1594@hris.local	6289526681909	Operation Excellence	\N	Quality Control Helper	USER	ACTIVE	f5b7d5c9-9db3-4c4f-bb20-ad484609a5fd	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
3be5b2e6-15be-4f9f-86a8-f7ee14643c55	11111111-1111-1111-1111-111111111111	5.17.0475	Andi Sulistyo Nugroho	andisulistyonugroho@gmail.com	6285262837118	Software Development	\N	Head Of Software Development	APPROVER	ACTIVE	5babb254-5f42-4fc0-9d52-92801c9c6f0d	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
144e7f8c-8b35-4c3f-aeaf-70a4189aad0a	11111111-1111-1111-1111-111111111111	5.18.0548	Devi Arizki	deviarizki1998@gmail.com	6282111710107	General Affairs	\N	Office Boy	USER	ACTIVE	e5fb2ec0-bf8f-46e6-a031-688b11f11d39	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
31565a19-fd6f-47da-882b-f8fe04f978a0	11111111-1111-1111-1111-111111111111	9.24.1349	Panji Vitrana Samiaji	emp-2648@hris.local	6288901861306	General Affairs	\N	Office Boy	USER	ACTIVE	4cacbea4-4631-4e17-b545-5cc0f765f010	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
9e65c313-f13d-447d-9d92-489d1618044b	11111111-1111-1111-1111-111111111111	5.24.0915	Zaky Muhamad	zakymuhamad271@gmail.com	6282116060404	Customer Relationship	\N	Admin	USER	ACTIVE	e02348de-9093-4b68-876b-be6f0a062515	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
e354fb0f-057f-41f9-80a8-5f7b7acc3713	11111111-1111-1111-1111-111111111111	9.24.1352	Khalishyanda Fatwah	emp-2654@hris.local	6283837089981	Digital Marketing & Sales	\N	Content Creator	USER	ACTIVE	97b3e656-1cd1-4f53-aabd-6fbfb144f56b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
4ace493d-c436-4719-bce8-febfb097f77f	11111111-1111-1111-1111-111111111111	9.24.1353	Fitri Amelia Amanda	emp-2655@hris.local	\N	Digital Marketing & Sales	\N	Live Streamer	USER	ACTIVE	97b3e656-1cd1-4f53-aabd-6fbfb144f56b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
7bae5e13-91ea-40e6-8666-e1f05e662029	11111111-1111-1111-1111-111111111111	9.24.1357	Dian Afifah	emp-2659@hris.local	62895389996754	Digital Marketing & Sales	\N	Content Creator	USER	ACTIVE	97b3e656-1cd1-4f53-aabd-6fbfb144f56b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
7e2442fb-2fa0-451e-b7e4-6ef24a648e0b	11111111-1111-1111-1111-111111111111	5.24.0917	Andini Rodiatul Amanah	andiniamanag@gmail.com	6282118774573	Production	\N	PPIC Staff	USER	ACTIVE	8d8ffca0-cd92-43e5-ae5c-076a78d49882	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
c63bd1a9-6cf5-4e5e-ad63-1715d479d659	11111111-1111-1111-1111-111111111111	5.24.0918	Ilham Taofik Hidayat	ilhamtaofikhidayat5@gmail.com	628987982749	Operation Excellence	\N	Prepress (MC. CTP)	USER	ACTIVE	5b61c753-aebb-454f-a785-08f55b07a295	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
79f54901-bd71-4e3e-b344-95b256f09150	11111111-1111-1111-1111-111111111111	5.24.0920	Irpan Hilmi	emp-2683@hris.local	6285524620794	Operation Excellence	\N	Leader Research & Development	USER	ACTIVE	b2806445-d464-4185-a56f-23a12b964fc5	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
d98ec2c3-faf9-407a-b4a5-c9f20b8f4f9f	11111111-1111-1111-1111-111111111111	5.24.0924	Kamal Abdurrahman	emp-2687@hris.local	628988007707	R&D	\N	Research & Development Traffic	USER	ACTIVE	3e18a66f-1fee-4419-b163-32e7ff8a4c02	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
e7039979-6d76-449d-a55d-cb7cf49814f9	11111111-1111-1111-1111-111111111111	9.24.1379	Iwan Mulyana	emp-2689@hris.local	6281573873171	Production	\N	Front of Line Helper (MC. Stahl - 1)	USER	ACTIVE	e429cac4-1369-4324-9bf5-c928914ff923	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
9c85c8ef-7758-4063-bdaf-29d4ef91f9ac	11111111-1111-1111-1111-111111111111	5.24.0926	Davit Irawan	davitirawan7@gmail.com	6285173266221	Digital Commerce	\N	Content Production	USER	ACTIVE	46dd2a86-a213-4e9c-8034-31209008a2e1	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
b87e03eb-18cc-405a-8180-3000a4882cbc	11111111-1111-1111-1111-111111111111	5.24.0927	Pirman Nur Graha	firmannugrah08@gmail.com	6282120809153	Production	\N	Operator Front Of Line (MC. Stahl - 1)	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
9c2bea5e-98aa-4ad2-8962-521ce8943bb3	11111111-1111-1111-1111-111111111111	5.24.0928	Denis Maulana	fakihdenis@gmail.com	6285794550597	Procurement For Production	\N	Procurement Staff for Production	USER	ACTIVE	2a339bb4-e859-499a-9701-8834bf72fa49	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
fa9a286a-d11e-4c69-93df-92fc1f0ecf83	11111111-1111-1111-1111-111111111111	5.24.0930	Wildan Maulana	wildanmaulana9894@gmail.com	6282126344210	Production	\N	Operator Assembly (MC. Casemaker Semi Otomatis)	USER	ACTIVE	19440add-21b8-4833-a15b-3a9011fc165c	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
8a70eed7-d237-47de-b178-7aa657e6f33c	11111111-1111-1111-1111-111111111111	5.24.0931	Eko Setiawan	ekoawan008@gmail.com	6289662514658	Production	\N	Operator Maintenance	USER	ACTIVE	bc3a7e2e-9c3a-4d7e-a167-a0e3038b0f80	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
2e22d45c-86f3-457d-bd74-4ce9cf67ffde	11111111-1111-1111-1111-111111111111	5.24.0933	Hisyam Kamil	hisyam.maung@gmail.com	6282124052363	Sales & Marketing	\N	Live Streamer Specialist	USER	ACTIVE	b1947ea3-8cc6-42f0-9585-5abef9daa37e	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
cbf47966-8673-4052-b99a-fbf00859da71	11111111-1111-1111-1111-111111111111	5.18.0554	Muhammad Zuhdan Ainul Ihsan	zuhdanihsan02@gmail.com	6281223672351	New Sygma Innovation	\N	Director of New Sygma Innovation	APPROVER	ACTIVE	7532f1f8-2f24-4304-95be-ef687666f728	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
38f12c37-d6c6-4230-a6f7-f59aae68191c	11111111-1111-1111-1111-111111111111	5.19.0566	Nada Rohadatul Aisy	nadaarohadatul@yahoo.com	6281564949196	Accounting	\N	Head of Accounting	APPROVER	ACTIVE	49aebd71-1841-4d99-ba10-936d3534b91c	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
a071a9eb-4a81-4a53-9596-dd737ece49c2	11111111-1111-1111-1111-111111111111	5.19.0570	Rani Sri Wahyuni	raswahyuni@gmail.com	6285323414534	Human Capital	\N	Compben & Industrial Relations	USER	ACTIVE	587ac7cf-272e-4a33-b7e2-2297c0e27f9a	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
41c11613-fca2-485a-b707-f48c480a7277	11111111-1111-1111-1111-111111111111	5.19.0572	Hendri Herdiana	hendri.herdiana@gmail.com	6282116602288	National Sales	\N	Sales Support Leader	APPROVER	ACTIVE	e0840164-ec3e-4d20-a7d0-0f3c4839f771	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
d5c0ef86-f132-43f1-ab31-0ea17ea70d55	11111111-1111-1111-1111-111111111111	5.19.0582	Mochamad Topan	mochamadtopan90@gmail.com	6283822624576	Operation Excellence	\N	R&D Staff	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
bfe62006-e654-41b9-adb3-2f0ccb1f78f0	11111111-1111-1111-1111-111111111111	9.24.1390	Saskia Atikah Nurjannah	emp-2712@hris.local	6287728728942	Production	\N	Front of Line Helper	USER	ACTIVE	5ee8ef4e-2ef8-4fcd-bf0c-550b7106cee9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
1826600c-f2ad-4529-b037-87e2484a4a85	11111111-1111-1111-1111-111111111111	5.24.0937	Ari Suryanto	ari_suryanto@sygmacorp.com	6289504133045	Production	\N	Operator Front of Line (MC. Sthal - 2)	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
cd6d250b-d856-4a61-8e34-b611e5ac7d4a	11111111-1111-1111-1111-111111111111	9.24.1392	Luthfi Afif Daryanto	emp-2715@hris.local	62882008223731	Operation Excellence	\N	Assembly Helper	USER	ACTIVE	d2d01bc9-4a33-44fb-8533-3b56fc95b7f6	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
3f62303a-9f6d-443d-a448-3ce6232a2c7b	11111111-1111-1111-1111-111111111111	5.24.0938	Muhammad Rizqi Alfian	emp-2721@hris.local	6282126168747	Operation Excellence	\N	HCGA Supervisor	APPROVER	ACTIVE	b2806445-d464-4185-a56f-23a12b964fc5	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
b9c4f7d0-8eb7-4417-943e-023bfb272414	11111111-1111-1111-1111-111111111111	5.24.0940	Febbyliyani Anggraeni Putri	febbyap06@gmail.com	6289608278707	Finance Planning & Analysis	\N	Financial Planning & Analysis	USER	ACTIVE	8f7fbd9c-aa98-456a-a1ed-a229c01df11b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
87273685-6e4c-43a6-be4f-474f06a324ac	11111111-1111-1111-1111-111111111111	9.24.1405	Imam Irsyad Ma'ruf	emp-2731@hris.local	6285867119773	Production	\N	Assembly Helper	USER	ACTIVE	f7e10acc-2860-46e7-bdcd-23e9688dda9a	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
352b365b-ab2f-4677-96c9-04dfd00a7645	11111111-1111-1111-1111-111111111111	9.24.1406	Dananto	emp-2732@hris.local	62895391944445	Operation Excellence	\N	GA	USER	ACTIVE	3f62303a-9f6d-443d-a448-3ce6232a2c7b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
ec2df7d8-060d-4df6-a79f-f7f95bdff9d2	11111111-1111-1111-1111-111111111111	9.24.1411	Rian Widi Prasetyo	emp-2738@hris.local	62895391250307	Operation Excellence	\N	Warehouse Helper	USER	ACTIVE	b6f03026-dfe5-4b80-87b4-31c1d1790009	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
fc8c4e37-6299-4ae5-97d0-eabf46367540	11111111-1111-1111-1111-111111111111	9.24.1412	Nova Kuncoro Adi	emp-2739@hris.local	\N	Production	\N	Assembly Helper	USER	ACTIVE	d2d01bc9-4a33-44fb-8533-3b56fc95b7f6	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
c6cf29e4-1ace-4fe5-9a08-56c02519509b	11111111-1111-1111-1111-111111111111	9.24.1414	Ina Lestari	emp-2741@hris.local	6289654225437	Digital Marketing & Sales	\N	Customer Service	USER	ACTIVE	97b3e656-1cd1-4f53-aabd-6fbfb144f56b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
313ce412-6a1f-4659-80ad-0a71571c9263	11111111-1111-1111-1111-111111111111	5.24.0942	Hendri Setiawan	hendriazima@gmail.com	6285220304465	Syaamil Quran	\N	Layouter	USER	ACTIVE	7b9e2ede-bcd7-4958-8955-2cb9b8de3fc3	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
5c53517a-7625-4fa8-a2ba-0a2be961f018	11111111-1111-1111-1111-111111111111	9.24.1419	Ria Rahmawati	emp-2747@hris.local	6287835334747	Operation Excellence	\N	QC Helper	USER	ACTIVE	804c0243-3100-4f0a-917f-bf117f94828b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
5207aec6-ea35-4974-9dae-f9983d54b3d9	11111111-1111-1111-1111-111111111111	9.24.1420	Nurul Yulistia Putri	emp-2748@hris.local	6283836567739	Production	\N	Front of Line Helper	USER	ACTIVE	5ee8ef4e-2ef8-4fcd-bf0c-550b7106cee9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
c91342a5-e4ab-407b-9539-96553a515683	11111111-1111-1111-1111-111111111111	5.24.0943	Ramji Fitra Oktavian	ramjifo@gmail.com	6289657784329	Production	\N	Operator Front of Line	USER	ACTIVE	5ee8ef4e-2ef8-4fcd-bf0c-550b7106cee9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
0213bec9-de61-4f04-ab0f-4ce14f1f7d6e	11111111-1111-1111-1111-111111111111	5.24.0944	Fajria Husna Syahputra	husnasyahputraf@gmail.com	6283823214490	Production	\N	Operator Front of Line	USER	ACTIVE	5ee8ef4e-2ef8-4fcd-bf0c-550b7106cee9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
30aecf09-e0fe-4004-be41-626ec3fdc569	11111111-1111-1111-1111-111111111111	5.24.0945	Muhammad Nabilahuda	mnabilhuda16@gmail.com	6288222065760	Production	\N	Operator Front of Line	USER	ACTIVE	5ee8ef4e-2ef8-4fcd-bf0c-550b7106cee9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
2bd60da4-9b52-437d-a9e3-b9a0e6c7acd1	11111111-1111-1111-1111-111111111111	9.24.1425	Mohammad Thoyibi	emp-2756@hris.local	6287866281231	Production	\N	Assembly Helper	USER	ACTIVE	f7e10acc-2860-46e7-bdcd-23e9688dda9a	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
46382f66-35cb-48b0-b6a7-3a31f8aa30c9	11111111-1111-1111-1111-111111111111	5.24.0946	Adjeng Nur Hidayah	emp-2759@hris.local	6282130403131	Sales & Marketing	\N	Marketing Support	USER	ACTIVE	b2806445-d464-4185-a56f-23a12b964fc5	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
50a79aad-c8f7-4097-b4cb-b816ebaa3022	11111111-1111-1111-1111-111111111111	9.24.1428	Muhammad Ra'is Ash-Sidiqy	emp-2760@hris.local	6285136630323	Production	\N	Finishing	USER	ACTIVE	b6f03026-dfe5-4b80-87b4-31c1d1790009	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
5003558a-0ccc-4b10-b5c3-605e835be9c9	11111111-1111-1111-1111-111111111111	5.24.0950	Muhammad Wicaksono	amatdomino@gmail.com	6285803712146	Production	\N	Operator Front of Line	USER	ACTIVE	5ee8ef4e-2ef8-4fcd-bf0c-550b7106cee9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
d586451b-687f-4dbc-bc81-87a71f54b111	11111111-1111-1111-1111-111111111111	9.24.1441	Shavina Aulia Nurul Aini Rezkya	shavinaaulianraini6@gmail.com	6288218256684	Digital Marketing & Sales	\N	Affiliate Specialist	USER	ACTIVE	97b3e656-1cd1-4f53-aabd-6fbfb144f56b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
a798ff1d-4f75-4239-b44c-6e33744335a5	11111111-1111-1111-1111-111111111111	5.25.0952	Ary Pradoto	arypradoto27@gmail.com	6285777353667	Operation Excellence	\N	Security	USER	ACTIVE	3f62303a-9f6d-443d-a448-3ce6232a2c7b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
1ad95968-2bbe-48aa-8055-95a1bfcbda6a	11111111-1111-1111-1111-111111111111	9.25.1447	Yusuf Khanansyah	yusufkhanansyah38@gmail.com	6285795730167	Digital Marketing & Sales	\N	Live Streamer	USER	ACTIVE	97b3e656-1cd1-4f53-aabd-6fbfb144f56b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
049c05bb-178e-4696-91c9-1c49c6916ab7	11111111-1111-1111-1111-111111111111	5.24.0948	Alya Nadiyah Suryo	alyanadiyah09@gmail.com	6285772519470	Strategic Management	\N	Strategic Performance Analyst	USER	ACTIVE	d5de455f-5730-42f8-b67a-bf9a4bb6e20a	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
068dad7f-9780-4ca9-bd4c-a5b7c3803de1	11111111-1111-1111-1111-111111111111	9.25.1452	Yunda Faradilla	emp-2794@hris.local	6282316350352	Corporate Communication	\N	Admin Toko	USER	ACTIVE	42a3de98-110d-4c8b-926a-77ea3918b935	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
bc48fea8-fdb7-4b8f-9963-6ef5a137a248	11111111-1111-1111-1111-111111111111	5.25.0958	Muhammad Alan Suherman	mralannn991@gmail.com	6282240020045	Production	\N	Assembly Supervisor	APPROVER	ACTIVE	b2806445-d464-4185-a56f-23a12b964fc5	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
7051ff2f-e943-4368-8115-1e26c46f0e94	11111111-1111-1111-1111-111111111111	5.20.0665	Agus Sunarya	agusaryafadhilah@gmail.com	6285652120024	Production	\N	Operator Assembly (MC. Punch)	USER	ACTIVE	19440add-21b8-4833-a15b-3a9011fc165c	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
c07fec17-969a-4299-812d-1104298fadd6	11111111-1111-1111-1111-111111111111	5.20.0666	Adam Bati Permana	adambatti100@gmail.com	6285793108802	Production	\N	Leader QC (Probation)	USER	ACTIVE	b2806445-d464-4185-a56f-23a12b964fc5	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
b7f3e701-5a52-4cde-837d-d8e942f1cf43	11111111-1111-1111-1111-111111111111	5.20.0667	Sandi Kurniawan	355sandikurniawan@gmail.com	6285559637576	Production	\N	Operator Assembly (MC. Aster - 2)	USER	ACTIVE	e429cac4-1369-4324-9bf5-c928914ff923	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
7aecc5ed-11f3-40cb-b710-ac933391bdf3	11111111-1111-1111-1111-111111111111	5.20.0668	Syarif	emp-2145@hris.local	6281220866166	Production	\N	Operator Front of Line (MC. Stahl - 1)	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
5b030c67-6653-4ae7-8767-90a9f87b436b	11111111-1111-1111-1111-111111111111	5.20.0669	A Jodi	emp-2146@hris.local	6287872882561	Production	\N	Operator Production	USER	ACTIVE	bc48fea8-fdb7-4b8f-9963-6ef5a137a248	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
d0e6bee0-afde-447e-844f-4e6227a650c5	11111111-1111-1111-1111-111111111111	5.20.0670	Sandi Kusnandar	shandyghaziya@gmail.com	6289670119661	Production	\N	Operator Assembly (MC. Punch)	USER	ACTIVE	e429cac4-1369-4324-9bf5-c928914ff923	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
ae763c03-8122-436a-b6b5-669c3a078476	11111111-1111-1111-1111-111111111111	5.20.0671	Hadi Ahmad Wahid	emp-2148@hris.local	628979987417	Operation Excellence	\N	Operator Quality Control	USER	ACTIVE	f5b7d5c9-9db3-4c4f-bb20-ad484609a5fd	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
09acf45f-5230-4046-addb-eece220bc2ab	11111111-1111-1111-1111-111111111111	5.20.0673	Galih Anarqi	galihanarqi@gmail.com	6287788132718	Syaamil Kids	\N	Ilustrator	USER	ACTIVE	a9fc3fc8-bb76-4e29-b2f8-c5b4102f34cc	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
fc89d8b7-e1d2-456d-a1e5-abb5c85721ae	11111111-1111-1111-1111-111111111111	5.20.0674	Intan Tichpahani	intantichpahani@gmail.com	62859106730469	Digital Commerce	\N	Imers & CRM	USER	ACTIVE	46dd2a86-a213-4e9c-8034-31209008a2e1	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
2728eba7-c13c-40c5-8b33-bdcd235250a2	11111111-1111-1111-1111-111111111111	5.25.0956	Wanti Ayu Aprilian	wanshere.work@gmail.com	6285157603399	Syaamil Kids	\N	Editor	USER	ACTIVE	a9fc3fc8-bb76-4e29-b2f8-c5b4102f34cc	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
e3139d9a-ba1e-45c6-82ba-f3d3ad5f7cad	11111111-1111-1111-1111-111111111111	9.25.1460	Hamida Ramadhani	emp-2808@hris.local	6282135065053	Production	\N	Assembly Helper	USER	ACTIVE	d2d01bc9-4a33-44fb-8533-3b56fc95b7f6	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
f9ff8889-da99-49f7-9b27-df37f9d000a9	11111111-1111-1111-1111-111111111111	9.25.1461	Monicasari	emp-2809@hris.local	62882007163066	Production	\N	Assembly Helper	USER	ACTIVE	d2d01bc9-4a33-44fb-8533-3b56fc95b7f6	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
52c0a261-3a27-464b-b44a-d332762f6c99	11111111-1111-1111-1111-111111111111	9.25.1462	Rifqi Nur Ramadhan	emp-2810@hris.local	6289644212950	Production	\N	Warehouse	USER	ACTIVE	8d8ffca0-cd92-43e5-ae5c-076a78d49882	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
c0596de9-9b5f-4a75-a336-31143d8d9778	11111111-1111-1111-1111-111111111111	5.25.0964	Agus Syarifudin	agusgemblung01@gmail.com	6281943737676	Operation Excellence	\N	Security	USER	ACTIVE	3f62303a-9f6d-443d-a448-3ce6232a2c7b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
afd50dd9-a766-4176-be01-1ba21542159f	11111111-1111-1111-1111-111111111111	5.25.0977	Gilank Pamungkas	gilankpamungkas249@gmail.com	6289693217941	General Affairs	\N	Security	USER	ACTIVE	3f62303a-9f6d-443d-a448-3ce6232a2c7b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
44ea7420-4c55-44c7-9a35-da298eabaa72	11111111-1111-1111-1111-111111111111	5.25.0968	Kusnandar	kusn20921@gmail.com	6283102036041	Production	\N	Operator Assembly	USER	ACTIVE	d2d01bc9-4a33-44fb-8533-3b56fc95b7f6	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
dc5db851-c39e-466e-8e3a-ab12102f7754	11111111-1111-1111-1111-111111111111	5.25.0974	Saefulloh Hidayat	kingzaken5@gmail.com	6283840246650	Production	\N	Operator Front of Line	USER	ACTIVE	5ee8ef4e-2ef8-4fcd-bf0c-550b7106cee9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
ffc369b8-eae0-4bca-8c01-9c5ba4d1807f	11111111-1111-1111-1111-111111111111	5.25.0975	Eka Febrianti Safitri	ekafebianti1998@gmail.com	62895389996754	Finance	\N	Finance Staff	USER	ACTIVE	a4737649-734b-4a54-8646-f7758ca575c8	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
f2ac1308-11ee-4c47-bebb-9e81d7f9e4bb	11111111-1111-1111-1111-111111111111	5.25.0976	Fathiya Khansa Nur Athifah	fathiyakhns@gmail.com	6285659604490	Sales & Marketing	\N	Content Creator	USER	ACTIVE	b1947ea3-8cc6-42f0-9585-5abef9daa37e	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
441051e7-4ab0-40a1-885f-92f5e4348906	11111111-1111-1111-1111-111111111111	5.25.0981	Muhammad Farhan Ferdiansyah	farhanferdiansyah01@gmail.con	6282112860980	Sales & Marketing	\N	Account Manager	USER	ACTIVE	270672ad-1c03-4bb5-942e-a56afa3c3cb0	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
ddfbde34-a2bb-4bbb-b571-5790807484f1	11111111-1111-1111-1111-111111111111	5.25.0982	Brilian Firdaus Adi Nugroho	brilianfan24@gmail.com	6281575095952	Operation	\N	Senior Sales Executive	USER	ACTIVE	b2806445-d464-4185-a56f-23a12b964fc5	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
a6450b8a-8c9e-436d-975d-7648b5269b99	11111111-1111-1111-1111-111111111111	5.25.0984	Tiras Alexander Soukotta	tirasalexandersoukotta@gmail.com	6285648454871	Production	\N	Operator Front of Line	USER	ACTIVE	5ee8ef4e-2ef8-4fcd-bf0c-550b7106cee9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
0ec00129-dbd9-42de-b331-814487b03861	11111111-1111-1111-1111-111111111111	5.25.0986	Farhan Rizqi Fauzi	frizqi885@gmail.com	6289651414455	Operation Excellence	\N	Admin Production	USER	ACTIVE	5b61c753-aebb-454f-a785-08f55b07a295	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
90e4cfec-67e2-4c06-838e-7255e1ff4dbf	11111111-1111-1111-1111-111111111111	5.25.0990	Faridah Dewi Khansa	faridahdewikhansa@gmail.com	6288222249963	Sales & Marketing	\N	Admin Sales	USER	ACTIVE	270672ad-1c03-4bb5-942e-a56afa3c3cb0	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
915ecb08-2ccf-4915-a553-d4f76fa98be0	11111111-1111-1111-1111-111111111111	5.25.0992	Eulis Sumartini	eulissumartini1721@gmail.com	6289505955855	Accounting	\N	Accounting Staff	USER	ACTIVE	38f12c37-d6c6-4230-a6f7-f59aae68191c	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
0b316f8f-67c0-4afc-b360-c203a965a2aa	11111111-1111-1111-1111-111111111111	5.25.0993	Ikhsan Romadhon	ikhsanromadhon1211@gmail.com	6282243258905	Finance & Accounting PT MAC	\N	Accounting Staff	USER	ACTIVE	7f329e6c-aa3b-41f3-b2c3-2dbe866f29ea	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
85acf34c-91b4-4766-a0c7-cf770c5a757c	11111111-1111-1111-1111-111111111111	5.25.0995	Riko Nurhidayat	emp-2856@hris.local	6285846834391	Production	\N	Operator Front of Line	USER	ACTIVE	5ee8ef4e-2ef8-4fcd-bf0c-550b7106cee9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
b5882d3e-971a-4eee-bc3c-e4a1e23f0e96	11111111-1111-1111-1111-111111111111	5.25.1000	Anggit Prayoga Surya Fauzi	anggitprayoga175@gmail.com	6285702338704	Production	\N	Operator Assembly	USER	ACTIVE	d2d01bc9-4a33-44fb-8533-3b56fc95b7f6	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
38dc69d3-a154-4c8a-9683-a3f5164c8dab	11111111-1111-1111-1111-111111111111	5.21.0734	Eka Winarsih	ekaewin19@gmail.com	6287760338883	Sales & Program	\N	Sales PS	USER	ACTIVE	aacb6ef5-e519-4c49-9fe3-b8b866d97131	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
d0b4a3e3-6d93-4127-a63f-29d40fb67b87	11111111-1111-1111-1111-111111111111	5.21.0742	Anissa Fauziah	emp-2278@hris.local	6283825319671	Accounting	\N	Accounting Staff	USER	ACTIVE	38f12c37-d6c6-4230-a6f7-f59aae68191c	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
32c54652-3bf1-4213-9af9-383637ea6dce	11111111-1111-1111-1111-111111111111	9.21.1154	Zulfan Effendy Hidayat	emp-2281@hris.local	6283820642410	Operation Excellence	\N	Quality Control Helper	USER	ACTIVE	f5b7d5c9-9db3-4c4f-bb20-ad484609a5fd	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
a4737649-734b-4a54-8646-f7758ca575c8	11111111-1111-1111-1111-111111111111	5.21.0749	Santika Fujianti	fujianti.san92@gmail.com	6283822554314	Finance & Accounting Operation	\N	Head of Finance & Accounting	APPROVER	ACTIVE	519c538e-2e9e-49ee-b430-e2dec58421cb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
fa273fb9-c373-422a-9c9e-2b03d1c5cdb3	11111111-1111-1111-1111-111111111111	5.21.0753	Ghina Fikriani Nisaaurrahman	ghinafikrisdi@gmail.com	6285718876696	Digital Commerce	\N	Digital Asset	USER	ACTIVE	46dd2a86-a213-4e9c-8034-31209008a2e1	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
27a42345-cdb9-48eb-8abc-e4481a705b3c	11111111-1111-1111-1111-111111111111	5.21.0754	Mochamad Zidane	emp-2308@hris.local	6281222188295	Marketing Syaamil Quran	\N	Head of Marketing	APPROVER	ACTIVE	519c538e-2e9e-49ee-b430-e2dec58421cb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
d521c230-18c2-4f2e-9b6e-edbda9ab18ad	11111111-1111-1111-1111-111111111111	5.21.0760	Irsyad Nurdin	irsyadnurdin12@gmail.com	628157093214	Digital Commerce	\N	Senior Technical Developer	APPROVER	ACTIVE	6ff1d069-24e4-4436-894a-7742756d278d	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
d24d317d-6727-4420-98aa-3327c41f20b7	11111111-1111-1111-1111-111111111111	1.22.0243	Titis Sutisna	emp-2376@hris.local	628122011676	ICT	\N	Head Of Information & Communication Technology	APPROVER	ACTIVE	45dc0ad9-3b9a-4f8d-9e1e-cdda1ec4a311	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
4dcddb0b-fbbe-4e05-97c5-43e4a7bc4ceb	11111111-1111-1111-1111-111111111111	5.22.0779	Arif Budiman	barif320@gmail.com	6285759993326	Logistic	\N	Warehouse & Distribution	USER	ACTIVE	f2c9daae-d98a-475b-a556-a0eac9c161b1	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
b39ae069-74af-40c0-9557-3088ec53bee1	11111111-1111-1111-1111-111111111111	9.25.1484	Arif Rifal Ifwandi	fdarat421@gmail.com	62895329951434	Operation Excellence	\N	QC Helper	USER	ACTIVE	804c0243-3100-4f0a-917f-bf117f94828b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
46dd2a86-a213-4e9c-8034-31209008a2e1	11111111-1111-1111-1111-111111111111	5.25.1003	Hayyin Yahya	yahyahayyin@gmail.com	6289678862927	Digital Commerce	\N	Sales & Marketing	APPROVER	ACTIVE	0c25cf87-924d-47da-a1eb-1a5b378d16d3	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
783c9693-5f94-4bee-acc5-e30e1a191dda	11111111-1111-1111-1111-111111111111	5.25.1005	Ari Permadi	aripermadi6940@gmail.com	6282260356465	Production	\N	Operator Assembly	USER	ACTIVE	f7e10acc-2860-46e7-bdcd-23e9688dda9a	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
4ef98842-4f34-4f7c-a694-9cbf2d61aa60	11111111-1111-1111-1111-111111111111	5.25.1006	Arip Ramdhani	raihanramdhana123@gmail.com	6285722549066	Operation Excellence	\N	Operator QC	USER	ACTIVE	804c0243-3100-4f0a-917f-bf117f94828b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
f4e23c45-2800-4453-8cab-aac860d759cb	11111111-1111-1111-1111-111111111111	9.25.1485	Septiyani	sy451185@gmail.com	6285864846104	Digital Marketing & Sales	\N	Live Streamer	USER	ACTIVE	97b3e656-1cd1-4f53-aabd-6fbfb144f56b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
3bc1ffad-ec52-4fb9-a7df-3bba5d97b43b	11111111-1111-1111-1111-111111111111	5.25.1009	Salsa Aulia Azhara	salsaauliaazhara14@gmail.com	6282117834821	Sales & Marketing	\N	Customer Relationship	USER	ACTIVE	b1947ea3-8cc6-42f0-9585-5abef9daa37e	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
473500a7-8c5d-4753-afa2-f43a4c3dca80	11111111-1111-1111-1111-111111111111	9.25.1487	Risqi Maulana Abdul Ra'uf	risqimaulana0214@gmail.com	6289514962655	Production	\N	Maintenance	USER	ACTIVE	bd4a12dc-a3fd-48aa-a4ca-171fc8ecd793	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
d5de455f-5730-42f8-b67a-bf9a4bb6e20a	11111111-1111-1111-1111-111111111111	5.25.1013	Mohamad Rizki Yanuar	rizky.rizkyyanuar@gmail.com	6287880575750	PT VISITAMA SINERGI MEDIA	\N	Direktur PT VMU	APPROVER	ACTIVE	7532f1f8-2f24-4304-95be-ef687666f728	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
ebab316f-a2f2-4672-a39c-c7cfb244f14a	11111111-1111-1111-1111-111111111111	9.26.1489	Selvi Apriliani	aprilianiselvi03@gmail.com	6285798288918	Digital Commerce	\N	CRM & Affiliate Marketing	USER	ACTIVE	0c25cf87-924d-47da-a1eb-1a5b378d16d3	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
49161a1d-99d6-41fd-8ed0-3607150ab902	11111111-1111-1111-1111-111111111111	5.26.1014	Rizal Ali	alirizallesmana@gmail.com	6289601851842	Production	\N	Operator Front of Line (MC. SM-102 4P)	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
aa6867ee-fefc-46a7-986e-6b9003fb64f1	11111111-1111-1111-1111-111111111111	9.26.1492	Putri Lestari	putrilestariiiii80@gmail.com	62881023221304	Production	\N	Assembly Helper	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
31eae33d-bdf0-48c2-9463-b160e437b735	11111111-1111-1111-1111-111111111111	5.26.1015	Salwa Mujahidah	salwamujahidah3@gmail.com	6283122576780	Production	\N	Prepress	USER	ACTIVE	91e45656-2e6f-4bcf-936a-a04881f3b617	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
88320898-b5cc-469f-84f3-9fbd6e92b6ea	11111111-1111-1111-1111-111111111111	5.26.1016	Adolf Almeida Sonda	adolfalmeidas@gmail.com	6281221849096	Manufacturing Operations	\N	Procurement Staff	USER	ACTIVE	270672ad-1c03-4bb5-942e-a56afa3c3cb0	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
5e915f88-2853-435e-a9fc-20e5d18bb63b	11111111-1111-1111-1111-111111111111	5.26.1017	Depi Gunaepi	devanrafandra29@gmail.com	6285722722883	Production	\N	Operator Front of Line (MC. SM-102 4P)	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
8ed084dd-85fe-44ca-822d-2443c768f847	11111111-1111-1111-1111-111111111111	9.26.1497	Anita Tri Wulandari	anitatriwulandari094@gmail.com	6289673293434	Production	\N	QC & Packing	USER	ACTIVE	91e45656-2e6f-4bcf-936a-a04881f3b617	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
869a6eab-0a5b-4d40-b6db-6e98dfbb9b07	11111111-1111-1111-1111-111111111111	9.26.1498	Helisya Kholifatunnisa	emp-2900@hris.local	6283100817341	Production	\N	QC & Packing	USER	ACTIVE	91e45656-2e6f-4bcf-936a-a04881f3b617	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
40552da8-7697-4021-8602-33d956972370	11111111-1111-1111-1111-111111111111	9.26.1501	Muhammad Ryan Firmansyah	emp-2903@hris.local	\N	Production	\N	Front of Line Helper (MC. Flatbed)	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
c72fa767-c54a-4043-9d71-15aedf944521	11111111-1111-1111-1111-111111111111	5.26.1020	Indra Permana Putra	indraperputra10@gmail.com	6282117387273	Logistic	\N	Warehouse & Distribution Staff	USER	ACTIVE	f2c9daae-d98a-475b-a556-a0eac9c161b1	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
ee7b01fb-0f5f-4538-89fb-5b813cb29070	11111111-1111-1111-1111-111111111111	5.23.0842	Muhammad Zubair Abshari	emp-2468@hris.local	6281120077999	KKC	\N	Director of PT KKC	APPROVER	ACTIVE	7532f1f8-2f24-4304-95be-ef687666f728	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
1a1c1147-831c-4eac-81d7-f4018ef0e1c1	11111111-1111-1111-1111-111111111111	9.24.1321	Muhammad Adnan Amin	emp-2597@hris.local	\N	Production	\N	Assembly Helper	USER	ACTIVE	f7e10acc-2860-46e7-bdcd-23e9688dda9a	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:15:54.574333+07
43f87677-a4c7-4c72-87d6-aed390487753	11111111-1111-1111-1111-111111111111	5.23.0844	Nurul Fatonah	emp-2470@hris.local	6285647555612	Production	\N	Operator Assembly	USER	ACTIVE	f7e10acc-2860-46e7-bdcd-23e9688dda9a	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
577ff8f0-fbcd-4f43-9aa0-2c45a036c81b	11111111-1111-1111-1111-111111111111	9.23.1253	Andri Juliana	emp-2486@hris.local	6281573095129	Logistic	\N	Warehouse & Distribution	USER	ACTIVE	f2c9daae-d98a-475b-a556-a0eac9c161b1	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
fa7e3432-a03e-4f4c-a152-2a1d22b0ee4f	11111111-1111-1111-1111-111111111111	5.23.0850	Dedhi Prihantoro	dedhikorbuser@gmail.com	6281340090429	National Sales	\N	Sales Whole Retail (WR)	USER	ACTIVE	e0840164-ec3e-4d20-a7d0-0f3c4839f771	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
cf616b33-84e0-4017-a05d-70812002d1ad	11111111-1111-1111-1111-111111111111	5.23.0851	Alan Nugraha	alannugraha16@gmail.com	6282219551468	Production	\N	Operator Printing	USER	ACTIVE	91e45656-2e6f-4bcf-936a-a04881f3b617	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
dc30a50f-2a45-4ff7-b2eb-d6d0dcb58c44	11111111-1111-1111-1111-111111111111	5.23.0852	Aldi Mohamad Fauzi	emp-2494@hris.local	6289646386046	Production	\N	Operator Printing	USER	ACTIVE	91e45656-2e6f-4bcf-936a-a04881f3b617	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
cc4b9ebe-0165-4a3f-a1b5-8616ac9718de	11111111-1111-1111-1111-111111111111	5.26.1021	Rizma Nopikania	emp-2907@hris.local	6289631170458	PPIC	\N	Admin PPIC Staff	USER	ACTIVE	3e18a66f-1fee-4419-b163-32e7ff8a4c02	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
f090cf13-7323-4ed1-9692-cbed00c87b66	11111111-1111-1111-1111-111111111111	5.26.1022	Ade Hanapi	adehanapi58@gmail.com	6289655051517	Production	\N	Operator Front of Line (MC. Flatbed)	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
aef5e102-2954-4b1f-86d2-ff52ba06b4ea	11111111-1111-1111-1111-111111111111	5.26.1023	Iyan Sopiansyah	iyans4338@gmail.com	6283156667972	Production	\N	Operator Front of Line (MC. SM-102 4P)	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
d0a401c6-2a6c-4254-9d1a-5c482667176e	11111111-1111-1111-1111-111111111111	5.26.1024	Sandi Sopiyan	sandisopian155@gmail.com	6285860617116	Production	\N	Operator Assembly (MC. Foil)	USER	ACTIVE	e429cac4-1369-4324-9bf5-c928914ff923	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
73be08c5-52ef-4eef-81a4-d93746a50edc	11111111-1111-1111-1111-111111111111	5.26.1026	Sisi Nur Rosita Dewi	sisinurrositadewi@gmail.com	6287718237939	Operation Excellence	\N	Admin QC	USER	ACTIVE	f5b7d5c9-9db3-4c4f-bb20-ad484609a5fd	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
b5d9ce27-891e-4ae0-a003-8e118a28a0ec	11111111-1111-1111-1111-111111111111	5.26.1027	Widya Agustina	frasastra24@gmail.com	6283822698268	PPIC	\N	Admin Production	USER	ACTIVE	3e18a66f-1fee-4419-b163-32e7ff8a4c02	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
7a3e8e2f-9866-4b21-8846-25e38102996d	11111111-1111-1111-1111-111111111111	5.26.1028	Iqbal Rizki T	iqbalrizki315@gmail.com	6285722843427	Production	\N	Operator Front of Line (MC. Flatbed)	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
8728503e-fff6-4da4-85e2-4a130d07459a	11111111-1111-1111-1111-111111111111	5.26.1029	Revi Resdian	risdianr613@gmail.com	6285765788797	Manufacturing Operations	\N	Operator Logistic	USER	ACTIVE	270672ad-1c03-4bb5-942e-a56afa3c3cb0	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
a85b2ea8-dc8e-4010-8ec7-3da11efb33a8	11111111-1111-1111-1111-111111111111	5.26.1025	Ropiq Izzulhaq	emp-2915@hris.local	6287827502782	Production	\N	Operator Maintenance	USER	ACTIVE	bc3a7e2e-9c3a-4d7e-a167-a0e3038b0f80	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
c370aedd-fd78-4843-98f8-4c30b9d5c46f	11111111-1111-1111-1111-111111111111	9.26.1503	Ahmad Suryana	emp-2916@hris.local	6283829037140	Production	\N	Front of Line Helper	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
a40a9f09-781b-4170-a65a-7456cd192a21	11111111-1111-1111-1111-111111111111	9.26.1504	Jingga Rusmayadi	emp-2917@hris.local	6282295607676	Production	\N	Front of Line Helper	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
274b39df-7920-4c98-b0f3-6a64e70a3bae	11111111-1111-1111-1111-111111111111	5.26.1031	Singgih Renaldi Nofebrianto	emp-2920@hris.local	\N	Production	\N	Operator Die Cut	USER	ACTIVE	91e45656-2e6f-4bcf-936a-a04881f3b617	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
d129a581-1161-45e9-b8c3-81e4bc28483e	11111111-1111-1111-1111-111111111111	5.26.1032	Muhammad Wahyu Nugraha	emp-2921@hris.local	6285875306139	Production	\N	Operator Die Cut	USER	ACTIVE	91e45656-2e6f-4bcf-936a-a04881f3b617	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
b3143a06-2a6b-4e86-8332-abeca534d121	11111111-1111-1111-1111-111111111111	5.26.1038	Meutia Nada Zahrany	emp-2936@hris.local	6281324508864	Digital Commerce	\N	Training & Development Staff	USER	ACTIVE	5b8ba107-261c-46c3-a780-5eb514d85a5f	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
c0346eb6-7997-4e5f-9581-7d5fbe7532e6	11111111-1111-1111-1111-111111111111	5.26.1039	Muhammad Rifki Pratama	praatmmrifki@gmail.com	6281345941437	Operation Excellence	\N	Human Capital	USER	ACTIVE	3f62303a-9f6d-443d-a448-3ce6232a2c7b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
a3bf0df7-70f0-4d52-a93f-9ea28229f0dd	11111111-1111-1111-1111-111111111111	5.26.1040	Arya Erlangga	aryaerlanggask8@gmail.com	6285603597668	Digital Commerce	\N	Conten Production	USER	ACTIVE	46dd2a86-a213-4e9c-8034-31209008a2e1	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
1ade0bb8-fc4e-474a-b5a9-44c490d704df	11111111-1111-1111-1111-111111111111	5.26.0245	Hadi Suprapto	emp-2942@hris.local	6287835510077	Operation Excellence	\N	General Affair	USER	ACTIVE	3f62303a-9f6d-443d-a448-3ce6232a2c7b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
c264e6aa-44cd-43b0-9ce5-51511edcbea3	11111111-1111-1111-1111-111111111111	5.26.1041	Mohammad Reza Fahlevi	mohammadrezafahlevi00@gmail.com	6289646905716	Human Capital	\N	Learning & Development	USER	ACTIVE	587ac7cf-272e-4a33-b7e2-2297c0e27f9a	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
859ffe46-828e-4493-a3a3-82f361ecbefd	11111111-1111-1111-1111-111111111111	5.26.1042	Muhammad Razzaaq Rivanni	muhammad.razzaaq.004@gmail.com	6287838063533	Operation Excellence	\N	R&D Staff	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
aafe85fd-57cb-4a11-890d-83a5ab468458	11111111-1111-1111-1111-111111111111	9.26.1525	Nana Turiyanti	emp-2954@hris.local	\N	Production	\N	Operator Assembly (MC. Crafting)	USER	ACTIVE	f7e10acc-2860-46e7-bdcd-23e9688dda9a	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
f01b50e5-c621-411d-9e6e-9555599efa12	11111111-1111-1111-1111-111111111111	5.26.1046	Totok Hananto	emp-2960@hris.local	6283145214098	Production	\N	Operator Assembly (MC.Spot UV)	USER	ACTIVE	f7e10acc-2860-46e7-bdcd-23e9688dda9a	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
305da249-416c-43dd-8757-eb10e4a24528	11111111-1111-1111-1111-111111111111	5.26.1047	Muhammad Robby Hidayat	robbyhidayatm@gmail.com	6282266332140	Operation Excellence	\N	General Affair	USER	ACTIVE	3f62303a-9f6d-443d-a448-3ce6232a2c7b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
6d9a3df6-0970-4dfe-a130-fa5a544398b4	11111111-1111-1111-1111-111111111111	5.26.1048	Lia Nurhakiki	lianurhakiki@gmail.com	6285793664798	Strategic Management	\N	QA & SOP SPECIALIST	USER	ACTIVE	d5de455f-5730-42f8-b67a-bf9a4bb6e20a	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
fea823a8-0609-4e80-b7f7-5dabc61c8025	11111111-1111-1111-1111-111111111111	9.26.1531	Risna Suci Fitriyani	emp-2964@hris.local	6288200318209	Production	\N	Operator Assembly (MC. Crafting)	USER	ACTIVE	d2d01bc9-4a33-44fb-8533-3b56fc95b7f6	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
0b9e5f09-e7f4-41c8-b767-a60ed3c94235	11111111-1111-1111-1111-111111111111	9.24.1341	Diah Sulistiawati	emp-2629@hris.local	6282130123592	Production	\N	Assembly Helper	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
7d740cc5-8868-4c77-bf29-4c0cc8436206	11111111-1111-1111-1111-111111111111	9.24.1343	Heru Setiawan Pradana	emp-2632@hris.local	6288239293732	Production	\N	Assembly Helper	USER	ACTIVE	d2d01bc9-4a33-44fb-8533-3b56fc95b7f6	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
737ec3a8-4fd2-4e9d-96e3-9f2637ab415b	11111111-1111-1111-1111-111111111111	5.26.1050	Aryo Budi Hutomo	aryohutomo24@gmail.com	6283866028284	National Sales	\N	Digital Sales Specialist	USER	ACTIVE	41c11613-fca2-485a-b707-f48c480a7277	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
6189d7d5-273d-462f-8e2c-87f7fdff7983	11111111-1111-1111-1111-111111111111	5.26.1049	Abri Rahim	emp-2967@hris.local	628127893475	National Sales	\N	Sales Whole Retail (WR)	USER	ACTIVE	55ebf29f-b1df-4aef-a1c6-ff1cdfaec9b9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
8006a721-9024-41fd-b6de-4f9b96ccff95	11111111-1111-1111-1111-111111111111	9.26.1534	Titan Muhammad Zaky	titanmuhammad147@gmail.com	6283114830206	Production	\N	Assembly Helper	USER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
a16fd099-c230-4de5-8214-d8092d687707	11111111-1111-1111-1111-111111111111	5.26.1535	Firman Andiansyah	firmanandiansyah666@gmail.com	6289678549152	Production	\N	Operator Assembly (MC. Spot UV)	USER	ACTIVE	d2d01bc9-4a33-44fb-8533-3b56fc95b7f6	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
d31e1526-5825-4f0c-b3ee-de1e52ea206e	11111111-1111-1111-1111-111111111111	5.26.1536	Angga Permana	permanaangga33323@gmail.com	6283823147116	Production	\N	Front of Line Helper (MC. Komori)	USER	ACTIVE	5ee8ef4e-2ef8-4fcd-bf0c-550b7106cee9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
5eeecdc8-1906-405f-8a04-07ce092fc274	11111111-1111-1111-1111-111111111111	5.26.1537	Azzri Pahrudilla	azzripahrudilla@gmail.com	6283867965018	Production	\N	Operator Front of Line (MC. Lipat)	USER	ACTIVE	5ee8ef4e-2ef8-4fcd-bf0c-550b7106cee9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
d266d523-1a7b-4092-b66a-6d72d26ff9eb	11111111-1111-1111-1111-111111111111	5.26.1051	Teguh Resdianto Firdaus	emp-2974@hris.local	6285117118581	Marketing & Sales	\N	Production Staff	USER	ACTIVE	8d8ffca0-cd92-43e5-ae5c-076a78d49882	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
9b24dbdf-21e1-4145-a4cf-b85bc9631fee	11111111-1111-1111-1111-111111111111	5.26.1540	Reno Marnodin	sulereno@gmail.com	6282118507002	Production	\N	Operator Assembly (MC. Punch)	USER	ACTIVE	d2d01bc9-4a33-44fb-8533-3b56fc95b7f6	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
2102a2d6-7b99-4c0d-a576-a00647f2d7ce	11111111-1111-1111-1111-111111111111	9.26.1543	Hana Lestari	hanalestari2810@gmail.com	6289630200139	Corporate Communication	\N	FO & Admin	USER	ACTIVE	42a3de98-110d-4c8b-926a-77ea3918b935	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
c3879e22-e155-408c-9eb1-dcfa4e036dc4	11111111-1111-1111-1111-111111111111	9.26.1544	Dariyanto	dariyantoriyanto1928@gmail.com	6285642491983	Production	\N	Operator Front of Line (MC. Gathering/Pilung Cover)	USER	ACTIVE	5ee8ef4e-2ef8-4fcd-bf0c-550b7106cee9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
5acbc498-3353-4a4c-b55e-e42e929dd01a	11111111-1111-1111-1111-111111111111	9.26.1547	Nazha Hilyatu Hayati	nazhahilyatu@gmail.com	6289629944067	Human Capital	\N	Personnel & Talent Aquisition	USER	ACTIVE	587ac7cf-272e-4a33-b7e2-2297c0e27f9a	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
786b0c0d-5dc6-46cf-89ef-1112cd5b48f1	11111111-1111-1111-1111-111111111111	5.26.1541	Yudha Reza Prabangkara	emp-2984@hris.local	6285851524149	Production	\N	Operator Front of Line (MC. SM-102 4P/Printing)	USER	ACTIVE	5ee8ef4e-2ef8-4fcd-bf0c-550b7106cee9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
6a8ce33d-c7f1-41e5-9856-2adf599e4a9d	11111111-1111-1111-1111-111111111111	5.26.1542	Qory Angghita Dwi Agusti	emp-2988@hris.local	\N	Marketing Syaamil Quran	\N	Content Creator	USER	ACTIVE	27a42345-cdb9-48eb-8abc-e4481a705b3c	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
03e3aef7-37a9-4a09-bbf2-a7431e21d7cd	11111111-1111-1111-1111-111111111111	5.26.1543	Miftah Fauzi Ramadhani	fauzimiftah@gmail.com	6289657767491	Production	\N	Operator Assembly (MC. Aster/Jahit)	USER	ACTIVE	f7e10acc-2860-46e7-bdcd-23e9688dda9a	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
b07d3d14-fa74-4d58-9032-c9289c342898	11111111-1111-1111-1111-111111111111	9.26.1557	Sartono	sartonosartono063@gmail.com	6289698769000	Operation Excellence	\N	QC Incoming	USER	ACTIVE	804c0243-3100-4f0a-917f-bf117f94828b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
11670522-cd9b-4f27-a69e-d02d57c2d194	11111111-1111-1111-1111-111111111111	5.26.1544	Manggar Sabilia Balqis	emp-3001@hris.local	6289684464630	Sales & Marketing	\N	Content Creator	USER	ACTIVE	b1947ea3-8cc6-42f0-9585-5abef9daa37e	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
6ff1d069-24e4-4436-894a-7742756d278d	11111111-1111-1111-1111-111111111111	5.26.1545	Muhammad Abi Rafdhy Wiratomo	abiaf4496@gmail.com	6281223125612	Digital Commerce	\N	Digital Product	APPROVER	ACTIVE	0c25cf87-924d-47da-a1eb-1a5b378d16d3	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
dd0c9939-0ec9-4d2e-b1b5-de081a3b35c6	11111111-1111-1111-1111-111111111111	9.26.1562	Prayogo	saifullahala212prayogo@gmail.com	6285700578972	Operation Excellence	\N	Helper Warehouse	USER	ACTIVE	b6f03026-dfe5-4b80-87b4-31c1d1790009	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
91e45656-2e6f-4bcf-936a-a04881f3b617	11111111-1111-1111-1111-111111111111	5.26.1547	Dewi Sumarni	emp-3005@hris.local	6281934149656	Production	\N	Head of Production	APPROVER	ACTIVE	ee7b01fb-0f5f-4538-89fb-5b813cb29070	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
73338f66-cf44-4fee-ae8f-f1e595618d60	11111111-1111-1111-1111-111111111111	9.26.1565	Muhammad Nur Solikhin	nursolikhinn@gmail.com	6288221398047	Operation Excellence	\N	QC Cover Casemaker	USER	ACTIVE	804c0243-3100-4f0a-917f-bf117f94828b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
ba8a5f8c-f03c-4cec-8f96-7091f91ae9ad	11111111-1111-1111-1111-111111111111	9.26.1571	Diaz Raditya Erlangga	emp-3014@hris.local	\N	Production	\N	Operator Mesin Punch	USER	ACTIVE	91e45656-2e6f-4bcf-936a-a04881f3b617	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
f2dc8488-a797-48b4-89ab-e9aebe2700d7	11111111-1111-1111-1111-111111111111	9.26.1573	Rizki Dwi Pangestu	emp-3016@hris.local	\N	Production	\N	Operator Mesin Punch	USER	ACTIVE	91e45656-2e6f-4bcf-936a-a04881f3b617	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
3ec483e4-a7a6-435c-8331-061a8813a64f	11111111-1111-1111-1111-111111111111	9.26.1576	Ivan Wahyu Saputro	dziedzou@gmail.com	6281329628719	Operation Excellence	\N	QC Inline 1/2 Jadi	USER	ACTIVE	804c0243-3100-4f0a-917f-bf117f94828b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
0b0ed66b-7c12-4d02-b9ab-fdb3600950d5	11111111-1111-1111-1111-111111111111	9.26.1577	Wawan Kurniyanto	alganisolo@gmail.com	6285801257590	Operation Excellence	\N	QC Outgoing	USER	ACTIVE	804c0243-3100-4f0a-917f-bf117f94828b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
a2a23a32-2571-4a59-86fb-4ace916c4d60	11111111-1111-1111-1111-111111111111	9.26.1578	Hendri Susanto	hendri03susanto@gmail..com	6285740998550	Operation Excellence	\N	QC Inline 1/2 Jadi	USER	ACTIVE	804c0243-3100-4f0a-917f-bf117f94828b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
789b2a69-ab96-4ae2-9a35-2c1922c67277	11111111-1111-1111-1111-111111111111	5.26.1552	Agi Fatwa Rahman Hakim	emp-3024@hris.local	6283186577439	PT VISITAMA SYGMA SOLUSI	\N	Tax Staff	USER	ACTIVE	11fe3d57-e25c-4e83-81e2-a016d80daade	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
746a80c7-9d39-4208-8a89-ca8bb842c904	11111111-1111-1111-1111-111111111111	5.26.1553	Ismail Galang Anggoro	emp-3025@hris.local	6285728384262	Production	\N	Operator Assembly (MC. Jahit)	USER	ACTIVE	d2d01bc9-4a33-44fb-8533-3b56fc95b7f6	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
d08a5456-4b14-4759-a245-5d8a7e27a9ce	11111111-1111-1111-1111-111111111111	9.26.1585	Salma Husniya Aiman	sam.husniya@gmail.com	6281224370894	MADINA	\N	Sales Support & Analyst	USER	ACTIVE	b1947ea3-8cc6-42f0-9585-5abef9daa37e	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
7e4a3b04-c2d6-4cf3-a349-a52672824672	11111111-1111-1111-1111-111111111111	5.26.1561	Dian Pramudya Asmara	dhianpra8@gmail.com	6289649445257	PT MediaQu Adikarya Creativa	\N	Admin Produksi	USER	ACTIVE	5b61c753-aebb-454f-a785-08f55b07a295	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
9ed67db8-efe9-4ff0-a68d-9fb5a93fd344	11111111-1111-1111-1111-111111111111	9.26.1590	Daniel Eko Saputro	masdaniell65@gmail.com	628812768992	PT MediaQu Adikarya Creativa	\N	Persiapan	USER	ACTIVE	d2d01bc9-4a33-44fb-8533-3b56fc95b7f6	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
9b8461f4-0d39-40f4-9ffc-520e64f4e2c2	11111111-1111-1111-1111-111111111111	5.26.1562	Rohmat Tri Prasetyo	rohmattrip@gmail.com	6285540462051	MAC	\N	Operator Front of Line (Cutting)	USER	ACTIVE	5ee8ef4e-2ef8-4fcd-bf0c-550b7106cee9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
8709884f-c4e1-44bd-8e8d-2b0454d83dd2	11111111-1111-1111-1111-111111111111	5.26.1564	Darmawan	darmawan.wae29@gmail.com	6288221008694	MAC	\N	Operator Front of Line (Mesin Lipat)	USER	ACTIVE	5ee8ef4e-2ef8-4fcd-bf0c-550b7106cee9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
49cad967-0d9a-401a-adad-5e25d13b15d2	11111111-1111-1111-1111-111111111111	9.24.1415	Nurjihan Fadhilah Rachmatani	emp-2742@hris.local	\N	Digital Marketing & Sales	\N	Affiliate Specialist	USER	ACTIVE	97b3e656-1cd1-4f53-aabd-6fbfb144f56b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
411e7aca-bb9b-4811-8180-0aa669627432	11111111-1111-1111-1111-111111111111	9.26.1594	Bryan Ardy Setyawan	bardys90@gmail.com	628566311990	PT MediaQu Adikarya Creativa	\N	Assembly (Op Mesin Jahit)	USER	ACTIVE	d2d01bc9-4a33-44fb-8533-3b56fc95b7f6	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
8b48d31a-7713-4b43-be1e-b425d10d058d	11111111-1111-1111-1111-111111111111	9.26.1595	Luthfi Iswanudin Fauzi	emp-3046@hris.local	\N	PT VISITAMA MEDIAQU ULTIMA	\N	Security	USER	ACTIVE	c55216b5-245c-4e59-b21d-6d7dc5f63a69	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
c04e8271-8bb7-4111-b999-415861555923	11111111-1111-1111-1111-111111111111	9.26.1596	Nanang Wahyu	emp-3047@hris.local	\N	PT VISITAMA MEDIAQU ULTIMA	\N	Security	USER	ACTIVE	c55216b5-245c-4e59-b21d-6d7dc5f63a69	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
c7b06146-36e3-4046-8650-035819b8ea1c	11111111-1111-1111-1111-111111111111	9.26.1597	Yundi Dwi Pusfita	emp-3048@hris.local	\N	PT VISITAMA MEDIAQU ULTIMA	\N	Security	USER	ACTIVE	c55216b5-245c-4e59-b21d-6d7dc5f63a69	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
5fbf1ec7-8d27-4d35-9284-ea4e7c07ac2a	11111111-1111-1111-1111-111111111111	9.26.1598	Tatang Luki Nurhakim	emp-3049@hris.local	\N	PT VISITAMA MEDIAQU ULTIMA	\N	Security	USER	ACTIVE	c55216b5-245c-4e59-b21d-6d7dc5f63a69	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
972f687b-44eb-4712-84f8-f6c04ce52c69	11111111-1111-1111-1111-111111111111	9.26.1599	Yuda Prasetyo	emp-3050@hris.local	\N	PT VISITAMA MEDIAQU ULTIMA	\N	Security	USER	ACTIVE	c55216b5-245c-4e59-b21d-6d7dc5f63a69	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
44f6c47c-b8e8-460e-8814-c55e55995232	11111111-1111-1111-1111-111111111111	5.26.1568	Andhika Rachman Gumelar	andhika.rachman@gmail.com	6285716074331	Production	\N	Operator Printing	USER	ACTIVE	91e45656-2e6f-4bcf-936a-a04881f3b617	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
a87c32fb-a9d8-4dad-af96-8caa42964e3f	11111111-1111-1111-1111-111111111111	5.26.1569	Audy Bio Firdaus	emp-3057@hris.local	6285222392659	Manufacturing Operations	\N	Admin Logistik	USER	ACTIVE	270672ad-1c03-4bb5-942e-a56afa3c3cb0	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
e5a5dc3e-cf2c-46a2-85b3-8ec44e250cc7	11111111-1111-1111-1111-111111111111	5.26.1570	Yusrina Nur Salma	yusrinanursalma@gmail.com	6288229267435	Syaamil Kids	\N	Ilustrator	USER	ACTIVE	a9fc3fc8-bb76-4e29-b2f8-c5b4102f34cc	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
5ee8ef4e-2ef8-4fcd-bf0c-550b7106cee9	11111111-1111-1111-1111-111111111111	5.26.1571	Era Okta Winanda	eraoktawinanda18@gmail.com	6289648835336	PT MediaQu Adikarya Creativa	\N	Leader Front Of Line	APPROVER	ACTIVE	b2806445-d464-4185-a56f-23a12b964fc5	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
24f77494-743e-45bb-b44a-825c9b87f14e	11111111-1111-1111-1111-111111111111	5.26.1572	Sintia Nurlaelasari	emp-3062@hris.local	\N	Finance & Accounting	\N	Cost Estimator	USER	ACTIVE	7f329e6c-aa3b-41f3-b2c3-2dbe866f29ea	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
57792c28-2206-4401-b538-7257734db4cb	11111111-1111-1111-1111-111111111111	5.26.1573	Muhammad Fitra Hidayat	fitrahidayat911@gmail.com	6281360176218	New Sygma Innovation	\N	Operator Logistic	USER	ACTIVE	f2c9daae-d98a-475b-a556-a0eac9c161b1	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
f9ea454b-dd3e-4e46-bf22-167fc8ac6a3a	11111111-1111-1111-1111-111111111111	5.26.1574	Warsito	warsitosygma@gmail.com	6285833260556	MAC	\N	Staf Warehouse	USER	ACTIVE	b6f03026-dfe5-4b80-87b4-31c1d1790009	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
df54b0b2-9618-43f8-a1c5-66c2d1ef8f42	11111111-1111-1111-1111-111111111111	5.26.1575	Wisnu Wardana	www.dimas2saputra24@gmail.com	6288293599033	MAC	\N	Op Front Of Line (Cutting)	USER	ACTIVE	5ee8ef4e-2ef8-4fcd-bf0c-550b7106cee9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
7b9e2ede-bcd7-4958-8955-2cb9b8de3fc3	11111111-1111-1111-1111-111111111111	5.26.1576	Herlan Ahmad Sulaeman Nuridwan	emp-3067@hris.local	628121463388	New Sygma Innovation	\N	Syaamil Quran Project Leader	APPROVER	ACTIVE	49653259-0354-4ad9-98ef-b6a8e3fcd209	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
f25d444f-7995-439f-8319-06d8300d8d5f	11111111-1111-1111-1111-111111111111	9.26.1606	Muhammad Faishal Zahran	muhammadfaishalzahran@gmail.com	6282113845028	Production	\N	Helper Packing	USER	ACTIVE	91e45656-2e6f-4bcf-936a-a04881f3b617	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
97d80545-ba66-4143-8f8a-2a250fa8519f	11111111-1111-1111-1111-111111111111	5.26.1577	Angga Dimas Pershada	emp-3070@hris.local	\N	SYGMA MEDIA INNOVATION	\N	Risk and Legal Staff	USER	ACTIVE	\N	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
ee1ea9dd-4f4a-40bf-b42f-7359aa73e873	11111111-1111-1111-1111-111111111111	5.26.1578	Nur Syamsiah	emp-3071@hris.local	6289626589863	Production	\N	Admin Produksi	USER	ACTIVE	91e45656-2e6f-4bcf-936a-a04881f3b617	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
270672ad-1c03-4bb5-942e-a56afa3c3cb0	11111111-1111-1111-1111-111111111111	5.26.1579	Ria Sintya	ria.sintyaa@gmail.com	6281120088999	KKC	\N	Executive Secretary	APPROVER	ACTIVE	ee7b01fb-0f5f-4538-89fb-5b813cb29070	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
d4741598-ba25-439b-935d-3e4fa3e46559	11111111-1111-1111-1111-111111111111	9.26.1610	Aris	ajjharis37@gmail.com	6282119084934	MADINA	\N	Office Boy	USER	ACTIVE	8d8ffca0-cd92-43e5-ae5c-076a78d49882	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
dec7856d-4d9a-4138-b8a0-421c19f346da	11111111-1111-1111-1111-111111111111	9.26.1611	Khalil Gibran	emp-3080@hris.local	6285794147436	General Affairs	\N	Office Boy	USER	ACTIVE	4cacbea4-4631-4e17-b545-5cc0f765f010	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
db69c4dc-feb5-4454-98f8-5f827e3fefac	11111111-1111-1111-1111-111111111111	5.26.1583	Abi Suganda	sugandabie@gmail.com	628972831060	MAC	\N	Operator Front of Line (Lipat)	USER	ACTIVE	5ee8ef4e-2ef8-4fcd-bf0c-550b7106cee9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
3bcdbe16-d9b8-4845-92f1-a8b3ce23e7e6	11111111-1111-1111-1111-111111111111	9.26.1613	Haniefah Karomatullah	haniefah.k@gmail.com	6289669359169	PT. SYGMA EXAMEDIA ARKANLEEMA (HOLDING)	\N	Finance and Accounting	USER	ACTIVE	45dc0ad9-3b9a-4f8d-9e1e-cdda1ec4a311	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
65b973a4-e182-4dc3-b963-2ac55d8b2d74	11111111-1111-1111-1111-111111111111	5.26.1584	Luqyana Diandri Agung	emp-3084@hris.local	628568469729	Digital Commerce	\N	IMERS & CRM	USER	ACTIVE	46dd2a86-a213-4e9c-8034-31209008a2e1	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
5b61c753-aebb-454f-a785-08f55b07a295	11111111-1111-1111-1111-111111111111	5.26.1585	Nur Azizah	azizaalnuri90@gmail.com	6281217815567	Operation Excellence	\N	Supervisor PPIC	APPROVER	ACTIVE	b2806445-d464-4185-a56f-23a12b964fc5	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
546a4f92-9783-443d-8c14-6cc4efeb5d8d	11111111-1111-1111-1111-111111111111	9.26.1614	Fitriyani Dewi	emp-3086@hris.local	6283821056840	Digital Marketing & Sales	\N	Live Streamer	USER	ACTIVE	97b3e656-1cd1-4f53-aabd-6fbfb144f56b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
68285ee4-ebd2-4726-9151-071a522382ed	11111111-1111-1111-1111-111111111111	9.26.1615	Moch Habbi Ismail	emp-3087@hris.local	6282126274864	Digital Marketing & Sales	\N	Live Streamer	USER	ACTIVE	97b3e656-1cd1-4f53-aabd-6fbfb144f56b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
c6e90bcb-a1fd-48ed-bdd4-d48defef6022	11111111-1111-1111-1111-111111111111	9.26.1616	Syakila Zakiyatunnisa	emp-3088@hris.local	6282260077307	Digital Marketing & Sales	\N	Live Streamer	USER	ACTIVE	97b3e656-1cd1-4f53-aabd-6fbfb144f56b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
86f3686e-7760-4dd5-9530-6af0fdb0d356	11111111-1111-1111-1111-111111111111	9.26.1617	M Rahul	mmuhammadrahul04@gmail.com	6281319469648	Digital Marketing & Sales	\N	Live Streamer	USER	ACTIVE	97b3e656-1cd1-4f53-aabd-6fbfb144f56b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
b8a70504-a5ec-47ea-948b-ea3cfdb08bb3	11111111-1111-1111-1111-111111111111	5.26.1586	Abdul Halim	dhellchaozz96@gmail.com	6287794518427	Production	\N	Operator Mesin Folder Gluer (4 & 6 Corner)	USER	ACTIVE	91e45656-2e6f-4bcf-936a-a04881f3b617	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
40dfbd52-8fbb-4792-bc82-5ef1a778540b	11111111-1111-1111-1111-111111111111	5.26.1587	Muhlisin	muklis.niagaswadaya22@gmail.com	628979560466	Sales & Program	\N	Sales PS	USER	ACTIVE	aacb6ef5-e519-4c49-9fe3-b8b866d97131	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
940c58fe-1358-4122-9628-83e3888aaad8	11111111-1111-1111-1111-111111111111	9.26.1618	Acep Suryana	emp-3092@hris.local	6282262353015	Production	\N	Operator Quality Control	USER	ACTIVE	f5b7d5c9-9db3-4c4f-bb20-ad484609a5fd	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
e53b4cb8-bda6-4047-a8f5-9895af57893c	11111111-1111-1111-1111-111111111111	5.26.1588	Muhammad Rafi Alfarezi	emp-3093@hris.local	\N	New Sygma Innovation	\N	Head of Business Development	APPROVER	ACTIVE	cbf47966-8673-4052-b99a-fbf00859da71	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
3b3e798d-e834-4773-9675-513897d44a95	11111111-1111-1111-1111-111111111111	9.26.1620	Tania Pebrianti	febbtania@gmail.com	6289531036288	Marketing Syaamil Quran	\N	Admin Social Media	USER	ACTIVE	8dfcb271-d729-4a1d-b3bb-6515d601e2cb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
4b0f59bb-617c-40fa-8b3c-41b5a1499ff9	11111111-1111-1111-1111-111111111111	9.26.1621	Muhammad Ilham Faizal Muttaqin	emp-3096@hris.local	6282117069328	Production	\N	Lepas Punch	USER	ACTIVE	91e45656-2e6f-4bcf-936a-a04881f3b617	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
b2c724e4-0b66-421c-b8d5-b9ed6ea52f4e	11111111-1111-1111-1111-111111111111	9.25.1478	Lina Oktafia Nur Hanifah	linaoktavianurhanifah@gmail.com	6285858352021	Production	\N	Assembly Helper	USER	ACTIVE	d2d01bc9-4a33-44fb-8533-3b56fc95b7f6	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
71ee0b6d-1a6c-495a-bbc5-1abc858da390	11111111-1111-1111-1111-111111111111	5.25.0999	Tri Haryanto	treeharyanto065@gmail.com	6285727002934	Production	\N	Operator Front of Line	USER	ACTIVE	5ee8ef4e-2ef8-4fcd-bf0c-550b7106cee9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
54390502-3006-4199-b98b-60fe9962d017	11111111-1111-1111-1111-111111111111	9.26.1622	Tegar Wahyudin	emp-3097@hris.local	6285876276552	Production	\N	Lepas Punch	USER	ACTIVE	91e45656-2e6f-4bcf-936a-a04881f3b617	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
ac1a331a-ad56-456e-97b2-df0032c7a702	11111111-1111-1111-1111-111111111111	5.26.1589	Mohamad Saeful Ulum	blink.abimigu60@gmail.com	62895415935010	Production	\N	Operator Front of Line (Printing)	USER	ACTIVE	5ee8ef4e-2ef8-4fcd-bf0c-550b7106cee9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
4b273664-3dba-4d89-81a7-26044c0c1443	11111111-1111-1111-1111-111111111111	5.26.1591	Fadhila Salma Azzahra	fadhilasalma84@gmail.com	6287781826390	Marketing	\N	Live Streamer Specialist	USER	ACTIVE	b1947ea3-8cc6-42f0-9585-5abef9daa37e	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
6f96dd0e-3785-4713-af8b-3ba9d073e495	11111111-1111-1111-1111-111111111111	5.26.1590	Wima Maliki	emp-3100@hris.local	6281313114949	Business Commercial	\N	Strategic Account Officer	USER	ACTIVE	573409de-d56a-4858-989d-81a09591fce9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
131339b4-1af0-4393-9cc9-a946f1271a81	11111111-1111-1111-1111-111111111111	5.26.1592	Diny Selly	emp-3101@hris.local	\N	Manufacturing Operations	\N	Procurement Staff	USER	ACTIVE	270672ad-1c03-4bb5-942e-a56afa3c3cb0	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
9e0d0c6c-a4ae-40e0-a025-42d3b340dbb2	11111111-1111-1111-1111-111111111111	5.26.1593	Syahrul Nur Shidiqin	emp-3102@hris.local	6281572524559	Production	\N	Operator Printing	USER	ACTIVE	\N	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
d7cc8229-fbeb-4b32-9c0b-eb3ff18b2633	11111111-1111-1111-1111-111111111111	9.26.1623	Dimas Bagus Prasetyo	dimasbgspr@gmail.com	6289667822870	SYGMA EXA GRAFIKA	\N	Operator Logistik	USER	ACTIVE	\N	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
7d649b8b-1bd8-4232-8737-4e1f2af22afd	11111111-1111-1111-1111-111111111111	9.26.1624	Lastri Manurung	lastribintimuslim@gmail.com	6283198126367	SDQ	\N	Admin Keuangan (AR) Cabang - SDQ	USER	ACTIVE	\N	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
08369453-2c30-4aeb-a8cf-e85fa64082bf	11111111-1111-1111-1111-111111111111	9.26.1625	Farli Ramadani	emp-3105@hris.local	628815235057	SYGMA EXA GRAFIKA	\N	Office Boy	USER	ACTIVE	\N	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
767d66ec-f6c1-491f-b391-8bc5fb0047c2	11111111-1111-1111-1111-111111111111	1.08.0079	R Firman Ramdhani	rfirmanr@yahoo.com	6281931310504	ICT	\N	Infrastructur Specialist Supervisor	APPROVER	ACTIVE	5babb254-5f42-4fc0-9d52-92801c9c6f0d	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
5babb254-5f42-4fc0-9d52-92801c9c6f0d	11111111-1111-1111-1111-111111111111	1.00.0006	Rana Nugraha	rana.nugraha@gmail.com	628562081615	Application Development	\N	Head Of Application Development	APPROVER	ACTIVE	d5de455f-5730-42f8-b67a-bf9a4bb6e20a	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
e5fb2ec0-bf8f-46e6-a031-688b11f11d39	11111111-1111-1111-1111-111111111111	1.06.0046	Yendi Irwansyah	yendiirwansyah@gmail.com	6285659036633	PT. SYGMA EXAMEDIA ARKANLEEMA (HOLDING)	\N	CEO Assistant/Secretary Syaamil Group	APPROVER	ACTIVE	7532f1f8-2f24-4304-95be-ef687666f728	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
d7b5a0cf-a94c-48f9-8da4-4a2c0ef31b8e	11111111-1111-1111-1111-111111111111	1.08.0019	Amung Gunadi	emp-75@hris.local	6289654622982	Production	\N	Operator Assembly (MC. Aster - 1)	USER	ACTIVE	19440add-21b8-4833-a15b-3a9011fc165c	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
4bfcb841-d37b-434c-b6e1-5b44810a774b	11111111-1111-1111-1111-111111111111	1.05.0001	Asep Cucu	asep.batman123@gmail.com	6285295080078	Production	\N	Operator Assembly (MC. Casemaker Semi Otomatis)	USER	ACTIVE	e429cac4-1369-4324-9bf5-c928914ff923	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
3160733e-7c91-4c9e-92d9-c08f414306f6	11111111-1111-1111-1111-111111111111	5.26.1034	Siti Nurhaeni	emp-2923@hris.local	\N	Finance & Accounting	\N	Finance & Accounting	USER	ACTIVE	7f329e6c-aa3b-41f3-b2c3-2dbe866f29ea	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
28a0967e-0473-4fea-94ef-6cabf2320953	11111111-1111-1111-1111-111111111111	5.26.1035	Fariq Muhajir Wiyandi	fariqmuhajir@gmail.com	6281299669219	Corporate Communication	\N	Public Relation	USER	ACTIVE	42a3de98-110d-4c8b-926a-77ea3918b935	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
780fb75c-a0f2-4349-a34a-61eabf86a794	11111111-1111-1111-1111-111111111111	9.26.1506	Firdaus Arigi	f_arigi@yahoo.co.id	62895611989834	Operation Excellence	\N	Operator QC Inline	USER	ACTIVE	804c0243-3100-4f0a-917f-bf117f94828b	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
42ad42a0-726d-4e2d-be08-c0bf8b4b006d	11111111-1111-1111-1111-111111111111	9.26.1510	Yuyun Yuhanah	emp-2931@hris.local	62881022790525	Production	\N	Operator Pounch	USER	ACTIVE	91e45656-2e6f-4bcf-936a-a04881f3b617	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
8d2153ae-6027-4c21-9bdd-cf3b37a464a7	11111111-1111-1111-1111-111111111111	5.26.1538	Mukhlis Maulana Hikmatul Ulum	mukhlismaulana205@gmail.com	6285294285332	Production	\N	Operator Assembly (MC. Aster/Jahit)	USER	ACTIVE	f7e10acc-2860-46e7-bdcd-23e9688dda9a	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
ad646955-03bb-44ca-85b2-b7d4ab8d71a7	11111111-1111-1111-1111-111111111111	5.26.1566	Megy Muhamad Sunaryo	emp-3052@hris.local	6289653481764	MAC	\N	Op Front Of Line (Cutting)	USER	ACTIVE	5ee8ef4e-2ef8-4fcd-bf0c-550b7106cee9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
d26e3b93-35ae-46f4-8db5-227fe10b5f6d	11111111-1111-1111-1111-111111111111	5.26.1567	Ariel Arya Nugraha	emp-3053@hris.local	\N	PT MediaQu Adikarya Creativa	\N	Operator Assembly (Casemaker)	USER	ACTIVE	d2d01bc9-4a33-44fb-8533-3b56fc95b7f6	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
46709502-ddc0-45b7-b10a-16be7c841eee	11111111-1111-1111-1111-111111111111	9.26.1600	Arindhini Amalia	arindhini07@gmail.com	6281541087512	National Sales	\N	Admin Sales	USER	ACTIVE	41c11613-fca2-485a-b707-f48c480a7277	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
12ba8c0b-49af-4843-aa07-5aacfed1d3de	11111111-1111-1111-1111-111111111111	9.26.1601	Ridwan Maulana Sidik	emp-3055@hris.local	\N	PT VISITAMA MEDIAQU ULTIMA	\N	Security	USER	ACTIVE	c55216b5-245c-4e59-b21d-6d7dc5f63a69	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
3d071ed8-283c-4ab6-bb7d-4f4a18f00f79	11111111-1111-1111-1111-111111111111	9.26.1602	Arin Santyka	emp-3059@hris.local	6281218132677	New Sygma Innovation	\N	Admin Sales	USER	ACTIVE	573409de-d56a-4858-989d-81a09591fce9	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
31cfc7fb-cb98-4837-aab9-09d7c8b37820	11111111-1111-1111-1111-111111111111	1.11.0203	Lili Somantri	emp-13@hris.local	6281324011872	General Affairs	\N	Internal Affairs	DRIVER	ACTIVE	e5fb2ec0-bf8f-46e6-a031-688b11f11d39	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
65abe0c6-f934-4ed0-ad39-c12ede4e2068	11111111-1111-1111-1111-111111111111	1.05.0028	Enjang Mida	midunjarambah@gmail.com	6282214012703	General Affairs	\N	Driver	DRIVER	ACTIVE	e5fb2ec0-bf8f-46e6-a031-688b11f11d39	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
a6f53740-adf3-4717-b71d-8ad705be1fb8	11111111-1111-1111-1111-111111111111	1.10.0199	Yogi Yogaswara	emp-224@hris.local	6283861481019	Warehouse & Distribution	\N	Logistic Staff (Driver)	DRIVER	ACTIVE	f2c9daae-d98a-475b-a556-a0eac9c161b1	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
19440add-21b8-4833-a15b-3a9011fc165c	11111111-1111-1111-1111-111111111111	5.12.0152	Setiawan	setiawanipong090477@gmail.com	6281395039307	Production	\N	Leader Assembly	APPROVER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
e429cac4-1369-4324-9bf5-c928914ff923	11111111-1111-1111-1111-111111111111	5.18.0518	Bastian Rindantaka	dan_taka@yahoo.com	6283838423637	Production	\N	Leader Assembly	APPROVER	ACTIVE	9c0d87e5-666f-4687-b806-844f359c30fb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
6b12774d-b764-4f8b-b5d8-a1dfcca86a47	11111111-1111-1111-1111-111111111111	9.26.1496	Rais Mahesa	emp-2898@hris.local	6283821943022	Production	\N	Assembly Helper	USER	ACTIVE	19440add-21b8-4833-a15b-3a9011fc165c	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
3a67f3d0-d703-4b88-ad73-fb15af9578e4	11111111-1111-1111-1111-111111111111	5.26.1546	Hafidh Muhamad Luthfi	hafidh.luthfi18@gmail.com	6283829769476	Marketing & Sales	\N	Design Graphic	USER	ACTIVE	e02348de-9093-4b68-876b-be6f0a062515	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
a8772e74-edda-49fc-84b2-e25e95fb3323	11111111-1111-1111-1111-111111111111	5.26.1580	Setiawan Budi Wibowo	setiawanbw@gmail.com	6285624390124	National Sales	\N	Sales Leader	APPROVER	ACTIVE	e0840164-ec3e-4d20-a7d0-0f3c4839f771	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
aed8157c-c605-47ac-8b02-38de24efe386	11111111-1111-1111-1111-111111111111	5.26.1581	Rida Hidayah	emp-3074@hris.local	6287796076201	Marketing Syaamil Quran	\N	Content Creator	USER	ACTIVE	8dfcb271-d729-4a1d-b3bb-6515d601e2cb	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
12a98396-e7fe-4e54-aa9f-364fec987d2f	11111111-1111-1111-1111-111111111111	5.26.1582	Irfansyah Riyanto	emp-3075@hris.local	\N	Sales & Marketing	\N	Head of Sales & Marketing	APPROVER	ACTIVE	ee7b01fb-0f5f-4538-89fb-5b813cb29070	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
40132461-65a3-4057-9d0b-0048b8cbba7f	11111111-1111-1111-1111-111111111111	9.26.1607	Sri Wulan Purnamasari	emp-3076@hris.local	6285624311935	Production	\N	Finishing & Packing	USER	ACTIVE	91e45656-2e6f-4bcf-936a-a04881f3b617	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
abe94f72-27cb-4a6f-95f4-48300bb289fa	11111111-1111-1111-1111-111111111111	9.26.1608	Lingga Dzaky Putra Soleh	emp-3077@hris.local	6281214917894	Production	\N	Finishing & Packing	USER	ACTIVE	91e45656-2e6f-4bcf-936a-a04881f3b617	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
30993343-ad6d-40a4-943c-c4220ab4844d	11111111-1111-1111-1111-111111111111	9.26.1609	Muhammad Nouval Juliansyah	emp-3078@hris.local	\N	Production	\N	Finishing & Packing	USER	ACTIVE	91e45656-2e6f-4bcf-936a-a04881f3b617	\N	\N	\N	2026-12-26 01:15:54.574333+07	2026-12-25 19:22:18.747752+07	2026-12-26 01:52:57.942132+07
\.


--
-- Data for Name: flt_equipment; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.flt_equipment (id, tenant_id, code, name, category, serial_number, qr_code, assigned_vehicle_id, assigned_pool_id, assigned_employee_id, condition_status, purchase_date, purchase_cost, notes, is_active, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: flt_fleet_cards; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.flt_fleet_cards (id, tenant_id, vehicle_id, card_type, card_number, provider, last_balance, is_active, created_at, updated_at) FROM stdin;
ac75556e-7037-424f-859b-923df36a8a37	11111111-1111-1111-1111-111111111111	66666666-6666-6666-6666-666666666601	ETOLL	6032980010001001	Mandiri e-Money	250000.00	t	2026-12-22 16:51:48.546601+07	2026-12-22 16:51:48.546601+07
50cf1342-ed51-47b8-9750-9a2d8e74f595	11111111-1111-1111-1111-111111111111	66666666-6666-6666-6666-666666666602	ETOLL	6032980010001002	BCA Flazz	175000.00	t	2026-12-22 16:51:48.546601+07	2026-12-22 16:51:48.546601+07
\.


--
-- Data for Name: flt_lifecycle_policies; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.flt_lifecycle_policies (id, tenant_id, name, vehicle_category, ownership_type, max_age_months, max_odometer_km, max_annual_maint_ratio, target_disposal_value_pct, warning_threshold_pct, is_active, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: flt_maintenance_programs; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.flt_maintenance_programs (id, tenant_id, vehicle_id, program_type, title, cadence_type, interval_months, interval_km, reminder_days_before, reminder_km_before, responsibility, vendor_id, requires_replacement_unit, checklist_items_json, last_done_date, last_done_km, next_due_date, next_due_km, status, vendor_ticket_ref, notes, is_active, created_at, updated_at) FROM stdin;
fad38dac-272d-4a20-b112-06131963c1ba	11111111-1111-1111-1111-111111111111	66666666-6666-6666-6666-666666666601	OIL_CHANGE	Ganti Oli Mesin & Filter Oli	HYBRID	6	5000	14	500	INTERNAL_GA	\N	f	[{"code": "oil_eng", "label": "Ganti oli mesin sesuai spesifikasi pabrikan", "category": "Mesin", "is_required": true}, {"code": "oil_flt", "label": "Ganti filter oli & ring drain plug", "category": "Mesin", "is_required": true}, {"code": "oil_leak", "label": "Cek kebocoran sekitar carter & tutup klep", "category": "Mesin", "is_required": true}, {"code": "oil_rst", "label": "Reset pengingat servis & tempel stiker KM berikutnya", "category": "Administrasi", "is_required": true}]	\N	\N	2027-06-26	25000	SCHEDULED	\N	\N	t	2026-12-26 01:55:10.432671+07	2026-12-26 01:55:10.432671+07
79a23796-23bf-4156-aca6-088db9176adc	11111111-1111-1111-1111-111111111111	66666666-6666-6666-6666-666666666601	PERIODIC_SERVICE	Servis Berkala 10.000 KM	HYBRID	6	10000	21	1000	INTERNAL_GA	\N	f	[{"code": "svc_air", "label": "Bersihkan / ganti filter udara mesin", "category": "Mesin", "is_required": true}, {"code": "svc_ac", "label": "Bersihkan / ganti filter AC kabin", "category": "AC", "is_required": true}, {"code": "svc_plug", "label": "Periksa busi / injektor bahan bakar", "category": "Mesin", "is_required": true}, {"code": "svc_brk", "label": "Cek ketebalan kampas rem depan & belakang + minyak rem", "category": "Rem", "is_required": true}, {"code": "svc_rad", "label": "Cek level air radiator / coolant & selang", "category": "Pendingin", "is_required": true}, {"code": "svc_bat", "label": "Cek kesehatan aki & tegangan alternator", "category": "Kelistrikan", "is_required": true}, {"code": "svc_spoor", "label": "Evaluasi spooring ringan & kelurusan kemudi", "category": "Kaki-kaki", "is_required": false}]	\N	\N	2027-02-15	30000	SCHEDULED	\N	\N	t	2026-12-26 01:55:10.432671+07	2026-12-26 01:55:10.432671+07
bb2d32b1-0eb7-4f4f-b7ce-3daad10a6ae6	11111111-1111-1111-1111-111111111111	66666666-6666-6666-6666-666666666601	TIRE_REPLACEMENT	Rotasi, Balancing & Ganti Ban	HYBRID	24	40000	30	3000	INTERNAL_GA	\N	f	[{"code": "tire_tread", "label": "Ukur ketebalan alur ban FL/FR/RL/RR (min. 2mm)", "category": "Ban", "is_required": true}, {"code": "tire_psi", "label": "Sesuaikan tekanan angin 4 ban + ban serep", "category": "Ban", "is_required": true}, {"code": "tire_rot", "label": "Rotasi silang ban sesuai pola pabrikan", "category": "Ban", "is_required": true}, {"code": "tire_bal", "label": "Spooring & balancing roda", "category": "Kaki-kaki", "is_required": true}, {"code": "tire_val", "label": "Cek kondisi pentil, velg & baut roda", "category": "Ban", "is_required": true}]	\N	\N	2027-12-26	40000	SCHEDULED	\N	\N	t	2026-12-26 01:55:10.432671+07	2026-12-26 01:55:10.432671+07
b0b9de6f-ad6f-47ce-bd29-aec72a385397	11111111-1111-1111-1111-111111111111	66666666-6666-6666-6666-666666666601	MONTHLY_INSPECTION	Ceklis Perawatan Rutin Bulanan	MONTHLY	1	\N	7	500	INTERNAL_GA	\N	f	[{"code": "mon_fluid", "label": "Cek level oli mesin, coolant & minyak rem", "category": "Fluida", "is_required": true}, {"code": "mon_wiper", "label": "Cek air wiper & kondisi karet wiper", "category": "Visibilitas", "is_required": true}, {"code": "mon_light", "label": "Tes seluruh lampu utama, rem, sein & hazard", "category": "Kelistrikan", "is_required": true}, {"code": "mon_tire", "label": "Cek tekanan angin & visual ban + serep", "category": "Ban", "is_required": true}, {"code": "mon_horn", "label": "Tes klakson, rem tangan & sabuk pengaman", "category": "Keselamatan", "is_required": true}, {"code": "mon_kit", "label": "Cek kebersihan kabin, P3K & APAR", "category": "Keselamatan", "is_required": true}]	\N	\N	2027-01-26	\N	SCHEDULED	\N	\N	t	2026-12-26 01:55:10.432671+07	2026-12-26 01:55:10.432671+07
0faea7e4-81f4-442d-9016-b43cd126e3e8	11111111-1111-1111-1111-111111111111	66666666-6666-6666-6666-666666666601	ANNUAL_SERVICE	Servis Besar, Uji Emisi & Audit Tahunan	ANNUAL	12	\N	30	2000	INTERNAL_GA	\N	f	[{"code": "ann_trans", "label": "Ganti oli transmisi / gardan", "category": "Drivetrain", "is_required": true}, {"code": "ann_flush", "label": "Kuras & ganti minyak rem + coolant radiator", "category": "Fluida", "is_required": true}, {"code": "ann_emis", "label": "Uji emisi gas buang & arsipkan sertifikat", "category": "Regulasi", "is_required": true}, {"code": "ann_susp", "label": "Inspeksi kaki-kaki, tie rod & shockbreaker", "category": "Kaki-kaki", "is_required": true}, {"code": "ann_ac", "label": "Cek kompresor AC, evaporator & tekanan freon", "category": "AC", "is_required": true}, {"code": "ann_docs", "label": "Audit masa berlaku STNK, KIR & Asuransi", "category": "Legal", "is_required": true}]	\N	\N	2027-12-26	\N	SCHEDULED	\N	\N	t	2026-12-26 01:55:10.432671+07	2026-12-26 01:55:10.432671+07
baced7d7-44f5-4935-bbba-f17a3a6f42a7	11111111-1111-1111-1111-111111111111	66666666-6666-6666-6666-666666666602	RENTAL_MAINTENANCE	Koordinasi Ganti Oli & Servis Berkala (Vendor Rental)	HYBRID	6	10000	21	1500	RENTAL_VENDOR	55555555-5555-5555-5555-555555555501	t	[{"code": "rnt_sched", "label": "Konfirmasi jadwal bengkel rekanan rental", "category": "Koordinasi", "is_required": true}, {"code": "rnt_repl", "label": "Verifikasi ketersediaan unit pengganti sementara", "category": "Koordinasi", "is_required": true}, {"code": "rnt_handover", "label": "Serah terima STNK & buku servis ke petugas vendor", "category": "Administrasi", "is_required": true}, {"code": "rnt_verify", "label": "Cek hasil ganti oli, filter & kondisi unit pasca-servis", "category": "Kualitas", "is_required": true}, {"code": "rnt_bill", "label": "Verifikasi biaya Rp 0 (ditanggung penuh kontrak rental)", "category": "Keuangan", "is_required": true}]	\N	\N	2027-03-01	20000	SCHEDULED	\N	Perawatan rutin menjadi tanggung jawab vendor rental; pastikan unit pengganti siap bila menginap di bengkel.	t	2026-12-26 01:55:10.485352+07	2026-12-26 01:55:10.485352+07
f1482a8d-03da-420c-8f01-15f05f91c89b	11111111-1111-1111-1111-111111111111	66666666-6666-6666-6666-666666666602	TIRE_REPLACEMENT	Pengajuan Rotasi / Penggantian Ban (Vendor Rental)	HYBRID	24	40000	30	3000	RENTAL_VENDOR	55555555-5555-5555-5555-555555555501	t	[{"code": "rtire_tread", "label": "Ukur ketebalan alur ban FL/FR/RL/RR + serep (>= 2mm)", "category": "Ban", "is_required": true}, {"code": "rtire_photo", "label": "Kirim foto kondisi ban ke PIC vendor rental", "category": "Koordinasi", "is_required": true}, {"code": "rtire_exec", "label": "Jadwalkan penggantian ban di bengkel rekanan", "category": "Eksekusi", "is_required": true}, {"code": "rtire_bal", "label": "Verifikasi balancing & spooring pasca-ganti", "category": "Kualitas", "is_required": true}]	\N	\N	2027-12-26	40000	SCHEDULED	\N	\N	t	2026-12-26 01:55:10.485352+07	2026-12-26 01:55:10.485352+07
12050474-d630-42e7-b760-c84d09c529c3	11111111-1111-1111-1111-111111111111	66666666-6666-6666-6666-666666666602	MONTHLY_INSPECTION	Inspeksi Keselamatan & Kuota KM Bulanan (Unit Rental)	MONTHLY	1	\N	7	500	INTERNAL_GA	55555555-5555-5555-5555-555555555501	f	[{"code": "rmon_odo", "label": "Catat odometer aktual vs batas kuota KM kontrak", "category": "Kontrak", "is_required": true}, {"code": "rmon_safe", "label": "Cek lampu, sein, rem, wiper & tekanan angin ban", "category": "Keselamatan", "is_required": true}, {"code": "rmon_kit", "label": "Cek kelengkapan P3K, segitiga pengaman & APAR", "category": "Keselamatan", "is_required": true}, {"code": "rmon_issue", "label": "Laporkan keluhan/baret baru ke PIC vendor rental", "category": "Koordinasi", "is_required": false}]	\N	\N	2027-01-26	\N	SCHEDULED	\N	\N	t	2026-12-26 01:55:10.485352+07	2026-12-26 01:55:10.485352+07
ac3e74ae-bccc-4f6c-88e7-a12e390cadcd	11111111-1111-1111-1111-111111111111	66666666-6666-6666-6666-666666666602	CONTRACT_RENEWAL	Persiapan Evaluasi & Perpanjangan Kontrak Rental	CONTRACT_END	12	\N	60	5000	RENTAL_VENDOR	55555555-5555-5555-5555-555555555501	f	[{"code": "ctr_sla", "label": "Evaluasi performa unit & SLA layanan vendor rental", "category": "Evaluasi", "is_required": true}, {"code": "ctr_km", "label": "Review realisasi KM terhadap kuota kontrak", "category": "Evaluasi", "is_required": true}, {"code": "ctr_quote", "label": "Bandingkan penawaran tarif perpanjangan / opsi unit baru", "category": "Pengadaan", "is_required": true}, {"code": "ctr_po", "label": "Persetujuan manajemen & penerbitan PO perpanjangan", "category": "Administrasi", "is_required": true}, {"code": "ctr_sign", "label": "Tanda tangan adendum kontrak & arsip dokumen", "category": "Legal", "is_required": true}]	\N	\N	2027-12-31	\N	SCHEDULED	\N	Mulai negosiasi perpanjangan kontrak atau pergantian unit baru minimal H-60 sebelum kontrak berakhir.	t	2026-12-26 01:55:10.485352+07	2026-12-26 01:55:10.485352+07
7305b427-fcfc-47e5-a14e-5c44e31a0455	11111111-1111-1111-1111-111111111111	66666666-6666-6666-6666-666666666603	OIL_CHANGE	Ganti Oli Mesin & Filter Oli	HYBRID	6	5000	14	500	INTERNAL_GA	\N	f	[{"code": "oil_eng", "label": "Ganti oli mesin sesuai spesifikasi pabrikan", "category": "Mesin", "is_required": true}, {"code": "oil_flt", "label": "Ganti filter oli & ring drain plug", "category": "Mesin", "is_required": true}, {"code": "oil_leak", "label": "Cek kebocoran sekitar carter & tutup klep", "category": "Mesin", "is_required": true}, {"code": "oil_rst", "label": "Reset pengingat servis & tempel stiker KM berikutnya", "category": "Administrasi", "is_required": true}]	\N	\N	2027-06-26	60000	SCHEDULED	\N	\N	t	2026-12-26 01:55:10.505183+07	2026-12-26 01:55:10.505183+07
eb0219b9-69f2-42f0-9f65-9de500f38b86	11111111-1111-1111-1111-111111111111	66666666-6666-6666-6666-666666666603	PERIODIC_SERVICE	Servis Berkala 10.000 KM	HYBRID	6	10000	21	1000	INTERNAL_GA	\N	f	[{"code": "svc_air", "label": "Bersihkan / ganti filter udara mesin", "category": "Mesin", "is_required": true}, {"code": "svc_ac", "label": "Bersihkan / ganti filter AC kabin", "category": "AC", "is_required": true}, {"code": "svc_plug", "label": "Periksa busi / injektor bahan bakar", "category": "Mesin", "is_required": true}, {"code": "svc_brk", "label": "Cek ketebalan kampas rem depan & belakang + minyak rem", "category": "Rem", "is_required": true}, {"code": "svc_rad", "label": "Cek level air radiator / coolant & selang", "category": "Pendingin", "is_required": true}, {"code": "svc_bat", "label": "Cek kesehatan aki & tegangan alternator", "category": "Kelistrikan", "is_required": true}, {"code": "svc_spoor", "label": "Evaluasi spooring ringan & kelurusan kemudi", "category": "Kaki-kaki", "is_required": false}]	\N	\N	2026-12-28	60000	SCHEDULED	\N	\N	t	2026-12-26 01:55:10.505183+07	2026-12-26 01:55:10.505183+07
5b138f5d-82a2-49ea-b330-f959ce9b8585	11111111-1111-1111-1111-111111111111	66666666-6666-6666-6666-666666666603	TIRE_REPLACEMENT	Rotasi, Balancing & Ganti Ban	HYBRID	24	40000	30	3000	INTERNAL_GA	\N	f	[{"code": "tire_tread", "label": "Ukur ketebalan alur ban FL/FR/RL/RR (min. 2mm)", "category": "Ban", "is_required": true}, {"code": "tire_psi", "label": "Sesuaikan tekanan angin 4 ban + ban serep", "category": "Ban", "is_required": true}, {"code": "tire_rot", "label": "Rotasi silang ban sesuai pola pabrikan", "category": "Ban", "is_required": true}, {"code": "tire_bal", "label": "Spooring & balancing roda", "category": "Kaki-kaki", "is_required": true}, {"code": "tire_val", "label": "Cek kondisi pentil, velg & baut roda", "category": "Ban", "is_required": true}]	\N	\N	2027-12-26	80000	SCHEDULED	\N	\N	t	2026-12-26 01:55:10.505183+07	2026-12-26 01:55:10.505183+07
cf452c9e-610c-4ad7-b811-ddda1a28d0eb	11111111-1111-1111-1111-111111111111	66666666-6666-6666-6666-666666666603	MONTHLY_INSPECTION	Ceklis Perawatan Rutin Bulanan	MONTHLY	1	\N	7	500	INTERNAL_GA	\N	f	[{"code": "mon_fluid", "label": "Cek level oli mesin, coolant & minyak rem", "category": "Fluida", "is_required": true}, {"code": "mon_wiper", "label": "Cek air wiper & kondisi karet wiper", "category": "Visibilitas", "is_required": true}, {"code": "mon_light", "label": "Tes seluruh lampu utama, rem, sein & hazard", "category": "Kelistrikan", "is_required": true}, {"code": "mon_tire", "label": "Cek tekanan angin & visual ban + serep", "category": "Ban", "is_required": true}, {"code": "mon_horn", "label": "Tes klakson, rem tangan & sabuk pengaman", "category": "Keselamatan", "is_required": true}, {"code": "mon_kit", "label": "Cek kebersihan kabin, P3K & APAR", "category": "Keselamatan", "is_required": true}]	\N	\N	2027-01-26	\N	SCHEDULED	\N	\N	t	2026-12-26 01:55:10.505183+07	2026-12-26 01:55:10.505183+07
de17bf79-d3f5-4745-825b-97dedf00ebf5	11111111-1111-1111-1111-111111111111	66666666-6666-6666-6666-666666666603	ANNUAL_SERVICE	Servis Besar, Uji Emisi & Audit Tahunan	ANNUAL	12	\N	30	2000	INTERNAL_GA	\N	f	[{"code": "ann_trans", "label": "Ganti oli transmisi / gardan", "category": "Drivetrain", "is_required": true}, {"code": "ann_flush", "label": "Kuras & ganti minyak rem + coolant radiator", "category": "Fluida", "is_required": true}, {"code": "ann_emis", "label": "Uji emisi gas buang & arsipkan sertifikat", "category": "Regulasi", "is_required": true}, {"code": "ann_susp", "label": "Inspeksi kaki-kaki, tie rod & shockbreaker", "category": "Kaki-kaki", "is_required": true}, {"code": "ann_ac", "label": "Cek kompresor AC, evaporator & tekanan freon", "category": "AC", "is_required": true}, {"code": "ann_docs", "label": "Audit masa berlaku STNK, KIR & Asuransi", "category": "Legal", "is_required": true}]	\N	\N	2027-12-26	\N	SCHEDULED	\N	\N	t	2026-12-26 01:55:10.505183+07	2026-12-26 01:55:10.505183+07
\.


--
-- Data for Name: flt_rental_vendors; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.flt_rental_vendors (id, tenant_id, name, pic_name, pic_phone, emergency_phone, sla_notes, is_active, created_at, updated_at) FROM stdin;
55555555-5555-5555-5555-555555555501	11111111-1111-1111-1111-111111111111	PT Mitra Rental Armada	Hendra	081311112222	022-7000111	Unit pengganti maksimal 4 jam jika mogok/servis lebih dari 1 hari.	t	2026-12-22 16:51:47.708265+07	2026-12-22 16:51:47.708265+07
\.


--
-- Data for Name: flt_tire_logs; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.flt_tire_logs (id, tenant_id, tire_id, vehicle_id, action_type, from_position, to_position, odometer_km, tread_depth_mm, psi_pressure, cost, performed_at, performed_by, notes, created_at) FROM stdin;
\.


--
-- Data for Name: flt_tires; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.flt_tires (id, tenant_id, vehicle_id, position_code, brand, model, size_spec, serial_no, dot_code, installed_at, installed_km, initial_tread_mm, current_tread_mm, min_tread_mm, purchase_cost, status, notes, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: flt_vehicle_documents; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.flt_vehicle_documents (id, tenant_id, vehicle_id, doc_type, doc_number, expiry_date, cost_amount, file_url, reminder_h30_sent, reminder_h7_sent, reminder_h1_sent, created_at, updated_at) FROM stdin;
44fa041f-5773-4f9c-830c-2530d32234c3	11111111-1111-1111-1111-111111111111	66666666-6666-6666-6666-666666666601	STNK_ANNUAL	STNK-1001-2026	2027-01-18	3200000.00	\N	f	f	f	2026-12-22 16:51:48.306672+07	2026-12-22 16:51:48.306672+07
c9676a56-b991-4416-9e73-18a704ce39fd	11111111-1111-1111-1111-111111111111	66666666-6666-6666-6666-666666666602	CONTRACT	PO-RNT-2026-014	2027-12-31	0.00	\N	f	f	f	2026-12-22 16:51:48.306672+07	2026-12-22 16:51:48.306672+07
8e57cb75-3000-4765-87ce-a719b3ae6199	11111111-1111-1111-1111-111111111111	66666666-6666-6666-6666-666666666603	KIR	KIR-8801-BDG	2027-01-05	450000.00	\N	f	f	f	2026-12-22 16:51:48.306672+07	2026-12-22 16:51:48.306672+07
e8720afa-633e-4fd6-b16b-6a3b97a5df27	11111111-1111-1111-1111-111111111111	66666666-6666-6666-6666-666666666601	STNK_ANNUAL	STNK-1001-2026	2027-01-18	3200000.00	\N	f	f	f	2026-12-22 16:52:14.089311+07	2026-12-22 16:52:14.089311+07
4af7d7a5-f555-4346-a706-cbb78ed5853b	11111111-1111-1111-1111-111111111111	66666666-6666-6666-6666-666666666602	CONTRACT	PO-RNT-2026-014	2027-12-31	0.00	\N	f	f	f	2026-12-22 16:52:14.089311+07	2026-12-22 16:52:14.089311+07
06028f15-1548-47b6-accb-91d91bac9e2d	11111111-1111-1111-1111-111111111111	66666666-6666-6666-6666-666666666603	KIR	KIR-8801-BDG	2027-01-05	450000.00	\N	f	f	f	2026-12-22 16:52:14.089311+07	2026-12-22 16:52:14.089311+07
\.


--
-- Data for Name: flt_vehicle_medical_records; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.flt_vehicle_medical_records (id, tenant_id, vehicle_id, program_id, work_order_id, vendor_id, record_type, performed_date, odometer_km, provider_name, responsibility, covered_by_rental, cost_amount, summary, findings, checklist_result_json, next_recommended_date, next_recommended_km, replacement_plate, performed_by, created_at) FROM stdin;
\.


--
-- Data for Name: flt_vehicle_tracker_config; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.flt_vehicle_tracker_config (vehicle_id, tenant_id, has_hardware_gps, tracker_imei, key_cabinet_slot, key_custody_location, updated_at) FROM stdin;
\.


--
-- Data for Name: flt_vehicles; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.flt_vehicles (id, tenant_id, current_pool_id, plate_number, qr_code, chassis_no, engine_no, brand, model, year, color, category, transmission, fuel_type, seat_capacity, current_odometer_km, service_interval_km, next_service_km, next_service_date, key_location_note, status, purchase_date, purchase_cost, monthly_depreciation, ownership_type, vendor_id, contract_no, contract_start_date, contract_end_date, monthly_rental_cost, km_quota_limit, allow_personal_trip, allow_external_driver, includes_vendor_driver, is_replacement_unit, replaces_vehicle_id, is_active, created_at, updated_at) FROM stdin;
66666666-6666-6666-6666-666666666601	11111111-1111-1111-1111-111111111111	22222222-2222-2222-2222-222222222201	D 1001 SYG	QR-VEH-D1001SYG	\N	\N	Toyota	Innova Zenix	2024	Hitam	MPV	AT	BENSIN	7	24500	10000	30000	2027-02-15	Lemari Kunci GA - Slot A1	AVAILABLE	\N	0.00	0.00	OWNED	\N	\N	\N	\N	0.00	\N	t	t	f	f	\N	t	2026-12-22 16:51:47.954004+07	2026-12-22 16:51:47.954004+07
66666666-6666-6666-6666-666666666602	11111111-1111-1111-1111-111111111111	22222222-2222-2222-2222-222222222201	D 1002 RNT	QR-VEH-D1002RNT	\N	\N	Toyota	Avanza	2025	Putih	MPV	AT	BENSIN	7	11200	10000	20000	2027-03-01	Lemari Kunci GA - Slot A2	AVAILABLE	\N	0.00	0.00	RENTED	55555555-5555-5555-5555-555555555501	PO-RNT-2026-014	2026-01-01	2027-12-31	5500000.00	3000	f	f	f	f	\N	t	2026-12-22 16:51:47.954004+07	2026-12-22 16:51:47.954004+07
66666666-6666-6666-6666-666666666603	11111111-1111-1111-1111-111111111111	22222222-2222-2222-2222-222222222202	D 8801 BOX	QR-VEH-D8801BOX	\N	\N	Daihatsu	Gran Max Box	2023	Putih	BOX	MT	BENSIN	2	59800	10000	60000	2026-12-28	Pos Security Gudang - Slot B1	AVAILABLE	\N	0.00	0.00	OWNED	\N	\N	\N	\N	0.00	\N	t	t	f	f	\N	t	2026-12-22 16:51:47.954004+07	2026-12-26 01:17:26.16263+07
\.


--
-- Data for Name: flt_warranties; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.flt_warranties (id, tenant_id, vehicle_id, coverage_type, component_category, policy_number, provider_name, provider_contact, valid_from_date, valid_until_date, valid_until_km, terms_notes, document_url, is_active, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: geo_geofence_alerts; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.geo_geofence_alerts (id, tenant_id, vehicle_id, booking_id, geofence_id, alert_type, message, "position", acknowledged_by, acknowledged_at, created_at) FROM stdin;
\.


--
-- Data for Name: geo_geofences; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.geo_geofences (id, tenant_id, name, fence_type, area, is_active, created_at, updated_at) FROM stdin;
f75c5b20-630d-4ec1-a703-eac865b0278b	11111111-1111-1111-1111-111111111111	Zona Operasional Bandung Raya	OPERATIONAL_ZONE	0103000020E610000001000000050000001F85EB51B8DE5A4048E17A14AE471BC014AE47E17AF45A4048E17A14AE471BC014AE47E17AF45A4052B81E85EB511CC01F85EB51B8DE5A4052B81E85EB511CC01F85EB51B8DE5A4048E17A14AE471BC0	t	2026-12-22 16:51:49.022898+07	2026-12-22 16:51:49.022898+07
92c42f82-3be1-4f9e-9144-b10ace41ea84	11111111-1111-1111-1111-111111111111	Zona Operasional Bandung Raya	OPERATIONAL_ZONE	0103000020E610000001000000050000001F85EB51B8DE5A4048E17A14AE471BC014AE47E17AF45A4048E17A14AE471BC014AE47E17AF45A4052B81E85EB511CC01F85EB51B8DE5A4052B81E85EB511CC01F85EB51B8DE5A4048E17A14AE471BC0	t	2026-12-22 16:52:14.811793+07	2026-12-22 16:52:14.811793+07
\.


--
-- Data for Name: geo_telemetry_locations; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.geo_telemetry_locations (id, tenant_id, vehicle_id, booking_id, source, "position", speed_kmh, heading, accuracy_m, ignition_on, odometer_km, recorded_at, received_at) FROM stdin;
\.


--
-- Data for Name: ops_driver_acknowledgements; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ops_driver_acknowledgements (id, tenant_id, task_kind, task_id, driver_user_id, ack_status, is_emergency, confirmed_at, appeal_category, appeal_reason, appealed_at, reviewed_by, reviewed_at, review_notes, created_at, updated_at) FROM stdin;
90afc9e1-c1ee-44bc-b7d6-0cc1ed5f81e2	11111111-1111-1111-1111-111111111111	DRIVER_ASSIGNMENT	a1b3bd34-1965-43d9-bad8-314f464c9cc1	33333333-3333-3333-3333-333333333306	CONFIRMED	f	2026-12-26 00:31:15.242811+07	\N	\N	\N	\N	\N	\N	2026-12-25 22:54:42.689008+07	2026-12-26 00:31:15.242811+07
05e69ad1-8735-4782-984f-a63454145a82	11111111-1111-1111-1111-111111111111	DRIVER_ASSIGNMENT	492ed170-0ac0-4143-93d9-682994e994fc	65abe0c6-f934-4ed0-ad39-c12ede4e2068	PENDING	f	\N	\N	\N	\N	\N	\N	\N	2026-12-26 01:04:50.941044+07	2026-12-26 01:04:50.941044+07
1e6a4af8-eb54-48fb-9e2c-854d32c56012	11111111-1111-1111-1111-111111111111	DRIVER_ASSIGNMENT	cbe366f5-431e-40aa-a95a-ef712632a537	65abe0c6-f934-4ed0-ad39-c12ede4e2068	CONFIRMED	f	2026-12-26 01:07:10.237059+07	\N	\N	\N	\N	\N	\N	2026-12-26 01:03:42.586655+07	2026-12-26 01:07:10.237059+07
403af8ea-ec15-4bef-9a1b-27d68c46e3dd	11111111-1111-1111-1111-111111111111	DRIVER_ASSIGNMENT	2801db89-ba5a-449a-a6c5-c30c2a37dcec	65abe0c6-f934-4ed0-ad39-c12ede4e2068	CONFIRMED	f	2026-12-26 03:21:59.203731+07	\N	\N	\N	\N	\N	\N	2026-12-26 03:21:41.01367+07	2026-12-26 03:21:59.203731+07
f127ae21-1f72-4007-a096-7d1a17eba1c0	11111111-1111-1111-1111-111111111111	DRIVER_ASSIGNMENT	11e39395-a7d0-47da-beec-e364152e02eb	65abe0c6-f934-4ed0-ad39-c12ede4e2068	CONFIRMED	f	2026-12-26 03:24:26.799669+07	\N	\N	\N	\N	\N	\N	2026-12-26 03:24:16.046456+07	2026-12-26 03:24:26.799669+07
fd26f7ec-ea5a-49cf-af02-3cc8e06a48df	11111111-1111-1111-1111-111111111111	DRIVER_ASSIGNMENT	5d67a2a1-e6dc-4ecf-a82e-8a0496702028	31cfc7fb-cb98-4837-aab9-09d7c8b37820	PENDING	f	\N	\N	\N	\N	\N	\N	\N	2026-12-26 05:30:10.047508+07	2026-12-26 05:30:10.047508+07
02ef7907-d455-4063-9bbc-f6642cb7f11f	11111111-1111-1111-1111-111111111111	DRIVER_ASSIGNMENT	e504beb2-6482-4afb-b44f-cb7ea4576b68	65abe0c6-f934-4ed0-ad39-c12ede4e2068	APPEAL_APPROVED	f	2026-12-26 03:27:24.478358+07	OTHER_TASK	lorem ipsum	2026-12-26 05:39:39.674464+07	33333333-3333-3333-3333-333333333301	2026-12-26 05:48:13.470107+07	\N	2026-12-26 03:26:46.900039+07	2026-12-26 05:48:13.470107+07
c68dced3-c3d0-4a24-be9b-86e4f06cffb9	11111111-1111-1111-1111-111111111111	DRIVER_ASSIGNMENT	e504beb2-6482-4afb-b44f-cb7ea4576b68	a6f53740-adf3-4717-b71d-8ad705be1fb8	CONFIRMED	f	2026-12-26 05:50:02.667452+07	\N	\N	\N	\N	\N	\N	2026-12-26 05:48:13.470107+07	2026-12-26 05:50:02.667452+07
\.


--
-- Data for Name: ops_driver_expense_reports; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ops_driver_expense_reports (id, tenant_id, task_kind, booking_id, driver_assignment_id, trip_expense_id, driver_user_id, expense_category, amount, liters, merchant_name, description, receipt_image_url, billed_to, status, expense_date, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: ops_incident_reports; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ops_incident_reports (id, tenant_id, booking_id, vehicle_id, incident_type, chronology, location, photo_urls, insurance_claim_no, own_risk_amount, billed_to, work_order_id, reported_by, occurred_at, created_at) FROM stdin;
\.


--
-- Data for Name: ops_inspection_templates; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ops_inspection_templates (id, tenant_id, vehicle_category, item_code, item_label, is_required, sort_order, is_active) FROM stdin;
f585a8c2-c0c1-4079-aa91-06b27aa90c53	11111111-1111-1111-1111-111111111111	MPV	STNK	STNK Asli & Fotokopi	t	1	t
d2015436-e408-4a01-93ce-c1b2495ddf41	11111111-1111-1111-1111-111111111111	MPV	ETOLL	Kartu E-Toll di Dashboard	t	2	t
4dc7afdd-aeb8-499d-8ffc-868315a966fd	11111111-1111-1111-1111-111111111111	MPV	TOOLKIT	Dongkrak & Kunci Roda	t	3	t
f7fbc626-d98a-4c4a-80a1-54e051eb9dac	11111111-1111-1111-1111-111111111111	MPV	P3K	Kotak P3K & Segitiga Pengaman	f	4	t
79a150e3-8be9-4f71-9d6f-649de7765330	11111111-1111-1111-1111-111111111111	EV	CHARGER	Kabel Portable Charger EV	t	1	t
\.


--
-- Data for Name: ops_issues; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ops_issues (id, tenant_id, issue_number, vehicle_id, booking_id, source, category, title, description, dtc_code, priority, is_unsafe_to_drive, status, odometer_km, photo_urls, work_order_id, reported_by, assigned_to, resolved_at, resolution_notes, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: ops_parts_inventory; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ops_parts_inventory (id, tenant_id, sku, name, category, unit_of_measure, pool_id, stock_qty, min_stock_qty, avg_unit_cost, preferred_vendor_id, storage_location, is_active, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: ops_purchase_orders; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ops_purchase_orders (id, tenant_id, po_number, vendor_id, pool_id, work_order_id, status, currency, subtotal_amount, tax_amount, total_amount, items_json, notes, requested_by, approved_by, approved_at, erp_sync_status, erp_external_ref, erp_synced_at, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: ops_smart_uploads; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ops_smart_uploads (id, tenant_id, doc_type, file_url, file_name, mime_type, status, extracted_json, confidence_score, error_message, linked_entity_type, linked_entity_id, uploaded_by, verified_by, verified_at, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: ops_traffic_fines; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ops_traffic_fines (id, tenant_id, vehicle_id, booking_id, violation_at, ticket_number, amount, billed_to, status, driver_note, receipt_url, paid_at, created_at) FROM stdin;
\.


--
-- Data for Name: ops_trip_expenses; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ops_trip_expenses (id, tenant_id, booking_id, vehicle_id, fleet_card_id, expense_type, amount, liters, cost_center_code, receipt_url, billed_to, submitted_by, created_at) FROM stdin;
\.


--
-- Data for Name: ops_vehicle_handovers; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ops_vehicle_handovers (id, tenant_id, booking_id, handover_type, actor_id, odometer_km, fuel_level_pct, fleet_card_id, card_balance, checklist_result, photo_urls, gps_point, distance_from_pool_m, security_verified_by, security_gate_at, notes, recorded_at) FROM stdin;
\.


--
-- Data for Name: ops_work_order_items; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ops_work_order_items (id, tenant_id, work_order_id, item_type, part_id, description, qty, unit_cost, tax_amount, subtotal, warranty_id, warranty_claimed, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: ops_work_orders; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.ops_work_orders (id, tenant_id, vehicle_id, vendor_id, order_type, status, is_unsafe_to_drive, workshop_name, odometer_at_service, issue_summary, blocked_range, parts_cost, labor_cost, warranty_until, estimated_finish_at, reported_by, completed_at, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: spatial_ref_sys; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.spatial_ref_sys (srid, auth_name, auth_srid, srtext, proj4text) FROM stdin;
\.


--
-- Data for Name: sys_approval_delegations; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.sys_approval_delegations (id, tenant_id, delegator_user_id, delegate_user_id, valid_from, valid_until, reason, is_active, created_by, created_at, allowed_actions, scope_filter_json) FROM stdin;
\.


--
-- Data for Name: sys_comm_delivery_logs; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.sys_comm_delivery_logs (id, tenant_id, channel, direction, event_name, recipient, message_preview, status, http_status, provider_response, error_message, created_at) FROM stdin;
\.


--
-- Data for Name: sys_communication_settings; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.sys_communication_settings (tenant_id, smtp_host, smtp_port, smtp_user, smtp_pass_enc, sender_name, is_ssl, wa_send_mode, wa_fallback_to_wame, wa_api_url, wa_auth_mode, wa_api_token_enc, wa_session_name, wa_default_number, wa_bot_enabled, portal_base_url, telegram_bot_token_enc, telegram_chat_id, telegram_alerts_enabled, support_whatsapp_enabled, support_whatsapp_ga_number, support_whatsapp_security_number, support_whatsapp_helpdesk_number, updated_by, updated_at) FROM stdin;
11111111-1111-1111-1111-111111111111		587			Pool Station Official	t	wa_me	t	http://localhost:3001	waha		default		t	http://localhost:3000			t	t	081200000002	081200000004	081200000001	\N	2026-12-25 14:08:32.143525+07
\.


--
-- Data for Name: sys_custom_field_defs; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.sys_custom_field_defs (id, tenant_id, entity_type, field_key, label, data_type, options_json, validation_json, is_required, show_in_table, show_in_mobile, sort_order, is_active, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: sys_custom_field_values; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.sys_custom_field_values (id, tenant_id, entity_type, entity_id, values_json, updated_by, updated_at) FROM stdin;
\.


--
-- Data for Name: sys_driver_notifications; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.sys_driver_notifications (id, tenant_id, driver_user_id, notif_type, task_kind, task_id, title, body, requires_ack, is_read, read_at, created_at) FROM stdin;
539802e5-94d5-4e2f-bfc9-ef96a8bb2f9e	11111111-1111-1111-1111-111111111111	65abe0c6-f934-4ed0-ad39-c12ede4e2068	NEW_DRIVER_ASSIGNMENT	DRIVER_ASSIGNMENT	cbe366f5-431e-40aa-a95a-ef712632a537	Penugasan Non-Pool Direksi — Mohon Konfirmasi	Mendampingi Budi Santoso Budi (Mobil Pribadi Direksi) tujuan SOlo. Kode DRV-20261228-23A94A — mohon konfirmasi penerimaan.	t	t	2026-12-26 01:07:10.237059+07	2026-12-26 01:03:42.586655+07
d7b66d04-d1ad-4b80-b9ff-c91ef90f7e26	11111111-1111-1111-1111-111111111111	65abe0c6-f934-4ed0-ad39-c12ede4e2068	NEW_DRIVER_ASSIGNMENT	DRIVER_ASSIGNMENT	492ed170-0ac0-4143-93d9-682994e994fc	Penugasan Non-Pool Direksi — Mohon Konfirmasi	Mendampingi Agus Sunarya Agus (Mobil Pribadi Direksi) tujuan aaa. Kode DRV-20261230-1EDD4C — mohon konfirmasi penerimaan.	t	t	2026-12-26 01:19:20.69006+07	2026-12-26 01:04:50.941044+07
3d20182e-316d-4f30-8116-edf9f1e10bcd	11111111-1111-1111-1111-111111111111	65abe0c6-f934-4ed0-ad39-c12ede4e2068	NEW_DRIVER_ASSIGNMENT	DRIVER_ASSIGNMENT	2801db89-ba5a-449a-a6c5-c30c2a37dcec	Penugasan Non-Pool Direksi — Mohon Konfirmasi	Mendampingi Budi Santoso (Mobil Pribadi Direksi) tujuan solo. Kode DRV-20261223-4FC731 — mohon konfirmasi penerimaan.	t	t	2026-12-26 03:21:59.203731+07	2026-12-26 03:21:41.01367+07
b959825b-6db3-4f77-bf8a-5a15d934c68b	11111111-1111-1111-1111-111111111111	65abe0c6-f934-4ed0-ad39-c12ede4e2068	NEW_DRIVER_ASSIGNMENT	DRIVER_ASSIGNMENT	11e39395-a7d0-47da-beec-e364152e02eb	Penugasan Non-Pool Direksi — Mohon Konfirmasi	Mendampingi A Jodi (Mobil Pribadi Direksi) tujuan aa. Kode DRV-20261227-DBA04F — mohon konfirmasi penerimaan.	t	t	2026-12-26 03:24:26.799669+07	2026-12-26 03:24:16.046456+07
cdbbeae9-43ff-4bac-995b-80518664c360	11111111-1111-1111-1111-111111111111	65abe0c6-f934-4ed0-ad39-c12ede4e2068	NEW_DRIVER_ASSIGNMENT	DRIVER_ASSIGNMENT	e504beb2-6482-4afb-b44f-cb7ea4576b68	Penugasan Non-Pool Direksi — Mohon Konfirmasi	Mendampingi A Jodi (Mobil Pribadi Direksi) tujuan AAA. Kode DRV-20270104-91A32B — mohon konfirmasi penerimaan.	t	t	2026-12-26 03:27:24.478358+07	2026-12-26 03:26:46.900039+07
a29afbe4-e597-4309-8abe-0fb7ec0e6ef1	11111111-1111-1111-1111-111111111111	31cfc7fb-cb98-4837-aab9-09d7c8b37820	NEW_DRIVER_ASSIGNMENT	DRIVER_ASSIGNMENT	5d67a2a1-e6dc-4ecf-a82e-8a0496702028	Penugasan Non-Pool Direksi — Mohon Konfirmasi	Mendampingi Agus Syarifudin (Mobil Pribadi Direksi) tujuan AAA. Kode DRV-20270104-5C6589 — mohon konfirmasi penerimaan.	t	f	\N	2026-12-26 05:30:10.047508+07
3def3151-54a5-46f3-8ed3-b7bb945bfb01	11111111-1111-1111-1111-111111111111	a6f53740-adf3-4717-b71d-8ad705be1fb8	NEW_DRIVER_ASSIGNMENT	DRIVER_ASSIGNMENT	e504beb2-6482-4afb-b44f-cb7ea4576b68	Penugasan Pengganti Non-Pool — Mohon Konfirmasi	Anda ditugaskan menggantikan DRV-20270104-91A32B tujuan AAA. Mohon konfirmasi terima tugas.	t	t	2026-12-26 05:50:02.667452+07	2026-12-26 05:48:13.470107+07
a1eb9a5f-f1ef-42c6-8c45-9ca4669534ea	11111111-1111-1111-1111-111111111111	65abe0c6-f934-4ed0-ad39-c12ede4e2068	APPEAL_REVIEWED	DRIVER_ASSIGNMENT	e504beb2-6482-4afb-b44f-cb7ea4576b68	Banding Disetujui — Penugasan Dialihkan	Banding Anda untuk tugas DRV-20270104-91A32B (AAA) telah DISETUJUI oleh Admin GA.	f	t	2026-12-26 20:19:28.838455+07	2026-12-26 05:48:13.470107+07
\.


--
-- Data for Name: sys_erp_outbox; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.sys_erp_outbox (id, tenant_id, idempotency_key, event_type, source_entity_type, source_entity_id, erp_ass_oid, erp_ass_id, payload_json, status, attempt_count, next_retry_at, erp_response_json, erp_external_ref, last_error, created_by, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: sys_integration_connectors; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.sys_integration_connectors (id, tenant_id, code, name, connector_type, base_url, auth_type, auth_config_encrypted, endpoints_json, field_mapping_json, sync_enabled, sync_cron, last_sync_at, last_sync_status, last_sync_summary, is_active, created_at, updated_at) FROM stdin;
e1c8e603-1565-4a87-ac88-5f482ceeac03	11111111-1111-1111-1111-111111111111	HRIS-SYGMA	HRIS Bridge Sygma	HRIS	http://127.0.0.1:8081/api/v1/hris	API_KEY	EdbDjQQD3Fh+rUHphGEeMo9LTdzSzEp5WkUxNAoPEq36ThxU7g1VUz8W8HR4wAcbvJo0lE90EpVccnXKgAjtG2BBijEUSpRAO7hMGt+Uj2JNB6y2r/ANQY9v1bIG4/nEl3xocWJfIOfiQfhfDchfZtJY5IUZRxHhsVB4cscrw1PagDCy	{}	{"email": "email", "status": "normalized_status", "full_name": "full_name", "department": "emp_departemen", "employee_id": "employee_id"}	t	0 */6 * * *	2026-12-26 01:15:54.574333+07	SUCCESS	{"mode": "HRIS_BRIDGE_PULL", "total": 641, "errors": [], "failed": 0, "created": 6, "drivers": {"failed": 0, "created": 0, "fetched": 6, "skipped": 0, "updated": 6}, "updated": 623, "warnings": ["9 pengajuan cuti (LEAVE_REQ) dilewati karena LEAVE_APPROVED_CODES belum diisi di services/hris-bridge/.env"], "employees": {"failed": 0, "created": 0, "fetched": 468, "updated": 468}, "hierarchy": {"failed": 0, "fetched": 468, "skipped": 6, "updated": 0}, "attendance": {"to": "2027-01-09", "from": "2026-12-19", "failed": 0, "created": 6, "fetched": 167, "skipped": 12, "updated": 149, "leave_filter_active": false, "permit_filter_active": false}}	t	2026-12-25 19:04:28.799272+07	2026-12-26 01:15:54.574333+07
\.


--
-- Data for Name: sys_magic_links; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.sys_magic_links (id, tenant_id, token_hash, purpose, user_id, booking_id, expires_at, used_at, revoked_at, created_by, created_at) FROM stdin;
\.


--
-- Data for Name: sys_permissions; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.sys_permissions (code, module, label, description, is_sensitive, created_at) FROM stdin;
dashboard:view	command_center	Lihat Dashboard	Akses ringkasan operasional sesuai data scope	f	2026-12-24 02:47:00.355165+07
board:view	command_center	Lihat Pool Board	Akses timeline jadwal kendaraan harian	f	2026-12-24 02:47:00.355165+07
board:kiosk	command_center	Akses Mode Kiosk	Akses layar monitor pos security read-only	f	2026-12-24 02:47:00.355165+07
map:view	command_center	Lihat Live Fleet Map	Akses lokasi GPS dan peringatan geofence	f	2026-12-24 02:47:00.355165+07
booking:view	booking	Lihat Bookings	Lihat daftar dan detail pengajuan booking	f	2026-12-24 02:47:00.355165+07
booking:create	booking	Buat Booking	Ajukan peminjaman kendaraan self-service	f	2026-12-24 02:47:00.355165+07
booking:create_on_behalf	booking	Booking On-Behalf	Ajukan booking atas nama karyawan lain atau direktur	f	2026-12-24 02:47:00.355165+07
booking:approve	booking	Approve / Reject Booking	Setujui atau tolak tahap approval sesuai tim/Plt	f	2026-12-24 02:47:00.355165+07
booking:dispatch	booking	Dispatch Unit & Supir	Tetapkan atau ubah unit kendaraan dan supir oleh GA	f	2026-12-24 02:47:00.355165+07
booking:swap_vehicle	booking	Swap Unit Kendaraan	Tukar unit pada booking aktif dengan alasan wajib	f	2026-12-24 02:47:00.355165+07
booking:cancel	booking	Batalkan Booking	Batalkan pengajuan booking dengan alasan wajib	f	2026-12-24 02:47:00.355165+07
booking:override	booking	Override & Emergency	Break-glass approval darurat dan bypass tahap user lain	t	2026-12-24 02:47:00.355165+07
handover:view	handover	Lihat Antrean Serah Terima	Lihat daftar tiket Check-Out dan Check-In QR	f	2026-12-24 02:47:00.355165+07
handover:execute	handover	Eksekusi Check-Out/In QR	Proses serah terima kendaraan, checklist dinamis, dan foto	f	2026-12-24 02:47:00.355165+07
driver:view	driver	Lihat Jadwal Supir	Lihat status SHIFT, LEAVE, dan ketersediaan supir	f	2026-12-24 02:47:00.355165+07
driver:manage	driver	Kelola Supir & Jadwal	Ubah penempatan pool dan jadwal manual supir	f	2026-12-24 02:47:00.355165+07
fleet:view	fleet	Lihat Armada & Aset	Lihat daftar kendaraan, dokumen, ban, equipment, dan garansi	f	2026-12-24 02:47:00.355165+07
fleet:manage	fleet	Kelola Armada & Aset	CRUD kendaraan, dokumen legal, ban, equipment, dan lifecycle	f	2026-12-24 02:47:00.355165+07
vendor:view	fleet	Lihat Vendor & Bengkel	Lihat direktori vendor rental dan bengkel rekanan	f	2026-12-24 02:47:00.355165+07
vendor:manage	fleet	Kelola Vendor & Bengkel	CRUD data vendor rental, kontrak, dan bengkel	f	2026-12-24 02:47:00.355165+07
issue:view	maintenance	Lihat Issue Triage	Lihat daftar temuan inspeksi, DTC, dan recall	f	2026-12-24 02:47:00.355165+07
issue:report	maintenance	Lapor Issue	Kirim laporan temuan kerusakan atau masalah unit	f	2026-12-24 02:47:00.355165+07
issue:manage	maintenance	Kelola & Konversi Issue	Triage issue dan gabungkan ke Work Order	f	2026-12-24 02:47:00.355165+07
maintenance:view	maintenance	Lihat Work Orders & PM	Lihat riwayat servis dan jadwal PM jatuh tempo	f	2026-12-24 02:47:00.355165+07
maintenance:manage	maintenance	Kelola Work Orders & PM	CRUD Work Order, line item jasa/part, stok part, dan PO	f	2026-12-24 02:47:00.355165+07
incident:view	maintenance	Lihat Insiden & E-TLE	Lihat laporan kecelakaan, mogok, kerusakan, dan tilang	f	2026-12-24 02:47:00.355165+07
incident:report	maintenance	Lapor Insiden	Kirim laporan insiden lapangan dari web atau mobile	f	2026-12-24 02:47:00.355165+07
incident:manage	maintenance	Kelola Insiden & E-TLE	Proses klaim, tindak lanjut, dan status tilang E-TLE	f	2026-12-24 02:47:00.355165+07
fuel:view	finance	Lihat BBM & Fleet Cards	Lihat saldo kartu E-Toll/BBM dan log pengisian	f	2026-12-24 02:47:00.355165+07
fuel:manage	finance	Input BBM & Kelola Kartu	Catat pengisian BBM dan kelola kartu inventaris	f	2026-12-24 02:47:00.355165+07
expense:view	finance	Lihat Biaya & TCO	Lihat rekap biaya operasional dan analitik TCO	f	2026-12-24 02:47:00.355165+07
expense:manage	finance	Input Biaya Operasional	Catat biaya tol, parkir, cuci, denda, dan biaya perjalanan	f	2026-12-24 02:47:00.355165+07
report:view	finance	Lihat Laporan	Akses laporan utilisasi, beban supir, dan analitik armada	f	2026-12-24 02:47:00.355165+07
master:view	master	Lihat Master Data	Lihat pool, karyawan, kebijakan tenant, checklist, dan referensi	f	2026-12-24 02:47:00.355165+07
master:manage	master	Kelola Master Data	CRUD pool, karyawan, kebijakan tenant, checklist, dan referensi	f	2026-12-24 02:47:00.355165+07
users:view	system	Lihat User, Scope & Plt	Lihat daftar user, scope akses, delegasi Plt, dan sesi	f	2026-12-24 02:47:00.355165+07
users:manage	system	Kelola User, Scope & Kiosk	Atur scope akses, revoke sesi, dan terbitkan token kiosk	t	2026-12-24 02:47:00.355165+07
delegation:manage_self	system	Kelola Delegasi Plt Sendiri	Atur pelaksana tugas approval untuk diri sendiri	f	2026-12-24 02:47:00.355165+07
rbac:manage	system	Kelola Role & Matriks RBAC	Buat custom role dan ubah pemetaan role-permission	t	2026-12-24 02:47:00.355165+07
integration:view	system	Lihat Integration Hub	Lihat status konektor HRIS, ERP, WA, GPS, dan SSO	f	2026-12-24 02:47:00.355165+07
integration:manage	system	Kelola Konektor Integrasi	Ubah konfigurasi, secret, dan mapping konektor integrasi	t	2026-12-24 02:47:00.355165+07
webhook:view	system	Lihat Webhooks & Log	Lihat daftar webhook dan log pengiriman	f	2026-12-24 02:47:00.355165+07
webhook:manage	system	Kelola Webhooks & Replay	Buat/ubah webhook, rotasi secret, dan replay delivery	t	2026-12-24 02:47:00.355165+07
custom_field:view	system	Lihat Custom Fields	Lihat definisi custom field dinamis	f	2026-12-24 02:47:00.355165+07
custom_field:manage	system	Kelola Custom Fields	Buat/ubah definisi custom field lintas modul	f	2026-12-24 02:47:00.355165+07
audit:view	audit	Lihat Audit Log	Lihat riwayat immutable aud_audit_logs sesuai scope	f	2026-12-24 02:47:00.355165+07
audit:export	audit	Ekspor Audit Log CSV	Unduh ekspor CSV aud_audit_logs untuk audit resmi	t	2026-12-24 02:47:00.355165+07
pii:view	audit	Akses Data PII KTP/SIM	Buka dokumen KTP/SIM supir eksternal (mencatat PII_VIEWED)	t	2026-12-24 02:47:00.355165+07
asset:view	asset	Lihat Asset Register (EAM)	Lihat daftar seluruh aset operasional lintas kategori & snapshot finansial ERP	f	2026-12-24 02:44:25.396533+07
asset:manage	asset	Kelola Asset Register (EAM)	Onboarding aset, ubah custodian/lokasi operasional, dan ajukan transfer/return/retire	f	2026-12-24 02:44:25.396533+07
opname:view	asset	Lihat Stock Opname Aset	Lihat sesi audit fisik dan daftar exception hasil scan QR	f	2026-12-24 02:44:25.396533+07
opname:execute	asset	Eksekusi Scan Opname QR	Lakukan scan QR opname fisik aset dari mobile/web beserta foto & GPS	f	2026-12-24 02:44:25.396533+07
erp_sync:view	system	Lihat Status Sync ERP	Pantau antrean outbox transaksi ke ERP (PR, Transfer, Return, Retire)	f	2026-12-24 02:44:25.396533+07
erp_sync:manage	system	Kelola & Replay Sync ERP	Trigger sinkronisasi manual ass_mstr/assbk_mstr dan replay outbox gagal	t	2026-12-24 02:44:25.396533+07
\.


--
-- Data for Name: sys_pools; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.sys_pools (id, tenant_id, code, name, address, location, radius_meters, is_active, created_at, updated_at) FROM stdin;
22222222-2222-2222-2222-222222222201	11111111-1111-1111-1111-111111111111	POOL-BDG-HQ	Pool Kantor Pusat Bandung	Jl. Soekarno Hatta, Bandung	0101000020E6100000EFC9C342ADE95A40A01A2FDD24C61BC0	150	t	2026-12-22 16:51:46.70173+07	2026-12-22 16:51:46.70173+07
22222222-2222-2222-2222-222222222202	11111111-1111-1111-1111-111111111111	POOL-BDG-WH	Pool Gudang & Operasional	Kawasan Gedebage, Bandung	0101000020E6100000B1506B9A77EC5A403B014D840DCF1BC0	200	f	2026-12-22 16:51:46.70173+07	2026-12-25 22:56:10.159335+07
\.


--
-- Data for Name: sys_reference_items; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.sys_reference_items (id, tenant_id, category, code, label, description, sort_order, is_system, is_active, metadata, created_at, updated_at) FROM stdin;
e5607456-fc84-4d00-95e1-f0798014d021	11111111-1111-1111-1111-111111111111	VEHICLE_CATEGORY	MPV	MPV / Mobil Keluarga	Kendaraan penumpang standar operasional (Avanza, Innova, Xpander, dll.)	10	t	t	{"is_ev": false, "requires_kir": false, "seat_capacity": 7, "checklist_profile": "PASSENGER_STD"}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
a3e4644d-e0e0-43d2-8eef-54f5a12c68fe	11111111-1111-1111-1111-111111111111	VEHICLE_CATEGORY	SUV	SUV / Medan Berat	Kendaraan sport utility untuk kunjungan proyek atau jalan non-aspal	20	t	t	{"is_ev": false, "requires_kir": false, "seat_capacity": 7, "checklist_profile": "PASSENGER_STD"}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
22274064-612c-4e67-9569-3c1f8d707cc0	11111111-1111-1111-1111-111111111111	VEHICLE_CATEGORY	SEDAN	Sedan / Direksi	Kendaraan eksekutif untuk operasional manajemen & tamu VIP	30	t	t	{"is_ev": false, "requires_kir": false, "seat_capacity": 5, "checklist_profile": "PASSENGER_STD"}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
f45f1a18-ed3b-4116-8be4-90140321ed41	11111111-1111-1111-1111-111111111111	VEHICLE_CATEGORY	MINIBUS	Minibus / Commuter	Kendaraan rombongan kapasitas besar (HiAce, Elf, dll.)	40	t	t	{"is_ev": false, "requires_kir": true, "seat_capacity": 15, "checklist_profile": "COMMERCIAL_PASSENGER"}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
9660ba99-00f6-4b39-88a6-66fdcd24948c	11111111-1111-1111-1111-111111111111	VEHICLE_CATEGORY	PICKUP	Pick-Up / Bak Terbuka	Kendaraan angkut barang operasional jarak dekat/menengah	50	t	t	{"is_ev": false, "requires_kir": true, "seat_capacity": 3, "checklist_profile": "CARGO_UTILITY"}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
60d18c3d-82b7-403a-92a3-b45a8bf3f24b	11111111-1111-1111-1111-111111111111	VEHICLE_CATEGORY	BOX_TRUCK	Mobil Box / Engkel	Kendaraan logistik tertutup untuk distribusi produk & inventaris	60	t	t	{"is_ev": false, "requires_kir": true, "seat_capacity": 3, "checklist_profile": "CARGO_BOX"}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
99699ba7-fde7-4e88-a94b-9f679e8a2e8d	11111111-1111-1111-1111-111111111111	VEHICLE_CATEGORY	MOTORCYCLE	Sepeda Motor Operasional	Kendaraan roda dua untuk kurir dokumen dan mobilitas cepat dalam kota	70	t	t	{"is_ev": false, "requires_kir": false, "seat_capacity": 2, "checklist_profile": "TWO_WHEELER"}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
6186874c-9f3e-405f-b193-63ce0aa38ac1	11111111-1111-1111-1111-111111111111	VEHICLE_CATEGORY	EV_PASSENGER	Mobil Listrik (EV)	Kendaraan penumpang berbasis baterai (wajib cek kabel charger & SoC)	80	t	t	{"is_ev": true, "requires_kir": false, "seat_capacity": 5, "checklist_profile": "EV_PASSENGER"}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
676783c9-73ca-421d-9bf0-be0bca02da49	11111111-1111-1111-1111-111111111111	VEHICLE_CATEGORY	EV_COMMERCIAL	Kendaraan Niaga Listrik (EV)	Kendaraan logistik/niaga berbasis baterai	90	t	t	{"is_ev": true, "requires_kir": true, "seat_capacity": 2, "checklist_profile": "EV_CARGO"}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
b5b616fe-545f-4e45-b3b3-c707966c6392	11111111-1111-1111-1111-111111111111	EXPENSE_TYPE	FUEL	Pengisian BBM / EV Charging	Biaya pengisian bahan bakar minyak atau stasiun pengisian daya listrik	10	t	t	{"requires_receipt": true, "requires_odometer": true, "supports_fleet_card": true, "chargeable_to_cost_center": true}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
992dc29c-4dbb-470a-8b20-d4efdaf6f07b	11111111-1111-1111-1111-111111111111	EXPENSE_TYPE	TOLL	Tarif Tol / Top-Up E-Toll	Biaya jalan tol termasuk pengisian saldo kartu e-toll inventaris	20	t	t	{"requires_receipt": true, "requires_odometer": false, "supports_fleet_card": true, "chargeable_to_cost_center": true}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
fd3a9261-8707-41fa-a155-28038d5766d7	11111111-1111-1111-1111-111111111111	EXPENSE_TYPE	PARKING	Parkir Operasional	Biaya parkir harian di lokasi kunjungan, bandara, atau gedung	30	t	t	{"requires_receipt": true, "requires_odometer": false, "supports_fleet_card": true, "chargeable_to_cost_center": true}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
eb4e50a7-9662-4910-a6fa-aa5205c9bf5b	11111111-1111-1111-1111-111111111111	EXPENSE_TYPE	OVERNIGHT_PARKING	Parkir Inap / Pengamanan	Biaya parkir menginap saat perjalanan dinas luar kota	40	t	t	{"requires_receipt": true, "requires_odometer": false, "supports_fleet_card": false, "chargeable_to_cost_center": true}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
cebf85d1-5041-42a2-ab86-f7e502dff7dc	11111111-1111-1111-1111-111111111111	EXPENSE_TYPE	CAR_WASH	Cuci Kendaraan & Kebersihan	Biaya pencucian bodi dan pembersihan interior kendaraan	50	t	t	{"requires_receipt": true, "requires_odometer": false, "supports_fleet_card": false, "chargeable_to_cost_center": true}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
8da1c75b-da6c-48cb-bd59-a24b800baa59	11111111-1111-1111-1111-111111111111	EXPENSE_TYPE	TIRE_PATCH	Tambal Ban / Isi Nitrogen	Biaya penanganan darurat ban bocor atau pengisian tekanan ban di jalan	60	t	t	{"requires_receipt": true, "requires_odometer": true, "supports_fleet_card": false, "chargeable_to_cost_center": true}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
c337eed8-3277-4caa-b606-e0a0d21b2a3a	11111111-1111-1111-1111-111111111111	EXPENSE_TYPE	DRIVER_ALLOWANCE	Uang Jalan / Makan Supir	Biaya konsumsi atau uang saku operasional supir untuk tugas luar kota	70	t	t	{"requires_receipt": false, "requires_odometer": false, "supports_fleet_card": false, "chargeable_to_cost_center": true}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
7d63b453-5ffd-4816-9265-f2162bf2fd5b	11111111-1111-1111-1111-111111111111	EXPENSE_TYPE	MISC_OPERATIONAL	Biaya Operasional Lainnya	Pengeluaran insidental di lapangan (ferry, retribusi kawasan, dll.)	80	t	t	{"requires_receipt": true, "requires_odometer": false, "supports_fleet_card": false, "chargeable_to_cost_center": true}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
57bc9ae9-5559-4e5c-9d8a-8c34e29bc138	11111111-1111-1111-1111-111111111111	LEGAL_DOC_TYPE	STNK_ANNUAL	Pajak STNK Tahunan	Pengesahan dan pembayaran pajak kendaraan bermotor (PKB) tahunan	10	t	t	{"applies_to": ["OWNED", "RENTED"], "reminder_days_before": [30, 14, 7], "renewal_cycle_months": 12}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
138a6e64-5837-427d-8193-daae413c6052	11111111-1111-1111-1111-111111111111	LEGAL_DOC_TYPE	STNK_5YEAR	Ganti Plat / STNK 5 Tahunan	Perpanjangan STNK dan penggantian TNKB (plat nomor) setiap 5 tahun	20	t	t	{"applies_to": ["OWNED", "RENTED"], "reminder_days_before": [60, 30, 7], "renewal_cycle_months": 60}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
b72aaab7-422a-4c6d-b953-9316173f623c	11111111-1111-1111-1111-111111111111	LEGAL_DOC_TYPE	KIR	Uji Berkala Kendaraan (KIR)	Sertifikat uji kelayakan kendaraan niaga/angkutan setiap 6 bulan	30	t	t	{"applies_to": ["OWNED", "RENTED"], "commercial_only": true, "reminder_days_before": [30, 14, 7], "renewal_cycle_months": 6}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
33cd50e5-da28-4708-916e-10d1c6c5e425	11111111-1111-1111-1111-111111111111	LEGAL_DOC_TYPE	INSURANCE_ALL_RISK	Asuransi Comprehensive (All-Risk)	Polis asuransi pertanggungan menyeluruh termasuk perluasan pihak ketiga	40	t	t	{"applies_to": ["OWNED", "RENTED"], "reminder_days_before": [30, 14, 7], "renewal_cycle_months": 12}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
a2e0e7fd-c3c2-4a25-a27a-3508dc41c16e	11111111-1111-1111-1111-111111111111	LEGAL_DOC_TYPE	INSURANCE_TLO	Asuransi Total Loss Only (TLO)	Polis asuransi untuk kehilangan atau kerusakan di atas 75 persen	50	t	t	{"applies_to": ["OWNED", "RENTED"], "reminder_days_before": [30, 14, 7], "renewal_cycle_months": 12}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
46e3a7e6-ae5f-4239-89d5-872faeefca4a	11111111-1111-1111-1111-111111111111	LEGAL_DOC_TYPE	RENTAL_CONTRACT	Kontrak / PO Sewa Vendor	Dokumen perjanjian sewa kendaraan rental beserta batas kuota KM	60	t	t	{"applies_to": ["RENTED"], "auto_lock_on_expiry": true, "reminder_days_before": [45, 30, 7], "renewal_cycle_months": 12}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
88a956fc-60ee-4516-8dc8-252df0457348	11111111-1111-1111-1111-111111111111	LEGAL_DOC_TYPE	BRANDING_TAX	Izin / Pajak Reklame Branding Mobil	Izin penempelan stiker atau branding perusahaan pada bodi kendaraan	70	f	t	{"applies_to": ["OWNED", "RENTED"], "reminder_days_before": [30, 7], "renewal_cycle_months": 12}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
1bc0cff2-320d-41b2-9d7c-27b018d1c38e	11111111-1111-1111-1111-111111111111	OVERRIDE_REASON	EXECUTIVE_URGENT	Kebutuhan Mendesak Direksi / Pimpinan	Pengalihan prioritas unit untuk agenda strategis pimpinan yang mendadak	10	t	t	{"severity": "HIGH", "requires_audit_note": true, "notify_affected_user": true}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
eb550130-fa5f-484e-b359-d655566a5e40	11111111-1111-1111-1111-111111111111	OVERRIDE_REASON	VEHICLE_BREAKDOWN	Unit Utama Mogok / Tidak Layak Jalan	Penggantian unit karena kerusakan teknis mendadak atau temuan inspeksi kritis	20	t	t	{"severity": "HIGH", "requires_audit_note": true, "notify_affected_user": true}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
a42a614d-a6b0-48fb-9e19-9a0342814990	11111111-1111-1111-1111-111111111111	OVERRIDE_REASON	PREVIOUS_TRIP_OVERDUE	Peminjam Sebelumnya Terlambat Kembali	Relokasi ke unit setara karena kendaraan sebelumnya masih berstatus overdue	30	t	t	{"severity": "MEDIUM", "requires_audit_note": true, "notify_affected_user": true}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
683127d1-2486-4e58-b771-6c28fd162be0	11111111-1111-1111-1111-111111111111	OVERRIDE_REASON	EMERGENCY_LOGISTICS	Operasional / Pengiriman Darurat	Kebutuhan darurat operasional lapangan atau distribusi mendesak	40	t	t	{"severity": "HIGH", "requires_audit_note": true, "notify_affected_user": true}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
65d4a0a7-d357-48ef-9904-58ecf72f92d2	11111111-1111-1111-1111-111111111111	OVERRIDE_REASON	VENDOR_REPLACEMENT	Penukaran Unit Pengganti Rental Vendor	Unit rental diganti sementara oleh vendor saat servis atau klaim garansi	50	t	t	{"severity": "LOW", "requires_audit_note": true, "notify_affected_user": true}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
4615a344-025a-4010-b8a2-27904b27f6c0	11111111-1111-1111-1111-111111111111	OVERRIDE_REASON	SAFETY_EMERGENCY	Keadaan Darurat Medis / Keselamatan	Penggunaan instan (break-glass) untuk situasi darurat kesehatan atau keamanan	60	t	t	{"severity": "CRITICAL", "notify_super_admin": true, "requires_audit_note": true, "notify_affected_user": true}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
836cd29d-c978-4846-bc2f-952c5028c4a5	11111111-1111-1111-1111-111111111111	OVERRIDE_REASON	CAPACITY_OPTIMIZATION	Optimasi Kapasitas / Efisiensi Pool	Penyesuaian tipe kendaraan agar kapasitas penumpang/barang lebih sesuai	70	f	t	{"severity": "LOW", "requires_audit_note": true, "notify_affected_user": true}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
e0425cd1-8fb4-42d3-8f47-2213c1c5b3a8	11111111-1111-1111-1111-111111111111	ISSUE_CATEGORY	BRAKE_SYSTEM	Sistem Pengereman	Kampas rem tipis, rem berbunyi/blong, minyak rem bocor, atau rem parkir lemah	10	t	t	{"default_priority": "CRITICAL", "warranty_component": "BRAKE", "auto_unsafe_to_drive": true}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
63104f65-17d6-46ce-86e5-402ff1b98fb1	11111111-1111-1111-1111-111111111111	ISSUE_CATEGORY	ENGINE_TRANSMISSION	Mesin & Transmisi	Mesin overheat, kebocoran oli, perpindahan gigi kasar, atau indikator check engine menyala	20	t	t	{"default_priority": "HIGH", "warranty_component": "POWERTRAIN", "auto_unsafe_to_drive": true}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
636b2654-369b-44dc-89f6-9c8ceae5800b	11111111-1111-1111-1111-111111111111	ISSUE_CATEGORY	STEERING_SUSPENSION	Kemudi & Kaki-Kaki	Setir berat/bergetar, bunyi kaki-kaki, shockbreaker bocor, atau spooring miring	30	t	t	{"default_priority": "HIGH", "warranty_component": "SUSPENSION", "auto_unsafe_to_drive": false}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
b356c3e0-1662-4027-ac48-9dd303ea47fc	11111111-1111-1111-1111-111111111111	ISSUE_CATEGORY	TIRE_WHEEL	Ban & Velg	Ban gundul/benjol, tekanan kurang, bocor halus, atau ban cadangan tidak siap pakai	40	t	t	{"default_priority": "HIGH", "warranty_component": "TIRE", "auto_unsafe_to_drive": false}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
b7ae9b31-9859-4981-a417-07e7fe0b57f3	11111111-1111-1111-1111-111111111111	ISSUE_CATEGORY	ELECTRICAL_BATTERY	Kelistrikan & Aki / Baterai EV	Aki lemah/soak, alternator bermasalah, power window macet, atau kendala charging EV	50	t	t	{"default_priority": "HIGH", "warranty_component": "BATTERY", "auto_unsafe_to_drive": false}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
bc0a1177-6943-42f2-8d44-a73f62822ff0	11111111-1111-1111-1111-111111111111	ISSUE_CATEGORY	LIGHTS_SIGNALS	Lampu & Klakson	Lampu utama, lampu rem, lampu sein, hazard, atau klakson mati/redup	60	t	t	{"default_priority": "MEDIUM", "warranty_component": "ELECTRICAL", "auto_unsafe_to_drive": false}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
74de7e60-2d2d-4e51-9fd5-497a76a34e80	11111111-1111-1111-1111-111111111111	ISSUE_CATEGORY	AC_COOLING	AC & Pendingin Kabin	AC kurang dingin, bau tidak sedap, blower bising, atau kebocoran freon	70	t	t	{"default_priority": "MEDIUM", "warranty_component": "AC", "auto_unsafe_to_drive": false}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
eb25df11-7976-40d0-8429-b51e6ddffae1	11111111-1111-1111-1111-111111111111	ISSUE_CATEGORY	BODY_GLASS	Bodi, Kaca & Wiper	Baret/penyok baru, kaca retak, spion rusak, atau karet wiper getas	80	t	t	{"default_priority": "LOW", "warranty_component": "BODY", "auto_unsafe_to_drive": false}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
3e7edf20-42f8-450d-bde4-739503bdb904	11111111-1111-1111-1111-111111111111	ISSUE_CATEGORY	CABIN_INTERIOR	Interior & Kebersihan Kabin	Jok rusak, seatbelt macet, karpet basah, atau kabin kotor/berbau	90	t	t	{"default_priority": "LOW", "warranty_component": "INTERIOR", "auto_unsafe_to_drive": false}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
53cb2517-8eba-46d8-970c-3f3216e83a8b	11111111-1111-1111-1111-111111111111	ISSUE_CATEGORY	SAFETY_EQUIPMENT	Perlengkapan Keselamatan & Tools	APAR kedaluwarsa/kosong, dongkrak hilang, segitiga pengaman atau P3K tidak lengkap	100	t	t	{"default_priority": "MEDIUM", "warranty_component": "EQUIPMENT", "auto_unsafe_to_drive": false}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
5b68cdfb-98bc-43da-8c4d-ec2ea972e1cf	11111111-1111-1111-1111-111111111111	ISSUE_CATEGORY	OBD_DTC_FAULT	Kode Error Telematika (OBD-II DTC)	Temuan otomatis dari integrasi GPS/telematika pembacaan ECU kendaraan	110	t	t	{"default_priority": "HIGH", "warranty_component": "ENGINE", "auto_unsafe_to_drive": false}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
35f169b2-95c5-4e4a-b03a-8e8bbfe7570d	11111111-1111-1111-1111-111111111111	ISSUE_CATEGORY	SAFETY_RECALL	Buletin Recall Pabrikan	Penarikan perbaikan resmi dari ATPM/pabrikan berdasarkan model & nomor rangka	120	t	t	{"default_priority": "CRITICAL", "warranty_component": "VEHICLE", "auto_unsafe_to_drive": false}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
bbea2752-19b2-484b-8f76-029cce1baf1a	11111111-1111-1111-1111-111111111111	FUEL_TYPE	PERTALITE	Bensin RON 90 (Pertalite)	Bahan bakar bensin standar RON 90	10	t	t	{"unit": "LITER", "grade": "RON_90", "is_electric": false, "normal_km_per_unit_max": 22, "normal_km_per_unit_min": 6}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
0b91d115-a110-4245-bb40-91f7ecef927c	11111111-1111-1111-1111-111111111111	FUEL_TYPE	PERTAMAX	Bensin RON 92 (Pertamax / Setara)	Bahan bakar bensin non-subsidi RON 92 (Pertamax, Shell Super, BP 92)	20	t	t	{"unit": "LITER", "grade": "RON_92", "is_electric": false, "normal_km_per_unit_max": 24, "normal_km_per_unit_min": 7}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
275839a0-8cfe-41db-b30c-dbed7ce9d445	11111111-1111-1111-1111-111111111111	FUEL_TYPE	PERTAMAX_TURBO	Bensin RON 95/98 (Pertamax Green/Turbo)	Bahan bakar bensin oktan tinggi untuk mesin kompresi tinggi	30	t	t	{"unit": "LITER", "grade": "RON_98", "is_electric": false, "normal_km_per_unit_max": 22, "normal_km_per_unit_min": 6}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
70768e54-bbff-42cf-8899-1761b0b0e8ea	11111111-1111-1111-1111-111111111111	FUEL_TYPE	BIOSOLAR	Solar CN 48 (Biosolar)	Bahan bakar diesel standar CN 48 untuk kendaraan niaga tertentu	40	t	t	{"unit": "LITER", "grade": "CN_48", "is_electric": false, "normal_km_per_unit_max": 18, "normal_km_per_unit_min": 5}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
bff16897-0d34-4da3-94c3-136100ba86d2	11111111-1111-1111-1111-111111111111	FUEL_TYPE	DEXLITE	Diesel CN 51 (Dexlite)	Bahan bakar diesel non-subsidi CN 51 untuk MPV/SUV & niaga modern	50	t	t	{"unit": "LITER", "grade": "CN_51", "is_electric": false, "normal_km_per_unit_max": 20, "normal_km_per_unit_min": 6}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
a74b0318-2b0d-49f6-a33a-237dbbc5937c	11111111-1111-1111-1111-111111111111	FUEL_TYPE	PERTAMINA_DEX	Diesel CN 53 (Pertamina Dex / V-Power Diesel)	Bahan bakar diesel sulfur rendah Euro 4 untuk mesin common-rail	60	t	t	{"unit": "LITER", "grade": "CN_53", "is_electric": false, "normal_km_per_unit_max": 20, "normal_km_per_unit_min": 7}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
499375a4-dcd4-4930-8812-dd63f479b1cf	11111111-1111-1111-1111-111111111111	FUEL_TYPE	EV_AC_CHARGING	Listrik EV — AC Charging (Pool / SPKLU)	Pengisian daya arus bolak-balik (AC) standar di pool kantor atau SPKLU	70	t	t	{"unit": "KWH", "grade": "AC", "is_electric": true, "normal_km_per_unit_max": 10, "normal_km_per_unit_min": 4}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
d9c25dff-2a47-4d83-8c82-b4325bde10ee	11111111-1111-1111-1111-111111111111	FUEL_TYPE	EV_DC_FAST	Listrik EV — DC Fast Charging (SPKLU)	Pengisian daya cepat arus searah (DC) di SPKLU publik/rest area	80	t	t	{"unit": "KWH", "grade": "DC_FAST", "is_electric": true, "normal_km_per_unit_max": 10, "normal_km_per_unit_min": 4}	2026-12-23 01:41:40.664925+07	2026-12-23 01:47:15.026258+07
\.


--
-- Data for Name: sys_role_permissions; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.sys_role_permissions (id, tenant_id, role_id, permission_code, created_at) FROM stdin;
868d47d5-352a-4857-84ae-9590f4f5833a	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	dashboard:view	2026-12-24 02:47:00.355165+07
be0c0d6e-df02-4702-b35a-052e7b13a851	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	board:view	2026-12-24 02:47:00.355165+07
223f974e-7dbd-4347-8326-f2feed89d99e	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	board:kiosk	2026-12-24 02:47:00.355165+07
83c9a1d4-9437-40d1-a5e1-d55bb0fdb9dd	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	map:view	2026-12-24 02:47:00.355165+07
36e8ee58-1087-4323-9f58-b28793f66602	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	booking:view	2026-12-24 02:47:00.355165+07
dc7a72a6-ae8e-4395-9544-b39e5f526465	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	booking:create	2026-12-24 02:47:00.355165+07
409ada0e-7667-48c9-941f-f2121c7f5d41	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	booking:create_on_behalf	2026-12-24 02:47:00.355165+07
de66924d-688b-47f9-9869-063f7f244720	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	booking:approve	2026-12-24 02:47:00.355165+07
ab2ba036-a04e-418b-9233-b77b81bf1186	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	booking:dispatch	2026-12-24 02:47:00.355165+07
3c27884a-4672-493b-81c8-6f77437378de	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	booking:swap_vehicle	2026-12-24 02:47:00.355165+07
19327ed7-d1ba-43e8-813f-0a4ac4d5ca51	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	booking:cancel	2026-12-24 02:47:00.355165+07
9e344338-4df7-41e2-95c1-ab2ba0a80f5d	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	booking:override	2026-12-24 02:47:00.355165+07
81f35779-7a21-44a1-9243-9571d89e8a44	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	handover:view	2026-12-24 02:47:00.355165+07
1a9e1716-332d-428c-9518-858dbbe18c22	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	handover:execute	2026-12-24 02:47:00.355165+07
2909c725-0cbc-4c06-9c5b-afec7cadf2bd	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	driver:view	2026-12-24 02:47:00.355165+07
ef268809-f78b-43a6-b726-3c7bcfdbf750	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	driver:manage	2026-12-24 02:47:00.355165+07
03ca4fc4-58a6-48cf-a8b7-765ae14bd9a5	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	fleet:view	2026-12-24 02:47:00.355165+07
79b047dd-e63a-4f55-84fc-adc600f4bed5	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	fleet:manage	2026-12-24 02:47:00.355165+07
049e1e07-3cfe-4211-9e1e-3475a91f0e8b	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	vendor:view	2026-12-24 02:47:00.355165+07
df9ea0e1-bc1b-4571-bf7a-84237f6bea48	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	vendor:manage	2026-12-24 02:47:00.355165+07
466ed89d-ddf0-4eee-bd73-0ad691174ff7	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	issue:view	2026-12-24 02:47:00.355165+07
19c9d2f6-9287-4a92-9997-48a3c8ae719e	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	issue:report	2026-12-24 02:47:00.355165+07
a25505dc-aef7-4148-ae1f-f233e6b3ecb1	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	issue:manage	2026-12-24 02:47:00.355165+07
a392cd10-614f-463f-8409-447df188096c	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	maintenance:view	2026-12-24 02:47:00.355165+07
01de07cd-466c-4ae5-a128-b3261c30406f	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	maintenance:manage	2026-12-24 02:47:00.355165+07
e860dfe4-ebd5-4718-8d98-3c92bd01dceb	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	incident:view	2026-12-24 02:47:00.355165+07
dc82036c-2e66-485f-989d-0edba6b1b342	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	incident:report	2026-12-24 02:47:00.355165+07
de3ecf0e-4ebb-468e-82eb-4bfce34630fc	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	incident:manage	2026-12-24 02:47:00.355165+07
a2f948e0-d8ab-4a2e-9f69-0635c3585deb	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	fuel:view	2026-12-24 02:47:00.355165+07
f2a33657-fcd7-4a32-a99b-e9629f17a961	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	fuel:manage	2026-12-24 02:47:00.355165+07
2ba8613a-8f54-4c06-b013-dcde7f104cf5	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	expense:view	2026-12-24 02:47:00.355165+07
bda64cf1-dfa6-4cfc-ba8c-88b6bfaa4494	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	expense:manage	2026-12-24 02:47:00.355165+07
55829816-2131-48ce-a5a8-aa36791f5714	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	report:view	2026-12-24 02:47:00.355165+07
9aa36457-d917-4908-9b21-899ca2b53a15	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	master:view	2026-12-24 02:47:00.355165+07
ec903baf-32a1-4305-a707-858ac08a40e0	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	master:manage	2026-12-24 02:47:00.355165+07
78374bb1-b91c-43d2-bfb9-d02e019d21bf	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	users:view	2026-12-24 02:47:00.355165+07
c5cb4662-8e03-453e-915a-5d1d6b260fc2	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	users:manage	2026-12-24 02:47:00.355165+07
d1c28833-6077-4444-8ffe-9e8b9fe785ee	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	delegation:manage_self	2026-12-24 02:47:00.355165+07
09fb3512-b803-420d-a37d-a57652e6258f	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	rbac:manage	2026-12-24 02:47:00.355165+07
ee529613-5f8c-47b3-a0bf-178f182b9b2d	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	integration:view	2026-12-24 02:47:00.355165+07
d3e049e3-a7eb-42de-b997-df9f6eaad816	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	integration:manage	2026-12-24 02:47:00.355165+07
52e70cff-d9f8-45e8-9109-669c181a513c	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	webhook:view	2026-12-24 02:47:00.355165+07
33b561f6-70ae-45cd-90ef-a70dda66883f	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	webhook:manage	2026-12-24 02:47:00.355165+07
6216e4f2-edc5-4903-9d4d-491c74c91b50	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	custom_field:view	2026-12-24 02:47:00.355165+07
ce40548a-391d-491f-9ce9-4583fed49ca7	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	custom_field:manage	2026-12-24 02:47:00.355165+07
8e66196f-08d0-483a-9269-fc2c27566508	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	audit:view	2026-12-24 02:47:00.355165+07
ec3bef2e-6c76-480b-a74e-4b12b43bb90d	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	audit:export	2026-12-24 02:47:00.355165+07
abce4163-264f-4a8a-bd50-0ca56dc823e2	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	pii:view	2026-12-24 02:47:00.355165+07
5070af3d-bd49-456a-b8b9-4671fa453bc5	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	asset:view	2026-12-24 02:47:00.355165+07
ff08f4d3-1832-45a8-b4da-3c96c52784c0	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	asset:manage	2026-12-24 02:47:00.355165+07
ba0b565d-4a6e-400b-8b07-7dc7a3e3f3fd	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	opname:view	2026-12-24 02:47:00.355165+07
a507d036-2170-46c2-8eed-2b4bdcc4e35c	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	opname:execute	2026-12-24 02:47:00.355165+07
8e466f75-4901-4984-804e-ed76641a96e9	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	erp_sync:view	2026-12-24 02:47:00.355165+07
6cdc69f2-fe30-4082-af4e-ad24fa9f4e01	11111111-1111-1111-1111-111111111111	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	erp_sync:manage	2026-12-24 02:47:00.355165+07
24318576-3f3a-45b1-95a3-c7621780dbe3	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	dashboard:view	2026-12-24 02:47:00.355165+07
9b83c444-389a-4086-a34b-550783815510	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	board:view	2026-12-24 02:47:00.355165+07
0142ff02-2ca0-4149-b2bf-c5031eb6fc09	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	board:kiosk	2026-12-24 02:47:00.355165+07
aad99f27-0296-4956-9b2d-43a3994e710b	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	map:view	2026-12-24 02:47:00.355165+07
c76e59fa-1425-4afd-9034-717776707be1	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	booking:view	2026-12-24 02:47:00.355165+07
0f977b94-ea75-4c16-8479-707944d1638d	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	booking:create	2026-12-24 02:47:00.355165+07
fa0d1e0e-03f6-4d4c-b5a6-69ddfe2728ab	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	booking:create_on_behalf	2026-12-24 02:47:00.355165+07
b399978d-9a5f-4a80-b71c-62e0fa09e81d	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	booking:approve	2026-12-24 02:47:00.355165+07
62b4dcf3-be0a-4d37-9c0d-46df6b4ff550	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	booking:dispatch	2026-12-24 02:47:00.355165+07
f1ce3eae-04db-48ce-a065-974ce0dedd7f	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	booking:swap_vehicle	2026-12-24 02:47:00.355165+07
64197d38-a8e5-4511-8f9d-21fa8b697cc4	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	booking:cancel	2026-12-24 02:47:00.355165+07
00aafbf7-a15d-4d74-b307-39156510084b	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	booking:override	2026-12-24 02:47:00.355165+07
bae877b8-94f2-4c5c-b339-8319d7e8b547	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	handover:view	2026-12-24 02:47:00.355165+07
690d2c81-e6a5-42b2-8cb3-d6501f9647a9	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	handover:execute	2026-12-24 02:47:00.355165+07
a466221e-e476-4a43-8084-e85139a99559	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	driver:view	2026-12-24 02:47:00.355165+07
fde9b10a-0139-4a77-a584-fefe0a2710cb	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	driver:manage	2026-12-24 02:47:00.355165+07
1b7d8bcb-caec-4d5b-8851-d87cf6511b86	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	fleet:view	2026-12-24 02:47:00.355165+07
45c72def-dac5-4dfd-804a-0cb75b2b6556	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	fleet:manage	2026-12-24 02:47:00.355165+07
d265546c-0049-478b-93d0-7cc1622edfa3	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	vendor:view	2026-12-24 02:47:00.355165+07
66c90107-ea06-403c-903d-b32df736ba90	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	vendor:manage	2026-12-24 02:47:00.355165+07
e2020ce5-9be4-4cdf-9ded-fc0dcbd17353	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	issue:view	2026-12-24 02:47:00.355165+07
7ac97798-1389-4231-a676-6e95e2741b3e	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	issue:report	2026-12-24 02:47:00.355165+07
2fe350d3-55df-45d4-8b6c-53c574879108	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	issue:manage	2026-12-24 02:47:00.355165+07
0154b5f7-6ef8-4cb1-bd8f-78a67079762f	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	maintenance:view	2026-12-24 02:47:00.355165+07
b6598304-f050-4bc4-bdc0-2c192a4f5c21	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	maintenance:manage	2026-12-24 02:47:00.355165+07
b0181ed9-8362-46dd-9fc9-c10623a1a44f	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	incident:view	2026-12-24 02:47:00.355165+07
af792f8b-4654-4c6e-a27d-4b6b152d9570	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	incident:report	2026-12-24 02:47:00.355165+07
635407c7-56af-47a5-9cab-a36e34997877	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	incident:manage	2026-12-24 02:47:00.355165+07
aafbf131-a88a-4451-a621-e8afc947f479	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	fuel:view	2026-12-24 02:47:00.355165+07
532dc64f-429b-4d58-aba2-1ce71ea785b7	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	fuel:manage	2026-12-24 02:47:00.355165+07
bd479fb0-65ed-4d25-8526-7a73ac546e70	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	expense:view	2026-12-24 02:47:00.355165+07
cba090b9-461b-423c-96c2-f77bda4af93b	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	expense:manage	2026-12-24 02:47:00.355165+07
714d28fe-b4bf-4c9f-9d62-c3844cc5991d	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	report:view	2026-12-24 02:47:00.355165+07
723ac379-67de-4fba-a4e5-2cdcfdd8b793	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	master:view	2026-12-24 02:47:00.355165+07
6d1b714c-b918-4149-a3a6-01028fe9076e	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	master:manage	2026-12-24 02:47:00.355165+07
fc260d1d-cc16-4c6b-97ce-164477bd2f4f	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	users:view	2026-12-24 02:47:00.355165+07
e2301a4c-8e76-47c5-ad39-9cf50541fb5d	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	users:manage	2026-12-24 02:47:00.355165+07
e1e6dfae-59fe-48ba-9c23-8160066ba051	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	delegation:manage_self	2026-12-24 02:47:00.355165+07
144357e3-7536-40d7-a1f2-1b8172219c5a	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	integration:view	2026-12-24 02:47:00.355165+07
766d7936-c2b0-4db9-8aef-6f531da49277	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	webhook:view	2026-12-24 02:47:00.355165+07
f3b5f226-f937-488f-8eb3-151b1ed4edbe	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	custom_field:view	2026-12-24 02:47:00.355165+07
26deb0ed-54c6-4ba4-b0d1-36fd1abc86b6	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	audit:view	2026-12-24 02:47:00.355165+07
66f38371-736a-4466-bf25-96cd931eabd5	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	pii:view	2026-12-24 02:47:00.355165+07
891227ea-570e-4e24-a2e7-de3e5859366f	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	asset:view	2026-12-24 02:47:00.355165+07
696a6aca-1e4b-4221-ab4e-d50cdbcb4d60	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	asset:manage	2026-12-24 02:47:00.355165+07
36cbe662-3b93-44bc-915a-263631b4d29b	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	opname:view	2026-12-24 02:47:00.355165+07
ae648ade-a361-4471-ba5d-54aa69629313	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	opname:execute	2026-12-24 02:47:00.355165+07
7c36c6dd-adad-4be3-9243-69e01e470626	11111111-1111-1111-1111-111111111111	0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	erp_sync:view	2026-12-24 02:47:00.355165+07
9afac4db-2e6e-4402-87f0-5a85ff229982	11111111-1111-1111-1111-111111111111	faeabdd1-bc57-4f64-9b1f-275cdd5d6b08	dashboard:view	2026-12-24 02:47:00.355165+07
e11b6e9e-e2a4-40f6-ab15-0c233ccc263c	11111111-1111-1111-1111-111111111111	faeabdd1-bc57-4f64-9b1f-275cdd5d6b08	board:view	2026-12-24 02:47:00.355165+07
1b764b11-ad0d-4bf9-9d97-121d06a6b09b	11111111-1111-1111-1111-111111111111	faeabdd1-bc57-4f64-9b1f-275cdd5d6b08	map:view	2026-12-24 02:47:00.355165+07
eb069f22-07c8-44d4-8e36-daa2ebec8395	11111111-1111-1111-1111-111111111111	faeabdd1-bc57-4f64-9b1f-275cdd5d6b08	booking:view	2026-12-24 02:47:00.355165+07
72f054a2-494b-4789-8e89-c4d090eabafb	11111111-1111-1111-1111-111111111111	faeabdd1-bc57-4f64-9b1f-275cdd5d6b08	booking:create	2026-12-24 02:47:00.355165+07
85c583ea-4e86-4f44-9c2e-c8efe78627b6	11111111-1111-1111-1111-111111111111	faeabdd1-bc57-4f64-9b1f-275cdd5d6b08	booking:approve	2026-12-24 02:47:00.355165+07
efc15f8f-4f2f-442a-8449-55681f8c70cb	11111111-1111-1111-1111-111111111111	faeabdd1-bc57-4f64-9b1f-275cdd5d6b08	booking:cancel	2026-12-24 02:47:00.355165+07
6e07d326-db61-4cb6-92ef-099de1b4dedb	11111111-1111-1111-1111-111111111111	faeabdd1-bc57-4f64-9b1f-275cdd5d6b08	driver:view	2026-12-24 02:47:00.355165+07
ada8f739-223b-408e-b891-9bcc20877a6f	11111111-1111-1111-1111-111111111111	faeabdd1-bc57-4f64-9b1f-275cdd5d6b08	fleet:view	2026-12-24 02:47:00.355165+07
7c562282-b219-4474-9eff-5fed1d037c67	11111111-1111-1111-1111-111111111111	faeabdd1-bc57-4f64-9b1f-275cdd5d6b08	vendor:view	2026-12-24 02:47:00.355165+07
a92182b8-f3bd-4be0-9d9a-3b213b44c6f6	11111111-1111-1111-1111-111111111111	faeabdd1-bc57-4f64-9b1f-275cdd5d6b08	issue:view	2026-12-24 02:47:00.355165+07
f624fada-1818-4178-a8eb-10f6757b87ec	11111111-1111-1111-1111-111111111111	faeabdd1-bc57-4f64-9b1f-275cdd5d6b08	issue:report	2026-12-24 02:47:00.355165+07
54eb1d25-623c-4dd0-bb3b-02d4a310e342	11111111-1111-1111-1111-111111111111	faeabdd1-bc57-4f64-9b1f-275cdd5d6b08	maintenance:view	2026-12-24 02:47:00.355165+07
0c129877-2533-49c7-9633-637e160d4456	11111111-1111-1111-1111-111111111111	faeabdd1-bc57-4f64-9b1f-275cdd5d6b08	incident:view	2026-12-24 02:47:00.355165+07
22227fd7-4720-48cf-a90a-ed81b77396f1	11111111-1111-1111-1111-111111111111	faeabdd1-bc57-4f64-9b1f-275cdd5d6b08	incident:report	2026-12-24 02:47:00.355165+07
4e2ffb51-8e90-4e6c-9cef-8d441c15ec0a	11111111-1111-1111-1111-111111111111	faeabdd1-bc57-4f64-9b1f-275cdd5d6b08	fuel:view	2026-12-24 02:47:00.355165+07
22beb79a-2687-4110-85a2-0f3a85442489	11111111-1111-1111-1111-111111111111	faeabdd1-bc57-4f64-9b1f-275cdd5d6b08	expense:view	2026-12-24 02:47:00.355165+07
8b24b418-112a-4616-82b1-5b91adb757c3	11111111-1111-1111-1111-111111111111	faeabdd1-bc57-4f64-9b1f-275cdd5d6b08	report:view	2026-12-24 02:47:00.355165+07
e4caabc1-2c33-41af-b4fa-2da2446d5197	11111111-1111-1111-1111-111111111111	faeabdd1-bc57-4f64-9b1f-275cdd5d6b08	master:view	2026-12-24 02:47:00.355165+07
2aa9fca8-bd02-424e-861a-9bfc4c1ec99b	11111111-1111-1111-1111-111111111111	faeabdd1-bc57-4f64-9b1f-275cdd5d6b08	users:view	2026-12-24 02:47:00.355165+07
e10d094c-058d-4800-8cd8-a7688fd64710	11111111-1111-1111-1111-111111111111	faeabdd1-bc57-4f64-9b1f-275cdd5d6b08	delegation:manage_self	2026-12-24 02:47:00.355165+07
8c61a22d-69fa-418f-88b7-e83e8ad923e9	11111111-1111-1111-1111-111111111111	faeabdd1-bc57-4f64-9b1f-275cdd5d6b08	audit:view	2026-12-24 02:47:00.355165+07
ff3facd7-79e8-40f2-a8e9-a80682510de6	11111111-1111-1111-1111-111111111111	faeabdd1-bc57-4f64-9b1f-275cdd5d6b08	pii:view	2026-12-24 02:47:00.355165+07
ded1db58-0953-40ef-b9c1-135f57eb289c	11111111-1111-1111-1111-111111111111	dfc8ef5f-2d7d-455a-92fc-ae322ba31382	dashboard:view	2026-12-24 02:47:00.355165+07
44e79946-fa49-41b5-b6c9-ae9fc53b1bd5	11111111-1111-1111-1111-111111111111	dfc8ef5f-2d7d-455a-92fc-ae322ba31382	board:view	2026-12-24 02:47:00.355165+07
7e53c07c-df5b-4f1b-9be9-7cc49c5849ab	11111111-1111-1111-1111-111111111111	dfc8ef5f-2d7d-455a-92fc-ae322ba31382	board:kiosk	2026-12-24 02:47:00.355165+07
00e8fa70-5c80-4081-bd06-b0c0d37a822a	11111111-1111-1111-1111-111111111111	dfc8ef5f-2d7d-455a-92fc-ae322ba31382	map:view	2026-12-24 02:47:00.355165+07
28453960-f4b8-4f15-910a-322797d2a3e8	11111111-1111-1111-1111-111111111111	dfc8ef5f-2d7d-455a-92fc-ae322ba31382	booking:view	2026-12-24 02:47:00.355165+07
25e43513-05c0-471e-b48f-abc193fe449e	11111111-1111-1111-1111-111111111111	dfc8ef5f-2d7d-455a-92fc-ae322ba31382	handover:view	2026-12-24 02:47:00.355165+07
c0dc2269-5c17-48f9-9ccc-5cff24a01c08	11111111-1111-1111-1111-111111111111	dfc8ef5f-2d7d-455a-92fc-ae322ba31382	handover:execute	2026-12-24 02:47:00.355165+07
494d1b48-eb9b-4af3-981e-4be4a18f2fb9	11111111-1111-1111-1111-111111111111	dfc8ef5f-2d7d-455a-92fc-ae322ba31382	fleet:view	2026-12-24 02:47:00.355165+07
1f0f11d1-032d-4931-9f0c-e7bd49404835	11111111-1111-1111-1111-111111111111	dfc8ef5f-2d7d-455a-92fc-ae322ba31382	issue:view	2026-12-24 02:47:00.355165+07
5e9dae04-c5e7-4842-a9e9-1527e3756517	11111111-1111-1111-1111-111111111111	dfc8ef5f-2d7d-455a-92fc-ae322ba31382	issue:report	2026-12-24 02:47:00.355165+07
92cb5ff6-fc52-4fce-afb8-21eec5d4b59b	11111111-1111-1111-1111-111111111111	dfc8ef5f-2d7d-455a-92fc-ae322ba31382	maintenance:view	2026-12-24 02:47:00.355165+07
970af51f-e057-4b7d-9284-c82ba4c93c3f	11111111-1111-1111-1111-111111111111	dfc8ef5f-2d7d-455a-92fc-ae322ba31382	incident:view	2026-12-24 02:47:00.355165+07
8b8d6f51-6cad-487d-a1ae-1204437958e3	11111111-1111-1111-1111-111111111111	dfc8ef5f-2d7d-455a-92fc-ae322ba31382	incident:report	2026-12-24 02:47:00.355165+07
0091a58c-88ac-4ab4-bca9-aeb4764987b9	11111111-1111-1111-1111-111111111111	dfc8ef5f-2d7d-455a-92fc-ae322ba31382	pii:view	2026-12-24 02:47:00.355165+07
66741d84-718d-4127-bdd3-75a563333f84	11111111-1111-1111-1111-111111111111	c044c103-d310-437a-b35e-848af8fe5b4e	dashboard:view	2026-12-24 02:47:00.355165+07
c833c814-467a-4575-91d2-c10360f43b26	11111111-1111-1111-1111-111111111111	c044c103-d310-437a-b35e-848af8fe5b4e	board:view	2026-12-24 02:47:00.355165+07
f0e19efe-c8b4-413a-b394-7a8fd5c6acd4	11111111-1111-1111-1111-111111111111	c044c103-d310-437a-b35e-848af8fe5b4e	booking:view	2026-12-24 02:47:00.355165+07
831e35ac-e4b7-4f3d-b1ad-e010d5d38748	11111111-1111-1111-1111-111111111111	c044c103-d310-437a-b35e-848af8fe5b4e	handover:view	2026-12-24 02:47:00.355165+07
73e75d1f-0f28-4f2d-948e-537764525e59	11111111-1111-1111-1111-111111111111	c044c103-d310-437a-b35e-848af8fe5b4e	handover:execute	2026-12-24 02:47:00.355165+07
0090d760-ab9e-4c50-a798-9ca87784311a	11111111-1111-1111-1111-111111111111	c044c103-d310-437a-b35e-848af8fe5b4e	driver:view	2026-12-24 02:47:00.355165+07
e06b7158-bc37-4160-aa61-39f64fd7d745	11111111-1111-1111-1111-111111111111	c044c103-d310-437a-b35e-848af8fe5b4e	issue:report	2026-12-24 02:47:00.355165+07
365596ba-bfa0-4ed1-a636-9ebea72a59a5	11111111-1111-1111-1111-111111111111	c044c103-d310-437a-b35e-848af8fe5b4e	incident:report	2026-12-24 02:47:00.355165+07
303945a7-67b2-4698-8296-e1e37cdebb61	11111111-1111-1111-1111-111111111111	c044c103-d310-437a-b35e-848af8fe5b4e	fuel:manage	2026-12-24 02:47:00.355165+07
d917116b-1664-497a-a701-ab4c83b3800a	11111111-1111-1111-1111-111111111111	c044c103-d310-437a-b35e-848af8fe5b4e	expense:manage	2026-12-24 02:47:00.355165+07
a190a139-78d5-45c9-9ef2-c63d3778d395	11111111-1111-1111-1111-111111111111	ecc6ad77-1eef-4ddf-993c-5ca303bf7980	dashboard:view	2026-12-24 02:47:00.355165+07
ddd870d2-ce73-499a-9fa0-c9105e7a328d	11111111-1111-1111-1111-111111111111	ecc6ad77-1eef-4ddf-993c-5ca303bf7980	board:view	2026-12-24 02:47:00.355165+07
0cf60839-c467-4200-b2ec-27ad95b98d6e	11111111-1111-1111-1111-111111111111	ecc6ad77-1eef-4ddf-993c-5ca303bf7980	booking:view	2026-12-24 02:47:00.355165+07
ea76d3fa-f174-466f-8307-297f6c181007	11111111-1111-1111-1111-111111111111	ecc6ad77-1eef-4ddf-993c-5ca303bf7980	booking:create	2026-12-24 02:47:00.355165+07
414e7c9d-ed14-40d6-976d-f9bbe5b7e7eb	11111111-1111-1111-1111-111111111111	ecc6ad77-1eef-4ddf-993c-5ca303bf7980	booking:cancel	2026-12-24 02:47:00.355165+07
b1b66930-5870-40be-85fe-fedb981a2c93	11111111-1111-1111-1111-111111111111	ecc6ad77-1eef-4ddf-993c-5ca303bf7980	issue:report	2026-12-24 02:47:00.355165+07
05d1d551-4fd0-4e69-8e23-5221adc7a085	11111111-1111-1111-1111-111111111111	ecc6ad77-1eef-4ddf-993c-5ca303bf7980	incident:report	2026-12-24 02:47:00.355165+07
1d7f5881-8cf4-4005-a07b-04264bfaea4a	11111111-1111-1111-1111-111111111111	faeabdd1-bc57-4f64-9b1f-275cdd5d6b08	asset:view	2026-12-24 02:47:00.420877+07
6b461891-bcc8-476f-b993-013da28402fd	11111111-1111-1111-1111-111111111111	faeabdd1-bc57-4f64-9b1f-275cdd5d6b08	opname:view	2026-12-24 02:47:00.420877+07
7f28c728-844c-483f-ae69-cce53c71cdac	11111111-1111-1111-1111-111111111111	dfc8ef5f-2d7d-455a-92fc-ae322ba31382	asset:view	2026-12-24 02:47:00.420877+07
488b08ff-c96f-4ccf-86a8-91bdd7536015	11111111-1111-1111-1111-111111111111	dfc8ef5f-2d7d-455a-92fc-ae322ba31382	opname:view	2026-12-24 02:47:00.420877+07
02f6e420-5f91-4837-9332-646fb093c6e5	11111111-1111-1111-1111-111111111111	dfc8ef5f-2d7d-455a-92fc-ae322ba31382	opname:execute	2026-12-24 02:47:00.420877+07
\.


--
-- Data for Name: sys_roles; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.sys_roles (id, tenant_id, code, name, description, is_system, is_active, created_at, updated_at) FROM stdin;
d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	11111111-1111-1111-1111-111111111111	SUPER_ADMIN	Super Admin	Akses penuh seluruh tenant, konfigurasi RBAC, integrasi, dan ekspor audit.	t	t	2026-12-24 02:47:00.355165+07	2026-12-24 02:47:00.355165+07
0d0a0260-c8e9-44fe-8f6b-be82c7178bc5	11111111-1111-1111-1111-111111111111	ADMIN_GA	Admin General Affairs	Pengelola operasional armada, dispatch, Work Order, dan master data sesuai scope.	t	t	2026-12-24 02:47:00.355165+07	2026-12-24 02:47:00.355165+07
faeabdd1-bc57-4f64-9b1f-275cdd5d6b08	11111111-1111-1111-1111-111111111111	APPROVER	Atasan / Approver	Penyetuju peminjaman tim/delegasi Plt dengan akses lihat armada dan biaya.	t	t	2026-12-24 02:47:00.355165+07	2026-12-24 02:47:00.355165+07
dfc8ef5f-2d7d-455a-92fc-ae322ba31382	11111111-1111-1111-1111-111111111111	SECURITY	Security Pos / Gate	Petugas pos gerbang untuk serah terima QR, monitor kiosk, dan verifikasi PII.	t	t	2026-12-24 02:47:00.355165+07	2026-12-24 02:47:00.355165+07
c044c103-d310-437a-b35e-848af8fe5b4e	11111111-1111-1111-1111-111111111111	DRIVER	Supir Internal	Eksekutor tugas perjalanan, log serah terima mandiri, biaya jalan, dan laporan insiden.	t	t	2026-12-24 02:47:00.355165+07	2026-12-24 02:47:00.355165+07
ecc6ad77-1eef-4ddf-993c-5ca303bf7980	11111111-1111-1111-1111-111111111111	USER	Karyawan Peminjam	Pengaju booking kendaraan self-service serta pelapor issue dan insiden.	t	t	2026-12-24 02:47:00.355165+07	2026-12-24 02:47:00.355165+07
\.


--
-- Data for Name: sys_sop_policies; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.sys_sop_policies (tenant_id, fast_track_max_hours, fast_track_in_town_only, require_pre_checkout_inspection, gps_tracking_required_internal_driver, gps_tracking_required_self_drive, gps_silence_alert_minutes, gps_violation_escalation_threshold, key_custody_location, key_return_timeout_minutes, public_booking_enabled, updated_at, pre_checkout_grace_minutes) FROM stdin;
11111111-1111-1111-1111-111111111111	12	t	t	t	f	10	2	SECURITY_POST	30	t	2026-12-25 13:29:14.968156+07	60
\.


--
-- Data for Name: sys_tenant_policies; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.sys_tenant_policies (tenant_id, default_buffer_minutes, noshow_autorelease_enabled, noshow_release_minutes, approval_sla_hours, max_driver_hours_per_day, min_driver_rest_minutes, pool_checkin_radius_meters, pii_purge_enabled, pii_retention_days, telemetry_retention_days, allow_personal_trip_global, allow_external_driver_global, updated_at) FROM stdin;
11111111-1111-1111-1111-111111111111	30	t	45	4	10	30	200	t	60	180	t	t	2026-12-22 16:51:46.445501+07
\.


--
-- Data for Name: sys_tenants; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.sys_tenants (id, code, name, is_active, created_at, updated_at) FROM stdin;
11111111-1111-1111-1111-111111111111	SYGMA	Pool Station Demo Group	t	2026-12-22 16:51:46.194406+07	2026-12-22 16:51:46.194406+07
\.


--
-- Data for Name: sys_user_accounts; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.sys_user_accounts (id, tenant_id, user_id, auth_provider, external_subject, password_hash, access_status, perm_version, mfa_enabled, failed_login_count, locked_until, last_login_at, invited_at, activated_at, created_at, updated_at) FROM stdin;
01302f5f-6c7d-441a-8709-0c2fbb32b0a8	11111111-1111-1111-1111-111111111111	a6f53740-adf3-4717-b71d-8ad705be1fb8	LOCAL	\N	\N	ACTIVE	3	f	0	\N	2026-12-26 05:49:34.386108+07	\N	2026-12-25 23:18:21.428086+07	2026-12-25 23:18:21.428086+07	2026-12-26 05:49:34.386108+07
0a215c58-bf99-46e7-b689-c3b79ed96ca8	11111111-1111-1111-1111-111111111111	5babb254-5f42-4fc0-9d52-92801c9c6f0d	LOCAL	\N	\N	ACTIVE	3	f	0	\N	2026-12-25 23:37:00.107502+07	\N	2026-12-25 23:28:48.608244+07	2026-12-25 23:28:48.608244+07	2026-12-25 23:37:00.107502+07
3ba7bb10-a4dd-45c0-81a9-563c373d67e0	11111111-1111-1111-1111-111111111111	65abe0c6-f934-4ed0-ad39-c12ede4e2068	LOCAL	\N	\N	ACTIVE	5	f	0	\N	2026-12-26 20:19:21.544238+07	\N	2026-12-25 23:18:06.907799+07	2026-12-25 23:18:06.907799+07	2026-12-26 20:19:21.544238+07
22c03736-70ad-4a0c-a16b-87391d88d25d	11111111-1111-1111-1111-111111111111	33333333-3333-3333-3333-333333333301	LOCAL	\N	\N	ACTIVE	3	f	0	\N	2026-12-26 20:27:45.491974+07	\N	2026-12-24 02:47:00.355165+07	2026-12-24 02:47:00.355165+07	2026-12-26 20:27:45.491974+07
d2656ac3-e014-4cb7-ac49-cad0e497975b	11111111-1111-1111-1111-111111111111	33333333-3333-3333-3333-333333333303	LOCAL	\N	\N	ACTIVE	4	f	0	\N	\N	\N	2026-12-24 02:47:00.355165+07	2026-12-24 02:47:00.355165+07	2026-12-26 00:59:56.725917+07
6fe04433-c988-4992-90d3-ae2934ecc5d7	11111111-1111-1111-1111-111111111111	33333333-3333-3333-3333-333333333304	LOCAL	\N	\N	ACTIVE	4	f	0	\N	\N	\N	2026-12-24 02:47:00.355165+07	2026-12-24 02:47:00.355165+07	2026-12-26 01:00:01.331989+07
03e7cf49-649b-48a0-babf-3c4c844d2159	11111111-1111-1111-1111-111111111111	33333333-3333-3333-3333-333333333302	LOCAL	\N	\N	ACTIVE	4	f	0	\N	\N	\N	2026-12-24 02:47:00.355165+07	2026-12-24 02:47:00.355165+07	2026-12-26 01:00:04.610542+07
873a2bfd-1d8b-4bd5-8966-c38d679c3568	11111111-1111-1111-1111-111111111111	33333333-3333-3333-3333-333333333306	LOCAL	\N	\N	ACTIVE	4	f	0	\N	2026-12-26 00:35:49.112853+07	\N	2026-12-24 02:47:00.355165+07	2026-12-24 02:47:00.355165+07	2026-12-26 01:00:15.162102+07
c402b8ab-35ee-4986-ad44-232f6e8c1245	11111111-1111-1111-1111-111111111111	33333333-3333-3333-3333-333333333305	LOCAL	\N	\N	ACTIVE	4	f	0	\N	\N	\N	2026-12-24 02:47:00.355165+07	2026-12-24 02:47:00.355165+07	2026-12-26 01:00:18.154466+07
8beddcb9-8b67-47b2-ab54-5ae23fd018ad	11111111-1111-1111-1111-111111111111	c55216b5-245c-4e59-b21d-6d7dc5f63a69	LOCAL	\N	\N	ACTIVE	4	f	0	\N	\N	\N	2026-12-25 23:16:37.822089+07	2026-12-25 23:16:37.822089+07	2026-12-26 01:00:28.082261+07
\.


--
-- Data for Name: sys_user_scopes; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.sys_user_scopes (id, tenant_id, user_id, role_code, scope_type, pool_id, department_code, ownership_type, permissions_json, is_active, created_at, updated_at, role_id, scope_filter_json, denied_permissions_json, valid_from, valid_until) FROM stdin;
07d3218d-2063-4d83-b3eb-259880f394f2	11111111-1111-1111-1111-111111111111	65abe0c6-f934-4ed0-ad39-c12ede4e2068	DRIVER	ALL_TENANT	\N	\N	\N	[]	t	2026-12-26 00:42:53.924279+07	2026-12-26 00:59:37.598443+07	c044c103-d310-437a-b35e-848af8fe5b4e	{}	[]	\N	\N
aa715f6d-7c40-4278-9916-f88615b71b69	11111111-1111-1111-1111-111111111111	33333333-3333-3333-3333-333333333301	SUPER_ADMIN	ALL_TENANT	\N	\N	\N	[]	t	2026-12-24 02:47:00.355165+07	2026-12-26 01:00:21.005508+07	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	{}	[]	\N	\N
f0936a2d-df3f-43c6-ae2e-0ae7a4c83a1d	11111111-1111-1111-1111-111111111111	c55216b5-245c-4e59-b21d-6d7dc5f63a69	SUPER_ADMIN	ALL_TENANT	\N	\N	\N	[]	t	2026-12-25 23:16:37.822089+07	2026-12-26 01:00:28.082261+07	d55fc2e8-10e9-43ea-add5-7cb2e66b8d94	{}	[]	\N	\N
4a5a814d-3517-4c7f-b38f-8e46c9dc52bd	11111111-1111-1111-1111-111111111111	655d3394-6ccd-43cf-9909-819d1995e870	DRIVER	ALL_TENANT	\N	\N	\N	[]	t	2026-12-26 01:50:41.141144+07	2026-12-26 01:50:41.141144+07	c044c103-d310-437a-b35e-848af8fe5b4e	{}	[]	\N	\N
3d3e2acd-4544-4ac4-9047-b2371d106573	11111111-1111-1111-1111-111111111111	74fa6ac1-7fe7-417f-b7cc-5b8445bb2c19	DRIVER	ALL_TENANT	\N	\N	\N	[]	t	2026-12-26 01:50:41.141144+07	2026-12-26 01:50:41.141144+07	c044c103-d310-437a-b35e-848af8fe5b4e	{}	[]	\N	\N
df184118-ba56-480a-bf55-35b5ee70949e	11111111-1111-1111-1111-111111111111	1430cf68-cf7d-4337-9730-04cdadd533a2	DRIVER	ALL_TENANT	\N	\N	\N	[]	t	2026-12-26 01:50:41.141144+07	2026-12-26 01:50:41.141144+07	c044c103-d310-437a-b35e-848af8fe5b4e	{}	[]	\N	\N
53833f74-bd60-41dc-a4c7-f786dd43f309	11111111-1111-1111-1111-111111111111	31cfc7fb-cb98-4837-aab9-09d7c8b37820	DRIVER	ALL_TENANT	\N	\N	\N	[]	t	2026-12-26 01:50:41.141144+07	2026-12-26 01:50:41.141144+07	c044c103-d310-437a-b35e-848af8fe5b4e	{}	[]	\N	\N
69cfc68a-d653-43b9-b5cb-27215132afcd	11111111-1111-1111-1111-111111111111	a6f53740-adf3-4717-b71d-8ad705be1fb8	DRIVER	ALL_TENANT	\N	\N	\N	[]	t	2026-12-26 01:50:41.141144+07	2026-12-26 01:50:41.141144+07	c044c103-d310-437a-b35e-848af8fe5b4e	{}	[]	\N	\N
\.


--
-- Data for Name: sys_user_sessions; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.sys_user_sessions (id, tenant_id, user_id, session_type, device_name, pool_id, token_hash, ip_address, user_agent, last_used_at, expires_at, revoked_at, revoked_reason, created_at, token_family_id, replaced_by_session_id, allowed_scopes) FROM stdin;
dd0dd65b-a017-4ca9-87be-67465e4422ec	11111111-1111-1111-1111-111111111111	5babb254-5f42-4fc0-9d52-92801c9c6f0d	WEB	SmokeTest	\N	fe31524803c499dc1e836d776aca7d009d3ffbcd0fe4292d05bcebfba2e2f565	::1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	2026-12-25 23:28:48.608244+07	2027-01-01 23:28:48.633194+07	\N	\N	2026-12-25 23:28:48.608244+07	d31e9c9e-71ac-4af9-8ea2-ec40634be420	\N	[]
6ec0a3fd-df18-496b-adae-c1447a1d0b79	11111111-1111-1111-1111-111111111111	5babb254-5f42-4fc0-9d52-92801c9c6f0d	WEB	WEB Client	\N	b80d40adc030fc1b621db90d389ab520c272fc54a7643c433c122cdca78476a5	::1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	2026-12-25 23:28:48.764288+07	2027-01-01 23:28:48.779927+07	\N	\N	2026-12-25 23:28:48.764288+07	b927e946-c785-4ca4-bb96-d4d72c656a62	\N	[]
ad52d710-bf42-4aae-bb74-90fb5934fd20	11111111-1111-1111-1111-111111111111	a6f53740-adf3-4717-b71d-8ad705be1fb8	MOBILE	Pool Station Flutter Mobile	\N	97d034610685e4fa0e47e17a26e7c5c5b0c699e52e3d197624831300623dc155	192.168.1.10	Dart/3.14 (dart:io)	2026-12-26 05:49:34.386108+07	2027-01-02 05:49:34.389246+07	\N	\N	2026-12-26 05:49:34.386108+07	6d1b93b1-4778-49c4-a80f-4d0a067a666c	\N	[]
914f637a-3d95-4cd9-8fb4-fdcfe47bab63	11111111-1111-1111-1111-111111111111	5babb254-5f42-4fc0-9d52-92801c9c6f0d	WEB	Pool Station Web Console	\N	40f692ab08e2566d6658d83accf209d53a3a8fcc7a3dd6797b794e29f9214351	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	2026-12-25 23:37:00.107502+07	2027-01-01 23:37:00.129488+07	2026-12-25 23:39:04.827634+07	User logout	2026-12-25 23:37:00.107502+07	abfeeb55-e8e5-444e-adc5-400958aa222e	\N	[]
5cc1bd2c-d6db-48d3-943e-178d6c00f076	11111111-1111-1111-1111-111111111111	33333333-3333-3333-3333-333333333301	WEB	Pool Station Web Console	\N	c9ad34b68919aeb5681330933c7045cb4cd686b3a1e0ff973898654c8da26b0b	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	2026-12-25 23:39:17.397123+07	2027-01-01 23:39:17.400211+07	2026-12-26 00:00:14.576583+07	User logout	2026-12-25 23:39:17.397123+07	ccab4341-949e-463c-9879-1723c5bb6d79	\N	[]
cf1cb737-91a7-47a7-9149-bef7df23910d	11111111-1111-1111-1111-111111111111	33333333-3333-3333-3333-333333333301	WEB	Pool Station Web Console	\N	6ccda65e2ec982617714e74770e63fbae65810767670bde601136e5e803d6161	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	2026-12-26 00:00:36.147857+07	2027-01-02 00:00:36.157301+07	2026-12-26 00:00:43.233544+07	User logout	2026-12-26 00:00:36.147857+07	c90d2e69-cc80-49e0-8f79-053d6ecc47a7	\N	[]
c9aebfb2-a63f-453e-b79b-0928820876ab	11111111-1111-1111-1111-111111111111	33333333-3333-3333-3333-333333333306	MOBILE	MOBILE Client	\N	1b73fadc9061af3f2f29be9f2665ea1de544e426af8f8a9a7ecac8ed597cecd5	127.0.0.1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	2026-12-26 00:35:49.112853+07	2027-01-02 00:35:49.14066+07	\N	\N	2026-12-26 00:35:49.112853+07	6a16c9a2-1b6c-4bd6-ae0f-baf0dfce824b	\N	[]
ff9f5719-482c-4394-9063-4c511b754844	11111111-1111-1111-1111-111111111111	65abe0c6-f934-4ed0-ad39-c12ede4e2068	MOBILE	Pool Station Flutter Mobile	\N	c1120ee2e43f6923703647739138ddd861b68c4a052cc9a3d2b3c9e5e728d196	192.168.1.12	Dart/3.14 (dart:io)	2026-12-26 00:26:22.60745+07	2027-01-02 00:26:22.616856+07	2026-12-26 00:38:50.559312+07	User logout	2026-12-26 00:26:22.60745+07	5e418d4d-8cdd-4b4a-bb26-dbd4f2008a95	\N	[]
ee956007-72f2-4180-bbf7-d8fb0ca9b12a	11111111-1111-1111-1111-111111111111	65abe0c6-f934-4ed0-ad39-c12ede4e2068	MOBILE	Pool Station Flutter Mobile	\N	51a74cb4000eb570ea5623e79a002ba5c6567bcd5030970ce83035dfa582f0ce	127.0.0.1	Dart/3.14 (dart:io)	2026-12-26 00:39:12.183381+07	2027-01-02 00:39:12.192871+07	\N	\N	2026-12-26 00:39:12.183381+07	4399d03e-3976-4a1a-a2cf-20dbf00038d9	\N	[]
49375377-8620-447a-921c-54576b92358b	11111111-1111-1111-1111-111111111111	65abe0c6-f934-4ed0-ad39-c12ede4e2068	MOBILE	Pool Station Flutter Mobile	\N	c9ed86c4551473a852ca360668db0e688261f35381fabc23fcd5d2ad5737a080	192.168.1.12	Dart/3.14 (dart:io)	2026-12-26 00:42:02.472007+07	2027-01-02 00:42:02.477497+07	\N	\N	2026-12-26 00:42:02.472007+07	9c8886a0-edd9-482d-9b07-fb1dc7785d13	\N	[]
5ecdd12b-be9c-4d7a-b898-5ac145622697	11111111-1111-1111-1111-111111111111	65abe0c6-f934-4ed0-ad39-c12ede4e2068	MOBILE	Pool Station Flutter Mobile	\N	478f9eb290af0e4aaa5dda03aea76d96c39fe22139a85bd1578b878b350a44ab	192.168.1.12	Dart/3.14 (dart:io)	2026-12-26 00:43:29.209533+07	2027-01-02 00:43:29.212341+07	\N	\N	2026-12-26 00:43:29.209533+07	786cb5cb-a0c8-4648-bbd2-d3dead4c4667	\N	[]
e7f31eeb-5360-40b3-bd7c-d99669250543	11111111-1111-1111-1111-111111111111	33333333-3333-3333-3333-333333333301	WEB	Pool Station Web Console	\N	54d00b14de4e90b4fcbc192b4e546cc9c17101a077e0644622a3b592628b3dea	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	2026-12-26 00:14:18.606575+07	2027-01-02 00:14:18.612169+07	2026-12-26 00:46:35.796613+07	User logout	2026-12-26 00:14:18.606575+07	38ac02be-a769-4ef2-8097-5cef78d35bca	\N	[]
de431e40-2346-49d6-8e9f-33ca7c1f8e86	11111111-1111-1111-1111-111111111111	65abe0c6-f934-4ed0-ad39-c12ede4e2068	MOBILE	MOBILE Client	\N	ba7ece0ac9ed40b4543416841fdeb0cda394c447648a819141d593b7e7fd475d	127.0.0.1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	2026-12-26 00:50:30.060698+07	2027-01-02 00:50:30.067826+07	\N	\N	2026-12-26 00:50:30.060698+07	7023d1e6-f1e7-49ae-bad9-f4d0ec1e9d98	\N	[]
221297d9-c93e-4605-8b83-28a5ea9e78fb	11111111-1111-1111-1111-111111111111	65abe0c6-f934-4ed0-ad39-c12ede4e2068	MOBILE	MOBILE Client	\N	5036226c0298f4b415037d53068a54a3fc2b3439dd3eb12dfa2a051aae401764	127.0.0.1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	2026-12-26 00:54:59.996129+07	2027-01-02 00:55:00.015613+07	\N	\N	2026-12-26 00:54:59.996129+07	eb074d59-b40d-4a5e-a3f2-425fd9e1dccc	\N	[]
f166dc22-8135-426b-91f6-90367c4e5b85	11111111-1111-1111-1111-111111111111	33333333-3333-3333-3333-333333333301	WEB	Pool Station Web Console	\N	998ce50d46408f670cf9a79f8abbdc54b695d18f87598912420bf8db0a2d852c	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	2026-12-26 00:49:21.128495+07	2027-01-02 00:49:21.133776+07	2026-12-26 00:59:10.706868+07	User logout	2026-12-26 00:49:21.128495+07	85b60faa-2615-4ed8-a1e1-fa0d475434c2	\N	[]
21789add-2ea3-4b6c-866d-d4fe14dc5bc2	11111111-1111-1111-1111-111111111111	33333333-3333-3333-3333-333333333301	WEB	Pool Station Web Console	\N	29f7231bbb267ec669e2c3f5e1da256e786fff3b51ba642e5e5077cc733c4391	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	2026-12-26 01:00:21.043055+07	2027-01-02 01:00:21.051703+07	\N	\N	2026-12-26 01:00:21.043055+07	fb4ae1b3-a454-4274-85b2-e844a38dde67	\N	[]
11808d12-b334-4b0f-a415-4f0b84b229e5	11111111-1111-1111-1111-111111111111	33333333-3333-3333-3333-333333333301	WEB	Pool Station Web Console	\N	984072aeef5004c4346bc387a648bfdcf05593333d3ed7f6e7b52ee33b0bec1e	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	2026-12-26 01:00:21.043055+07	2027-01-02 00:59:14.907861+07	2026-12-26 01:00:21.043055+07	REFRESH_ROTATED	2026-12-26 00:59:14.895092+07	fb4ae1b3-a454-4274-85b2-e844a38dde67	21789add-2ea3-4b6c-866d-d4fe14dc5bc2	[]
4a80386d-d219-4f36-b046-cd7ae8d7e7d4	11111111-1111-1111-1111-111111111111	65abe0c6-f934-4ed0-ad39-c12ede4e2068	MOBILE	Pool Station Flutter Mobile	\N	26f786b5330120900798d2edb8e4ca22c93ab56a830662617f55d05b8bfc9df7	192.168.1.10	Dart/3.14 (dart:io)	2026-12-26 20:19:21.544238+07	2027-01-02 20:19:21.575236+07	\N	\N	2026-12-26 20:19:21.544238+07	2a877432-57ae-43cf-b7f3-79f641df8f29	\N	[]
66b52ab4-df24-4d14-b547-83923818bb41	11111111-1111-1111-1111-111111111111	33333333-3333-3333-3333-333333333301	WEB	Pool Station Web Console	\N	569e2c0f67c6231280c03fa2cf61b661b0c65c65381bb5a8a31d93588a96a367	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	2026-12-26 03:00:28.618183+07	2027-01-02 01:00:23.299804+07	2026-12-26 03:00:28.618183+07	REFRESH_ROTATED	2026-12-26 01:00:23.29261+07	ed031175-a995-42ae-9231-7d39db1ed695	3db02b0b-49e0-4574-8f0c-e8f225f1aa49	[]
c83982b3-1c02-4326-a65f-e5962908ae1a	11111111-1111-1111-1111-111111111111	33333333-3333-3333-3333-333333333301	WEB	Pool Station Web Console	\N	180941e6044dc10f41ac3ac646a6174b05267801409db31298c0f530ed04b363	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	2026-12-26 20:26:05.176342+07	2027-01-02 20:26:05.21533+07	\N	\N	2026-12-26 20:26:05.176342+07	93bf0eaa-3417-4f9b-909e-c334fb4e851b	\N	[]
b51492f2-8ff9-4cae-a360-cac817def75a	11111111-1111-1111-1111-111111111111	65abe0c6-f934-4ed0-ad39-c12ede4e2068	MOBILE	Pool Station Flutter Mobile	\N	aa674c06dcd3bb6c855ffb4d21f2b123d68f495b3f720d39f3ee18bb3d8f7e23	127.0.0.1	Dart/3.14 (dart:io)	2026-12-26 05:26:42.438845+07	2027-01-02 05:26:42.475457+07	2026-12-26 05:48:57.058389+07	User logout	2026-12-26 05:26:42.438845+07	7c8e2fcc-e9b5-4ba0-862b-fcfa4bef1355	\N	[]
db801658-0302-4716-bb02-09c625dfd711	11111111-1111-1111-1111-111111111111	33333333-3333-3333-3333-333333333301	WEB	Pool Station Web Console	\N	ba4db6f727e2efcf70244449212b72afc9386bfed1012734e4e1a84c03003128	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	2026-12-26 20:26:05.176342+07	2027-01-02 05:28:38.877683+07	2026-12-26 20:26:05.176342+07	REFRESH_ROTATED	2026-12-26 05:28:38.874053+07	93bf0eaa-3417-4f9b-909e-c334fb4e851b	c83982b3-1c02-4326-a65f-e5962908ae1a	[]
8b42f4a0-9696-49e5-b87f-62eda80582fc	11111111-1111-1111-1111-111111111111	33333333-3333-3333-3333-333333333301	WEB	WEB Client	\N	b6c3da6625ff75d703b2aceee46f77dd5c9a6a224235fa12bd2ad7e8b0174d69	127.0.0.1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	2026-12-26 01:21:20.636287+07	2027-01-02 01:21:20.660357+07	\N	\N	2026-12-26 01:21:20.636287+07	3f783633-fbcb-4f9e-bafa-273b034b5b4b	\N	[]
2acace25-e6b8-4034-9a2e-05c8fb56c08a	11111111-1111-1111-1111-111111111111	33333333-3333-3333-3333-333333333301	WEB	Pool Station Web Console	\N	9830f5f3b440d5e805a59df613e5b3ef2ac2d4d65ce2a2966c896b289938c2b6	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	2026-12-26 20:27:45.491974+07	2027-01-02 20:27:45.50474+07	\N	\N	2026-12-26 20:27:45.491974+07	e6a12b3d-fb8d-4c5a-b2f1-cdb38dcac91a	\N	[]
b1b8c63a-f6cb-46b7-b758-c45e3af68769	11111111-1111-1111-1111-111111111111	65abe0c6-f934-4ed0-ad39-c12ede4e2068	MOBILE	MOBILE Client	\N	92ae1c1f19a3ef1515797a7038a0c1acd3d9457bc139edc97a12600907b590e4	127.0.0.1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	2026-12-26 01:21:49.615686+07	2027-01-02 01:21:49.640144+07	\N	\N	2026-12-26 01:21:49.615686+07	43d432d3-871b-4ae7-8957-41bb1d0717b5	\N	[]
04e3c0b8-04d0-4a49-b875-2f619f35cd52	11111111-1111-1111-1111-111111111111	33333333-3333-3333-3333-333333333301	WEB	WEB Client	\N	0504471e5f4d9f06f3c5eff683bc1834d44509856f50f759136231456c8243c5	127.0.0.1	Mozilla/5.0 (Windows NT; Windows NT 10.0; en-US) WindowsPowerShell/5.1.26100.10248	2026-12-26 01:55:10.334206+07	2027-01-02 01:55:10.358006+07	\N	\N	2026-12-26 01:55:10.334206+07	7c0d6014-bd2a-45e9-b18a-c0b374d7603f	\N	[]
bbd02a24-8453-44d7-91f7-66b9128b7a42	11111111-1111-1111-1111-111111111111	65abe0c6-f934-4ed0-ad39-c12ede4e2068	MOBILE	Pool Station Flutter Mobile	\N	008372f0036aa394db2a61c5625a8b8c341bc8cf586749356fcfa05d51dcb7a9	127.0.0.1	Dart/3.14 (dart:io)	2026-12-26 01:01:58.656886+07	2027-01-02 01:01:58.682124+07	2026-12-26 02:44:16.381085+07	User logout	2026-12-26 01:01:58.656886+07	c00c037c-212a-4132-86f8-dccb7c077778	\N	[]
3db02b0b-49e0-4574-8f0c-e8f225f1aa49	11111111-1111-1111-1111-111111111111	33333333-3333-3333-3333-333333333301	WEB	Pool Station Web Console	\N	66fc8399d892b6281b1b11b46b30c8c3c222d754fb36bc2900f56702afab00cf	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	2026-12-26 03:00:28.618183+07	2027-01-02 03:00:28.635199+07	\N	\N	2026-12-26 03:00:28.618183+07	ed031175-a995-42ae-9231-7d39db1ed695	\N	[]
c5932e65-0443-4861-ab81-88fa52268941	11111111-1111-1111-1111-111111111111	65abe0c6-f934-4ed0-ad39-c12ede4e2068	MOBILE	Pool Station Flutter Mobile	\N	6bc61a4bdf23f393ebe0333765ceab7b75e48f6e23ec7d16e040765686019e10	127.0.0.1	Dart/3.14 (dart:io)	2026-12-26 05:26:42.438845+07	2027-01-02 02:44:34.895916+07	2026-12-26 05:26:42.438845+07	REFRESH_ROTATED	2026-12-26 02:44:34.882035+07	7c8e2fcc-e9b5-4ba0-862b-fcfa4bef1355	b51492f2-8ff9-4cae-a360-cac817def75a	[]
1f4215cd-9f55-4480-b5af-e3b157c7af6b	11111111-1111-1111-1111-111111111111	33333333-3333-3333-3333-333333333301	WEB	Pool Station Web Console	\N	8b849f4c6c36eb99b7ac89de5aa7236997dd14db2f8c14de6ece9b4173001598	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	2026-12-26 05:28:35.19455+07	2027-01-02 05:28:35.212612+07	\N	\N	2026-12-26 05:28:35.19455+07	7f84e656-5976-4743-be8d-3aa23b1b84e4	\N	[]
d39939e8-9d14-4dcc-95b3-b563a067539f	11111111-1111-1111-1111-111111111111	33333333-3333-3333-3333-333333333301	WEB	Pool Station Web Console	\N	689a50c894e1e4752d15ff188418ff1235a18cbd12ac26ce497a45d9e5eb29a3	::1	Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/159.0.0.0 Safari/537.36	2026-12-26 05:28:35.19455+07	2027-01-02 03:13:20.709902+07	2026-12-26 05:28:35.19455+07	REFRESH_ROTATED	2026-12-26 03:13:20.63881+07	7f84e656-5976-4743-be8d-3aa23b1b84e4	1f4215cd-9f55-4480-b5af-e3b157c7af6b	[]
\.


--
-- Data for Name: sys_webhook_deliveries; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.sys_webhook_deliveries (id, tenant_id, webhook_id, direction, event_name, idempotency_key, request_headers, request_payload, response_status, response_body, duration_ms, attempt_count, status, next_retry_at, error_message, created_at, completed_at) FROM stdin;
\.


--
-- Data for Name: sys_webhooks; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.sys_webhooks (id, tenant_id, connector_id, direction, name, endpoint_token, target_url, events, scope_filter_json, custom_headers_encrypted, signing_secret_encrypted, previous_secret_encrypted, secret_grace_until, timeout_ms, max_retries, is_active, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: sys_workflow_rules; Type: TABLE DATA; Schema: public; Owner: -
--

COPY public.sys_workflow_rules (id, tenant_id, name, description, trigger_event, conditions_json, actions_json, priority, is_active, last_triggered_at, trigger_count, created_by, created_at, updated_at) FROM stdin;
\.


--
-- Name: aud_audit_logs_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.aud_audit_logs_id_seq', 192, true);


--
-- Name: geo_telemetry_locations_id_seq; Type: SEQUENCE SET; Schema: public; Owner: -
--

SELECT pg_catalog.setval('public.geo_telemetry_locations_id_seq', 1, false);


--
-- Name: ast_assets ast_assets_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ast_assets
    ADD CONSTRAINT ast_assets_pkey PRIMARY KEY (id);


--
-- Name: ast_assets ast_assets_tenant_id_asset_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ast_assets
    ADD CONSTRAINT ast_assets_tenant_id_asset_code_key UNIQUE (tenant_id, asset_code);


--
-- Name: ast_assets ast_assets_tenant_id_erp_ass_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ast_assets
    ADD CONSTRAINT ast_assets_tenant_id_erp_ass_id_key UNIQUE (tenant_id, erp_ass_id);


--
-- Name: ast_assets ast_assets_tenant_id_erp_ass_oid_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ast_assets
    ADD CONSTRAINT ast_assets_tenant_id_erp_ass_oid_key UNIQUE (tenant_id, erp_ass_oid);


--
-- Name: ast_assets ast_assets_tenant_id_qr_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ast_assets
    ADD CONSTRAINT ast_assets_tenant_id_qr_code_key UNIQUE (tenant_id, qr_code);


--
-- Name: ast_assets ast_assets_tenant_id_vehicle_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ast_assets
    ADD CONSTRAINT ast_assets_tenant_id_vehicle_id_key UNIQUE (tenant_id, vehicle_id);


--
-- Name: ast_opname_scans ast_opname_scans_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ast_opname_scans
    ADD CONSTRAINT ast_opname_scans_pkey PRIMARY KEY (id);


--
-- Name: ast_opname_scans ast_opname_scans_tenant_id_session_id_asset_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ast_opname_scans
    ADD CONSTRAINT ast_opname_scans_tenant_id_session_id_asset_id_key UNIQUE (tenant_id, session_id, asset_id);


--
-- Name: ast_opname_sessions ast_opname_sessions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ast_opname_sessions
    ADD CONSTRAINT ast_opname_sessions_pkey PRIMARY KEY (id);


--
-- Name: ast_opname_sessions ast_opname_sessions_tenant_id_session_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ast_opname_sessions
    ADD CONSTRAINT ast_opname_sessions_tenant_id_session_code_key UNIQUE (tenant_id, session_code);


--
-- Name: aud_audit_logs aud_audit_logs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.aud_audit_logs
    ADD CONSTRAINT aud_audit_logs_pkey PRIMARY KEY (id);


--
-- Name: aud_user_compliance_logs aud_user_compliance_logs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.aud_user_compliance_logs
    ADD CONSTRAINT aud_user_compliance_logs_pkey PRIMARY KEY (id);


--
-- Name: bkg_booking_approvals bkg_booking_approvals_booking_id_step_order_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_booking_approvals
    ADD CONSTRAINT bkg_booking_approvals_booking_id_step_order_key UNIQUE (booking_id, step_order);


--
-- Name: bkg_booking_approvals bkg_booking_approvals_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_booking_approvals
    ADD CONSTRAINT bkg_booking_approvals_pkey PRIMARY KEY (id);


--
-- Name: bkg_booking_vehicle_history bkg_booking_vehicle_history_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_booking_vehicle_history
    ADD CONSTRAINT bkg_booking_vehicle_history_pkey PRIMARY KEY (id);


--
-- Name: bkg_bookings bkg_bookings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_bookings
    ADD CONSTRAINT bkg_bookings_pkey PRIMARY KEY (id);


--
-- Name: bkg_bookings bkg_bookings_tenant_id_booking_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_bookings
    ADD CONSTRAINT bkg_bookings_tenant_id_booking_code_key UNIQUE (tenant_id, booking_code);


--
-- Name: bkg_driver_assignments bkg_driver_assignments_code_uq; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_driver_assignments
    ADD CONSTRAINT bkg_driver_assignments_code_uq UNIQUE (tenant_id, assignment_code);


--
-- Name: bkg_driver_assignments bkg_driver_assignments_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_driver_assignments
    ADD CONSTRAINT bkg_driver_assignments_pkey PRIMARY KEY (id);


--
-- Name: bkg_sop_workflows bkg_sop_workflows_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_sop_workflows
    ADD CONSTRAINT bkg_sop_workflows_pkey PRIMARY KEY (id);


--
-- Name: bkg_sop_workflows bkg_sop_workflows_tenant_id_booking_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_sop_workflows
    ADD CONSTRAINT bkg_sop_workflows_tenant_id_booking_id_key UNIQUE (tenant_id, booking_id);


--
-- Name: emp_driver emp_driver_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.emp_driver
    ADD CONSTRAINT emp_driver_pkey PRIMARY KEY (id);


--
-- Name: emp_driver_schedules emp_driver_schedules_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.emp_driver_schedules
    ADD CONSTRAINT emp_driver_schedules_pkey PRIMARY KEY (id);


--
-- Name: emp_driver emp_driver_tenant_id_user_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.emp_driver
    ADD CONSTRAINT emp_driver_tenant_id_user_id_key UNIQUE (tenant_id, user_id);


--
-- Name: emp_user emp_user_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.emp_user
    ADD CONSTRAINT emp_user_pkey PRIMARY KEY (id);


--
-- Name: emp_user emp_user_tenant_id_email_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.emp_user
    ADD CONSTRAINT emp_user_tenant_id_email_key UNIQUE (tenant_id, email);


--
-- Name: emp_user emp_user_tenant_id_employee_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.emp_user
    ADD CONSTRAINT emp_user_tenant_id_employee_id_key UNIQUE (tenant_id, employee_id);


--
-- Name: bkg_driver_assignments excl_bkg_driver_assign_overlap; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_driver_assignments
    ADD CONSTRAINT excl_bkg_driver_assign_overlap EXCLUDE USING gist (driver_id WITH =, blocked_range WITH &&) WHERE (((status)::text = ANY ((ARRAY['SCHEDULED'::character varying, 'IN_PROGRESS'::character varying])::text[])));


--
-- Name: bkg_bookings excl_bkg_driver_overlap; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_bookings
    ADD CONSTRAINT excl_bkg_driver_overlap EXCLUDE USING gist (internal_driver_id WITH =, blocked_range WITH &&) WHERE (((internal_driver_id IS NOT NULL) AND (status = ANY (ARRAY['APPROVED'::public.booking_status, 'CHECKED_OUT'::public.booking_status]))));


--
-- Name: bkg_bookings excl_bkg_vehicle_overlap; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_bookings
    ADD CONSTRAINT excl_bkg_vehicle_overlap EXCLUDE USING gist (vehicle_id WITH =, blocked_range WITH &&) WHERE ((status = ANY (ARRAY['APPROVED'::public.booking_status, 'CHECKED_OUT'::public.booking_status])));


--
-- Name: sys_approval_delegations excl_sys_delegations_no_overlap; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_approval_delegations
    ADD CONSTRAINT excl_sys_delegations_no_overlap EXCLUDE USING gist (tenant_id WITH =, delegator_user_id WITH =, tstzrange(valid_from, valid_until, '[)'::text) WITH &&) WHERE ((is_active = true));


--
-- Name: flt_equipment flt_equipment_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_equipment
    ADD CONSTRAINT flt_equipment_pkey PRIMARY KEY (id);


--
-- Name: flt_equipment flt_equipment_tenant_id_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_equipment
    ADD CONSTRAINT flt_equipment_tenant_id_code_key UNIQUE (tenant_id, code);


--
-- Name: flt_fleet_cards flt_fleet_cards_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_fleet_cards
    ADD CONSTRAINT flt_fleet_cards_pkey PRIMARY KEY (id);


--
-- Name: flt_fleet_cards flt_fleet_cards_tenant_id_card_number_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_fleet_cards
    ADD CONSTRAINT flt_fleet_cards_tenant_id_card_number_key UNIQUE (tenant_id, card_number);


--
-- Name: flt_lifecycle_policies flt_lifecycle_policies_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_lifecycle_policies
    ADD CONSTRAINT flt_lifecycle_policies_pkey PRIMARY KEY (id);


--
-- Name: flt_lifecycle_policies flt_lifecycle_policies_tenant_id_vehicle_category_ownership_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_lifecycle_policies
    ADD CONSTRAINT flt_lifecycle_policies_tenant_id_vehicle_category_ownership_key UNIQUE (tenant_id, vehicle_category, ownership_type);


--
-- Name: flt_maintenance_programs flt_maintenance_programs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_maintenance_programs
    ADD CONSTRAINT flt_maintenance_programs_pkey PRIMARY KEY (id);


--
-- Name: flt_rental_vendors flt_rental_vendors_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_rental_vendors
    ADD CONSTRAINT flt_rental_vendors_pkey PRIMARY KEY (id);


--
-- Name: flt_tire_logs flt_tire_logs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_tire_logs
    ADD CONSTRAINT flt_tire_logs_pkey PRIMARY KEY (id);


--
-- Name: flt_tires flt_tires_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_tires
    ADD CONSTRAINT flt_tires_pkey PRIMARY KEY (id);


--
-- Name: flt_vehicle_documents flt_vehicle_documents_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_vehicle_documents
    ADD CONSTRAINT flt_vehicle_documents_pkey PRIMARY KEY (id);


--
-- Name: flt_vehicle_medical_records flt_vehicle_medical_records_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_vehicle_medical_records
    ADD CONSTRAINT flt_vehicle_medical_records_pkey PRIMARY KEY (id);


--
-- Name: flt_vehicle_tracker_config flt_vehicle_tracker_config_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_vehicle_tracker_config
    ADD CONSTRAINT flt_vehicle_tracker_config_pkey PRIMARY KEY (vehicle_id);


--
-- Name: flt_vehicles flt_vehicles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_vehicles
    ADD CONSTRAINT flt_vehicles_pkey PRIMARY KEY (id);


--
-- Name: flt_vehicles flt_vehicles_tenant_id_plate_number_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_vehicles
    ADD CONSTRAINT flt_vehicles_tenant_id_plate_number_key UNIQUE (tenant_id, plate_number);


--
-- Name: flt_vehicles flt_vehicles_tenant_id_qr_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_vehicles
    ADD CONSTRAINT flt_vehicles_tenant_id_qr_code_key UNIQUE (tenant_id, qr_code);


--
-- Name: flt_warranties flt_warranties_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_warranties
    ADD CONSTRAINT flt_warranties_pkey PRIMARY KEY (id);


--
-- Name: geo_geofence_alerts geo_geofence_alerts_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.geo_geofence_alerts
    ADD CONSTRAINT geo_geofence_alerts_pkey PRIMARY KEY (id);


--
-- Name: geo_geofences geo_geofences_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.geo_geofences
    ADD CONSTRAINT geo_geofences_pkey PRIMARY KEY (id);


--
-- Name: geo_telemetry_locations geo_telemetry_locations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.geo_telemetry_locations
    ADD CONSTRAINT geo_telemetry_locations_pkey PRIMARY KEY (id);


--
-- Name: ops_driver_acknowledgements ops_driver_ack_uq; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_driver_acknowledgements
    ADD CONSTRAINT ops_driver_ack_uq UNIQUE (tenant_id, task_kind, task_id, driver_user_id);


--
-- Name: ops_driver_acknowledgements ops_driver_acknowledgements_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_driver_acknowledgements
    ADD CONSTRAINT ops_driver_acknowledgements_pkey PRIMARY KEY (id);


--
-- Name: ops_driver_expense_reports ops_driver_expense_reports_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_driver_expense_reports
    ADD CONSTRAINT ops_driver_expense_reports_pkey PRIMARY KEY (id);


--
-- Name: ops_incident_reports ops_incident_reports_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_incident_reports
    ADD CONSTRAINT ops_incident_reports_pkey PRIMARY KEY (id);


--
-- Name: ops_inspection_templates ops_inspection_templates_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_inspection_templates
    ADD CONSTRAINT ops_inspection_templates_pkey PRIMARY KEY (id);


--
-- Name: ops_inspection_templates ops_inspection_templates_tenant_id_vehicle_category_item_co_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_inspection_templates
    ADD CONSTRAINT ops_inspection_templates_tenant_id_vehicle_category_item_co_key UNIQUE (tenant_id, vehicle_category, item_code);


--
-- Name: ops_issues ops_issues_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_issues
    ADD CONSTRAINT ops_issues_pkey PRIMARY KEY (id);


--
-- Name: ops_issues ops_issues_tenant_id_issue_number_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_issues
    ADD CONSTRAINT ops_issues_tenant_id_issue_number_key UNIQUE (tenant_id, issue_number);


--
-- Name: ops_parts_inventory ops_parts_inventory_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_parts_inventory
    ADD CONSTRAINT ops_parts_inventory_pkey PRIMARY KEY (id);


--
-- Name: ops_parts_inventory ops_parts_inventory_tenant_id_sku_pool_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_parts_inventory
    ADD CONSTRAINT ops_parts_inventory_tenant_id_sku_pool_id_key UNIQUE (tenant_id, sku, pool_id);


--
-- Name: ops_purchase_orders ops_purchase_orders_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_purchase_orders
    ADD CONSTRAINT ops_purchase_orders_pkey PRIMARY KEY (id);


--
-- Name: ops_purchase_orders ops_purchase_orders_tenant_id_po_number_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_purchase_orders
    ADD CONSTRAINT ops_purchase_orders_tenant_id_po_number_key UNIQUE (tenant_id, po_number);


--
-- Name: ops_smart_uploads ops_smart_uploads_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_smart_uploads
    ADD CONSTRAINT ops_smart_uploads_pkey PRIMARY KEY (id);


--
-- Name: ops_traffic_fines ops_traffic_fines_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_traffic_fines
    ADD CONSTRAINT ops_traffic_fines_pkey PRIMARY KEY (id);


--
-- Name: ops_trip_expenses ops_trip_expenses_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_trip_expenses
    ADD CONSTRAINT ops_trip_expenses_pkey PRIMARY KEY (id);


--
-- Name: ops_vehicle_handovers ops_vehicle_handovers_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_vehicle_handovers
    ADD CONSTRAINT ops_vehicle_handovers_pkey PRIMARY KEY (id);


--
-- Name: ops_work_order_items ops_work_order_items_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_work_order_items
    ADD CONSTRAINT ops_work_order_items_pkey PRIMARY KEY (id);


--
-- Name: ops_work_orders ops_work_orders_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_work_orders
    ADD CONSTRAINT ops_work_orders_pkey PRIMARY KEY (id);


--
-- Name: sys_approval_delegations sys_approval_delegations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_approval_delegations
    ADD CONSTRAINT sys_approval_delegations_pkey PRIMARY KEY (id);


--
-- Name: sys_comm_delivery_logs sys_comm_delivery_logs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_comm_delivery_logs
    ADD CONSTRAINT sys_comm_delivery_logs_pkey PRIMARY KEY (id);


--
-- Name: sys_communication_settings sys_communication_settings_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_communication_settings
    ADD CONSTRAINT sys_communication_settings_pkey PRIMARY KEY (tenant_id);


--
-- Name: sys_custom_field_defs sys_custom_field_defs_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_custom_field_defs
    ADD CONSTRAINT sys_custom_field_defs_pkey PRIMARY KEY (id);


--
-- Name: sys_custom_field_defs sys_custom_field_defs_tenant_id_entity_type_field_key_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_custom_field_defs
    ADD CONSTRAINT sys_custom_field_defs_tenant_id_entity_type_field_key_key UNIQUE (tenant_id, entity_type, field_key);


--
-- Name: sys_custom_field_values sys_custom_field_values_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_custom_field_values
    ADD CONSTRAINT sys_custom_field_values_pkey PRIMARY KEY (id);


--
-- Name: sys_custom_field_values sys_custom_field_values_tenant_id_entity_type_entity_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_custom_field_values
    ADD CONSTRAINT sys_custom_field_values_tenant_id_entity_type_entity_id_key UNIQUE (tenant_id, entity_type, entity_id);


--
-- Name: sys_driver_notifications sys_driver_notifications_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_driver_notifications
    ADD CONSTRAINT sys_driver_notifications_pkey PRIMARY KEY (id);


--
-- Name: sys_erp_outbox sys_erp_outbox_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_erp_outbox
    ADD CONSTRAINT sys_erp_outbox_pkey PRIMARY KEY (id);


--
-- Name: sys_erp_outbox sys_erp_outbox_tenant_id_idempotency_key_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_erp_outbox
    ADD CONSTRAINT sys_erp_outbox_tenant_id_idempotency_key_key UNIQUE (tenant_id, idempotency_key);


--
-- Name: sys_integration_connectors sys_integration_connectors_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_integration_connectors
    ADD CONSTRAINT sys_integration_connectors_pkey PRIMARY KEY (id);


--
-- Name: sys_integration_connectors sys_integration_connectors_tenant_id_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_integration_connectors
    ADD CONSTRAINT sys_integration_connectors_tenant_id_code_key UNIQUE (tenant_id, code);


--
-- Name: sys_magic_links sys_magic_links_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_magic_links
    ADD CONSTRAINT sys_magic_links_pkey PRIMARY KEY (id);


--
-- Name: sys_magic_links sys_magic_links_token_hash_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_magic_links
    ADD CONSTRAINT sys_magic_links_token_hash_key UNIQUE (token_hash);


--
-- Name: sys_permissions sys_permissions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_permissions
    ADD CONSTRAINT sys_permissions_pkey PRIMARY KEY (code);


--
-- Name: sys_pools sys_pools_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_pools
    ADD CONSTRAINT sys_pools_pkey PRIMARY KEY (id);


--
-- Name: sys_pools sys_pools_tenant_id_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_pools
    ADD CONSTRAINT sys_pools_tenant_id_code_key UNIQUE (tenant_id, code);


--
-- Name: sys_reference_items sys_reference_items_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_reference_items
    ADD CONSTRAINT sys_reference_items_pkey PRIMARY KEY (id);


--
-- Name: sys_reference_items sys_reference_items_tenant_id_category_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_reference_items
    ADD CONSTRAINT sys_reference_items_tenant_id_category_code_key UNIQUE (tenant_id, category, code);


--
-- Name: sys_role_permissions sys_role_permissions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_role_permissions
    ADD CONSTRAINT sys_role_permissions_pkey PRIMARY KEY (id);


--
-- Name: sys_role_permissions sys_role_permissions_tenant_id_role_id_permission_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_role_permissions
    ADD CONSTRAINT sys_role_permissions_tenant_id_role_id_permission_code_key UNIQUE (tenant_id, role_id, permission_code);


--
-- Name: sys_roles sys_roles_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_roles
    ADD CONSTRAINT sys_roles_pkey PRIMARY KEY (id);


--
-- Name: sys_roles sys_roles_tenant_id_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_roles
    ADD CONSTRAINT sys_roles_tenant_id_code_key UNIQUE (tenant_id, code);


--
-- Name: sys_sop_policies sys_sop_policies_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_sop_policies
    ADD CONSTRAINT sys_sop_policies_pkey PRIMARY KEY (tenant_id);


--
-- Name: sys_tenant_policies sys_tenant_policies_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_tenant_policies
    ADD CONSTRAINT sys_tenant_policies_pkey PRIMARY KEY (tenant_id);


--
-- Name: sys_tenants sys_tenants_code_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_tenants
    ADD CONSTRAINT sys_tenants_code_key UNIQUE (code);


--
-- Name: sys_tenants sys_tenants_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_tenants
    ADD CONSTRAINT sys_tenants_pkey PRIMARY KEY (id);


--
-- Name: sys_user_accounts sys_user_accounts_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_user_accounts
    ADD CONSTRAINT sys_user_accounts_pkey PRIMARY KEY (id);


--
-- Name: sys_user_accounts sys_user_accounts_tenant_id_user_id_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_user_accounts
    ADD CONSTRAINT sys_user_accounts_tenant_id_user_id_key UNIQUE (tenant_id, user_id);


--
-- Name: sys_user_scopes sys_user_scopes_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_user_scopes
    ADD CONSTRAINT sys_user_scopes_pkey PRIMARY KEY (id);


--
-- Name: sys_user_sessions sys_user_sessions_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_user_sessions
    ADD CONSTRAINT sys_user_sessions_pkey PRIMARY KEY (id);


--
-- Name: sys_user_sessions sys_user_sessions_token_hash_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_user_sessions
    ADD CONSTRAINT sys_user_sessions_token_hash_key UNIQUE (token_hash);


--
-- Name: sys_webhook_deliveries sys_webhook_deliveries_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_webhook_deliveries
    ADD CONSTRAINT sys_webhook_deliveries_pkey PRIMARY KEY (id);


--
-- Name: sys_webhook_deliveries sys_webhook_deliveries_tenant_id_webhook_id_idempotency_key_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_webhook_deliveries
    ADD CONSTRAINT sys_webhook_deliveries_tenant_id_webhook_id_idempotency_key_key UNIQUE (tenant_id, webhook_id, idempotency_key);


--
-- Name: sys_webhooks sys_webhooks_endpoint_token_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_webhooks
    ADD CONSTRAINT sys_webhooks_endpoint_token_key UNIQUE (endpoint_token);


--
-- Name: sys_webhooks sys_webhooks_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_webhooks
    ADD CONSTRAINT sys_webhooks_pkey PRIMARY KEY (id);


--
-- Name: sys_workflow_rules sys_workflow_rules_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_workflow_rules
    ADD CONSTRAINT sys_workflow_rules_pkey PRIMARY KEY (id);


--
-- Name: idx_ast_assets_class_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ast_assets_class_status ON public.ast_assets USING btree (tenant_id, asset_class, operational_status) WHERE (is_active = true);


--
-- Name: idx_ast_assets_custodian; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ast_assets_custodian ON public.ast_assets USING btree (tenant_id, custodian_user_id) WHERE (is_active = true);


--
-- Name: idx_ast_assets_erp_loc; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ast_assets_erp_loc ON public.ast_assets USING btree (tenant_id, erp_en_id, erp_loc_id) WHERE (erp_ass_oid IS NOT NULL);


--
-- Name: idx_ast_opname_scans_exceptions; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ast_opname_scans_exceptions ON public.ast_opname_scans USING btree (tenant_id, session_id, found_status) WHERE ((found_status)::text <> 'MATCH'::text);


--
-- Name: idx_ast_opname_sessions_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ast_opname_sessions_status ON public.ast_opname_sessions USING btree (tenant_id, status, started_at DESC);


--
-- Name: idx_aud_compliance_open; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_aud_compliance_open ON public.aud_user_compliance_logs USING btree (tenant_id, audit_status, detected_at DESC) WHERE ((audit_status)::text = ANY ((ARRAY['OPEN'::character varying, 'VALID_VIOLATION'::character varying])::text[]));


--
-- Name: idx_aud_compliance_user_90d; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_aud_compliance_user_90d ON public.aud_user_compliance_logs USING btree (tenant_id, user_id, detected_at DESC);


--
-- Name: idx_aud_entity; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_aud_entity ON public.aud_audit_logs USING btree (entity_type, entity_id);


--
-- Name: idx_aud_module_action; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_aud_module_action ON public.aud_audit_logs USING btree (tenant_id, module, action);


--
-- Name: idx_aud_tenant_created; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_aud_tenant_created ON public.aud_audit_logs USING btree (tenant_id, created_at DESC);


--
-- Name: idx_bkg_approvals_pending; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_bkg_approvals_pending ON public.bkg_booking_approvals USING btree (approver_id, decision) WHERE (decision = 'PENDING'::public.approval_decision);


--
-- Name: idx_bkg_bookings_gate_pass; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_bkg_bookings_gate_pass ON public.bkg_bookings USING btree (tenant_id, gate_pass_qr) WHERE (gate_pass_qr IS NOT NULL);


--
-- Name: idx_bkg_bookings_parent; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_bkg_bookings_parent ON public.bkg_bookings USING btree (parent_booking_id) WHERE (parent_booking_id IS NOT NULL);


--
-- Name: idx_bkg_bookings_requester; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_bkg_bookings_requester ON public.bkg_bookings USING btree (requester_id, start_time DESC);


--
-- Name: idx_bkg_bookings_tenant_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_bkg_bookings_tenant_status ON public.bkg_bookings USING btree (tenant_id, status, start_time);


--
-- Name: idx_bkg_driver_assignments_driver; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_bkg_driver_assignments_driver ON public.bkg_driver_assignments USING btree (tenant_id, driver_id, start_time);


--
-- Name: idx_bkg_driver_assignments_tenant_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_bkg_driver_assignments_tenant_status ON public.bkg_driver_assignments USING btree (tenant_id, status, start_time);


--
-- Name: idx_bkg_sop_workflows_gps_watch; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_bkg_sop_workflows_gps_watch ON public.bkg_sop_workflows USING btree (sop_stage, requires_gps_tracking, last_telemetry_at) WHERE (((sop_stage)::text = 'CHECKED_OUT_ON_TRIP'::text) AND (requires_gps_tracking = true));


--
-- Name: idx_bkg_sop_workflows_key_watch; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_bkg_sop_workflows_key_watch ON public.bkg_sop_workflows USING btree (sop_stage, gate_returned_at) WHERE (((sop_stage)::text = ANY ((ARRAY['RETURNED_AT_GATE'::character varying, 'POSTCHECK_DONE_AWAITING_KEY'::character varying])::text[])) AND (keys_returned_at IS NULL));


--
-- Name: idx_bkg_sop_workflows_stage; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_bkg_sop_workflows_stage ON public.bkg_sop_workflows USING btree (tenant_id, sop_stage, updated_at DESC);


--
-- Name: idx_bkg_vehicle_hist_booking; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_bkg_vehicle_hist_booking ON public.bkg_booking_vehicle_history USING btree (booking_id);


--
-- Name: idx_emp_driver_schedules_range; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_emp_driver_schedules_range ON public.emp_driver_schedules USING gist (driver_id, time_range);


--
-- Name: idx_emp_user_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_emp_user_status ON public.emp_user USING btree (tenant_id, status);


--
-- Name: idx_emp_user_supervisor; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_emp_user_supervisor ON public.emp_user USING btree (supervisor_id);


--
-- Name: idx_flt_equipment_vehicle; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_flt_equipment_vehicle ON public.flt_equipment USING btree (tenant_id, assigned_vehicle_id) WHERE (is_active = true);


--
-- Name: idx_flt_fleet_cards_vehicle; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_flt_fleet_cards_vehicle ON public.flt_fleet_cards USING btree (vehicle_id);


--
-- Name: idx_flt_maint_prog_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_flt_maint_prog_status ON public.flt_maintenance_programs USING btree (tenant_id, status, responsibility) WHERE (is_active = true);


--
-- Name: idx_flt_maint_prog_vehicle; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_flt_maint_prog_vehicle ON public.flt_maintenance_programs USING btree (tenant_id, vehicle_id, is_active, next_due_date);


--
-- Name: idx_flt_med_rec_vehicle; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_flt_med_rec_vehicle ON public.flt_vehicle_medical_records USING btree (tenant_id, vehicle_id, performed_date DESC, created_at DESC);


--
-- Name: idx_flt_tire_logs_tire; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_flt_tire_logs_tire ON public.flt_tire_logs USING btree (tenant_id, tire_id, performed_at DESC);


--
-- Name: idx_flt_tires_vehicle; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_flt_tires_vehicle ON public.flt_tires USING btree (tenant_id, vehicle_id, status);


--
-- Name: idx_flt_vehicle_docs_expiry; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_flt_vehicle_docs_expiry ON public.flt_vehicle_documents USING btree (tenant_id, expiry_date);


--
-- Name: idx_flt_vehicles_contract_end; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_flt_vehicles_contract_end ON public.flt_vehicles USING btree (contract_end_date) WHERE (ownership_type = 'RENTED'::public.vehicle_ownership);


--
-- Name: idx_flt_vehicles_pool_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_flt_vehicles_pool_status ON public.flt_vehicles USING btree (tenant_id, current_pool_id, status);


--
-- Name: idx_flt_vehicles_vendor; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_flt_vehicles_vendor ON public.flt_vehicles USING btree (vendor_id) WHERE (ownership_type = 'RENTED'::public.vehicle_ownership);


--
-- Name: idx_flt_warranties_vehicle; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_flt_warranties_vehicle ON public.flt_warranties USING btree (tenant_id, vehicle_id, is_active, valid_until_date);


--
-- Name: idx_geo_alerts_unacked; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_geo_alerts_unacked ON public.geo_geofence_alerts USING btree (tenant_id, created_at DESC) WHERE (acknowledged_by IS NULL);


--
-- Name: idx_geo_geofences_area; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_geo_geofences_area ON public.geo_geofences USING gist (area);


--
-- Name: idx_geo_telemetry_pos; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_geo_telemetry_pos ON public.geo_telemetry_locations USING gist ("position");


--
-- Name: idx_geo_telemetry_vehicle_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_geo_telemetry_vehicle_time ON public.geo_telemetry_locations USING btree (vehicle_id, recorded_at DESC);


--
-- Name: idx_ops_driver_ack_driver_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ops_driver_ack_driver_status ON public.ops_driver_acknowledgements USING btree (tenant_id, driver_user_id, ack_status);


--
-- Name: idx_ops_driver_ack_task; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ops_driver_ack_task ON public.ops_driver_acknowledgements USING btree (tenant_id, task_kind, task_id);


--
-- Name: idx_ops_driver_expense_reports_assignment; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ops_driver_expense_reports_assignment ON public.ops_driver_expense_reports USING btree (tenant_id, driver_assignment_id);


--
-- Name: idx_ops_driver_expense_reports_booking; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ops_driver_expense_reports_booking ON public.ops_driver_expense_reports USING btree (tenant_id, booking_id);


--
-- Name: idx_ops_driver_expense_reports_driver_date; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ops_driver_expense_reports_driver_date ON public.ops_driver_expense_reports USING btree (tenant_id, driver_user_id, expense_date DESC);


--
-- Name: idx_ops_expenses_booking; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ops_expenses_booking ON public.ops_trip_expenses USING btree (booking_id);


--
-- Name: idx_ops_expenses_vehicle; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ops_expenses_vehicle ON public.ops_trip_expenses USING btree (vehicle_id, created_at DESC);


--
-- Name: idx_ops_fines_vehicle_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ops_fines_vehicle_time ON public.ops_traffic_fines USING btree (vehicle_id, violation_at DESC);


--
-- Name: idx_ops_handovers_booking; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ops_handovers_booking ON public.ops_vehicle_handovers USING btree (booking_id, handover_type);


--
-- Name: idx_ops_incidents_vehicle; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ops_incidents_vehicle ON public.ops_incident_reports USING btree (vehicle_id, occurred_at DESC);


--
-- Name: idx_ops_inspection_cat; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ops_inspection_cat ON public.ops_inspection_templates USING btree (tenant_id, vehicle_category, sort_order);


--
-- Name: idx_ops_issues_triage; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ops_issues_triage ON public.ops_issues USING btree (tenant_id, status, priority, created_at DESC);


--
-- Name: idx_ops_issues_vehicle; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ops_issues_vehicle ON public.ops_issues USING btree (tenant_id, vehicle_id, status);


--
-- Name: idx_ops_parts_low_stock; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ops_parts_low_stock ON public.ops_parts_inventory USING btree (tenant_id, pool_id) WHERE ((is_active = true) AND (stock_qty <= min_stock_qty));


--
-- Name: idx_ops_po_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ops_po_status ON public.ops_purchase_orders USING btree (tenant_id, status, created_at DESC);


--
-- Name: idx_ops_smart_uploads_queue; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ops_smart_uploads_queue ON public.ops_smart_uploads USING btree (tenant_id, status, created_at DESC);


--
-- Name: idx_ops_wo_items_wo; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ops_wo_items_wo ON public.ops_work_order_items USING btree (tenant_id, work_order_id);


--
-- Name: idx_ops_work_orders_range; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_ops_work_orders_range ON public.ops_work_orders USING gist (vehicle_id, blocked_range) WHERE (status = ANY (ARRAY['OPEN'::public.work_order_status, 'IN_PROGRESS'::public.work_order_status, 'WAITING_PARTS'::public.work_order_status]));


--
-- Name: idx_sys_cf_values_gin; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_sys_cf_values_gin ON public.sys_custom_field_values USING gin (values_json);


--
-- Name: idx_sys_comm_logs_tenant_time; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_sys_comm_logs_tenant_time ON public.sys_comm_delivery_logs USING btree (tenant_id, created_at DESC);


--
-- Name: idx_sys_delegations_active; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_sys_delegations_active ON public.sys_approval_delegations USING btree (tenant_id, delegator_user_id, valid_from, valid_until) WHERE (is_active = true);


--
-- Name: idx_sys_driver_notifications_feed; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_sys_driver_notifications_feed ON public.sys_driver_notifications USING btree (tenant_id, driver_user_id, is_read, created_at DESC);


--
-- Name: idx_sys_erp_outbox_worker; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_sys_erp_outbox_worker ON public.sys_erp_outbox USING btree (status, next_retry_at) WHERE ((status)::text = ANY ((ARRAY['PENDING'::character varying, 'FAILED'::character varying])::text[]));


--
-- Name: idx_sys_magic_links_lookup; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_sys_magic_links_lookup ON public.sys_magic_links USING btree (tenant_id, booking_id, purpose, expires_at DESC);


--
-- Name: idx_sys_pools_location; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_sys_pools_location ON public.sys_pools USING gist (location);


--
-- Name: idx_sys_ref_items_cat; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_sys_ref_items_cat ON public.sys_reference_items USING btree (tenant_id, category, is_active, sort_order);


--
-- Name: idx_sys_role_perms_lookup; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_sys_role_perms_lookup ON public.sys_role_permissions USING btree (tenant_id, role_id);


--
-- Name: idx_sys_roles_tenant_active; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_sys_roles_tenant_active ON public.sys_roles USING btree (tenant_id, is_active);


--
-- Name: idx_sys_user_accounts_status; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_sys_user_accounts_status ON public.sys_user_accounts USING btree (tenant_id, access_status);


--
-- Name: idx_sys_user_scopes_lookup; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_sys_user_scopes_lookup ON public.sys_user_scopes USING btree (tenant_id, user_id, is_active);


--
-- Name: idx_sys_user_sessions_family; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_sys_user_sessions_family ON public.sys_user_sessions USING btree (tenant_id, token_family_id) WHERE (revoked_at IS NULL);


--
-- Name: idx_sys_user_sessions_tenant_user; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_sys_user_sessions_tenant_user ON public.sys_user_sessions USING btree (tenant_id, user_id) WHERE (revoked_at IS NULL);


--
-- Name: idx_sys_webhook_deliveries_log; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_sys_webhook_deliveries_log ON public.sys_webhook_deliveries USING btree (tenant_id, webhook_id, created_at DESC);


--
-- Name: idx_sys_webhook_deliveries_retry; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_sys_webhook_deliveries_retry ON public.sys_webhook_deliveries USING btree (status, next_retry_at) WHERE ((status)::text = ANY ((ARRAY['PENDING'::character varying, 'RETRYING'::character varying])::text[]));


--
-- Name: idx_sys_workflow_rules_trigger; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX idx_sys_workflow_rules_trigger ON public.sys_workflow_rules USING btree (tenant_id, trigger_event, is_active, priority);


--
-- Name: uq_ast_assets_tenant_equipment; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_ast_assets_tenant_equipment ON public.ast_assets USING btree (tenant_id, equipment_id) WHERE (equipment_id IS NOT NULL);


--
-- Name: uq_flt_maint_prog_vehicle_type; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_flt_maint_prog_vehicle_type ON public.flt_maintenance_programs USING btree (tenant_id, vehicle_id, program_type) WHERE (is_active = true);


--
-- Name: uq_sys_user_scopes_assignment; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX uq_sys_user_scopes_assignment ON public.sys_user_scopes USING btree (tenant_id, user_id, role_code, scope_type, pool_id, department_code, ownership_type) NULLS NOT DISTINCT WHERE (is_active = true);


--
-- Name: aud_audit_logs trg_aud_audit_logs_immutable; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_aud_audit_logs_immutable BEFORE DELETE OR UPDATE ON public.aud_audit_logs FOR EACH ROW EXECUTE FUNCTION public.fn_prevent_audit_mutation();


--
-- Name: bkg_bookings trg_bkg_bookings_updated; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_bkg_bookings_updated BEFORE UPDATE ON public.bkg_bookings FOR EACH ROW EXECUTE FUNCTION public.fn_set_updated_at();


--
-- Name: bkg_driver_assignments trg_bkg_driver_assignments_updated; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_bkg_driver_assignments_updated BEFORE UPDATE ON public.bkg_driver_assignments FOR EACH ROW EXECUTE FUNCTION public.fn_set_updated_at();


--
-- Name: emp_driver trg_emp_driver_updated; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_emp_driver_updated BEFORE UPDATE ON public.emp_driver FOR EACH ROW EXECUTE FUNCTION public.fn_set_updated_at();


--
-- Name: emp_user trg_emp_user_updated; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_emp_user_updated BEFORE UPDATE ON public.emp_user FOR EACH ROW EXECUTE FUNCTION public.fn_set_updated_at();


--
-- Name: flt_fleet_cards trg_flt_fleet_cards_updated; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_flt_fleet_cards_updated BEFORE UPDATE ON public.flt_fleet_cards FOR EACH ROW EXECUTE FUNCTION public.fn_set_updated_at();


--
-- Name: flt_maintenance_programs trg_flt_maintenance_programs_updated; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_flt_maintenance_programs_updated BEFORE UPDATE ON public.flt_maintenance_programs FOR EACH ROW EXECUTE FUNCTION public.fn_set_updated_at();


--
-- Name: flt_rental_vendors trg_flt_rental_vendors_updated; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_flt_rental_vendors_updated BEFORE UPDATE ON public.flt_rental_vendors FOR EACH ROW EXECUTE FUNCTION public.fn_set_updated_at();


--
-- Name: flt_vehicle_documents trg_flt_vehicle_documents_updated; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_flt_vehicle_documents_updated BEFORE UPDATE ON public.flt_vehicle_documents FOR EACH ROW EXECUTE FUNCTION public.fn_set_updated_at();


--
-- Name: flt_vehicles trg_flt_vehicles_updated; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_flt_vehicles_updated BEFORE UPDATE ON public.flt_vehicles FOR EACH ROW EXECUTE FUNCTION public.fn_set_updated_at();


--
-- Name: geo_geofences trg_geo_geofences_updated; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_geo_geofences_updated BEFORE UPDATE ON public.geo_geofences FOR EACH ROW EXECUTE FUNCTION public.fn_set_updated_at();


--
-- Name: ops_driver_acknowledgements trg_ops_driver_acknowledgements_updated; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_ops_driver_acknowledgements_updated BEFORE UPDATE ON public.ops_driver_acknowledgements FOR EACH ROW EXECUTE FUNCTION public.fn_set_updated_at();


--
-- Name: ops_driver_expense_reports trg_ops_driver_expense_reports_updated; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_ops_driver_expense_reports_updated BEFORE UPDATE ON public.ops_driver_expense_reports FOR EACH ROW EXECUTE FUNCTION public.fn_set_updated_at();


--
-- Name: ops_work_orders trg_ops_work_orders_updated; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_ops_work_orders_updated BEFORE UPDATE ON public.ops_work_orders FOR EACH ROW EXECUTE FUNCTION public.fn_set_updated_at();


--
-- Name: sys_pools trg_sys_pools_updated; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_sys_pools_updated BEFORE UPDATE ON public.sys_pools FOR EACH ROW EXECUTE FUNCTION public.fn_set_updated_at();


--
-- Name: sys_tenant_policies trg_sys_tenant_policies_updated; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_sys_tenant_policies_updated BEFORE UPDATE ON public.sys_tenant_policies FOR EACH ROW EXECUTE FUNCTION public.fn_set_updated_at();


--
-- Name: sys_tenants trg_sys_tenants_updated; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER trg_sys_tenants_updated BEFORE UPDATE ON public.sys_tenants FOR EACH ROW EXECUTE FUNCTION public.fn_set_updated_at();


--
-- Name: ast_assets ast_assets_custodian_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ast_assets
    ADD CONSTRAINT ast_assets_custodian_user_id_fkey FOREIGN KEY (custodian_user_id) REFERENCES public.emp_user(id) ON DELETE SET NULL;


--
-- Name: ast_assets ast_assets_equipment_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ast_assets
    ADD CONSTRAINT ast_assets_equipment_id_fkey FOREIGN KEY (equipment_id) REFERENCES public.flt_equipment(id) ON DELETE SET NULL;


--
-- Name: ast_assets ast_assets_pool_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ast_assets
    ADD CONSTRAINT ast_assets_pool_id_fkey FOREIGN KEY (pool_id) REFERENCES public.sys_pools(id) ON DELETE SET NULL;


--
-- Name: ast_assets ast_assets_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ast_assets
    ADD CONSTRAINT ast_assets_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: ast_assets ast_assets_vehicle_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ast_assets
    ADD CONSTRAINT ast_assets_vehicle_id_fkey FOREIGN KEY (vehicle_id) REFERENCES public.flt_vehicles(id) ON DELETE SET NULL;


--
-- Name: ast_opname_scans ast_opname_scans_actual_custodian_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ast_opname_scans
    ADD CONSTRAINT ast_opname_scans_actual_custodian_user_id_fkey FOREIGN KEY (actual_custodian_user_id) REFERENCES public.emp_user(id) ON DELETE SET NULL;


--
-- Name: ast_opname_scans ast_opname_scans_actual_pool_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ast_opname_scans
    ADD CONSTRAINT ast_opname_scans_actual_pool_id_fkey FOREIGN KEY (actual_pool_id) REFERENCES public.sys_pools(id) ON DELETE SET NULL;


--
-- Name: ast_opname_scans ast_opname_scans_asset_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ast_opname_scans
    ADD CONSTRAINT ast_opname_scans_asset_id_fkey FOREIGN KEY (asset_id) REFERENCES public.ast_assets(id) ON DELETE CASCADE;


--
-- Name: ast_opname_scans ast_opname_scans_scanned_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ast_opname_scans
    ADD CONSTRAINT ast_opname_scans_scanned_by_fkey FOREIGN KEY (scanned_by) REFERENCES public.emp_user(id) ON DELETE RESTRICT;


--
-- Name: ast_opname_scans ast_opname_scans_session_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ast_opname_scans
    ADD CONSTRAINT ast_opname_scans_session_id_fkey FOREIGN KEY (session_id) REFERENCES public.ast_opname_sessions(id) ON DELETE CASCADE;


--
-- Name: ast_opname_scans ast_opname_scans_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ast_opname_scans
    ADD CONSTRAINT ast_opname_scans_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: ast_opname_sessions ast_opname_sessions_created_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ast_opname_sessions
    ADD CONSTRAINT ast_opname_sessions_created_by_fkey FOREIGN KEY (created_by) REFERENCES public.emp_user(id) ON DELETE RESTRICT;


--
-- Name: ast_opname_sessions ast_opname_sessions_pool_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ast_opname_sessions
    ADD CONSTRAINT ast_opname_sessions_pool_id_fkey FOREIGN KEY (pool_id) REFERENCES public.sys_pools(id) ON DELETE SET NULL;


--
-- Name: ast_opname_sessions ast_opname_sessions_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ast_opname_sessions
    ADD CONSTRAINT ast_opname_sessions_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: aud_audit_logs aud_audit_logs_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.aud_audit_logs
    ADD CONSTRAINT aud_audit_logs_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id);


--
-- Name: aud_user_compliance_logs aud_user_compliance_logs_booking_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.aud_user_compliance_logs
    ADD CONSTRAINT aud_user_compliance_logs_booking_id_fkey FOREIGN KEY (booking_id) REFERENCES public.bkg_bookings(id) ON DELETE SET NULL;


--
-- Name: aud_user_compliance_logs aud_user_compliance_logs_reviewed_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.aud_user_compliance_logs
    ADD CONSTRAINT aud_user_compliance_logs_reviewed_by_fkey FOREIGN KEY (reviewed_by) REFERENCES public.emp_user(id) ON DELETE SET NULL;


--
-- Name: aud_user_compliance_logs aud_user_compliance_logs_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.aud_user_compliance_logs
    ADD CONSTRAINT aud_user_compliance_logs_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: aud_user_compliance_logs aud_user_compliance_logs_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.aud_user_compliance_logs
    ADD CONSTRAINT aud_user_compliance_logs_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.emp_user(id) ON DELETE CASCADE;


--
-- Name: aud_user_compliance_logs aud_user_compliance_logs_vehicle_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.aud_user_compliance_logs
    ADD CONSTRAINT aud_user_compliance_logs_vehicle_id_fkey FOREIGN KEY (vehicle_id) REFERENCES public.flt_vehicles(id) ON DELETE SET NULL;


--
-- Name: bkg_booking_approvals bkg_booking_approvals_approver_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_booking_approvals
    ADD CONSTRAINT bkg_booking_approvals_approver_id_fkey FOREIGN KEY (approver_id) REFERENCES public.emp_user(id);


--
-- Name: bkg_booking_approvals bkg_booking_approvals_booking_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_booking_approvals
    ADD CONSTRAINT bkg_booking_approvals_booking_id_fkey FOREIGN KEY (booking_id) REFERENCES public.bkg_bookings(id) ON DELETE CASCADE;


--
-- Name: bkg_booking_approvals bkg_booking_approvals_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_booking_approvals
    ADD CONSTRAINT bkg_booking_approvals_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id);


--
-- Name: bkg_booking_vehicle_history bkg_booking_vehicle_history_booking_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_booking_vehicle_history
    ADD CONSTRAINT bkg_booking_vehicle_history_booking_id_fkey FOREIGN KEY (booking_id) REFERENCES public.bkg_bookings(id);


--
-- Name: bkg_booking_vehicle_history bkg_booking_vehicle_history_changed_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_booking_vehicle_history
    ADD CONSTRAINT bkg_booking_vehicle_history_changed_by_fkey FOREIGN KEY (changed_by) REFERENCES public.emp_user(id);


--
-- Name: bkg_booking_vehicle_history bkg_booking_vehicle_history_new_vehicle_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_booking_vehicle_history
    ADD CONSTRAINT bkg_booking_vehicle_history_new_vehicle_id_fkey FOREIGN KEY (new_vehicle_id) REFERENCES public.flt_vehicles(id);


--
-- Name: bkg_booking_vehicle_history bkg_booking_vehicle_history_old_vehicle_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_booking_vehicle_history
    ADD CONSTRAINT bkg_booking_vehicle_history_old_vehicle_id_fkey FOREIGN KEY (old_vehicle_id) REFERENCES public.flt_vehicles(id);


--
-- Name: bkg_booking_vehicle_history bkg_booking_vehicle_history_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_booking_vehicle_history
    ADD CONSTRAINT bkg_booking_vehicle_history_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id);


--
-- Name: bkg_bookings bkg_bookings_internal_driver_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_bookings
    ADD CONSTRAINT bkg_bookings_internal_driver_id_fkey FOREIGN KEY (internal_driver_id) REFERENCES public.emp_driver(id);


--
-- Name: bkg_bookings bkg_bookings_override_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_bookings
    ADD CONSTRAINT bkg_bookings_override_by_fkey FOREIGN KEY (override_by) REFERENCES public.emp_user(id);


--
-- Name: bkg_bookings bkg_bookings_parent_booking_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_bookings
    ADD CONSTRAINT bkg_bookings_parent_booking_id_fkey FOREIGN KEY (parent_booking_id) REFERENCES public.bkg_bookings(id);


--
-- Name: bkg_bookings bkg_bookings_pickup_pool_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_bookings
    ADD CONSTRAINT bkg_bookings_pickup_pool_id_fkey FOREIGN KEY (pickup_pool_id) REFERENCES public.sys_pools(id);


--
-- Name: bkg_bookings bkg_bookings_requester_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_bookings
    ADD CONSTRAINT bkg_bookings_requester_id_fkey FOREIGN KEY (requester_id) REFERENCES public.emp_user(id);


--
-- Name: bkg_bookings bkg_bookings_return_pool_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_bookings
    ADD CONSTRAINT bkg_bookings_return_pool_id_fkey FOREIGN KEY (return_pool_id) REFERENCES public.sys_pools(id);


--
-- Name: bkg_bookings bkg_bookings_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_bookings
    ADD CONSTRAINT bkg_bookings_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id);


--
-- Name: bkg_bookings bkg_bookings_vehicle_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_bookings
    ADD CONSTRAINT bkg_bookings_vehicle_id_fkey FOREIGN KEY (vehicle_id) REFERENCES public.flt_vehicles(id);


--
-- Name: bkg_driver_assignments bkg_driver_assignments_assigned_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_driver_assignments
    ADD CONSTRAINT bkg_driver_assignments_assigned_by_fkey FOREIGN KEY (assigned_by) REFERENCES public.emp_user(id) ON DELETE RESTRICT;


--
-- Name: bkg_driver_assignments bkg_driver_assignments_driver_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_driver_assignments
    ADD CONSTRAINT bkg_driver_assignments_driver_id_fkey FOREIGN KEY (driver_id) REFERENCES public.emp_driver(id) ON DELETE RESTRICT;


--
-- Name: bkg_driver_assignments bkg_driver_assignments_requester_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_driver_assignments
    ADD CONSTRAINT bkg_driver_assignments_requester_id_fkey FOREIGN KEY (requester_id) REFERENCES public.emp_user(id) ON DELETE RESTRICT;


--
-- Name: bkg_driver_assignments bkg_driver_assignments_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_driver_assignments
    ADD CONSTRAINT bkg_driver_assignments_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: bkg_sop_workflows bkg_sop_workflows_booking_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_sop_workflows
    ADD CONSTRAINT bkg_sop_workflows_booking_id_fkey FOREIGN KEY (booking_id) REFERENCES public.bkg_bookings(id) ON DELETE CASCADE;


--
-- Name: bkg_sop_workflows bkg_sop_workflows_gate_checkout_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_sop_workflows
    ADD CONSTRAINT bkg_sop_workflows_gate_checkout_by_fkey FOREIGN KEY (gate_checkout_by) REFERENCES public.emp_user(id) ON DELETE SET NULL;


--
-- Name: bkg_sop_workflows bkg_sop_workflows_gate_returned_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_sop_workflows
    ADD CONSTRAINT bkg_sop_workflows_gate_returned_by_fkey FOREIGN KEY (gate_returned_by) REFERENCES public.emp_user(id) ON DELETE SET NULL;


--
-- Name: bkg_sop_workflows bkg_sop_workflows_keys_received_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_sop_workflows
    ADD CONSTRAINT bkg_sop_workflows_keys_received_by_fkey FOREIGN KEY (keys_received_by) REFERENCES public.emp_user(id) ON DELETE SET NULL;


--
-- Name: bkg_sop_workflows bkg_sop_workflows_post_checkin_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_sop_workflows
    ADD CONSTRAINT bkg_sop_workflows_post_checkin_by_fkey FOREIGN KEY (post_checkin_by) REFERENCES public.emp_user(id) ON DELETE SET NULL;


--
-- Name: bkg_sop_workflows bkg_sop_workflows_pre_checkout_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_sop_workflows
    ADD CONSTRAINT bkg_sop_workflows_pre_checkout_by_fkey FOREIGN KEY (pre_checkout_by) REFERENCES public.emp_user(id) ON DELETE SET NULL;


--
-- Name: bkg_sop_workflows bkg_sop_workflows_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.bkg_sop_workflows
    ADD CONSTRAINT bkg_sop_workflows_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: emp_driver emp_driver_home_pool_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.emp_driver
    ADD CONSTRAINT emp_driver_home_pool_id_fkey FOREIGN KEY (home_pool_id) REFERENCES public.sys_pools(id);


--
-- Name: emp_driver_schedules emp_driver_schedules_driver_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.emp_driver_schedules
    ADD CONSTRAINT emp_driver_schedules_driver_id_fkey FOREIGN KEY (driver_id) REFERENCES public.emp_driver(id);


--
-- Name: emp_driver_schedules emp_driver_schedules_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.emp_driver_schedules
    ADD CONSTRAINT emp_driver_schedules_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id);


--
-- Name: emp_driver emp_driver_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.emp_driver
    ADD CONSTRAINT emp_driver_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id);


--
-- Name: emp_driver emp_driver_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.emp_driver
    ADD CONSTRAINT emp_driver_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.emp_user(id);


--
-- Name: emp_user emp_user_delegate_approver_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.emp_user
    ADD CONSTRAINT emp_user_delegate_approver_id_fkey FOREIGN KEY (delegate_approver_id) REFERENCES public.emp_user(id);


--
-- Name: emp_user emp_user_supervisor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.emp_user
    ADD CONSTRAINT emp_user_supervisor_id_fkey FOREIGN KEY (supervisor_id) REFERENCES public.emp_user(id);


--
-- Name: emp_user emp_user_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.emp_user
    ADD CONSTRAINT emp_user_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id);


--
-- Name: flt_equipment flt_equipment_assigned_employee_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_equipment
    ADD CONSTRAINT flt_equipment_assigned_employee_id_fkey FOREIGN KEY (assigned_employee_id) REFERENCES public.emp_user(id) ON DELETE SET NULL;


--
-- Name: flt_equipment flt_equipment_assigned_pool_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_equipment
    ADD CONSTRAINT flt_equipment_assigned_pool_id_fkey FOREIGN KEY (assigned_pool_id) REFERENCES public.sys_pools(id) ON DELETE SET NULL;


--
-- Name: flt_equipment flt_equipment_assigned_vehicle_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_equipment
    ADD CONSTRAINT flt_equipment_assigned_vehicle_id_fkey FOREIGN KEY (assigned_vehicle_id) REFERENCES public.flt_vehicles(id) ON DELETE SET NULL;


--
-- Name: flt_equipment flt_equipment_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_equipment
    ADD CONSTRAINT flt_equipment_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: flt_fleet_cards flt_fleet_cards_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_fleet_cards
    ADD CONSTRAINT flt_fleet_cards_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id);


--
-- Name: flt_fleet_cards flt_fleet_cards_vehicle_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_fleet_cards
    ADD CONSTRAINT flt_fleet_cards_vehicle_id_fkey FOREIGN KEY (vehicle_id) REFERENCES public.flt_vehicles(id);


--
-- Name: flt_lifecycle_policies flt_lifecycle_policies_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_lifecycle_policies
    ADD CONSTRAINT flt_lifecycle_policies_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: flt_maintenance_programs flt_maintenance_programs_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_maintenance_programs
    ADD CONSTRAINT flt_maintenance_programs_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: flt_maintenance_programs flt_maintenance_programs_vehicle_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_maintenance_programs
    ADD CONSTRAINT flt_maintenance_programs_vehicle_id_fkey FOREIGN KEY (vehicle_id) REFERENCES public.flt_vehicles(id) ON DELETE CASCADE;


--
-- Name: flt_maintenance_programs flt_maintenance_programs_vendor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_maintenance_programs
    ADD CONSTRAINT flt_maintenance_programs_vendor_id_fkey FOREIGN KEY (vendor_id) REFERENCES public.flt_rental_vendors(id) ON DELETE SET NULL;


--
-- Name: flt_rental_vendors flt_rental_vendors_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_rental_vendors
    ADD CONSTRAINT flt_rental_vendors_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id);


--
-- Name: flt_tire_logs flt_tire_logs_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_tire_logs
    ADD CONSTRAINT flt_tire_logs_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: flt_tire_logs flt_tire_logs_tire_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_tire_logs
    ADD CONSTRAINT flt_tire_logs_tire_id_fkey FOREIGN KEY (tire_id) REFERENCES public.flt_tires(id) ON DELETE CASCADE;


--
-- Name: flt_tire_logs flt_tire_logs_vehicle_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_tire_logs
    ADD CONSTRAINT flt_tire_logs_vehicle_id_fkey FOREIGN KEY (vehicle_id) REFERENCES public.flt_vehicles(id) ON DELETE SET NULL;


--
-- Name: flt_tires flt_tires_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_tires
    ADD CONSTRAINT flt_tires_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: flt_tires flt_tires_vehicle_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_tires
    ADD CONSTRAINT flt_tires_vehicle_id_fkey FOREIGN KEY (vehicle_id) REFERENCES public.flt_vehicles(id) ON DELETE SET NULL;


--
-- Name: flt_vehicle_documents flt_vehicle_documents_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_vehicle_documents
    ADD CONSTRAINT flt_vehicle_documents_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id);


--
-- Name: flt_vehicle_documents flt_vehicle_documents_vehicle_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_vehicle_documents
    ADD CONSTRAINT flt_vehicle_documents_vehicle_id_fkey FOREIGN KEY (vehicle_id) REFERENCES public.flt_vehicles(id);


--
-- Name: flt_vehicle_medical_records flt_vehicle_medical_records_performed_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_vehicle_medical_records
    ADD CONSTRAINT flt_vehicle_medical_records_performed_by_fkey FOREIGN KEY (performed_by) REFERENCES public.emp_user(id) ON DELETE SET NULL;


--
-- Name: flt_vehicle_medical_records flt_vehicle_medical_records_program_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_vehicle_medical_records
    ADD CONSTRAINT flt_vehicle_medical_records_program_id_fkey FOREIGN KEY (program_id) REFERENCES public.flt_maintenance_programs(id) ON DELETE SET NULL;


--
-- Name: flt_vehicle_medical_records flt_vehicle_medical_records_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_vehicle_medical_records
    ADD CONSTRAINT flt_vehicle_medical_records_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: flt_vehicle_medical_records flt_vehicle_medical_records_vehicle_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_vehicle_medical_records
    ADD CONSTRAINT flt_vehicle_medical_records_vehicle_id_fkey FOREIGN KEY (vehicle_id) REFERENCES public.flt_vehicles(id) ON DELETE CASCADE;


--
-- Name: flt_vehicle_medical_records flt_vehicle_medical_records_vendor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_vehicle_medical_records
    ADD CONSTRAINT flt_vehicle_medical_records_vendor_id_fkey FOREIGN KEY (vendor_id) REFERENCES public.flt_rental_vendors(id) ON DELETE SET NULL;


--
-- Name: flt_vehicle_medical_records flt_vehicle_medical_records_work_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_vehicle_medical_records
    ADD CONSTRAINT flt_vehicle_medical_records_work_order_id_fkey FOREIGN KEY (work_order_id) REFERENCES public.ops_work_orders(id) ON DELETE SET NULL;


--
-- Name: flt_vehicle_tracker_config flt_vehicle_tracker_config_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_vehicle_tracker_config
    ADD CONSTRAINT flt_vehicle_tracker_config_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: flt_vehicle_tracker_config flt_vehicle_tracker_config_vehicle_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_vehicle_tracker_config
    ADD CONSTRAINT flt_vehicle_tracker_config_vehicle_id_fkey FOREIGN KEY (vehicle_id) REFERENCES public.flt_vehicles(id) ON DELETE CASCADE;


--
-- Name: flt_vehicles flt_vehicles_current_pool_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_vehicles
    ADD CONSTRAINT flt_vehicles_current_pool_id_fkey FOREIGN KEY (current_pool_id) REFERENCES public.sys_pools(id);


--
-- Name: flt_vehicles flt_vehicles_replaces_vehicle_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_vehicles
    ADD CONSTRAINT flt_vehicles_replaces_vehicle_id_fkey FOREIGN KEY (replaces_vehicle_id) REFERENCES public.flt_vehicles(id);


--
-- Name: flt_vehicles flt_vehicles_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_vehicles
    ADD CONSTRAINT flt_vehicles_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id);


--
-- Name: flt_vehicles flt_vehicles_vendor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_vehicles
    ADD CONSTRAINT flt_vehicles_vendor_id_fkey FOREIGN KEY (vendor_id) REFERENCES public.flt_rental_vendors(id);


--
-- Name: flt_warranties flt_warranties_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_warranties
    ADD CONSTRAINT flt_warranties_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: flt_warranties flt_warranties_vehicle_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.flt_warranties
    ADD CONSTRAINT flt_warranties_vehicle_id_fkey FOREIGN KEY (vehicle_id) REFERENCES public.flt_vehicles(id) ON DELETE CASCADE;


--
-- Name: geo_geofence_alerts geo_geofence_alerts_acknowledged_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.geo_geofence_alerts
    ADD CONSTRAINT geo_geofence_alerts_acknowledged_by_fkey FOREIGN KEY (acknowledged_by) REFERENCES public.emp_user(id);


--
-- Name: geo_geofence_alerts geo_geofence_alerts_booking_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.geo_geofence_alerts
    ADD CONSTRAINT geo_geofence_alerts_booking_id_fkey FOREIGN KEY (booking_id) REFERENCES public.bkg_bookings(id);


--
-- Name: geo_geofence_alerts geo_geofence_alerts_geofence_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.geo_geofence_alerts
    ADD CONSTRAINT geo_geofence_alerts_geofence_id_fkey FOREIGN KEY (geofence_id) REFERENCES public.geo_geofences(id);


--
-- Name: geo_geofence_alerts geo_geofence_alerts_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.geo_geofence_alerts
    ADD CONSTRAINT geo_geofence_alerts_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id);


--
-- Name: geo_geofence_alerts geo_geofence_alerts_vehicle_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.geo_geofence_alerts
    ADD CONSTRAINT geo_geofence_alerts_vehicle_id_fkey FOREIGN KEY (vehicle_id) REFERENCES public.flt_vehicles(id);


--
-- Name: geo_geofences geo_geofences_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.geo_geofences
    ADD CONSTRAINT geo_geofences_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id);


--
-- Name: geo_telemetry_locations geo_telemetry_locations_booking_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.geo_telemetry_locations
    ADD CONSTRAINT geo_telemetry_locations_booking_id_fkey FOREIGN KEY (booking_id) REFERENCES public.bkg_bookings(id);


--
-- Name: geo_telemetry_locations geo_telemetry_locations_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.geo_telemetry_locations
    ADD CONSTRAINT geo_telemetry_locations_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id);


--
-- Name: geo_telemetry_locations geo_telemetry_locations_vehicle_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.geo_telemetry_locations
    ADD CONSTRAINT geo_telemetry_locations_vehicle_id_fkey FOREIGN KEY (vehicle_id) REFERENCES public.flt_vehicles(id);


--
-- Name: ops_driver_acknowledgements ops_driver_acknowledgements_driver_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_driver_acknowledgements
    ADD CONSTRAINT ops_driver_acknowledgements_driver_user_id_fkey FOREIGN KEY (driver_user_id) REFERENCES public.emp_user(id) ON DELETE CASCADE;


--
-- Name: ops_driver_acknowledgements ops_driver_acknowledgements_reviewed_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_driver_acknowledgements
    ADD CONSTRAINT ops_driver_acknowledgements_reviewed_by_fkey FOREIGN KEY (reviewed_by) REFERENCES public.emp_user(id) ON DELETE SET NULL;


--
-- Name: ops_driver_acknowledgements ops_driver_acknowledgements_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_driver_acknowledgements
    ADD CONSTRAINT ops_driver_acknowledgements_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: ops_driver_expense_reports ops_driver_expense_reports_booking_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_driver_expense_reports
    ADD CONSTRAINT ops_driver_expense_reports_booking_id_fkey FOREIGN KEY (booking_id) REFERENCES public.bkg_bookings(id) ON DELETE CASCADE;


--
-- Name: ops_driver_expense_reports ops_driver_expense_reports_driver_assignment_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_driver_expense_reports
    ADD CONSTRAINT ops_driver_expense_reports_driver_assignment_id_fkey FOREIGN KEY (driver_assignment_id) REFERENCES public.bkg_driver_assignments(id) ON DELETE CASCADE;


--
-- Name: ops_driver_expense_reports ops_driver_expense_reports_driver_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_driver_expense_reports
    ADD CONSTRAINT ops_driver_expense_reports_driver_user_id_fkey FOREIGN KEY (driver_user_id) REFERENCES public.emp_user(id) ON DELETE CASCADE;


--
-- Name: ops_driver_expense_reports ops_driver_expense_reports_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_driver_expense_reports
    ADD CONSTRAINT ops_driver_expense_reports_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: ops_driver_expense_reports ops_driver_expense_reports_trip_expense_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_driver_expense_reports
    ADD CONSTRAINT ops_driver_expense_reports_trip_expense_id_fkey FOREIGN KEY (trip_expense_id) REFERENCES public.ops_trip_expenses(id) ON DELETE SET NULL;


--
-- Name: ops_incident_reports ops_incident_reports_booking_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_incident_reports
    ADD CONSTRAINT ops_incident_reports_booking_id_fkey FOREIGN KEY (booking_id) REFERENCES public.bkg_bookings(id);


--
-- Name: ops_incident_reports ops_incident_reports_reported_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_incident_reports
    ADD CONSTRAINT ops_incident_reports_reported_by_fkey FOREIGN KEY (reported_by) REFERENCES public.emp_user(id);


--
-- Name: ops_incident_reports ops_incident_reports_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_incident_reports
    ADD CONSTRAINT ops_incident_reports_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id);


--
-- Name: ops_incident_reports ops_incident_reports_vehicle_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_incident_reports
    ADD CONSTRAINT ops_incident_reports_vehicle_id_fkey FOREIGN KEY (vehicle_id) REFERENCES public.flt_vehicles(id);


--
-- Name: ops_incident_reports ops_incident_reports_work_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_incident_reports
    ADD CONSTRAINT ops_incident_reports_work_order_id_fkey FOREIGN KEY (work_order_id) REFERENCES public.ops_work_orders(id);


--
-- Name: ops_inspection_templates ops_inspection_templates_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_inspection_templates
    ADD CONSTRAINT ops_inspection_templates_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id);


--
-- Name: ops_issues ops_issues_booking_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_issues
    ADD CONSTRAINT ops_issues_booking_id_fkey FOREIGN KEY (booking_id) REFERENCES public.bkg_bookings(id) ON DELETE SET NULL;


--
-- Name: ops_issues ops_issues_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_issues
    ADD CONSTRAINT ops_issues_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: ops_issues ops_issues_vehicle_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_issues
    ADD CONSTRAINT ops_issues_vehicle_id_fkey FOREIGN KEY (vehicle_id) REFERENCES public.flt_vehicles(id) ON DELETE CASCADE;


--
-- Name: ops_issues ops_issues_work_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_issues
    ADD CONSTRAINT ops_issues_work_order_id_fkey FOREIGN KEY (work_order_id) REFERENCES public.ops_work_orders(id) ON DELETE SET NULL;


--
-- Name: ops_parts_inventory ops_parts_inventory_pool_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_parts_inventory
    ADD CONSTRAINT ops_parts_inventory_pool_id_fkey FOREIGN KEY (pool_id) REFERENCES public.sys_pools(id) ON DELETE SET NULL;


--
-- Name: ops_parts_inventory ops_parts_inventory_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_parts_inventory
    ADD CONSTRAINT ops_parts_inventory_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: ops_purchase_orders ops_purchase_orders_pool_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_purchase_orders
    ADD CONSTRAINT ops_purchase_orders_pool_id_fkey FOREIGN KEY (pool_id) REFERENCES public.sys_pools(id) ON DELETE SET NULL;


--
-- Name: ops_purchase_orders ops_purchase_orders_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_purchase_orders
    ADD CONSTRAINT ops_purchase_orders_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: ops_purchase_orders ops_purchase_orders_vendor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_purchase_orders
    ADD CONSTRAINT ops_purchase_orders_vendor_id_fkey FOREIGN KEY (vendor_id) REFERENCES public.flt_rental_vendors(id) ON DELETE RESTRICT;


--
-- Name: ops_purchase_orders ops_purchase_orders_work_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_purchase_orders
    ADD CONSTRAINT ops_purchase_orders_work_order_id_fkey FOREIGN KEY (work_order_id) REFERENCES public.ops_work_orders(id) ON DELETE SET NULL;


--
-- Name: ops_smart_uploads ops_smart_uploads_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_smart_uploads
    ADD CONSTRAINT ops_smart_uploads_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: ops_traffic_fines ops_traffic_fines_booking_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_traffic_fines
    ADD CONSTRAINT ops_traffic_fines_booking_id_fkey FOREIGN KEY (booking_id) REFERENCES public.bkg_bookings(id);


--
-- Name: ops_traffic_fines ops_traffic_fines_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_traffic_fines
    ADD CONSTRAINT ops_traffic_fines_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id);


--
-- Name: ops_traffic_fines ops_traffic_fines_vehicle_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_traffic_fines
    ADD CONSTRAINT ops_traffic_fines_vehicle_id_fkey FOREIGN KEY (vehicle_id) REFERENCES public.flt_vehicles(id);


--
-- Name: ops_trip_expenses ops_trip_expenses_booking_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_trip_expenses
    ADD CONSTRAINT ops_trip_expenses_booking_id_fkey FOREIGN KEY (booking_id) REFERENCES public.bkg_bookings(id);


--
-- Name: ops_trip_expenses ops_trip_expenses_fleet_card_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_trip_expenses
    ADD CONSTRAINT ops_trip_expenses_fleet_card_id_fkey FOREIGN KEY (fleet_card_id) REFERENCES public.flt_fleet_cards(id);


--
-- Name: ops_trip_expenses ops_trip_expenses_submitted_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_trip_expenses
    ADD CONSTRAINT ops_trip_expenses_submitted_by_fkey FOREIGN KEY (submitted_by) REFERENCES public.emp_user(id);


--
-- Name: ops_trip_expenses ops_trip_expenses_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_trip_expenses
    ADD CONSTRAINT ops_trip_expenses_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id);


--
-- Name: ops_trip_expenses ops_trip_expenses_vehicle_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_trip_expenses
    ADD CONSTRAINT ops_trip_expenses_vehicle_id_fkey FOREIGN KEY (vehicle_id) REFERENCES public.flt_vehicles(id);


--
-- Name: ops_vehicle_handovers ops_vehicle_handovers_actor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_vehicle_handovers
    ADD CONSTRAINT ops_vehicle_handovers_actor_id_fkey FOREIGN KEY (actor_id) REFERENCES public.emp_user(id);


--
-- Name: ops_vehicle_handovers ops_vehicle_handovers_booking_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_vehicle_handovers
    ADD CONSTRAINT ops_vehicle_handovers_booking_id_fkey FOREIGN KEY (booking_id) REFERENCES public.bkg_bookings(id);


--
-- Name: ops_vehicle_handovers ops_vehicle_handovers_fleet_card_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_vehicle_handovers
    ADD CONSTRAINT ops_vehicle_handovers_fleet_card_id_fkey FOREIGN KEY (fleet_card_id) REFERENCES public.flt_fleet_cards(id);


--
-- Name: ops_vehicle_handovers ops_vehicle_handovers_security_verified_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_vehicle_handovers
    ADD CONSTRAINT ops_vehicle_handovers_security_verified_by_fkey FOREIGN KEY (security_verified_by) REFERENCES public.emp_user(id);


--
-- Name: ops_vehicle_handovers ops_vehicle_handovers_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_vehicle_handovers
    ADD CONSTRAINT ops_vehicle_handovers_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id);


--
-- Name: ops_work_order_items ops_work_order_items_part_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_work_order_items
    ADD CONSTRAINT ops_work_order_items_part_id_fkey FOREIGN KEY (part_id) REFERENCES public.ops_parts_inventory(id) ON DELETE SET NULL;


--
-- Name: ops_work_order_items ops_work_order_items_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_work_order_items
    ADD CONSTRAINT ops_work_order_items_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: ops_work_order_items ops_work_order_items_warranty_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_work_order_items
    ADD CONSTRAINT ops_work_order_items_warranty_id_fkey FOREIGN KEY (warranty_id) REFERENCES public.flt_warranties(id) ON DELETE SET NULL;


--
-- Name: ops_work_order_items ops_work_order_items_work_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_work_order_items
    ADD CONSTRAINT ops_work_order_items_work_order_id_fkey FOREIGN KEY (work_order_id) REFERENCES public.ops_work_orders(id) ON DELETE CASCADE;


--
-- Name: ops_work_orders ops_work_orders_reported_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_work_orders
    ADD CONSTRAINT ops_work_orders_reported_by_fkey FOREIGN KEY (reported_by) REFERENCES public.emp_user(id);


--
-- Name: ops_work_orders ops_work_orders_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_work_orders
    ADD CONSTRAINT ops_work_orders_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id);


--
-- Name: ops_work_orders ops_work_orders_vehicle_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_work_orders
    ADD CONSTRAINT ops_work_orders_vehicle_id_fkey FOREIGN KEY (vehicle_id) REFERENCES public.flt_vehicles(id);


--
-- Name: ops_work_orders ops_work_orders_vendor_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.ops_work_orders
    ADD CONSTRAINT ops_work_orders_vendor_id_fkey FOREIGN KEY (vendor_id) REFERENCES public.flt_rental_vendors(id);


--
-- Name: sys_approval_delegations sys_approval_delegations_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_approval_delegations
    ADD CONSTRAINT sys_approval_delegations_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: sys_comm_delivery_logs sys_comm_delivery_logs_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_comm_delivery_logs
    ADD CONSTRAINT sys_comm_delivery_logs_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: sys_communication_settings sys_communication_settings_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_communication_settings
    ADD CONSTRAINT sys_communication_settings_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: sys_communication_settings sys_communication_settings_updated_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_communication_settings
    ADD CONSTRAINT sys_communication_settings_updated_by_fkey FOREIGN KEY (updated_by) REFERENCES public.emp_user(id) ON DELETE SET NULL;


--
-- Name: sys_custom_field_defs sys_custom_field_defs_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_custom_field_defs
    ADD CONSTRAINT sys_custom_field_defs_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: sys_custom_field_values sys_custom_field_values_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_custom_field_values
    ADD CONSTRAINT sys_custom_field_values_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: sys_driver_notifications sys_driver_notifications_driver_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_driver_notifications
    ADD CONSTRAINT sys_driver_notifications_driver_user_id_fkey FOREIGN KEY (driver_user_id) REFERENCES public.emp_user(id) ON DELETE CASCADE;


--
-- Name: sys_driver_notifications sys_driver_notifications_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_driver_notifications
    ADD CONSTRAINT sys_driver_notifications_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: sys_erp_outbox sys_erp_outbox_created_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_erp_outbox
    ADD CONSTRAINT sys_erp_outbox_created_by_fkey FOREIGN KEY (created_by) REFERENCES public.emp_user(id) ON DELETE SET NULL;


--
-- Name: sys_erp_outbox sys_erp_outbox_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_erp_outbox
    ADD CONSTRAINT sys_erp_outbox_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: sys_integration_connectors sys_integration_connectors_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_integration_connectors
    ADD CONSTRAINT sys_integration_connectors_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: sys_magic_links sys_magic_links_booking_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_magic_links
    ADD CONSTRAINT sys_magic_links_booking_id_fkey FOREIGN KEY (booking_id) REFERENCES public.bkg_bookings(id) ON DELETE CASCADE;


--
-- Name: sys_magic_links sys_magic_links_created_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_magic_links
    ADD CONSTRAINT sys_magic_links_created_by_fkey FOREIGN KEY (created_by) REFERENCES public.emp_user(id) ON DELETE SET NULL;


--
-- Name: sys_magic_links sys_magic_links_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_magic_links
    ADD CONSTRAINT sys_magic_links_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: sys_magic_links sys_magic_links_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_magic_links
    ADD CONSTRAINT sys_magic_links_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.emp_user(id) ON DELETE SET NULL;


--
-- Name: sys_pools sys_pools_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_pools
    ADD CONSTRAINT sys_pools_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id);


--
-- Name: sys_reference_items sys_reference_items_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_reference_items
    ADD CONSTRAINT sys_reference_items_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: sys_role_permissions sys_role_permissions_permission_code_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_role_permissions
    ADD CONSTRAINT sys_role_permissions_permission_code_fkey FOREIGN KEY (permission_code) REFERENCES public.sys_permissions(code) ON DELETE CASCADE;


--
-- Name: sys_role_permissions sys_role_permissions_role_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_role_permissions
    ADD CONSTRAINT sys_role_permissions_role_id_fkey FOREIGN KEY (role_id) REFERENCES public.sys_roles(id) ON DELETE CASCADE;


--
-- Name: sys_role_permissions sys_role_permissions_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_role_permissions
    ADD CONSTRAINT sys_role_permissions_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: sys_roles sys_roles_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_roles
    ADD CONSTRAINT sys_roles_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: sys_sop_policies sys_sop_policies_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_sop_policies
    ADD CONSTRAINT sys_sop_policies_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: sys_tenant_policies sys_tenant_policies_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_tenant_policies
    ADD CONSTRAINT sys_tenant_policies_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id);


--
-- Name: sys_user_accounts sys_user_accounts_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_user_accounts
    ADD CONSTRAINT sys_user_accounts_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: sys_user_accounts sys_user_accounts_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_user_accounts
    ADD CONSTRAINT sys_user_accounts_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.emp_user(id) ON DELETE CASCADE;


--
-- Name: sys_user_scopes sys_user_scopes_pool_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_user_scopes
    ADD CONSTRAINT sys_user_scopes_pool_id_fkey FOREIGN KEY (pool_id) REFERENCES public.sys_pools(id) ON DELETE CASCADE;


--
-- Name: sys_user_scopes sys_user_scopes_role_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_user_scopes
    ADD CONSTRAINT sys_user_scopes_role_id_fkey FOREIGN KEY (role_id) REFERENCES public.sys_roles(id) ON DELETE RESTRICT;


--
-- Name: sys_user_scopes sys_user_scopes_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_user_scopes
    ADD CONSTRAINT sys_user_scopes_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: sys_user_scopes sys_user_scopes_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_user_scopes
    ADD CONSTRAINT sys_user_scopes_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.emp_user(id) ON DELETE CASCADE;


--
-- Name: sys_user_sessions sys_user_sessions_pool_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_user_sessions
    ADD CONSTRAINT sys_user_sessions_pool_id_fkey FOREIGN KEY (pool_id) REFERENCES public.sys_pools(id) ON DELETE SET NULL;


--
-- Name: sys_user_sessions sys_user_sessions_replaced_by_session_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_user_sessions
    ADD CONSTRAINT sys_user_sessions_replaced_by_session_id_fkey FOREIGN KEY (replaced_by_session_id) REFERENCES public.sys_user_sessions(id) ON DELETE SET NULL;


--
-- Name: sys_user_sessions sys_user_sessions_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_user_sessions
    ADD CONSTRAINT sys_user_sessions_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: sys_user_sessions sys_user_sessions_user_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_user_sessions
    ADD CONSTRAINT sys_user_sessions_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.emp_user(id) ON DELETE CASCADE;


--
-- Name: sys_webhook_deliveries sys_webhook_deliveries_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_webhook_deliveries
    ADD CONSTRAINT sys_webhook_deliveries_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: sys_webhook_deliveries sys_webhook_deliveries_webhook_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_webhook_deliveries
    ADD CONSTRAINT sys_webhook_deliveries_webhook_id_fkey FOREIGN KEY (webhook_id) REFERENCES public.sys_webhooks(id) ON DELETE CASCADE;


--
-- Name: sys_webhooks sys_webhooks_connector_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_webhooks
    ADD CONSTRAINT sys_webhooks_connector_id_fkey FOREIGN KEY (connector_id) REFERENCES public.sys_integration_connectors(id) ON DELETE SET NULL;


--
-- Name: sys_webhooks sys_webhooks_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_webhooks
    ADD CONSTRAINT sys_webhooks_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: sys_workflow_rules sys_workflow_rules_tenant_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sys_workflow_rules
    ADD CONSTRAINT sys_workflow_rules_tenant_id_fkey FOREIGN KEY (tenant_id) REFERENCES public.sys_tenants(id) ON DELETE CASCADE;


--
-- Name: ast_assets; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.ast_assets ENABLE ROW LEVEL SECURITY;

--
-- Name: ast_opname_scans; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.ast_opname_scans ENABLE ROW LEVEL SECURITY;

--
-- Name: ast_opname_sessions; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.ast_opname_sessions ENABLE ROW LEVEL SECURITY;

--
-- Name: aud_audit_logs; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.aud_audit_logs ENABLE ROW LEVEL SECURITY;

--
-- Name: aud_user_compliance_logs; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.aud_user_compliance_logs ENABLE ROW LEVEL SECURITY;

--
-- Name: bkg_booking_approvals; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.bkg_booking_approvals ENABLE ROW LEVEL SECURITY;

--
-- Name: bkg_booking_vehicle_history; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.bkg_booking_vehicle_history ENABLE ROW LEVEL SECURITY;

--
-- Name: bkg_bookings; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.bkg_bookings ENABLE ROW LEVEL SECURITY;

--
-- Name: bkg_driver_assignments; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.bkg_driver_assignments ENABLE ROW LEVEL SECURITY;

--
-- Name: bkg_sop_workflows; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.bkg_sop_workflows ENABLE ROW LEVEL SECURITY;

--
-- Name: emp_driver; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.emp_driver ENABLE ROW LEVEL SECURITY;

--
-- Name: emp_driver_schedules; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.emp_driver_schedules ENABLE ROW LEVEL SECURITY;

--
-- Name: emp_user; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.emp_user ENABLE ROW LEVEL SECURITY;

--
-- Name: flt_equipment; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.flt_equipment ENABLE ROW LEVEL SECURITY;

--
-- Name: flt_fleet_cards; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.flt_fleet_cards ENABLE ROW LEVEL SECURITY;

--
-- Name: flt_lifecycle_policies; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.flt_lifecycle_policies ENABLE ROW LEVEL SECURITY;

--
-- Name: flt_maintenance_programs; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.flt_maintenance_programs ENABLE ROW LEVEL SECURITY;

--
-- Name: flt_rental_vendors; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.flt_rental_vendors ENABLE ROW LEVEL SECURITY;

--
-- Name: flt_tire_logs; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.flt_tire_logs ENABLE ROW LEVEL SECURITY;

--
-- Name: flt_tires; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.flt_tires ENABLE ROW LEVEL SECURITY;

--
-- Name: flt_vehicle_documents; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.flt_vehicle_documents ENABLE ROW LEVEL SECURITY;

--
-- Name: flt_vehicle_medical_records; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.flt_vehicle_medical_records ENABLE ROW LEVEL SECURITY;

--
-- Name: flt_vehicle_tracker_config; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.flt_vehicle_tracker_config ENABLE ROW LEVEL SECURITY;

--
-- Name: flt_vehicles; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.flt_vehicles ENABLE ROW LEVEL SECURITY;

--
-- Name: flt_warranties; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.flt_warranties ENABLE ROW LEVEL SECURITY;

--
-- Name: geo_geofence_alerts; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.geo_geofence_alerts ENABLE ROW LEVEL SECURITY;

--
-- Name: geo_geofences; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.geo_geofences ENABLE ROW LEVEL SECURITY;

--
-- Name: geo_telemetry_locations; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.geo_telemetry_locations ENABLE ROW LEVEL SECURITY;

--
-- Name: ops_driver_acknowledgements; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.ops_driver_acknowledgements ENABLE ROW LEVEL SECURITY;

--
-- Name: ops_driver_expense_reports; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.ops_driver_expense_reports ENABLE ROW LEVEL SECURITY;

--
-- Name: ops_incident_reports; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.ops_incident_reports ENABLE ROW LEVEL SECURITY;

--
-- Name: ops_inspection_templates; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.ops_inspection_templates ENABLE ROW LEVEL SECURITY;

--
-- Name: ops_issues; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.ops_issues ENABLE ROW LEVEL SECURITY;

--
-- Name: ops_parts_inventory; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.ops_parts_inventory ENABLE ROW LEVEL SECURITY;

--
-- Name: ops_purchase_orders; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.ops_purchase_orders ENABLE ROW LEVEL SECURITY;

--
-- Name: ops_smart_uploads; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.ops_smart_uploads ENABLE ROW LEVEL SECURITY;

--
-- Name: ops_traffic_fines; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.ops_traffic_fines ENABLE ROW LEVEL SECURITY;

--
-- Name: ops_trip_expenses; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.ops_trip_expenses ENABLE ROW LEVEL SECURITY;

--
-- Name: ops_vehicle_handovers; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.ops_vehicle_handovers ENABLE ROW LEVEL SECURITY;

--
-- Name: ops_work_order_items; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.ops_work_order_items ENABLE ROW LEVEL SECURITY;

--
-- Name: ops_work_orders; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.ops_work_orders ENABLE ROW LEVEL SECURITY;

--
-- Name: aud_audit_logs p_aud_audit_logs_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_aud_audit_logs_iso ON public.aud_audit_logs USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: bkg_booking_approvals p_bkg_booking_approvals_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_bkg_booking_approvals_iso ON public.bkg_booking_approvals USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: bkg_booking_vehicle_history p_bkg_booking_vehicle_history_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_bkg_booking_vehicle_history_iso ON public.bkg_booking_vehicle_history USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: bkg_bookings p_bkg_bookings_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_bkg_bookings_iso ON public.bkg_bookings USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: bkg_driver_assignments p_bkg_driver_assignments_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_bkg_driver_assignments_iso ON public.bkg_driver_assignments USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: emp_driver p_emp_driver_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_emp_driver_iso ON public.emp_driver USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: emp_driver_schedules p_emp_driver_schedules_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_emp_driver_schedules_iso ON public.emp_driver_schedules USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: emp_user p_emp_user_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_emp_user_iso ON public.emp_user USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: flt_fleet_cards p_flt_fleet_cards_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_flt_fleet_cards_iso ON public.flt_fleet_cards USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: flt_maintenance_programs p_flt_maintenance_programs_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_flt_maintenance_programs_iso ON public.flt_maintenance_programs USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: flt_rental_vendors p_flt_rental_vendors_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_flt_rental_vendors_iso ON public.flt_rental_vendors USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: flt_vehicle_documents p_flt_vehicle_documents_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_flt_vehicle_documents_iso ON public.flt_vehicle_documents USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: flt_vehicle_medical_records p_flt_vehicle_medical_records_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_flt_vehicle_medical_records_iso ON public.flt_vehicle_medical_records USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: flt_vehicles p_flt_vehicles_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_flt_vehicles_iso ON public.flt_vehicles USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: geo_geofence_alerts p_geo_geofence_alerts_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_geo_geofence_alerts_iso ON public.geo_geofence_alerts USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: geo_geofences p_geo_geofences_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_geo_geofences_iso ON public.geo_geofences USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: geo_telemetry_locations p_geo_telemetry_locations_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_geo_telemetry_locations_iso ON public.geo_telemetry_locations USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: ops_driver_acknowledgements p_ops_driver_acknowledgements_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_ops_driver_acknowledgements_iso ON public.ops_driver_acknowledgements USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: ops_driver_expense_reports p_ops_driver_expense_reports_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_ops_driver_expense_reports_iso ON public.ops_driver_expense_reports USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: ops_incident_reports p_ops_incident_reports_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_ops_incident_reports_iso ON public.ops_incident_reports USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: ops_inspection_templates p_ops_inspection_templates_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_ops_inspection_templates_iso ON public.ops_inspection_templates USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: ops_traffic_fines p_ops_traffic_fines_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_ops_traffic_fines_iso ON public.ops_traffic_fines USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: ops_trip_expenses p_ops_trip_expenses_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_ops_trip_expenses_iso ON public.ops_trip_expenses USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: ops_vehicle_handovers p_ops_vehicle_handovers_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_ops_vehicle_handovers_iso ON public.ops_vehicle_handovers USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: ops_work_orders p_ops_work_orders_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_ops_work_orders_iso ON public.ops_work_orders USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: sys_driver_notifications p_sys_driver_notifications_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_sys_driver_notifications_iso ON public.sys_driver_notifications USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: sys_pools p_sys_pools_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_sys_pools_iso ON public.sys_pools USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: sys_tenant_policies p_sys_tenant_policies_iso; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY p_sys_tenant_policies_iso ON public.sys_tenant_policies USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: sys_approval_delegations; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.sys_approval_delegations ENABLE ROW LEVEL SECURITY;

--
-- Name: sys_comm_delivery_logs; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.sys_comm_delivery_logs ENABLE ROW LEVEL SECURITY;

--
-- Name: sys_communication_settings; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.sys_communication_settings ENABLE ROW LEVEL SECURITY;

--
-- Name: sys_custom_field_defs; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.sys_custom_field_defs ENABLE ROW LEVEL SECURITY;

--
-- Name: sys_custom_field_values; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.sys_custom_field_values ENABLE ROW LEVEL SECURITY;

--
-- Name: sys_driver_notifications; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.sys_driver_notifications ENABLE ROW LEVEL SECURITY;

--
-- Name: sys_erp_outbox; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.sys_erp_outbox ENABLE ROW LEVEL SECURITY;

--
-- Name: sys_integration_connectors; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.sys_integration_connectors ENABLE ROW LEVEL SECURITY;

--
-- Name: sys_magic_links; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.sys_magic_links ENABLE ROW LEVEL SECURITY;

--
-- Name: sys_pools; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.sys_pools ENABLE ROW LEVEL SECURITY;

--
-- Name: sys_reference_items; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.sys_reference_items ENABLE ROW LEVEL SECURITY;

--
-- Name: sys_role_permissions; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.sys_role_permissions ENABLE ROW LEVEL SECURITY;

--
-- Name: sys_roles; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.sys_roles ENABLE ROW LEVEL SECURITY;

--
-- Name: sys_sop_policies; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.sys_sop_policies ENABLE ROW LEVEL SECURITY;

--
-- Name: sys_tenant_policies; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.sys_tenant_policies ENABLE ROW LEVEL SECURITY;

--
-- Name: sys_user_accounts; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.sys_user_accounts ENABLE ROW LEVEL SECURITY;

--
-- Name: sys_user_scopes; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.sys_user_scopes ENABLE ROW LEVEL SECURITY;

--
-- Name: sys_user_sessions; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.sys_user_sessions ENABLE ROW LEVEL SECURITY;

--
-- Name: sys_webhook_deliveries; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.sys_webhook_deliveries ENABLE ROW LEVEL SECURITY;

--
-- Name: sys_webhooks; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.sys_webhooks ENABLE ROW LEVEL SECURITY;

--
-- Name: sys_workflow_rules; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.sys_workflow_rules ENABLE ROW LEVEL SECURITY;

--
-- Name: ast_assets tenant_isolation_ast_assets; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_ast_assets ON public.ast_assets USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: ast_opname_scans tenant_isolation_ast_opname_scans; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_ast_opname_scans ON public.ast_opname_scans USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: ast_opname_sessions tenant_isolation_ast_opname_sessions; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_ast_opname_sessions ON public.ast_opname_sessions USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: aud_user_compliance_logs tenant_isolation_aud_user_compliance_logs; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_aud_user_compliance_logs ON public.aud_user_compliance_logs USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: bkg_sop_workflows tenant_isolation_bkg_sop_workflows; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_bkg_sop_workflows ON public.bkg_sop_workflows USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: flt_equipment tenant_isolation_flt_equipment; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_flt_equipment ON public.flt_equipment USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: flt_lifecycle_policies tenant_isolation_flt_lifecycle_policies; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_flt_lifecycle_policies ON public.flt_lifecycle_policies USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: flt_tire_logs tenant_isolation_flt_tire_logs; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_flt_tire_logs ON public.flt_tire_logs USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: flt_tires tenant_isolation_flt_tires; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_flt_tires ON public.flt_tires USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: flt_vehicle_tracker_config tenant_isolation_flt_vehicle_tracker_config; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_flt_vehicle_tracker_config ON public.flt_vehicle_tracker_config USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: flt_warranties tenant_isolation_flt_warranties; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_flt_warranties ON public.flt_warranties USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: ops_issues tenant_isolation_ops_issues; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_ops_issues ON public.ops_issues USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: ops_parts_inventory tenant_isolation_ops_parts_inventory; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_ops_parts_inventory ON public.ops_parts_inventory USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: ops_purchase_orders tenant_isolation_ops_purchase_orders; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_ops_purchase_orders ON public.ops_purchase_orders USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: ops_smart_uploads tenant_isolation_ops_smart_uploads; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_ops_smart_uploads ON public.ops_smart_uploads USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: ops_work_order_items tenant_isolation_ops_work_order_items; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_ops_work_order_items ON public.ops_work_order_items USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: sys_approval_delegations tenant_isolation_sys_approval_delegations; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_sys_approval_delegations ON public.sys_approval_delegations USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: sys_comm_delivery_logs tenant_isolation_sys_comm_delivery_logs; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_sys_comm_delivery_logs ON public.sys_comm_delivery_logs USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: sys_communication_settings tenant_isolation_sys_communication_settings; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_sys_communication_settings ON public.sys_communication_settings USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: sys_custom_field_defs tenant_isolation_sys_custom_field_defs; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_sys_custom_field_defs ON public.sys_custom_field_defs USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: sys_custom_field_values tenant_isolation_sys_custom_field_values; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_sys_custom_field_values ON public.sys_custom_field_values USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: sys_erp_outbox tenant_isolation_sys_erp_outbox; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_sys_erp_outbox ON public.sys_erp_outbox USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: sys_integration_connectors tenant_isolation_sys_integration_connectors; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_sys_integration_connectors ON public.sys_integration_connectors USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: sys_magic_links tenant_isolation_sys_magic_links; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_sys_magic_links ON public.sys_magic_links USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: sys_reference_items tenant_isolation_sys_reference_items; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_sys_reference_items ON public.sys_reference_items USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: sys_role_permissions tenant_isolation_sys_role_permissions; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_sys_role_permissions ON public.sys_role_permissions USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: sys_roles tenant_isolation_sys_roles; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_sys_roles ON public.sys_roles USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: sys_sop_policies tenant_isolation_sys_sop_policies; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_sys_sop_policies ON public.sys_sop_policies USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: sys_user_accounts tenant_isolation_sys_user_accounts; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_sys_user_accounts ON public.sys_user_accounts USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: sys_user_scopes tenant_isolation_sys_user_scopes; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_sys_user_scopes ON public.sys_user_scopes USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: sys_user_sessions tenant_isolation_sys_user_sessions; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_sys_user_sessions ON public.sys_user_sessions USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: sys_webhook_deliveries tenant_isolation_sys_webhook_deliveries; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_sys_webhook_deliveries ON public.sys_webhook_deliveries USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: sys_webhooks tenant_isolation_sys_webhooks; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_sys_webhooks ON public.sys_webhooks USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- Name: sys_workflow_rules tenant_isolation_sys_workflow_rules; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY tenant_isolation_sys_workflow_rules ON public.sys_workflow_rules USING ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid)) WITH CHECK ((tenant_id = (NULLIF(current_setting('app.current_tenant_id'::text, true), ''::text))::uuid));


--
-- PostgreSQL database dump complete
--

