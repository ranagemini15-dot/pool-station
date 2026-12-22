"use client";

import * as React from "react";
import type { ColumnDef } from "@tanstack/react-table";
import { AlertCircle, Copy, KeyRound, Plus, RefreshCw, ShieldOff, Trash2 } from "lucide-react";
import {
  ApiClientError,
  createApprovalDelegation,
  createKioskToken,
  createUserScope,
  deleteUserScope,
  getApprovalDelegations,
  getEmployees,
  getKioskTokens,
  getPools,
  getSessions,
  revokeApprovalDelegation,
  revokeKioskToken,
  revokeSession,
} from "@/lib/api";
import type {
  ApprovalDelegation,
  Employee,
  Pool,
  UserRole,
  UserScope,
  UserSession,
} from "@/lib/types";
import { formatDateTimeID, toLocalDateTimeInputValue, toRFC3339WithOffset } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { ConfirmDialog } from "@/components/ui/ConfirmDialog";
import { DataTable } from "@/components/ui/DataTable";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { Textarea } from "@/components/ui/textarea";
import { RouteGuard, useRole } from "@/components/domain/RoleContext";
import { getUserScopes } from "@/lib/api";

function UsersSettingsContent() {
  const { can } = useRole();
  const canManage = can("action:manage_users");

  const [tab, setTab] = React.useState<"scopes" | "delegations" | "sessions">("scopes");
  const [employees, setEmployees] = React.useState<Employee[]>([]);
  const [pools, setPools] = React.useState<Pool[]>([]);
  const [scopes, setScopes] = React.useState<UserScope[]>([]);
  const [delegations, setDelegations] = React.useState<ApprovalDelegation[]>([]);
  const [sessions, setSessions] = React.useState<UserSession[]>([]);
  const [kiosks, setKiosks] = React.useState<UserSession[]>([]);
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  // Scope modal
  const [scopeOpen, setScopeOpen] = React.useState(false);
  const [scUser, setScUser] = React.useState("");
  const [scRole, setScRole] = React.useState<UserRole>("ADMIN_GA");
  const [scType, setScType] = React.useState<UserScope["scope_type"]>("POOL");
  const [scPool, setScPool] = React.useState("");
  const [scDept, setScDept] = React.useState("");
  const [scPerms, setScPerms] = React.useState("booking:approve,fleet:read");

  // Delegation modal
  const [delOpen, setDelOpen] = React.useState(false);
  const [delegator, setDelegator] = React.useState("");
  const [delegate, setDelegate] = React.useState("");
  const [delFrom, setDelFrom] = React.useState("");
  const [delUntil, setDelUntil] = React.useState("");
  const [delReason, setDelReason] = React.useState("");

  // Kiosk modal
  const [kioskOpen, setKioskOpen] = React.useState(false);
  const [kioskName, setKioskName] = React.useState("");
  const [kioskPool, setKioskPool] = React.useState("");
  const [kioskExp, setKioskExp] = React.useState("");
  const [plainKioskToken, setPlainKioskToken] = React.useState<string | null>(null);

  // Revoke confirm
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
      const [empRes, poolList, scList, delList, sessList, kList] = await Promise.all([
        getEmployees({ limit: 100 }).catch(() => ({ items: [] })),
        getPools().catch(() => []),
        getUserScopes().catch(() => []),
        getApprovalDelegations(false).catch(() => []),
        getSessions(false).catch(() => []),
        getKioskTokens().catch(() => []),
      ]);
      setEmployees(empRes.items);
      setPools(poolList);
      setScopes(scList);
      setDelegations(delList);
      setSessions(sessList);
      setKiosks(kList);
      if (empRes.items.length > 0) {
        if (!scUser) setScUser(empRes.items[0].id);
        if (!delegator) setDelegator(empRes.items[0].id);
        if (!delegate && empRes.items.length > 1) setDelegate(empRes.items[1].id);
      }
      if (poolList.length > 0 && !kioskPool) setKioskPool(poolList[0].id);
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? err.message : "Gagal memuat data RBAC 3D & sesi.");
    } finally {
      setLoading(false);
    }
  }, [scUser, delegator, delegate, kioskPool]);

  React.useEffect(() => {
    loadData();
    const now = new Date();
    const nextWeek = new Date(now.getTime() + 7 * 86400000);
    const nextYear = new Date(now.getTime() + 365 * 86400000);
    setDelFrom(toLocalDateTimeInputValue(now));
    setDelUntil(toLocalDateTimeInputValue(nextWeek));
    setKioskExp(toLocalDateTimeInputValue(nextYear));
  }, [loadData]);

  const empMap = React.useMemo(() => new Map(employees.map((e) => [e.id, e.full_name])), [employees]);
  const poolMap = React.useMemo(() => new Map(pools.map((p) => [p.id, p.code])), [pools]);

  const handleSaveScope = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaving(true);
    setErrorMsg(null);
    try {
      await createUserScope({
        user_id: scUser,
        role_code: scRole,
        scope_type: scType,
        pool_id: scType === "POOL" && scPool ? scPool : null,
        department_code: scType === "DEPARTMENT" && scDept ? scDept : null,
        permissions_json: scPerms.split(",").map((s) => s.trim()).filter(Boolean),
      });
      setScopeOpen(false);
      await loadData();
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? `[${err.code}] ${err.message}` : "Gagal menyimpan scope.");
    } finally {
      setSaving(false);
    }
  };

  const handleSaveDelegation = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaving(true);
    setErrorMsg(null);
    try {
      await createApprovalDelegation({
        delegator_user_id: delegator,
        delegate_user_id: delegate,
        valid_from: toRFC3339WithOffset(delFrom),
        valid_until: toRFC3339WithOffset(delUntil),
        reason: delReason.trim(),
      });
      setDelOpen(false);
      setDelReason("");
      await loadData();
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? `[${err.code}] ${err.message}` : "Gagal membuat delegasi.");
    } finally {
      setSaving(false);
    }
  };

  const handleCreateKiosk = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaving(true);
    setErrorMsg(null);
    try {
      const res = await createKioskToken({
        device_name: kioskName.trim(),
        pool_id: kioskPool,
        expires_at: toRFC3339WithOffset(kioskExp),
      });
      setPlainKioskToken(res.kiosk_token);
      setKioskName("");
      await loadData();
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? `[${err.code}] ${err.message}` : "Gagal menerbitkan Kiosk Token.");
    } finally {
      setSaving(false);
    }
  };

  const handleRevoke = async () => {
    if (!revokeTarget || !revokeReason.trim()) return;
    setSaving(true);
    try {
      if (revokeTarget.kind === "session") {
        await revokeSession(revokeTarget.id, revokeReason.trim());
      } else if (revokeTarget.kind === "kiosk") {
        await revokeKioskToken(revokeTarget.id, revokeReason.trim());
      } else {
        await revokeApprovalDelegation(revokeTarget.id, revokeReason.trim());
      }
      setRevokeTarget(null);
      setRevokeReason("");
      await loadData();
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? err.message : "Gagal melakukan revoke.");
    } finally {
      setSaving(false);
    }
  };

  const scopeCols = React.useMemo<ColumnDef<UserScope, unknown>[]>(
    () => [
      { id: "user", header: "Pengguna (emp_user)", cell: ({ row }) => <span className="font-medium">{empMap.get(row.original.user_id) ?? row.original.user_id.slice(0, 8)}</span> },
      { accessorKey: "role_code", header: "Role", cell: ({ row }) => <span className="font-mono text-xs font-semibold">{row.original.role_code}</span> },
      {
        accessorKey: "scope_type",
        header: "Record Set Scope",
        cell: ({ row }) => (
          <div className="flex items-center gap-1.5">
            <StatusBadge status={row.original.scope_type} showDot={false} />
            <span className="font-mono text-xs text-muted-foreground">
              {row.original.pool_id ? poolMap.get(row.original.pool_id) ?? "" : row.original.department_code || row.original.ownership_type || ""}
            </span>
          </div>
        ),
      },
      {
        id: "perms",
        header: "Permissions",
        cell: ({ row }) => (
          <span className="font-mono text-[11px] text-muted-foreground">
            {row.original.permissions_json.join(", ") || "-"}
          </span>
        ),
      },
      {
        id: "actions",
        header: "",
        enableSorting: false,
        cell: ({ row }) =>
          canManage ? (
            <Button
              variant="ghost"
              size="icon"
              className="h-7 w-7"
              onClick={async () => {
                await deleteUserScope(row.original.id);
                await loadData();
              }}
            >
              <Trash2 className="h-3.5 w-3.5 text-status-overdue" />
            </Button>
          ) : null,
      },
    ],
    [empMap, poolMap, canManage, loadData]
  );

  const delCols = React.useMemo<ColumnDef<ApprovalDelegation, unknown>[]>(
    () => [
      { id: "pair", header: "Pemberi → Penerima (Plt)", cell: ({ row }) => <span className="text-xs font-medium">{empMap.get(row.original.delegator_user_id) ?? "-"} → <strong>{empMap.get(row.original.delegate_user_id) ?? "-"}</strong></span> },
      { id: "range", header: "Masa Berlaku", cell: ({ row }) => <span className="font-mono text-xs tabular-nums">{formatDateTimeID(row.original.valid_from)} s.d. {formatDateTimeID(row.original.valid_until)}</span> },
      { accessorKey: "reason", header: "Alasan", cell: ({ row }) => <span className="text-xs text-muted-foreground">{row.original.reason}</span> },
      { accessorKey: "is_active", header: "Status", cell: ({ row }) => <StatusBadge status={row.original.is_active ? "ACTIVE" : "REVOKED"} /> },
      {
        id: "act",
        header: "",
        cell: ({ row }) =>
          canManage && row.original.is_active ? (
            <Button size="sm" variant="outline" onClick={() => { setRevokeReason(""); setRevokeTarget({ kind: "delegation", id: row.original.id, label: "delegasi approval" }); }}>
              Revoke
            </Button>
          ) : null,
      },
    ],
    [empMap, canManage]
  );

  const sessCols = React.useMemo<ColumnDef<UserSession, unknown>[]>(
    () => [
      { accessorKey: "session_type", header: "Tipe", cell: ({ row }) => <StatusBadge status={row.original.session_type} showDot={false} /> },
      { accessorKey: "device_name", header: "Perangkat", cell: ({ row }) => <div><p className="text-xs font-semibold">{row.original.device_name}</p><p className="font-mono text-[10px] text-muted-foreground tabular-nums">IP: {row.original.ip_address || "-"}</p></div> },
      { id: "owner", header: "Pemilik / Pool", cell: ({ row }) => <span className="text-xs">{row.original.user_id ? empMap.get(row.original.user_id) ?? "-" : poolMap.get(row.original.pool_id ?? "") ?? "Kiosk Pool"}</span> },
      { accessorKey: "expires_at", header: "Kedaluwarsa", cell: ({ row }) => <span className="font-mono text-[11px] tabular-nums">{formatDateTimeID(row.original.expires_at)}</span> },
      { id: "status", header: "Status", cell: ({ row }) => <StatusBadge status={row.original.revoked_at ? "REVOKED" : "ACTIVE"} /> },
      {
        id: "act",
        header: "",
        cell: ({ row }) =>
          canManage && !row.original.revoked_at ? (
            <Button size="sm" variant="destructive" onClick={() => { setRevokeReason(""); setRevokeTarget({ kind: row.original.session_type === "KIOSK_DEVICE" ? "kiosk" : "session", id: row.original.id, label: row.original.device_name }); }}>
              <ShieldOff className="h-3.5 w-3.5" />
              Revoke
            </Button>
          ) : null,
      },
    ],
    [empMap, poolMap, canManage]
  );

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-xl font-semibold text-foreground">
            User Access, Record Set Scopes & Kiosk Tokens
          </h1>
          <p className="text-sm text-muted-foreground">
            Manajemen RBAC 3 Dimensi tertaut ke emp_user, delegasi Plt, dan perangkat pos security.
          </p>
        </div>
        <Button variant="outline" size="sm" onClick={loadData} disabled={loading}>
          <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
          Muat Ulang
        </Button>
      </div>

      <div className="flex flex-wrap items-center justify-between gap-2 border-b border-border pb-2">
        <div className="flex gap-1.5">
          <Button size="sm" variant={tab === "scopes" ? "default" : "ghost"} onClick={() => setTab("scopes")}>Daftar Pengguna & Scopes ({scopes.length})</Button>
          <Button size="sm" variant={tab === "delegations" ? "default" : "ghost"} onClick={() => setTab("delegations")}>Delegasi Approval Plt ({delegations.length})</Button>
          <Button size="sm" variant={tab === "sessions" ? "default" : "ghost"} onClick={() => setTab("sessions")}>Sesi & Token Kiosk ({sessions.length + kiosks.length})</Button>
        </div>
        {canManage && tab === "scopes" && <Button size="sm" variant="accent" onClick={() => setScopeOpen(true)}><Plus className="h-3.5 w-3.5" />Tautkan User & Scope</Button>}
        {canManage && tab === "delegations" && <Button size="sm" variant="accent" onClick={() => setDelOpen(true)}><Plus className="h-3.5 w-3.5" />Buat Delegasi Plt</Button>}
        {canManage && tab === "sessions" && <Button size="sm" variant="accent" onClick={() => { setPlainKioskToken(null); setKioskOpen(true); }}><KeyRound className="h-3.5 w-3.5" />Generate Kiosk Token</Button>}
      </div>

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-md border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      {tab === "scopes" && <DataTable columns={scopeCols} data={scopes} loading={loading} emptyMessage="Belum ada Record Set Scope dikonfigurasi." />}
      {tab === "delegations" && <DataTable columns={delCols} data={delegations} loading={loading} emptyMessage="Belum ada delegasi approval Plt." />}
      {tab === "sessions" && (
        <DataTable
          columns={sessCols}
          data={[...kiosks, ...sessions.filter((s) => s.session_type !== "KIOSK_DEVICE")]}
          loading={loading}
          emptyMessage="Belum ada sesi aktif atau perangkat kiosk terdaftar."
        />
      )}

      {/* Scope Drawer */}
      <DrawerModal open={scopeOpen} onClose={() => setScopeOpen(false)} title="Tautkan Pengguna & Record Set Scope" size="md" footer={<><Button variant="outline" onClick={() => setScopeOpen(false)}>Batal</Button><Button variant="accent" form="scope-form" type="submit" disabled={saving}>Simpan</Button></>}>
        <form id="scope-form" onSubmit={handleSaveScope} className="space-y-4">
          <div className="space-y-1.5"><Label>Karyawan (emp_user)</Label><Select value={scUser} onChange={(e) => setScUser(e.target.value)}>{employees.map((e) => <option key={e.id} value={e.id}>{e.employee_id} — {e.full_name}</option>)}</Select></div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5"><Label>Role</Label><Select value={scRole} onChange={(e) => setScRole(e.target.value as UserRole)}><option value="SUPER_ADMIN">SUPER_ADMIN</option><option value="ADMIN_GA">ADMIN_GA</option><option value="APPROVER">APPROVER</option><option value="SECURITY">SECURITY</option><option value="DRIVER">DRIVER</option><option value="USER">USER</option></Select></div>
            <div className="space-y-1.5"><Label>Scope Type</Label><Select value={scType} onChange={(e) => setScType(e.target.value as UserScope["scope_type"])}><option value="ALL_TENANT">ALL_TENANT</option><option value="POOL">POOL</option><option value="DEPARTMENT">DEPARTMENT</option><option value="OWNERSHIP">OWNERSHIP</option></Select></div>
          </div>
          {scType === "POOL" && <div className="space-y-1.5"><Label>Pool</Label><Select value={scPool} onChange={(e) => setScPool(e.target.value)}><option value="">-- Pilih Pool --</option>{pools.map((p) => <option key={p.id} value={p.id}>{p.code} — {p.name}</option>)}</Select></div>}
          {scType === "DEPARTMENT" && <div className="space-y-1.5"><Label>Kode Departemen</Label><Input value={scDept} onChange={(e) => setScDept(e.target.value)} /></div>}
          <div className="space-y-1.5"><Label>Permissions (pisahkan koma)</Label><Input value={scPerms} onChange={(e) => setScPerms(e.target.value)} className="font-mono text-xs" /></div>
        </form>
      </DrawerModal>

      {/* Delegation Drawer */}
      <DrawerModal open={delOpen} onClose={() => setDelOpen(false)} title="Buat Delegasi Approval (Plt/Acting)" size="md" footer={<><Button variant="outline" onClick={() => setDelOpen(false)}>Batal</Button><Button variant="accent" form="del-form" type="submit" disabled={saving}>Simpan</Button></>}>
        <form id="del-form" onSubmit={handleSaveDelegation} className="space-y-4">
          <div className="space-y-1.5"><Label>Pemberi Wewenang</Label><Select value={delegator} onChange={(e) => setDelegator(e.target.value)}>{employees.map((e) => <option key={e.id} value={e.id}>{e.full_name}</option>)}</Select></div>
          <div className="space-y-1.5"><Label>Pejabat Pengganti (Plt)</Label><Select value={delegate} onChange={(e) => setDelegate(e.target.value)}>{employees.map((e) => <option key={e.id} value={e.id}>{e.full_name}</option>)}</Select></div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5"><Label>Berlaku Dari</Label><Input type="datetime-local" value={delFrom} onChange={(e) => setDelFrom(e.target.value)} required /></div>
            <div className="space-y-1.5"><Label>Sampai</Label><Input type="datetime-local" value={delUntil} onChange={(e) => setDelUntil(e.target.value)} required /></div>
          </div>
          <div className="space-y-1.5"><Label>Alasan Delegasi</Label><Textarea value={delReason} onChange={(e) => setDelReason(e.target.value)} required /></div>
        </form>
      </DrawerModal>

      {/* Kiosk Token Drawer */}
      <DrawerModal open={kioskOpen} onClose={() => setKioskOpen(false)} title="Generate Kiosk Device Token" description="Token read-only terpisah dari akun admin; hanya ditampilkan 1 kali saat dibuat." size="md" footer={<Button variant="outline" onClick={() => setKioskOpen(false)}>Tutup</Button>}>
        {plainKioskToken ? (
          <Card className="space-y-3 border-status-available/40 bg-status-available-soft p-4">
            <p className="text-xs font-semibold text-status-available">Salin Token Sekarang — Tidak Akan Tampil Lagi</p>
            <div className="flex items-center gap-2">
              <Input readOnly value={plainKioskToken} className="font-mono text-xs bg-card" />
              <Button size="sm" variant="secondary" onClick={() => navigator.clipboard.writeText(plainKioskToken)}>
                <Copy className="h-3.5 w-3.5" />
                Copy
              </Button>
            </div>
          </Card>
        ) : (
          <form onSubmit={handleCreateKiosk} className="space-y-4">
            <div className="space-y-1.5"><Label>Nama Perangkat Monitor</Label><Input placeholder="TV Pos Security Gerbang Utama" value={kioskName} onChange={(e) => setKioskName(e.target.value)} required /></div>
            <div className="space-y-1.5"><Label>Terikat Pool</Label><Select value={kioskPool} onChange={(e) => setKioskPool(e.target.value)}>{pools.map((p) => <option key={p.id} value={p.id}>{p.code} — {p.name}</option>)}</Select></div>
            <div className="space-y-1.5"><Label>Masa Berlaku s.d.</Label><Input type="datetime-local" value={kioskExp} onChange={(e) => setKioskExp(e.target.value)} required /></div>
            <Button type="submit" variant="accent" className="w-full" disabled={saving}>Terbitkan Token Kiosk</Button>
          </form>
        )}
      </DrawerModal>

      <ConfirmDialog open={Boolean(revokeTarget)} onClose={() => setRevokeTarget(null)} onConfirm={handleRevoke} loading={saving} title="Konfirmasi Revoke" description={`Cabut akses untuk ${revokeTarget?.label}?`} confirmLabel="Revoke" destructive>
        <div className="space-y-1.5"><Label>Alasan Revoke (Wajib)</Label><Textarea value={revokeReason} onChange={(e) => setRevokeReason(e.target.value)} required /></div>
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
