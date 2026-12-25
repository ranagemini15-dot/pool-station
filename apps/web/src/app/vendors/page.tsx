"use client";

import * as React from "react";
import type { ColumnDef } from "@tanstack/react-table";
import Link from "next/link";
import { AlertCircle, CalendarClock, Plus, RefreshCw } from "lucide-react";
import {
  ApiClientError,
  createRentalVendor,
  getRentalVendors,
  getVehicles,
} from "@/lib/api";
import type { RentalVendor, Vehicle } from "@/lib/types";
import { Button } from "@/components/ui/button";
import { DataTable } from "@/components/ui/DataTable";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { Textarea } from "@/components/ui/textarea";
import { RouteGuard, useRole } from "@/components/domain/RoleContext";

function VendorsContent() {
  const { can } = useRole();
  const [vendors, setVendors] = React.useState<RentalVendor[]>([]);
  const [vehicles, setVehicles] = React.useState<Vehicle[]>([]);
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [open, setOpen] = React.useState(false);
  const [name, setName] = React.useState("");
  const [picName, setPicName] = React.useState("");
  const [picPhone, setPicPhone] = React.useState("");
  const [emergencyPhone, setEmergencyPhone] = React.useState("");
  const [slaNotes, setSlaNotes] = React.useState("");
  const [saving, setSaving] = React.useState(false);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [vs, vehs] = await Promise.all([
        getRentalVendors(),
        getVehicles({ ownership_type: "RENTED", limit: 100 }),
      ]);
      setVendors(vs);
      setVehicles(vehs.items);
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? err.message : "Gagal memuat daftar vendor.");
    } finally {
      setLoading(false);
    }
  }, []);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  const countByVendor = React.useMemo(() => {
    const map = new Map<string, number>();
    for (const v of vehicles) {
      if (v.vendor_id) map.set(v.vendor_id, (map.get(v.vendor_id) ?? 0) + 1);
    }
    return map;
  }, [vehicles]);

  const handleSave = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!name.trim()) return;
    setSaving(true);
    try {
      await createRentalVendor({
        name: name.trim(),
        pic_name: picName.trim() || undefined,
        pic_phone: picPhone.trim() || undefined,
        emergency_phone: emergencyPhone.trim() || undefined,
        sla_notes: slaNotes.trim() || undefined,
      });
      setOpen(false);
      setName("");
      setPicName("");
      setPicPhone("");
      setEmergencyPhone("");
      setSlaNotes("");
      await loadData();
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? err.message : "Gagal menyimpan vendor.");
    } finally {
      setSaving(false);
    }
  };

  const columns = React.useMemo<ColumnDef<RentalVendor, unknown>[]>(
    () => [
      {
        accessorKey: "name",
        header: "Nama Vendor / Bengkel",
        cell: ({ row }) => (
          <div>
            <p className="font-semibold text-foreground">{row.original.name}</p>
            <p className="text-xs text-muted-foreground">{row.original.sla_notes || "-"}</p>
          </div>
        ),
      },
      {
        accessorKey: "pic_name",
        header: "PIC & Kontak",
        cell: ({ row }) => (
          <div className="text-xs">
            <p className="font-medium text-foreground">{row.original.pic_name || "-"}</p>
            <p className="font-mono text-muted-foreground tabular-nums">{row.original.pic_phone || "-"}</p>
          </div>
        ),
      },
      {
        accessorKey: "emergency_phone",
        header: "Darurat 24 Jam",
        cell: ({ row }) => (
          <span className="font-mono text-xs text-foreground tabular-nums">
            {row.original.emergency_phone || "-"}
          </span>
        ),
      },
      {
        id: "units",
        header: "Unit Terkait",
        cell: ({ row }) => (
          <span className="font-mono text-xs font-semibold tabular-nums">
            {countByVendor.get(row.original.id) ?? 0} unit
          </span>
        ),
      },
      {
        accessorKey: "is_active",
        header: "Status",
        cell: ({ row }) => (
          <StatusBadge status={row.original.is_active ? "ACTIVE" : "INACTIVE"} />
        ),
      },
    ],
    [countByVendor]
  );

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-xl font-semibold text-foreground">
            Vendor Rental & Bengkel Rekanan
          </h1>
          <p className="text-sm text-muted-foreground">
            Direktori vendor sewa kendaraan, PIC darurat, dan SLA pengganti.
          </p>
        </div>
        <div className="flex items-center gap-2">
          <Button variant="outline" size="sm" onClick={loadData} disabled={loading}>
            <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
            Muat Ulang
          </Button>
          {can("action:edit_master") && (
            <Button variant="accent" size="sm" onClick={() => setOpen(true)}>
              <Plus className="h-3.5 w-3.5" />
              Tambah Vendor
            </Button>
          )}
        </div>
      </div>

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-md border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      {vehicles.some((v) => {
        if (!v.contract_end_date) return false;
        const days = Math.ceil(
          (new Date(`${v.contract_end_date}T00:00:00`).getTime() -
            new Date().setHours(0, 0, 0, 0)) /
            86400000
        );
        return days <= 60;
      }) && (
        <div className="flex flex-wrap items-center justify-between gap-3 rounded-xl border border-status-due-soon/30 bg-status-due-soon-soft px-4 py-3 text-xs">
          <div className="flex items-center gap-2 text-status-due-soon font-medium">
            <CalendarClock className="h-4 w-4 shrink-0" />
            <span>
              Terdapat unit sewa dengan masa kontrak berakhir ≤ 60 hari. Segera lakukan evaluasi & persiapan perpanjangan kontrak.
            </span>
          </div>
          <Link href="/master/fleet">
            <Button size="sm" variant="outline-teal">
              Kelola Perawatan & Kontrak
            </Button>
          </Link>
        </div>
      )}

      <DataTable
        columns={columns}
        data={vendors}
        loading={loading}
        emptyMessage="Belum ada vendor rental terdaftar."
      />

      <DrawerModal
        open={open}
        onClose={() => setOpen(false)}
        title="Tambah Vendor Rental / Bengkel"
        size="md"
        footer={
          <>
            <Button variant="outline" onClick={() => setOpen(false)}>Batal</Button>
            <Button variant="accent" form="vendor-form" type="submit" disabled={saving}>
              {saving ? "Menyimpan..." : "Simpan Vendor"}
            </Button>
          </>
        }
      >
        <form id="vendor-form" onSubmit={handleSave} className="space-y-4">
          <div className="space-y-1.5">
            <Label htmlFor="v-name">Nama Vendor</Label>
            <Input id="v-name" value={name} onChange={(e) => setName(e.target.value)} required />
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="v-pic">Nama PIC</Label>
              <Input id="v-pic" value={picName} onChange={(e) => setPicName(e.target.value)} />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="v-phone">No. Telepon PIC</Label>
              <Input id="v-phone" value={picPhone} onChange={(e) => setPicPhone(e.target.value)} />
            </div>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="v-emg">Kontak Darurat</Label>
            <Input id="v-emg" value={emergencyPhone} onChange={(e) => setEmergencyPhone(e.target.value)} />
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="v-sla">Catatan SLA</Label>
            <Textarea id="v-sla" value={slaNotes} onChange={(e) => setSlaNotes(e.target.value)} />
          </div>
        </form>
      </DrawerModal>
    </div>
  );
}

export default function VendorsPage() {
  return (
    <RouteGuard permission="view:vendors">
      <VendorsContent />
    </RouteGuard>
  );
}
