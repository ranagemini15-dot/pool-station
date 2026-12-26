import type { RbacAuthUser } from "./rbac-api";
import type { UserRole } from "./types";

export const ACCESS_TOKEN_KEY = "pool_station_access_token";
export const REFRESH_TOKEN_KEY = "pool_station_refresh_token";
export const AUTH_USER_KEY = "pool_station_auth_user";
export const AUTH_ROLES_KEY = "pool_station_auth_roles";

const ROLE_PRECEDENCE: readonly string[] = [
  "SUPER_ADMIN",
  "ADMIN_GA",
  "APPROVER",
  "SECURITY",
  "DRIVER",
];

export function resolvePrimaryRole(
  roles?: string[] | null,
  fallbackRole?: string | null
): UserRole {
  const candidates = new Set<string>();
  for (const r of roles ?? []) {
    const clean = r.trim().toUpperCase();
    if (clean) candidates.add(clean);
  }
  const fb = (fallbackRole ?? "").trim().toUpperCase();
  if (fb) candidates.add(fb);

  for (const preferred of ROLE_PRECEDENCE) {
    if (candidates.has(preferred)) {
      return preferred as UserRole;
    }
  }
  for (const r of candidates) {
    if (r !== "USER") return r as UserRole;
  }
  return "USER";
}

export interface StoredAuthSession {
  accessToken: string;
  refreshToken: string;
  user: RbacAuthUser | null;
  roles?: string[];
}

export function getStoredAccessToken(): string | null {
  if (typeof window === "undefined") return null;
  try {
    const token =
      window.localStorage.getItem(ACCESS_TOKEN_KEY) ||
      window.localStorage.getItem("access_token");
    return token && token.trim() ? token.trim() : null;
  } catch {
    return null;
  }
}

export function getStoredRefreshToken(): string | null {
  if (typeof window === "undefined") return null;
  try {
    const token = window.localStorage.getItem(REFRESH_TOKEN_KEY);
    return token && token.trim() ? token.trim() : null;
  } catch {
    return null;
  }
}

export function getStoredAuthUser(): RbacAuthUser | null {
  if (typeof window === "undefined") return null;
  try {
    const raw = window.localStorage.getItem(AUTH_USER_KEY);
    if (!raw) return null;
    return JSON.parse(raw) as RbacAuthUser;
  } catch {
    return null;
  }
}

export function getStoredAuthRoles(): string[] {
  if (typeof window === "undefined") return [];
  try {
    const raw = window.localStorage.getItem(AUTH_ROLES_KEY);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) ? parsed.map((r) => String(r).toUpperCase()) : [];
  } catch {
    return [];
  }
}

export function saveAuthSession(session: StoredAuthSession): void {
  if (typeof window === "undefined") return;
  try {
    window.localStorage.setItem(ACCESS_TOKEN_KEY, session.accessToken);
    window.localStorage.setItem(REFRESH_TOKEN_KEY, session.refreshToken);
    if (session.user) {
      window.localStorage.setItem(AUTH_USER_KEY, JSON.stringify(session.user));
    }
    if (session.roles && session.roles.length > 0) {
      window.localStorage.setItem(
        AUTH_ROLES_KEY,
        JSON.stringify(session.roles.map((r) => r.toUpperCase()))
      );
    }
    window.dispatchEvent(
      new CustomEvent("pool-station:auth-changed", {
        detail: { authenticated: true, user: session.user },
      })
    );
  } catch {
    // ignore storage quota errors
  }
}

export function clearAuthSession(): void {
  if (typeof window === "undefined") return;
  try {
    window.localStorage.removeItem(ACCESS_TOKEN_KEY);
    window.localStorage.removeItem("access_token");
    window.localStorage.removeItem(REFRESH_TOKEN_KEY);
    window.localStorage.removeItem(AUTH_USER_KEY);
    window.localStorage.removeItem(AUTH_ROLES_KEY);
    window.dispatchEvent(
      new CustomEvent("pool-station:auth-changed", {
        detail: { authenticated: false, user: null },
      })
    );
  } catch {
    // ignore storage errors
  }
}

export function isDriverOnlyRole(
  roles?: string[] | null,
  fallbackRole?: string | null
): boolean {
  const candidates = new Set<string>();
  for (const r of roles ?? []) {
    const clean = r.trim().toUpperCase();
    if (clean) candidates.add(clean);
  }
  const fb = (fallbackRole ?? "").trim().toUpperCase();
  if (fb) candidates.add(fb);

  if (!candidates.has("DRIVER")) return false;
  return (
    !candidates.has("SUPER_ADMIN") &&
    !candidates.has("ADMIN_GA") &&
    !candidates.has("APPROVER") &&
    !candidates.has("SECURITY")
  );
}

export function isAllowedDriverWebPath(pathname: string): boolean {
  const clean = pathname.split("?")[0] || "/";
  if (clean === "/drivers/schedule") return true;
  if (clean === "/help") return true;
  if (clean === "/login" || clean.startsWith("/m/")) return true;
  return /^\/bookings\/[^/]+\/print$/.test(clean);
}

export function homeRouteForRole(role: string): string {
  switch (role.toUpperCase()) {
    case "SECURITY":
      return "/handover";
    case "APPROVER":
      return "/approvals";
    case "DRIVER":
      return "/drivers/schedule";
    case "USER":
      return "/bookings";
    default:
      return "/dashboard";
  }
}
