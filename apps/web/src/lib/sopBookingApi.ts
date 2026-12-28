const API_BASE =
  process.env.NEXT_PUBLIC_API_BASE_URL?.replace(/\/+$/, "") ||
  "http://localhost:8080/api/v1";

export interface SOPPolicy {
  tenant_id: string;
  fast_track_max_hours: number;
  fast_track_in_town_only: boolean;
  require_pre_checkout_inspection: boolean;
  gps_tracking_required_internal_driver: boolean;
  gps_tracking_required_self_drive: boolean;
  gps_silence_alert_minutes: number;
  gps_violation_escalation_threshold: number;
  key_custody_location: "SECURITY_POST" | "GA_DESK" | "SMART_CABINET";
  key_return_timeout_minutes: number;
  public_booking_enabled: boolean;
  updated_at?: string;
}

export interface PoolSummary {
  id: string;
  code: string;
  name: string;
  address: string;
  available_units: number;
}

export interface VehicleOption {
  id: string;
  pool_id: string;
  plate_number: string;
  brand_model: string;
  category: string;
  transmission: string;
  seat_capacity: number;
  ownership_type: "OWNED" | "RENTED";
  current_odometer_km: number;
  allow_personal_trip: boolean;
  allow_external_driver: boolean;
  status: string;
}

export interface PublicBootstrapData {
  tenant_id: string;
  tenant_code: string;
  tenant_name: string;
  policy: SOPPolicy;
  pools: PoolSummary[];
  vehicles: VehicleOption[];
}

export interface ComplianceLogItem {
  id: string;
  booking_id?: string;
  violation_type: string;
  severity: string;
  silence_minutes: number;
  detected_at: string;
  user_explanation?: string;
  audit_status: "OPEN" | "AUTO_VERIFIED_BLANK_SPOT" | "VALID_VIOLATION" | "EXCUSED";
  review_notes?: string;
}

export interface UserComplianceSummary {
  user_id: string;
  window_days: number;
  total_gps_violations: number;
  open_violations: number;
  blank_spot_excused_count: number;
  key_overdue_count: number;
  requires_two_step_escalate: boolean;
  recent_incidents: ComplianceLogItem[];
}

export interface EmployeeLookupData {
  id: string;
  employee_id: string;
  full_name: string;
  department: string;
  job_title: string;
  email_masked: string;
  phone_masked: string;
  has_valid_sim: boolean;
  sim_expiry_date?: string;
  has_supervisor: boolean;
  compliance: {
    window_days: number;
    total_gps_violations: number;
    open_violations: number;
    blank_spot_excused_count: number;
    key_overdue_count: number;
    requires_two_step_escalate: boolean;
  };
}

export interface PublicBookingSubmitPayload {
  identifier: string;
  pickup_pool_id: string;
  vehicle_id?: string;
  trip_purpose: "OPERASIONAL" | "PRIBADI";
  driver_mode: "INTERNAL_DRIVER" | "SELF" | "EXTERNAL_DRIVER";
  is_out_of_town: boolean;
  destination: string;
  passenger_count: number;
  start_time: string;
  end_time: string;
  notes?: string;
  external_driver_name?: string;
  external_driver_relation?: string;
  external_driver_phone?: string;
  external_driver_license?: string;
  waiver_accepted?: boolean;
}

export interface PublicBookingSubmitResult {
  booking_id: string;
  booking_code: string;
  status: string;
  sop_stage: string;
  approval_track: "FAST_TRACK_GA" | "TWO_STEP_SUPERVISOR_GA";
  approval_track_reason: string;
  requires_gps_tracking: boolean;
  plate_number: string;
  vehicle_name: string;
  tracking_url: string;
  magic_token: string;
}

