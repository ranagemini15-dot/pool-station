export type UserRole =
  | "SUPER_ADMIN"
  | "ADMIN_GA"
  | "APPROVER"
  | "SECURITY"
  | "DRIVER"
  | "USER";

export type VehicleStatus =
  | "AVAILABLE"
  | "DUE_SOON"
  | "BOOKED"
  | "IN_USE"
  | "MAINTENANCE"
  | "OVERDUE"
  | "OUT_OF_SERVICE";

export type VehicleCategory =
  | "MPV"
  | "SUV"
  | "SEDAN"
  | "PICKUP"
  | "BOX"
  | "MOTORCYCLE"
  | "EV";

export type VehicleOwnership = "OWNED" | "RENTED";

export type BookingStatus =
  | "DRAFT"
  | "PENDING_APPROVAL"
  | "APPROVED"
  | "REJECTED"
  | "CHECKED_OUT"
  | "CHECKED_IN"
  | "COMPLETED"
  | "CANCELLED"
  | "AUTO_RELEASED";

export type TripPurpose = "OPERASIONAL" | "PRIBADI";

export type DriverMode =
  | "SELF"
  | "INTERNAL_DRIVER"
  | "EXTERNAL_DRIVER"
  | "VENDOR_DRIVER";

export interface ApiMeta {
  page: number;
  limit: number;
  total: number;
}

export interface ApiResponse<T> {
  success: boolean;
  message: string;
  data: T;
  meta?: ApiMeta;
}

export interface ApiErrorBody {
  success: false;
  error: {
    code: string;
    message: string;
  };
}

export interface HealthData {
  status: string;
  env: string;
  database: string;
}

export interface TenantPolicy {
  tenant_id: string;
  default_buffer_minutes: number;
  noshow_autorelease_enabled: boolean;
  noshow_release_minutes: number;
  approval_sla_hours: number;
  max_driver_hours_per_day: number;
  min_driver_rest_minutes: number;
  pool_checkin_radius_meters: number;
  pii_purge_enabled: boolean;
  pii_retention_days: number;
  telemetry_retention_days: number;
  allow_personal_trip_global: boolean;
  allow_external_driver_global: boolean;
  live_tracking_enabled: boolean;
  gps_watchdog_mode: "OFF" | "SHADOW_LOG_ONLY" | "STRICT_ALERT";
  tracking_internal_driver: boolean;
  tracking_self_drive: boolean;
  tracking_external_driver: boolean;
  gps_ping_moving_sec: number;
  gps_ping_idle_sec: number;
  updated_at?: string;
}

export interface Pool {
  id: string;
  tenant_id: string;
  code: string;
  name: string;
  address?: string;
  latitude: number;
  longitude: number;
  radius_meters: number;
  is_active: boolean;
  created_at: string;
  updated_at: string;
}

export interface CreatePoolPayload {
  code: string;
  name: string;
  address?: string;
  latitude: number;
  longitude: number;
  radius_meters: number;
}

export interface UpdatePoolPayload {
  name?: string;
  address?: string;
  latitude?: number;
  longitude?: number;
  radius_meters?: number;
  is_active?: boolean;
}

export interface Vehicle {
  id: string;
  tenant_id: string;
  current_pool_id?: string;
  plate_number: string;
  qr_code: string;
  chassis_no?: string;
  engine_no?: string;
  brand: string;
  model: string;
  year?: number;
  color?: string;
  category: VehicleCategory;
  transmission?: string;
  fuel_type?: string;
  seat_capacity: number;
  current_odometer_km: number;
  service_interval_km: number;
  next_service_km?: number;
  next_service_date?: string;
  key_location_note?: string;
  status: VehicleStatus;
  purchase_date?: string;
  purchase_cost: number;
  monthly_depreciation: number;
  ownership_type: VehicleOwnership;
  vendor_id?: string;
  contract_no?: string;
  contract_start_date?: string;
  contract_end_date?: string;
  monthly_rental_cost: number;
  km_quota_limit?: number;
  allow_personal_trip: boolean;
  allow_external_driver: boolean;
  includes_vendor_driver: boolean;
  tracking_override?: "DEFAULT" | "FORCE_ON" | "FORCE_OFF" | "HARDWARE_GPS";
  tank_capacity_liters?: number;
  baseline_km_per_liter?: number;
  default_fuel_type_code?: string;
  annual_fixed_cost_idr?: number;
  is_replacement_unit: boolean;
  replaces_vehicle_id?: string;
  is_active: boolean;
  created_at: string;
  updated_at: string;
}

export interface RentalVendor {
  id: string;
  tenant_id: string;
  name: string;
  pic_name?: string;
  pic_phone?: string;
  emergency_phone?: string;
  sla_notes?: string;
  is_active: boolean;
  created_at: string;
  updated_at: string;
}

export interface VehicleDocument {
  id: string;
  tenant_id: string;
  vehicle_id: string;
  doc_type: "STNK_ANNUAL" | "STNK_5YEAR" | "KIR" | "INSURANCE" | "TAX" | "CONTRACT";
  doc_number?: string;
  expiry_date: string;
  cost_amount: number;
  file_url?: string;
  reminder_h30_sent: boolean;
  reminder_h7_sent: boolean;
  reminder_h1_sent: boolean;
  created_at: string;
  updated_at: string;
}

export interface FleetCard {
  id: string;
  tenant_id: string;
  vehicle_id?: string;
  card_type: "ETOLL" | "FUEL_CARD";
  card_number: string;
  provider?: string;
  last_balance: number;
  is_active: boolean;
  created_at: string;
  updated_at: string;
}

export interface Employee {
  id: string;
  tenant_id: string;
  employee_id: string;
  full_name: string;
  email: string;
  phone?: string;
  department?: string;
  cost_center_code?: string;
  job_title?: string;
  role: string;
  status: "ACTIVE" | "RESIGNED" | "INACTIVE" | "SUSPENDED";
  supervisor_id?: string;
  delegate_approver_id?: string;
  sim_number?: string;
  sim_expiry_date?: string;
  hris_synced_at?: string;
  created_at: string;
  updated_at: string;
}

