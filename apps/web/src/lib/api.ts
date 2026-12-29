import {
  clearAuthSession,
  getStoredAccessToken,
  getStoredRefreshToken,
  saveAuthSession,
} from "./auth";
import type {
  ApiErrorBody,
  ApiMeta,
  ApiResponse,
  ApprovalDelegation,
  AuditLog,
  AvailableDriver,
  Booking,
  BookingApproval,
  BookingPIIRecord,
  ConnectorTestResponse,
  CreateBookingRequest,
  CreateDriverAssignmentPayload,
  CreateExpensePayload,
  CreateKioskTokenResponse,
  CreatePoolPayload,
  CreateWebhookResponse,
  CustomFieldDef,
  CustomFieldEntityType,
  CustomFieldValue,
  DispatchBookingPayload,
  DriverAssignment,
  DriverScheduleView,
  Employee,
  FleetCard,
  Geofence,
  GeofenceAlert,
  HandoverPayload,
  HealthData,
  IncidentReport,
  InspectionTemplate,
  IntegrationConnector,
  Issue,
  IssueDetail,
  Pool,
  ReferenceItem,
  RentalVendor,
  RotateSecretResponse,
  TenantPolicy,
  TrafficFine,
  UpdatePoolPayload,
  UserScope,
  UserSession,
  Vehicle,
  VehicleCategory,
  VehicleDocument,
  VehicleLocationResponse,
  Webhook,
  WebhookDelivery,
  WorkOrder,
  WorkOrderDetail,
  WorkOrderItem,
} from "./types";

export const API_BASE_URL =
  process.env.NEXT_PUBLIC_API_BASE_URL || "http://localhost:8080/api/v1";

export const DEFAULT_TENANT_ID =
  process.env.NEXT_PUBLIC_TENANT_ID || "11111111-1111-1111-1111-111111111111";

const TENANT_STORAGE_KEY = "pool_station_dev_tenant_id";

export function getActiveTenantId(): string {
  if (typeof window === "undefined") return DEFAULT_TENANT_ID;
  return window.localStorage.getItem(TENANT_STORAGE_KEY) || DEFAULT_TENANT_ID;
}

export function setActiveTenantId(tenantId: string): string {
  const cleaned = tenantId.trim() || DEFAULT_TENANT_ID;
  if (typeof window !== "undefined") {
    window.localStorage.setItem(TENANT_STORAGE_KEY, cleaned);
    window.dispatchEvent(
      new CustomEvent("pool-station:data-refresh", { detail: { tenantId: cleaned } })
    );
  }
  return cleaned;
}

export class ApiClientError extends Error {
  status: number;
  code: string;

  constructor(status: number, code: string, message: string) {
    super(message);
    this.name = "ApiClientError";
    this.status = status;
    this.code = code;
  }
}

interface RequestOptions extends Omit<RequestInit, "headers"> {
  headers?: Record<string, string>;
  skipTenant?: boolean;
}

let inFlightRefreshPromise: Promise<boolean> | null = null;

async function refreshAccessTokenSingleFlight(tenantId: string): Promise<boolean> {
  if (inFlightRefreshPromise) {
    return inFlightRefreshPromise;
  }
  const rt = getStoredRefreshToken();
  if (!rt) return false;

  inFlightRefreshPromise = (async () => {
    try {
      const refRes = await fetch(`${API_BASE_URL}/auth/refresh`, {
        method: "POST",
        headers: {
          Accept: "application/json",
          "Content-Type": "application/json",
          "X-Tenant-ID": tenantId,
          "X-Platform": "WEB",
        },
        body: JSON.stringify({ refresh_token: rt }),
        cache: "no-store",
      });
      if (!refRes.ok) return false;
      const refJson = (await refRes.json()) as {
        data?: {
          access_token?: string;
          refresh_token?: string;
          user?: unknown;
        };
      };
      if (refJson.data?.access_token && refJson.data?.refresh_token) {
        saveAuthSession({
          accessToken: refJson.data.access_token,
          refreshToken: refJson.data.refresh_token,
          user: (refJson.data.user as never) ?? null,
        });
        return true;
      }
      return false;
    } catch {
      return false;
    } finally {
      inFlightRefreshPromise = null;
    }
  })();

  return inFlightRefreshPromise;
}

export async function apiFetch<T>(
  path: string,
  options: RequestOptions = {},
  isRetry = false
): Promise<ApiResponse<T>> {
  const tenantId = getActiveTenantId();
  const token = getStoredAccessToken();
  const headers: Record<string, string> = {
    Accept: "application/json",
    "X-Platform": "WEB",
    ...options.headers,
  };

  if (
    options.body &&
    !(options.body instanceof FormData) &&
    !headers["Content-Type"]
  ) {
    headers["Content-Type"] = "application/json";
  }

  if (!options.skipTenant) {
    headers["X-Tenant-ID"] = tenantId;
    if (token) {
      headers.Authorization = `Bearer ${token}`;
    }
  }

  let response: Response;
  try {
    response = await fetch(`${API_BASE_URL}${path}`, {
      ...options,
      headers,
      cache: "no-store",
    });
  } catch {
    throw new ApiClientError(
      0,
      "NETWORK_ERROR",
      "Tidak dapat terhubung ke server API (pastikan backend berjalan di localhost:8080)."
    );
  }

  // Silent refresh token sekali saat access token kedaluwarsa (401)
  // — single-flight agar request paralel tidak saling membatalkan refresh token rotasi.
  if (
    response.status === 401 &&
    !isRetry &&
    token &&
    !path.startsWith("/auth/login") &&
    !path.startsWith("/auth/refresh")
  ) {
    const refreshed = await refreshAccessTokenSingleFlight(tenantId);
    if (refreshed) {
      return apiFetch<T>(path, options, true);
    }
    clearAuthSession();
  }

  let payload: ApiResponse<T> | ApiErrorBody | null = null;
  try {
    payload = (await response.json()) as ApiResponse<T> | ApiErrorBody;
  } catch {
    payload = null;
  }

  if (!response.ok || (payload && !payload.success)) {
    const errPayload = payload as ApiErrorBody | null;
    throw new ApiClientError(
      response.status,
      errPayload?.error?.code || `HTTP_${response.status}`,
      errPayload?.error?.message ||
        `Permintaan gagal dengan status HTTP ${response.status}`
    );
  }

  return payload as ApiResponse<T>;
}

function buildQuery(
  params: Record<string, string | number | boolean | undefined>
) {
  const sp = new URLSearchParams();
  Object.entries(params).forEach(([key, val]) => {
    if (val !== undefined && val !== "") {
      sp.set(key, String(val));
    }
  });
  const qs = sp.toString();
  return qs ? `?${qs}` : "";
}

// Health
export async function getHealth(): Promise<HealthData> {
  const res = await apiFetch<HealthData>("/health", { skipTenant: true });
  return res.data;
}

// sys: Policies & Pools
export async function getTenantPolicies(): Promise<TenantPolicy> {
  const res = await apiFetch<TenantPolicy>("/tenants/policies");
  return res.data;
}