export interface SOPWorkflowItem {
  booking_id: string;
  booking_code: string;
  booking_status: string;
  sop_stage: string;
  approval_track: "FAST_TRACK_GA" | "TWO_STEP_SUPERVISOR_GA";
  is_out_of_town: boolean;
  requires_gps_tracking: boolean;
  trip_purpose: string;
  driver_mode: string;
  destination: string;
  start_time: string;
  end_time: string;
  requester_name: string;
  requester_department: string;
  plate_number: string;
  vehicle_name: string;
  vehicle_qr_code: string;
  vehicle_category: string;
  last_odometer_km: number;
  key_custody_location: string;
  gate_pass_qr?: string;
  qr_image_data_url?: string;
  pre_checkout_completed_at?: string;
  pre_checkout_odometer_km?: number;
  pre_checkout_fuel_pct?: number;
  gate_checkout_at?: string;
  keys_handed_out_at?: string;
  gate_returned_at?: string;
  post_checkin_completed_at?: string;
  post_checkin_odometer_km?: number;
  post_checkin_fuel_pct?: number;
  keys_returned_at?: string;
  last_telemetry_at?: string;
  gps_offline_incidents_count: number;
  can_do_pre_checkout_via_web: boolean;
  can_do_post_checkin_via_web: boolean;
  checklist_items?: Array<{
    code: string;
    label: string;
    is_required: boolean;
  }>;
}

export interface RawBookingSummary {
  id: string;
  booking_code: string;
  requester_id: string;
  status: string;
  driver_mode?: string;
  trip_purpose?: string;
  destination?: string;
  start_time?: string;
  end_time?: string;
}

export interface SopAuthContext {
  tenantId: string;
  persona: unknown;
}

export function buildSopHeaders(auth: SopAuthContext): Record<string, string> {
  const headers: Record<string, string> = {
    "Content-Type": "application/json",
    "X-Tenant-ID": auth.tenantId || "11111111-1111-1111-1111-111111111111",
    "X-Platform": "WEB",
  };
  if (typeof window !== "undefined") {
    try {
      const token =
        window.localStorage.getItem("pool_station_access_token") ||
        window.localStorage.getItem("access_token");
      if (token && token.trim()) {
        headers.Authorization = `Bearer ${token.trim()}`;
      }
    } catch {
      // ignore storage errors
    }
  }
  return headers;
}

export function extractPersonaRole(persona: unknown): string {
  const p = (persona ?? {}) as Record<string, unknown>;
  return String(p.role ?? "USER").toUpperCase();
}

async function parseApi<T>(res: Response): Promise<T> {
  const json = await res.json().catch(() => null);
  if (!res.ok || !json?.success) {
    const msg =
      json?.error?.message ||
      json?.message ||
      `Permintaan gagal (HTTP ${res.status})`;
    throw new Error(msg);
  }
  return json.data as T;
}

// ---- Public Portal API (/book) ----

export async function fetchPublicBootstrap(
  tenant?: string
): Promise<PublicBootstrapData> {
  const qs = tenant ? `?tenant=${encodeURIComponent(tenant)}` : "";
  const res = await fetch(`${API_BASE}/public/booking/bootstrap${qs}`, {
    cache: "no-store",
  });
  return parseApi<PublicBootstrapData>(res);
}

export async function lookupPublicEmployee(
  identifier: string
): Promise<EmployeeLookupData> {
  const res = await fetch(`${API_BASE}/public/booking/lookup-employee`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ identifier }),
  });
  return parseApi<EmployeeLookupData>(res);
}

export async function submitPublicBooking(
  payload: PublicBookingSubmitPayload
): Promise<PublicBookingSubmitResult> {
  const res = await fetch(`${API_BASE}/public/booking/submit`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(payload),
  });
  return parseApi<PublicBookingSubmitResult>(res);
}

export async function fetchPublicBookingStatus(
  query: string
): Promise<SOPWorkflowItem[]> {
  const res = await fetch(
    `${API_BASE}/public/booking/status?q=${encodeURIComponent(query)}`,
    { cache: "no-store" }
  );
  return parseApi<SOPWorkflowItem[]>(res);
}

export async function submitPublicPreCheckout(payload: {
  booking_code: string;
  odometer_km: number;
  fuel_level_pct: number;
  etoll_balance: number;
  checklist: Record<string, boolean>;
  document_checklist?: Record<string, boolean>;
  notes?: string;
  ready_confirmed?: boolean;
  photo_urls: string[];
}): Promise<SOPWorkflowItem> {
  const res = await fetch(`${API_BASE}/public/booking/pre-checkout`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(payload),
  });
  return parseApi<SOPWorkflowItem>(res);
}

