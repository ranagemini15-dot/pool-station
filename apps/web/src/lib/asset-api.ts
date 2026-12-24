import { getActivePersona, getActiveTenantId } from "./api";

const DEFAULT_API_BASE = "http://localhost:8080/api/v1";

function resolveApiBase(): string {
  return (
    process.env.NEXT_PUBLIC_API_BASE_URL ||
    process.env.NEXT_PUBLIC_API_URL ||
    DEFAULT_API_BASE
  ).replace(/\/+$/, "");
}

export class AssetApiError extends Error {
  status: number;
  code: string;

  constructor(status: number, code: string, message: string) {
    super(message);
    this.name = "AssetApiError";
    this.status = status;
    this.code = code;
  }
}

export type AssetClass =
  | "VEHICLE"
  | "MACHINERY"
  | "IT_DEVICE"
  | "EQUIPMENT"
  | "FURNITURE"
  | "BUILDING";

export type AssetOperationalStatus =
  | "PENDING_ONBOARDING"
  | "ACTIVE"
  | "IN_USE"
  | "MAINTENANCE"
  | "RETURNED"
  | "RETIRED"
  | "LOST";

export type AssetConditionStatus =
  | "GOOD"
  | "MINOR_DAMAGE"
  | "MAJOR_DAMAGE"
  | "UNUSABLE";

export type ERPOutboxEventType =
  | "PR_CREATE"
  | "ASSET_TRANSFER"
  | "ASSET_RETURN"
  | "ASSET_RETIRE";

export interface AssetItem {
  id: string;
  tenant_id: string;
  asset_code: string;
  qr_code: string;
  name: string;
  asset_class: AssetClass;
  operational_status: AssetOperationalStatus;
  condition_status: AssetConditionStatus;
  pool_id?: string | null;
  location_note?: string | null;
  custodian_user_id?: string | null;
  vehicle_id?: string | null;
  equipment_id?: string | null;

  erp_ass_oid?: string | null;
  erp_ass_id?: number | null;
  erp_dom_id?: number | null;
  erp_en_id?: number | null;
  erp_pt_id?: number | null;
  erp_ptnr_id?: number | null;
  erp_its_id?: number | null;
  erp_loc_id?: number | null;
  erp_st_purc_id?: number | null;
  erp_lic_type_id?: number | null;
  erp_emp_dept_id?: number | null;
  erp_emp_rg_id?: number | null;
  erp_cost_center_id?: number | null;

  erp_ref_reqd_oid?: string | null;
  erp_ref_pod_oid?: string | null;
  erp_ref_rcvd_oid?: string | null;
  erp_ref_ap_oid?: string | null;

  erp_assbk_oid?: string | null;
  erp_fabk_id?: number | null;
  erp_famt_id?: number | null;
  acquisition_cost: number;
  book_value: number;
  monthly_depreciation: number;

  erp_mch_oid?: string | null;
  erp_mch_meta_json: Record<string, unknown>;

  erp_synced_at?: string | null;
  last_opname_at?: string | null;
  notes?: string | null;
  is_active: boolean;
  created_at: string;
  updated_at: string;
}

export interface CreateAssetInput {
  asset_code: string;
  qr_code?: string;
  name: string;
  asset_class: AssetClass;
  operational_status?: AssetOperationalStatus;
  condition_status?: AssetConditionStatus;
  pool_id?: string | null;
  location_note?: string | null;
  custodian_user_id?: string | null;
  erp_ass_oid?: string | null;
  erp_ass_id?: number | null;
  erp_loc_id?: number | null;
  erp_emp_dept_id?: number | null;
  acquisition_cost?: number;
  book_value?: number;
  monthly_depreciation?: number;
  notes?: string | null;
}

export interface UpdateAssetInput {
  name?: string;
  asset_class?: AssetClass;
  operational_status?: AssetOperationalStatus;
  condition_status?: AssetConditionStatus;
  pool_id?: string | null;
  location_note?: string | null;
  custodian_user_id?: string | null;
  acquisition_cost?: number;
  book_value?: number;
  monthly_depreciation?: number;
  notes?: string | null;
  is_active?: boolean;
}

export interface QueueAssetERPActionInput {
  event_type: ERPOutboxEventType;
  target_pool_id?: string | null;
  target_custodian_user_id?: string | null;
  erp_emp_id_from?: number | null;
  erp_emp_id_to?: number | null;
  erp_dept_id_to?: number | null;
  erp_rg_id_to?: number | null;
  asrtrd_type?: number | null;
  asrtrd_reason?: number | null;
  reason: string;
  extra_payload?: Record<string, unknown>;
}

export interface SyncERPResult {
  processed: number;
  created: number;
  updated: number;
  asset_ids: string[];
}

export interface OpnameSessionItem {
  id: string;
  tenant_id: string;
  session_code: string;
  title: string;
  pool_id?: string | null;
  erp_loc_id?: number | null;
  erp_emp_dept_id?: number | null;
  status: "OPEN" | "IN_PROGRESS" | "COMPLETED" | "CANCELLED";
  started_at: string;
  completed_at?: string | null;
  created_by: string;
  notes?: string | null;
  created_at: string;
  updated_at: string;
}

