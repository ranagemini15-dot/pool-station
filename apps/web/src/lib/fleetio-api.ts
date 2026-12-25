import { apiFetch } from "./api";
import type { GeofenceAlert } from "./types";

export interface Tire {
  id: string;
  tenant_id: string;
  vehicle_id?: string | null;
  plate_number?: string;
  position_code: string;
  brand: string;
  model?: string | null;
  size_spec: string;
  serial_no?: string | null;
  dot_code?: string | null;
  installed_at?: string | null;
  installed_km: number;
  initial_tread_mm: number;
  current_tread_mm: number;
  min_tread_mm: number;
  purchase_cost: number;
  status: "MOUNTED" | "IN_STOCK" | "IN_REPAIR" | "RETIRED";
  notes?: string | null;
  is_critical: boolean;
  created_at: string;
  updated_at: string;
}

export interface TireLog {
  id: string;
  tire_id: string;
  vehicle_id?: string | null;
  action_type: "INSTALL" | "ROTATE" | "INSPECT" | "PATCH" | "ALIGNMENT" | "RETIRE";
  from_position?: string | null;
  to_position?: string | null;
  odometer_km?: number | null;
  tread_depth_mm?: number | null;
  psi_pressure?: number | null;
  cost: number;
  performed_at: string;
  notes?: string | null;
}

export interface Warranty {
  id: string;
  vehicle_id: string;
  plate_number?: string;
  coverage_type: "VEHICLE" | "POWERTRAIN" | "PART" | "BATTERY" | "TIRE";
  component_category: string;
  policy_number?: string | null;
  provider_name: string;
  provider_contact?: string | null;
  valid_from_date: string;
  valid_until_date: string;
  valid_until_km?: number | null;
  terms_notes?: string | null;
  is_active: boolean;
  days_remaining: number;
}

export interface LifecyclePolicy {
  id: string;
  name: string;
  vehicle_category: string;
  ownership_type: "OWNED" | "RENTED" | "ALL";
  max_age_months: number;
  max_odometer_km: number;
  max_annual_maint_ratio: number;
  target_disposal_value_pct: number;
  warning_threshold_pct: number;
  is_active: boolean;
}

export interface VehicleLifecycleEval {
  vehicle_id: string;
  plate_number: string;
  brand_model: string;
  category: string;
  ownership_type: string;
  age_months: number;
  current_odometer_km: number;
  annual_maint_cost: number;
  purchase_cost: number;
  policy_name?: string;
  age_pct: number;
  odometer_pct: number;
  maint_ratio_pct: number;
  recommendation: "HEALTHY" | "WARNING" | "EVALUATE_REPLACEMENT";
}

export interface PartItem {
  id: string;
  sku: string;
  name: string;
  category: string;
  unit_of_measure: string;
  pool_id?: string | null;
  pool_name?: string;
  stock_qty: number;
  min_stock_qty: number;
  avg_unit_cost: number;
  preferred_vendor_id?: string | null;
  storage_location?: string | null;
  is_low_stock: boolean;
  is_active: boolean;
}

export interface PurchaseOrder {
  id: string;
  po_number: string;
  vendor_id: string;
  vendor_name?: string;
  pool_id?: string | null;
  work_order_id?: string | null;
  status: string;
  currency: string;
  subtotal_amount: number;
  tax_amount: number;
  total_amount: number;
  items_json: unknown[];
  notes?: string | null;
  erp_sync_status: "NOT_SYNCED" | "PENDING" | "SYNCED" | "FAILED";
  erp_external_ref?: string | null;
  created_at: string;
}

export interface VehicleTCORow {
  vehicle_id: string;
  plate_number: string;
  brand_model: string;
  ownership_type: string;
  fixed_cost: number;
  maintenance_cost: number;
  fuel_cost: number;
  fuel_liters: number;
  other_expense_cost: number;
  tire_cost: number;
  fine_cost: number;
  total_km: number;
  km_is_estimate: boolean;
  total_tco: number;
  tco_per_km: number;
  km_per_liter: number;
}

export interface FleetTCOSummary {
  months: number;
  total_fixed_cost: number;
  total_maintenance_cost: number;
  total_fuel_cost: number;
  total_fuel_liters: number;
  total_other_expense_cost: number;
  total_tire_cost: number;
  total_fine_cost: number;
  total_tracked_km: number;
  fleet_total_tco: number;
  avg_tco_per_km: number;
  fleet_avg_km_per_liter: number;
  vehicles: VehicleTCORow[];
}

export interface FuelAnomalyItem {
  id: string;
  anomaly_type: "ODOMETER_ROLLBACK" | "LOW_EFFICIENCY_OUTLIER" | "EXCESSIVE_SINGLE_FILL";
  severity: "HIGH" | "MEDIUM";
  vehicle_id: string;
  plate_number: string;
  description: string;
  metric_value: number;
  detected_at: string;
}

export interface FuelAnalyticsResponse {
  fleet_avg_km_per_liter: number;
  total_fuel_cost: number;
  total_fuel_liters: number;
  anomaly_count: number;
  anomalies: FuelAnomalyItem[];
}

