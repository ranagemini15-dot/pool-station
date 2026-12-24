import { getActivePersona, getActiveTenantId } from "./api";
import type { UserRole } from "./types";

const DEFAULT_API_BASE = "http://localhost:8080/api/v1";

function resolveApiBase(): string {
  return (
    process.env.NEXT_PUBLIC_API_BASE_URL ||
    process.env.NEXT_PUBLIC_API_URL ||
    DEFAULT_API_BASE
  ).replace(/\/+$/, "");
}

export class RbacApiError extends Error {
  status: number;
  code: string;

  constructor(status: number, code: string, message: string) {
    super(message);
    this.name = "RbacApiError";
    this.status = status;
    this.code = code;
  }
}

export interface RbacAuthUser {
  id: string;
  tenant_id: string;
  employee_id: string;
  full_name: string;
  email: string;
  department?: string | null;
  cost_center_code?: string | null;
  job_title?: string | null;
  role: UserRole | string;
  status: string;
}

export interface RbacPermissionItem {
  code: string;
  module: string;
  label: string;
  description?: string | null;
  is_sensitive: boolean;
  created_at: string;
}

export interface RbacRole {
  id: string;
  tenant_id: string;
  code: string;
  name: string;
  description?: string | null;
  is_system: boolean;
  is_active: boolean;
  permissions: string[];
  created_at: string;
  updated_at: string;
}

export interface CreateRbacRoleInput {
  code: string;
  name: string;
  description?: string;
  permissions?: string[];
}

export interface UpdateRbacRoleInput {
  name?: string;
  description?: string;
  is_active?: boolean;
}

export interface RbacUserScopeV2 {
  id: string;
  tenant_id: string;
  user_id: string;
  role_code: string;
  role_id?: string | null;
  scope_type: "ALL_TENANT" | "POOL" | "DEPARTMENT" | "OWNERSHIP";
  pool_id?: string | null;
  department_code?: string | null;
  ownership_type?: "OWNED" | "RENTED" | null;
  permissions_json: string[];
  scope_filter_json: {
    pool_ids?: string[];
    ownership_types?: string[];
    [key: string]: unknown;
  };
  denied_permissions_json: string[];
  valid_from?: string | null;
  valid_until?: string | null;
  is_active: boolean;
  created_at: string;
  updated_at: string;
}

export interface SaveRbacUserScopeInput {
  user_id?: string;
  role_code: string;
  scope_type: "ALL_TENANT" | "POOL" | "DEPARTMENT" | "OWNERSHIP";
  pool_id?: string | null;
  department_code?: string | null;
  ownership_type?: "OWNED" | "RENTED" | null;
  permissions_json?: string[];
  scope_filter_json?: Record<string, unknown>;
  denied_permissions_json?: string[];
  valid_from?: string | null;
  valid_until?: string | null;
  is_active?: boolean;
}

export interface RbacDelegationV2 {
  id: string;
  tenant_id: string;
  delegator_user_id: string;
  delegate_user_id: string;
  valid_from: string;
  valid_until: string;
  reason: string;
  allowed_actions: string[];
  scope_filter_json: Record<string, unknown>;
  is_active: boolean;
  created_by: string;
  created_at: string;
}

export interface CreateRbacDelegationInput {
  delegator_user_id: string;
  delegate_user_id: string;
  valid_from: string;
  valid_until: string;
  reason: string;
  allowed_actions?: string[];
  scope_filter_json?: Record<string, unknown>;
}

export interface RbacSessionV2 {
  id: string;
  tenant_id: string;
  user_id?: string | null;
  session_type: "WEB" | "MOBILE" | "KIOSK_DEVICE" | "API_TOKEN" | string;
  device_name: string;
  pool_id?: string | null;
  token_family_id?: string | null;
  replaced_by_session_id?: string | null;
  allowed_scopes: string[];
  ip_address?: string | null;
  user_agent?: string | null;
  last_used_at?: string | null;
  expires_at: string;
  revoked_at?: string | null;
  revoked_reason?: string | null;
  created_at: string;
}

export interface CreateKioskTokenV2Input {
  device_name: string;
  pool_id: string;
  expires_at: string;
  allowed_scopes?: string[];
}

export interface CreateKioskTokenV2Result {
  session: RbacSessionV2;
  kiosk_token: string;
}

