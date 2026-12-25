"use client";

import * as React from "react";
import Link from "next/link";
import type { ColumnDef } from "@tanstack/react-table";
import { Printer, AlertCircle, AlertTriangle, Eye, RefreshCw, XCircle } from "lucide-react";
import {
  ApiClientError,
  cancelBooking,
  createEmergencyBooking,
  getBookingPII,
  getBookings,
  getEmployees,
  getVehicles,
} from "@/lib/api";
import type { Booking, BookingPIIRecord, Employee, Vehicle } from "@/lib/types";
import {
  formatDateTimeID,
  formatTimeID,
  toLocalDateTimeInputValue,
  toRFC3339WithOffset,
} from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { ConfirmDialog } from "@/components/ui/ConfirmDialog";
import { DataTable } from "@/components/ui/DataTable";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { FilterToolbar } from "@/components/ui/FilterToolbar";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { Textarea } from "@/components/ui/textarea";
import { BookingCreateDialog } from "@/components/domain/BookingCreateDialog";
import { RouteGuard, useRole } from "@/components/domain/RoleContext";

function BookingsContent() {
  const { can } = useRole();
  const [bookings, setBookings] = React.useState<Booking[]>([]);
  const [vehicles, setVehicles] = React.useState<Vehicle[]>([]);
  const [employees, setEmployees] = React.useState<Employee[]>([]);
  const [statusFilter, setStatusFilter] = React.useState("");
  const [search, setSearch] = React.useState("");
  const [filtersOpen, setFiltersOpen] = React.useState(false);
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [createOpen, setCreateOpen] = React.useState(false);

  const [selected, setSelected] = React.useState<Booking | null>(null);
  const [piiData, setPiiData] = React.useState<BookingPIIRecord | null>(null);
  const [cancelTarget, setCancelTarget] = React.useState<Booking | null>(null);
  const [cancelReason, setCancelReason] = React.useState("");
  const [acting, setActing] = React.useState(false);

  // Emergency break-glass modal
  const [emgOpen, setEmgOpen] = React.useState(false);
  const [emgVehId, setEmgVehId] = React.useState("");
  const [emgDest, setEmgDest] = React.useState("");
  const [emgStart, setEmgStart] = React.useState("");
  const [emgEnd, setEmgEnd] = React.useState("");
  const [emgReason, setEmgReason] = React.useState("");
  const [emgError, setEmgError] = React.useState<string | null>(null);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [bkgRes, vehRes, empRes] = await Promise.all([
        getBookings({ status: statusFilter || undefined, limit: 100 }),
        getVehicles({ limit: 100 }),
        getEmployees({ limit: 100 }).catch(() => ({ items: [] as Employee[] })),
      ]);
      setBookings(bkgRes.items);
      setVehicles(vehRes.items);
      setEmployees(empRes.items);
      if (vehRes.items.length > 0 && !emgVehId) {
        setEmgVehId(vehRes.items[0].id);
      }
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? err.message : "Gagal memuat data booking.");
    } finally {
      setLoading(false);
    }
  }, [statusFilter, emgVehId]);

  React.useEffect(() => {
    loadData();
    const now = new Date();
    const end = new Date(now.getTime() + 2 * 3600000);
    setEmgStart(toLocalDateTimeInputValue(now));
    setEmgEnd(toLocalDateTimeInputValue(end));
  }, [loadData]);

  const vehMap = React.useMemo(
    () => new Map(vehicles.map((v) => [v.id, v])),
    [vehicles]
  );
  const empMap = React.useMemo(
    () => new Map(employees.map((e) => [e.id, e])),
    [employees]
  );

  const filteredBookings = React.useMemo(() => {
    const q = search.trim().toLowerCase();
    if (!q) return bookings;
    return bookings.filter((b) => {
      const v = vehMap.get(b.vehicle_id);
      const emp = empMap.get(b.requester_id);
      return (
        b.booking_code.toLowerCase().includes(q) ||
        b.destination.toLowerCase().includes(q) ||
        (v?.plate_number.toLowerCase().includes(q) ?? false) ||
        (emp?.full_name.toLowerCase().includes(q) ?? false)
      );
    });
  }, [bookings, search, vehMap, empMap]);

  const handleEmergencySubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!emgReason.trim()) {
      setEmgError("override_reason wajib diisi untuk break-glass emergency.");
      return;
    }
    setActing(true);
    setEmgError(null);
    try {
      await createEmergencyBooking({
        vehicle_id: emgVehId,
        trip_purpose: "OPERASIONAL",
        driver_mode: "SELF",
        destination: emgDest.trim(),
        passenger_count: 1,
        start_time: toRFC3339WithOffset(emgStart),
        end_time: toRFC3339WithOffset(emgEnd),
        override_reason: emgReason.trim(),
      });
      setEmgOpen(false);
      setEmgDest("");
      setEmgReason("");
      await loadData();
    } catch (err) {
      setEmgError(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal membuat booking darurat."
      );
    } finally {
      setActing(false);
    }
  };

  const handleCancel = async () => {
    if (!cancelTarget || !cancelReason.trim()) return;
    setActing(true);
    try {
      await cancelBooking(cancelTarget.id, cancelReason.trim());
      setCancelTarget(null);
      setSelected(null);
      setCancelReason("");
      await loadData();
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? err.message : "Gagal membatalkan booking.");
    } finally {
      setActing(false);
    }
  };

  const columns = React.useMemo<ColumnDef<Booking, unknown>[]>(
    () => [
      {
        accessorKey: "booking_code",
        header: "Kode",
        cell: ({ row }) => (
          <div className="space-y-1">
            <span className="font-mono text-xs font-bold text-primary tabular-nums">
              {row.original.booking_code}
            </span>
            {row.original.is_emergency && (
              <div>
                <StatusBadge
                  status="OVERDUE"
                  label="EMERGENCY"
                  showDot={false}
                  className="px-1.5 py-0 text-[10px]"
                />
              </div>
            )}
          </div>
        ),
      },
      {
        id: "requester",
        header: "Pemohon",
        cell: ({ row }) => {
          const emp = empMap.get(row.original.requester_id);
          return (
            <div>
              <p className="text-xs font-semibold text-foreground">
                {emp ? emp.full_name : row.original.requester_id.slice(0, 8)}
              </p>
              {emp && (
                <p className="font-mono text-[11px] text-muted-subtle tabular-nums">
                  {emp.employee_id}
                </p>
              )}
            </div>
          );
        },
      },
      {
        id: "vehicle",
        header: "Kendaraan",
        cell: ({ row }) => {
          const v = vehMap.get(row.original.vehicle_id);
          return (
            <div>
              <p className="font-mono text-xs font-semibold text-foreground tabular-nums">
                {v?.plate_number ?? "-"}
              </p>
              <p className="text-[11px] text-muted-foreground">
                {v ? `${v.brand} ${v.model}` : ""}
              </p>
            </div>
          );
        },
      },
      {
        accessorKey: "destination",
        header: "Tujuan & Mode",
        cell: ({ row }) => (
          <div>
            <p className="max-w-[220px] truncate text-sm font-medium text-foreground">
              {row.original.destination}
            </p>
            <p className="text-[11px] text-muted-foreground">
              {row.original.trip_purpose} · {row.original.driver_mode}
            </p>
          </div>
        ),
      },
      {
        accessorKey: "start_time",
        header: "Jadwal",
        cell: ({ row }) => (
          <span className="whitespace-nowrap font-mono text-xs text-muted-foreground tabular-nums">
            {formatDateTimeID(row.original.start_time)} – {formatTimeID(row.original.end_time)}
          </span>
        ),
      },
      {
        accessorKey: "status",
        header: "Status",
        cell: ({ row }) => (
          <div className="space-y-1">
            <StatusBadge status={row.original.status} />
            {row.original.status === "PENDING_APPROVAL" &&
              row.original.pending_step?.step_label && (
                <p className="text-[11px] text-muted-foreground">
                  {row.original.pending_step.step_label}
                </p>
              )}
          </div>
        ),
      },
    ],
    [vehMap, empMap]
  );

  return (
    <div className="space-y-5">
      <FilterToolbar
        title="Motor Pool Bookings"
        count={filteredBookings.length}
        countLabel="booking"
        searchValue={search}
        onSearchChange={setSearch}
        searchPlaceholder="Cari kode booking, pemohon, plat nomor, atau destinasi..."
        onFiltersClick={() => setFiltersOpen((o) => !o)}
        activeFilterCount={statusFilter ? 1 : 0}
        extraActions={
          <div className="flex items-center gap-2">
            <Button
              variant="outline"
              className="h-10"
              onClick={loadData}
              disabled={loading}
            >
              <RefreshCw className={`h-4 w-4 ${loading ? "animate-spin" : ""}`} />
              Muat Ulang
            </Button>
            {can("action:emergency_override") && (
              <Button
                variant="decline"
                className="h-10"
                onClick={() => setEmgOpen(true)}
              >
                <AlertTriangle className="h-4 w-4" />
                Emergency
              </Button>
            )}
          </div>
        }
        primaryAction={
          can("action:create_booking")
            ? {
                label: "Buat Booking",
                onClick: () => setCreateOpen(true),
              }
            : undefined
        }
      >
        {filtersOpen && (
          <div className="max-w-xs space-y-1">
            <Label htmlFor="bkg-filter-status">Filter Status Booking</Label>
            <Select
              id="bkg-filter-status"
              value={statusFilter}
              onChange={(e) => setStatusFilter(e.target.value)}
            >
              <option value="">Semua Status</option>
              <option value="PENDING_APPROVAL">PENDING_APPROVAL</option>
              <option value="APPROVED">APPROVED</option>
              <option value="CHECKED_OUT">CHECKED_OUT</option>
              <option value="CHECKED_IN">CHECKED_IN</option>
              <option value="COMPLETED">COMPLETED</option>
              <option value="REJECTED">REJECTED</option>
              <option value="CANCELLED">CANCELLED</option>
            </Select>
          </div>
        )}
      </FilterToolbar>

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-xl border border-status-overdue/30 bg-status-overdue-soft px-4 py-3 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      <DataTable
        columns={columns}
        data={filteredBookings}
        loading={loading}
        emptyMessage="Belum ada data booking untuk filter ini."
        onRowClick={(b) => {
          setPiiData(null);
          setSelected(b);
        }}
      />

      <BookingCreateDialog open={createOpen} onClose={() => setCreateOpen(false)} onSuccess={loadData} />

      <DrawerModal
        open={Boolean(selected)}
        onClose={() => setSelected(null)}
        title={selected ? `Booking ${selected.booking_code}` : ""}
        description={selected?.destination}
        size="md"
        footer={
          selected &&
          can("action:cancel_booking") &&
          ["DRAFT", "PENDING_APPROVAL", "APPROVED"].includes(selected.status) ? (
            <Button
              variant="decline"
              size="sm"
              onClick={() => {
                setCancelReason("");
                setCancelTarget(selected);
              }}
            >
              <XCircle className="h-3.5 w-3.5" />
              Batalkan Booking
            </Button>
          ) : undefined
        }
      >
        {selected && (
          <div className="space-y-4 text-sm">
            {/* Deep Teal Summary Banner inside Drawer */}
            <div className="rounded-xl bg-primary p-4 text-primary-foreground space-y-2">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <span className="font-mono text-xs font-bold tabular-nums">
                  {selected.booking_code}
                </span>
                <span className="rounded-full bg-card px-1 py-0.5">
                  <StatusBadge status={selected.status} />
                </span>
              </div>
              <p className="font-heading text-base font-bold leading-snug">
                {selected.destination}
              </p>
              {selected.gate_pass_qr && (
                <p className="font-mono text-xs text-primary-foreground/85 tabular-nums">
                  QR Gate Pass: {selected.gate_pass_qr}
                </p>
              )}
            </div>

            <div className="grid grid-cols-2 gap-3 rounded-xl border border-border bg-muted p-3.5 text-xs">
              <div className="col-span-2">
                <p className="text-muted-foreground">Pemohon</p>
                <p className="font-semibold text-foreground">
                  {empMap.get(selected.requester_id)?.full_name ??
                    selected.requester_id}
                </p>
              </div>
              <div>
                <p className="text-muted-foreground">Mode Supir</p>
                <p className="font-semibold text-foreground">{selected.driver_mode}</p>
              </div>
              <div>
                <p className="text-muted-foreground">Keperluan</p>
                <p className="font-semibold text-foreground">{selected.trip_purpose}</p>
              </div>
              <div className="col-span-2">
                <p className="text-muted-foreground">Waktu</p>
                <p className="font-mono font-semibold text-foreground tabular-nums">
                  {formatDateTimeID(selected.start_time)} – {formatDateTimeID(selected.end_time)}
                </p>
              </div>
              {selected.override_reason && (
                <div className="col-span-2">
                  <p className="font-semibold text-status-overdue">Override Reason</p>
                  <p className="text-foreground">{selected.override_reason}</p>
                </div>
              )}
            </div>

            {selected.approvals && selected.approvals.length > 0 && (
              <div className="space-y-2 rounded-xl border border-border p-3.5 text-xs">
                <p className="font-heading font-semibold text-foreground">
                  Tahap Approval & Dispatch
                </p>
                <div className="space-y-1.5">
                  {selected.approvals.map((step) => (
                    <div
                      key={step.id}
                      className="flex flex-wrap items-center justify-between gap-2 rounded-lg bg-muted px-3 py-2"
                    >
                      <div>
                        <p className="font-medium text-foreground">
                          {step.step_order}. {step.step_label || step.stage_type}
                        </p>
                        {step.approver_name && (
                          <p className="text-[11px] text-muted-foreground">
                            {step.approver_name} ({step.approver_role})
                          </p>
                        )}
                      </div>
                      <StatusBadge status={step.decision} showDot={false} />
                    </div>
                  ))}
                </div>
              </div>
            )}

                        {["APPROVED", "CHECKED_OUT", "CHECKED_IN", "COMPLETED"].includes(selected.status) && (
              <div className="space-y-2 rounded-md border border-border bg-secondary/30 p-3 text-xs">
                <p className="font-semibold text-foreground">
                  Dokumen Cetak Resmi (Hard Copy)
                </p>
                <div className="flex flex-wrap gap-2">
                  <Link href={`/bookings/${selected.id}/print?type=SURAT_JALAN`}>
                    <Button size="sm" variant="outline" type="button">
                      <Printer className="h-3.5 w-3.5" />
                      Surat Jalan (A4)
                    </Button>
                  </Link>
                  <Link href={`/bookings/${selected.id}/print?type=GATE_PASS`}>
                    <Button size="sm" variant="outline" type="button">
                      <Printer className="h-3.5 w-3.5" />
                      Gate Pass Security
                    </Button>
                  </Link>
                  {(selected.trip_purpose === "PRIBADI" ||
                    selected.driver_mode === "EXTERNAL_DRIVER") && (
                    <Link href={`/bookings/${selected.id}/print?type=WAIVER`}>
                      <Button size="sm" variant="outline" type="button">
                        <Printer className="h-3.5 w-3.5" />
                        Waiver Fisik
                      </Button>
                    </Link>
                  )}
                </div>
              </div>
            )}

            {selected.driver_mode === "EXTERNAL_DRIVER" && can("action:view_pii") && (
              <div className="space-y-2 rounded-xl border border-status-due-soon/40 bg-status-due-soon-soft p-3.5 text-xs">
                <div className="flex items-center justify-between">
                  <span className="font-semibold text-foreground">Data PII Supir Eksternal</span>
                  <Button
                    size="sm"
                    variant="outline-teal"
                    onClick={async () => {
                      const data = await getBookingPII(selected.id, "Akses via halaman /bookings");
                      setPiiData(data);
                    }}
                  >
                    <Eye className="h-3.5 w-3.5" />
                    Lihat PII (Audit)
                  </Button>
                </div>
                {piiData ? (
                  <div className="space-y-1 rounded-lg border border-border bg-card p-2.5 font-mono text-[11px]">
                    <p>Nama: {piiData.external_driver_name}</p>
                    <p>SIM: {piiData.external_driver_license_no}</p>
                    <p>Telp: {piiData.external_driver_phone}</p>
                  </div>
                ) : (
                  <p className="font-mono text-muted-foreground">
                    SIM: •••••••• (klik tombol untuk membuka & mencatat PII_VIEWED)
                  </p>
                )}
              </div>
            )}
          </div>
        )}
      </DrawerModal>

      <DrawerModal
        open={emgOpen}
        onClose={() => setEmgOpen(false)}
        title="Emergency Override Booking (Break-Glass)"
        description="Langsung berstatus APPROVED tanpa menunggu approval berjenjang. Wajib menyertakan alasan dan tercatat di audit log."
        size="md"
        footer={
          <>
            <Button variant="outline" onClick={() => setEmgOpen(false)}>
              Batal
            </Button>
            <Button variant="destructive" form="emg-form" type="submit" disabled={acting}>
              {acting ? "Memproses..." : "Terbitkan Override"}
            </Button>
          </>
        }
      >
        <form id="emg-form" onSubmit={handleEmergencySubmit} className="space-y-4">
          {emgError && (
            <div className="rounded-lg border border-status-overdue/30 bg-status-overdue-soft p-3 text-xs text-status-overdue">
              {emgError}
            </div>
          )}
          <div className="space-y-1.5">
            <Label htmlFor="emg-veh">Kendaraan</Label>
            <Select id="emg-veh" value={emgVehId} onChange={(e) => setEmgVehId(e.target.value)}>
              {vehicles.map((v) => (
                <option key={v.id} value={v.id}>
                  {v.plate_number} — {v.brand} {v.model} ({v.status})
                </option>
              ))}
            </Select>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="emg-dest">Destinasi</Label>
            <Input
              id="emg-dest"
              value={emgDest}
              onChange={(e) => setEmgDest(e.target.value)}
              required
            />
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="emg-start">Mulai</Label>
              <Input
                id="emg-start"
                type="datetime-local"
                value={emgStart}
                onChange={(e) => setEmgStart(e.target.value)}
                required
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="emg-end">Selesai</Label>
              <Input
                id="emg-end"
                type="datetime-local"
                value={emgEnd}
                onChange={(e) => setEmgEnd(e.target.value)}
                required
              />
            </div>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="emg-reason">Alasan Override (Wajib)</Label>
            <Textarea
              id="emg-reason"
              placeholder="Contoh: Kebutuhan darurat direksi / kondisi medis..."
              value={emgReason}
              onChange={(e) => setEmgReason(e.target.value)}
              required
            />
          </div>
        </form>
      </DrawerModal>

      <ConfirmDialog
        open={Boolean(cancelTarget)}
        onClose={() => setCancelTarget(null)}
        onConfirm={handleCancel}
        loading={acting}
        title="Batalkan Booking"
        description={`Batalkan booking ${cancelTarget?.booking_code}?`}
        confirmLabel="Ya, Batalkan"
        destructive
      >
        <div className="space-y-1.5">
          <Label htmlFor="cancel-reason">Alasan Pembatalan (Wajib)</Label>
          <Textarea
            id="cancel-reason"
            value={cancelReason}
            onChange={(e) => setCancelReason(e.target.value)}
            required
          />
        </div>
      </ConfirmDialog>
    </div>
  );
}

export default function BookingsPage() {
  return (
    <RouteGuard permission="view:bookings">
      <BookingsContent />
    </RouteGuard>
  );
}