export interface DriverScheduleView {
  id: string;
  tenant_id: string;
  driver_id: string;
  employee_id: string;
  driver_name: string;
  sim_type?: string;
  schedule_type: "SHIFT" | "LEAVE" | "SICK" | "PERMIT" | "OFF";
  time_range: string;
  start_time: string;
  end_time: string;
  hris_ref_id?: string;
  notes?: string;
  synced_at: string;
}

export interface InspectionTemplate {
  id: string;
  tenant_id: string;
  vehicle_category: VehicleCategory;
  item_code: string;
  item_label: string;
  is_required: boolean;
  sort_order: number;
  is_active: boolean;
}

export interface ExternalDriverInput {
  name: string;
  relation: string;
  phone: string;
  license_no: string;
  license_expiry: string;
  ktp_url: string;
  sim_url: string;
  waiver_accepted: boolean;
}

export type ApprovalStageType =
  | "SUPERVISOR_APPROVAL"
  | "GA_DISPATCH"
  | "REQUESTER_CONFIRMATION";

export interface BookingApproval {
  id: string;
  tenant_id: string;
  booking_id: string;
  step_order: number;
  approver_id: string;
  approver_name?: string;
  approver_role?: string;
  stage_type?: ApprovalStageType;
  step_label?: string;
  decision: "PENDING" | "APPROVED" | "REJECTED" | "ESCALATED";
  comment?: string;
  decided_at?: string;
  sla_due_at?: string;
  created_at: string;
}

export interface PreemptedBookingSummary {
  id: string;
  booking_code: string;
  requester_id: string;
  requester_name?: string;
  vehicle_id: string;
  previous_status: BookingStatus;
  destination: string;
  start_time: string;
  end_time: string;
}

export interface PreemptedAssignmentSummary {
  id: string;
  assignment_code: string;
  driver_id: string;
  driver_name: string;
  requester_name: string;
  vehicle_note: string;
  destination: string;
  start_time: string;
  end_time: string;
}

export interface Booking {
  id: string;
  tenant_id: string;
  booking_code: string;
  requester_id: string;
  vehicle_id: string;
  driver_mode: DriverMode;
  internal_driver_id?: string;
  trip_purpose: TripPurpose;
  cost_center_code?: string;
  pickup_pool_id?: string;
  return_pool_id?: string;
  destination: string;
  passenger_count: number;
  notes?: string;
  start_time: string;
  end_time: string;
  blocked_range: string;
  is_emergency: boolean;
  override_reason?: string;
  external_driver_name?: string;
  external_driver_relation?: string;
  external_driver_phone?: string;
  external_driver_license_no?: string;
  external_driver_license_expiry?: string;
  status: BookingStatus;
  gate_pass_qr?: string;
  driver_ack_status?:
    | "PENDING"
    | "CONFIRMED"
    | "APPEALED"
    | "APPEAL_APPROVED"
    | "APPEAL_REJECTED";
  driver_ack_at?: string;
  is_schedule_locked?: boolean;
  approvals?: BookingApproval[];
  pending_step?: BookingApproval;
  preempted_bookings?: PreemptedBookingSummary[];
  preempted_driver_assignments?: PreemptedAssignmentSummary[];
  created_at: string;
  updated_at: string;
}

export interface BookingPIIRecord {
  booking_id: string;
  booking_code: string;
  driver_mode: string;
  external_driver_name?: string;
  external_driver_relation?: string;
  external_driver_phone?: string;
  external_driver_license_no?: string;
  external_driver_license_expiry?: string;
  external_driver_ktp_url?: string;
  external_driver_sim_url?: string;
  pii_expires_at?: string;
  waiver_accepted_at?: string;
}

export interface CreateBookingRequest {
  requester_id?: string;
  vehicle_id: string;
  pickup_pool_id?: string;
  return_pool_id?: string;
  trip_purpose: TripPurpose;
  driver_mode: DriverMode;
  internal_driver_id?: string | null;
  destination: string;
  passenger_count: number;
  start_time: string;
  end_time: string;
  notes?: string;
  direct_approve?: boolean;
  override_reason?: string;
  cancel_conflicting?: boolean;
  cancel_all_in_range?: boolean;
  external_driver?: ExternalDriverInput;
}

export interface DispatchBookingPayload {
  vehicle_id?: string;
  driver_mode?: DriverMode;
  internal_driver_id?: string | null;
  finalize_approve?: boolean;
  reason?: string;
  override_reason?: string;
}

export interface AvailableDriver {
  driver_id: string;
  user_id: string;
  employee_id: string;
  full_name: string;
  phone?: string;
  home_pool_id?: string;
  sim_type?: string;
  sim_number?: string;
  is_available: boolean;
  is_holiday_overtime?: boolean;
  holiday_note?: string;
}

export type DriverAssignmentStatus =
  | "SCHEDULED"
  | "IN_PROGRESS"
  | "COMPLETED"
  | "CANCELLED";

export interface DriverAssignment {
  id: string;
  tenant_id: string;
  assignment_code: string;
  driver_id: string;
  driver_name: string;
  driver_employee_id: string;
  driver_user_id: string;
  requester_id: string;
  requester_name: string;
  requester_department?: string;
  requester_phone?: string;
  assigned_by: string;
  assigned_by_name: string;
  assignment_type: "DRIVER_ONLY" | "STANDBY_EVENT";
  vehicle_note: string;
  destination: string;
  trip_purpose: "OPERASIONAL";
  start_time: string;
  end_time: string;
  blocked_range: string;
  status: DriverAssignmentStatus;
  notes?: string;
  cancel_reason?: string;
  driver_ack_status?:
    | "PENDING"
    | "CONFIRMED"
    | "APPEALED"
    | "APPEAL_APPROVED"
    | "APPEAL_REJECTED";
  driver_ack_at?: string;
  driver_appeal_category?: string;
  driver_appeal_reason?: string;
  gate_pass_qr?: string;
  qr_image_data_url?: string;
  gate_checkout_at?: string;
  gate_checkout_by_name?: string;
  gate_returned_at?: string;
  created_at: string;
  updated_at: string;
}