export interface RbacAuthMeResponse {
  user: RbacAuthUser;
  roles: string[];
  permissions: string[];
  denied_permissions: string[];
  perm_version: number;
  scopes: RbacUserScopeV2[];
  active_delegations: RbacDelegationV2[];
  menus: string[];
}

function buildHeaders(): Record<string, string> {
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
  return headers;
}

async function rbacRequest<T>(
  path: string,
  init: RequestInit = {}
): Promise<T> {
  const res = await fetch(`${resolveApiBase()}${path}`, {
    ...init,
    headers: {
      ...buildHeaders(),
      ...(init.headers as Record<string, string> | undefined),
    },
    cache: "no-store",
  });

  let payload: {
    data?: T;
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
      `Permintaan RBAC gagal (${res.status}).`;
    throw new RbacApiError(res.status, code, msg);
  }

  return (payload?.data ?? null) as T;
}

function normalizeScope(s: RbacUserScopeV2): RbacUserScopeV2 {
  return {
    ...s,
    permissions_json: Array.isArray(s.permissions_json) ? s.permissions_json : [],
    denied_permissions_json: Array.isArray(s.denied_permissions_json)
      ? s.denied_permissions_json
      : [],
    scope_filter_json:
      s.scope_filter_json && typeof s.scope_filter_json === "object"
        ? s.scope_filter_json
        : {},
  };
}

function normalizeDelegation(d: RbacDelegationV2): RbacDelegationV2 {
  return {
    ...d,
    allowed_actions: Array.isArray(d.allowed_actions) ? d.allowed_actions : [],
    scope_filter_json:
      d.scope_filter_json && typeof d.scope_filter_json === "object"
        ? d.scope_filter_json
        : {},
  };
}

function normalizeSession(s: RbacSessionV2): RbacSessionV2 {
  return {
    ...s,
    allowed_scopes: Array.isArray(s.allowed_scopes) ? s.allowed_scopes : [],
  };
}

// Auth / Me
export async function fetchAuthMe(): Promise<RbacAuthMeResponse> {
  const data = await rbacRequest<RbacAuthMeResponse>("/auth/me");
  return {
    ...data,
    roles: Array.isArray(data.roles) ? data.roles : [],
    permissions: Array.isArray(data.permissions) ? data.permissions : [],
    denied_permissions: Array.isArray(data.denied_permissions)
      ? data.denied_permissions
      : [],
    perm_version: typeof data.perm_version === "number" ? data.perm_version : 1,
    scopes: Array.isArray(data.scopes) ? data.scopes.map(normalizeScope) : [],
    active_delegations: Array.isArray(data.active_delegations)
      ? data.active_delegations.map(normalizeDelegation)
      : [],
    menus: Array.isArray(data.menus) ? data.menus : [],
  };
}

// Permissions & Roles
export async function listRbacPermissions(
  moduleFilter?: string
): Promise<RbacPermissionItem[]> {
  const q = moduleFilter ? `?module=${encodeURIComponent(moduleFilter)}` : "";
  const items = await rbacRequest<RbacPermissionItem[]>(`/permissions${q}`);
  return Array.isArray(items) ? items : [];
}

export async function listRbacRoles(): Promise<RbacRole[]> {
  const items = await rbacRequest<RbacRole[]>("/roles");
  return Array.isArray(items)
    ? items.map((role) => ({
        ...role,
        permissions: Array.isArray(role.permissions) ? role.permissions : [],
      }))
    : [];
}

export async function createRbacRole(
  input: CreateRbacRoleInput
): Promise<RbacRole> {
  return rbacRequest<RbacRole>("/roles", {
    method: "POST",
    body: JSON.stringify(input),
  });
}

export async function updateRbacRole(
  id: string,
  input: UpdateRbacRoleInput
): Promise<RbacRole> {
  return rbacRequest<RbacRole>(`/roles/${encodeURIComponent(id)}`, {
    method: "PATCH",
    body: JSON.stringify(input),
  });
}

export async function replaceRbacRolePermissions(
  id: string,
  permissions: string[]
): Promise<RbacRole> {
  return rbacRequest<RbacRole>(`/roles/${encodeURIComponent(id)}/permissions`, {
    method: "PUT",
    body: JSON.stringify({ permissions }),
  });
}

