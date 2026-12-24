"use client";

import * as React from "react";
import type { ColumnDef } from "@tanstack/react-table";
import {
  AlertCircle,
  Copy,
  KeyRound,
  Pencil,
  Plus,
  RefreshCw,
  ShieldOff,
  Trash2,
} from "lucide-react";
import { ApiClientError, getEmployees, getPools } from "@/lib/api";
import {
  createDelegationV2,
  createKioskTokenV2,
  createUserScopeV2,
  deleteUserScopeV2,
  listDelegationsV2,
  listKioskTokensV2,
  listRbacPermissions,
  listRbacRoles,
  listSessionsV2,
  listUserScopesV2,
  RbacApiError,
  revokeDelegationV2,
  revokeKioskTokenV2,
  revokeSessionV2,
  updateUserScopeV2,
  type RbacDelegationV2,
  type RbacPermissionItem,
  type RbacRole,
  type RbacSessionV2,
  type RbacUserScopeV2,
} from "@/lib/rbac-api";
import type { Employee, Pool } from "@/lib/types";
import {
  formatDateTimeID,
  toLocalDateTimeInputValue,
  toRFC3339WithOffset,
} from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { ConfirmDialog } from "@/components/ui/ConfirmDialog";
import { DataTable } from "@/components/ui/DataTable";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { FilterToolbar } from "@/components/ui/FilterToolbar";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { Textarea } from "@/components/ui/textarea";
import { RouteGuard, useRole } from "@/components/domain/RoleContext";

function formatErr(err: unknown, fallback: string): string {
  if (err instanceof RbacApiError) return `[${err.code}] ${err.message}`;
  if (err instanceof ApiClientError) return `[${err.code}] ${err.message}`;
  return fallback;
}

const DELEGATION_ACTION_OPTIONS = [
  { code: "booking:approve", label: "Approve Booking", sensitive: false },
  { code: "booking:reject", label: "Reject Booking", sensitive: false },
  { code: "booking:override", label: "Override Darurat", sensitive: true },
];