export interface CreateDriverAssignmentPayload {
  driver_id: string;
  requester_id: string;
  assignment_type?: "DRIVER_ONLY" | "STANDBY_EVENT";
  vehicle_note?: string;
  destination: string;
  start_time: string;
  end_time: string;
  notes?: string;
}

export type DriverAppealStatus =
  | "APPEALED"
  | "APPEAL_APPROVED"
  | "APPEAL_REJECTED";

export interface DriverAppealItem {
  id: string;
  task_kind: "POOL_BOOKING" | "DRIVER_ASSIGNMENT";
  task_id: string;
  task_code: string;
  task_status: string;
  driver_id: string;
  driver_user_id: string;
  driver_name: string;
  driver_employee_id: string;
  requester_name: string;
  vehicle_label: string;
  destination: string;
  start_time: string;
  end_time: string;
  is_emergency: boolean;
  ack_status: DriverAppealStatus;
  appeal_category: string;
  appeal_reason: string;
  appealed_at: string;
  reviewed_by_name?: string;
  reviewed_at?: string;
  review_notes?: string;
}

export interface DriverAppealListResponse {
  pending_count: number;
  total: number;
  items: DriverAppealItem[];
}

export interface DriverJobHistoryItem {
  task_kind: "POOL_BOOKING" | "DRIVER_ASSIGNMENT";
  task_id: string;
  task_code: string;
  status: string;
  driver_id: string;
  driver_name: string;
  driver_employee_id: string;
  requester_name: string;
  requester_department?: string;
  vehicle_label: string;
  plate_number?: string;
  destination: string;
  start_time: string;
  end_time: string;
  actual_start_at?: string;
  actual_end_at?: string;
  start_odometer_km?: number;
  end_odometer_km?: number;
  distance_km?: number;
  duration_minutes?: number;
  completed_at: string;
}

export interface DriverJobHistorySummary {
  total_completed: number;
  total_cancelled: number;
  pool_trips: number;
  non_pool_trips: number;
  total_distance_km: number;
  total_duration_minutes: number;
}

export interface DriverJobHistoryResponse {
  summary: DriverJobHistorySummary;
  items: DriverJobHistoryItem[];
}

export interface VehicleUsageHistoryItem {
  booking_id: string;
  booking_code: string;
  status: string;
  trip_purpose: string;
  driver_mode: string;
  requester_name: string;
  requester_department?: string;
  driver_name?: string;
  pickup_pool_name?: string;
  return_pool_name?: string;
  destination: string;
  start_time: string;
  end_time: string;
  actual_start_at?: string;
  actual_end_at?: string;
  start_odometer_km?: number;
  end_odometer_km?: number;
  distance_km?: number;
  duration_minutes?: number;
  trip_cost: number;
}

export interface VehicleUsageHistorySummary {
  total_trips: number;
  completed_trips: number;
  active_trips: number;
  cancelled_trips: number;
  total_distance_km: number;
  total_duration_minutes: number;
  total_trip_cost: number;
  unique_requesters: number;
}

export interface VehicleUsageHistoryResponse {
  vehicle_id: string;
  plate_number: string;
  vehicle_name: string;
  summary: VehicleUsageHistorySummary;
  items: VehicleUsageHistoryItem[];
}

export interface WorkOrder {
  id: string;
  tenant_id: string;
  vehicle_id: string;
  vendor_id?: string;
  order_type: string;
  status: string;
  is_unsafe_to_drive: boolean;
  workshop_name?: string;
  odometer_at_service?: number;
  issue_summary: string;
  blocked_range?: string;
  parts_cost: number;
  labor_cost: number;
  warranty_until?: string;
  estimated_finish_at?: string;
  created_at: string;
  updated_at: string;
}

export interface GeofenceAlert {
  id: string;
  tenant_id: string;
  vehicle_id: string;
  booking_id?: string;
  alert_type: string;
  message?: string;
  latitude?: number;
  longitude?: number;
  acknowledged_by?: string | null;
  acknowledged_at?: string | null;
  created_at: string;
}

export interface AuditLog {
  id: number;
  tenant_id: string;
  actor_type: string;
  actor_id?: string;
  actor_role?: string;
  module: string;
  action: string;
  entity_type: string;
  entity_id?: string;
  before_data?: Record<string, unknown> | null;
  after_data?: Record<string, unknown> | null;
  reason?: string;
  ip_address?: string;
  user_agent?: string;
  platform?: string;
  device_id?: string;
  created_at: string;
}

export interface DevPersona {
  id: string;
  name: string;
  role: UserRole;
  label: string;
}

// ============================================================================
// Enterprise Wave 1 Types (000003 & 000004 — OpenAPI v2.6.0)
// ============================================================================

export type ScopeType = "ALL_TENANT" | "POOL" | "DEPARTMENT" | "OWNERSHIP";

export interface UserScope {
  id: string;
  tenant_id: string;
  user_id: string;
  role_code: UserRole;
  scope_type: ScopeType;
  pool_id?: string | null;
  department_code?: string | null;
  ownership_type?: VehicleOwnership | null;
  permissions_json: string[];
  is_active: boolean;
  created_at: string;
  updated_at: string;
}

export interface ApprovalDelegation {
  id: string;
  tenant_id: string;
  delegator_user_id: string;
  delegate_user_id: string;
  valid_from: string;
  valid_until: string;
  reason: string;
  is_active: boolean;
  created_by: string;
  created_at: string;
}