export async function updateTenantPolicies(
  payload: Partial<Omit<TenantPolicy, "tenant_id" | "updated_at">> & {
    reason?: string;
  }
): Promise<TenantPolicy> {
  const res = await apiFetch<TenantPolicy>("/tenants/policies", {
    method: "PUT",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function getPools(): Promise<Pool[]> {
  const res = await apiFetch<Pool[]>("/pools");
  return res.data ?? [];
}

export async function createPool(payload: CreatePoolPayload): Promise<Pool> {
  const res = await apiFetch<Pool>("/pools", {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function updatePool(
  id: string,
  payload: UpdatePoolPayload
): Promise<Pool> {
  const res = await apiFetch<Pool>(`/pools/${id}`, {
    method: "PATCH",
    body: JSON.stringify(payload),
  });
  return res.data;
}

// emp: Employees, Available Drivers & Schedules
export async function getEmployees(params?: {
  status?: string;
  role?: string;
  department?: string;
  search?: string;
  page?: number;
  limit?: number;
}): Promise<{ items: Employee[]; meta?: ApiMeta }> {
  const qs = buildQuery({
    status: params?.status,
    role: params?.role,
    department: params?.department,
    search: params?.search,
    page: params?.page ?? 1,
    limit: params?.limit ?? 100,
  });
  const res = await apiFetch<Employee[]>(`/employees${qs}`);
  return { items: res.data ?? [], meta: res.meta };
}

/**
 * Mengambil seluruh karyawan HRIS (emp_mstr) lintas halaman agar dropdown & pencarian
 * tidak terpotong di 100 baris.
 */
export async function getAllEmployees(params?: {
  status?: string;
  department?: string;
}): Promise<Employee[]> {
  const requestedPageSize = 1000;
  const first = await getEmployees({
    ...params,
    page: 1,
    limit: requestedPageSize,
  });

  const seen = new Set<string>();
  const all: Employee[] = [];
  const pushUnique = (rows: Employee[]) => {
    for (const row of rows) {
      if (!seen.has(row.id)) {
        seen.add(row.id);
        all.push(row);
      }
    }
  };

  pushUnique(first.items);

  const total = first.meta?.total ?? first.items.length;
  if (all.length < total && first.items.length > 0) {
    const metaLimit = first.meta?.limit;
    const effectivePageSize = Math.min(
      first.items.length,
      metaLimit && metaLimit > 0 ? metaLimit : first.items.length
    );
    const pages = Math.ceil(total / effectivePageSize);
    const rest = await Promise.all(
      Array.from({ length: Math.max(0, pages - 1) }, (_, i) =>
        getEmployees({ ...params, page: i + 2, limit: effectivePageSize })
      )
    );
    for (const r of rest) {
      pushUnique(r.items);
    }
  }

  return all;
}

export async function getDrivers(): Promise<AvailableDriver[]> {
  const res = await apiFetch<AvailableDriver[]>("/drivers");
  return res.data ?? [];
}

export async function getAvailableDrivers(
  startTimeRFC3339: string,
  endTimeRFC3339: string
): Promise<AvailableDriver[]> {
  const qs = buildQuery({
    start_time: startTimeRFC3339,
    end_time: endTimeRFC3339,
  });
  const res = await apiFetch<AvailableDriver[]>(`/drivers/available${qs}`);
  return res.data ?? [];
}

export async function getDriverAssignments(params?: {
  driver_id?: string;
  requester_id?: string;
  status?: string;
  from?: string;
  to?: string;
  page?: number;
  limit?: number;
}): Promise<{ items: DriverAssignment[]; meta?: ApiMeta }> {
  const qs = buildQuery({
    driver_id: params?.driver_id,
    requester_id: params?.requester_id,
    status: params?.status,
    from: params?.from,
    to: params?.to,
    page: params?.page ?? 1,
    limit: params?.limit ?? 100,
  });
  const res = await apiFetch<DriverAssignment[]>(`/driver-assignments${qs}`);
  return { items: res.data ?? [], meta: res.meta };
}

export async function createDriverAssignment(
  payload: CreateDriverAssignmentPayload
): Promise<DriverAssignment> {
  const res = await apiFetch<DriverAssignment>("/driver-assignments", {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function updateDriverAssignmentStatus(
  id: string,
  status: "IN_PROGRESS" | "COMPLETED" | "CANCELLED",
  reason?: string
): Promise<DriverAssignment> {
  const res = await apiFetch<DriverAssignment>(
    `/driver-assignments/${id}/status`,
    {
      method: "PATCH",
      body: JSON.stringify({ status, reason: reason || undefined }),
    }
  );
  return res.data;
}

export async function rescheduleDriverAssignment(
  id: string,
  payload: {
    start_time: string;
    end_time: string;
    driver_id?: string;
    reason?: string;
  }
): Promise<DriverAssignment> {
  const res = await apiFetch<DriverAssignment>(
    `/driver-assignments/${id}/reschedule`,
    {
      method: "PATCH",
      body: JSON.stringify(payload),
    }
  );
  return res.data;
}

export async function getDriverAppeals(
  status?: "ALL" | "APPEALED" | "APPEAL_APPROVED" | "APPEAL_REJECTED"
): Promise<{
  pending_count: number;
  total: number;
  items: import("./types").DriverAppealItem[];
}> {
  const qs = buildQuery({ status: status && status !== "ALL" ? status : undefined });
  const res = await apiFetch<import("./types").DriverAppealListResponse>(
    `/driver/appeals${qs}`
  );
  return (
    res.data ?? {
      pending_count: 0,
      total: 0,
      items: [],
    }
  );
}

export async function reviewDriverAppeal(
  kind: "pool" | "assignment",
  taskId: string,
  payload: {
    decision: "APPROVED" | "REJECTED";
    replacement_driver_id?: string;
    review_notes?: string;
  }
): Promise<{
  task_kind: string;
  task_id: string;
  task_code: string;
  ack_status: string;
  replacement_driver_id?: string;
  review_notes?: string;
}> {
  const res = await apiFetch<{
    task_kind: string;
    task_id: string;
    task_code: string;
    ack_status: string;
    replacement_driver_id?: string;
    review_notes?: string;
  }>(`/driver/appeals/${kind}/${taskId}/review`, {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function getDriverJobHistory(params?: {
  driver_id?: string;
  status?: "ALL" | "COMPLETED" | "CANCELLED";
  limit?: number;
}): Promise<import("./types").DriverJobHistoryResponse> {
  const qs = buildQuery({
    driver_id: params?.driver_id,
    status: params?.status && params.status !== "ALL" ? params.status : undefined,
    limit: params?.limit ?? 100,
  });
  const res = await apiFetch<import("./types").DriverJobHistoryResponse>(
    `/driver/history${qs}`
  );
  return (
    res.data ?? {
      summary: {
        total_completed: 0,
        total_cancelled: 0,
        pool_trips: 0,
        non_pool_trips: 0,
        total_distance_km: 0,
        total_duration_minutes: 0,
      },
      items: [],
    }
  );
}

export async function getVehicleUsageHistory(
  vehicleId: string,
  params?: { status?: "ALL" | "COMPLETED" | "ACTIVE" | "CANCELLED"; limit?: number }
): Promise<import("./types").VehicleUsageHistoryResponse> {
  const qs = buildQuery({
    status: params?.status && params.status !== "ALL" ? params.status : undefined,
    limit: params?.limit ?? 100,
  });
  const res = await apiFetch<import("./types").VehicleUsageHistoryResponse>(
    `/vehicles/${vehicleId}/usage-history${qs}`
  );
  return res.data;
}

export async function getDriverSchedules(params?: {
  driver_id?: string;
  schedule_type?: string;
  from?: string;
  to?: string;
  page?: number;
  limit?: number;
}): Promise<{ items: DriverScheduleView[]; meta?: ApiMeta }> {
  const qs = buildQuery({
    driver_id: params?.driver_id,
    schedule_type: params?.schedule_type,
    from: params?.from,
    to: params?.to,
    page: params?.page ?? 1,
    limit: params?.limit ?? 100,
  });
  const res = await apiFetch<DriverScheduleView[]>(`/drivers/schedules${qs}`);
  return { items: res.data ?? [], meta: res.meta };
}

// flt: Vehicles, Vendors, Documents & Fleet Cards
export async function getVehicles(params?: {
  pool_id?: string;
  status?: string;
  ownership_type?: string;
  page?: number;
  limit?: number;
}): Promise<{ items: Vehicle[]; meta?: ApiMeta }> {
  const qs = buildQuery({
    pool_id: params?.pool_id,
    status: params?.status,
    ownership_type: params?.ownership_type,
    page: params?.page ?? 1,
    limit: params?.limit ?? 100,
  });
  const res = await apiFetch<Vehicle[]>(`/vehicles${qs}`);
  return { items: res.data ?? [], meta: res.meta };
}

export async function createVehicle(
  payload: Record<string, unknown>
): Promise<Vehicle> {
  const res = await apiFetch<Vehicle>("/vehicles", {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function updateVehicle(
  id: string,
  payload: Record<string, unknown>
): Promise<Vehicle> {
  const res = await apiFetch<Vehicle>(`/vehicles/${id}`, {
    method: "PATCH",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function linkReplacementVehicle(
  targetVehicleId: string,
  replacementVehicleId: string,
  reason: string
): Promise<Vehicle> {
  const res = await apiFetch<Vehicle>(
    `/vehicles/${targetVehicleId}/replacement`,
    {
      method: "POST",
      body: JSON.stringify({
        replacement_vehicle_id: replacementVehicleId,
        reason,
      }),
    }
  );
  return res.data;
}

export async function getRentalVendors(): Promise<RentalVendor[]> {
  const res = await apiFetch<RentalVendor[]>("/rental-vendors?limit=100");
  return res.data ?? [];
}

export async function createRentalVendor(payload: {
  name: string;
  pic_name?: string;
  pic_phone?: string;
  emergency_phone?: string;
  sla_notes?: string;
}): Promise<RentalVendor> {
  const res = await apiFetch<RentalVendor>("/rental-vendors", {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function getVehicleDocuments(
  vehicleId: string
): Promise<VehicleDocument[]> {
  const res = await apiFetch<VehicleDocument[]>(
    `/vehicles/${vehicleId}/documents`
  );
  return res.data ?? [];
}

export async function createVehicleDocument(
  vehicleId: string,
  payload: {
    doc_type: VehicleDocument["doc_type"];
    doc_number?: string;
    expiry_date: string;
    cost_amount: number;
    file_url?: string;
  }
): Promise<VehicleDocument> {
  const res = await apiFetch<VehicleDocument>(
    `/vehicles/${vehicleId}/documents`,
    {
      method: "POST",
      body: JSON.stringify(payload),
    }
  );
  return res.data;
}

export async function getFleetCards(params?: {
  vehicle_id?: string;
  card_type?: string;
}): Promise<FleetCard[]> {
  const qs = buildQuery({
    vehicle_id: params?.vehicle_id,
    card_type: params?.card_type,
    limit: 100,
  });
  const res = await apiFetch<FleetCard[]>(`/fleet-cards${qs}`);
  return res.data ?? [];
}

export async function createFleetCard(payload: {
  vehicle_id?: string;
  card_type: "ETOLL" | "FUEL_CARD";
  card_number: string;
  provider?: string;
  last_balance: number;
}): Promise<FleetCard> {
  const res = await apiFetch<FleetCard>("/fleet-cards", {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

// bkg: Bookings
export async function getBookings(params?: {
  status?: string;
  vehicle_id?: string;
  from?: string;
  to?: string;
  page?: number;
  limit?: number;
}): Promise<{ items: Booking[]; meta?: ApiMeta }> {
  const qs = buildQuery({
    status: params?.status,
    vehicle_id: params?.vehicle_id,
    from: params?.from,
    to: params?.to,
    page: params?.page ?? 1,
    limit: params?.limit ?? 100,
  });
  const res = await apiFetch<Booking[]>(`/bookings${qs}`);
  return { items: res.data ?? [], meta: res.meta };
}

export async function createBooking(
  payload: CreateBookingRequest,
  idempotencyKey?: string
): Promise<Booking> {
  const headers: Record<string, string> = {};
  if (idempotencyKey) headers["Idempotency-Key"] = idempotencyKey;
  const res = await apiFetch<Booking>("/bookings", {
    method: "POST",
    headers,
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function createEmergencyBooking(
  payload: CreateBookingRequest & { override_reason: string }
): Promise<Booking> {
  const res = await apiFetch<Booking>("/bookings/emergency", {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function getBookingApprovals(
  bookingId: string
): Promise<BookingApproval[]> {
  const res = await apiFetch<BookingApproval[]>(
    `/bookings/${bookingId}/approvals`
  );
  return res.data ?? [];
}

export async function approveBooking(
  bookingId: string,
  decision: "APPROVED" | "REJECTED",
  comment?: string,
  overrideReason?: string
): Promise<{
  booking: Booking;
  approval?: BookingApproval;
  pending_step?: BookingApproval;
  approvals?: BookingApproval[];
}> {
  const res = await apiFetch<{
    booking: Booking;
    approval?: BookingApproval;
    pending_step?: BookingApproval;
    approvals?: BookingApproval[];
  }>(`/bookings/${bookingId}/approve`, {
    method: "POST",
    body: JSON.stringify({
      decision,
      comment: comment || "",
      override_reason: overrideReason || undefined,
    }),
  });
  return res.data;
}

export async function dispatchBooking(
  bookingId: string,
  payload: DispatchBookingPayload
): Promise<{
  booking: Booking;
  approval?: BookingApproval;
  pending_step?: BookingApproval;
  approvals?: BookingApproval[];
}> {
  const res = await apiFetch<{
    booking: Booking;
    approval?: BookingApproval;
    pending_step?: BookingApproval;
    approvals?: BookingApproval[];
  }>(`/bookings/${bookingId}/dispatch`, {
    method: "PATCH",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function cancelBooking(
  bookingId: string,
  reason?: string
): Promise<Booking> {
  const res = await apiFetch<Booking>(`/bookings/${bookingId}/cancel`, {
    method: "POST",
    body: JSON.stringify({ reason: reason || "" }),
  });
  return res.data;
}

export async function rescheduleBooking(
  bookingId: string,
  payload: {
    start_time: string;
    end_time: string;
    vehicle_id?: string;
    reason?: string;
  }
): Promise<Booking> {
  const res = await apiFetch<Booking>(`/bookings/${bookingId}/reschedule`, {
    method: "PATCH",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function reassignVehicle(
  bookingId: string,
  newVehicleId: string,
  reason: string
): Promise<{ booking: Booking }> {
  const res = await apiFetch<{ booking: Booking }>(
    `/bookings/${bookingId}/reassign-vehicle`,
    {
      method: "POST",
      body: JSON.stringify({ new_vehicle_id: newVehicleId, reason }),
    }
  );
  return res.data;
}

export async function checkOutBooking(
  bookingId: string,
  payload: HandoverPayload,
  idempotencyKey?: string
): Promise<unknown> {
  const headers: Record<string, string> = {};
  if (idempotencyKey) headers["Idempotency-Key"] = idempotencyKey;
  const res = await apiFetch<unknown>(`/bookings/${bookingId}/check-out`, {
    method: "POST",
    headers,
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function checkInBooking(
  bookingId: string,
  payload: HandoverPayload,
  idempotencyKey?: string
): Promise<unknown> {
  const headers: Record<string, string> = {};
  if (idempotencyKey) headers["Idempotency-Key"] = idempotencyKey;
  const res = await apiFetch<unknown>(`/bookings/${bookingId}/check-in`, {
    method: "POST",
    headers,
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function createBookingExpense(
  bookingId: string,
  payload: CreateExpensePayload
): Promise<unknown> {
  const res = await apiFetch<unknown>(`/bookings/${bookingId}/expenses`, {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

// ops: Work Orders, Line Items, Issues, Incidents, Fines & Templates
export async function getWorkOrders(params?: {
  vehicle_id?: string;
  status?: string;
  page?: number;
  limit?: number;
}): Promise<{ items: WorkOrder[]; meta?: ApiMeta }> {
  const qs = buildQuery({
    vehicle_id: params?.vehicle_id,
    status: params?.status,
    page: params?.page ?? 1,
    limit: params?.limit ?? 50,
  });
  const res = await apiFetch<WorkOrder[]>(`/work-orders${qs}`);
  return { items: res.data ?? [], meta: res.meta };
}

export async function getWorkOrderDetail(id: string): Promise<WorkOrderDetail> {
  const res = await apiFetch<WorkOrderDetail>(`/work-orders/${id}`);
  return res.data;
}

export async function createWorkOrder(payload: {
  vehicle_id: string;
  vendor_id?: string;
  order_type: "PREVENTIVE" | "CORRECTIVE" | "VENDOR_SERVICE";
  is_unsafe_to_drive?: boolean;
  workshop_name?: string;
  issue_summary: string;
  start_time?: string;
  end_time?: string;
}): Promise<WorkOrder> {
  const res = await apiFetch<WorkOrder>("/work-orders", {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function updateWorkOrderStatus(
  id: string,
  payload: { status: string; parts_cost?: number; labor_cost?: number }
): Promise<WorkOrder> {
  const res = await apiFetch<WorkOrder>(`/work-orders/${id}/status`, {
    method: "PATCH",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function getWorkOrderItems(
  workOrderId: string
): Promise<WorkOrderItem[]> {
  const res = await apiFetch<WorkOrderItem[]>(
    `/work-orders/${workOrderId}/items`
  );
  return res.data ?? [];
}

export async function createWorkOrderItem(
  workOrderId: string,
  payload: {
    item_type: WorkOrderItem["item_type"];
    part_id?: string | null;
    description: string;
    qty: number;
    unit_cost: number;
    tax_amount: number;
    warranty_id?: string | null;
    warranty_claimed?: boolean;
  }
): Promise<WorkOrderItem> {
  const res = await apiFetch<WorkOrderItem>(
    `/work-orders/${workOrderId}/items`,
    {
      method: "POST",
      body: JSON.stringify(payload),
    }
  );
  return res.data;
}

export async function updateWorkOrderItem(
  workOrderId: string,
  itemId: string,
  payload: {
    item_type: WorkOrderItem["item_type"];
    part_id?: string | null;
    description: string;
    qty: number;
    unit_cost: number;
    tax_amount: number;
    warranty_id?: string | null;
    warranty_claimed?: boolean;
  }
): Promise<WorkOrderItem> {
  const res = await apiFetch<WorkOrderItem>(
    `/work-orders/${workOrderId}/items/${itemId}`,
    {
      method: "PATCH",
      body: JSON.stringify(payload),
    }
  );
  return res.data;
}

export async function deleteWorkOrderItem(
  workOrderId: string,
  itemId: string
): Promise<void> {
  await apiFetch(`/work-orders/${workOrderId}/items/${itemId}`, {
    method: "DELETE",
  });
}

export async function getIssues(params?: {
  vehicle_id?: string;
  status?: string;
  priority?: string;
  source?: string;
  is_unsafe_to_drive?: boolean;
  page?: number;
  limit?: number;
}): Promise<{ items: Issue[]; meta?: ApiMeta }> {
  const qs = buildQuery({
    vehicle_id: params?.vehicle_id,
    status: params?.status,
    priority: params?.priority,
    source: params?.source,
    is_unsafe_to_drive: params?.is_unsafe_to_drive,
    page: params?.page ?? 1,
    limit: params?.limit ?? 100,
  });
  const res = await apiFetch<Issue[]>(`/issues${qs}`);
  return { items: res.data ?? [], meta: res.meta };
}

export async function getIssueDetail(id: string): Promise<IssueDetail> {
  const res = await apiFetch<IssueDetail>(`/issues/${id}`);
  return res.data;
}

export async function createIssue(payload: {
  vehicle_id: string;
  booking_id?: string;
  source: Issue["source"];
  category: string;
  title: string;
  description?: string;
  dtc_code?: string;
  priority: Issue["priority"];
  is_unsafe_to_drive: boolean;
  odometer_km?: number;
  photo_urls?: string[];
}): Promise<Issue> {
  const res = await apiFetch<Issue>("/issues", {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function updateIssue(
  id: string,
  payload: {
    priority?: Issue["priority"];
    status?: Issue["status"];
    is_unsafe_to_drive?: boolean;
    resolution_notes?: string;
  }
): Promise<Issue> {
  const res = await apiFetch<Issue>(`/issues/${id}`, {
    method: "PATCH",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function convertIssuesToWorkOrder(payload: {
  vehicle_id: string;
  issue_ids: string[];
  order_type: "PREVENTIVE" | "CORRECTIVE" | "VENDOR_SERVICE";
  is_unsafe_to_drive?: boolean;
  workshop_name?: string;
  issue_summary: string;
}): Promise<{ work_order: WorkOrder; issues: Issue[] }> {
  const res = await apiFetch<{ work_order: WorkOrder; issues: Issue[] }>(
    "/issues/convert-to-work-order",
    {
      method: "POST",
      body: JSON.stringify(payload),
    }
  );
  return res.data;
}

export async function getIncidents(params?: {
  vehicle_id?: string;
  incident_type?: string;
  page?: number;
  limit?: number;
}): Promise<{ items: IncidentReport[]; meta?: ApiMeta }> {
  const qs = buildQuery({
    vehicle_id: params?.vehicle_id,
    incident_type: params?.incident_type,
    page: params?.page ?? 1,
    limit: params?.limit ?? 50,
  });
  const res = await apiFetch<IncidentReport[]>(`/incidents${qs}`);
  return { items: res.data ?? [], meta: res.meta };
}

export async function createIncident(payload: {
  vehicle_id: string;
  booking_id?: string;
  incident_type: IncidentReport["incident_type"];
  chronology: string;
  location?: { latitude: number; longitude: number };
  photo_urls?: string[];
  own_risk_amount?: number;
  billed_to?: "COMPANY" | "PERSONAL";
  occurred_at: string;
}): Promise<IncidentReport> {
  const res = await apiFetch<IncidentReport>("/incidents", {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function getTrafficFines(params?: {
  vehicle_id?: string;
  status?: string;
  page?: number;
  limit?: number;
}): Promise<{ items: TrafficFine[]; meta?: ApiMeta }> {
  const qs = buildQuery({
    vehicle_id: params?.vehicle_id,
    status: params?.status,
    page: params?.page ?? 1,
    limit: params?.limit ?? 50,
  });
  const res = await apiFetch<TrafficFine[]>(`/traffic-fines${qs}`);
  return { items: res.data ?? [], meta: res.meta };
}

export async function createTrafficFine(payload: {
  vehicle_id: string;
  violation_at: string;
  ticket_number?: string;
  amount: number;
  billed_to: "COMPANY" | "PERSONAL";
  driver_note?: string;
}): Promise<TrafficFine> {
  const res = await apiFetch<TrafficFine>("/traffic-fines", {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function getInspectionTemplates(params?: {
  vehicle_category?: string;
  include_inactive?: boolean;
}): Promise<InspectionTemplate[]> {
  const qs = buildQuery({
    vehicle_category: params?.vehicle_category,
    include_inactive: params?.include_inactive,
  });
  const res = await apiFetch<InspectionTemplate[]>(
    `/inspection-templates${qs}`
  );
  return res.data ?? [];
}

export async function createInspectionTemplate(payload: {
  vehicle_category: VehicleCategory;
  item_code: string;
  item_label: string;
  is_required: boolean;
  sort_order: number;
  is_active: boolean;
}): Promise<InspectionTemplate> {
  const res = await apiFetch<InspectionTemplate>("/inspection-templates", {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function updateInspectionTemplate(
  id: string,
  payload: {
    item_label?: string;
    is_required?: boolean;
    sort_order?: number;
    is_active?: boolean;
  }
): Promise<InspectionTemplate> {
  const res = await apiFetch<InspectionTemplate>(
    `/inspection-templates/${id}`,
    {
      method: "PATCH",
      body: JSON.stringify(payload),
    }
  );
  return res.data;
}

// geo: Geofences, Telemetry & Alerts
export async function getGeofences(): Promise<Geofence[]> {
  const res = await apiFetch<Geofence[]>("/geofences");
  return res.data ?? [];
}

export async function createGeofence(payload: {
  name: string;
  fence_type: "POOL" | "OPERATIONAL_ZONE" | "WORKSHOP";
  area: { type: "Polygon"; coordinates: number[][][] };
}): Promise<Geofence> {
  const res = await apiFetch<Geofence>("/geofences", {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function getVehicleLocation(
  vehicleId: string
): Promise<VehicleLocationResponse> {
  const res = await apiFetch<VehicleLocationResponse>(
    `/vehicles/${vehicleId}/location`
  );
  return res.data;
}

export async function getGeofenceAlerts(): Promise<GeofenceAlert[]> {
  const res = await apiFetch<GeofenceAlert[]>("/geofence-alerts?limit=20");
  return res.data ?? [];
}

// rbac: Scopes, Delegations, Sessions & Kiosk Tokens
export async function getUserScopes(params?: {
  user_id?: string;
  role_code?: string;
  scope_type?: string;
}): Promise<UserScope[]> {
  const qs = buildQuery({
    user_id: params?.user_id,
    role_code: params?.role_code,
    scope_type: params?.scope_type,
  });
  const res = await apiFetch<UserScope[]>(`/users/scopes${qs}`);
  return res.data ?? [];
}

export async function createUserScope(payload: {
  user_id: string;
  role_code: UserScope["role_code"];
  scope_type: UserScope["scope_type"];
  pool_id?: string | null;
  department_code?: string | null;
  ownership_type?: "OWNED" | "RENTED" | null;
  permissions_json: string[];
}): Promise<UserScope> {
  const res = await apiFetch<UserScope>("/users/scopes", {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function updateUserScope(
  id: string,
  payload: Partial<UserScope>
): Promise<UserScope> {
  const res = await apiFetch<UserScope>(`/users/scopes/${id}`, {
    method: "PATCH",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function deleteUserScope(id: string): Promise<void> {
  await apiFetch(`/users/scopes/${id}`, { method: "DELETE" });
}

export async function getApprovalDelegations(activeOnly = false): Promise<ApprovalDelegation[]> {
  const qs = buildQuery({ active_only: activeOnly });
  const res = await apiFetch<ApprovalDelegation[]>(`/approval-delegations${qs}`);
  return res.data ?? [];
}

export async function createApprovalDelegation(payload: {
  delegator_user_id: string;
  delegate_user_id: string;
  valid_from: string;
  valid_until: string;
  reason: string;
}): Promise<ApprovalDelegation> {
  const res = await apiFetch<ApprovalDelegation>("/approval-delegations", {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function revokeApprovalDelegation(
  id: string,
  reason: string
): Promise<ApprovalDelegation> {
  const res = await apiFetch<ApprovalDelegation>(
    `/approval-delegations/${id}/revoke`,
    {
      method: "POST",
      body: JSON.stringify({ reason }),
    }
  );
  return res.data;
}

export async function getSessions(activeOnly = false): Promise<UserSession[]> {
  const qs = buildQuery({ active_only: activeOnly });
  const res = await apiFetch<UserSession[]>(`/sessions${qs}`);
  return res.data ?? [];
}

export async function revokeSession(
  id: string,
  reason: string
): Promise<UserSession> {
  const res = await apiFetch<UserSession>(`/sessions/${id}/revoke`, {
    method: "POST",
    body: JSON.stringify({ reason }),
  });
  return res.data;
}

export async function getKioskTokens(): Promise<UserSession[]> {
  const res = await apiFetch<UserSession[]>("/kiosk-tokens");
  return res.data ?? [];
}

export async function createKioskToken(payload: {
  device_name: string;
  pool_id: string;
  expires_at: string;
}): Promise<CreateKioskTokenResponse> {
  const res = await apiFetch<CreateKioskTokenResponse>("/kiosk-tokens", {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function revokeKioskToken(
  id: string,
  reason: string
): Promise<UserSession> {
  const res = await apiFetch<UserSession>(`/kiosk-tokens/${id}/revoke`, {
    method: "POST",
    body: JSON.stringify({ reason }),
  });
  return res.data;
}

// dynmaster: Dynamic References & Custom Fields
export async function getReferences(params?: {
  category?: string;
  is_active?: boolean;
}): Promise<ReferenceItem[]> {
  const qs = buildQuery({
    category: params?.category,
    is_active: params?.is_active,
  });
  const res = await apiFetch<ReferenceItem[]>(`/references${qs}`);
  return res.data ?? [];
}

export async function createReference(payload: {
  category: string;
  code: string;
  label: string;
  description?: string;
  sort_order: number;
  is_active?: boolean;
  metadata?: Record<string, unknown>;
}): Promise<ReferenceItem> {
  const res = await apiFetch<ReferenceItem>("/references", {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function updateReference(
  id: string,
  payload: {
    label?: string;
    description?: string;
    sort_order?: number;
    is_active?: boolean;
    metadata?: Record<string, unknown>;
  }
): Promise<ReferenceItem> {
  const res = await apiFetch<ReferenceItem>(`/references/${id}`, {
    method: "PATCH",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function deleteReference(id: string): Promise<void> {
  await apiFetch(`/references/${id}`, { method: "DELETE" });
}

export async function getCustomFieldDefs(params?: {
  entity_type?: CustomFieldEntityType;
  is_active?: boolean;
}): Promise<CustomFieldDef[]> {
  const qs = buildQuery({
    entity_type: params?.entity_type,
    is_active: params?.is_active,
  });
  const res = await apiFetch<CustomFieldDef[]>(
    `/custom-fields/definitions${qs}`
  );
  return res.data ?? [];
}

export async function createCustomFieldDef(payload: {
  entity_type: CustomFieldEntityType;
  field_key: string;
  label: string;
  data_type: CustomFieldDef["data_type"];
  options_json?: string[];
  is_required: boolean;
  show_in_table: boolean;
  show_in_mobile: boolean;
  sort_order: number;
}): Promise<CustomFieldDef> {
  const res = await apiFetch<CustomFieldDef>("/custom-fields/definitions", {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function updateCustomFieldDef(
  id: string,
  payload: Partial<CustomFieldDef>
): Promise<CustomFieldDef> {
  const res = await apiFetch<CustomFieldDef>(
    `/custom-fields/definitions/${id}`,
    {
      method: "PATCH",
      body: JSON.stringify(payload),
    }
  );
  return res.data;
}

export async function deleteCustomFieldDef(id: string): Promise<void> {
  await apiFetch(`/custom-fields/definitions/${id}`, { method: "DELETE" });
}

export async function getCustomFieldValues(
  entityType: CustomFieldEntityType,
  entityId: string
): Promise<CustomFieldValue> {
  const res = await apiFetch<CustomFieldValue>(
    `/custom-fields/values/${entityType}/${entityId}`
  );
  return res.data;
}

export async function upsertCustomFieldValues(
  entityType: CustomFieldEntityType,
  entityId: string,
  valuesJson: Record<string, unknown>
): Promise<CustomFieldValue> {
  const res = await apiFetch<CustomFieldValue>(
    `/custom-fields/values/${entityType}/${entityId}`,
    {
      method: "PUT",
      body: JSON.stringify({ values_json: valuesJson }),
    }
  );
  return res.data;
}

// integration: Connectors & Webhooks
export async function getConnectors(connectorType?: string): Promise<IntegrationConnector[]> {
  const qs = buildQuery({ connector_type: connectorType });
  const res = await apiFetch<IntegrationConnector[]>(
    `/integrations/connectors${qs}`
  );
  return res.data ?? [];
}

export async function createConnector(payload: {
  code: string;
  name: string;
  connector_type: IntegrationConnector["connector_type"];
  base_url: string;
  auth_type: IntegrationConnector["auth_type"];
  auth_config: Record<string, unknown>;
  field_mapping_json?: Record<string, string>;
  sync_enabled?: boolean;
  sync_cron?: string;
}): Promise<IntegrationConnector> {
  const res = await apiFetch<IntegrationConnector>("/integrations/connectors", {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function updateConnector(
  id: string,
  payload: Record<string, unknown>
): Promise<IntegrationConnector> {
  const res = await apiFetch<IntegrationConnector>(
    `/integrations/connectors/${id}`,
    {
      method: "PATCH",
      body: JSON.stringify(payload),
    }
  );
  return res.data;
}

export async function deleteConnector(id: string): Promise<void> {
  await apiFetch(`/integrations/connectors/${id}`, { method: "DELETE" });
}

export async function testConnector(id: string): Promise<ConnectorTestResponse> {
  const res = await apiFetch<ConnectorTestResponse>(
    `/integrations/connectors/${id}/test`,
    { method: "POST" }
  );
  return res.data;
}

export async function dryRunConnector(
  id: string,
  payload: {
    sample_payload: Array<Record<string, unknown>>;
    field_mapping_json?: Record<string, string>;
  }
): Promise<Array<Record<string, unknown>>> {
  const res = await apiFetch<Array<Record<string, unknown>>>(
    `/integrations/connectors/${id}/dry-run`,
    {
      method: "POST",
      body: JSON.stringify(payload),
    }
  );
  return res.data ?? [];
}

export async function syncConnector(
  id: string,
  records?: Array<Record<string, unknown>>,
  options?: {
    attendance_from?: string;
    attendance_to?: string;
    include_unfiltered_requests?: boolean;
  }
): Promise<IntegrationConnector> {
  const res = await apiFetch<IntegrationConnector>(
    `/integrations/connectors/${id}/sync`,
    {
      method: "POST",
      body: JSON.stringify({
        records: records ?? [],
        ...(options?.attendance_from ? { attendance_from: options.attendance_from } : {}),
        ...(options?.attendance_to ? { attendance_to: options.attendance_to } : {}),
        ...(options?.include_unfiltered_requests ? { include_unfiltered_requests: true } : {}),
      }),
    }
  );
  return res.data;
}

export async function getWebhooks(direction?: string): Promise<Webhook[]> {
  const qs = buildQuery({ direction });
  const res = await apiFetch<Webhook[]>(`/webhooks${qs}`);
  return res.data ?? [];
}

export async function createWebhook(payload: {
  direction: "INBOUND" | "OUTBOUND";
  name: string;
  target_url?: string;
  events: string[];
  custom_headers?: Record<string, string>;
  timeout_ms?: number;
  max_retries?: number;
}): Promise<CreateWebhookResponse> {
  const res = await apiFetch<CreateWebhookResponse>("/webhooks", {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function updateWebhook(
  id: string,
  payload: Record<string, unknown>
): Promise<Webhook> {
  const res = await apiFetch<Webhook>(`/webhooks/${id}`, {
    method: "PATCH",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function deleteWebhook(id: string): Promise<void> {
  await apiFetch(`/webhooks/${id}`, { method: "DELETE" });
}

export async function rotateWebhookSecret(
  id: string,
  graceHours = 24
): Promise<RotateSecretResponse> {
  const res = await apiFetch<RotateSecretResponse>(
    `/webhooks/${id}/rotate-secret`,
    {
      method: "POST",
      body: JSON.stringify({ grace_hours: graceHours }),
    }
  );
  return res.data;
}

export async function testWebhook(
  id: string,
  eventName = "system.ping"
): Promise<WebhookDelivery> {
  const res = await apiFetch<WebhookDelivery>(`/webhooks/${id}/test`, {
    method: "POST",
    body: JSON.stringify({ event_name: eventName }),
  });
  return res.data;
}

export async function getWebhookDeliveries(
  webhookId: string,
  params?: { status?: string; page?: number; limit?: number }
): Promise<{ items: WebhookDelivery[]; meta?: ApiMeta }> {
  const qs = buildQuery({
    status: params?.status,
    page: params?.page ?? 1,
    limit: params?.limit ?? 20,
  });
  const res = await apiFetch<WebhookDelivery[]>(
    `/webhooks/${webhookId}/deliveries${qs}`
  );
  return { items: res.data ?? [], meta: res.meta };
}

export async function replayWebhookDelivery(
  deliveryId: string
): Promise<WebhookDelivery> {
  const res = await apiFetch<WebhookDelivery>(
    `/webhook-deliveries/${deliveryId}/replay`,
    { method: "POST" }
  );
  return res.data;
}

// aud: Audit logs, export CSV & PII access
export async function getAuditLogs(params?: {
  module?: string;
  action?: string;
  from?: string;
  to?: string;
  page?: number;
  limit?: number;
}): Promise<{ items: AuditLog[]; meta?: ApiMeta }> {
  const qs = buildQuery({
    module: params?.module,
    action: params?.action,
    from: params?.from,
    to: params?.to,
    page: params?.page ?? 1,
    limit: params?.limit ?? 20,
  });
  const res = await apiFetch<AuditLog[]>(`/audit-logs${qs}`);
  return { items: res.data ?? [], meta: res.meta };
}

export async function exportAuditLogsCSV(params?: {
  module?: string;
  action?: string;
  from?: string;
  to?: string;
}): Promise<void> {
  const tenantId = getActiveTenantId();
  const token = getStoredAccessToken();
  const qs = buildQuery({
    module: params?.module,
    action: params?.action,
    from: params?.from,
    to: params?.to,
  });
  const headers: Record<string, string> = {
    "X-Tenant-ID": tenantId,
    "X-Platform": "WEB",
  };
  if (token) {
    headers.Authorization = `Bearer ${token}`;
  }
  const res = await fetch(`${API_BASE_URL}/audit-logs/export${qs}`, {
    headers,
  });
  if (!res.ok) {
    throw new ApiClientError(res.status, "EXPORT_FAILED", "Gagal mengekspor CSV audit log.");
  }
  const blob = await res.blob();
  const url = URL.createObjectURL(blob);
  const a = document.createElement("a");
  a.href = url;
  a.download = "audit-logs.csv";
  document.body.appendChild(a);
  a.click();
  a.remove();
  URL.revokeObjectURL(url);
}

export async function getBookingPII(
  bookingId: string,
  reason?: string
): Promise<BookingPIIRecord> {
  const qs = buildQuery({ reason });
  const res = await apiFetch<BookingPIIRecord>(
    `/bookings/${bookingId}/pii-access${qs}`
  );
  return res.data;
}

export async function getVehicleMedicalHistory(vehicleId: string) {
  const res = await apiFetch<import("./types").VehicleMedicalHistoryResponse>(
    `/vehicles/${vehicleId}/medical-history`
  );
  return res.data;
}

export async function getMaintenancePrograms(params?: {
  vehicle_id?: string;
  ownership_type?: string;
  responsibility?: string;
  status?: string;
}) {
  const qs = buildQuery({
    vehicle_id: params?.vehicle_id,
    ownership_type: params?.ownership_type,
    responsibility: params?.responsibility,
    status: params?.status,
  });
  const res = await apiFetch<import("./types").MaintenanceProgram[]>(
    `/maintenance-programs${qs}`
  );
  return Array.isArray(res.data) ? res.data : [];
}

export async function applyStandardMaintenancePrograms(vehicleId: string) {
  const res = await apiFetch<import("./types").MaintenanceProgram[]>(
    `/vehicles/${vehicleId}/maintenance-programs/apply-standard`,
    { method: "POST" }
  );
  return {
    items: Array.isArray(res.data) ? res.data : [],
    message: res.message,
  };
}

export async function updateMaintenanceProgram(
  id: string,
  payload: Partial<{
    title: string;
    next_due_date: string;
    next_due_km: number;
    status: string;
    vendor_ticket_ref: string;
    notes: string;
    is_active: boolean;
  }>
) {
  const res = await apiFetch<import("./types").MaintenanceProgram>(
    `/maintenance-programs/${id}`,
    {
      method: "PATCH",
      body: JSON.stringify(payload),
    }
  );
  return res.data;
}

export async function completeMaintenanceProgram(
  id: string,
  payload: import("./types").CompleteMaintenanceProgramPayload
) {
  const res = await apiFetch<unknown>(`/maintenance-programs/${id}/complete`, {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export async function createVehicleMedicalRecord(
  vehicleId: string,
  payload: import("./types").CreateVehicleMedicalRecordPayload
) {
  const res = await apiFetch<unknown>(`/vehicles/${vehicleId}/medical-records`, {
    method: "POST",
    body: JSON.stringify(payload),
  });
  return res.data;
}

export function resolveMediaUrl(url?: string | null): string {
  const raw = (url || "").trim();
  if (!raw) return "";
  if (/^https?:\/\//i.test(raw) || raw.startsWith("data:")) {
    return raw;
  }
  const apiOrigin = API_BASE_URL.replace(/\/api\/v1\/?$/i, "");
  return `${apiOrigin}${raw.startsWith("/") ? "" : "/"}${raw}`;
}

export async function uploadMediaFile(
  file: File,
  category: "receipts" | "inspections" | "incidents" | "documents" | "general" = "general",
  binding?: {
    booking_id?: string;
    driver_assignment_id?: string;
    trip_code?: string;
    expense_category?: string;
  }
): Promise<import("./types").MediaUploadResult> {
  const form = new FormData();
  form.append("file", file);
  form.append("category", category);
  if (binding?.booking_id) form.append("booking_id", binding.booking_id);
  if (binding?.driver_assignment_id)
    form.append("driver_assignment_id", binding.driver_assignment_id);
  if (binding?.trip_code) form.append("trip_code", binding.trip_code);
  if (binding?.expense_category)
    form.append("expense_category", binding.expense_category);
  const res = await apiFetch<import("./types").MediaUploadResult>(
    `/media/upload?category=${encodeURIComponent(category)}`,
    {
      method: "POST",
      body: form,
    }
  );
  return res.data;
}

export async function getDriverExpenses(params?: {
  scope?: "all" | "mine";
  category?: string;
  status?: string;
  booking_id?: string;
  driver_assignment_id?: string;
  task_code?: string;
}): Promise<import("./types").DriverExpenseListResponse> {
  const qs = buildQuery({
    scope: params?.scope,
    category: params?.category,
    status: params?.status,
    booking_id: params?.booking_id,
    driver_assignment_id: params?.driver_assignment_id,
    task_code: params?.task_code,
  });
  const res = await apiFetch<import("./types").DriverExpenseListResponse>(
    `/driver/expenses${qs}`
  );
  return res.data;
}

export async function createDriverExpense(
  payload: import("./types").CreateDriverExpensePayload
): Promise<import("./types").DriverExpenseReport> {
  const res = await apiFetch<import("./types").DriverExpenseReport>(
    "/driver/expenses",
    {
      method: "POST",
      body: JSON.stringify(payload),
    }
  );
  return res.data;
}

export async function updateDriverExpense(
  expenseId: string,
  payload: import("./types").UpdateDriverExpensePayload
): Promise<import("./types").DriverExpenseReport> {
  const res = await apiFetch<import("./types").DriverExpenseReport>(
    `/driver/expenses/${expenseId}`,
    {
      method: "PATCH",
      body: JSON.stringify(payload),
    }
  );
  return res.data;
}

export async function getStorageSettings(): Promise<import("./types").ObjectStorageSettings> {
  const res = await apiFetch<import("./types").ObjectStorageSettings>(
    "/settings/storage"
  );
  return res.data;
}

export async function updateStorageSettings(
  payload: import("./types").UpdateObjectStoragePayload
): Promise<import("./types").ObjectStorageSettings> {
  const res = await apiFetch<import("./types").ObjectStorageSettings>(
    "/settings/storage",
    {
      method: "PUT",
      body: JSON.stringify(payload),
    }
  );
  return res.data;
}

export async function getTripFlightReports(params?: {
  kind?: "ALL" | "POOL_BOOKING" | "DRIVER_ASSIGNMENT";
  status?: "ALL" | "ATTENTION" | "ACTIVE" | "COMPLETED";
  exceptions_only?: boolean;
  mel_status?: "ALL" | "GO" | "GO_WITH_DEFECT" | "NO_GO";
  search?: string;
  driver_id?: string;
  limit?: number;
}): Promise<import("./types").TripFlightReportListResponse> {
  const qs = buildQuery({
    kind: params?.kind && params.kind !== "ALL" ? params.kind : undefined,
    status:
      params?.status && params.status !== "ALL" ? params.status : undefined,
    exceptions_only: params?.exceptions_only ? "true" : undefined,
    mel_status:
      params?.mel_status && params.mel_status !== "ALL"
        ? params.mel_status
        : undefined,
    search: params?.search?.trim() || undefined,
    driver_id: params?.driver_id || undefined,
    limit: params?.limit,
  });
  const res = await apiFetch<import("./types").TripFlightReportListResponse>(
    `/reports/trips${qs}`
  );
  return res.data;
}

export async function getTripFlightDossier(
  kind: "POOL_BOOKING" | "DRIVER_ASSIGNMENT",
  id: string
): Promise<import("./types").TripFlightDossier> {
  const slug = kind === "POOL_BOOKING" ? "pool" : "assignment";
  const res = await apiFetch<import("./types").TripFlightDossier>(
    `/reports/trips/${slug}/${id}`
  );
  return res.data;
}

export async function fallbackCloseTrip(
  kind: "POOL_BOOKING" | "DRIVER_ASSIGNMENT",
  id: string,
  payload: import("./types").FallbackClosePayload
): Promise<import("./types").TripFlightDossier> {
  const slug = kind === "POOL_BOOKING" ? "pool" : "assignment";
  const res = await apiFetch<import("./types").TripFlightDossier>(
    `/reports/trips/${slug}/${id}/fallback-close`,
    {
      method: "POST",
      body: JSON.stringify(payload),
    }
  );
  return res.data;
}

export async function getDriversFatigueSummary(): Promise<
  import("./types").DriverFatigueSummaryResponse
> {
  const res = await apiFetch<import("./types").DriverFatigueSummaryResponse>(
    "/drivers/fatigue-summary"
  );
  return res.data;
}

export async function getAlertsSummary(params?: {
  doc_days?: number;
  pool_id?: string;
}): Promise<import("./types").AlertsSummaryResponse> {
  const qs = buildQuery({
    doc_days: params?.doc_days,
    pool_id: params?.pool_id,
  });
  const res = await apiFetch<import("./types").AlertsSummaryResponse>(
    `/alerts/summary${qs}`
  );
  return res.data;
}

export async function testStorageSettings(
  payload: Partial<import("./types").UpdateObjectStoragePayload>
): Promise<import("./types").StorageTestResult> {
  const res = await apiFetch<import("./types").StorageTestResult>(
    "/settings/storage/test",
    {
      method: "POST",
      body: JSON.stringify(payload),
    }
  );
  return res.data;
}

export async function getPushSettings(): Promise<
  import("./types").PushSettingsView
> {
  const res = await apiFetch<import("./types").PushSettingsView>(
    "/settings/push"
  );
  return res.data;
}

export async function updatePushSettings(
  payload: import("./types").UpdatePushSettingsPayload
): Promise<import("./types").PushSettingsView> {
  const res = await apiFetch<import("./types").PushSettingsView>(
    "/settings/push",
    {
      method: "PUT",
      body: JSON.stringify(payload),
    }
  );
  return res.data;
}

export async function testPushSettings(payload?: {
  send_test_push?: boolean;
  target_user_id?: string;
  title?: string;
  body?: string;
}): Promise<import("./types").TestPushResult> {
  const res = await apiFetch<import("./types").TestPushResult>(
    "/settings/push/test",
    {
      method: "POST",
      body: JSON.stringify(payload ?? {}),
    }
  );
  return res.data;
}

export async function getTrackingConfig(params?: {
  vehicle_id?: string;
  driver_mode?: string;
}): Promise<import("./types").EffectiveTrackingConfig> {
  const qs = buildQuery({
    vehicle_id: params?.vehicle_id,
    driver_mode: params?.driver_mode,
  });
  const res = await apiFetch<import("./types").EffectiveTrackingConfig>(
    `/geo/tracking-config${qs}`
  );
  return res.data;
}

export async function getFleetEfficiency(params?: {
  from?: string;
  to?: string;
  category?: string;
  ownership?: string;
  pool_id?: string;
  sort_by?: string;
}): Promise<import("./types").FleetEfficiencyResponse> {
  const qs = buildQuery({
    from: params?.from,
    to: params?.to,
    category: params?.category,
    ownership: params?.ownership,
    pool_id: params?.pool_id,
    sort_by: params?.sort_by,
  });
  const res = await apiFetch<import("./types").FleetEfficiencyResponse>(
    `/reports/fleet-efficiency${qs}`
  );
  return res.data;
}

export async function getVehicleDriverEfficiency(
  vehicleId: string,
  params?: { from?: string; to?: string }
): Promise<{
  vehicle_id: string;
  period_from: string;
  period_to: string;
  drivers: import("./types").DriverEfficiencyItem[];
}> {
  const qs = buildQuery({
    from: params?.from,
    to: params?.to,
  });
  const res = await apiFetch<{
    vehicle_id: string;
    period_from: string;
    period_to: string;
    drivers: import("./types").DriverEfficiencyItem[];
  }>(`/reports/fleet-efficiency/${vehicleId}/drivers${qs}`);
  return res.data;
}
