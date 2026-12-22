"use client";

import * as React from "react";
import type { ColumnDef } from "@tanstack/react-table";
import { AlertCircle, Plus, RefreshCw } from "lucide-react";
import {
  ApiClientError,
  createIncident,
  createTrafficFine,
  getIncidents,
  getTrafficFines,
  getVehicles,
} from "@/lib/api";
import type { IncidentReport, TrafficFine, Vehicle } from "@/lib/types";
import {
  formatCurrencyIDR,
  formatDateTimeID,
  toLocalDateTimeInputValue,
  toRFC3339WithOffset,
} from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { DataTable } from "@/components/ui/DataTable";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { Textarea } from "@/components/ui/textarea";
import { RouteGuard } from "@/components/domain/RoleContext";

function IncidentsContent() {
  const [tab, setTab] = React.useState<"incidents" | "fines">("incidents");
  const [incidents, setIncidents] = React.useState<IncidentReport[]>([]);
  const [fines, setFines] = React.useState<TrafficFine[]>([]);
  const [vehicles, setVehicles] = React.useState<Vehicle[]>([]);
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  const [incOpen, setIncOpen] = React.useState(false);
  const [fineOpen, setFineOpen] = React.useState(false);
  const [vehId, setVehId] = React.useState("");
  const [incType, setIncType] = React.useState<IncidentReport["incident_type"]>("ACCIDENT");
  const [chronology, setChronology] = React.useState("");
  const [occurredAt, setOccurredAt] = React.useState("");
  const [ticketNo, setTicketNo] = React.useState("");
  const [amount, setAmount] = React.useState("250000");
  const [billedTo, setBilledTo] = React.useState<"COMPANY" | "PERSONAL">("PERSONAL");
  const [saving, setSaving] = React.useState(false);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [incRes, fineRes, vehRes] = await Promise.all([
        getIncidents().catch(() => ({ items: [] })),
        getTrafficFines().catch(() => ({ items: [] })),
        getVehicles({ limit: 100 }),
      ]);
      setIncidents(incRes.items);
      setFines(fineRes.items);
      setVehicles(vehRes.items);
      if (vehRes.items.length > 0 && !vehId) setVehId(vehRes.items[0].id);
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? err.message : "Gagal memuat data insiden & E-TLE.");
    } finally {
      setLoading(false);
    }
  }, [vehId]);

  React.useEffect(() => {
    loadData();
    setOccurredAt(toLocalDateTimeInputValue(new Date()));
  }, [loadData]);

  const vehMap = React.useMemo(() => new Map(vehicles.map((v) => [v.id, v.plate_number])), [vehicles]);

  const handleSaveIncident = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaving(true);
    try {
      await createIncident({
        vehicle_id: vehId,
        incident_type: incType,
        chronology: chronology.trim(),
        occurred_at: toRFC3339WithOffset(occurredAt),
      });
      setIncOpen(false);
      setChronology("");
      await loadData();
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? err.message : "Gagal menyimpan laporan insiden.");
    } finally {
      setSaving(false);
    }
  };

  const handleSaveFine = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaving(true);
    try {
      await createTrafficFine({
        vehicle_id: vehId,
        violation_at: toRFC3339WithOffset(occurredAt),
        ticket_number: ticketNo.trim() || undefined,
        amount: Number(amount) || 0,
        billed_to: billedTo,
      });
      setFineOpen(false);
      setTicketNo("");
      await loadData();
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? err.message : "Gagal menyimpan tilang E-TLE.");
    } finally {
      setSaving(false);
    }
  };

  const incCols = React.useMemo<ColumnDef<IncidentReport, unknown>[]>(
    () => [
      { accessorKey: "incident_type", header: "Jenis", cell: ({ row }) => <StatusBadge status={row.original.incident_type} /> },
      { id: "veh", header: "Unit", cell: ({ row }) => <span className="font-mono text-xs font-semibold tabular-nums">{vehMap.get(row.original.vehicle_id) ?? "-"}</span> },
      { accessorKey: "chronology", header: "Kronologi", cell: ({ row }) => <span className="text-xs line-clamp-2">{row.original.chronology}</span> },
      { accessorKey: "occurred_at", header: "Waktu Kejadian", cell: ({ row }) => <span className="font-mono text-xs tabular-nums">{formatDateTimeID(row.original.occurred_at)}</span> },
    ],
    [vehMap]
  );

  const fineCols = React.useMemo<ColumnDef<TrafficFine, unknown>[]>(
    () => [
      { id: "veh", header: "Unit", cell: ({ row }) => <span className="font-mono text-xs font-semibold tabular-nums">{vehMap.get(row.original.vehicle_id) ?? "-"}</span> },
      { accessorKey: "ticket_number", header: "No. Tilang", cell: ({ row }) => <span className="font-mono text-xs tabular-nums">{row.original.ticket_number || "-"}</span> },
      { accessorKey: "amount", header: "Denda", cell: ({ row }) => <span className="font-mono text-xs font-semibold tabular-nums">{formatCurrencyIDR(row.original.amount)}</span> },
      { accessorKey: "billed_to", header: "Beban", cell: ({ row }) => <span className="text-xs font-medium">{row.original.billed_to}</span> },
      { accessorKey: "status", header: "Status", cell: ({ row }) => <StatusBadge status={row.original.status} /> },
    ],
    [vehMap]
  );

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-xl font-semibold text-foreground">
            Insiden, Klaim Asuransi & Tilang E-TLE
          </h1>
          <p className="text-sm text-muted-foreground">
            Pelaporan kecelakaan/kerusakan lapangan dan penelusuran otomatis peminjam pada surat tilang E-TLE.
          </p>
        </div>
        <div className="flex items-center gap-2">
          <Button variant="outline" size="sm" onClick={loadData} disabled={loading}>
            <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
            Muat Ulang
          </Button>
          {tab === "incidents" ? (
            <Button variant="accent" size="sm" onClick={() => setIncOpen(true)}>
              <Plus className="h-3.5 w-3.5" />
              Lapor Insiden
            </Button>
          ) : (
            <Button variant="accent" size="sm" onClick={() => setFineOpen(true)}>
              <Plus className="h-3.5 w-3.5" />
              Catat Tilang E-TLE
            </Button>
          )}
        </div>
      </div>

      <div className="flex gap-2 border-b border-border pb-2">
        <Button size="sm" variant={tab === "incidents" ? "default" : "ghost"} onClick={() => setTab("incidents")}>
          Insiden ({incidents.length})
        </Button>
        <Button size="sm" variant={tab === "fines" ? "default" : "ghost"} onClick={() => setTab("fines")}>
          Tilang E-TLE ({fines.length})
        </Button>
      </div>

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-md border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      {tab === "incidents" ? (
        <DataTable columns={incCols} data={incidents} loading={loading} emptyMessage="Belum ada laporan insiden." />
      ) : (
        <DataTable columns={fineCols} data={fines} loading={loading} emptyMessage="Belum ada data tilang E-TLE." />
      )}

      <DrawerModal open={incOpen} onClose={() => setIncOpen(false)} title="Lapor Insiden Lapangan" size="md" footer={<><Button variant="outline" onClick={() => setIncOpen(false)}>Batal</Button><Button variant="accent" form="inc-form" type="submit" disabled={saving}>Simpan</Button></>}>
        <form id="inc-form" onSubmit={handleSaveIncident} className="space-y-4">
          <div className="space-y-1.5"><Label>Kendaraan</Label><Select value={vehId} onChange={(e) => setVehId(e.target.value)}>{vehicles.map((v) => <option key={v.id} value={v.id}>{v.plate_number} — {v.model}</option>)}</Select></div>
          <div className="space-y-1.5"><Label>Jenis Insiden</Label><Select value={incType} onChange={(e) => setIncType(e.target.value as IncidentReport["incident_type"])}><option value="ACCIDENT">ACCIDENT</option><option value="BREAKDOWN">BREAKDOWN</option><option value="DAMAGE">DAMAGE</option><option value="THEFT">THEFT</option></Select></div>
          <div className="space-y-1.5"><Label>Waktu Kejadian</Label><Input type="datetime-local" value={occurredAt} onChange={(e) => setOccurredAt(e.target.value)} required /></div>
          <div className="space-y-1.5"><Label>Kronologi</Label><Textarea value={chronology} onChange={(e) => setChronology(e.target.value)} required /></div>
        </form>
      </DrawerModal>

      <DrawerModal open={fineOpen} onClose={() => setFineOpen(false)} title="Catat Tilang E-TLE" size="md" footer={<><Button variant="outline" onClick={() => setFineOpen(false)}>Batal</Button><Button variant="accent" form="fine-form" type="submit" disabled={saving}>Simpan</Button></>}>
        <form id="fine-form" onSubmit={handleSaveFine} className="space-y-4">
          <div className="space-y-1.5"><Label>Kendaraan</Label><Select value={vehId} onChange={(e) => setVehId(e.target.value)}>{vehicles.map((v) => <option key={v.id} value={v.id}>{v.plate_number} — {v.model}</option>)}</Select></div>
          <div className="space-y-1.5"><Label>Waktu Pelanggaran</Label><Input type="datetime-local" value={occurredAt} onChange={(e) => setOccurredAt(e.target.value)} required /></div>
          <div className="space-y-1.5"><Label>Nomor Tilang</Label><Input value={ticketNo} onChange={(e) => setTicketNo(e.target.value)} /></div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5"><Label>Denda (Rp)</Label><Input type="number" value={amount} onChange={(e) => setAmount(e.target.value)} required className="tabular-nums" /></div>
            <div className="space-y-1.5"><Label>Dibebankan Ke</Label><Select value={billedTo} onChange={(e) => setBilledTo(e.target.value as "COMPANY" | "PERSONAL")}><option value="PERSONAL">PERSONAL</option><option value="COMPANY">COMPANY</option></Select></div>
          </div>
        </form>
      </DrawerModal>
    </div>
  );
}

export default function IncidentsPage() {
  return (
    <RouteGuard permission="view:incidents">
      <IncidentsContent />
    </RouteGuard>
  );
}