export interface UserSession {
  id: string;
  tenant_id: string;
  user_id?: string | null;
  session_type: "WEB" | "MOBILE" | "KIOSK_DEVICE" | "API_TOKEN";
  device_name: string;
  pool_id?: string | null;
  ip_address?: string | null;
  user_agent?: string | null;
  last_used_at?: string | null;
  expires_at: string;
  revoked_at?: string | null;
  revoked_reason?: string | null;
  created_at: string;
}

export interface CreateKioskTokenResponse {
  session: UserSession;
  kiosk_token: string;
}

export interface ReferenceItem {
  id: string;
  tenant_id: string;
  category: string;
  code: string;
  label: string;
  description?: string | null;
  sort_order: number;
  is_system: boolean;
  is_active: boolean;
  metadata: Record<string, unknown>;
  created_at: string;
  updated_at: string;
}

export type CustomFieldEntityType =
  | "VEHICLE"
  | "EMPLOYEE"
  | "BOOKING"
  | "WORK_ORDER"
  | "VENDOR"
  | "INCIDENT"
  | "ISSUE"
  | "EQUIPMENT";

export type CustomFieldDataType =
  | "TEXT"
  | "NUMBER"
  | "DATE"
  | "SELECT"
  | "MULTI_SELECT"
  | "BOOLEAN";

export interface CustomFieldDef {
  id: string;
  tenant_id: string;
  entity_type: CustomFieldEntityType;
  field_key: string;
  label: string;
  data_type: CustomFieldDataType;
  options_json: string[];
  validation_json: Record<string, unknown>;
  is_required: boolean;
  show_in_table: boolean;
  show_in_mobile: boolean;
  sort_order: number;
  is_active: boolean;
  created_at: string;
  updated_at: string;
}

export interface CustomFieldValue {
  id?: string;
  tenant_id: string;
  entity_type: CustomFieldEntityType;
  entity_id: string;
  values_json: Record<string, unknown>;
  updated_by?: string | null;
  updated_at?: string;
}

export type ConnectorType =
  | "HRIS"
  | "ERP"
  | "WHATSAPP"
  | "GPS_TRACKER"
  | "SSO_OIDC";

export type AuthType =
  | "NONE"
  | "API_KEY"
  | "BEARER"
  | "BASIC"
  | "OAUTH2_CLIENT";

export interface IntegrationConnector {
  id: string;
  tenant_id: string;
  code: string;
  name: string;
  connector_type: ConnectorType;
  base_url: string;
  auth_type: AuthType;
  auth_config_mask: string;
  auth_header_name?: string;
  endpoints_json: Record<string, unknown>;
  field_mapping_json: Record<string, string>;
  sync_enabled: boolean;
  sync_cron?: string | null;
  last_sync_at?: string | null;
  last_sync_status?: "SUCCESS" | "PARTIAL" | "FAILED" | null;
  last_sync_summary: Record<string, unknown>;
  is_active: boolean;
  created_at: string;
  updated_at: string;
}

export interface ConnectorTestResponse {
  reachable: boolean;
  status_code?: number;
  latency_ms: number;
  tested_url?: string;
  message: string;
}

export interface Webhook {
  id: string;
  tenant_id: string;
  connector_id?: string | null;
  direction: "INBOUND" | "OUTBOUND";
  name: string;
  endpoint_token?: string | null;
  target_url?: string | null;
  events: string[];
  scope_filter_json: Record<string, unknown>;
  signing_secret_mask: string;
  has_previous_secret: boolean;
  secret_grace_until?: string | null;
  timeout_ms: number;
  max_retries: number;
  is_active: boolean;
  created_at: string;
  updated_at: string;
}

export interface CreateWebhookResponse {
  webhook: Webhook;
  signing_secret: string;
}

export interface RotateSecretResponse {
  webhook: Webhook;
  signing_secret: string;
  secret_grace_until: string;
}

export interface WebhookDelivery {
  id: string;
  tenant_id: string;
  webhook_id: string;
  direction: "INBOUND" | "OUTBOUND";
  event_name: string;
  idempotency_key: string;
  request_headers: Record<string, unknown>;
  request_payload: Record<string, unknown>;
  response_status?: number | null;
  response_body?: string | null;
  duration_ms?: number | null;
  attempt_count: number;
  status: "PENDING" | "DELIVERED" | "RETRYING" | "FAILED" | "DEAD_LETTER";
  next_retry_at?: string | null;
  error_message?: string | null;
  created_at: string;
  completed_at?: string | null;
}

export type IssueSource =
  | "INSPECTION"
  | "MOBILE"
  | "WEB"
  | "DTC"
  | "RECALL"
  | "DRIVER_REPORT";

export type IssuePriority = "LOW" | "MEDIUM" | "HIGH" | "CRITICAL";

export type IssueStatus =
  | "OPEN"
  | "TRIAGED"
  | "IN_WORK_ORDER"
  | "RESOLVED"
  | "CLOSED"
  | "WONT_FIX";

export interface WarrantySummary {
  id: string;
  vehicle_id: string;
  coverage_type: string;
  component_category: string;
  policy_number?: string | null;
  provider_name: string;
  valid_from_date: string;
  valid_until_date: string;
  valid_until_km?: number | null;
}

export interface Issue {
  id: string;
  tenant_id: string;
  issue_number: string;
  vehicle_id: string;
  booking_id?: string | null;
  source: IssueSource;
  category: string;
  title: string;
  description?: string | null;
  dtc_code?: string | null;
  priority: IssuePriority;
  is_unsafe_to_drive: boolean;
  status: IssueStatus;
  odometer_km?: number | null;
  photo_urls: string[];
  work_order_id?: string | null;
  reported_by?: string | null;
  assigned_to?: string | null;
  resolved_at?: string | null;
  resolution_notes?: string | null;
  created_at: string;
  updated_at: string;
}

export interface IssueDetail {
  issue: Issue;
  active_warranties: WarrantySummary[];
}

