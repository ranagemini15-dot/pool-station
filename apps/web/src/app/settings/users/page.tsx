"use client";

import * as React from "react";
import type { ColumnDef } from "@tanstack/react-table";
import {
  AlertCircle,
  CheckCircle2,
  ChevronDown,
  ChevronUp,
  Copy,
  Eye,
  EyeOff,
  KeyRound,
  Lock,
  Pencil,
  Plus,
  RefreshCw,
  Search,
  Shield,
  ShieldCheck,
  ShieldOff,
  Trash2,
  UserCheck,
  Users,
} from "lucide-react";
import { ApiClientError, getAllEmployees, getPools } from "@/lib/api";
import { PERMISSION_MODULE_LABELS } from "@/lib/rbac";
import {
  adminSetUserPassword,
  createDelegationV2,
  createKioskTokenV2,
  createRbacRole,
  createUserScopeV2,
  deleteRbacRole,
  deleteUserScopeV2,
  listDelegationsV2,
  listKioskTokensV2,
  listRbacPermissions,
  listRbacRoles,
  listSessionsV2,
  listUserScopesV2,
  RbacApiError,
  replaceRbacRolePermissions,
  revokeDelegationV2,
  revokeKioskTokenV2,
  revokeSessionV2,
  updateRbacRole,
  updateUserScopeV2,
  type RbacDelegationV2,
  type RbacPermissionItem,
  type RbacRole,
  type RbacSessionV2,
  type RbacUserScopeV2,
} from "@/lib/rbac-api";
import type { Employee, Pool } from "@/lib/types";
import {
  cn,
  formatDateTimeID,
  toLocalDateTimeInputValue,
  toRFC3339WithOffset,
} from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { ConfirmDialog } from "@/components/ui/ConfirmDialog";
import { DataTable } from "@/components/ui/DataTable";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { EmployeeSearchCombobox } from "@/components/ui/EmployeeSearchCombobox";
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

function getInitials(name: string): string {
  const parts = name.trim().split(/\s+/).filter(Boolean);
  if (parts.length === 0) return "?";
  if (parts.length === 1) return parts[0].slice(0, 2).toUpperCase();
  return `${parts[0][0]}${parts[1][0]}`.toUpperCase();
}

const DELEGATION_ACTION_OPTIONS = [
  { code: "booking:approve", label: "Approve Booking", sensitive: false },
  { code: "booking:reject", label: "Reject Booking", sensitive: false },
  { code: "booking:override", label: "Override Darurat", sensitive: true },
];

type SettingsTab = "users" | "roles" | "delegations" | "sessions";

