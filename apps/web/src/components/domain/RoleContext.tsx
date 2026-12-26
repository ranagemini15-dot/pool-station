"use client";

import * as React from "react";
import Link from "next/link";
import { ShieldAlert } from "lucide-react";
import {
  DEFAULT_TENANT_ID,
  getActiveTenantId,
  getApprovalDelegations,
  getPools,
  getUserScopes,
  setActiveTenantId,
} from "@/lib/api";
import {
  getCanonicalCodesFor,
  hasCanonicalPermission,
  hasEffectivePermission,
  ROLE_LABELS,
  type Permission,
} from "@/lib/rbac";
import {
  clearAuthSession,
  getStoredAccessToken,
  getStoredAuthRoles,
  getStoredAuthUser,
  homeRouteForRole,
  isDriverOnlyRole,
  resolvePrimaryRole,
} from "@/lib/auth";
import {
  fetchAuthMe,
  logoutSession,
  type RbacAuthLoginResponse,
  type RbacAuthUser,
} from "@/lib/rbac-api";
import type {
  ApprovalDelegation,
  DevPersona,
  Pool,
  UserRole,
  UserScope,
} from "@/lib/types";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";

const GUEST_PERSONA: DevPersona = {
  id: "",
  name: "",
  role: "USER",
  label: "Belum Login",
};

interface RoleContextValue {
  authReady: boolean;
  isAuthenticated: boolean;
  authUser: RbacAuthUser | null;
  applyLoginSession: (res: RbacAuthLoginResponse) => void;
  logout: () => Promise<void>;
  persona: DevPersona;
  role: UserRole;
  roles: string[];
  isDriverOnly: boolean;
  tenantId: string;
  setTenantId: (tid: string) => void;
  can: (permission: Permission) => boolean;
  canCode: (code: string) => boolean;
  effectivePermissions: string[] | null;
  deniedPermissions: string[];
  permVersion: number;
  allowedMenus: string[];
  authSource: "backend" | "fallback";
  pools: Pool[];
  activePoolId: string;
  setActivePoolId: (poolId: string) => void;
  userScopes: UserScope[];
  activeDelegations: ApprovalDelegation[];
  refreshPools: () => void;
  refreshAuthMe: () => void;
}

const RoleContext = React.createContext<RoleContextValue | null>(null);

