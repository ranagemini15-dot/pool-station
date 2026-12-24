"use client";

import * as React from "react";
import {
  AlertCircle,
  Check,
  Lock,
  Minus,
  Pencil,
  Plus,
  RefreshCw,
  Shield,
  ShieldCheck,
} from "lucide-react";
import { DEFAULT_TENANT_ID, DEV_PERSONAS } from "@/lib/api";
import {
  ALL_ROLES,
  CANONICAL_PERMISSION_CODES,
  PERMISSION_MODULE_LABELS,
  RBAC_MATRIX,
  ROLE_LABELS,
} from "@/lib/rbac";
import {
  createRbacRole,
  listRbacPermissions,
  listRbacRoles,
  RbacApiError,
  replaceRbacRolePermissions,
  updateRbacRole,
  type RbacPermissionItem,
  type RbacRole,
} from "@/lib/rbac-api";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { Textarea } from "@/components/ui/textarea";
import {
  EntityHeroBanner,
  type EntityStackedAction,
} from "@/components/domain/EntityHeroBanner";
import { useRole } from "@/components/domain/RoleContext";

export default function RbacSettingsPage() {
  const {
    persona,
    role,
    roles: activeRoles,
    permVersion,
    effectivePermissions,
    deniedPermissions,
    authSource,
    can,
    switchPersona,
    refreshAuthMe,
  } = useRole();

  const canManageRbac = can("action:manage_rbac");

  const [tab, setTab] = React.useState<"live" | "reference">("live");
  const [dbRoles, setDbRoles] = React.useState<RbacRole[]>([]);
  const [dbPermissions, setDbPermissions] = React.useState<RbacPermissionItem[]>(
    []
  );
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  // Create custom role drawer
  const [createOpen, setCreateOpen] = React.useState(false);
  const [newCode, setNewCode] = React.useState("");
  const [newName, setNewName] = React.useState("");
  const [newDesc, setNewDesc] = React.useState("");
  const [newPerms, setNewPerms] = React.useState<string[]>([
    "dashboard:view",
    "board:view",
  ]);

  // Edit role permissions drawer
  const [editRole, setEditRole] = React.useState<RbacRole | null>(null);
  const [editPerms, setEditPerms] = React.useState<string[]>([]);
  const [saving, setSaving] = React.useState(false);

  const loadCatalog = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    const [rRes, pRes] = await Promise.allSettled([
      listRbacRoles(),
      listRbacPermissions(),
    ]);

    if (rRes.status === "fulfilled") {
      setDbRoles(rRes.value);
    } else {
      setDbRoles([]);
      setErrorMsg(
        rRes.reason instanceof RbacApiError
          ? `[${rRes.reason.code}] ${rRes.reason.message}`
          : "Katalog live RBAC belum tersedia (menampilkan referensi statis)."
      );
    }

    if (pRes.status === "fulfilled") {
      setDbPermissions(pRes.value);
    } else {
      setDbPermissions([]);
    }
    setLoading(false);
  }, []);

  React.useEffect(() => {
    loadCatalog();
  }, [loadCatalog]);

  const groupedPermissions = React.useMemo(() => {
    const groups = new Map<string, RbacPermissionItem[]>();
    for (const p of dbPermissions) {
      const list = groups.get(p.module) ?? [];
      list.push(p);
      groups.set(p.module, list);
    }
    return Array.from(groups.entries());
  }, [dbPermissions]);

  const toggleInList = (
    list: string[],
    code: string,
    setter: React.Dispatch<React.SetStateAction<string[]>>
  ) => {
    setter(list.includes(code) ? list.filter((c) => c !== code) : [...list, code]);
  };

  const handleCreateRole = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaving(true);
    setErrorMsg(null);
    try {
      await createRbacRole({
        code: newCode.trim().toUpperCase(),
        name: newName.trim(),
        description: newDesc.trim() || undefined,
        permissions: newPerms,
      });
      setCreateOpen(false);
      setNewCode("");
      setNewName("");
      setNewDesc("");
      setNewPerms(["dashboard:view", "board:view"]);
      await loadCatalog();
      refreshAuthMe();
    } catch (err) {
      setErrorMsg(
        err instanceof RbacApiError
          ? `[${err.code}] ${err.message}`
          : "Gagal membuat custom role."
      );
    } finally {
      setSaving(false);
    }
  };

  const handleSaveRolePerms = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!editRole) return;
    setSaving(true);
    setErrorMsg(null);
    try {
      await replaceRbacRolePermissions(editRole.id, editPerms);
      setEditRole(null);
      await loadCatalog();
      refreshAuthMe();
    } catch (err) {
      setErrorMsg(
        err instanceof RbacApiError
          ? `[${err.code}] ${err.message}`
          : "Gagal menyimpan permission role."
      );
    } finally {
      setSaving(false);
    }
  };

  const handleToggleRoleActive = async (target: RbacRole) => {
    if (target.is_system) return;
    setErrorMsg(null);
    try {
      await updateRbacRole(target.id, { is_active: !target.is_active });
      await loadCatalog();
      refreshAuthMe();
    } catch (err) {
      setErrorMsg(
        err instanceof RbacApiError
          ? `[${err.code}] ${err.message}`
          : "Gagal mengubah status role."
      );
    }
  };

  const stackedActions: EntityStackedAction[] = [
    ...(canManageRbac
      ? [
          {
            label: "Buat Custom Role",
            icon: <Plus className="h-4 w-4" />,
            variant: "primary" as const,
            onClick: () => setCreateOpen(true),
          },
        ]
      : []),
    {
      label: loading ? "Memuat Katalog..." : "Muat Ulang Matriks",
      icon: <RefreshCw className={`h-4 w-4 ${loading ? "animate-spin" : ""}`} />,
      variant: "outline",
      disabled: loading,
      onClick: () => {
        loadCatalog();
        refreshAuthMe();
      },
    },
  ];

  return (
    <div className="space-y-5">
      <EntityHeroBanner
        title="Matriks Hak Akses (RBAC 3.5D)"
        subtitle="Katalog permission kanonik DB (sys_permissions), system & custom roles (sys_roles), serta pemetaan izin langsung."
        status={authSource === "backend" ? "ACTIVE" : "DUE_SOON"}
        stackedActions={stackedActions}
        tabs={[
          { key: "live", label: "Matriks Live DB", count: dbRoles.length },
          { key: "reference", label: "Referensi UI (rbac.ts)", count: RBAC_MATRIX.length },
        ]}
        activeTab={tab}
        onTabChange={(k) => setTab(k as "live" | "reference")}
        summaryCards={
          <>
            <div className="rounded-xl border border-border bg-card p-4 shadow-card-overlap">
              <p className="font-heading text-xs font-semibold text-muted-foreground">
                Sesi & Versi Izin Aktif
              </p>
              <p className="mt-1 font-heading text-lg font-bold text-foreground">
                {persona.label}
              </p>
              <p className="mt-1 text-xs text-muted-foreground tabular-nums">
                Roles: <strong className="text-primary">{activeRoles.join(", ")}</strong> ·{" "}
                perm_version: <strong>v{permVersion}</strong>
              </p>
              <p className="mt-1 text-[11px] text-muted-subtle tabular-nums">
                {effectivePermissions !== null
                  ? `${effectivePermissions.length} izin efektif (${deniedPermissions.length} explicit deny)`
                  : "Menggunakan matriks statis fallback"}
              </p>
            </div>
            <div className="rounded-xl border border-border bg-card p-4 shadow-card-overlap">
              <p className="font-heading text-xs font-semibold text-muted-foreground">
                Katalog Permission Kanonik
              </p>
              <p className="mt-1 font-heading text-lg font-bold text-primary tabular-nums">
                {dbPermissions.length} Permissions · {dbRoles.length} Roles
              </p>
              <p className="mt-1 text-xs text-muted-foreground tabular-nums">
                {dbPermissions.filter((p) => p.is_sensitive).length} izin sensitif ·{" "}
                {dbRoles.filter((r) => !r.is_system).length} custom role
              </p>
            </div>
          </>
        }
      />

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-xl border border-status-due-soon/40 bg-status-due-soon-soft px-4 py-3 text-xs text-foreground">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0 text-status-due-soon" />
          <span>{errorMsg}</span>
        </div>
      )}

      {tab === "live" && (
        <div className="space-y-4">
          {dbRoles.length > 0 && (
            <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-3">
              {dbRoles.map((dr) => (
                <Card key={dr.id} className="p-4 space-y-2.5 transition-shadow hover:shadow-row-hover">
                  <div className="flex items-start justify-between gap-2">
                    <div className="min-w-0">
                      <div className="flex items-center gap-1.5">
                        {dr.is_system ? (
                          <Lock className="h-3.5 w-3.5 text-primary shrink-0" />
                        ) : (
                          <ShieldCheck className="h-3.5 w-3.5 text-status-booked shrink-0" />
                        )}
                        <span className="font-mono text-xs font-bold text-primary truncate">
                          {dr.code}
                        </span>
                      </div>
                      <p className="mt-0.5 font-heading text-sm font-bold text-foreground truncate">
                        {dr.name}
                      </p>
                    </div>
                    <StatusBadge status={dr.is_active ? "ACTIVE" : "INACTIVE"} />
                  </div>
                  {dr.description && (
                    <p className="text-xs text-muted-foreground line-clamp-2">
                      {dr.description}
                    </p>
                  )}
                  <div className="flex flex-wrap items-center justify-between gap-2 border-t border-border pt-2.5 text-xs">
                    <span className="text-muted-foreground tabular-nums">
                      <strong className="text-foreground">{dr.permissions.length}</strong> izin ·{" "}
                      {dr.is_system ? "System" : "Custom"}
                    </span>
                    {canManageRbac && (
                      <div className="flex items-center gap-1.5">
                        {!dr.is_system && (
                          <Button
                            size="sm"
                            variant="outline"
                            className="h-7 px-2 text-[11px]"
                            onClick={() => handleToggleRoleActive(dr)}
                          >
                            {dr.is_active ? "Nonaktifkan" : "Aktifkan"}
                          </Button>
                        )}
                        <Button
                          size="sm"
                          variant="outline-teal"
                          className="h-7 px-2.5 text-[11px]"
                          onClick={() => {
                            setEditRole(dr);
                            setEditPerms([...dr.permissions]);
                          }}
                        >
                          <Pencil className="h-3 w-3" />
                          Atur Izin
                        </Button>
                      </div>
                    )}
                  </div>
                </Card>
              ))}
            </div>
          )}

          {dbRoles.length > 0 && dbPermissions.length > 0 ? (
            <Card className="overflow-hidden">
              <div className="overflow-x-auto">
                <table className="w-full text-sm">
                  <thead className="border-b border-border bg-muted text-xs font-medium text-muted-foreground">
                    <tr>
                      <th className="sticky left-0 z-10 min-w-[260px] bg-muted px-4 py-3 text-left">
                        Permission (Kode Kanonik)
                      </th>
                      {dbRoles.map((dr) => (
                        <th
                          key={dr.id}
                          className={`whitespace-nowrap px-3 py-3 text-center ${
                            activeRoles.includes(dr.code)
                              ? "font-bold text-primary"
                              : ""
                          }`}
                        >
                          <div className="font-mono text-[11px]">{dr.code}</div>
                          <div className="text-[10px] font-normal text-muted-subtle">
                            {dr.permissions.length} izin
                          </div>
                        </th>
                      ))}
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-border">
                    {groupedPermissions.map(([modKey, items]) => (
                      <React.Fragment key={modKey}>
                        <tr className="bg-accent/50">
                          <td
                            colSpan={dbRoles.length + 1}
                            className="px-4 py-2 text-[11px] font-bold uppercase tracking-wider text-primary"
                          >
                            {PERMISSION_MODULE_LABELS[modKey] ?? modKey} ({items.length})
                          </td>
                        </tr>
                        {items.map((perm) => (
                          <tr key={perm.code} className="hover:bg-muted/50">
                            <td className="sticky left-0 z-10 bg-card px-4 py-2.5">
                              <div className="flex flex-wrap items-center gap-1.5">
                                <span className="font-mono text-xs font-semibold text-foreground">
                                  {perm.code}
                                </span>
                                {perm.is_sensitive && (
                                  <span className="rounded bg-status-overdue-soft px-1.5 py-0.5 text-[10px] font-semibold text-status-overdue">
                                    Sensitif
                                  </span>
                                )}
                              </div>
                              <p className="text-[11px] text-muted-foreground">
                                {perm.label}
                              </p>
                            </td>
                            {dbRoles.map((dr) => {
                              const allowed = dr.permissions.includes(perm.code);
                              return (
                                <td
                                  key={`${perm.code}-${dr.id}`}
                                  className={`px-3 py-2.5 text-center ${
                                    activeRoles.includes(dr.code)
                                      ? "bg-accent/30"
                                      : ""
                                  }`}
                                >
                                  {allowed ? (
                                    <span className="inline-flex h-6 w-6 items-center justify-center rounded-full border border-status-available/30 bg-status-available-soft text-status-available">
                                      <Check className="h-3.5 w-3.5 stroke-[2.5]" />
                                    </span>
                                  ) : (
                                    <span className="inline-flex h-6 w-6 items-center justify-center rounded-full bg-secondary text-muted-subtle">
                                      <Minus className="h-3.5 w-3.5" />
                                    </span>
                                  )}
                                </td>
                              );
                            })}
                          </tr>
                        ))}
                      </React.Fragment>
                    ))}
                  </tbody>
                </table>
              </div>
            </Card>
          ) : !loading ? (
            <Card className="p-8 text-center text-sm text-muted-foreground">
              Data live `sys_roles` / `sys_permissions` belum tersedia. Buka tab{" "}
              <strong>Referensi UI (rbac.ts)</strong> atau pastikan migrasi{" "}
              <span className="font-mono">000006</span> &{" "}
              <span className="font-mono">000007</span> sudah berjalan.
            </Card>
          ) : null}
        </div>
      )}

      {tab === "reference" && (
        <div className="space-y-5">
          {/* Active Dev Auth Headers */}
          <Card>
            <CardHeader className="pb-3">
              <div className="flex items-center gap-2">
                <Shield className="h-4 w-4 text-primary" />
                <CardTitle>Header Autentikasi Aktif (Mode Dev)</CardTitle>
              </div>
              <CardDescription>
                Header berikut ditolak otomatis oleh backend (401) saat APP_ENV bukan development.
              </CardDescription>
            </CardHeader>
            <CardContent className="space-y-4">
              <div className="grid grid-cols-1 gap-3 text-xs sm:grid-cols-2 lg:grid-cols-4">
                <div className="rounded-lg border border-border bg-muted p-3">
                  <p className="text-muted-foreground">X-Tenant-ID</p>
                  <p className="mt-1 truncate font-mono font-semibold text-foreground tabular-nums">
                    {DEFAULT_TENANT_ID}
                  </p>
                </div>
                <div className="rounded-lg border border-border bg-muted p-3">
                  <p className="text-muted-foreground">X-User-ID</p>
                  <p className="mt-1 truncate font-mono font-semibold text-foreground tabular-nums">
                    {persona.id}
                  </p>
                </div>
                <div className="rounded-lg border border-border bg-muted p-3">
                  <p className="text-muted-foreground">X-User-Role</p>
                  <p className="mt-1 font-mono font-semibold text-primary">
                    {role}
                  </p>
                </div>
                <div className="rounded-lg border border-border bg-muted p-3">
                  <p className="text-muted-foreground">X-Platform</p>
                  <p className="mt-1 font-mono font-semibold text-foreground">
                    WEB
                  </p>
                </div>
              </div>

              <div className="flex flex-wrap items-center gap-2">
                <span className="mr-1 text-xs text-muted-foreground">
                  Uji sebagai:
                </span>
                {DEV_PERSONAS.map((p) => (
                  <Button
                    key={p.id}
                    size="sm"
                    variant={p.role === role ? "default" : "outline"}
                    onClick={() => switchPersona(p.id)}
                  >
                    {p.role}
                  </Button>
                ))}
              </div>
            </CardContent>
          </Card>

          {/* Static Reference Mapping Table */}
          <Card className="overflow-hidden">
            <div className="overflow-x-auto">
              <table className="w-full text-sm">
                <thead className="border-b border-border bg-muted text-xs font-medium text-muted-foreground">
                  <tr>
                    <th className="min-w-[260px] px-4 py-3 text-left">
                      Izin UI & Pemetaan Kode Kanonik
                    </th>
                    <th className="px-3 py-3 text-left">Kelompok</th>
                    {ALL_ROLES.map((r) => (
                      <th
                        key={r}
                        className={`whitespace-nowrap px-3 py-3 text-center ${
                          r === role ? "font-bold text-primary" : ""
                        }`}
                      >
                        <div>{r}</div>
                        <div className="text-[10px] font-normal text-muted-subtle">
                          {ROLE_LABELS[r]}
                        </div>
                      </th>
                    ))}
                  </tr>
                </thead>
                <tbody className="divide-y divide-border">
                  {RBAC_MATRIX.map((perm) => (
                    <tr key={perm.key} className="hover:bg-muted/50">
                      <td className="px-4 py-2.5">
                        <p className="font-medium text-foreground">
                          {perm.label}
                        </p>
                        <p className="font-mono text-[10px] text-primary">
                          {CANONICAL_PERMISSION_CODES[perm.key].join(" | ")}
                        </p>
                      </td>
                      <td className="px-3 py-2.5">
                        <span className="rounded-md bg-secondary px-2 py-0.5 text-[11px] font-medium text-foreground">
                          {perm.group}
                        </span>
                      </td>
                      {ALL_ROLES.map((r) => {
                        const allowed = perm.roles[r];
                        return (
                          <td
                            key={r}
                            className={`px-3 py-2.5 text-center ${
                              r === role ? "bg-accent/40" : ""
                            }`}
                          >
                            {allowed ? (
                              <span className="inline-flex h-6 w-6 items-center justify-center rounded-full border border-status-available/30 bg-status-available-soft text-status-available">
                                <Check className="h-3.5 w-3.5 stroke-[2.5]" />
                              </span>
                            ) : (
                              <span className="inline-flex h-6 w-6 items-center justify-center rounded-full bg-secondary text-muted-subtle">
                                <Minus className="h-3.5 w-3.5" />
                              </span>
                            )}
                          </td>
                        );
                      })}
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </Card>
        </div>
      )}

      {/* Create Custom Role Drawer */}
      <DrawerModal
        open={createOpen}
        onClose={() => setCreateOpen(false)}
        title="Buat Custom Role Baru"
        description="Contoh: FINANCE_VIEWER atau GA_BRANCH_DISPATCHER (format huruf kapital, angka, underscore)."
        size="lg"
        footer={
          <>
            <Button variant="outline" onClick={() => setCreateOpen(false)}>
              Batal
            </Button>
            <Button
              variant="accent"
              form="create-role-form"
              type="submit"
              disabled={saving}
            >
              {saving ? "Menyimpan..." : "Simpan Role"}
            </Button>
          </>
        }
      >
        <form id="create-role-form" onSubmit={handleCreateRole} className="space-y-4">
          <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
            <div className="space-y-1.5">
              <Label htmlFor="nr-code">Kode Role</Label>
              <Input
                id="nr-code"
                placeholder="FINANCE_VIEWER"
                value={newCode}
                onChange={(e) => setNewCode(e.target.value.toUpperCase())}
                className="font-mono"
                required
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="nr-name">Nama Role</Label>
              <Input
                id="nr-name"
                placeholder="Finance Auditor"
                value={newName}
                onChange={(e) => setNewName(e.target.value)}
                required
              />
            </div>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="nr-desc">Deskripsi</Label>
            <Textarea
              id="nr-desc"
              value={newDesc}
              onChange={(e) => setNewDesc(e.target.value)}
            />
          </div>
          <div className="space-y-3">
            <Label>Permissions Awal ({newPerms.length} dipilih)</Label>
            <div className="max-h-72 space-y-3 overflow-y-auto rounded-xl border border-border bg-muted p-3">
              {groupedPermissions.map(([modKey, items]) => (
                <div key={modKey} className="space-y-1.5">
                  <p className="text-[11px] font-bold uppercase tracking-wider text-primary">
                    {PERMISSION_MODULE_LABELS[modKey] ?? modKey}
                  </p>
                  <div className="grid grid-cols-1 gap-1.5 sm:grid-cols-2">
                    {items.map((p) => (
                      <label
                        key={p.code}
                        className="flex items-start gap-2 rounded-lg bg-card p-2 text-xs cursor-pointer border border-border"
                      >
                        <input
                          type="checkbox"
                          checked={newPerms.includes(p.code)}
                          onChange={() => toggleInList(newPerms, p.code, setNewPerms)}
                          className="mt-0.5 h-3.5 w-3.5 accent-primary"
                        />
                        <span className="min-w-0">
                          <span className="block font-mono text-[11px] font-semibold text-foreground">
                            {p.code}
                          </span>
                          <span className="text-[10px] text-muted-foreground">
                            {p.label}
                          </span>
                        </span>
                      </label>
                    ))}
                  </div>
                </div>
              ))}
            </div>
          </div>
        </form>
      </DrawerModal>

      {/* Edit Role Permissions Drawer */}
      <DrawerModal
        open={Boolean(editRole)}
        onClose={() => setEditRole(null)}
        title={editRole ? `Atur Izin — ${editRole.code}` : ""}
        description="Perubahan langsung menaikkan perm_version pada seluruh pengguna aktif dengan role ini."
        size="xl"
        footer={
          <>
            <Button variant="outline" onClick={() => setEditRole(null)}>
              Batal
            </Button>
            <Button
              variant="accent"
              form="edit-role-perms-form"
              type="submit"
              disabled={saving}
            >
              {saving
                ? "Menyimpan..."
                : `Simpan ${editPerms.length} Permissions`}
            </Button>
          </>
        }
      >
        {editRole && (
          <form
            id="edit-role-perms-form"
            onSubmit={handleSaveRolePerms}
            className="space-y-4"
          >
            {groupedPermissions.map(([modKey, items]) => {
              const allSelected = items.every((i) => editPerms.includes(i.code));
              return (
                <div
                  key={modKey}
                  className="rounded-xl border border-border bg-card p-4 space-y-2.5"
                >
                  <div className="flex items-center justify-between gap-2">
                    <p className="text-xs font-bold uppercase tracking-wider text-primary">
                      {PERMISSION_MODULE_LABELS[modKey] ?? modKey}
                    </p>
                    <button
                      type="button"
                      onClick={() => {
                        const codes = items.map((i) => i.code);
                        if (allSelected) {
                          setEditPerms((prev) =>
                            prev.filter((c) => !codes.includes(c))
                          );
                        } else {
                          setEditPerms((prev) =>
                            Array.from(new Set([...prev, ...codes]))
                          );
                        }
                      }}
                      className="text-[11px] font-semibold text-primary hover:underline"
                    >
                      {allSelected ? "Hapus Semua" : "Pilih Semua"}
                    </button>
                  </div>
                  <div className="grid grid-cols-1 gap-2 sm:grid-cols-2">
                    {items.map((p) => (
                      <label
                        key={p.code}
                        className={`flex items-start gap-2 rounded-lg border p-2.5 text-xs cursor-pointer transition-colors ${
                          editPerms.includes(p.code)
                            ? "border-primary/40 bg-accent/50"
                            : "border-border bg-muted/40"
                        }`}
                      >
                        <input
                          type="checkbox"
                          checked={editPerms.includes(p.code)}
                          onChange={() =>
                            toggleInList(editPerms, p.code, setEditPerms)
                          }
                          className="mt-0.5 h-4 w-4 accent-primary"
                        />
                        <span className="min-w-0">
                          <span className="flex flex-wrap items-center gap-1.5">
                            <span className="font-mono text-[11px] font-semibold text-foreground">
                              {p.code}
                            </span>
                            {p.is_sensitive && (
                              <span className="rounded bg-status-overdue-soft px-1.5 py-0.5 text-[9px] font-semibold text-status-overdue">
                                Sensitif
                              </span>
                            )}
                          </span>
                          <span className="block text-[11px] text-muted-foreground">
                            {p.label}
                          </span>
                        </span>
                      </label>
                    ))}
                  </div>
                </div>
              );
            })}
          </form>
        )}
      </DrawerModal>
    </div>
  );
}
