"use client";

import * as React from "react";
import type { ColumnDef } from "@tanstack/react-table";
import { AlertCircle, Edit3, Plus, RefreshCw } from "lucide-react";
import {
  ApiClientError,
  createInspectionTemplate,
  getInspectionTemplates,
  updateInspectionTemplate,
} from "@/lib/api";
import type { InspectionTemplate, VehicleCategory } from "@/lib/types";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { DataTable } from "@/components/ui/DataTable";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { RouteGuard, useRole } from "@/components/domain/RoleContext";

const CATEGORIES: VehicleCategory[] = [
  "MPV",
  "SUV",
  "SEDAN",
  "PICKUP",
  "BOX",
  "MOTORCYCLE",
  "EV",
];

function InspectionTemplatesContent() {
  const { can } = useRole();
  const canEdit = can("action:edit_master");

  const [items, setItems] = React.useState<InspectionTemplate[]>([]);
  const [catFilter, setCatFilter] = React.useState("");
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  const [drawerOpen, setDrawerOpen] = React.useState(false);
  const [editing, setEditing] = React.useState<InspectionTemplate | null>(null);
  const [category, setCategory] = React.useState<VehicleCategory>("MPV");
  const [itemCode, setItemCode] = React.useState("");
  const [itemLabel, setItemLabel] = React.useState("");
  const [sortOrder, setSortOrder] = React.useState("10");
  const [isRequired, setIsRequired] = React.useState(true);
  const [isActive, setIsActive] = React.useState(true);
  const [saving, setSaving] = React.useState(false);
  const [formError, setFormError] = React.useState<string | null>(null);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const list = await getInspectionTemplates({
        vehicle_category: catFilter || undefined,
        include_inactive: true,
      });
      setItems(list);
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal memuat template checklist."
      );
    } finally {
      setLoading(false);
    }
  }, [catFilter]);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  const openCreate = () => {
    setEditing(null);
    setCategory("MPV");
    setItemCode("");
    setItemLabel("");
    setSortOrder("10");
    setIsRequired(true);
    setIsActive(true);
    setFormError(null);
    setDrawerOpen(true);
  };

  const openEdit = (t: InspectionTemplate) => {
    setEditing(t);
    setCategory(t.vehicle_category);
    setItemCode(t.item_code);
    setItemLabel(t.item_label);
    setSortOrder(String(t.sort_order));
    setIsRequired(t.is_required);
    setIsActive(t.is_active);
    setFormError(null);
    setDrawerOpen(true);
  };

  const handleSave = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!editing && !itemCode.trim()) {
      setFormError("Kode item wajib diisi.");
      return;
    }
    if (!itemLabel.trim()) {
      setFormError("Label item wajib diisi.");
      return;
    }
    setSaving(true);
    setFormError(null);
    try {
      if (editing) {
        await updateInspectionTemplate(editing.id, {
          item_label: itemLabel.trim(),
          sort_order: Number(sortOrder) || 0,
          is_required: isRequired,
          is_active: isActive,
        });
      } else {
        await createInspectionTemplate({
          vehicle_category: category,
          item_code: itemCode.trim().toUpperCase(),
          item_label: itemLabel.trim(),
          sort_order: Number(sortOrder) || 0,
          is_required: isRequired,
          is_active: isActive,
        });
      }
      setDrawerOpen(false);
      await loadData();
    } catch (err) {
      setFormError(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal menyimpan template."
      );
    } finally {
      setSaving(false);
    }
  };

  const columns = React.useMemo<ColumnDef<InspectionTemplate, unknown>[]>(
    () => [
      {
        accessorKey: "vehicle_category",
        header: "Kategori",
        cell: ({ row }) => (
          <span className="rounded bg-secondary px-2 py-0.5 font-mono text-[11px] font-semibold text-foreground">
            {row.original.vehicle_category}
          </span>
        ),
      },
      {
        accessorKey: "item_code",
        header: "Kode Item",
        cell: ({ row }) => (
          <span className="font-mono text-xs font-semibold tabular-nums">
            {row.original.item_code}
          </span>
        ),
      },
      { accessorKey: "item_label", header: "Label Checklist" },
      {
        accessorKey: "is_required",
        header: "Wajib",
        cell: ({ row }) =>
          row.original.is_required ? (
            <StatusBadge status="DUE_SOON" label="Wajib" showDot={false} />
          ) : (
            <span className="text-xs text-muted-foreground">Opsional</span>
          ),
      },
      {
        accessorKey: "sort_order",
        header: "Urutan",
        cell: ({ row }) => (
          <span className="font-mono text-xs tabular-nums">
            {row.original.sort_order}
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
      {
        id: "actions",
        header: "Aksi",
        enableSorting: false,
        cell: ({ row }) =>
          canEdit ? (
            <Button size="sm" variant="ghost" onClick={() => openEdit(row.original)}>
              <Edit3 className="h-3.5 w-3.5" />
              Edit
            </Button>
          ) : (
            <span className="text-xs text-muted-subtle">Read-only</span>
          ),
      },
    ],
    [canEdit]
  );

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-xl font-semibold text-foreground">
            Master Template Checklist Serah Terima
          </h1>
          <p className="text-sm text-muted-foreground">
            Item inspeksi dinamis berdasarkan kategori kendaraan untuk Check-Out/In QR.
          </p>
        </div>
        <div className="flex items-center gap-2">
          <Button variant="outline" size="sm" onClick={loadData} disabled={loading}>
            <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
            Muat Ulang
          </Button>
          {canEdit && (
            <Button size="sm" variant="accent" onClick={openCreate}>
              <Plus className="h-3.5 w-3.5" />
              Tambah Item
            </Button>
          )}
        </div>
      </div>

      <Card className="p-4">
        <div className="max-w-xs space-y-1">
          <Label>Filter Kategori Kendaraan</Label>
          <Select value={catFilter} onChange={(e) => setCatFilter(e.target.value)}>
            <option value="">Semua Kategori</option>
            {CATEGORIES.map((c) => (
              <option key={c} value={c}>{c}</option>
            ))}
          </Select>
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
        data={items}
        loading={loading}
        emptyMessage="Belum ada item checklist."
        emptyActionLabel={canEdit ? "Tambah Item" : undefined}
        onEmptyAction={canEdit ? openCreate : undefined}
      />

      <DrawerModal
        open={drawerOpen}
        onClose={() => setDrawerOpen(false)}
        title={editing ? `Edit ${editing.item_code}` : "Tambah Item Checklist"}
        size="md"
        footer={
          <>
            <Button variant="outline" onClick={() => setDrawerOpen(false)}>Batal</Button>
            <Button type="submit" form="tmpl-form" disabled={saving}>
              {saving ? "Menyimpan..." : "Simpan"}
            </Button>
          </>
        }
      >
        <form id="tmpl-form" onSubmit={handleSave} className="space-y-3.5">
          {formError && (
            <p className="rounded bg-status-overdue-soft p-2.5 text-xs text-status-overdue">
              {formError}
            </p>
          )}
          <div className="space-y-1">
            <Label>Kategori Kendaraan</Label>
            <Select
              value={category}
              disabled={Boolean(editing)}
              onChange={(e) => setCategory(e.target.value as VehicleCategory)}
            >
              {CATEGORIES.map((c) => (
                <option key={c} value={c}>{c}</option>
              ))}
            </Select>
          </div>
          <div className="space-y-1">
            <Label>Kode Item</Label>
            <Input
              value={itemCode}
              disabled={Boolean(editing)}
              onChange={(e) => setItemCode(e.target.value)}
              placeholder="EV_CHARGER_CABLE"
              required
            />
          </div>
          <div className="space-y-1">
            <Label>Label Checklist</Label>
            <Input
              value={itemLabel}
              onChange={(e) => setItemLabel(e.target.value)}
              placeholder="Kabel Charger Portable tersedia"
              required
            />
          </div>
          <div className="space-y-1">
            <Label>Urutan Tampil</Label>
            <Input
              type="number"
              className="font-mono tabular-nums"
              value={sortOrder}
              onChange={(e) => setSortOrder(e.target.value)}
            />
          </div>
          <div className="space-y-2 pt-1 text-xs">
            <label className="flex items-center gap-2 cursor-pointer">
              <input
                type="checkbox"
                checked={isRequired}
                onChange={(e) => setIsRequired(e.target.checked)}
                className="h-4 w-4 accent-primary"
              />
              Wajib dicentang saat serah terima
            </label>
            <label className="flex items-center gap-2 cursor-pointer">
              <input
                type="checkbox"
                checked={isActive}
                onChange={(e) => setIsActive(e.target.checked)}
                className="h-4 w-4 accent-primary"
              />
              Aktif ditampilkan di aplikasi Mobile
            </label>
          </div>
        </form>
      </DrawerModal>
    </div>
  );
}

export default function MasterInspectionTemplatesPage() {
  return (
    <RouteGuard permission="view:master">
      <InspectionTemplatesContent />
    </RouteGuard>
  );
}