export interface WorkOrderItem {
  id: string;
  tenant_id: string;
  work_order_id: string;
  item_type: "LABOR" | "PART" | "SUBLET" | "FEE" | "DISCOUNT";
  part_id?: string | null;
  description: string;
  qty: number;
  unit_cost: number;
  tax_amount: number;
  subtotal: number;
  warranty_id?: string | null;
  warranty_claimed: boolean;
  created_at: string;
  updated_at: string;
}

export interface WorkOrderDetail {
  work_order: WorkOrder;
  items: WorkOrderItem[];
  active_warranties: WarrantySummary[];
}

export interface IncidentReport {
  id: string;
  tenant_id: string;
  booking_id?: string | null;
  vehicle_id: string;
  incident_type: "ACCIDENT" | "BREAKDOWN" | "DAMAGE" | "THEFT";
  chronology: string;
  location?: { latitude: number; longitude: number } | null;
  photo_urls: string[];
  insurance_claim_no?: string | null;
  own_risk_amount: number;
  billed_to?: "COMPANY" | "PERSONAL" | null;
  work_order_id?: string | null;
  reported_by: string;
  occurred_at: string;
  created_at: string;
}

export interface TrafficFine {
  id: string;
  tenant_id: string;
  vehicle_id: string;
  booking_id?: string | null;
  violation_at: string;
  ticket_number?: string | null;
  amount: number;
  billed_to: "COMPANY" | "PERSONAL";
  status: "UNPAID" | "PAID" | "DISPUTED";
  driver_note?: string | null;
  receipt_url?: string | null;
  paid_at?: string | null;
  created_at: string;
}

export interface Geofence {
  id: string;
  tenant_id: string;
  name: string;
  fence_type: "POOL" | "OPERATIONAL_ZONE" | "WORKSHOP";
  area_geojson?: unknown;
  is_active: boolean;
  created_at: string;
  updated_at: string;
}

export interface VehicleLocationResponse {
  vehicle_id: string;
  latest?: {
    latitude: number;
    longitude: number;
    speed_kmh?: number;
    heading?: number;
    source: string;
    recorded_at: string;
  } | null;
  history: Array<{
    latitude: number;
    longitude: number;
    speed_kmh?: number;
    recorded_at: string;
  }>;
}

export interface HandoverPayload {
  vehicle_qr_code: string;
  odometer_km: number;
  fuel_level_pct?: number;
  fleet_card_id?: string | null;
  card_balance?: number | null;
  checklist_result: Record<string, boolean>;
  photo_urls: string[];
  gps?: { latitude: number; longitude: number };
  notes?: string;
  inspection_duration_sec?: number;
  client_submitted_at?: string;
}

export interface CreateExpensePayload {
  expense_type: "FUEL" | "ETOLL" | "PARKING" | "WASH" | "FINE" | "OTHER";
  amount: number;
  liters?: number;
  fuel_type_code?: string;
  unit_price_per_liter?: number;
  is_full_tank?: boolean;
  fleet_card_id?: string;
  cost_center_code?: string;
  billed_to: "COMPANY" | "PERSONAL";
  receipt_url?: string;
}

export interface MaintenanceChecklistItem {
  code: string;
  label: string;
  category?: string;
  is_required: boolean;
  checked?: boolean;
  note?: string;
}

export type MaintenanceProgramType =
  | "OIL_CHANGE"
  | "PERIODIC_SERVICE"
  | "TIRE_REPLACEMENT"
  | "MONTHLY_INSPECTION"
  | "ANNUAL_SERVICE"
  | "RENTAL_MAINTENANCE"
  | "CONTRACT_RENEWAL";

export type MaintenanceProgramStatus =
  | "SCHEDULED"
  | "DUE_SOON"
  | "OVERDUE"
  | "VENDOR_COORDINATING"
  | "IN_SERVICE"
  | "COMPLETED"
  | "PAUSED";

export interface MaintenanceProgram {
  id: string;
  tenant_id: string;
  vehicle_id: string;
  plate_number?: string;
  vehicle_name?: string;
  ownership_type?: string;
  current_odometer_km?: number;
  program_type: MaintenanceProgramType;
  title: string;
  cadence_type: "MONTHLY" | "ANNUAL" | "ODOMETER" | "HYBRID" | "CONTRACT_END";
  interval_months?: number | null;
  interval_km?: number | null;
  reminder_days_before: number;
  reminder_km_before: number;
  responsibility: "INTERNAL_GA" | "RENTAL_VENDOR";
  vendor_id?: string | null;
  vendor_name?: string | null;
  requires_replacement_unit: boolean;
  checklist_items: MaintenanceChecklistItem[];
  last_done_date?: string | null;
  last_done_km?: number | null;
  next_due_date?: string | null;
  next_due_km?: number | null;
  status: MaintenanceProgramStatus;
  computed_status: MaintenanceProgramStatus;
  days_until_due?: number | null;
  km_until_due?: number | null;
  vendor_ticket_ref?: string | null;
  notes?: string | null;
  is_active: boolean;
  created_at: string;
  updated_at: string;
}

export interface VehicleMedicalTimelineItem {
  id: string;
  source: "MEDICAL_RECORD" | "WORK_ORDER" | "ISSUE" | "INCIDENT" | "DOCUMENT";
  event_type: string;
  event_date: string;
  title: string;
  description?: string;
  status?: string;
  odometer_km?: number | null;
  provider_name?: string;
  responsibility?: string;
  covered_by_rental: boolean;
  cost_amount: number;
  replacement_unit?: string;
  checklist_result?: MaintenanceChecklistItem[];
}

export interface VehicleHealthSummary {
  health_score: number;
  overdue_programs: number;
  due_soon_programs: number;
  coordinating_count: number;
  open_issues: number;
  open_work_orders: number;
  total_cost_ytd: number;
  rental_days_remaining?: number | null;
  rental_contract_alert?: "OK" | "H60" | "H30" | "EXPIRED";
  km_quota_used_pct?: number | null;
}