function UsersSettingsContent() {
  const { can, refreshAuthMe } = useRole();
  const canManage = can("action:manage_users");

  const [tab, setTab] = React.useState<"scopes" | "delegations" | "sessions">(
    "scopes"
  );
  const [search, setSearch] = React.useState("");
  const [employees, setEmployees] = React.useState<Employee[]>([]);
  const [pools, setPools] = React.useState<Pool[]>([]);
  const [roles, setRoles] = React.useState<RbacRole[]>([]);
  const [permissions, setPermissions] = React.useState<RbacPermissionItem[]>([]);
  const [scopes, setScopes] = React.useState<RbacUserScopeV2[]>([]);
  const [delegations, setDelegations] = React.useState<RbacDelegationV2[]>([]);
  const [sessions, setSessions] = React.useState<RbacSessionV2[]>([]);
  const [kiosks, setKiosks] = React.useState<RbacSessionV2[]>([]);
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  // Scope Create/Edit Drawer state
  const [scopeOpen, setScopeOpen] = React.useState(false);
  const [editingScopeId, setEditingScopeId] = React.useState<string | null>(null);
  const [scUser, setScUser] = React.useState("");
  const [scRole, setScRole] = React.useState("ADMIN_GA");
  const [scType, setScType] = React.useState<RbacUserScopeV2["scope_type"]>("POOL");
  const [scPool, setScPool] = React.useState("");
  const [scDept, setScDept] = React.useState("");
  const [scOwnership, setScOwnership] = React.useState<"OWNED" | "RENTED">("OWNED");
  const [scFilterOwnerships, setScFilterOwnerships] = React.useState<string[]>([]);
  const [scFilterPoolIds, setScFilterPoolIds] = React.useState<string[]>([]);
  const [scExtraPerms, setScExtraPerms] = React.useState("");
  const [scDeniedPerms, setScDeniedPerms] = React.useState("");
  const [scValidFrom, setScValidFrom] = React.useState("");
  const [scValidUntil, setScValidUntil] = React.useState("");
  const [scIsActive, setScIsActive] = React.useState(true);

  // Delegation Drawer state
  const [delOpen, setDelOpen] = React.useState(false);
  const [delegator, setDelegator] = React.useState("");
  const [delegate, setDelegate] = React.useState("");
  const [delFrom, setDelFrom] = React.useState("");
  const [delUntil, setDelUntil] = React.useState("");
  const [delReason, setDelReason] = React.useState("");
  const [delActions, setDelActions] = React.useState<string[]>([
    "booking:approve",
    "booking:reject",
  ]);

  // Kiosk Token Drawer state
  const [kioskOpen, setKioskOpen] = React.useState(false);
  const [kioskName, setKioskName] = React.useState("");
  const [kioskPool, setKioskPool] = React.useState("");
  const [kioskExp, setKioskExp] = React.useState("");
  const [kioskScopes, setKioskScopes] = React.useState("board:kiosk");
  const [plainKioskToken, setPlainKioskToken] = React.useState<string | null>(null);

  // Revoke confirm dialog
  const [revokeTarget, setRevokeTarget] = React.useState<{
    kind: "session" | "kiosk" | "delegation";
    id: string;
    label: string;
  } | null>(null);
  const [revokeReason, setRevokeReason] = React.useState("");
  const [saving, setSaving] = React.useState(false);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [
        empRes,
        poolList,
        roleList,
        permList,
        scList,
        delList,
        sessList,
        kList,
      ] = await Promise.all([
        getEmployees({ limit: 100 }).catch(() => ({ items: [] as Employee[] })),
        getPools().catch(() => [] as Pool[]),
        listRbacRoles().catch(() => [] as RbacRole[]),
        listRbacPermissions().catch(() => [] as RbacPermissionItem[]),
        listUserScopesV2().catch(() => [] as RbacUserScopeV2[]),
        listDelegationsV2(false).catch(() => [] as RbacDelegationV2[]),
        listSessionsV2(false).catch(() => [] as RbacSessionV2[]),
        listKioskTokensV2().catch(() => [] as RbacSessionV2[]),
      ]);

      setEmployees(empRes.items);
      setPools(poolList);
      setRoles(roleList);
      setPermissions(permList);
      setScopes(scList);
      setDelegations(delList);
      setSessions(sessList);
      setKiosks(kList);

      if (empRes.items.length > 0) {
        setScUser((prev) => prev || empRes.items[0].id);
        setDelegator((prev) => prev || empRes.items[0].id);
        if (empRes.items.length > 1) {
          setDelegate((prev) => prev || empRes.items[1].id);
        }
      }
      if (poolList.length > 0) {
        setKioskPool((prev) => prev || poolList[0].id);
      }
    } catch (err) {
      setErrorMsg(formatErr(err, "Gagal memuat data RBAC 3.5D & sesi."));
    } finally {
      setLoading(false);
    }
  }, []);

  React.useEffect(() => {
    loadData();
    const now = new Date();
    const nextWeek = new Date(now.getTime() + 7 * 86400000);
    const nextYear = new Date(now.getTime() + 365 * 86400000);
    setDelFrom(toLocalDateTimeInputValue(now));
    setDelUntil(toLocalDateTimeInputValue(nextWeek));
    setKioskExp(toLocalDateTimeInputValue(nextYear));
  }, [loadData]);

  const empMap = React.useMemo(
    () => new Map(employees.map((e) => [e.id, e.full_name])),
    [employees]
  );
  const poolMap = React.useMemo(
    () => new Map(pools.map((p) => [p.id, p.code])),
    [pools]
  );

  const roleOptions = React.useMemo(() => {
    if (roles.length > 0) {
      return roles.filter((r) => r.is_active).map((r) => ({ code: r.code, name: r.name, isSystem: r.is_system }));
    }
    return [
      { code: "SUPER_ADMIN", name: "Super Admin", isSystem: true },
      { code: "ADMIN_GA", name: "Admin GA", isSystem: true },
      { code: "APPROVER", name: "Approver", isSystem: true },
      { code: "SECURITY", name: "Security", isSystem: true },
      { code: "DRIVER", name: "Driver", isSystem: true },
      { code: "USER", name: "User", isSystem: true },
    ];
  }, [roles]);

  const openCreateScope = () => {
    setEditingScopeId(null);
    setScUser(employees[0]?.id ?? "");
    setScRole(roleOptions.find((r) => r.code === "ADMIN_GA")?.code ?? roleOptions[0]?.code ?? "ADMIN_GA");
    setScType("POOL");
    setScPool(pools[0]?.id ?? "");
    setScDept("");
    setScOwnership("OWNED");
    setScFilterOwnerships([]);
    setScFilterPoolIds([]);
    setScExtraPerms("");
    setScDeniedPerms("");
    setScValidFrom("");
    setScValidUntil("");
    setScIsActive(true);
    setScopeOpen(true);
  };

  const openEditScope = React.useCallback((sc: RbacUserScopeV2) => {
    setEditingScopeId(sc.id);
    setScUser(sc.user_id);
    setScRole(sc.role_code);
    setScType(sc.scope_type);
    setScPool(sc.pool_id ?? "");
    setScDept(sc.department_code ?? "");
    setScOwnership((sc.ownership_type as "OWNED" | "RENTED") ?? "OWNED");
    setScFilterOwnerships(
      Array.isArray(sc.scope_filter_json?.ownership_types)
        ? sc.scope_filter_json.ownership_types.map(String)
        : []
    );
    setScFilterPoolIds(
      Array.isArray(sc.scope_filter_json?.pool_ids)
        ? sc.scope_filter_json.pool_ids.map(String)
        : []
    );
    setScExtraPerms(sc.permissions_json.join(", "));
    setScDeniedPerms(sc.denied_permissions_json.join(", "));
    setScValidFrom(sc.valid_from ? toLocalDateTimeInputValue(new Date(sc.valid_from)) : "");
    setScValidUntil(sc.valid_until ? toLocalDateTimeInputValue(new Date(sc.valid_until)) : "");
    setScIsActive(sc.is_active);
    setScopeOpen(true);
  }, []);

  const parseCommaList = (raw: string) =>
    Array.from(
      new Set(
        raw
          .split(",")
          .map((s) => s.trim().toLowerCase())
          .filter(Boolean)
      )
    );

  const toggleDeniedChip = (code: string) => {
    const current = parseCommaList(scDeniedPerms);
    const next = current.includes(code)
      ? current.filter((c) => c !== code)
      : [...current, code];
    setScDeniedPerms(next.join(", "));
  };

  const handleSaveScope = async (e: React.FormEvent) => {
    e.preventDefault();
    setErrorMsg(null);

    if (scType === "POOL" && !scPool) {
      setErrorMsg("Scope POOL wajib memilih pool target.");
      return;
    }
    if (scType === "DEPARTMENT" && !scDept.trim()) {
      setErrorMsg("Scope DEPARTMENT wajib mengisi kode departemen.");
      return;
    }

    const scopeFilter: Record<string, unknown> = {};
    if (scType === "POOL" && scFilterOwnerships.length > 0) {
      scopeFilter.ownership_types = scFilterOwnerships;
    }
    if (scType === "OWNERSHIP" && scFilterPoolIds.length > 0) {
      scopeFilter.pool_ids = scFilterPoolIds;
    }

    const payload = {
      role_code: scRole,
      scope_type: scType,
      pool_id: scType === "POOL" ? scPool : null,
      department_code: scType === "DEPARTMENT" ? scDept.trim() : null,
      ownership_type: scType === "OWNERSHIP" ? scOwnership : null,
      permissions_json: parseCommaList(scExtraPerms),
      denied_permissions_json: parseCommaList(scDeniedPerms),
      scope_filter_json: scopeFilter,
      valid_from: scValidFrom ? toRFC3339WithOffset(scValidFrom) : null,
      valid_until: scValidUntil ? toRFC3339WithOffset(scValidUntil) : null,
      is_active: scIsActive,
    };

    setSaving(true);
    try {
      if (editingScopeId) {
        await updateUserScopeV2(editingScopeId, payload);
      } else {
        await createUserScopeV2({
          user_id: scUser,
          ...payload,
        });
      }
      setScopeOpen(false);
      await loadData();
      refreshAuthMe();
    } catch (err) {
      setErrorMsg(formatErr(err, "Gagal menyimpan scope."));
    } finally {
      setSaving(false);
    }
  };

  const handleSaveDelegation = async (e: React.FormEvent) => {
    e.preventDefault();
    if (delActions.length === 0) {
      setErrorMsg("Pilih minimal 1 aksi delegasi Plt.");
      return;
    }
    setSaving(true);
    setErrorMsg(null);
    try {
      await createDelegationV2({
        delegator_user_id: delegator,
        delegate_user_id: delegate,
        valid_from: toRFC3339WithOffset(delFrom),
        valid_until: toRFC3339WithOffset(delUntil),
        reason: delReason.trim(),
        allowed_actions: delActions,
      });
      setDelOpen(false);
      setDelReason("");
      await loadData();
      refreshAuthMe();
    } catch (err) {
      setErrorMsg(formatErr(err, "Gagal membuat delegasi."));
    } finally {
      setSaving(false);
    }
  };

  const handleCreateKiosk = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaving(true);
    setErrorMsg(null);
    try {
      const allowed = parseCommaList(kioskScopes);
      const res = await createKioskTokenV2({
        device_name: kioskName.trim(),
        pool_id: kioskPool,
        expires_at: toRFC3339WithOffset(kioskExp),
        allowed_scopes: allowed.length > 0 ? allowed : ["board:kiosk"],
      });
      setPlainKioskToken(res.kiosk_token);
      setKioskName("");
      await loadData();
    } catch (err) {
      setErrorMsg(formatErr(err, "Gagal menerbitkan Kiosk Token."));
    } finally {
      setSaving(false);
    }
  };

  const handleRevoke = async () => {
    if (!revokeTarget || !revokeReason.trim()) return;
    setSaving(true);
    setErrorMsg(null);
    try {
      if (revokeTarget.kind === "session") {
        await revokeSessionV2(revokeTarget.id, revokeReason.trim());
      } else if (revokeTarget.kind === "kiosk") {
        await revokeKioskTokenV2(revokeTarget.id, revokeReason.trim());
      } else {
        await revokeDelegationV2(revokeTarget.id, revokeReason.trim());
      }
      setRevokeTarget(null);
      setRevokeReason("");
      await loadData();
      refreshAuthMe();
    } catch (err) {
      setErrorMsg(formatErr(err, "Gagal melakukan revoke."));
    } finally {
      setSaving(false);
    }
  };

  const filteredScopes = React.useMemo(() => {
    const q = search.trim().toLowerCase();
    if (!q) return scopes;
    return scopes.filter((sc) => {
      const uname = (empMap.get(sc.user_id) ?? "").toLowerCase();
      return (
        uname.includes(q) ||
        sc.role_code.toLowerCase().includes(q) ||
        sc.scope_type.toLowerCase().includes(q) ||
        (sc.department_code?.toLowerCase().includes(q) ?? false)
      );
    });
  }, [scopes, search, empMap]);

  const filteredDelegations = React.useMemo(() => {
    const q = search.trim().toLowerCase();
    if (!q) return delegations;
    return delegations.filter((d) => {
      const a = (empMap.get(d.delegator_user_id) ?? "").toLowerCase();
      const b = (empMap.get(d.delegate_user_id) ?? "").toLowerCase();
      return a.includes(q) || b.includes(q) || d.reason.toLowerCase().includes(q);
    });
  }, [delegations, search, empMap]);

  const mergedSessions = React.useMemo(() => {
    const all = [...kiosks, ...sessions.filter((s) => s.session_type !== "KIOSK_DEVICE")];
    const q = search.trim().toLowerCase();
    if (!q) return all;
    return all.filter((s) => {
      const owner = s.user_id ? (empMap.get(s.user_id) ?? "").toLowerCase() : "kiosk";
      return (
        s.device_name.toLowerCase().includes(q) ||
        s.session_type.toLowerCase().includes(q) ||
        owner.includes(q)
      );
    });
  }, [kiosks, sessions, search, empMap]);

  const scopeCols = React.useMemo<ColumnDef<RbacUserScopeV2, unknown>[]>(
    () => [
      {
        id: "user",
        header: "Pengguna (emp_user)",
        cell: ({ row }) => (
          <span className="font-semibold text-foreground">
            {empMap.get(row.original.user_id) ?? row.original.user_id.slice(0, 8)}
          </span>
        ),
      },
      {
        accessorKey: "role_code",
        header: "Role",
        cell: ({ row }) => (
          <span className="rounded-md bg-accent px-2 py-0.5 font-mono text-xs font-semibold text-primary">
            {row.original.role_code}
          </span>
        ),
      },
      {
        accessorKey: "scope_type",
        header: "Record Set Scope",
        cell: ({ row }) => {
          const s = row.original;
          const target = s.pool_id
            ? poolMap.get(s.pool_id) ?? "Pool"
            : s.department_code || s.ownership_type || "";
          const filterOwn = Array.isArray(s.scope_filter_json?.ownership_types)
            ? s.scope_filter_json.ownership_types.join("/")
            : "";
          const filterPools = Array.isArray(s.scope_filter_json?.pool_ids)
            ? `${s.scope_filter_json.pool_ids.length} pool`
            : "";
          return (
            <div className="space-y-0.5">
              <div className="flex items-center gap-1.5">
                <StatusBadge status={s.scope_type} showDot={false} />
                {target && (
                  <span className="font-mono text-xs text-foreground">{target}</span>
                )}
              </div>
              {(filterOwn || filterPools) && (
                <p className="text-[10px] text-muted-foreground">
                  Irisan: {[filterOwn, filterPools].filter(Boolean).join(" · ")}
                </p>
              )}
            </div>
          );
        },
      },
      {
        id: "perms",
        header: "Extra Allow / Explicit Deny",
        cell: ({ row }) => (
          <div className="space-y-0.5 text-[11px] font-mono">
            {row.original.permissions_json.length > 0 && (
              <p className="text-status-available">
                + {row.original.permissions_json.join(", ")}
              </p>
            )}
            {row.original.denied_permissions_json.length > 0 && (
              <p className="text-status-overdue">
                - {row.original.denied_permissions_json.join(", ")}
              </p>
            )}
            {row.original.permissions_json.length === 0 &&
              row.original.denied_permissions_json.length === 0 && (
                <span className="text-muted-subtle">Sesuai katalog role</span>
              )}
          </div>
        ),
      },
      {
        id: "status",
        header: "Status",
        cell: ({ row }) => (
          <div className="space-y-0.5">
            <StatusBadge status={row.original.is_active ? "ACTIVE" : "INACTIVE"} />
            {row.original.valid_until && (
              <p className="font-mono text-[10px] text-muted-subtle tabular-nums">
                s.d. {formatDateTimeID(row.original.valid_until)}
              </p>
            )}
          </div>
        ),
      },
      {
        id: "actions",
        header: "",
        enableSorting: false,
        cell: ({ row }) =>
          canManage ? (
            <div className="flex items-center justify-end gap-1">
              <Button
                variant="ghost"
                size="icon"
                className="h-7 w-7"
                title="Ubah scope"
                onClick={(e) => {
                  e.stopPropagation();
                  openEditScope(row.original);
                }}
              >
                <Pencil className="h-3.5 w-3.5 text-primary" />
              </Button>
              <Button
                variant="ghost"
                size="icon"
                className="h-7 w-7"
                title="Hapus scope"
                onClick={async (e) => {
                  e.stopPropagation();
                  try {
                    await deleteUserScopeV2(row.original.id);
                    await loadData();
                    refreshAuthMe();
                  } catch (err) {
                    setErrorMsg(formatErr(err, "Gagal menghapus scope."));
                  }
                }}
              >
                <Trash2 className="h-3.5 w-3.5 text-status-overdue" />
              </Button>
            </div>
          ) : null,
      },
    ],
    [empMap, poolMap, canManage, loadData, refreshAuthMe, openEditScope]
  );

  const delCols = React.useMemo<ColumnDef<RbacDelegationV2, unknown>[]>(
    () => [
      {
        id: "pair",
        header: "Pemberi -> Penerima (Plt)",
        cell: ({ row }) => (
          <span className="text-xs font-medium text-foreground">
            {empMap.get(row.original.delegator_user_id) ?? "-"} {"->"}{" "}
            <strong className="text-primary">
              {empMap.get(row.original.delegate_user_id) ?? "-"}
            </strong>
          </span>
        ),
      },
      {
        id: "range",
        header: "Masa Berlaku (Anti-Overlap)",
        cell: ({ row }) => (
          <span className="font-mono text-xs text-muted-foreground tabular-nums">
            {formatDateTimeID(row.original.valid_from)} s.d.{" "}
            {formatDateTimeID(row.original.valid_until)}
          </span>
        ),
      },
      {
        id: "actions_scope",
        header: "Aksi Diizinkan (1-Hop)",
        cell: ({ row }) => (
          <div className="flex flex-wrap gap-1">
            {row.original.allowed_actions.map((act) => (
              <span
                key={act}
                className={`rounded-md px-1.5 py-0.5 font-mono text-[10px] font-semibold ${
                  act === "booking:override"
                    ? "bg-status-overdue-soft text-status-overdue"
                    : "bg-accent text-primary"
                }`}
              >
                {act}
              </span>
            ))}
          </div>
        ),
      },
      {
        accessorKey: "reason",
        header: "Alasan",
        cell: ({ row }) => (
          <span className="text-xs text-muted-foreground">
            {row.original.reason}
          </span>
        ),
      },
      {
        accessorKey: "is_active",
        header: "Status",
        cell: ({ row }) => (
          <StatusBadge status={row.original.is_active ? "ACTIVE" : "REVOKED"} />
        ),
      },
      {
        id: "act",
        header: "",
        cell: ({ row }) =>
          canManage && row.original.is_active ? (
            <Button
              size="sm"
              variant="decline"
              onClick={() => {
                setRevokeReason("");
                setRevokeTarget({
                  kind: "delegation",
                  id: row.original.id,
                  label: "delegasi approval Plt",
                });
              }}
            >
              Revoke
            </Button>
          ) : null,
      },
    ],
    [empMap, canManage]
  );

  const sessCols = React.useMemo<ColumnDef<RbacSessionV2, unknown>[]>(
    () => [
      {
        accessorKey: "session_type",
        header: "Tipe",
        cell: ({ row }) => (
          <StatusBadge status={row.original.session_type} showDot={false} />
        ),
      },
      {
        accessorKey: "device_name",
        header: "Perangkat & Family ID",
        cell: ({ row }) => (
          <div>
            <p className="text-xs font-semibold text-foreground">
              {row.original.device_name}
            </p>
            <p className="font-mono text-[10px] text-muted-subtle tabular-nums">
              IP: {row.original.ip_address || "-"}
              {row.original.token_family_id
                ? ` · fam:${row.original.token_family_id.slice(0, 8)}`
                : ""}
            </p>
          </div>
        ),
      },
      {
        id: "owner",
        header: "Pemilik / Pool & Scope",
        cell: ({ row }) => (
          <div className="space-y-0.5 text-xs">
            <p className="font-medium text-foreground">
              {row.original.user_id
                ? empMap.get(row.original.user_id) ?? "-"
                : poolMap.get(row.original.pool_id ?? "") ?? "Kiosk Pool"}
            </p>
            {row.original.allowed_scopes.length > 0 && (
              <p className="font-mono text-[10px] text-primary">
                {row.original.allowed_scopes.join(", ")}
              </p>
            )}
          </div>
        ),
      },
      {
        accessorKey: "expires_at",
        header: "Kedaluwarsa",
        cell: ({ row }) => (
          <span className="font-mono text-[11px] text-muted-foreground tabular-nums">
            {formatDateTimeID(row.original.expires_at)}
          </span>
        ),
      },
      {
        id: "status",
        header: "Status",
        cell: ({ row }) => (
          <div className="space-y-0.5">
            <StatusBadge status={row.original.revoked_at ? "REVOKED" : "ACTIVE"} />
            {row.original.revoked_reason && (
              <p className="text-[10px] text-muted-subtle">
                {row.original.revoked_reason}
              </p>
            )}
          </div>
        ),
      },
      {
        id: "act",
        header: "",
        cell: ({ row }) =>
          canManage && !row.original.revoked_at ? (
            <Button
              size="sm"
              variant="decline"
              onClick={() => {
                setRevokeReason("");
                setRevokeTarget({
                  kind:
                    row.original.session_type === "KIOSK_DEVICE"
                      ? "kiosk"
                      : "session",
                  id: row.original.id,
                  label: row.original.device_name,
                });
              }}
            >
              <ShieldOff className="h-3.5 w-3.5" />
              Revoke
            </Button>
          ) : null,
      },
    ],
    [empMap, poolMap, canManage]
  );

  const sensitivePermissions = permissions.filter((p) => p.is_sensitive);

  return (
    <div className="space-y-5">
      <FilterToolbar
        title="User, Scopes & Kiosk"
        count={
          tab === "scopes"
            ? filteredScopes.length
            : tab === "delegations"
              ? filteredDelegations.length
              : mergedSessions.length
        }
        countLabel={
          tab === "scopes" ? "scope" : tab === "delegations" ? "delegasi" : "sesi"
        }
        subtitle="RBAC 3.5 Dimensi (Role + Permission + Data Scope + Explicit Deny), Plt 1-Hop, dan token kiosk."
        searchValue={search}
        onSearchChange={setSearch}
        searchPlaceholder="Cari nama user, role, departemen, atau perangkat..."
        extraActions={
          <Button
            variant="outline"
            className="h-10"
            onClick={loadData}
            disabled={loading}
          >
            <RefreshCw className={`h-4 w-4 ${loading ? "animate-spin" : ""}`} />
            Muat Ulang
          </Button>
        }
        primaryAction={
          canManage
            ? tab === "scopes"
              ? {
                  label: "Tautkan Scope",
                  icon: <Plus className="h-4 w-4" />,
                  onClick: openCreateScope,
                }
              : tab === "delegations"
                ? {
                    label: "Buat Delegasi Plt",
                    icon: <Plus className="h-4 w-4" />,
                    onClick: () => setDelOpen(true),
                  }
                : {
                    label: "Token Kiosk",
                    icon: <KeyRound className="h-4 w-4" />,
                    onClick: () => {
                      setPlainKioskToken(null);
                      setKioskOpen(true);
                    },
                  }
            : undefined
        }
      />

      {/* Teal-Underlined Tabs */}
      <div className="flex items-center gap-2 overflow-x-auto border-b border-border">
        {[
          { key: "scopes" as const, label: "Pengguna & Scopes", count: scopes.length },
          { key: "delegations" as const, label: "Delegasi Approval Plt", count: delegations.length },
          { key: "sessions" as const, label: "Sesi & Token Kiosk", count: mergedSessions.length },
        ].map((t) => {
          const active = tab === t.key;
          return (
            <button
              key={t.key}
              type="button"
              onClick={() => setTab(t.key)}
              className={`relative inline-flex items-center gap-2 whitespace-nowrap px-3 py-3 text-sm transition-colors ${
                active
                  ? "font-semibold text-foreground"
                  : "font-medium text-muted-foreground hover:text-foreground"
              }`}
            >
              <span>{t.label}</span>
              <span
                className={`rounded-full px-1.5 py-0.5 text-[11px] font-semibold tabular-nums ${
                  active
                    ? "bg-accent text-primary"
                    : "bg-secondary text-muted-foreground"
                }`}
              >
                {t.count}
              </span>
              {active && (
                <span className="absolute inset-x-0 bottom-0 h-[2.5px] rounded-t bg-primary" />
              )}
            </button>
          );
        })}
      </div>

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-xl border border-status-overdue/30 bg-status-overdue-soft px-4 py-3 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      {tab === "scopes" && (
        <DataTable
          columns={scopeCols}
          data={filteredScopes}
          loading={loading}
          emptyMessage="Belum ada Record Set Scope dikonfigurasi."
        />
      )}
      {tab === "delegations" && (
        <DataTable
          columns={delCols}
          data={filteredDelegations}
          loading={loading}
          emptyMessage="Belum ada delegasi approval Plt."
        />
      )}
      {tab === "sessions" && (
        <DataTable
          columns={sessCols}
          data={mergedSessions}
          loading={loading}
          emptyMessage="Belum ada sesi aktif atau perangkat kiosk terdaftar."
        />
      )}

      {/* Scope Create/Edit Drawer */}
      <DrawerModal
        open={scopeOpen}
        onClose={() => setScopeOpen(false)}
        title={
          editingScopeId
            ? "Ubah Record Set Scope (RBAC 3.5D)"
            : "Tautkan Pengguna & Record Set Scope"
        }
        description="Otomatis menaikkan perm_version agar perubahan izin langsung berlaku tanpa menunggu JWT kedaluwarsa."
        size="lg"
        footer={
          <>
            <Button variant="outline" onClick={() => setScopeOpen(false)}>
              Batal
            </Button>
            <Button variant="accent" form="scope-form" type="submit" disabled={saving}>
              {saving ? "Menyimpan..." : "Simpan Scope"}
            </Button>
          </>
        }
      >
        <form id="scope-form" onSubmit={handleSaveScope} className="space-y-4">
          <div className="rounded-xl bg-primary p-4 text-xs text-primary-foreground">
            <p className="font-heading text-sm font-bold">
              Aturan Resolusi: Role + Extra Allow − Explicit Deny
            </p>
            <p className="mt-0.5 text-primary-foreground/85">
              Izin yang dimasukkan ke kolom Explicit Deny selalu mengalahkan izin dari katalog role.
            </p>
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="sc-user">Karyawan (emp_user)</Label>
            <Select
              id="sc-user"
              value={scUser}
              disabled={Boolean(editingScopeId)}
              onChange={(e) => setScUser(e.target.value)}
            >
              {employees.map((e) => (
                <option key={e.id} value={e.id}>
                  {e.employee_id} — {e.full_name}
                </option>
              ))}
            </Select>
          </div>

          <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
            <div className="space-y-1.5">
              <Label htmlFor="sc-role">Role (System & Custom)</Label>
              <Select
                id="sc-role"
                value={scRole}
                onChange={(e) => setScRole(e.target.value)}
              >
                {roleOptions.map((r) => (
                  <option key={r.code} value={r.code}>
                    {r.code} — {r.name}
                    {r.isSystem ? "" : " (Custom)"}
                  </option>
                ))}
              </Select>
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="sc-type">Scope Type</Label>
              <Select
                id="sc-type"
                value={scType}
                onChange={(e) =>
                  setScType(e.target.value as RbacUserScopeV2["scope_type"])
                }
              >
                <option value="ALL_TENANT">ALL_TENANT</option>
                <option value="POOL">POOL</option>
                <option value="DEPARTMENT">DEPARTMENT</option>
                <option value="OWNERSHIP">OWNERSHIP</option>
              </Select>
            </div>
          </div>

          {scType === "POOL" && (
            <div className="space-y-3 rounded-xl border border-border bg-muted p-3.5">
              <div className="space-y-1.5">
                <Label htmlFor="sc-pool">Pool Target (Wajib)</Label>
                <Select
                  id="sc-pool"
                  value={scPool}
                  onChange={(e) => setScPool(e.target.value)}
                  required
                >
                  <option value="">-- Pilih Pool --</option>
                  {pools.map((p) => (
                    <option key={p.id} value={p.id}>
                      {p.code} — {p.name}
                    </option>
                  ))}
                </Select>
              </div>
              <div className="space-y-1.5">
                <Label>Filter Kepemilikan Tambahan (Opsional)</Label>
                <div className="flex flex-wrap gap-3 text-xs">
                  {["OWNED", "RENTED"].map((ot) => (
                    <label key={ot} className="inline-flex items-center gap-1.5 cursor-pointer">
                      <input
                        type="checkbox"
                        checked={scFilterOwnerships.includes(ot)}
                        onChange={(e) =>
                          setScFilterOwnerships((prev) =>
                            e.target.checked
                              ? [...prev, ot]
                              : prev.filter((x) => x !== ot)
                          )
                        }
                        className="h-4 w-4 accent-primary"
                      />
                      <span>Hanya {ot}</span>
                    </label>
                  ))}
                </div>
              </div>
            </div>
          )}

          {scType === "DEPARTMENT" && (
            <div className="space-y-1.5">
              <Label htmlFor="sc-dept">Kode Departemen (Wajib)</Label>
              <Input
                id="sc-dept"
                placeholder="Mis. MKT, OPS, FIN"
                value={scDept}
                onChange={(e) => setScDept(e.target.value)}
                required
              />
            </div>
          )}

          {scType === "OWNERSHIP" && (
            <div className="space-y-3 rounded-xl border border-border bg-muted p-3.5">
              <div className="space-y-1.5">
                <Label htmlFor="sc-own">Kepemilikan Target (Wajib)</Label>
                <Select
                  id="sc-own"
                  value={scOwnership}
                  onChange={(e) =>
                    setScOwnership(e.target.value as "OWNED" | "RENTED")
                  }
                >
                  <option value="OWNED">OWNED</option>
                  <option value="RENTED">RENTED</option>
                </Select>
              </div>
              {pools.length > 0 && (
                <div className="space-y-1.5">
                  <Label>Batasi ke Pool Tertentu (Opsional)</Label>
                  <div className="flex flex-wrap gap-3 text-xs">
                    {pools.map((p) => (
                      <label key={p.id} className="inline-flex items-center gap-1.5 cursor-pointer">
                        <input
                          type="checkbox"
                          checked={scFilterPoolIds.includes(p.id)}
                          onChange={(e) =>
                            setScFilterPoolIds((prev) =>
                              e.target.checked
                                ? [...prev, p.id]
                                : prev.filter((x) => x !== p.id)
                            )
                          }
                          className="h-4 w-4 accent-primary"
                        />
                        <span>{p.code}</span>
                      </label>
                    ))}
                  </div>
                </div>
              )}
            </div>
          )}

          <div className="space-y-1.5">
            <Label htmlFor="sc-extra">Extra Allow Permissions (pisahkan koma)</Label>
            <Input
              id="sc-extra"
              placeholder="Mis. audit:export, report:view"
              value={scExtraPerms}
              onChange={(e) => setScExtraPerms(e.target.value)}
              className="font-mono text-xs"
            />
          </div>

          <div className="space-y-2">
            <Label htmlFor="sc-deny">Explicit Deny Permissions (pisahkan koma)</Label>
            <Input
              id="sc-deny"
              placeholder="Mis. pii:view, booking:override"
              value={scDeniedPerms}
              onChange={(e) => setScDeniedPerms(e.target.value)}
              className="font-mono text-xs"
            />
            {sensitivePermissions.length > 0 && (
              <div className="flex flex-wrap gap-1.5">
                {sensitivePermissions.map((sp) => {
                  const selected = parseCommaList(scDeniedPerms).includes(sp.code);
                  return (
                    <button
                      key={sp.code}
                      type="button"
                      onClick={() => toggleDeniedChip(sp.code)}
                      className={`rounded-full border px-2.5 py-0.5 font-mono text-[10px] font-semibold transition-colors ${
                        selected
                          ? "border-brand-decline bg-status-overdue-soft text-status-overdue"
                          : "border-border bg-card text-muted-foreground hover:border-brand-decline/50"
                      }`}
                    >
                      {selected ? "✕ " : "+ deny "}
                      {sp.code}
                    </button>
                  );
                })}
              </div>
            )}
          </div>

          <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
            <div className="space-y-1.5">
              <Label htmlFor="sc-from">Berlaku Mulai (Opsional)</Label>
              <Input
                id="sc-from"
                type="datetime-local"
                value={scValidFrom}
                onChange={(e) => setScValidFrom(e.target.value)}
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="sc-until">Berakhir Pada (Opsional)</Label>
              <Input
                id="sc-until"
                type="datetime-local"
                value={scValidUntil}
                onChange={(e) => setScValidUntil(e.target.value)}
              />
            </div>
          </div>

          <label className="inline-flex items-center gap-2 text-xs font-medium text-foreground cursor-pointer">
            <input
              type="checkbox"
              checked={scIsActive}
              onChange={(e) => setScIsActive(e.target.checked)}
              className="h-4 w-4 accent-primary"
            />
            Scope aktif
          </label>
        </form>
      </DrawerModal>

      {/* Delegation Drawer */}
      <DrawerModal
        open={delOpen}
        onClose={() => setDelOpen(false)}
        title="Buat Delegasi Approval (Plt/Acting)"
        description="Dilindungi constraint anti-overlap GIST (1 atasan tidak boleh memiliki 2 Plt aktif di waktu sama)."
        size="md"
        footer={
          <>
            <Button variant="outline" onClick={() => setDelOpen(false)}>
              Batal
            </Button>
            <Button variant="accent" form="del-form" type="submit" disabled={saving}>
              {saving ? "Menyimpan..." : "Simpan Delegasi"}
            </Button>
          </>
        }
      >
        <form id="del-form" onSubmit={handleSaveDelegation} className="space-y-4">
          <div className="space-y-1.5">
            <Label htmlFor="del-from-user">Pemberi Wewenang</Label>
            <Select
              id="del-from-user"
              value={delegator}
              onChange={(e) => setDelegator(e.target.value)}
            >
              {employees.map((e) => (
                <option key={e.id} value={e.id}>
                  {e.full_name}
                </option>
              ))}
            </Select>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="del-to-user">Pejabat Pengganti (Plt)</Label>
            <Select
              id="del-to-user"
              value={delegate}
              onChange={(e) => setDelegate(e.target.value)}
            >
              {employees.map((e) => (
                <option key={e.id} value={e.id}>
                  {e.full_name}
                </option>
              ))}
            </Select>
          </div>
          <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
            <div className="space-y-1.5">
              <Label htmlFor="del-start">Berlaku Dari</Label>
              <Input
                id="del-start"
                type="datetime-local"
                value={delFrom}
                onChange={(e) => setDelFrom(e.target.value)}
                required
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="del-end">Sampai</Label>
              <Input
                id="del-end"
                type="datetime-local"
                value={delUntil}
                onChange={(e) => setDelUntil(e.target.value)}
                required
              />
            </div>
          </div>

          <div className="space-y-2 rounded-xl border border-border bg-muted p-3.5">
            <Label>Aksi yang Didelegasikan (1-Hop Non-Transitif)</Label>
            <div className="space-y-1.5">
              {DELEGATION_ACTION_OPTIONS.map((opt) => (
                <label
                  key={opt.code}
                  className="flex items-center justify-between gap-2 text-xs cursor-pointer"
                >
                  <span className="inline-flex items-center gap-2">
                    <input
                      type="checkbox"
                      checked={delActions.includes(opt.code)}
                      onChange={(e) =>
                        setDelActions((prev) =>
                          e.target.checked
                            ? [...prev, opt.code]
                            : prev.filter((x) => x !== opt.code)
                        )
                      }
                      className="h-4 w-4 accent-primary"
                    />
                    <span className="font-mono font-semibold text-foreground">
                      {opt.code}
                    </span>
                    <span className="text-muted-foreground">— {opt.label}</span>
                  </span>
                  {opt.sensitive && (
                    <span className="rounded bg-status-overdue-soft px-1.5 py-0.5 text-[10px] font-semibold text-status-overdue">
                      Sensitif
                    </span>
                  )}
                </label>
              ))}
            </div>
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="del-reason">Alasan Delegasi (Wajib)</Label>
            <Textarea
              id="del-reason"
              value={delReason}
              onChange={(e) => setDelReason(e.target.value)}
              required
            />
          </div>
        </form>
      </DrawerModal>

      {/* Kiosk Token Drawer */}
      <DrawerModal
        open={kioskOpen}
        onClose={() => setKioskOpen(false)}
        title="Generate Kiosk Device Token"
        description="Token read-only terikat wajib ke 1 pool (user_id NULL); hanya ditampilkan 1 kali saat dibuat."
        size="md"
        footer={
          <Button variant="outline" onClick={() => setKioskOpen(false)}>
            Tutup
          </Button>
        }
      >
        {plainKioskToken ? (
          <Card className="space-y-3 border-status-available/40 bg-status-available-soft p-4">
            <p className="text-xs font-semibold text-status-available">
              Salin Token Sekarang — Tidak Akan Tampil Lagi
            </p>
            <div className="flex items-center gap-2">
              <Input
                readOnly
                value={plainKioskToken}
                className="bg-card font-mono text-xs"
              />
              <Button
                size="sm"
                variant="outline-teal"
                onClick={() => navigator.clipboard.writeText(plainKioskToken)}
              >
                <Copy className="h-3.5 w-3.5" />
                Copy
              </Button>
            </div>
          </Card>
        ) : (
          <form onSubmit={handleCreateKiosk} className="space-y-4">
            <div className="space-y-1.5">
              <Label htmlFor="kk-name">Nama Perangkat Monitor</Label>
              <Input
                id="kk-name"
                placeholder="TV Pos Security Gerbang Utama"
                value={kioskName}
                onChange={(e) => setKioskName(e.target.value)}
                required
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="kk-pool">Terikat Pool (Wajib)</Label>
              <Select
                id="kk-pool"
                value={kioskPool}
                onChange={(e) => setKioskPool(e.target.value)}
              >
                {pools.map((p) => (
                  <option key={p.id} value={p.id}>
                    {p.code} — {p.name}
                  </option>
                ))}
              </Select>
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="kk-scopes">Allowed Scopes</Label>
              <Input
                id="kk-scopes"
                value={kioskScopes}
                onChange={(e) => setKioskScopes(e.target.value)}
                className="font-mono text-xs"
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="kk-exp">Masa Berlaku s.d.</Label>
              <Input
                id="kk-exp"
                type="datetime-local"
                value={kioskExp}
                onChange={(e) => setKioskExp(e.target.value)}
                required
              />
            </div>
            <Button
              type="submit"
              variant="accent"
              className="h-10 w-full"
              disabled={saving}
            >
              {saving ? "Menerbitkan..." : "Terbitkan Token Kiosk"}
            </Button>
          </form>
        )}
      </DrawerModal>

      <ConfirmDialog
        open={Boolean(revokeTarget)}
        onClose={() => setRevokeTarget(null)}
        onConfirm={handleRevoke}
        loading={saving}
        title="Konfirmasi Revoke"
        description={`Cabut akses untuk ${revokeTarget?.label}?`}
        confirmLabel="Revoke"
        destructive
      >
        <div className="space-y-1.5">
          <Label htmlFor="rev-reason">Alasan Revoke (Wajib)</Label>
          <Textarea
            id="rev-reason"
            value={revokeReason}
            onChange={(e) => setRevokeReason(e.target.value)}
            required
          />
        </div>
      </ConfirmDialog>
    </div>
  );
}

export default function UsersSettingsPage() {
  return (
    <RouteGuard permission="view:settings_users">
      <UsersSettingsContent />
    </RouteGuard>
  );
}