function UsersSettingsContent() {
  const { can, refreshAuthMe } = useRole();
  const canManageUsers = can("action:manage_users");
  const canManageRbac = can("action:manage_rbac");

  const [tab, setTab] = React.useState<SettingsTab>("users");
  const [search, setSearch] = React.useState("");
  const [roleFilter, setRoleFilter] = React.useState("");
  const [deptFilter, setDeptFilter] = React.useState("");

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
  const [successMsg, setSuccessMsg] = React.useState<string | null>(null);

  // Scope Create/Edit Drawer (Permanent Access following HRIS emp_mstr status)
  const [scopeOpen, setScopeOpen] = React.useState(false);
  const [editingScopeId, setEditingScopeId] = React.useState<string | null>(null);
  const [scUser, setScUser] = React.useState("");
  const [scRole, setScRole] = React.useState("ADMIN_GA");
  const [scType, setScType] =
    React.useState<RbacUserScopeV2["scope_type"]>("ALL_TENANT");
  const [scPool, setScPool] = React.useState("");
  const [scDept, setScDept] = React.useState("");
  const [scOwnership, setScOwnership] = React.useState<"OWNED" | "RENTED">("OWNED");
  const [scFilterOwnerships, setScFilterOwnerships] = React.useState<string[]>([]);
  const [scFilterPoolIds, setScFilterPoolIds] = React.useState<string[]>([]);
  const [scExtraPerms, setScExtraPerms] = React.useState<string[]>([]);
  const [scDeniedPerms, setScDeniedPerms] = React.useState<string[]>([]);
  const [scAdvancedOpen, setScAdvancedOpen] = React.useState(false);
  const [scIsActive, setScIsActive] = React.useState(true);
  const [scPassword, setScPassword] = React.useState("");
  const [scConfirmPassword, setScConfirmPassword] = React.useState("");
  const [scShowPassword, setScShowPassword] = React.useState(false);
  const [deleteScopeTarget, setDeleteScopeTarget] =
    React.useState<RbacUserScopeV2 | null>(null);

  // Role Create/Edit Drawer (Full CRUD)
  const [roleDrawerOpen, setRoleDrawerOpen] = React.useState(false);
  const [editingRole, setEditingRole] = React.useState<RbacRole | null>(null);
  const [roleCode, setRoleCode] = React.useState("");
  const [roleName, setRoleName] = React.useState("");
  const [roleDesc, setRoleDesc] = React.useState("");
  const [roleIsActive, setRoleIsActive] = React.useState(true);
  const [rolePerms, setRolePerms] = React.useState<string[]>([]);
  const [rolePermSearch, setRolePermSearch] = React.useState("");
  const [deleteRoleTarget, setDeleteRoleTarget] = React.useState<RbacRole | null>(
    null
  );

  // Delegation Drawer state (temporary Plt still needs valid_from / valid_until)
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
  const [plainKioskToken, setPlainKioskToken] = React.useState<string | null>(
    null
  );

  // Revoke confirm dialog
  const [revokeTarget, setRevokeTarget] = React.useState<{
    kind: "session" | "kiosk" | "delegation";
    id: string;
    label: string;
  } | null>(null);
  const [revokeReason, setRevokeReason] = React.useState("");
  const [saving, setSaving] = React.useState(false);

  // Reset Password Dialog state
  const [pwTarget, setPwTarget] = React.useState<{
    userId: string;
    name: string;
  } | null>(null);
  const [adminNewPw, setAdminNewPw] = React.useState("");

  const flashSuccess = React.useCallback((msg: string) => {
    setSuccessMsg(msg);
    window.setTimeout(() => {
      setSuccessMsg((prev) => (prev === msg ? null : prev));
    }, 4500);
  }, []);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [
        empList,
        poolList,
        roleList,
        permList,
        scList,
        delList,
        sessList,
        kList,
      ] = await Promise.all([
        getAllEmployees().catch(() => [] as Employee[]),
        getPools().catch(() => [] as Pool[]),
        listRbacRoles().catch(() => [] as RbacRole[]),
        listRbacPermissions().catch(() => [] as RbacPermissionItem[]),
        listUserScopesV2().catch(() => [] as RbacUserScopeV2[]),
        listDelegationsV2(false).catch(() => [] as RbacDelegationV2[]),
        listSessionsV2(false).catch(() => [] as RbacSessionV2[]),
        listKioskTokensV2().catch(() => [] as RbacSessionV2[]),
      ]);

      setEmployees(empList);
      setPools(poolList);
      setRoles(roleList);
      setPermissions(permList);
      setScopes(scList);
      setDelegations(delList);
      setSessions(sessList);
      setKiosks(kList);

      if (empList.length > 0) {
        setScUser((prev) => prev || empList[0].id);
        setDelegator((prev) => prev || empList[0].id);
        if (empList.length > 1) {
          setDelegate((prev) => prev || empList[1].id);
        }
      }
      if (poolList.length > 0) {
        setKioskPool((prev) => prev || poolList[0].id);
      }
    } catch (err) {
      setErrorMsg(formatErr(err, "Gagal memuat data karyawan HRIS & RBAC."));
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

  const empObjMap = React.useMemo(
    () => new Map(employees.map((e) => [e.id, e])),
    [employees]
  );
  const empMap = React.useMemo(
    () => new Map(employees.map((e) => [e.id, e.full_name])),
    [employees]
  );
  const poolMap = React.useMemo(
    () => new Map(pools.map((p) => [p.id, p.code])),
    [pools]
  );

  const departments = React.useMemo(() => {
    const set = new Set<string>();
    for (const e of employees) {
      const dept = e.department?.trim();
      if (dept) set.add(dept);
    }
    return Array.from(set).sort((a, b) => a.localeCompare(b));
  }, [employees]);

  const assignedRolesByUserId = React.useMemo(() => {
    const map = new Map<string, string[]>();
    for (const sc of scopes) {
      if (!sc.is_active) continue;
      const list = map.get(sc.user_id) ?? [];
      if (!list.includes(sc.role_code)) list.push(sc.role_code);
      map.set(sc.user_id, list);
    }
    return map;
  }, [scopes]);

  const activeEmployeesCount = React.useMemo(
    () => employees.filter((e) => e.status === "ACTIVE").length,
    [employees]
  );

  const roleOptions = React.useMemo(() => {
    if (roles.length > 0) {
      return roles
        .filter((r) => r.is_active)
        .map((r) => ({
          code: r.code,
          name: r.name,
          description: r.description ?? "",
          isSystem: r.is_system,
          permCount: r.permissions.length,
        }));
    }
    return [
      { code: "SUPER_ADMIN", name: "Super Admin", description: "Akses penuh seluruh tenant", isSystem: true, permCount: 0 },
      { code: "ADMIN_GA", name: "Admin GA", description: "Operasional pool & armada", isSystem: true, permCount: 0 },
      { code: "APPROVER", name: "Approver", description: "Persetujuan peminjaman", isSystem: true, permCount: 0 },
      { code: "SECURITY", name: "Security", description: "Pos gerbang & serah kunci", isSystem: true, permCount: 0 },
      { code: "DRIVER", name: "Driver", description: "Tugas perjalanan & nota", isSystem: true, permCount: 0 },
      { code: "USER", name: "User", description: "Karyawan peminjam", isSystem: true, permCount: 0 },
    ];
  }, [roles]);

  const groupedPermissions = React.useMemo(() => {
    const q = rolePermSearch.trim().toLowerCase();
    const groups = new Map<string, RbacPermissionItem[]>();
    for (const p of permissions) {
      if (
        q &&
        !p.code.toLowerCase().includes(q) &&
        !p.label.toLowerCase().includes(q) &&
        !p.module.toLowerCase().includes(q)
      ) {
        continue;
      }
      const list = groups.get(p.module) ?? [];
      list.push(p);
      groups.set(p.module, list);
    }
    return Array.from(groups.entries());
  }, [permissions, rolePermSearch]);

  const selectedRoleMeta = React.useMemo(
    () => roleOptions.find((r) => r.code === scRole) ?? null,
    [roleOptions, scRole]
  );

  // Scope Handlers
  const openCreateScope = () => {
    setEditingScopeId(null);
    setScUser(employees.find((e) => e.status === "ACTIVE")?.id ?? employees[0]?.id ?? "");
    setScRole(roleOptions.find((r) => r.code === "USER")?.code ?? roleOptions[0]?.code ?? "USER");
    setScType("ALL_TENANT");
    setScPool(pools[0]?.id ?? "");
    setScDept(departments[0] ?? "");
    setScOwnership("OWNED");
    setScFilterOwnerships([]);
    setScFilterPoolIds([]);
    setScExtraPerms([]);
    setScDeniedPerms([]);
    setScAdvancedOpen(false);
    setScIsActive(true);
    setScPassword("");
    setScConfirmPassword("");
    setScShowPassword(false);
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
    setScExtraPerms(sc.permissions_json);
    setScDeniedPerms(sc.denied_permissions_json);
    setScAdvancedOpen(
      sc.permissions_json.length > 0 || sc.denied_permissions_json.length > 0
    );
    setScIsActive(sc.is_active);
    setScPassword("");
    setScConfirmPassword("");
    setScShowPassword(false);
    setScopeOpen(true);
  }, []);

  const togglePermChip = (
    list: string[],
    code: string,
    setter: React.Dispatch<React.SetStateAction<string[]>>
  ) => {
    setter(list.includes(code) ? list.filter((c) => c !== code) : [...list, code]);
  };

  const handleSaveScope = async (e: React.FormEvent) => {
    e.preventDefault();
    setErrorMsg(null);
    if (!scUser) {
      setErrorMsg("Pilih karyawan dari daftar HRIS (emp_mstr) terlebih dahulu.");
      return;
    }
    if (scType === "POOL" && !scPool) {
      setErrorMsg("Scope POOL wajib memilih pool target.");
      return;
    }
    if (scType === "DEPARTMENT" && !scDept.trim()) {
      setErrorMsg("Scope DEPARTMENT wajib mengisi atau memilih departemen.");
      return;
    }

    const trimmedPw = scPassword.trim();
    const trimmedConfirmPw = scConfirmPassword.trim();
    if (trimmedPw.length > 0 || trimmedConfirmPw.length > 0) {
      if (trimmedPw.length < 8) {
        setErrorMsg("Password login minimal 8 karakter.");
        return;
      }
      if (scPassword !== scConfirmPassword) {
        setErrorMsg("Konfirmasi password tidak cocok.");
        return;
      }
    }

    const scopeFilter: Record<string, unknown> = {};
    if (scType === "POOL" && scFilterOwnerships.length > 0) {
      scopeFilter.ownership_types = scFilterOwnerships;
    }
    if (scType === "OWNERSHIP" && scFilterPoolIds.length > 0) {
      scopeFilter.pool_ids = scFilterPoolIds;
    }

    // Akses permanen mengikuti status aktif HRIS (emp_mstr) — tanpa masa berlaku.
    const payload = {
      role_code: scRole,
      scope_type: scType,
      pool_id: scType === "POOL" ? scPool : null,
      department_code: scType === "DEPARTMENT" ? scDept.trim() : null,
      ownership_type: scType === "OWNERSHIP" ? scOwnership : null,
      permissions_json: scExtraPerms,
      denied_permissions_json: scDeniedPerms,
      scope_filter_json: scopeFilter,
      valid_from: null,
      valid_until: null,
      clear_validity: true,
      is_active: scIsActive,
      ...(trimmedPw.length > 0 ? { password: trimmedPw } : {}),
    };

    setSaving(true);
    try {
      if (editingScopeId) {
        await updateUserScopeV2(editingScopeId, payload);
        if (trimmedPw.length > 0) {
          flashSuccess("Akses & role pengguna serta password login berhasil diperbarui.");
        } else {
          flashSuccess("Akses & role pengguna berhasil diperbarui.");
        }
      } else {
        await createUserScopeV2({
          user_id: scUser,
          ...payload,
        });
        if (trimmedPw.length > 0) {
          flashSuccess("Karyawan berhasil diberi akses role permanen & password login telah ditetapkan (bcrypt).");
        } else if (scRole === "DRIVER") {
          flashSuccess("Karyawan berhasil diberi role DRIVER & profil supir otomatis disinkronkan.");
        } else {
          flashSuccess("Karyawan berhasil diberi akses role permanen (ikut status HRIS).");
        }
      }
      setScopeOpen(false);
      await loadData();
      refreshAuthMe();
    } catch (err) {
      setErrorMsg(formatErr(err, "Gagal menyimpan akses pengguna."));
    } finally {
      setSaving(false);
    }
  };

  const handleConfirmDeleteScope = async () => {
    if (!deleteScopeTarget) return;
    setSaving(true);
    setErrorMsg(null);
    try {
      await deleteUserScopeV2(deleteScopeTarget.id);
      setDeleteScopeTarget(null);
      flashSuccess("Akses role pengguna berhasil dihapus.");
      await loadData();
      refreshAuthMe();
    } catch (err) {
      setErrorMsg(formatErr(err, "Gagal menghapus akses pengguna."));
    } finally {
      setSaving(false);
    }
  };

  // Role CRUD Handlers
  const openCreateRole = () => {
    setEditingRole(null);
    setRoleCode("");
    setRoleName("");
    setRoleDesc("");
    setRoleIsActive(true);
    setRolePerms(["dashboard:view", "board:view"]);
    setRolePermSearch("");
    setRoleDrawerOpen(true);
  };

  const openEditRole = (role: RbacRole) => {
    setEditingRole(role);
    setRoleCode(role.code);
    setRoleName(role.name);
    setRoleDesc(role.description ?? "");
    setRoleIsActive(role.is_active);
    setRolePerms([...role.permissions]);
    setRolePermSearch("");
    setRoleDrawerOpen(true);
  };

  const handleSaveRole = async (e: React.FormEvent) => {
    e.preventDefault();
    setErrorMsg(null);
    setSaving(true);
    try {
      if (editingRole) {
        await updateRbacRole(editingRole.id, {
          name: roleName.trim(),
          description: roleDesc.trim() || undefined,
          is_active: editingRole.is_system ? undefined : roleIsActive,
        });
        await replaceRbacRolePermissions(editingRole.id, rolePerms);
        flashSuccess(`Role ${editingRole.code} & matriks permission berhasil diperbarui.`);
      } else {
        await createRbacRole({
          code: roleCode.trim().toUpperCase().replace(/\s+/g, "_"),
          name: roleName.trim(),
          description: roleDesc.trim() || undefined,
          permissions: rolePerms,
        });
        flashSuccess(`Custom role ${roleCode.trim().toUpperCase()} berhasil dibuat.`);
      }
      setRoleDrawerOpen(false);
      await loadData();
      refreshAuthMe();
    } catch (err) {
      setErrorMsg(formatErr(err, "Gagal menyimpan role RBAC."));
    } finally {
      setSaving(false);
    }
  };

  const handleConfirmDeleteRole = async () => {
    if (!deleteRoleTarget) return;
    setSaving(true);
    setErrorMsg(null);
    try {
      await deleteRbacRole(deleteRoleTarget.id);
      flashSuccess(`Custom role ${deleteRoleTarget.code} berhasil dihapus.`);
      setDeleteRoleTarget(null);
      await loadData();
      refreshAuthMe();
    } catch (err) {
      setErrorMsg(formatErr(err, "Gagal menghapus custom role."));
    } finally {
      setSaving(false);
    }
  };

  // Delegation & Kiosk Handlers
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
      flashSuccess("Delegasi approval Plt berhasil dibuat.");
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
      const allowed = kioskScopes
        .split(",")
        .map((s) => s.trim().toLowerCase())
        .filter(Boolean);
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
      flashSuccess("Akses berhasil dicabut.");
      await loadData();
      refreshAuthMe();
    } catch (err) {
      setErrorMsg(formatErr(err, "Gagal melakukan revoke."));
    } finally {
      setSaving(false);
    }
  };

  // Filtered Lists
  const filteredScopes = React.useMemo(() => {
    const q = search.trim().toLowerCase();
    return scopes.filter((sc) => {
      if (roleFilter && sc.role_code !== roleFilter) return false;
      const emp = empObjMap.get(sc.user_id);
      if (deptFilter && (emp?.department ?? "") !== deptFilter) return false;
      if (!q) return true;
      return (
        (emp?.full_name.toLowerCase().includes(q) ?? false) ||
        (emp?.employee_id.toLowerCase().includes(q) ?? false) ||
        (emp?.email?.toLowerCase().includes(q) ?? false) ||
        (emp?.department?.toLowerCase().includes(q) ?? false) ||
        sc.role_code.toLowerCase().includes(q) ||
        sc.scope_type.toLowerCase().includes(q) ||
        (sc.department_code?.toLowerCase().includes(q) ?? false)
      );
    });
  }, [scopes, search, roleFilter, deptFilter, empObjMap]);

  const filteredRoles = React.useMemo(() => {
    const q = search.trim().toLowerCase();
    if (!q) return roles;
    return roles.filter(
      (r) =>
        r.code.toLowerCase().includes(q) ||
        r.name.toLowerCase().includes(q) ||
        (r.description?.toLowerCase().includes(q) ?? false)
    );
  }, [roles, search]);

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
    const all = [
      ...kiosks,
      ...sessions.filter((s) => s.session_type !== "KIOSK_DEVICE"),
    ];
    const q = search.trim().toLowerCase();
    if (!q) return all;
    return all.filter((s) => {
      const owner = s.user_id
        ? (empMap.get(s.user_id) ?? "").toLowerCase()
        : "kiosk";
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
        header: "Karyawan (emp_mstr)",
        cell: ({ row }) => {
          const emp = empObjMap.get(row.original.user_id);
          const name = emp?.full_name ?? row.original.user_id.slice(0, 8);
          return (
            <div className="flex items-center gap-2.5">
              <span className="flex h-8 w-8 shrink-0 items-center justify-center rounded-full bg-accent text-[11px] font-bold text-primary">
                {getInitials(name)}
              </span>
              <div className="min-w-0">
                <p className="truncate text-xs font-semibold text-foreground">
                  {name}
                </p>
                <p className="truncate font-mono text-[10px] text-muted-foreground">
                  {emp ? `${emp.employee_id}` : "-"}
                  {emp?.department ? ` · ${emp.department}` : ""}
                  {emp?.job_title ? ` · ${emp.job_title}` : ""}
                </p>
              </div>
            </div>
          );
        },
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
        header: "Cakupan Data",
        cell: ({ row }) => {
          const s = row.original;
          const label =
            s.scope_type === "ALL_TENANT"
              ? "Seluruh Perusahaan"
              : s.scope_type === "POOL"
                ? `Pool ${poolMap.get(s.pool_id ?? "") ?? "-"}`
                : s.scope_type === "DEPARTMENT"
                  ? `Dept ${s.department_code ?? "-"}`
                  : `Unit ${s.ownership_type ?? "-"}`;
          return (
            <div className="space-y-0.5">
              <p className="text-xs font-semibold text-foreground">{label}</p>
              <p className="font-mono text-[10px] text-muted-foreground">
                {s.scope_type}
              </p>
            </div>
          );
        },
      },
      {
        id: "perms",
        header: "Penyesuaian Izin",
        cell: ({ row }) => {
          const allowCount = row.original.permissions_json.length;
          const denyCount = row.original.denied_permissions_json.length;
          if (allowCount === 0 && denyCount === 0) {
            return (
              <span className="text-[11px] text-muted-foreground">
                Bawaan Role
              </span>
            );
          }
          return (
            <div className="flex flex-wrap gap-1 font-mono text-[10px]">
              {allowCount > 0 && (
                <span className="rounded bg-status-available-soft px-1.5 py-0.5 font-semibold text-status-available">
                  +{allowCount} Allow
                </span>
              )}
              {denyCount > 0 && (
                <span className="rounded bg-status-overdue-soft px-1.5 py-0.5 font-semibold text-status-overdue">
                  -{denyCount} Deny
                </span>
              )}
            </div>
          );
        },
      },
      {
        id: "status",
        header: "Status Akses",
        cell: ({ row }) => {
          const emp = empObjMap.get(row.original.user_id);
          const empActive = !emp || emp.status === "ACTIVE";
          const active = row.original.is_active && empActive;
          const hasPw = Boolean(row.original.has_password);
          return (
            <div className="space-y-1">
              <div className="flex flex-wrap items-center gap-1">
                <StatusBadge status={active ? "ACTIVE" : "INACTIVE"} />
                <span
                  className={cn(
                    "inline-flex items-center rounded-full px-1.5 py-0.5 text-[10px] font-semibold",
                    hasPw
                      ? "bg-status-available-soft text-status-available"
                      : "bg-status-due-soon-soft text-status-due-soon"
                  )}
                >
                  {hasPw ? "Password Kustom" : "Default (Belum Diatur)"}
                </span>
              </div>
              <p className="text-[10px] text-muted-foreground">
                {active ? "Mengikuti HRIS" : empActive ? "Dinonaktifkan" : "Nonaktif di HRIS"}
              </p>
            </div>
          );
        },
      },
      {
        id: "actions",
        header: "",
        enableSorting: false,
        cell: ({ row }) =>
          canManageUsers ? (
            <div className="flex items-center justify-end gap-1">
              <Button
                variant="ghost"
                size="icon"
                className="h-7 w-7"
                title="Atur / Reset Password"
                onClick={(e) => {
                  e.stopPropagation();
                  const emp = empObjMap.get(row.original.user_id);
                  setAdminNewPw("");
                  setPwTarget({
                    userId: row.original.user_id,
                    name: emp?.full_name ?? "Pengguna",
                  });
                }}
              >
                <KeyRound className="h-3.5 w-3.5 text-muted-foreground" />
              </Button>
              <Button
                variant="ghost"
                size="icon"
                className="h-7 w-7"
                title="Ubah role & scope"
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
                title="Hapus akses"
                onClick={(e) => {
                  e.stopPropagation();
                  setDeleteScopeTarget(row.original);
                }}
              >
                <Trash2 className="h-3.5 w-3.5 text-status-overdue" />
              </Button>
            </div>
          ) : null,
      },
    ],
    [empObjMap, poolMap, canManageUsers, openEditScope]
  );

  const delCols = React.useMemo<ColumnDef<RbacDelegationV2, unknown>[]>(
    () => [
      {
        id: "pair",
        header: "Pemberi → Penerima (Plt)",
        cell: ({ row }) => (
          <span className="text-xs font-medium text-foreground">
            {empMap.get(row.original.delegator_user_id) ?? "-"} →{" "}
            <strong className="text-primary">
              {empMap.get(row.original.delegate_user_id) ?? "-"}
            </strong>
          </span>
        ),
      },
      {
        id: "range",
        header: "Masa Berlaku Sementara",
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
                className={cn(
                  "rounded-md px-1.5 py-0.5 font-mono text-[10px] font-semibold",
                  act === "booking:override"
                    ? "bg-status-overdue-soft text-status-overdue"
                    : "bg-accent text-primary"
                )}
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
          canManageUsers && row.original.is_active ? (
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
    [empMap, canManageUsers]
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
        header: "Perangkat",
        cell: ({ row }) => (
          <div>
            <p className="text-xs font-semibold text-foreground">
              {row.original.device_name}
            </p>
            <p className="font-mono text-[10px] text-muted-subtle tabular-nums">
              IP: {row.original.ip_address || "-"}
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
        header: "Kedaluwarsa Token",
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
          <StatusBadge status={row.original.revoked_at ? "REVOKED" : "ACTIVE"} />
        ),
      },
      {
        id: "act",
        header: "",
        cell: ({ row }) =>
          canManageUsers && !row.original.revoked_at ? (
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
    [empMap, poolMap, canManageUsers]
  );

  const systemRoleCount = roles.filter((r) => r.is_system).length;
  const customRoleCount = roles.filter((r) => !r.is_system).length;
  const activeDelegationsCount = delegations.filter((d) => d.is_active).length;
  const activeKiosksCount = kiosks.filter((k) => !k.revoked_at).length;

  return (
    <div className="space-y-5">
      <FilterToolbar
        title="Pengguna, Role & RBAC"
        count={
          tab === "users"
            ? filteredScopes.length
            : tab === "roles"
              ? filteredRoles.length
              : tab === "delegations"
                ? filteredDelegations.length
                : mergedSessions.length
        }
        countLabel={
          tab === "users"
            ? "akses"
            : tab === "roles"
              ? "role"
              : tab === "delegations"
                ? "delegasi"
                : "sesi"
        }
        subtitle={`Sumber data lengkap dari HRIS emp_mstr (${employees.length} karyawan). Akses berlaku otomatis selama karyawan aktif.`}
        searchValue={search}
        onSearchChange={setSearch}
        searchPlaceholder={
          tab === "roles"
            ? "Cari kode atau nama role..."
            : tab === "sessions"
              ? "Cari perangkat atau pemilik..."
              : "Cari NIK, nama, email, departemen, atau role..."
        }
        extraActions={
          <Button
            variant="outline"
            className="h-10"
            onClick={loadData}
            disabled={loading}
          >
            <RefreshCw className={cn("h-4 w-4", loading && "animate-spin")} />
            Muat Ulang
          </Button>
        }
        primaryAction={
          tab === "users" && canManageUsers
            ? {
                label: "Tambah Akses User",
                icon: <Plus className="h-4 w-4" />,
                onClick: openCreateScope,
              }
            : tab === "roles" && canManageRbac
              ? {
                  label: "Buat Role Baru",
                  icon: <Plus className="h-4 w-4" />,
                  onClick: openCreateRole,
                }
              : tab === "delegations" && canManageUsers
                ? {
                    label: "Buat Delegasi Plt",
                    icon: <Plus className="h-4 w-4" />,
                    onClick: () => setDelOpen(true),
                  }
                : tab === "sessions" && canManageUsers
                  ? {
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

      {/* KPI Summary Strip */}
      <div className="grid grid-cols-2 gap-3 lg:grid-cols-4">
        <Card className="p-4">
          <div className="flex items-center justify-between">
            <span className="text-xs font-medium text-muted-foreground">
              Karyawan Aktif (emp_mstr)
            </span>
            <Users className="h-4 w-4 text-primary" />
          </div>
          <p className="mt-1 font-heading text-2xl font-bold text-foreground tabular-nums">
            {activeEmployeesCount}
          </p>
          <p className="text-[11px] text-muted-foreground tabular-nums">
            {departments.length} departemen tersinkronisasi
          </p>
        </Card>
        <Card className="p-4">
          <div className="flex items-center justify-between">
            <span className="text-xs font-medium text-muted-foreground">
              User Terdaftar Role
            </span>
            <UserCheck className="h-4 w-4 text-status-available" />
          </div>
          <p className="mt-1 font-heading text-2xl font-bold text-foreground tabular-nums">
            {assignedRolesByUserId.size}
          </p>
          <p className="text-[11px] text-muted-foreground">
            {scopes.length} total konfigurasi akses
          </p>
        </Card>
        <Card className="p-4">
          <div className="flex items-center justify-between">
            <span className="text-xs font-medium text-muted-foreground">
              Katalog Role RBAC
            </span>
            <ShieldCheck className="h-4 w-4 text-status-booked" />
          </div>
          <p className="mt-1 font-heading text-2xl font-bold text-foreground tabular-nums">
            {roles.length}
          </p>
          <p className="text-[11px] text-muted-foreground tabular-nums">
            {systemRoleCount} sistem · {customRoleCount} custom
          </p>
        </Card>
        <Card className="p-4">
          <div className="flex items-center justify-between">
            <span className="text-xs font-medium text-muted-foreground">
              Plt & Kiosk Aktif
            </span>
            <KeyRound className="h-4 w-4 text-status-maintenance" />
          </div>
          <p className="mt-1 font-heading text-2xl font-bold text-foreground tabular-nums">
            {activeDelegationsCount + activeKiosksCount}
          </p>
          <p className="text-[11px] text-muted-foreground tabular-nums">
            {activeDelegationsCount} delegasi Plt · {activeKiosksCount} kiosk
          </p>
        </Card>
      </div>

      {/* Tabs */}
      <div className="flex items-center gap-2 overflow-x-auto border-b border-border">
        {[
          { key: "users" as const, label: "Akses Pengguna & Role", count: scopes.length },
          { key: "roles" as const, label: "Role & Matriks RBAC", count: roles.length },
          { key: "delegations" as const, label: "Delegasi Plt", count: delegations.length },
          { key: "sessions" as const, label: "Sesi & Kiosk", count: mergedSessions.length },
        ].map((t) => {
          const active = tab === t.key;
          return (
            <button
              key={t.key}
              type="button"
              onClick={() => setTab(t.key)}
              className={cn(
                "relative inline-flex items-center gap-2 whitespace-nowrap px-3 py-3 text-sm transition-colors",
                active
                  ? "font-semibold text-foreground"
                  : "font-medium text-muted-foreground hover:text-foreground"
              )}
            >
              <span>{t.label}</span>
              <span
                className={cn(
                  "rounded-full px-1.5 py-0.5 text-[11px] font-semibold tabular-nums",
                  active
                    ? "bg-accent text-primary"
                    : "bg-secondary text-muted-foreground"
                )}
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

      {successMsg && (
        <div className="flex items-center gap-2 rounded-xl border border-status-available/30 bg-status-available-soft px-4 py-3 text-sm text-status-available">
          <CheckCircle2 className="h-4 w-4 shrink-0" />
          <span>{successMsg}</span>
        </div>
      )}
      {errorMsg && (
        <div className="flex items-start gap-2 rounded-xl border border-status-overdue/30 bg-status-overdue-soft px-4 py-3 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      {/* TAB 1: Users & Role Assignment */}
      {tab === "users" && (
        <div className="space-y-3">
          <div className="flex flex-wrap items-center gap-2">
            <Select
              value={roleFilter}
              onChange={(e) => setRoleFilter(e.target.value)}
              className="h-9 w-48 text-xs"
            >
              <option value="">Semua Role</option>
              {roleOptions.map((r) => (
                <option key={r.code} value={r.code}>
                  {r.code} — {r.name}
                </option>
              ))}
            </Select>
            <Select
              value={deptFilter}
              onChange={(e) => setDeptFilter(e.target.value)}
              className="h-9 w-52 text-xs"
            >
              <option value="">Semua Departemen</option>
              {departments.map((d) => (
                <option key={d} value={d}>
                  {d}
                </option>
              ))}
            </Select>
            {(roleFilter || deptFilter) && (
              <Button
                variant="ghost"
                size="sm"
                onClick={() => {
                  setRoleFilter("");
                  setDeptFilter("");
                }}
              >
                Reset Filter
              </Button>
            )}
          </div>
          <DataTable
            columns={scopeCols}
            data={filteredScopes}
            loading={loading}
            emptyMessage="Belum ada karyawan yang diberi akses role khusus. Klik 'Tambah Akses User' untuk memilih dari seluruh karyawan emp_mstr."
          />
        </div>
      )}

      {/* TAB 2: Roles & RBAC Matrix (Full CRUD) */}
      {tab === "roles" && (
        <div className="grid grid-cols-1 gap-4 md:grid-cols-2 xl:grid-cols-3">
          {filteredRoles.map((r) => (
            <Card
              key={r.id}
              className="flex flex-col justify-between gap-4 p-4 transition-colors hover:border-primary/40"
            >
              <div className="space-y-2">
                <div className="flex items-start justify-between gap-2">
                  <div className="flex items-center gap-2">
                    <span className="flex h-9 w-9 shrink-0 items-center justify-center rounded-xl bg-accent text-primary">
                      {r.is_system ? (
                        <Lock className="h-4 w-4" />
                      ) : (
                        <Shield className="h-4 w-4" />
                      )}
                    </span>
                    <div>
                      <p className="font-heading text-sm font-bold text-foreground">
                        {r.name}
                      </p>
                      <p className="font-mono text-[11px] font-semibold text-primary">
                        {r.code}
                      </p>
                    </div>
                  </div>
                  <StatusBadge status={r.is_active ? "ACTIVE" : "INACTIVE"} />
                </div>

                <p className="line-clamp-2 text-xs text-muted-foreground">
                  {r.description || "Role kustom tanpa deskripsi tambahan."}
                </p>

                <div className="flex flex-wrap items-center gap-2 pt-1 text-[11px]">
                  <span className="rounded-full bg-secondary px-2.5 py-0.5 font-semibold text-foreground tabular-nums">
                    {r.permissions.length} izin
                  </span>
                  <span className="rounded-full bg-accent px-2.5 py-0.5 font-semibold text-primary tabular-nums">
                    {r.user_count ?? 0} pengguna
                  </span>
                  <span className="rounded-full border border-border px-2 py-0.5 text-[10px] font-medium text-muted-foreground">
                    {r.is_system ? "System" : "Custom"}
                  </span>
                </div>
              </div>

              <div className="flex items-center justify-end gap-2 border-t border-border pt-3">
                {canManageRbac && (
                  <>
                    <Button
                      variant="outline-teal"
                      size="sm"
                      onClick={() => openEditRole(r)}
                    >
                      <Pencil className="h-3.5 w-3.5" />
                      Atur Izin & Role
                    </Button>
                    {!r.is_system && (
                      <Button
                        variant="ghost"
                        size="icon"
                        className="h-8 w-8 text-status-overdue hover:bg-status-overdue-soft"
                        title="Hapus custom role"
                        onClick={() => setDeleteRoleTarget(r)}
                      >
                        <Trash2 className="h-4 w-4" />
                      </Button>
                    )}
                  </>
                )}
              </div>
            </Card>
          ))}
        </div>
      )}

      {tab === "delegations" && (
        <DataTable
          columns={delCols}
          data={filteredDelegations}
          loading={loading}
          emptyMessage="Belum ada delegasi approval Plt sementara."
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

      {/* Drawer: Tambah / Ubah Akses User (Permanen Ikut HRIS emp_mstr) */}
      <DrawerModal
        open={scopeOpen}
        onClose={() => setScopeOpen(false)}
        title={
          editingScopeId
            ? "Ubah Akses & Role Karyawan"
            : "Tambah Akses & Role Karyawan"
        }
        description="Akses berlaku permanen selama karyawan berstatus Aktif di HRIS (emp_mstr)."
        size="lg"
        footer={
          <>
            <Button variant="outline" onClick={() => setScopeOpen(false)}>
              Batal
            </Button>
            <Button
              variant="accent"
              form="scope-form"
              type="submit"
              disabled={saving}
            >
              {saving ? "Menyimpan..." : "Simpan Akses"}
            </Button>
          </>
        }
      >
        <form id="scope-form" onSubmit={handleSaveScope} className="space-y-4">
          <div className="rounded-xl border border-primary/20 bg-accent/60 p-3.5 text-xs text-foreground">
            <p className="font-semibold text-primary">
              Akses Otomatis Mengikuti Status HRIS (emp_mstr)
            </p>
            <p className="mt-0.5 text-muted-foreground">
              Tidak perlu mengatur masa berlaku manual. Selama karyawan aktif di HRIS, hak akses terus berlaku; saat karyawan resign/nonaktif, akses dicabut otomatis.
            </p>
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="sc-user">
              Pilih Karyawan HRIS ({employees.length} tersedia)
            </Label>
            <EmployeeSearchCombobox
              id="sc-user"
              employees={employees}
              value={scUser}
              onChange={setScUser}
              disabled={Boolean(editingScopeId)}
              assignedRolesByUserId={assignedRolesByUserId}
              placeholder="Cari nama, NIK, departemen, atau jabatan..."
            />
          </div>

          <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
            <div className="space-y-1.5">
              <Label htmlFor="sc-role">Role</Label>
              <Select
                id="sc-role"
                value={scRole}
                onChange={(e) => setScRole(e.target.value)}
              >
                {roleOptions.map((r) => (
                  <option key={r.code} value={r.code}>
                    {r.name} ({r.code}){r.isSystem ? "" : " · Custom"}
                  </option>
                ))}
              </Select>
              {selectedRoleMeta && (
                <p className="text-[11px] text-muted-foreground">
                  {selectedRoleMeta.permCount} permission bawaan
                  {selectedRoleMeta.description
                    ? ` · ${selectedRoleMeta.description}`
                    : ""}
                </p>
              )}
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="sc-type">Cakupan Data (Scope)</Label>
              <Select
                id="sc-type"
                value={scType}
                onChange={(e) =>
                  setScType(e.target.value as RbacUserScopeV2["scope_type"])
                }
              >
                <option value="ALL_TENANT">Seluruh Perusahaan (ALL_TENANT)</option>
                <option value="POOL">Per Pool (POOL)</option>
                <option value="DEPARTMENT">Per Departemen (DEPARTMENT)</option>
                <option value="OWNERSHIP">Kepemilikan Unit (OWNERSHIP)</option>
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
              <div className="flex flex-wrap gap-3 text-xs">
                {["OWNED", "RENTED"].map((ot) => (
                  <label
                    key={ot}
                    className="inline-flex cursor-pointer items-center gap-1.5"
                  >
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
                    <span>Batasi hanya unit {ot}</span>
                  </label>
                ))}
              </div>
            </div>
          )}

          {scType === "DEPARTMENT" && (
            <div className="space-y-1.5">
              <Label htmlFor="sc-dept">Departemen Target (Wajib)</Label>
              <Input
                id="sc-dept"
                list="hris-dept-options"
                placeholder="Pilih atau ketik nama departemen..."
                value={scDept}
                onChange={(e) => setScDept(e.target.value)}
                required
              />
              <datalist id="hris-dept-options">
                {departments.map((d) => (
                  <option key={d} value={d} />
                ))}
              </datalist>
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
                  <option value="OWNED">OWNED (Aset Perusahaan)</option>
                  <option value="RENTED">RENTED (Unit Sewa)</option>
                </Select>
              </div>
              {pools.length > 0 && (
                <div className="flex flex-wrap gap-3 text-xs">
                  {pools.map((p) => (
                    <label
                      key={p.id}
                      className="inline-flex cursor-pointer items-center gap-1.5"
                    >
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
              )}
            </div>
          )}

          {/* Collapsible Visual Permission Overrides */}
          <div className="overflow-hidden rounded-xl border border-border">
            <button
              type="button"
              onClick={() => setScAdvancedOpen((v) => !v)}
              className="flex w-full items-center justify-between bg-muted/60 px-3.5 py-2.5 text-left text-xs font-semibold text-foreground hover:bg-muted"
            >
              <span>
                Penyesuaian Permission Khusus (Opsional)
                {(scExtraPerms.length > 0 || scDeniedPerms.length > 0) && (
                  <span className="ml-2 font-mono text-[10px] text-primary">
                    +{scExtraPerms.length} / -{scDeniedPerms.length}
                  </span>
                )}
              </span>
              {scAdvancedOpen ? (
                <ChevronUp className="h-4 w-4 text-muted-foreground" />
              ) : (
                <ChevronDown className="h-4 w-4 text-muted-foreground" />
              )}
            </button>
            {scAdvancedOpen && (
              <div className="space-y-3 p-3.5">
                <div className="space-y-1.5">
                  <Label className="text-xs text-status-available">
                    Extra Allow (Tambahan di luar Role)
                  </Label>
                  <div className="flex flex-wrap gap-1.5">
                    {permissions.map((p) => {
                      const active = scExtraPerms.includes(p.code);
                      return (
                        <button
                          key={`allow-${p.code}`}
                          type="button"
                          onClick={() =>
                            togglePermChip(scExtraPerms, p.code, setScExtraPerms)
                          }
                          className={cn(
                            "rounded-full border px-2.5 py-0.5 font-mono text-[10px] font-semibold transition-colors",
                            active
                              ? "border-status-available bg-status-available-soft text-status-available"
                              : "border-border bg-card text-muted-foreground hover:border-status-available/50"
                          )}
                        >
                          {active ? "✓ " : "+ "}
                          {p.code}
                        </button>
                      );
                    })}
                  </div>
                </div>
                <div className="space-y-1.5">
                  <Label className="text-xs text-status-overdue">
                    Explicit Deny (Blokir meski ada di Role)
                  </Label>
                  <div className="flex flex-wrap gap-1.5">
                    {permissions.map((p) => {
                      const active = scDeniedPerms.includes(p.code);
                      return (
                        <button
                          key={`deny-${p.code}`}
                          type="button"
                          onClick={() =>
                            togglePermChip(
                              scDeniedPerms,
                              p.code,
                              setScDeniedPerms
                            )
                          }
                          className={cn(
                            "rounded-full border px-2.5 py-0.5 font-mono text-[10px] font-semibold transition-colors",
                            active
                              ? "border-status-overdue bg-status-overdue-soft text-status-overdue"
                              : "border-border bg-card text-muted-foreground hover:border-status-overdue/50"
                          )}
                        >
                          {active ? "✕ " : "− "}
                          {p.code}
                        </button>
                      );
                    })}
                  </div>
                </div>
              </div>
            )}
          </div>

          {/* Optional Initial / Reset Password inside Create & Edit Drawer */}
          <div className="space-y-3 rounded-xl border border-border bg-muted/50 p-3.5">
            <div className="flex items-center gap-2">
              <KeyRound className="h-4 w-4 text-primary" />
              <span className="text-xs font-semibold text-foreground">
                Password Login Akun (Opsional)
              </span>
            </div>
            <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
              <div className="space-y-1.5">
                <Label htmlFor="sc-password">
                  {editingScopeId ? "Password Baru" : "Password Awal"}
                </Label>
                <div className="relative">
                  <Input
                    id="sc-password"
                    type={scShowPassword ? "text" : "password"}
                    value={scPassword}
                    onChange={(e) => setScPassword(e.target.value)}
                    minLength={scPassword.length > 0 ? 8 : undefined}
                    autoComplete="new-password"
                    className="pr-9"
                    placeholder="Minimal 8 karakter"
                  />
                  <button
                    type="button"
                    onClick={() => setScShowPassword((v) => !v)}
                    className="absolute right-2.5 top-1/2 -translate-y-1/2 rounded p-1 text-muted-foreground hover:text-foreground"
                    aria-label="Tampilkan atau sembunyikan password"
                  >
                    {scShowPassword ? (
                      <EyeOff className="h-3.5 w-3.5" />
                    ) : (
                      <Eye className="h-3.5 w-3.5" />
                    )}
                  </button>
                </div>
              </div>
              <div className="space-y-1.5">
                <Label htmlFor="sc-password-confirm">Konfirmasi Password</Label>
                <Input
                  id="sc-password-confirm"
                  type={scShowPassword ? "text" : "password"}
                  value={scConfirmPassword}
                  onChange={(e) => setScConfirmPassword(e.target.value)}
                  autoComplete="new-password"
                  placeholder="Ulangi password"
                />
              </div>
            </div>
            <p className="text-[11px] leading-relaxed text-muted-foreground">
              {editingScopeId
                ? "Kosongkan jika tidak ingin mengubah password login saat ini."
                : "Kosongkan untuk memakai password awal standar (NIK karyawan atau poolstation123), atau isi minimal 8 karakter untuk langsung menetapkan password login."}
            </p>
          </div>

          <label className="inline-flex cursor-pointer items-center gap-2 text-xs font-medium text-foreground">
            <input
              type="checkbox"
              checked={scIsActive}
              onChange={(e) => setScIsActive(e.target.checked)}
              className="h-4 w-4 accent-primary"
            />
            Akses aktif
          </label>
        </form>
      </DrawerModal>

      {/* Drawer: Create / Edit Role & Permission Checklist */}
      <DrawerModal
        open={roleDrawerOpen}
        onClose={() => setRoleDrawerOpen(false)}
        title={
          editingRole
            ? `Atur Role & Permission — ${editingRole.code}`
            : "Buat Custom Role Baru"
        }
        description="Centang permission yang dimiliki role ini. Perubahan otomatis menaikkan perm_version seluruh pengguna terkait."
        size="lg"
        footer={
          <>
            <Button variant="outline" onClick={() => setRoleDrawerOpen(false)}>
              Batal
            </Button>
            <Button
              variant="accent"
              form="role-form"
              type="submit"
              disabled={saving}
            >
              {saving ? "Menyimpan..." : editingRole ? "Simpan Perubahan" : "Buat Role"}
            </Button>
          </>
        }
      >
        <form id="role-form" onSubmit={handleSaveRole} className="space-y-4">
          <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
            <div className="space-y-1.5">
              <Label htmlFor="role-code">Kode Role (Huruf Besar)</Label>
              <Input
                id="role-code"
                placeholder="Mis. FINANCE_AUDITOR"
                value={roleCode}
                disabled={Boolean(editingRole)}
                onChange={(e) =>
                  setRoleCode(e.target.value.toUpperCase().replace(/\s+/g, "_"))
                }
                className="font-mono text-xs"
                required
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="role-name">Nama Role</Label>
              <Input
                id="role-name"
                placeholder="Mis. Auditor Keuangan Armada"
                value={roleName}
                onChange={(e) => setRoleName(e.target.value)}
                required
              />
            </div>
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="role-desc">Deskripsi</Label>
            <Textarea
              id="role-desc"
              rows={2}
              placeholder="Jelaskan tanggung jawab utama role ini..."
              value={roleDesc}
              onChange={(e) => setRoleDesc(e.target.value)}
            />
          </div>

          {editingRole && !editingRole.is_system && (
            <label className="inline-flex cursor-pointer items-center gap-2 text-xs font-medium text-foreground">
              <input
                type="checkbox"
                checked={roleIsActive}
                onChange={(e) => setRoleIsActive(e.target.checked)}
                className="h-4 w-4 accent-primary"
              />
              Role aktif
            </label>
          )}

          <div className="space-y-2.5 border-t border-border pt-3">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <Label className="text-sm font-bold text-foreground">
                Matriks Permission ({rolePerms.length} dipilih)
              </Label>
              <div className="relative w-56">
                <Search className="pointer-events-none absolute left-2.5 top-1/2 h-3.5 w-3.5 -translate-y-1/2 text-muted-foreground" />
                <Input
                  value={rolePermSearch}
                  onChange={(e) => setRolePermSearch(e.target.value)}
                  placeholder="Cari permission..."
                  className="h-8 pl-8 text-xs"
                />
              </div>
            </div>

            <div className="max-h-96 space-y-3 overflow-y-auto pr-1">
              {groupedPermissions.map(([mod, items]) => {
                const modCodes = items.map((i) => i.code);
                const allChecked = modCodes.every((c) => rolePerms.includes(c));
                return (
                  <div
                    key={mod}
                    className="rounded-xl border border-border bg-muted/30 p-3"
                  >
                    <div className="mb-2 flex items-center justify-between">
                      <span className="text-xs font-bold text-foreground">
                        {PERMISSION_MODULE_LABELS[mod] ?? mod.toUpperCase()}
                      </span>
                      <button
                        type="button"
                        onClick={() => {
                          if (allChecked) {
                            setRolePerms((prev) =>
                              prev.filter((c) => !modCodes.includes(c))
                            );
                          } else {
                            setRolePerms((prev) =>
                              Array.from(new Set([...prev, ...modCodes]))
                            );
                          }
                        }}
                        className="text-[11px] font-semibold text-primary hover:underline"
                      >
                        {allChecked ? "Kosongkan" : "Pilih Semua"}
                      </button>
                    </div>
                    <div className="grid grid-cols-1 gap-1.5 sm:grid-cols-2">
                      {items.map((p) => {
                        const checked = rolePerms.includes(p.code);
                        return (
                          <label
                            key={p.code}
                            className={cn(
                              "flex cursor-pointer items-start gap-2 rounded-lg border px-2.5 py-2 text-xs transition-colors",
                              checked
                                ? "border-primary/40 bg-accent/60"
                                : "border-border bg-card hover:bg-muted/50"
                            )}
                          >
                            <input
                              type="checkbox"
                              checked={checked}
                              onChange={() =>
                                togglePermChip(rolePerms, p.code, setRolePerms)
                              }
                              className="mt-0.5 h-3.5 w-3.5 accent-primary"
                            />
                            <div className="min-w-0">
                              <p className="font-mono text-[11px] font-semibold text-foreground">
                                {p.code}
                                {p.is_sensitive && (
                                  <span className="ml-1 rounded bg-status-overdue-soft px-1 py-0.5 font-sans text-[9px] font-semibold text-status-overdue">
                                    Sensitif
                                  </span>
                                )}
                              </p>
                              <p className="text-[10px] text-muted-foreground">
                                {p.label}
                              </p>
                            </div>
                          </label>
                        );
                      })}
                    </div>
                  </div>
                );
              })}
            </div>
          </div>
        </form>
      </DrawerModal>

      {/* Delegation Drawer (Temporary Plt ONLY) */}
      <DrawerModal
        open={delOpen}
        onClose={() => setDelOpen(false)}
        title="Buat Delegasi Approval Sementara (Plt)"
        description="Khusus pelimpahan wewenang berbatas waktu saat atasan cuti atau dinas luar."
        size="md"
        footer={
          <>
            <Button variant="outline" onClick={() => setDelOpen(false)}>
              Batal
            </Button>
            <Button
              variant="accent"
              form="del-form"
              type="submit"
              disabled={saving}
            >
              {saving ? "Menyimpan..." : "Simpan Delegasi"}
            </Button>
          </>
        }
      >
        <form id="del-form" onSubmit={handleSaveDelegation} className="space-y-4">
          <div className="space-y-1.5">
            <Label htmlFor="del-from-user">Pemberi Wewenang</Label>
            <EmployeeSearchCombobox
              id="del-from-user"
              employees={employees}
              value={delegator}
              onChange={setDelegator}
              placeholder="Pilih pejabat pemberi wewenang..."
            />
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="del-to-user">Pejabat Pengganti (Plt)</Label>
            <EmployeeSearchCombobox
              id="del-to-user"
              employees={employees}
              value={delegate}
              onChange={setDelegate}
              excludeIds={delegator ? [delegator] : undefined}
              placeholder="Pilih pejabat pengganti..."
            />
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
            <Label>Aksi yang Didelegasikan (1-Hop)</Label>
            <div className="space-y-1.5">
              {DELEGATION_ACTION_OPTIONS.map((opt) => (
                <label
                  key={opt.code}
                  className="flex cursor-pointer items-center justify-between gap-2 text-xs"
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
        description="Token read-only terikat wajib ke 1 pool; hanya ditampilkan 1 kali saat dibuat."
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
              <Label htmlFor="kk-exp">Masa Berlaku Token s.d.</Label>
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

      {/* Confirm Delete User Scope */}
      <ConfirmDialog
        open={Boolean(deleteScopeTarget)}
        onClose={() => setDeleteScopeTarget(null)}
        onConfirm={handleConfirmDeleteScope}
        loading={saving}
        title="Hapus Akses Pengguna?"
        description={`Cabut role ${deleteScopeTarget?.role_code ?? ""} dari ${
          deleteScopeTarget
            ? empMap.get(deleteScopeTarget.user_id) ?? "karyawan ini"
            : ""
        }? Perubahan langsung berlaku di sistem.`}
        confirmLabel="Hapus Akses"
        destructive
      />

      {/* Confirm Delete Custom Role */}
      <ConfirmDialog
        open={Boolean(deleteRoleTarget)}
        onClose={() => setDeleteRoleTarget(null)}
        onConfirm={handleConfirmDeleteRole}
        loading={saving}
        title="Hapus Custom Role?"
        description={`Hapus role ${deleteRoleTarget?.code ?? ""} (${
          deleteRoleTarget?.name ?? ""
        })? Role hanya dapat dihapus bila tidak sedang digunakan oleh pengguna aktif.`}
        confirmLabel="Hapus Role"
        destructive
      />

      {/* Confirm Revoke Delegation / Session / Kiosk */}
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

      {/* Admin Set / Reset User Password */}
      <ConfirmDialog
        open={Boolean(pwTarget)}
        onClose={() => setPwTarget(null)}
        onConfirm={async () => {
          if (!pwTarget || adminNewPw.trim().length < 8) {
            setErrorMsg("Password baru minimal 8 karakter.");
            return;
          }
          setSaving(true);
          setErrorMsg(null);
          try {
            await adminSetUserPassword(pwTarget.userId, adminNewPw.trim());
            flashSuccess(`Password untuk ${pwTarget.name} berhasil diatur.`);
            setPwTarget(null);
            setAdminNewPw("");
            await loadData();
          } catch (err) {
            setErrorMsg(formatErr(err, "Gagal mengatur password pengguna."));
          } finally {
            setSaving(false);
          }
        }}
        loading={saving}
        title={`Atur Password — ${pwTarget?.name ?? ""}`}
        description="Masukkan password baru minimal 8 karakter. Aksi ini tercatat di audit log."
        confirmLabel="Simpan Password"
      >
        <div className="space-y-1.5">
          <Label htmlFor="admin-new-pw">Password Baru</Label>
          <Input
            id="admin-new-pw"
            type="password"
            placeholder="Minimal 8 karakter"
            value={adminNewPw}
            onChange={(e) => setAdminNewPw(e.target.value)}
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