export async function getTires(params?: { vehicle_id?: string; status?: string }): Promise<Tire[]> {
  const qs = new URLSearchParams();
  if (params?.vehicle_id) qs.set("vehicle_id", params.vehicle_id);
  if (params?.status) qs.set("status", params.status);
  const res = await apiFetch<Tire[]>(`/tires${qs.toString() ? `?${qs}` : ""}`);
  return res.data ?? [];
}

export async function createTire(payload: Partial<Tire>): Promise<Tire> {
  const res = await apiFetch<Tire>("/tires", { method: "POST", body: JSON.stringify(payload) });
  return res.data;
}

export async function getTireLogs(tireId: string): Promise<TireLog[]> {
  const res = await apiFetch<TireLog[]>(`/tires/${tireId}/logs`);
  return res.data ?? [];
}

export async function createTireLog(tireId: string, payload: Partial<TireLog>): Promise<TireLog> {
  const res = await apiFetch<TireLog>(`/tires/${tireId}/logs`, {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function getWarranties(params?: { vehicle_id?: string; active_only?: boolean }): Promise<Warranty[]> {
  const qs = new URLSearchParams();
  if (params?.vehicle_id) qs.set("vehicle_id", params.vehicle_id);
  if (params?.active_only) qs.set("active_only", "true");
  const res = await apiFetch<Warranty[]>(`/warranties${qs.toString() ? `?${qs}` : ""}`);
  return res.data ?? [];
}

export async function createWarranty(payload: Partial<Warranty>): Promise<Warranty> {
  const res = await apiFetch<Warranty>("/warranties", { method: "POST", body: JSON.stringify(payload) });
  return res.data;
}

export async function getLifecyclePolicies(): Promise<LifecyclePolicy[]> {
  const res = await apiFetch<LifecyclePolicy[]>("/lifecycle-policies");
  return res.data ?? [];
}

export async function createLifecyclePolicy(payload: Partial<LifecyclePolicy>): Promise<LifecyclePolicy> {
  const res = await apiFetch<LifecyclePolicy>("/lifecycle-policies", {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function getLifecycleEvaluation(): Promise<VehicleLifecycleEval[]> {
  const res = await apiFetch<VehicleLifecycleEval[]>("/lifecycle-policies/evaluation");
  return res.data ?? [];
}

export async function getParts(params?: { pool_id?: string; low_stock?: boolean }): Promise<PartItem[]> {
  const qs = new URLSearchParams();
  if (params?.pool_id) qs.set("pool_id", params.pool_id);
  if (params?.low_stock) qs.set("low_stock", "true");
  const res = await apiFetch<PartItem[]>(`/parts${qs.toString() ? `?${qs}` : ""}`);
  return res.data ?? [];
}

export async function createPart(payload: Partial<PartItem>): Promise<PartItem> {
  const res = await apiFetch<PartItem>("/parts", { method: "POST", body: JSON.stringify(payload) });
  return res.data;
}

export async function adjustPartStock(
  partId: string,
  payload: { delta_qty: number; avg_unit_cost?: number; reason: string }
): Promise<PartItem> {
  const res = await apiFetch<PartItem>(`/parts/${partId}/adjust-stock`, {
    method: "PATCH",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function getPurchaseOrders(status?: string): Promise<PurchaseOrder[]> {
  const qs = status ? `?status=${encodeURIComponent(status)}` : "";
  const res = await apiFetch<PurchaseOrder[]>(`/purchase-orders${qs}`);
  return res.data ?? [];
}

export async function createPurchaseOrder(payload: {
  po_number?: string;
  vendor_id: string;
  pool_id?: string;
  work_order_id?: string;
  currency?: string;
  subtotal_amount: number;
  tax_amount: number;
  items_json?: unknown[];
  notes?: string;
  enqueue_erp_pr?: boolean;
}): Promise<PurchaseOrder> {
  const res = await apiFetch<PurchaseOrder>("/purchase-orders", {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function enqueuePOToERP(poId: string): Promise<PurchaseOrder> {
  const res = await apiFetch<PurchaseOrder>(`/purchase-orders/${poId}/enqueue-erp-pr`, {
    method: "POST",
  });
  return res.data;
}

export async function getFleetTCO(months = 12): Promise<FleetTCOSummary> {
  const res = await apiFetch<FleetTCOSummary>(`/analytics/tco?months=${months}`);
  return res.data;
}

export async function getFuelAnomalies(): Promise<FuelAnalyticsResponse> {
  const res = await apiFetch<FuelAnalyticsResponse>("/analytics/fuel-anomalies");
  return res.data;
}

export async function acknowledgeGeofenceAlert(alertId: string): Promise<GeofenceAlert> {
  const res = await apiFetch<GeofenceAlert>(`/geofence-alerts/${alertId}/acknowledge`, {
    method: "POST",
  });
  return res.data;
}

// ---------- Fase C: Workflow Automations, Smart Uploads (OCR), Carpool & Driver Safety ----------

export interface WorkflowCondition {
  field: string;
  operator: "eq" | "neq" | "gt" | "gte" | "lt" | "lte" | "contains";
  value: unknown;
}

export interface WorkflowAction {
  type: "EMIT_WEBHOOK" | "WRITE_AUDIT_ALERT" | "LOCK_VEHICLE_MAINTENANCE";
  config?: Record<string, unknown>;
}

export interface WorkflowRule {
  id: string;
  name: string;
  description?: string | null;
  trigger_event: string;
  conditions_json: WorkflowCondition[];
  actions_json: WorkflowAction[];
  priority: number;
  is_active: boolean;
  last_triggered_at?: string | null;
  trigger_count: number;
  created_at: string;
  updated_at: string;
}

export interface TestWorkflowResult {
  rule_id: string;
  rule_name: string;
  matched: boolean;
  evaluated_conditions: Array<{
    field: string;
    operator: string;
    expected: unknown;
    actual: unknown;
    passed: boolean;
  }>;
  planned_actions: WorkflowAction[];
}

export interface SmartUpload {
  id: string;
  doc_type:
    | "WORK_ORDER_INVOICE"
    | "FUEL_RECEIPT"
    | "TOLL_RECEIPT"
    | "STNK"
    | "KIR"
    | "INSURANCE"
    | "FINE_TICKET";
  file_url: string;
  file_name: string;
  mime_type?: string | null;
  status: "UPLOADED" | "PROCESSING" | "EXTRACTED" | "VERIFIED" | "APPLIED" | "FAILED";
  extracted_json: Record<string, unknown>;
  confidence_score?: number | null;
  error_message?: string | null;
  linked_entity_type?: string | null;
  linked_entity_id?: string | null;
  verified_at?: string | null;
  created_at: string;
}

export interface CarpoolMatchSuggestion {
  booking_a_id: string;
  booking_a_code: string;
  requester_a: string;
  booking_b_id: string;
  booking_b_code: string;
  requester_b: string;
  pickup_pool_name: string;
  destination_a: string;
  destination_b: string;
  start_time_a: string;
  start_time_b: string;
  combined_passengers: number;
  available_capacity: number;
  match_score: number;
  reason: string;
}

export interface DriverSafetyScore {
  driver_id: string;
  user_id: string;
  full_name: string;
  employee_id: string;
  completed_trips_90d: number;
  gps_violations_90d: number;
  key_overdue_90d: number;
  incidents_90d: number;
  fines_90d: number;
  score: number;
  tier: "EXCELLENT" | "GOOD" | "NEEDS_COACHING";
}

export async function getWorkflowRules(): Promise<WorkflowRule[]> {
  const res = await apiFetch<WorkflowRule[]>("/workflows");
  return res.data ?? [];
}

export async function createWorkflowRule(payload: {
  name: string;
  description?: string;
  trigger_event: string;
  conditions_json: WorkflowCondition[];
  actions_json: WorkflowAction[];
  priority?: number;
  is_active?: boolean;
}): Promise<WorkflowRule> {
  const res = await apiFetch<WorkflowRule>("/workflows", {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function updateWorkflowRule(
  id: string,
  payload: Partial<WorkflowRule>
): Promise<WorkflowRule> {
  const res = await apiFetch<WorkflowRule>(`/workflows/${id}`, {
    method: "PATCH",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function deleteWorkflowRule(id: string): Promise<void> {
  await apiFetch(`/workflows/${id}`, { method: "DELETE" });
}

export async function testWorkflowRule(
  id: string,
  sample_payload: Record<string, unknown>
): Promise<TestWorkflowResult> {
  const res = await apiFetch<TestWorkflowResult>(`/workflows/${id}/test`, {
    method: "POST",
    body: JSON.stringify({ sample_payload }),
  });
  return res.data;
}

export async function getSmartUploads(params?: {
  status?: string;
  doc_type?: string;
}): Promise<SmartUpload[]> {
  const qs = new URLSearchParams();
  if (params?.status) qs.set("status", params.status);
  if (params?.doc_type) qs.set("doc_type", params.doc_type);
  const res = await apiFetch<SmartUpload[]>(`/smart-uploads${qs.toString() ? `?${qs}` : ""}`);
  return res.data ?? [];
}

export async function createSmartUpload(payload: {
  doc_type: SmartUpload["doc_type"];
  file_name: string;
  file_url?: string;
  mime_type?: string;
  raw_ocr_text?: string;
  extracted_json?: Record<string, unknown>;
}): Promise<SmartUpload> {
  const res = await apiFetch<SmartUpload>("/smart-uploads", {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function verifySmartUpload(
  id: string,
  payload: {
    status: "VERIFIED" | "APPLIED" | "FAILED";
    extracted_json?: Record<string, unknown>;
  }
): Promise<SmartUpload> {
  const res = await apiFetch<SmartUpload>(`/smart-uploads/${id}/verify`, {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function getCarpoolMatches(): Promise<CarpoolMatchSuggestion[]> {
  const res = await apiFetch<CarpoolMatchSuggestion[]>("/analytics/carpool-matches");
  return res.data ?? [];
}

export async function getDriverScores(): Promise<DriverSafetyScore[]> {
  const res = await apiFetch<DriverSafetyScore[]>("/analytics/driver-scores");
  return res.data ?? [];
}