export interface VehicleMedicalHistoryResponse {
  vehicle: Vehicle;
  vendor_name?: string | null;
  health_summary: VehicleHealthSummary;
  programs: MaintenanceProgram[];
  timeline: VehicleMedicalTimelineItem[];
}

export interface CompleteMaintenanceProgramPayload {
  performed_date: string;
  odometer_km?: number;
  provider_name: string;
  covered_by_rental: boolean;
  cost_amount: number;
  summary: string;
  findings?: string;
  checklist_result?: MaintenanceChecklistItem[];
  replacement_plate?: string;
  new_contract_no?: string;
  new_contract_end_date?: string;
  next_recommended_date?: string;
  next_recommended_km?: number;
}

export interface CreateVehicleMedicalRecordPayload {
  record_type: string;
  performed_date: string;
  odometer_km?: number;
  provider_name: string;
  responsibility: "INTERNAL_GA" | "RENTAL_VENDOR";
  covered_by_rental: boolean;
  cost_amount: number;
  summary: string;
  findings?: string;
  replacement_plate?: string;
}

export type StorageProvider =
  | "LOCAL"
  | "MINIO"
  | "RUSTFS"
  | "GCS_S3"
  | "AWS_S3"
  | "CLOUDFLARE_R2"
  | "S3_CUSTOM";

export interface ObjectStorageSettings {
  tenant_id: string;
  provider: StorageProvider;
  endpoint: string;
  bucket: string;
  region: string;
  access_key_masked: string;
  has_access_key: boolean;
  has_secret_key: boolean;
  use_path_style: boolean;
  public_base_url: string;
  presign_ttl_minutes: number;
  fallback_local_read: boolean;
  is_active: boolean;
  last_test_at?: string | null;
  last_test_status?: "OK" | "FAILED" | null;
  last_test_message: string;
  updated_at?: string | null;
  active_runtime_driver: string;
  active_runtime_provider: string;
  active_runtime_bucket: string;
}

export interface UpdateObjectStoragePayload {
  provider: StorageProvider;
  endpoint: string;
  bucket: string;
  region: string;
  access_key?: string;
  secret_key?: string;
  use_path_style: boolean;
  public_base_url: string;
  presign_ttl_minutes: number;
  fallback_local_read: boolean;
  is_active: boolean;
}

export interface StorageTestResult {
  reachable: boolean;
  can_write: boolean;
  latency_ms: number;
  provider: string;
  endpoint: string;
  bucket: string;
  message: string;
}

export interface MediaUploadResult {
  receipt_image_url: string;
  media_url: string;
  object_key: string;
  category: string;
  storage_driver: string;
  storage_provider: string;
  bucket: string;
  trip_code?: string;
  booking_id?: string;
  driver_assignment_id?: string;
  presigned_url?: string;
  file_size_bytes: number;
  content_type: string;
}

export type DriverExpenseCategory =
  | "FUEL"
  | "ETOLL"
  | "PARKING"
  | "TIRE_REPAIR"
  | "WASH"
  | "MEAL"
  | "FINE"
  | "OTHER";

export type DriverExpenseStatus = "SUBMITTED" | "VERIFIED" | "REJECTED";

export interface DriverExpenseReport {
  id: string;
  task_kind: "POOL_BOOKING" | "DRIVER_ASSIGNMENT";
  booking_id?: string;
  driver_assignment_id?: string;
  trip_expense_id?: string;
  task_code: string;
  task_label: string;
  reporter_name?: string;
  reporter_role?: string;
  driver_name?: string;
  expense_category: DriverExpenseCategory;
  amount: number;
  liters?: number;
  fuel_type_code?: string;
  unit_price_per_liter?: number;
  is_full_tank?: boolean;
  merchant_name?: string;
  description?: string;
  receipt_image_url: string;
  billed_to: "COMPANY" | "PERSONAL";
  status: DriverExpenseStatus;
  expense_date: string;
  created_at: string;
  updated_at: string;
}

export interface DriverExpenseListResponse {
  total_amount: number;
  total_count: number;
  submitted_count: number;
  verified_count: number;
  items: DriverExpenseReport[];
}

export interface CreateDriverExpensePayload {
  task_kind: "POOL_BOOKING" | "DRIVER_ASSIGNMENT";
  booking_id?: string;
  driver_assignment_id?: string;
  expense_category: DriverExpenseCategory;
  amount: number;
  liters?: number;
  fuel_type_code?: string;
  unit_price_per_liter?: number;
  is_full_tank?: boolean;
  merchant_name?: string;
  description?: string;
  receipt_image_url: string;
  billed_to?: "COMPANY" | "PERSONAL";
}

export interface UpdateDriverExpensePayload {
  expense_category?: DriverExpenseCategory;
  amount?: number;
  liters?: number;
  fuel_type_code?: string;
  unit_price_per_liter?: number;
  is_full_tank?: boolean;
  merchant_name?: string;
  description?: string;
  receipt_image_url?: string;
  billed_to?: "COMPANY" | "PERSONAL";
  status?: DriverExpenseStatus;
}

export interface AlertsSummaryResponse {
  pending_approvals_count: number;
  pending_appeals_count: number;
  critical_issues_count: number;
  overdue_vehicles: Array<{
    id: string;
    plate_number: string;
    brand: string;
    model: string;
  }>;
  critical_issues: Array<{
    id: string;
    vehicle_id: string;
    issue_number: string;
    title: string;
    priority: string;
    is_unsafe_to_drive: boolean;
  }>;
  geofence_alerts: Array<{
    id: string;
    alert_type: string;
    message: string;
    created_at: string;
  }>;
  expiring_documents: Array<{
    id: string;
    vehicle_id: string;
    plate_number: string;
    doc_type: string;
    doc_number: string;
    expiry_date: string;
    days_left: number;
  }>;
}

