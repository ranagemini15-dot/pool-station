"use client";

import * as React from "react";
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
import { hasPermission, ROLE_LABELS, type Permission } from "@/lib/rbac";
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
  tenantId: string;
  setTenantId: (tid: string) => void;
  switchPersona: (personaId: string) => void;
  can: (permission: Permission) => boolean;
  pools: Pool[];
  activePoolId: string;
  setActivePoolId: (poolId: string) => void;
  userScopes: UserScope[];
  activeDelegations: ApprovalDelegation[];
  refreshPools: () => void;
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

  const loadContextData = React.useCallback((activeUserId?: string) => {
    getPools()
      .then((list) => setPools(list))
      .catch(() => {});
    const uid = activeUserId ?? getActivePersona().id;
    getUserScopes({ user_id: uid })
      .then((sc) => setUserScopes(sc))
      .catch(() => setUserScopes([]));
    getApprovalDelegations(true)
      .then((dels) => setActiveDelegations(dels))
      .catch(() => setActiveDelegations([]));
  }, []);

  React.useEffect(() => {
    setMounted(true);
    const p = getActivePersona();
    setPersona(p);
    setTenantIdState(getActiveTenantId());
    loadContextData(p.id);

    const onPersonaChanged = (e: Event) => {
      const detail = (e as CustomEvent<DevPersona>).detail;
      if (detail) {
        setPersona(detail);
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
    return {
      persona: activePersona,
      role: activePersona.role,
      tenantId: mounted ? tenantId : DEFAULT_TENANT_ID,
      setTenantId,
      switchPersona,
      can: (permission: Permission) =>
        hasPermission(activePersona.role, permission),
      pools: mounted ? pools : [],
      activePoolId,
      setActivePoolId,
      userScopes: mounted ? userScopes : [],
      activeDelegations: mounted ? activeDelegations : [],
      refreshPools: () => loadContextData(),
    };
  }, [
    mounted,
    persona,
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
  const { role, can, switchPersona } = useRole();

  if (can(permission)) {
    return <>{children}</>;
  }

  const superAdmin = DEV_PERSONAS.find((p) => p.role === "SUPER_ADMIN");

  return (
    <Card className="mx-auto mt-10 max-w-lg p-6 text-center space-y-4">
      <div className="mx-auto flex h-11 w-11 items-center justify-center rounded-full bg-status-overdue-soft text-status-overdue">
        <ShieldAlert className="h-5 w-5" />
      </div>
      <div className="space-y-1">
        <h2 className="font-heading text-lg font-semibold text-foreground">
          403 — Akses Terbatas
        </h2>
        <p className="text-sm text-muted-foreground">
          Role aktif Anda (<strong>{ROLE_LABELS[role]}</strong> /{" "}
          <span className="font-mono text-xs">{role}</span>) tidak memiliki izin{" "}
          <span className="font-mono text-xs">{permission}</span> untuk membuka
          halaman ini.
        </p>
      </div>
      {superAdmin && (
        <div className="pt-1 flex justify-center gap-2">
          <Button
            size="sm"
            variant="accent"
            onClick={() => switchPersona(superAdmin.id)}
          >
            Ganti ke SUPER_ADMIN (Mode Dev)
          </Button>
        </div>
      )}
    </Card>
  );
}