// User Scopes 3.5D
export async function listUserScopesV2(params?: {
  user_id?: string;
  role_code?: string;
  scope_type?: string;
}): Promise<RbacUserScopeV2[]> {
  const sp = new URLSearchParams();
  if (params?.user_id) sp.set("user_id", params.user_id);
  if (params?.role_code) sp.set("role_code", params.role_code);
  if (params?.scope_type) sp.set("scope_type", params.scope_type);
  const qs = sp.toString() ? `?${sp.toString()}` : "";
  const items = await rbacRequest<RbacUserScopeV2[]>(`/users/scopes${qs}`);
  return Array.isArray(items) ? items.map(normalizeScope) : [];
}

export async function createUserScopeV2(
  input: SaveRbacUserScopeInput
): Promise<RbacUserScopeV2> {
  const data = await rbacRequest<RbacUserScopeV2>("/users/scopes", {
    method: "POST",
    body: JSON.stringify(input),
  });
  return normalizeScope(data);
}

export async function updateUserScopeV2(
  id: string,
  input: Partial<SaveRbacUserScopeInput>
): Promise<RbacUserScopeV2> {
  const data = await rbacRequest<RbacUserScopeV2>(
    `/users/scopes/${encodeURIComponent(id)}`,
    {
      method: "PATCH",
      body: JSON.stringify(input),
    }
  );
  return normalizeScope(data);
}

export async function deleteUserScopeV2(id: string): Promise<void> {
  await rbacRequest<null>(`/users/scopes/${encodeURIComponent(id)}`, {
    method: "DELETE",
  });
}

// Delegations (Plt)
export async function listDelegationsV2(
  activeOnly = false
): Promise<RbacDelegationV2[]> {
  const items = await rbacRequest<RbacDelegationV2[]>(
    `/approval-delegations?active_only=${activeOnly ? "true" : "false"}`
  );
  return Array.isArray(items) ? items.map(normalizeDelegation) : [];
}

export async function createDelegationV2(
  input: CreateRbacDelegationInput
): Promise<RbacDelegationV2> {
  const data = await rbacRequest<RbacDelegationV2>("/approval-delegations", {
    method: "POST",
    body: JSON.stringify(input),
  });
  return normalizeDelegation(data);
}

export async function revokeDelegationV2(
  id: string,
  reason: string
): Promise<RbacDelegationV2> {
  const data = await rbacRequest<RbacDelegationV2>(
    `/approval-delegations/${encodeURIComponent(id)}/revoke`,
    {
      method: "POST",
      body: JSON.stringify({ reason }),
    }
  );
  return normalizeDelegation(data);
}

// Sessions & Kiosk Tokens
export async function listSessionsV2(
  activeOnly = false
): Promise<RbacSessionV2[]> {
  const items = await rbacRequest<RbacSessionV2[]>(
    `/sessions?active_only=${activeOnly ? "true" : "false"}`
  );
  return Array.isArray(items) ? items.map(normalizeSession) : [];
}

export async function revokeSessionV2(
  id: string,
  reason: string
): Promise<RbacSessionV2> {
  const data = await rbacRequest<RbacSessionV2>(
    `/sessions/${encodeURIComponent(id)}/revoke`,
    {
      method: "POST",
      body: JSON.stringify({ reason }),
    }
  );
  return normalizeSession(data);
}

export async function listKioskTokensV2(): Promise<RbacSessionV2[]> {
  const items = await rbacRequest<RbacSessionV2[]>("/kiosk-tokens");
  return Array.isArray(items) ? items.map(normalizeSession) : [];
}

export async function createKioskTokenV2(
  input: CreateKioskTokenV2Input
): Promise<CreateKioskTokenV2Result> {
  const data = await rbacRequest<CreateKioskTokenV2Result>("/kiosk-tokens", {
    method: "POST",
    body: JSON.stringify(input),
  });
  return {
    ...data,
    session: normalizeSession(data.session),
  };
}

export async function revokeKioskTokenV2(
  id: string,
  reason: string
): Promise<RbacSessionV2> {
  const data = await rbacRequest<RbacSessionV2>(
    `/kiosk-tokens/${encodeURIComponent(id)}/revoke`,
    {
      method: "POST",
      body: JSON.stringify({ reason }),
    }
  );
  return normalizeSession(data);
}