export async function submitPublicPostCheckin(payload: {
  booking_code: string;
  odometer_km: number;
  fuel_level_pct: number;
  etoll_balance: number;
  photo_urls: string[];
  notes?: string;
}): Promise<SOPWorkflowItem> {
  const res = await fetch(`${API_BASE}/public/booking/post-checkin`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(payload),
  });
  return parseApi<SOPWorkflowItem>(res);
}

// ---- Protected SOP v2.7 API (Pos Security, Approvals, Policies) ----

export async function fetchBookingsByStatusRaw(
  auth: SopAuthContext,
  status: string,
  limit = 30
): Promise<RawBookingSummary[]> {
  const res = await fetch(
    `${API_BASE}/bookings?status=${encodeURIComponent(status)}&limit=${limit}`,
    {
      headers: buildSopHeaders(auth),
      cache: "no-store",
    }
  );
  const json = await res.json().catch(() => null);
  if (!res.ok || !json?.success) return [];
  const raw = json.data;
  if (Array.isArray(raw)) return raw as RawBookingSummary[];
  if (raw && Array.isArray(raw.items)) return raw.items as RawBookingSummary[];
  return [];
}

export async function fetchBookingSopWorkflow(
  auth: SopAuthContext,
  bookingId: string
): Promise<SOPWorkflowItem> {
  const res = await fetch(`${API_BASE}/sop/bookings/${bookingId}/workflow`, {
    headers: buildSopHeaders(auth),
    cache: "no-store",
  });
  return parseApi<SOPWorkflowItem>(res);
}

export async function gateConfirmCheckout(
  auth: SopAuthContext,
  payload: { qr_token: string; keys_handed_over: boolean; notes?: string }
): Promise<SOPWorkflowItem> {
  const res = await fetch(`${API_BASE}/sop/gate/confirm-checkout`, {
    method: "POST",
    headers: buildSopHeaders(auth),
    body: JSON.stringify(payload),
  });
  return parseApi<SOPWorkflowItem>(res);
}

export async function gateScanReturn(
  auth: SopAuthContext,
  payload: { vehicle_qr_code: string; notes?: string }
): Promise<SOPWorkflowItem> {
  const res = await fetch(`${API_BASE}/sop/gate/scan-return`, {
    method: "POST",
    headers: buildSopHeaders(auth),
    body: JSON.stringify(payload),
  });
  return parseApi<SOPWorkflowItem>(res);
}

export async function confirmKeyReturn(
  auth: SopAuthContext,
  bookingId: string,
  payload: {
    keys_received: boolean;
    stnk_received: boolean;
    etoll_received: boolean;
    notes?: string;
  }
): Promise<SOPWorkflowItem> {
  const res = await fetch(
    `${API_BASE}/sop/bookings/${bookingId}/confirm-key-return`,
    {
      method: "POST",
      headers: buildSopHeaders(auth),
      body: JSON.stringify(payload),
    }
  );
  return parseApi<SOPWorkflowItem>(res);
}

export async function fetchUserCompliance(
  auth: SopAuthContext,
  userId: string
): Promise<UserComplianceSummary> {
  const res = await fetch(`${API_BASE}/sop/users/${userId}/compliance`, {
    headers: buildSopHeaders(auth),
    cache: "no-store",
  });
  return parseApi<UserComplianceSummary>(res);
}

export async function reviewComplianceLog(
  auth: SopAuthContext,
  logId: string,
  payload: { audit_status: "VALID_VIOLATION" | "EXCUSED"; review_notes: string }
): Promise<{ audit_status: string }> {
  const res = await fetch(`${API_BASE}/sop/compliance/${logId}/review`, {
    method: "POST",
    headers: buildSopHeaders(auth),
    body: JSON.stringify(payload),
  });
  return parseApi<{ audit_status: string }>(res);
}

export async function fetchSopPolicies(
  auth: SopAuthContext
): Promise<SOPPolicy> {
  const res = await fetch(`${API_BASE}/sop/policies`, {
    headers: buildSopHeaders(auth),
    cache: "no-store",
  });
  return parseApi<SOPPolicy>(res);
}

export async function updateSopPolicies(
  auth: SopAuthContext,
  payload: Partial<SOPPolicy>
): Promise<SOPPolicy> {
  const res = await fetch(`${API_BASE}/sop/policies`, {
    method: "PUT",
    headers: buildSopHeaders(auth),
    body: JSON.stringify(payload),
  });
  return parseApi<SOPPolicy>(res);
}
