"use client";

import * as React from "react";
import type { ColumnDef } from "@tanstack/react-table";
import { AlertCircle, AlertTriangle, Plus, RefreshCw, ShieldCheck, Wrench } from "lucide-react";
import {
  ApiClientError,
  convertIssuesToWorkOrder,
  createIssue,
  getIssueDetail,
  getIssues,
  getReferences,
  getVehicles,
  updateIssue,
  upsertCustomFieldValues,
} from "@/lib/api";
import type {
  CustomFieldDef,
  Issue,
  IssueDetail,
  ReferenceItem,
  Vehicle,
} from "@/lib/types";
import { formatDateTimeID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { DataTable } from "@/components/ui/DataTable";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { Textarea } from "@/components/ui/textarea";
import {
  DynamicFieldRenderer,
  validateDynamicFields,
} from "@/components/domain/DynamicFieldRenderer";
import { RouteGuard, useRole } from "@/components/domain/RoleContext";

function IssuesContent() {
  const { can } = useRole();
  const [issues, setIssues] = React.useState<Issue[]>([]);
  const [vehicles, setVehicles] = React.useState<Vehicle[]>([]);
  const [categories, setCategories] = React.useState<ReferenceItem[]>([]);
  const [statusFilter, setStatusFilter] = React.useState("");
  const [priorityFilter, setPriorityFilter] = React.useState("");
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  const [selectedIds, setSelectedIds] = React.useState<string[]>([]);
  const [detail, setDetail] = React.useState<IssueDetail | null>(null);

  // Create issue state
  const [createOpen, setCreateOpen] = React.useState(false);
  const [vehId, setVehId] = React.useState("");
  const [source, setSource] = React.useState<Issue["source"]>("WEB");
  const [category, setCategory] = React.useState("BRAKE_SYSTEM");
  const [title, setTitle] = React.useState("");
  const [desc, setDesc] = React.useState("");
  const [dtcCode, setDtcCode] = React.useState("");
  const [priority, setPriority] = React.useState<Issue["priority"]>("MEDIUM");
  const [unsafe, setUnsafe] = React.useState(false);
  const [cfValues, setCfValues] = React.useState<Record<string, unknown>>({});
  const [cfDefs, setCfDefs] = React.useState<CustomFieldDef[]>([]);
  const [cfErrors, setCfErrors] = React.useState<Record<string, string>>({});

  // Convert to WO modal
  const [convertOpen, setConvertOpen] = React.useState(false);
  const [woType, setWoType] = React.useState<"PREVENTIVE" | "CORRECTIVE" | "VENDOR_SERVICE">("CORRECTIVE");
  const [woWorkshop, setWoWorkshop] = React.useState("");
  const [woSummary, setWoSummary] = React.useState("");
  const [saving, setSaving] = React.useState(false);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [issRes, vehRes, refList] = await Promise.all([
        getIssues({
          status: statusFilter || undefined,
          priority: priorityFilter || undefined,
          limit: 100,
        }),
        getVehicles({ limit: 100 }),
        getReferences({ category: "ISSUE_CATEGORY", is_active: true }).catch(() => []),
      ]);
      setIssues(issRes.items);
      setVehicles(vehRes.items);
      setCategories(refList);
      if (vehRes.items.length > 0 && !vehId) setVehId(vehRes.items[0].id);
      if (refList.length > 0 && !refList.some((r) => r.code === category)) {
        setCategory(refList[0].code);
      }
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? err.message : "Gagal memuat daftar issues.");
    } finally {
      setLoading(false);
    }
  }, [statusFilter, priorityFilter, vehId, category]);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  const vehMap = React.useMemo(() => new Map(vehicles.map((v) => [v.id, v])), [vehicles]);

  const selectedIssues = issues.filter((i) => selectedIds.includes(i.id));
  const uniqueSelectedVehs = Array.from(new Set(selectedIssues.map((i) => i.vehicle_id)));
  const canConvert = selectedIssues.length > 0 && uniqueSelectedVehs.length === 1;

  const toggleSelect = (id: string) => {
    setSelectedIds((prev) =>
      prev.includes(id) ? prev.filter((x) => x !== id) : [...prev, id]
    );
  };

  const handleCreate = async (e: React.FormEvent) => {
    e.preventDefault();
    const errs = validateDynamicFields(cfDefs, cfValues);
    if (Object.keys(errs).length > 0) {
      setCfErrors(errs);
      return;
    }
    setCfErrors({});
    setSaving(true);
    setErrorMsg(null);
    try {
      const created = await createIssue({
        vehicle_id: vehId,
        source,
        category,
        title: title.trim(),
        description: desc.trim() || undefined,
        dtc_code: dtcCode.trim() || undefined,
        priority,
        is_unsafe_to_drive: unsafe,
      });
      if (cfDefs.length > 0 && Object.keys(cfValues).length > 0) {
        await upsertCustomFieldValues("ISSUE", created.id, cfValues).catch(() => {});
      }
      setCreateOpen(false);
      setTitle("");
      setDesc("");
      setDtcCode("");
      setUnsafe(false);
      setCfValues({});
      await loadData();
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? `[${err.code}] ${err.message}` : "Gagal menyimpan issue.");
    } finally {
      setSaving(false);
    }
  };

  const handleConvert = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!canConvert) return;
    setSaving(true);
    setErrorMsg(null);
    try {
      await convertIssuesToWorkOrder({
        vehicle_id: uniqueSelectedVehs[0],
        issue_ids: selectedIds,
        order_type: woType,
        workshop_name: woWorkshop.trim() || undefined,
        issue_summary: woSummary.trim(),
      });
      setConvertOpen(false);
      setSelectedIds([]);
      setWoSummary("");
      setWoWorkshop("");
      await loadData();
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? `[${err.code}] ${err.message}` : "Gagal mengonversi issue ke Work Order.");
    } finally {
      setSaving(false);
    }
  };

  const columns = React.useMemo<ColumnDef<Issue, unknown>[]>(
    () => [
      {
        id: "select",
        header: "",
        enableSorting: false,
        cell: ({ row }) => (
          <input
            type="checkbox"
            checked={selectedIds.includes(row.original.id)}
            disabled={row.original.status === "IN_WORK_ORDER" || row.original.status === "CLOSED"}
            onChange={(e) => {
              e.stopPropagation();
              toggleSelect(row.original.id);
            }}
            onClick={(e) => e.stopPropagation()}
            className="h-4 w-4 rounded border-border accent-primary"
          />
        ),
      },
      {
        accessorKey: "priority",
        header: "Prioritas",
        cell: ({ row }) => <StatusBadge status={row.original.priority} />,
      },
      {
        accessorKey: "title",
        header: "Issue & Nomor",
        cell: ({ row }) => (
          <div className="space-y-0.5">
            <div className="flex items-center gap-1.5">
              <span className="font-mono text-[11px] font-bold text-muted-foreground tabular-nums">
                {row.original.issue_number}
              </span>
              {row.original.is_unsafe_to_drive && (
                <StatusBadge status="OVERDUE" label="UNSAFE" showDot={false} className="px-1.5 py-0 text-[10px]" />
              )}
            </div>
            <p className="font-medium text-foreground">{row.original.title}</p>
            <p className="text-[11px] text-muted-foreground">
              {row.original.source} · {row.original.category}
              {row.original.dtc_code ? ` · DTC ${row.original.dtc_code}` : ""}
            </p>
          </div>
        ),
      },
      {
        id: "vehicle",
        header: "Unit",
        cell: ({ row }) => (
          <span className="font-mono text-xs font-semibold tabular-nums">
            {vehMap.get(row.original.vehicle_id)?.plate_number ?? "-"}
          </span>
        ),
      },
      {
        accessorKey: "status",
        header: "Status",
        cell: ({ row }) => <StatusBadge status={row.original.status} />,
      },
      {
        accessorKey: "created_at",
        header: "Dilaporkan",
        cell: ({ row }) => (
          <span className="font-mono text-[11px] text-muted-foreground tabular-nums whitespace-nowrap">
            {formatDateTimeID(row.original.created_at)}
          </span>
        ),
      },
    ],
    [selectedIds, vehMap]
  );

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-xl font-semibold text-foreground">
            Vehicle Issue Triage
          </h1>
          <p className="text-sm text-muted-foreground">
            Backlog temuan inspeksi, laporan supir, kode error DTC & recall. Pilih beberapa issue pada unit sama untuk digabung ke Work Order.
          </p>
        </div>
        <div className="flex flex-wrap items-center gap-2">
          <Button variant="outline" size="sm" onClick={loadData} disabled={loading}>
            <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
            Muat Ulang
          </Button>
          {can("action:manage_wo") && selectedIds.length > 0 && (
            <Button
              variant="default"
              size="sm"
              disabled={!canConvert}
              title={
                !canConvert
                  ? "Semua issue yang dipilih harus berasal dari unit kendaraan yang sama"
                  : ""
              }
              onClick={() => {
                setWoSummary(selectedIssues.map((i) => i.title).join("; "));
                setConvertOpen(true);
              }}
            >
              <Wrench className="h-3.5 w-3.5" />
              Gabung ke Work Order ({selectedIds.length})
            </Button>
          )}
          {can("action:report_issue") && (
            <Button variant="accent" size="sm" onClick={() => setCreateOpen(true)}>
              <Plus className="h-3.5 w-3.5" />
              Lapor Issue
            </Button>
          )}
        </div>
      </div>

      <Card className="p-4">
        <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
          <div className="space-y-1">
            <Label htmlFor="iss-status">Status</Label>
            <Select id="iss-status" value={statusFilter} onChange={(e) => setStatusFilter(e.target.value)}>
              <option value="">Semua Status</option>
              <option value="OPEN">OPEN</option>
              <option value="TRIAGED">TRIAGED</option>
              <option value="IN_WORK_ORDER">IN_WORK_ORDER</option>
              <option value="RESOLVED">RESOLVED</option>
              <option value="CLOSED">CLOSED</option>
            </Select>
          </div>
          <div className="space-y-1">
            <Label htmlFor="iss-priority">Prioritas</Label>
            <Select id="iss-priority" value={priorityFilter} onChange={(e) => setPriorityFilter(e.target.value)}>
              <option value="">Semua Prioritas</option>
              <option value="CRITICAL">CRITICAL</option>
              <option value="HIGH">HIGH</option>
              <option value="MEDIUM">MEDIUM</option>
              <option value="LOW">LOW</option>
            </Select>
          </div>
        </div>
      </Card>

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-md border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      <DataTable
        columns={columns}
        data={issues}
        loading={loading}
        emptyMessage="Belum ada temuan issue kendaraan saat ini."
        onRowClick={async (iss) => {
          const d = await getIssueDetail(iss.id).catch(() => ({
            issue: iss,
            active_warranties: [],
          }));
          setDetail(d);
        }}
      />

      {/* Detail Issue Drawer */}
      <DrawerModal
        open={Boolean(detail)}
        onClose={() => setDetail(null)}
        title={detail ? `${detail.issue.issue_number} — ${detail.issue.title}` : ""}
        description={
          detail
            ? `${vehMap.get(detail.issue.vehicle_id)?.plate_number ?? "-"} · ${detail.issue.source} · ${detail.issue.category}`
            : ""
        }
        size="md"
        footer={
          detail && can("action:manage_wo") && detail.issue.status !== "RESOLVED" ? (
            <Button
              size="sm"
              variant="outline"
              onClick={async () => {
                await updateIssue(detail.issue.id, { status: "RESOLVED" });
                setDetail(null);
                await loadData();
              }}
            >
              Tandai RESOLVED
            </Button>
          ) : undefined
        }
      >
        {detail && (
          <div className="space-y-4 text-sm">
            <div className="flex items-center gap-2">
              <StatusBadge status={detail.issue.priority} />
              <StatusBadge status={detail.issue.status} />
              {detail.issue.is_unsafe_to_drive && (
                <span className="inline-flex items-center gap-1 rounded-full bg-status-overdue-soft px-2 py-0.5 text-xs font-semibold text-status-overdue">
                  <AlertTriangle className="h-3.5 w-3.5" />
                  Unsafe to Drive
                </span>
              )}
            </div>
            <p className="text-muted-foreground">
              {detail.issue.description || "Tidak ada deskripsi tambahan."}
            </p>
            {detail.active_warranties.length > 0 && (
              <div className="space-y-2 rounded-md border border-status-available/40 bg-status-available-soft p-3 text-xs">
                <p className="inline-flex items-center gap-1.5 font-semibold text-status-available">
                  <ShieldCheck className="h-4 w-4" />
                  Unit Memiliki Garansi Aktif — Periksa Klaim Garansi
                </p>
                {detail.active_warranties.map((w) => (
                  <p key={w.id} className="text-foreground">
                    <strong>{w.coverage_type}</strong> ({w.component_category}) · {w.provider_name} · s.d. {w.valid_until_date}
                  </p>
                ))}
              </div>
            )}
          </div>
        )}
      </DrawerModal>

      {/* Create Issue Drawer */}
      <DrawerModal
        open={createOpen}
        onClose={() => setCreateOpen(false)}
        title="Laporkan Issue Kendaraan"
        description="Jika ditandai Unsafe to Drive, status unit otomatis terkunci MAINTENANCE."
        size="lg"
        footer={
          <>
            <Button variant="outline" onClick={() => setCreateOpen(false)}>Batal</Button>
            <Button variant="accent" form="issue-form" type="submit" disabled={saving}>
              {saving ? "Menyimpan..." : "Simpan Issue"}
            </Button>
          </>
        }
      >
        <form id="issue-form" onSubmit={handleCreate} className="space-y-4">
          <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
            <div className="space-y-1.5">
              <Label htmlFor="ci-veh">Kendaraan</Label>
              <Select id="ci-veh" value={vehId} onChange={(e) => setVehId(e.target.value)}>
                {vehicles.map((v) => (
                  <option key={v.id} value={v.id}>{v.plate_number} — {v.model}</option>
                ))}
              </Select>
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="ci-cat">Kategori (Referensi Dinamis)</Label>
              <Select id="ci-cat" value={category} onChange={(e) => setCategory(e.target.value)}>
                {categories.length > 0 ? (
                  categories.map((c) => (
                    <option key={c.code} value={c.code}>{c.label}</option>
                  ))
                ) : (
                  <option value="BRAKE_SYSTEM">Sistem Pengereman</option>
                )}
              </Select>
            </div>
          </div>
          <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
            <div className="space-y-1.5">
              <Label htmlFor="ci-src">Sumber</Label>
              <Select id="ci-src" value={source} onChange={(e) => setSource(e.target.value as Issue["source"])}>
                <option value="WEB">WEB</option>
                <option value="MOBILE">MOBILE</option>
                <option value="INSPECTION">INSPECTION</option>
                <option value="DRIVER_REPORT">DRIVER_REPORT</option>
                <option value="DTC">DTC</option>
                <option value="RECALL">RECALL</option>
              </Select>
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="ci-prio">Prioritas</Label>
              <Select id="ci-prio" value={priority} onChange={(e) => setPriority(e.target.value as Issue["priority"])}>
                <option value="LOW">LOW</option>
                <option value="MEDIUM">MEDIUM</option>
                <option value="HIGH">HIGH</option>
                <option value="CRITICAL">CRITICAL</option>
              </Select>
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="ci-dtc">Kode DTC (Opsional)</Label>
              <Input id="ci-dtc" placeholder="Mis. P0301" value={dtcCode} onChange={(e) => setDtcCode(e.target.value)} className="font-mono" />
            </div>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="ci-title">Judul Temuan</Label>
            <Input id="ci-title" value={title} onChange={(e) => setTitle(e.target.value)} required />
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="ci-desc">Deskripsi</Label>
            <Textarea id="ci-desc" value={desc} onChange={(e) => setDesc(e.target.value)} />
          </div>
          <label className="inline-flex items-center gap-2 text-xs font-semibold text-status-overdue cursor-pointer">
            <input type="checkbox" checked={unsafe} onChange={(e) => setUnsafe(e.target.checked)} className="h-4 w-4 accent-primary" />
            Unsafe to Drive (kunci unit otomatis ke status MAINTENANCE)
          </label>
          <DynamicFieldRenderer
            entityType="ISSUE"
            values={cfValues}
            onChange={setCfValues}
            onDefsLoaded={setCfDefs}
            errors={cfErrors}
          />
        </form>
      </DrawerModal>

      {/* Convert to Work Order Drawer */}
      <DrawerModal
        open={convertOpen}
        onClose={() => setConvertOpen(false)}
        title={`Gabung ${selectedIds.length} Issue ke Work Order`}
        size="md"
        footer={
          <>
            <Button variant="outline" onClick={() => setConvertOpen(false)}>Batal</Button>
            <Button variant="accent" form="convert-wo-form" type="submit" disabled={saving}>
              {saving ? "Memproses..." : "Buat Work Order"}
            </Button>
          </>
        }
      >
        <form id="convert-wo-form" onSubmit={handleConvert} className="space-y-4">
          <div className="space-y-1.5">
            <Label htmlFor="cwo-type">Tipe Work Order</Label>
            <Select id="cwo-type" value={woType} onChange={(e) => setWoType(e.target.value as "PREVENTIVE" | "CORRECTIVE" | "VENDOR_SERVICE")}>
              <option value="CORRECTIVE">CORRECTIVE</option>
              <option value="PREVENTIVE">PREVENTIVE</option>
              <option value="VENDOR_SERVICE">VENDOR_SERVICE</option>
            </Select>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="cwo-shop">Nama Bengkel</Label>
            <Input id="cwo-shop" value={woWorkshop} onChange={(e) => setWoWorkshop(e.target.value)} />
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="cwo-sum">Ringkasan Pekerjaan</Label>
            <Textarea id="cwo-sum" value={woSummary} onChange={(e) => setWoSummary(e.target.value)} required />
          </div>
        </form>
      </DrawerModal>
    </div>
  );
}

export default function IssuesPage() {
  return (
    <RouteGuard permission="view:issues">
      <IssuesContent />
    </RouteGuard>
  );
}