export interface OpnameScanItem {
  id: string;
  tenant_id: string;
  session_id: string;
  asset_id: string;
  asset_code?: string;
  asset_name?: string;
  asset_class?: string;
  scanned_by: string;
  scanned_at: string;
  found_status: "MATCH" | "WRONG_LOCATION" | "WRONG_CUSTODIAN" | "DAMAGED" | "MISSING";
  condition_status: AssetConditionStatus;
  actual_pool_id?: string | null;
  actual_custodian_user_id?: string | null;
  gps_lat?: number | null;
  gps_lon?: number | null;
  photo_urls: string[];
  recommended_erp_action: "NONE" | "ASSET_TRANSFER" | "ASSET_RETURN" | "ASSET_RETIRE";
  notes?: string | null;
  created_at: string;
}

export interface OpnameSessionDetail {
  session: OpnameSessionItem;
  scans: OpnameScanItem[];
  total_scanned: number;
  matched_count: number;
  exception_count: number;
}

export interface RecordOpnameScanInput {
  asset_id?: string;
  qr_code?: string;
  found_status: OpnameScanItem["found_status"];
  condition_status: AssetConditionStatus;
  actual_pool_id?: string | null;
  actual_custodian_user_id?: string | null;
  recommended_erp_action?: OpnameScanItem["recommended_erp_action"];
  auto_queue_erp_outbox?: boolean;
  notes?: string | null;
}

export interface ERPOutboxItem {
  id: string;
  tenant_id: string;
  idempotency_key: string;
  event_type: ERPOutboxEventType;
  source_entity_type: string;
  source_entity_id: string;
  erp_ass_oid?: string | null;
  erp_ass_id?: number | null;
  payload_json: Record<string, unknown>;
  status: "PENDING" | "PROCESSING" | "SUCCEEDED" | "FAILED" | "DEAD_LETTER";
  attempt_count: number;
  next_retry_at: string;
  erp_response_json?: Record<string, unknown> | null;
  erp_external_ref?: string | null;
  last_error?: string | null;
  created_by?: string | null;
  created_at: string;
  updated_at: string;
}

export interface PaginatedResult<T> {
  items: T[];
  total: number;
  page: number;
  limit: number;
}

function makeIdempotencyKey(prefix: string): string {
  const rand =
    typeof crypto !== "undefined" && typeof crypto.randomUUID === "function"
      ? crypto.randomUUID()
      : `${Date.now()}-${Math.random().toString(36).slice(2, 10)}`;
  return `${prefix}-${rand}`;
}

