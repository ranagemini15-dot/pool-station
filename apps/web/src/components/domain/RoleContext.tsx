"use client";

import * as React from "react";
import Link from "next/link";
import { ShieldAlert } from "lucide-react";
import {
  DEFAULT_TENANT_ID,
  DEV_PERSONAS,
  getActivePersona,
  getActiveTenantId,
  getApprovalDelegations,
  getPools,
  getUserScopes,
  setActivePersona,
  setActiveTenantId,
} from "@/lib/api";
import {
  getCanonicalCodesFor,
  hasCanonicalPermission,
  hasEffectivePermission,
  ROLE_LABELS,
  type Permission,
} from "@/lib/rbac";
import { fetchAuthMe } from "@/lib/rbac-api";
import type {
  ApprovalDelegation,
  DevPersona,
  Pool,
  UserRole,
  UserScope,
} from "@/lib/types";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";

interface RoleContextValue {
  persona: DevPersona;
  role: UserRole;
  roles: string[];
  tenantId: string;
  setTenantId: (tid: string) => void;
  switchPersona: (personaId: string) => void;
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
  const [persona, setPersona] = React.useState<DevPersona>(DEV_PERSONAS[0]);
  const [tenantId, setTenantIdState] = React.useState(DEFAULT_TENANT_ID);
  const [pools, setPools] = React.useState<Pool[]>([]);
  const [activePoolId, setActivePoolId] = React.useState("");
  const [userScopes, setUserScopes] = React.useState<UserScope[]>([]);
  const [activeDelegations, setActiveDelegations] = React.useState<
    ApprovalDelegation[]
  >([]);

  // RBAC 3.5D state hydrated from GET /api/v1/auth/me
  const [roles, setRoles] = React.useState<string[]>([DEV_PERSONAS[0].role]);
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
    const active = getActivePersona();
    const uid = activeUserId ?? active.id;

    getPools()
      .then((list) => setPools(list))
      .catch(() => {});

    getUserScopes({ user_id: uid })
      .then((sc) => setUserScopes(sc))
      .catch(() => setUserScopes([]));

    getApprovalDelegations(true)
      .then((dels) => setActiveDelegations(dels))
      .catch(() => setActiveDelegations([]));

    fetchAuthMe()
      .then((me) => {
        setRoles(me.roles.length > 0 ? me.roles : [active.role]);
        setEffectivePermissions(me.permissions);
        setDeniedPermissions(me.denied_permissions);
        setPermVersion(me.perm_version);
        setAllowedMenus(me.menus);
        setAuthSource("backend");
      })
      .catch(() => {
        setRoles([active.role]);
        setEffectivePermissions(null);
        setDeniedPermissions([]);
        setPermVersion(1);
        setAllowedMenus([]);
        setAuthSource("fallback");
      });
  }, []);

  React.useEffect(() => {
    setMounted(true);
    const p = getActivePersona();
    setPersona(p);
    setTenantIdState(getActiveTenantId());
    setRoles([p.role]);
    loadContextData(p.id);

    const onPersonaChanged = (e: Event) => {
      const detail = (e as CustomEvent<DevPersona>).detail;
      if (detail) {
        setPersona(detail);
        setRoles([detail.role]);
        loadContextData(detail.id);
      }
    };
    const onRefresh = () => loadContextData();
    window.addEventListener("pool-station:persona-changed", onPersonaChanged);
    window.addEventListener("pool-station:data-refresh", onRefresh);
    return () => {
      window.removeEventListener(
        "pool-station:persona-changed",
        onPersonaChanged
      );
      window.removeEventListener("pool-station:data-refresh", onRefresh);
    };
  }, [loadContextData]);

  const switchPersona = React.useCallback((personaId: string) => {
    const next = setActivePersona(personaId);
    setPersona(next);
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
    const activePersona = mounted ? persona : DEV_PERSONAS[0];
    const activeRoles = mounted ? roles : [DEV_PERSONAS[0].role];
    const activeEffPerms = mounted ? effectivePermissions : null;
    const activeDeniedPerms = mounted ? deniedPermissions : [];

    return {
      persona: activePersona,
      role: activePersona.role,
      roles: activeRoles,
      tenantId: mounted ? tenantId : DEFAULT_TENANT_ID,
      setTenantId,
      switchPersona,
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
    persona,
    roles,
    effectivePermissions,
    deniedPermissions,
    permVersion,
    allowedMenus,
    authSource,
    tenantId,
    setTenantId,
    switchPersona,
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
  const { role, roles, permVersion, authSource, can, switchPersona } = useRole();

  if (can(permission)) {
    return <>{children}</>;
  }

  const superAdmin = DEV_PERSONAS.find((p) => p.role === "SUPER_ADMIN");
  const canonicalCodes = getCanonicalCodesFor(permission);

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
          <Link href="/dashboard">
            <Button size="sm" variant="outline-teal">
              Kembali ke Dashboard
            </Button>
          </Link>
          {superAdmin && (
            <Button
              size="sm"
              variant="accent"
              onClick={() => switchPersona(superAdmin.id)}
            >
              Ganti ke SUPER_ADMIN (Mode Dev)
            </Button>
          )}
        </div>
      </div>
    </Card>
  );
}