export function RoleProvider({ children }: { children: React.ReactNode }) {
  const [mounted, setMounted] = React.useState(false);
  const [authReady, setAuthReady] = React.useState(false);
  const [isAuthenticated, setIsAuthenticated] = React.useState(false);
  const [authUser, setAuthUser] = React.useState<RbacAuthUser | null>(null);
  const [persona, setPersona] = React.useState<DevPersona>(GUEST_PERSONA);
  const [tenantId, setTenantIdState] = React.useState(DEFAULT_TENANT_ID);
  const [pools, setPools] = React.useState<Pool[]>([]);
  const [activePoolId, setActivePoolId] = React.useState("");
  const [userScopes, setUserScopes] = React.useState<UserScope[]>([]);
  const [activeDelegations, setActiveDelegations] = React.useState<
    ApprovalDelegation[]
  >([]);

  // RBAC 3.5D state hydrated from GET /api/v1/auth/me
  const [roles, setRoles] = React.useState<string[]>(["USER"]);
  const [effectivePermissions, setEffectivePermissions] = React.useState<
    string[] | null
  >(null);
  const [deniedPermissions, setDeniedPermissions] = React.useState<string[]>([]);
  const [permVersion, setPermVersion] = React.useState<number>(1);
  const [allowedMenus, setAllowedMenus] = React.useState<string[]>([]);
  const [authSource, setAuthSource] = React.useState<"backend" | "fallback">(
    "fallback"
  );

  const loadContextData = React.useCallback((activeUserId?: string) => {
    const token = getStoredAccessToken();
    const storedUser = getStoredAuthUser();
    const storedRoles = getStoredAuthRoles();
    if (!token) {
      setIsAuthenticated(false);
      setAuthUser(null);
      setPersona(GUEST_PERSONA);
      setRoles(["USER"]);
      setEffectivePermissions(null);
      setDeniedPermissions([]);
      setAllowedMenus([]);
      setUserScopes([]);
      setActiveDelegations([]);
      setAuthSource("fallback");
      setAuthReady(true);
      return;
    }

    const uid = activeUserId ?? storedUser?.id ?? "";

    getPools()
      .then((list) => setPools(list))
      .catch(() => {});

    if (uid) {
      getUserScopes({ user_id: uid })
        .then((sc) => setUserScopes(sc))
        .catch(() => setUserScopes([]));
    }

    getApprovalDelegations(true)
      .then((dels) => setActiveDelegations(dels))
      .catch(() => setActiveDelegations([]));

    fetchAuthMe()
      .then((me) => {
        const primaryRole = resolvePrimaryRole(me.roles, me.user.role);
        setIsAuthenticated(true);
        setAuthUser(me.user);
        setPersona({
          id: me.user.id,
          name: me.user.full_name,
          role: primaryRole,
          label: `${me.user.full_name} (${primaryRole})`,
        });
        setRoles(me.roles.length > 0 ? me.roles : [primaryRole]);
        setEffectivePermissions(me.permissions);
        setDeniedPermissions(me.denied_permissions);
        setPermVersion(me.perm_version);
        setAllowedMenus(me.menus);
        setAuthSource("backend");
      })
      .catch((err) => {
        if (err && typeof err === "object" && "status" in err && (err as { status?: number }).status === 401) {
          clearAuthSession();
          setIsAuthenticated(false);
          setAuthUser(null);
          setPersona(GUEST_PERSONA);
          setRoles(["USER"]);
          setEffectivePermissions(null);
          setDeniedPermissions([]);
          setAllowedMenus([]);
          setAuthSource("fallback");
        } else {
          // Offline transient error: pertahankan sesi tersimpan sementara
          setIsAuthenticated(Boolean(getStoredAccessToken()));
          if (storedUser) {
            const r = resolvePrimaryRole(storedRoles, storedUser.role);
            setAuthUser(storedUser);
            setPersona({
              id: storedUser.id,
              name: storedUser.full_name,
              role: r,
              label: `${storedUser.full_name} (${r})`,
            });
            setRoles(storedRoles.length > 0 ? storedRoles : [r]);
          }
          setAuthSource("fallback");
        }
      })
      .finally(() => {
        setAuthReady(true);
      });
  }, []);

  React.useEffect(() => {
    setMounted(true);
    const storedUser = getStoredAuthUser();
    const storedRoles = getStoredAuthRoles();
    const token = getStoredAccessToken();
    setTenantIdState(getActiveTenantId());
    if (token && storedUser) {
      const r = resolvePrimaryRole(storedRoles, storedUser.role);
      setIsAuthenticated(true);
      setAuthUser(storedUser);
      setPersona({
        id: storedUser.id,
        name: storedUser.full_name,
        role: r,
        label: `${storedUser.full_name} (${r})`,
      });
      setRoles(storedRoles.length > 0 ? storedRoles : [r]);
    }
    loadContextData(storedUser?.id);

    const onAuthChanged = (e: Event) => {
      const detail = (e as CustomEvent<{ authenticated: boolean; user: RbacAuthUser | null }>).detail;
      if (detail?.authenticated) {
        setIsAuthenticated(true);
        if (detail.user) setAuthUser(detail.user);
        loadContextData(detail.user?.id);
      } else {
        setIsAuthenticated(false);
        setAuthUser(null);
        setPersona(GUEST_PERSONA);
        setRoles(["USER"]);
        setEffectivePermissions(null);
        setDeniedPermissions([]);
        setAllowedMenus([]);
        setUserScopes([]);
        setActiveDelegations([]);
        setAuthSource("fallback");
        setAuthReady(true);
      }
    };
    const onRefresh = () => loadContextData();
    window.addEventListener("pool-station:auth-changed", onAuthChanged);
    window.addEventListener("pool-station:data-refresh", onRefresh);
    return () => {
      window.removeEventListener("pool-station:auth-changed", onAuthChanged);
      window.removeEventListener("pool-station:data-refresh", onRefresh);
    };
  }, [loadContextData]);

  const applyLoginSession = React.useCallback(
    (res: RbacAuthLoginResponse) => {
      const primaryRole = resolvePrimaryRole(res.roles, res.user.role);
      setIsAuthenticated(true);
      setAuthUser(res.user);
      setPersona({
        id: res.user.id,
        name: res.user.full_name,
        role: primaryRole,
        label: `${res.user.full_name} (${primaryRole})`,
      });
      setRoles(res.roles.length > 0 ? res.roles : [primaryRole]);
      setEffectivePermissions(res.permissions);
      setDeniedPermissions([]);
      setPermVersion(res.perm_version);
      setAuthSource("backend");
      setAuthReady(true);
      loadContextData(res.user.id);
    },
    [loadContextData]
  );

  const logout = React.useCallback(async () => {
    await logoutSession();
    clearAuthSession();
    setIsAuthenticated(false);
    setAuthUser(null);
    setPersona(GUEST_PERSONA);
    setRoles(["USER"]);
    setEffectivePermissions(null);
    setDeniedPermissions([]);
    setAllowedMenus([]);
    setUserScopes([]);
    setActiveDelegations([]);
    setAuthSource("fallback");
    setAuthReady(true);
  }, []);

  const setTenantId = React.useCallback(
    (tid: string) => {
      const next = setActiveTenantId(tid);
      setTenantIdState(next);
      loadContextData();
    },
    [loadContextData]
  );

  const value = React.useMemo<RoleContextValue>(() => {
    const activePersona = mounted ? persona : GUEST_PERSONA;
    const activeRoles = mounted ? roles : ["USER"];
    const activeEffPerms = mounted ? effectivePermissions : null;
    const activeDeniedPerms = mounted ? deniedPermissions : [];

    return {
      authReady: mounted && authReady,
      isAuthenticated: mounted && isAuthenticated,
      authUser: mounted ? authUser : null,
      applyLoginSession,
      logout,
      persona: activePersona,
      role: activePersona.role,
      roles: activeRoles,
      isDriverOnly: mounted && isDriverOnlyRole(activeRoles, activePersona.role),
      tenantId: mounted ? tenantId : DEFAULT_TENANT_ID,
      setTenantId,
      can: (permission: Permission) =>
        hasEffectivePermission(
          activePersona.role,
          permission,
          activeEffPerms,
          activeDeniedPerms
        ),
      canCode: (code: string) =>
        hasCanonicalPermission(
          activeRoles,
          code,
          activeEffPerms,
          activeDeniedPerms
        ),
      effectivePermissions: activeEffPerms,
      deniedPermissions: activeDeniedPerms,
      permVersion: mounted ? permVersion : 1,
      allowedMenus: mounted ? allowedMenus : [],
      authSource: mounted ? authSource : "fallback",
      pools: mounted ? pools : [],
      activePoolId,
      setActivePoolId,
      userScopes: mounted ? userScopes : [],
      activeDelegations: mounted ? activeDelegations : [],
      refreshPools: () => loadContextData(),
      refreshAuthMe: () => loadContextData(),
    };
  }, [
    mounted,
    authReady,
    isAuthenticated,
    authUser,
    applyLoginSession,
    logout,
    persona,
    roles,
    effectivePermissions,
    deniedPermissions,
    permVersion,
    allowedMenus,
    authSource,
    tenantId,
    setTenantId,
    pools,
    activePoolId,
    userScopes,
    activeDelegations,
    loadContextData,
  ]);

  return <RoleContext.Provider value={value}>{children}</RoleContext.Provider>;
}