// ---------- Aviation-Style Pre-Flight & Post-Flight Trip Report ----------

export interface TripFlightChecklistItem {
  code: string;
  label: string;
  checked: boolean;
  group: "DOCUMENT" | "VEHICLE";
}

export interface TripFlightPhoto {
  slot: "FRONT" | "LEFT" | "BACK" | "RIGHT" | "ODOMETER_FUEL" | "OTHER";
  label: string;
  url: string;
  object_id?: string;
}

export interface TripFlightPhase {
  completed_at?: string;
  odometer_km?: number;
  fuel_level_pct?: number;
  etoll_balance?: number;
  notes?: string;
  ready_confirmed: boolean;
  document_checklist: TripFlightChecklistItem[];
  vehicle_checklist: TripFlightChecklistItem[];
  photos: TripFlightPhoto[];
  photo_count: number;
  damage_pins: DamagePin[];
}

export interface DamagePin {
  id: string;
  view: "TOP" | "FRONT" | "BACK" | "LEFT" | "RIGHT";
  x: number;
  y: number;
  note: string;
  photo_url?: string;
  is_existing?: boolean;
  created_at?: string;
}

export interface ImpactedBookingSummary {
  id: string;
  booking_code: string;
  status: string;
  requester_name: string;
  destination: string;
  start_time: string;
  end_time: string;
}

export interface VehicleWarrantyInfo {
  id: string;
  coverage_type: string;
  component_category: string;
  policy_number?: string;
  provider_name: string;
  valid_from_date: string;
  valid_until_date: string;
  valid_until_km?: number;
}

export interface DriverFatigueItem {
  driver_id: string;
  driver_name: string;
  driver_employee_id: string;
  work_hours_24h: number;
  rest_hours_since_last?: number;
  fatigue_warning: boolean;
  fatigue_reason?: string;
}

export interface DriverFatigueSummaryResponse {
  server_now: string;
  items: DriverFatigueItem[];
}

export interface FallbackClosePayload {
  fallback_close_reason: string;
  end_odometer_km?: number;
  end_fuel_pct?: number;
  end_notes?: string;
  driver_clearance_status?: "GO" | "GO_WITH_DEFECT" | "NO_GO";
}

export interface TripFlightExpense {
  id: string;
  expense_category: string;
  amount: number;
  liters?: number;
  fuel_type_code?: string;
  unit_price_per_liter?: number;
  is_full_tank?: boolean;
  merchant_name?: string;
  description?: string;
  receipt_image_url: string;
  billed_to: "COMPANY" | "PERSONAL";
  status: string;
  expense_date: string;
}

export interface FuelEfficiencyAnalytics {
  odometer_delta_km?: number;
  gps_distance_km?: number;
  gps_point_count: number;
  distance_variance_pct?: number;
  tank_capacity_liters?: number;
  baseline_km_per_liter?: number;
  start_fuel_pct?: number;
  end_fuel_pct?: number;
  total_fuel_cost_idr: number;
  total_fuel_liters: number;
  total_trip_cost_idr: number;
  cash_out_fuel_cost_per_km?: number;
  cash_out_total_cost_per_km?: number;
  raw_km_per_liter?: number;
  estimated_liters_used?: number;
  tank_adjusted_km_per_liter?: number;
  tank_adjusted_cost_per_km?: number;
  tank_adjusted_status: "OK" | "INSUFFICIENT_DATA";
  tank_remaining_note?: string;
  full_to_full_km_per_liter?: number;
  full_to_full_cost_per_km?: number;
  full_to_full_status: "OK" | "INSUFFICIENT_DATA";
  fuel_anomaly_flags: string[];
}

export interface TripFlightLinkedIssue {
  id: string;
  issue_number: string;
  title: string;
  category: string;
  priority: string;
  status: string;
  is_unsafe_to_drive: boolean;
  created_at: string;
}

export interface TripFlightReportItem {
  task_kind: "POOL_BOOKING" | "DRIVER_ASSIGNMENT";
  task_id: string;
  task_code: string;
  status: string;
  driver_id: string;
  driver_name: string;
  driver_employee_id: string;
  requester_name: string;
  requester_department?: string;
  vehicle_id?: string;
  vehicle_label: string;
  plate_number?: string;
  destination: string;
  gate_pass_qr?: string;
  scheduled_start: string;
  scheduled_end: string;
  driver_ack_at?: string;
  task_started_at?: string;
  gate_checkout_at?: string;
  gate_returned_at?: string;
  task_completed_at?: string;
  effective_start_at?: string;
  effective_end_at?: string;
  is_live_running: boolean;
  is_overdue: boolean;
  duration_minutes: number;
  duration_basis:
    | "GATE_TO_GATE"
    | "START_TO_FINISH"
    | "LIVE_RUNNING"
    | "SCHEDULE_FALLBACK";
  start_odometer_km?: number;
  end_odometer_km?: number;
  distance_km?: number;
  delta_km?: number;
  start_fuel_pct?: number;
  end_fuel_pct?: number;
  total_fuel_liters: number;
  km_per_liter?: number;
  cost_per_km?: number;
  fuel_anomaly_flags: string[];
  pre_photo_count: number;
  post_photo_count: number;
  expense_count: number;
  expense_total: number;
  needs_attention: boolean;
  attention_level: "CLEAR" | "WATCH" | "ACTION_REQUIRED";
  attention_keywords: string[];
  attention_summary?: string;
  failed_checklist_items: string[];
  start_notes?: string;
  end_notes?: string;
  driver_clearance_status?: "GO" | "GO_WITH_DEFECT" | "NO_GO" | "";
  preflight_duration_sec?: number;
  preflight_declaration: boolean;
  preflight_declared_at?: string;
  pencil_whipping_suspected: boolean;
  acknowledged_open_issue_ids: string[];
  last_device_battery_pct?: number;
  last_device_is_charging?: boolean;
  battery_loss_detected: boolean;
  moving_duration_sec: number;
  standby_duration_sec: number;
  telemetry_coverage_pct?: number;
  gps_offline_incidents_count: number;
  closed_by_fallback_user_id?: string;
  closed_by_fallback_name?: string;
  fallback_close_reason?: string;
  work_hours_24h: number;
  rest_hours_since_last?: number;
  fatigue_warning: boolean;
  fatigue_reason?: string;
  is_exception: boolean;
  sort_time: string;
}