function buildHeaders(extra?: Record<string, string>): Record<string, string> {
  const persona = getActivePersona();
  const headers: Record<string, string> = {
    Accept: "application/json",
    "Content-Type": "application/json",
    "X-Tenant-ID": getActiveTenantId(),
    "X-User-ID": persona.id,
    "X-User-Role": persona.role,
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
  return { ...headers, ...(extra ?? {}) };
}

async function assetRequest<T>(
  path: string,
  init: RequestInit = {},
  extraHeaders?: Record<string, string>
): Promise<{ data: T; meta?: { total?: number; page?: number; limit?: number } }> {
  const res = await fetch(`${resolveApiBase()}${path}`, {
    ...init,
    headers: {
      ...buildHeaders(extraHeaders),
      ...(init.headers as Record<string, string> | undefined),
    },
    cache: "no-store",
  });

  let payload: {
    data?: T;
    meta?: { total?: number; page?: number; limit?: number };
    error?: { code?: string; message?: string };
    message?: string;
  } | null = null;

  try {
    payload = await res.json();
  } catch {
    payload = null;
  }

  if (!res.ok) {
    const code = payload?.error?.code || `HTTP_${res.status}`;
    const msg =
      payload?.error?.message ||
      payload?.message ||
      `Permintaan EAM gagal (${res.status}).`;
    throw new AssetApiError(res.status, code, msg);
  }

  return { data: (payload?.data ?? null) as T, meta: payload?.meta };
}

// ----------------------------------------------------------------------------
// Assets CRUD & ERP Bridge
// ----------------------------------------------------------------------------

export async function listAssets(params?: {
  search?: string;
  asset_class?: string;
  operational_status?: string;
  pool_id?: string;
  erp_linked?: boolean;
  page?: number;
  limit?: number;
}): Promise<PaginatedResult<AssetItem>> {
  const sp = new URLSearchParams();
  if (params?.search) sp.set("search", params.search);
  if (params?.asset_class) sp.set("asset_class", params.asset_class);
  if (params?.operational_status) sp.set("operational_status", params.operational_status);
  if (params?.pool_id) sp.set("pool_id", params.pool_id);
  if (params?.erp_linked !== undefined) sp.set("erp_linked", String(params.erp_linked));
  sp.set("page", String(params?.page ?? 1));
  sp.set("limit", String(params?.limit ?? 100));

  const res = await assetRequest<AssetItem[]>(`/assets?${sp.toString()}`);
  const items = Array.isArray(res.data) ? res.data : [];
  return {
    items,
    total: res.meta?.total ?? items.length,
    page: res.meta?.page ?? 1,
    limit: res.meta?.limit ?? 100,
  };
}

export async function getAssetByQR(qrCode: string): Promise<AssetItem> {
  const res = await assetRequest<AssetItem>(
    `/assets/by-qr/${encodeURIComponent(qrCode.trim())}`
  );
  return res.data;
}

export async function createAsset(input: CreateAssetInput): Promise<AssetItem> {
  const res = await assetRequest<AssetItem>("/assets", {
    method: "POST",
    body: JSON.stringify(input),
  });
  return res.data;
}

export async function updateAsset(
  id: string,
  input: UpdateAssetInput
): Promise<AssetItem> {
  const res = await assetRequest<AssetItem>(`/assets/${encodeURIComponent(id)}`, {
    method: "PATCH",
    body: JSON.stringify(input),
  });
  return res.data;
}

export async function syncAssetsFromERP(
  items: CreateAssetInput[]
): Promise<SyncERPResult> {
  const res = await assetRequest<SyncERPResult>("/assets/sync-erp", {
    method: "POST",
    body: JSON.stringify({ items }),
  });
  return res.data;
}

export async function queueAssetERPAction(
  assetId: string,
  input: QueueAssetERPActionInput
): Promise<ERPOutboxItem> {
  const res = await assetRequest<ERPOutboxItem>(
    `/assets/${encodeURIComponent(assetId)}/erp-action`,
    {
      method: "POST",
      body: JSON.stringify(input),
    },
    { "Idempotency-Key": makeIdempotencyKey(`erp-${input.event_type.toLowerCase()}`) }
  );
  return res.data;
}

// ----------------------------------------------------------------------------
// QR Stock Opname
// ----------------------------------------------------------------------------

export async function listOpnameSessions(
  status?: string
): Promise<OpnameSessionItem[]> {
  const q = status ? `?status=${encodeURIComponent(status)}` : "";
  const res = await assetRequest<OpnameSessionItem[]>(`/assets/opname/sessions${q}`);
  return Array.isArray(res.data) ? res.data : [];
}

export async function createOpnameSession(input: {
  title: string;
  session_code?: string;
  pool_id?: string | null;
  erp_loc_id?: number | null;
  notes?: string | null;
}): Promise<OpnameSessionItem> {
  const res = await assetRequest<OpnameSessionItem>("/assets/opname/sessions", {
    method: "POST",
    body: JSON.stringify(input),
  });
  return res.data;
}

export async function getOpnameSessionDetail(
  sessionId: string
): Promise<OpnameSessionDetail> {
  const res = await assetRequest<OpnameSessionDetail>(
    `/assets/opname/sessions/${encodeURIComponent(sessionId)}`
  );
  return {
    ...res.data,
    scans: Array.isArray(res.data?.scans) ? res.data.scans : [],
  };
}

export async function updateOpnameSessionStatus(
  sessionId: string,
  status: OpnameSessionItem["status"],
  notes?: string
): Promise<OpnameSessionItem> {
  const res = await assetRequest<OpnameSessionItem>(
    `/assets/opname/sessions/${encodeURIComponent(sessionId)}/status`,
    {
      method: "PATCH",
      body: JSON.stringify({ status, notes }),
    }
  );
  return res.data;
}

export async function recordOpnameScan(
  sessionId: string,
  input: RecordOpnameScanInput
): Promise<OpnameScanItem> {
  const res = await assetRequest<OpnameScanItem>(
    `/assets/opname/sessions/${encodeURIComponent(sessionId)}/scans`,
    {
      method: "POST",
      body: JSON.stringify(input),
    }
  );
  return res.data;
}

// ----------------------------------------------------------------------------
// ERP Outbox Monitor
// ----------------------------------------------------------------------------

export async function listERPOutbox(params?: {
  status?: string;
  event_type?: string;
  page?: number;
  limit?: number;
}): Promise<PaginatedResult<ERPOutboxItem>> {
  const sp = new URLSearchParams();
  if (params?.status) sp.set("status", params.status);
  if (params?.event_type) sp.set("event_type", params.event_type);
  sp.set("page", String(params?.page ?? 1));
  sp.set("limit", String(params?.limit ?? 100));

  const res = await assetRequest<ERPOutboxItem[]>(`/erp/outbox?${sp.toString()}`);
  const items = Array.isArray(res.data) ? res.data : [];
  return {
    items,
    total: res.meta?.total ?? items.length,
    page: res.meta?.page ?? 1,
    limit: res.meta?.limit ?? 100,
  };
}

export async function replayERPOutbox(id: string): Promise<ERPOutboxItem> {
  const res = await assetRequest<ERPOutboxItem>(
    `/erp/outbox/${encodeURIComponent(id)}/replay`,
    { method: "POST" }
  );
  return res.data;
}

export async function processERPOutboxNow(): Promise<{ processed_count: number }> {
  const res = await assetRequest<{ processed_count: number }>(
    "/erp/outbox/process",
    { method: "POST" }
  );
  return res.data;
}
