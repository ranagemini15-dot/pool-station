"use client";

import * as React from "react";
import type { ColumnDef } from "@tanstack/react-table";
import { AlertCircle, Download, Eye, Lock, RefreshCw } from "lucide-react";
import {
  ApiClientError,
  exportAuditLogsCSV,
  getAuditLogs,
  getBookingPII,
  getBookings,
} from "@/lib/api";
import type { ApiMeta, AuditLog, Booking, BookingPIIRecord } from "@/lib/types";
import { formatDateTimeID, toRFC3339WithOffset } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { DataTable } from "@/components/ui/DataTable";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { FilterToolbar } from "@/components/ui/FilterToolbar";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { AuditDiffViewer } from "@/components/domain/AuditDiffViewer";
import { RouteGuard } from "@/components/domain/RoleContext";

function AuditContent() {
  const [logs, setLogs] = React.useState<AuditLog[]>([]);
  const [meta, setMeta] = React.useState<ApiMeta>({
    page: 1,
    limit: 20,
    total: 0,
  });
  const [moduleFilter, setModuleFilter] = React.useState("");
  const [actionFilter, setActionFilter] = React.useState("");
  const [fromFilter, setFromFilter] = React.useState("");
  const [toFilter, setToFilter] = React.useState("");
  const [onlySensitive, setOnlySensitive] = React.useState(false);
  const [filtersOpen, setFiltersOpen] = React.useState(false);
  const [page, setPage] = React.useState(1);
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [selectedLog, setSelectedLog] = React.useState<AuditLog | null>(null);
  const [piiOpen, setPiiOpen] = React.useState(false);
  const [extBookings, setExtBookings] = React.useState<Booking[]>([]);
  const [piiBookingId, setPiiBookingId] = React.useState("");
  const [piiData, setPiiData] = React.useState<BookingPIIRecord | null>(null);
  const [exporting, setExporting] = React.useState(false);

  const loadLogs = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const res = await getAuditLogs({
        module: moduleFilter || undefined,
        action: actionFilter.trim() || undefined,
        from: fromFilter ? toRFC3339WithOffset(fromFilter) : undefined,
        to: toFilter ? toRFC3339WithOffset(toFilter) : undefined,
        page,
        limit: 20,
      });
      setLogs(res.items);
      if (res.meta) setMeta(res.meta);
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal memuat data audit log."
      );
    } finally {
      setLoading(false);
    }
  }, [moduleFilter, actionFilter, fromFilter, toFilter, page]);

  React.useEffect(() => {
    loadLogs();
    const onRefresh = () => loadLogs();
    window.addEventListener("pool-station:data-refresh", onRefresh);
    return () =>
      window.removeEventListener("pool-station:data-refresh", onRefresh);
  }, [loadLogs]);

  const displayedLogs = React.useMemo(() => {
    if (!onlySensitive) return logs;
    return logs.filter(
      (l) =>
        l.action.includes("OVERRIDE") ||
        l.action.includes("PII") ||
        l.action.includes("REASSIGN")
    );
  }, [logs, onlySensitive]);

  const activeFilterCount =
    (moduleFilter ? 1 : 0) +
    (fromFilter ? 1 : 0) +
    (toFilter ? 1 : 0) +
    (onlySensitive ? 1 : 0);

  const columns = React.useMemo<ColumnDef<AuditLog, unknown>[]>(
    () => [
      {
        accessorKey: "created_at",
        header: "Waktu",
        cell: ({ row }) => (
          <span className="whitespace-nowrap font-mono text-xs text-muted-foreground tabular-nums">
            {formatDateTimeID(row.original.created_at)}
          </span>
        ),
      },
      {
        accessorKey: "module",
        header: "Modul",
        cell: ({ row }) => (
          <span className="rounded-md bg-accent px-2 py-0.5 font-mono text-[11px] font-semibold uppercase text-primary">
            {row.original.module}
          </span>
        ),
      },
      {
        accessorKey: "action",
        header: "Aksi",
        cell: ({ row }) => {
          const sensitive =
            row.original.action.includes("OVERRIDE") ||
            row.original.action.includes("PII");
          return (
            <span
              className={`font-mono text-xs font-semibold ${
                sensitive ? "text-status-overdue" : "text-foreground"
              }`}
            >
              {row.original.action}
            </span>
          );
        },
      },
      {
        id: "actor",
        header: "Pelaku",
        enableSorting: false,
        cell: ({ row }) => (
          <span className="text-xs text-foreground">
            {row.original.actor_type}
            {row.original.actor_role ? ` · ${row.original.actor_role}` : ""}
          </span>
        ),
      },
      {
        accessorKey: "entity_type",
        header: "Entitas",
        cell: ({ row }) => (
          <span className="font-mono text-xs text-muted-foreground tabular-nums">
            {row.original.entity_type}
          </span>
        ),
      },
      {
        id: "source",
        header: "Platform / IP",
        enableSorting: false,
        cell: ({ row }) => (
          <span className="font-mono text-[11px] text-muted-foreground tabular-nums">
            {row.original.platform || "-"} · {row.original.ip_address || "-"}
          </span>
        ),
      },
      {
        accessorKey: "reason",
        header: "Alasan",
        cell: ({ row }) => (
          <span className="line-clamp-1 max-w-[160px] text-xs text-muted-foreground">
            {row.original.reason || "-"}
          </span>
        ),
      },
      {
        id: "diff",
        header: "Diff",
        enableSorting: false,
        cell: ({ row }) => (
          <Button
            variant="outline-teal"
            size="sm"
            onClick={(e) => {
              e.stopPropagation();
              setSelectedLog(row.original);
            }}
          >
            <Eye className="h-3.5 w-3.5" />
            Lihat
          </Button>
        ),
      },
    ],
    []
  );

  return (
    <div className="space-y-5">
      <FilterToolbar
        title="Security & Audit Log"
        count={meta.total}
        countLabel="entri"
        subtitle="Riwayat aksi sistem read-only (append-only) tanpa tombol ubah atau hapus."
        searchValue={actionFilter}
        onSearchChange={(val) => {
          setActionFilter(val);
          setPage(1);
        }}
        searchPlaceholder="Filter kode aksi (contoh: PII_VIEWED, OVERRIDE, DISPATCH)..."
        onFiltersClick={() => setFiltersOpen((o) => !o)}
        activeFilterCount={activeFilterCount}
        extraActions={
          <div className="flex flex-wrap items-center gap-2">
            <Button
              variant="outline-teal"
              className="h-10"
              onClick={async () => {
                setPiiData(null);
                setPiiOpen(true);
                const res = await getBookings({ limit: 100 }).catch(() => ({
                  items: [],
                }));
                const ext = res.items.filter(
                  (b) => b.driver_mode === "EXTERNAL_DRIVER"
                );
                setExtBookings(ext);
                if (ext.length > 0) setPiiBookingId(ext[0].id);
              }}
            >
              <Eye className="h-4 w-4" />
              Lihat PII
            </Button>
            <Button
              variant="outline"
              className="h-10"
              disabled={exporting}
              onClick={async () => {
                setExporting(true);
                try {
                  await exportAuditLogsCSV({
                    module: moduleFilter || undefined,
                    action: actionFilter.trim() || undefined,
                    from: fromFilter
                      ? toRFC3339WithOffset(fromFilter)
                      : undefined,
                    to: toFilter ? toRFC3339WithOffset(toFilter) : undefined,
                  });
                  await loadLogs();
                } catch (err) {
                  setErrorMsg(
                    err instanceof ApiClientError
                      ? err.message
                      : "Gagal mengekspor CSV."
                  );
                } finally {
                  setExporting(false);
                }
              }}
            >
              <Download className="h-4 w-4" />
              {exporting ? "Mengekspor..." : "Ekspor CSV"}
            </Button>
            <Button
              variant="outline"
              className="h-10"
              onClick={loadLogs}
              disabled={loading}
            >
              <RefreshCw
                className={`h-4 w-4 ${loading ? "animate-spin" : ""}`}
              />
              Muat Ulang
            </Button>
          </div>
        }
      >
        {filtersOpen && (
          <div className="space-y-3">
            <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
              <div className="space-y-1">
                <Label htmlFor="aud-module">Modul</Label>
                <Select
                  id="aud-module"
                  value={moduleFilter}
                  onChange={(e) => {
                    setModuleFilter(e.target.value);
                    setPage(1);
                  }}
                >
                  <option value="">Semua Modul</option>
                  <option value="sys">sys</option>
                  <option value="emp">emp</option>
                  <option value="flt">flt</option>
                  <option value="bkg">bkg</option>
                  <option value="ops">ops</option>
                  <option value="geo">geo</option>
                  <option value="aud">aud</option>
                  <option value="rbac">rbac</option>
                  <option value="dynmaster">dynmaster</option>
                  <option value="integration">integration</option>
                </Select>
              </div>
              <div className="space-y-1">
                <Label htmlFor="aud-from">Dari</Label>
                <Input
                  id="aud-from"
                  type="datetime-local"
                  value={fromFilter}
                  onChange={(e) => {
                    setFromFilter(e.target.value);
                    setPage(1);
                  }}
                />
              </div>
              <div className="space-y-1">
                <Label htmlFor="aud-to">Sampai</Label>
                <Input
                  id="aud-to"
                  type="datetime-local"
                  value={toFilter}
                  onChange={(e) => {
                    setToFilter(e.target.value);
                    setPage(1);
                  }}
                />
              </div>
            </div>
            <label className="inline-flex items-center gap-2 text-xs font-medium text-foreground cursor-pointer">
              <input
                type="checkbox"
                checked={onlySensitive}
                onChange={(e) => setOnlySensitive(e.target.checked)}
                className="h-4 w-4 rounded border-border accent-primary"
              />
              Hanya Override / PII Access / Swap Unit
            </label>
          </div>
        )}
      </FilterToolbar>

      {/* Immutable Banner */}
      <div className="flex items-center gap-2.5 rounded-xl border border-primary/25 bg-accent px-4 py-3 text-xs text-foreground">
        <Lock className="h-4 w-4 shrink-0 text-primary" />
        <span>
          <strong className="text-primary">Immutable / Append-Only:</strong>{" "}
          seluruh baris <span className="font-mono">aud_audit_logs</span> dikunci
          trigger <span className="font-mono">trg_aud_audit_logs_immutable</span>.
        </span>
      </div>

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-xl border border-status-overdue/30 bg-status-overdue-soft px-4 py-3 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      <DataTable
        columns={columns}
        data={displayedLogs}
        loading={loading}
        emptyMessage="Belum ada entri audit log untuk filter ini."
        onRowClick={(log) => setSelectedLog(log)}
        pagination={{
          page: meta.page,
          limit: meta.limit,
          total: meta.total,
          onPageChange: (next) => setPage(next),
        }}
      />

      {/* Detail Diff Drawer */}
      <DrawerModal
        open={Boolean(selectedLog)}
        onClose={() => setSelectedLog(null)}
        title={
          selectedLog ? `Audit #${selectedLog.id} — ${selectedLog.action}` : ""
        }
        description={
          selectedLog
            ? `${selectedLog.module.toUpperCase()} · ${selectedLog.entity_type} · ${formatDateTimeID(selectedLog.created_at)}`
            : ""
        }
        size="xl"
      >
        {selectedLog && (
          <div className="space-y-4">
            <div className="rounded-xl bg-primary p-4 text-primary-foreground">
              <div className="grid grid-cols-2 gap-3 text-xs sm:grid-cols-4">
                <div>
                  <p className="text-primary-foreground/75">Actor</p>
                  <p className="font-semibold">{selectedLog.actor_type}</p>
                </div>
                <div>
                  <p className="text-primary-foreground/75">Role</p>
                  <p className="font-semibold">{selectedLog.actor_role || "-"}</p>
                </div>
                <div>
                  <p className="text-primary-foreground/75">Platform</p>
                  <p className="font-semibold">{selectedLog.platform || "-"}</p>
                </div>
                <div>
                  <p className="text-primary-foreground/75">IP Address</p>
                  <p className="font-mono font-semibold tabular-nums">
                    {selectedLog.ip_address || "-"}
                  </p>
                </div>
              </div>
            </div>

            <AuditDiffViewer
              beforeData={selectedLog.before_data}
              afterData={selectedLog.after_data}
              reason={selectedLog.reason}
            />
          </div>
        )}
      </DrawerModal>

      {/* PII Access Drawer */}
      <DrawerModal
        open={piiOpen}
        onClose={() => setPiiOpen(false)}
        title="Akses Data PII EXTERNAL_DRIVER"
        description="Setiap pembukaan dokumen KTP/SIM otomatis mencatat event PII_VIEWED ke aud_audit_logs."
        size="md"
      >
        <div className="space-y-4 text-xs">
          {extBookings.length === 0 ? (
            <p className="rounded-xl border border-border bg-muted p-6 text-center text-muted-foreground">
              Tidak ada booking EXTERNAL_DRIVER saat ini.
            </p>
          ) : (
            <>
              <div className="space-y-1.5">
                <Label htmlFor="pii-booking">Pilih Booking EXTERNAL_DRIVER</Label>
                <Select
                  id="pii-booking"
                  value={piiBookingId}
                  onChange={(e) => setPiiBookingId(e.target.value)}
                >
                  {extBookings.map((b) => (
                    <option key={b.id} value={b.id}>
                      {b.booking_code} — {b.destination}
                    </option>
                  ))}
                </Select>
              </div>
              <Button
                size="sm"
                variant="destructive"
                onClick={async () => {
                  try {
                    const d = await getBookingPII(
                      piiBookingId,
                      "Audit & verifikasi PII via /audit"
                    );
                    setPiiData(d);
                    await loadLogs();
                  } catch (err) {
                    setErrorMsg(
                      err instanceof ApiClientError
                        ? err.message
                        : "Gagal membuka PII."
                    );
                  }
                }}
              >
                <Eye className="h-3.5 w-3.5" />
                Konfirmasi & Buka Data PII
              </Button>
              {piiData && (
                <div className="space-y-1 rounded-xl border border-status-due-soon/40 bg-status-due-soon-soft p-4 font-mono text-[11px] text-foreground">
                  <p>Nama: {piiData.external_driver_name}</p>
                  <p>Hubungan: {piiData.external_driver_relation}</p>
                  <p>Telepon: {piiData.external_driver_phone}</p>
                  <p>No. SIM: {piiData.external_driver_license_no}</p>
                  <p>KTP: {piiData.external_driver_ktp_url}</p>
                  <p>SIM: {piiData.external_driver_sim_url}</p>
                </div>
              )}
            </>
          )}
        </div>
      </DrawerModal>
    </div>
  );
}

export default function AuditPage() {
  return (
    <RouteGuard permission="view:audit">
      <AuditContent />
    </RouteGuard>
  );
}