export function useRole() {
  const ctx = React.useContext(RoleContext);
  if (!ctx) {
    throw new Error("useRole must be used inside RoleProvider");
  }
  return ctx;
}

interface RouteGuardProps {
  permission: Permission;
  children: React.ReactNode;
}

export function RouteGuard({ permission, children }: RouteGuardProps) {
  const { role, roles, isDriverOnly, permVersion, authSource, can } = useRole();

  if (can(permission)) {
    return <>{children}</>;
  }

  const canonicalCodes = getCanonicalCodesFor(permission);
  const homeHref = isDriverOnly ? "/drivers/schedule" : homeRouteForRole(role);

  return (
    <Card className="mx-auto mt-10 max-w-lg overflow-hidden">
      <div className="bg-primary px-6 py-4 text-primary-foreground">
        <div className="flex items-center gap-2.5">
          <ShieldAlert className="h-5 w-5" />
          <h2 className="font-heading text-base font-bold">
            403 — Akses Terbatas
          </h2>
        </div>
      </div>
      <div className="space-y-4 p-6 text-center">
        <div className="mx-auto flex h-12 w-12 items-center justify-center rounded-full bg-status-overdue-soft text-status-overdue">
          <ShieldAlert className="h-6 w-6" />
        </div>
        <div className="space-y-1.5 text-sm text-muted-foreground">
          <p>
            Role aktif Anda (
            <strong className="text-foreground">{ROLE_LABELS[role]}</strong> /{" "}
            <span className="font-mono text-xs">{roles.join(", ")}</span>) tidak
            memiliki izin untuk halaman ini.
          </p>
          <p className="text-xs">
            Kode izin yang dibutuhkan:{" "}
            <span className="rounded bg-accent px-1.5 py-0.5 font-mono text-[11px] font-semibold text-primary">
              {canonicalCodes.join(" | ")}
            </span>
          </p>
          <p className="text-[11px] text-muted-subtle tabular-nums">
            Sumber otorisasi: {authSource === "backend" ? "/api/v1/auth/me" : "fallback statis"} · perm_version v{permVersion}
          </p>
        </div>

        <div className="flex flex-wrap items-center justify-center gap-2 pt-1">
          <Link href={homeHref}>
            <Button size="sm" variant="outline-teal">
              Kembali ke Beranda
            </Button>
          </Link>
        </div>
      </div>
    </Card>
  );
}
