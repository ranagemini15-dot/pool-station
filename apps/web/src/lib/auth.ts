import type { RbacAuthUser } from "./rbac-api";

export const ACCESS_TOKEN_KEY = "pool_station_access_token";
export const REFRESH_TOKEN_KEY = "pool_station_refresh_token";
export const AUTH_USER_KEY = "pool_station_auth_user";

export interface StoredAuthSession {
  accessToken: string;
  refreshToken: string;
  user: RbacAuthUser | null;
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

export function saveAuthSession(session: StoredAuthSession): void {
  if (typeof window === "undefined") return;
  try {
    window.localStorage.setItem(ACCESS_TOKEN_KEY, session.accessToken);
    window.localStorage.setItem(REFRESH_TOKEN_KEY, session.refreshToken);
    if (session.user) {
      window.localStorage.setItem(AUTH_USER_KEY, JSON.stringify(session.user));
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
    window.dispatchEvent(
      new CustomEvent("pool-station:auth-changed", {
        detail: { authenticated: false, user: null },
      })
    );
  } catch {
    // ignore storage errors
  }
}

export function homeRouteForRole(role: string): string {
  switch (role.toUpperCase()) {
    case "SECURITY":
      return "/handover";
    case "APPROVER":
      return "/approvals";
    case "DRIVER":
      return "/board";
    case "USER":
      return "/bookings";
    default:
      return "/dashboard";
  }
}
