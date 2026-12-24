"use client";

import * as React from "react";
import type { ColumnDef } from "@tanstack/react-table";
import {
  AlertCircle,
  AlertTriangle,
  CheckCircle2,
  ClipboardList,
  LayoutGrid,
  List,
  Plus,
  RefreshCw,
  ShieldCheck,
  Wrench,
} from "lucide-react";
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
import { DataTable } from "@/components/ui/DataTable";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { FilterToolbar } from "@/components/ui/FilterToolbar";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { Textarea } from "@/components/ui/textarea";
import { ActionQueueCard } from "@/components/domain/ActionQueueCard";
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
  const [search, setSearch] = React.useState("");
  const [filtersOpen, setFiltersOpen] = React.useState(false);
  const [viewMode, setViewMode] = React.useState<"kanban" | "table">("kanban");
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
  const [woType, setWoType] = React.useState<
    "PREVENTIVE" | "CORRECTIVE" | "VENDOR_SERVICE"
  >("CORRECTIVE");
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
        getReferences({ category: "ISSUE_CATEGORY", is_active: true }).catch(
          () => []
        ),
      ]);
      setIssues(issRes.items);
      setVehicles(vehRes.items);
      setCategories(refList);
      if (vehRes.items.length > 0) {
        setVehId((prev) => prev || vehRes.items[0].id);
      }
      if (refList.length > 0) {
        setCategory((prev) =>
          refList.some((r) => r.code === prev) ? prev : refList[0].code
        );
      }
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal memuat daftar issues."
      );
    } finally {
      setLoading(false);
    }
  }, [statusFilter, priorityFilter]);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  const vehMap = React.useMemo(
    () => new Map(vehicles.map((v) => [v.id, v])),
    [vehicles]
  );

  const filteredIssues = React.useMemo(() => {
    const q = search.trim().toLowerCase();
    if (!q) return issues;
    return issues.filter((i) => {
      const plate = vehMap.get(i.vehicle_id)?.plate_number.toLowerCase() ?? "";
      return (
        i.issue_number.toLowerCase().includes(q) ||
        i.title.toLowerCase().includes(q) ||
        i.category.toLowerCase().includes(q) ||
        (i.dtc_code?.toLowerCase().includes(q) ?? false) ||
        plate.includes(q)
      );
    });
  }, [issues, search, vehMap]);

  const selectedIssues = issues.filter((i) => selectedIds.includes(i.id));
  const uniqueSelectedVehs = Array.from(
    new Set(selectedIssues.map((i) => i.vehicle_id))
  );
  const canConvert =
    selectedIssues.length > 0 && uniqueSelectedVehs.length === 1;

  const toggleSelect = React.useCallback((id: string) => {
    setSelectedIds((prev) =>
      prev.includes(id) ? prev.filter((x) => x !== id) : [...prev, id]
    );
  }, []);

  const openIssueDetail = React.useCallback(async (iss: Issue) => {
    const d = await getIssueDetail(iss.id).catch(() => ({
      issue: iss,
      active_warranties: [],
    }));
    setDetail(d);
  }, []);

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
        await upsertCustomFieldValues("ISSUE", created.id, cfValues).catch(
          () => {}
        );
      }
      setCreateOpen(false);
      setTitle("");
      setDesc("");
      setDtcCode("");
      setUnsafe(false);
      setCfValues({});
      await loadData();
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal menyimpan issue."
      );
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
      setErrorMsg(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal mengonversi issue ke Work Order."
      );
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
            disabled={
              row.original.status === "IN_WORK_ORDER" ||
              row.original.status === "CLOSED"
            }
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
              <span className="font-mono text-[11px] font-bold text-primary tabular-nums">
                {row.original.issue_number}
              </span>
              {row.original.is_unsafe_to_drive && (
                <StatusBadge
                  status="OVERDUE"
                  label="UNSAFE"
                  showDot={false}
                  className="px-1.5 py-0 text-[10px]"
                />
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
          <span className="font-mono text-xs font-bold text-foreground tabular-nums">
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
    [selectedIds, vehMap, toggleSelect]
  );

  const activeFilterCount = (statusFilter ? 1 : 0) + (priorityFilter ? 1 : 0);

  const kanbanColumns = [
    {
      key: "open",
      title: "Temuan Baru (OPEN)",
      icon: AlertTriangle,
      iconClass: "bg-status-overdue text-primary-foreground",
      items: filteredIssues.filter((i) => i.status === "OPEN"),
    },
    {
      key: "triaged",
      title: "Triaged",
      icon: ClipboardList,
      iconClass: "bg-status-due-soon text-primary-foreground",
      items: filteredIssues.filter((i) => i.status === "TRIAGED"),
    },
    {
      key: "wo",
      title: "Di Work Order / Selesai",
      icon: CheckCircle2,
      iconClass: "bg-primary text-primary-foreground",
      items: filteredIssues.filter((i) =>
        ["IN_WORK_ORDER", "RESOLVED", "CLOSED", "WONT_FIX"].includes(i.status)
      ),
    },
  ];

  return (
    <div className="space-y-5">
      <FilterToolbar
        title="Vehicle Issue Triage"
        count={filteredIssues.length}
        countLabel="temuan"
        subtitle="Pilih beberapa issue pada unit sama untuk digabung menjadi 1 Work Order."
        searchValue={search}
        onSearchChange={setSearch}
        searchPlaceholder="Cari nomor issue, plat nomor, DTC, atau judul temuan..."
        onFiltersClick={() => setFiltersOpen((o) => !o)}
        activeFilterCount={activeFilterCount}
        extraActions={
          <div className="flex flex-wrap items-center gap-2">
            <div className="inline-flex h-10 items-center rounded-lg border border-border bg-card p-1">
              <button
                type="button"
                onClick={() => setViewMode("kanban")}
                className={`inline-flex h-8 items-center gap-1.5 rounded-md px-2.5 text-xs font-semibold transition-colors ${
                  viewMode === "kanban"
                    ? "bg-primary text-primary-foreground"
                    : "text-muted-foreground hover:text-foreground"
                }`}
              >
                <LayoutGrid className="h-3.5 w-3.5" />
                Kanban
              </button>
              <button
                type="button"
                onClick={() => setViewMode("table")}
                className={`inline-flex h-8 items-center gap-1.5 rounded-md px-2.5 text-xs font-semibold transition-colors ${
                  viewMode === "table"
                    ? "bg-primary text-primary-foreground"
                    : "text-muted-foreground hover:text-foreground"
                }`}
              >
                <List className="h-3.5 w-3.5" />
                Tabel
              </button>
            </div>
            <Button
              variant="outline"
              className="h-10"
              onClick={loadData}
              disabled={loading}
            >
              <RefreshCw
                className={`h-4 w-4 ${loading ? "animate-spin" : ""}`}
              />
              Muat Ulang
            </Button>
            {can("action:manage_wo") && selectedIds.length > 0 && (
              <Button
                variant="outline-teal"
                className="h-10"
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
                <Wrench className="h-4 w-4" />
                Gabung ke WO ({selectedIds.length})
              </Button>
            )}
          </div>
        }
        primaryAction={
          can("action:report_issue")
            ? {
                label: "Lapor Issue",
                icon: <Plus className="h-4 w-4" />,
                onClick: () => setCreateOpen(true),
              }
            : undefined
        }
      >
        {filtersOpen && (
          <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
            <div className="space-y-1">
              <Label htmlFor="iss-status">Status</Label>
              <Select
                id="iss-status"
                value={statusFilter}
                onChange={(e) => setStatusFilter(e.target.value)}
              >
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
              <Select
                id="iss-priority"
                value={priorityFilter}
                onChange={(e) => setPriorityFilter(e.target.value)}
              >
                <option value="">Semua Prioritas</option>
                <option value="CRITICAL">CRITICAL</option>
                <option value="HIGH">HIGH</option>
                <option value="MEDIUM">MEDIUM</option>
                <option value="LOW">LOW</option>
              </Select>
            </div>
          </div>
        )}
      </FilterToolbar>

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-xl border border-status-overdue/30 bg-status-overdue-soft px-4 py-3 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      {viewMode === "kanban" ? (
        loading ? (
          <div className="grid grid-cols-1 gap-5 lg:grid-cols-3">
            {[1, 2, 3].map((i) => (
              <div key={i} className="space-y-3">
                <div className="h-7 w-44 animate-pulse rounded-md bg-secondary" />
                <div className="h-44 animate-pulse rounded-xl bg-secondary" />
              </div>
            ))}
          </div>
        ) : (
          <div className="grid grid-cols-1 gap-5 lg:grid-cols-3 items-start">
            {kanbanColumns.map((col) => {
              const ColIcon = col.icon;
              return (
                <div key={col.key} className="space-y-3">
                  <div className="flex items-center justify-between gap-2 px-1">
                    <div className="flex items-center gap-2.5">
                      <span
                        className={`flex h-7 w-7 items-center justify-center rounded-md ${col.iconClass}`}
                      >
                        <ColIcon className="h-4 w-4" />
                      </span>
                      <h2 className="font-heading text-sm font-bold text-foreground">
                        {col.title}
                      </h2>
                    </div>
                    <span className="rounded-full bg-accent px-2 py-0.5 text-xs font-semibold text-primary tabular-nums">
                      {col.items.length}
                    </span>
                  </div>

                  {col.items.length === 0 ? (
                    <div className="rounded-xl border border-dashed border-border bg-card/60 px-4 py-8 text-center text-xs text-muted-subtle">
                      Tidak ada temuan di kolom ini.
                    </div>
                  ) : (
                    <div className="space-y-3">
                      {col.items.map((iss) => {
                        const veh = vehMap.get(iss.vehicle_id);
                        const isSelectable =
                          iss.status !== "IN_WORK_ORDER" &&
                          iss.status !== "CLOSED";
                        const isSelected = selectedIds.includes(iss.id);

                        return (
                          <ActionQueueCard
                            key={iss.id}
                            scheduleText={formatDateTimeID(iss.created_at)}
                            title={iss.title}
                            subtitle={veh ? `${veh.plate_number} · ${veh.model}` : "-"}
                            entityCode={iss.issue_number}
                            onEntityClick={() => openIssueDetail(iss)}
                            status={iss.priority}
                            metaLines={[
                              {
                                label: "Sumber & Kategori",
                                value: `${iss.source} · ${iss.category}`,
                              },
                              ...(iss.dtc_code
                                ? [
                                    {
                                      label: "Kode DTC",
                                      value: iss.dtc_code,
                                      tone: "warn" as const,
                                    },
                                  ]
                                : []),
                              {
                                label: "Keamanan",
                                value: iss.is_unsafe_to_drive
                                  ? "UNSAFE TO DRIVE"
                                  : "Aman Operasional Terbatas",
                                tone: iss.is_unsafe_to_drive
                                  ? ("danger" as const)
                                  : ("good" as const),
                              },
                            ]}
                            singleActionLabel="Lihat Detail"
                            onSingleAction={() => openIssueDetail(iss)}
                            extraFooter={
                              isSelectable && can("action:manage_wo") ? (
                                <label className="inline-flex items-center gap-2 text-xs font-medium text-foreground cursor-pointer">
                                  <input
                                    type="checkbox"
                                    checked={isSelected}
                                    onChange={() => toggleSelect(iss.id)}
                                    className="h-4 w-4 rounded border-border accent-primary"
                                  />
                                  <span>Pilih untuk Gabung ke WO</span>
                                </label>
                              ) : undefined
                            }
                          />
                        );
                      })}
                    </div>
                  )}
                </div>
              );
            })}
          </div>
        )
      ) : (
        <DataTable
          columns={columns}
          data={filteredIssues}
          loading={loading}
          emptyMessage="Belum ada temuan issue kendaraan saat ini."
          onRowClick={(iss) => openIssueDetail(iss)}
        />
      )}

      {/* Detail Issue Drawer */}
      <DrawerModal
        open={Boolean(detail)}
        onClose={() => setDetail(null)}
        title={
          detail ? `${detail.issue.issue_number} — ${detail.issue.title}` : ""
        }
        description={
          detail
            ? `${vehMap.get(detail.issue.vehicle_id)?.plate_number ?? "-"} · ${detail.issue.source} · ${detail.issue.category}`
            : ""
        }
        size="md"
        footer={
          detail && can("action:manage_wo") ? (
            <div className="flex items-center gap-2">
              {detail.issue.status === "OPEN" && (
                <Button
                  size="sm"
                  variant="outline-teal"
                  onClick={async () => {
                    await updateIssue(detail.issue.id, { status: "TRIAGED" });
                    setDetail(null);
                    await loadData();
                  }}
                >
                  Tandai TRIAGED
                </Button>
              )}
              {detail.issue.status !== "RESOLVED" && (
                <Button
                  size="sm"
                  variant="accent"
                  onClick={async () => {
                    await updateIssue(detail.issue.id, { status: "RESOLVED" });
                    setDetail(null);
                    await loadData();
                  }}
                >
                  Tandai RESOLVED
                </Button>
              )}
            </div>
          ) : undefined
        }
      >
        {detail && (
          <div className="space-y-4 text-sm">
            <div className="rounded-xl bg-primary p-4 text-primary-foreground space-y-2">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <span className="font-mono text-xs font-bold tabular-nums">
                  {detail.issue.issue_number}
                </span>
                <div className="flex items-center gap-1.5">
                  <span className="rounded-full bg-card px-1 py-0.5">
                    <StatusBadge status={detail.issue.priority} />
                  </span>
                  <span className="rounded-full bg-card px-1 py-0.5">
                    <StatusBadge status={detail.issue.status} />
                  </span>
                </div>
              </div>
              <p className="font-heading text-base font-bold leading-snug">
                {detail.issue.title}
              </p>
              <p className="text-xs text-primary-foreground/85">
                {vehMap.get(detail.issue.vehicle_id)?.plate_number ?? "-"} ·{" "}
                {detail.issue.source} · {detail.issue.category}
              </p>
            </div>

            {detail.issue.is_unsafe_to_drive && (
              <div className="flex items-center gap-2 rounded-xl border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5 text-xs font-semibold text-status-overdue">
                <AlertTriangle className="h-4 w-4 shrink-0" />
                <span>
                  Unsafe to Drive — Unit dikunci sementara di status MAINTENANCE.
                </span>
              </div>
            )}

            <div className="rounded-xl border border-border bg-muted p-4 text-xs">
              <p className="mb-1 font-heading font-semibold text-foreground">
                Deskripsi Temuan
              </p>
              <p className="text-muted-foreground leading-relaxed">
                {detail.issue.description || "Tidak ada deskripsi tambahan."}
              </p>
            </div>

            {detail.active_warranties.length > 0 && (
              <div className="space-y-2 rounded-xl border border-status-available/40 bg-status-available-soft p-3.5 text-xs">
                <p className="inline-flex items-center gap-1.5 font-semibold text-status-available">
                  <ShieldCheck className="h-4 w-4" />
                  Masih Dalam Garansi — Klaim Dealer/Vendor
                </p>
                {detail.active_warranties.map((w) => (
                  <p key={w.id} className="text-foreground">
                    <strong>{w.coverage_type}</strong> ({w.component_category}) ·{" "}
                    {w.provider_name} · s.d. {w.valid_until_date}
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
            <Button variant="outline" onClick={() => setCreateOpen(false)}>
              Batal
            </Button>
            <Button
              variant="accent"
              form="issue-form"
              type="submit"
              disabled={saving}
            >
              {saving ? "Menyimpan..." : "Simpan Issue"}
            </Button>
          </>
        }
      >
        <form id="issue-form" onSubmit={handleCreate} className="space-y-4">
          <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
            <div className="space-y-1.5">
              <Label htmlFor="ci-veh">Kendaraan</Label>
              <Select
                id="ci-veh"
                value={vehId}
                onChange={(e) => setVehId(e.target.value)}
              >
                {vehicles.map((v) => (
                  <option key={v.id} value={v.id}>
                    {v.plate_number} — {v.model}
                  </option>
                ))}
              </Select>
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="ci-cat">Kategori (Referensi Dinamis)</Label>
              <Select
                id="ci-cat"
                value={category}
                onChange={(e) => setCategory(e.target.value)}
              >
                {categories.length > 0 ? (
                  categories.map((c) => (
                    <option key={c.code} value={c.code}>
                      {c.label}
                    </option>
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
              <Select
                id="ci-src"
                value={source}
                onChange={(e) => setSource(e.target.value as Issue["source"])}
              >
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
              <Select
                id="ci-prio"
                value={priority}
                onChange={(e) =>
                  setPriority(e.target.value as Issue["priority"])
                }
              >
                <option value="LOW">LOW</option>
                <option value="MEDIUM">MEDIUM</option>
                <option value="HIGH">HIGH</option>
                <option value="CRITICAL">CRITICAL</option>
              </Select>
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="ci-dtc">Kode DTC (Opsional)</Label>
              <Input
                id="ci-dtc"
                placeholder="Mis. P0301"
                value={dtcCode}
                onChange={(e) => setDtcCode(e.target.value)}
                className="font-mono"
              />
            </div>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="ci-title">Judul Temuan</Label>
            <Input
              id="ci-title"
              value={title}
              onChange={(e) => setTitle(e.target.value)}
              required
            />
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="ci-desc">Deskripsi</Label>
            <Textarea
              id="ci-desc"
              value={desc}
              onChange={(e) => setDesc(e.target.value)}
            />
          </div>
          <label className="inline-flex items-center gap-2 text-xs font-semibold text-status-overdue cursor-pointer">
            <input
              type="checkbox"
              checked={unsafe}
              onChange={(e) => setUnsafe(e.target.checked)}
              className="h-4 w-4 accent-primary"
            />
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
            <Button variant="outline" onClick={() => setConvertOpen(false)}>
              Batal
            </Button>
            <Button
              variant="accent"
              form="convert-wo-form"
              type="submit"
              disabled={saving}
            >
              {saving ? "Memproses..." : "Buat Work Order"}
            </Button>
          </>
        }
      >
        <form id="convert-wo-form" onSubmit={handleConvert} className="space-y-4">
          <div className="space-y-1.5">
            <Label htmlFor="cwo-type">Tipe Work Order</Label>
            <Select
              id="cwo-type"
              value={woType}
              onChange={(e) =>
                setWoType(
                  e.target.value as
                    | "PREVENTIVE"
                    | "CORRECTIVE"
                    | "VENDOR_SERVICE"
                )
              }
            >
              <option value="CORRECTIVE">CORRECTIVE</option>
              <option value="PREVENTIVE">PREVENTIVE</option>
              <option value="VENDOR_SERVICE">VENDOR_SERVICE</option>
            </Select>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="cwo-shop">Nama Bengkel</Label>
            <Input
              id="cwo-shop"
              value={woWorkshop}
              onChange={(e) => setWoWorkshop(e.target.value)}
            />
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="cwo-sum">Ringkasan Pekerjaan</Label>
            <Textarea
              id="cwo-sum"
              value={woSummary}
              onChange={(e) => setWoSummary(e.target.value)}
              required
            />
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