export interface TripFlightReportSummary {
  total_trips: number;
  active_live_trips: number;
  completed_trips: number;
  attention_trips: number;
  exception_trips: number;
  no_go_trips: number;
  battery_loss_trips: number;
  total_distance_km: number;
  total_duration_minutes: number;
  total_expenses: number;
}

export interface TripFlightReportListResponse {
  server_now: string;
  summary: TripFlightReportSummary;
  items: TripFlightReportItem[];
}

export interface TripFlightDossier extends TripFlightReportItem {
  server_now: string;
  gate_checkout_by_name?: string;
  gate_returned_by_name?: string;
  keys_returned_at?: string;
  pre_flight: TripFlightPhase;
  post_flight: TripFlightPhase;
  expenses: TripFlightExpense[];
  linked_issues: TripFlightLinkedIssue[];
  impacted_bookings: ImpactedBookingSummary[];
  active_warranties: VehicleWarrantyInfo[];
  fuel_efficiency_analytics?: FuelEfficiencyAnalytics;
}

export interface EffectiveTrackingConfig {
  tracking_active: boolean;
  watchdog_mode: "OFF" | "SHADOW_LOG_ONLY" | "STRICT_ALERT";
  ping_moving_sec: number;
  ping_idle_sec: number;
  vehicle_override: "DEFAULT" | "FORCE_ON" | "FORCE_OFF" | "HARDWARE_GPS";
  driver_mode: string;
  reason_label: string;
}

export interface VehicleEfficiencyItem {
  rank: number;
  vehicle_id: string;
  plate_number: string;
  brand_model: string;
  category: string;
  ownership_type: "OWNED" | "RENTED";
  pool_id?: string;
  pool_name?: string;
  tracking_override: string;
  tank_capacity_liters?: number;
  default_fuel_type_code?: string;
  total_trips: number;
  total_km: number;
  active_hours: number;
  total_fuel_liters: number;
  total_fuel_cost_idr: number;
  total_toll_parking_idr: number;
  total_maintenance_cost_idr: number;
  fixed_cost_prorated_idr: number;
  over_quota_penalty_idr: number;
  km_quota_limit?: number;
  avg_km_per_liter?: number;
  baseline_km_per_liter?: number;
  variance_vs_baseline_pct?: number;
  fuel_cost_per_km?: number;
  maintenance_cost_per_km?: number;
  running_cost_per_km?: number;
  true_tco_total_idr: number;
  true_tco_per_km?: number;
  utilization_pct: number;
  low_utilization_flag: boolean;
  efficiency_grade:
    | "EFISIEN"
    | "PERLU_TUNE_UP"
    | "BOROS_EVALUASI"
    | "BELUM_ADA_DATA";
}

export interface FleetEfficiencySummary {
  total_vehicles: number;
  evaluated_vehicles: number;
  fleet_total_km: number;
  fleet_total_tco_idr: number;
  fleet_avg_km_per_liter?: number;
  fleet_avg_tco_per_km?: number;
  most_efficient_vehicle?: VehicleEfficiencyItem;
  least_efficient_vehicle?: VehicleEfficiencyItem;
}

export interface OwnershipComparisonItem {
  category: string;
  ownership_type: "OWNED" | "RENTED";
  vehicle_count: number;
  total_km: number;
  avg_km_per_liter?: number;
  avg_running_cost_per_km?: number;
  avg_tco_per_km?: number;
  total_tco_idr: number;
}

export interface FleetEfficiencyResponse {
  period_from: string;
  period_to: string;
  period_days: number;
  sort_by: string;
  summary: FleetEfficiencySummary;
  ownership_comparison: OwnershipComparisonItem[];
  vehicles: VehicleEfficiencyItem[];
}

export interface DriverEfficiencyItem {
  driver_id: string;
  driver_name: string;
  driver_type: string;
  trip_count: number;
  total_km: number;
  total_liters: number;
  total_fuel_cost_idr: number;
  avg_km_per_liter?: number;
  fuel_cost_per_km?: number;
  anomaly_count: number;
}

export interface PushDeliveryLogItem {
  id: string;
  user_id?: string;
  event_type: string;
  title: string;
  body: string;
  data_json?: Record<string, unknown>;
  status: "SENT" | "SKIPPED" | "FAILED";
  fcm_message_id?: string;
  error_message?: string;
  created_at: string;
}

export interface PushRegisteredDevice {
  id: string;
  user_id: string;
  full_name: string;
  email: string;
  role: string;
  platform: string;
  device_name: string;
  app_version: string;
  token_mask: string;
  last_seen_at: string;
}

export interface PushSettingsView {
  tenant_id: string;
  provider: "FCM_V1" | "DISABLED";
  project_id: string;
  client_email: string;
  has_service_account: boolean;
  is_active: boolean;
  active_devices_count: number;
  last_test_at?: string;
  last_test_status?: "OK" | "FAILED";
  last_test_message: string;
  updated_at?: string;
  env_fallback_active: boolean;
  registered_devices?: PushRegisteredDevice[];
  delivery_logs: PushDeliveryLogItem[];
}

export interface UpdatePushSettingsPayload {
  provider: "FCM_V1" | "DISABLED";
  service_account_json?: string;
  is_active: boolean;
}

export interface TestPushResult {
  status: "OK" | "FAILED";
  message: string;
  sent: number;
  failed: number;
}
