"use client";

import * as React from "react";
import type { ColumnDef } from "@tanstack/react-table";
import { AlertCircle, Edit3, Plus, RefreshCw, Trash2 } from "lucide-react";
import {
  ApiClientError,
  createReference,
  deleteReference,
  getReferences,
  updateReference,
} from "@/lib/api";
import type { ReferenceItem } from "@/lib/types";
import { cn, formatCurrencyIDR } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { ConfirmDialog } from "@/components/ui/ConfirmDialog";
import { DataTable } from "@/components/ui/DataTable";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { Textarea } from "@/components/ui/textarea";
import { RouteGuard, useRole } from "@/components/domain/RoleContext";

const CATEGORIES = [
  { key: "VEHICLE_CATEGORY", label: "Kategori Armada" },
  { key: "EXPENSE_TYPE", label: "Jenis Biaya" },
  { key: "LEGAL_DOC_TYPE", label: "Dokumen Legal" },
  { key: "OVERRIDE_REASON", label: "Alasan Override" },
  { key: "ISSUE_CATEGORY", label: "Kategori Issue" },
  { key: "FUEL_TYPE", label: "Jenis BBM / EV" },
];

function ReferencesContent() {
  const { can } = useRole();
  const canEdit = can("action:edit_master");

  const [activeCat, setActiveCat] = React.useState(CATEGORIES[0].key);
  const [items, setItems] = React.useState<ReferenceItem[]>([]);
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  const [modalOpen, setModalOpen] = React.useState(false);
  const [editing, setEditing] = React.useState<ReferenceItem | null>(null);
  const [code, setCode] = React.useState("");
  const [label, setLabel] = React.useState("");
  const [desc, setDesc] = React.useState("");
  const [sortOrder, setSortOrder] = React.useState("10");
  const [fuelPrice, setFuelPrice] = React.useState("");
  const [isActive, setIsActive] = React.useState(true);
  const [saving, setSaving] = React.useState(false);
  const [deleteTarget, setDeleteTarget] = React.useState<ReferenceItem | null>(null);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const list = await getReferences({ category: activeCat });
      setItems(list);
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? err.message : "Gagal memuat referensi dinamis.");
    } finally {
      setLoading(false);
    }
  }, [activeCat]);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  const openCreate = () => {
    setEditing(null);
    setCode("");
    setLabel("");
    setDesc("");
    setSortOrder(String((items.length + 1) * 10));
    setFuelPrice("");
    setIsActive(true);
    setModalOpen(true);
  };

  const openEdit = (it: ReferenceItem) => {
    setEditing(it);
    setCode(it.code);
    setLabel(it.label);
    setDesc(it.description || "");
    setSortOrder(String(it.sort_order));
    const metaPrice = Number(it.metadata?.price_per_liter);
    setFuelPrice(Number.isFinite(metaPrice) && metaPrice > 0 ? String(metaPrice) : "");
    setIsActive(it.is_active);
    setModalOpen(true);
  };

  const handleSave = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaving(true);
    setErrorMsg(null);
    try {
      const metadata: Record<string, unknown> = { ...(editing?.metadata ?? {}) };
      if (activeCat === "FUEL_TYPE") {
        const parsed = Number(fuelPrice);
        if (Number.isFinite(parsed) && parsed > 0) {
          metadata.price_per_liter = parsed;
        }
      }
      if (editing) {
        await updateReference(editing.id, {
          label: label.trim(),
          description: desc.trim() || undefined,
          sort_order: Number(sortOrder) || 0,
          is_active: isActive,
          metadata,
        });
      } else {
        await createReference({
          category: activeCat,
          code: code.trim().toUpperCase(),
          label: label.trim(),
          description: desc.trim() || undefined,
          sort_order: Number(sortOrder) || 0,
          is_active: isActive,
          metadata,
        });
      }
      setModalOpen(false);
      await loadData();
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? `[${err.code}] ${err.message}` : "Gagal menyimpan referensi.");
    } finally {
      setSaving(false);
    }
  };

  const handleDelete = async () => {
    if (!deleteTarget) return;
    setSaving(true);
    try {
      await deleteReference(deleteTarget.id);
      setDeleteTarget(null);
      await loadData();
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? `[${err.code}] ${err.message}` : "Gagal menghapus referensi.");
    } finally {
      setSaving(false);
    }
  };

  const columns = React.useMemo<ColumnDef<ReferenceItem, unknown>[]>(
    () => [
      {
        accessorKey: "sort_order",
        header: "Urut",
        cell: ({ row }) => (
          <span className="font-mono text-xs text-muted-foreground tabular-nums">
            {row.original.sort_order}
          </span>
        ),
      },
      {
        accessorKey: "code",
        header: "Kode",
        cell: ({ row }) => (
          <div className="flex items-center gap-1.5">
            <span className="font-mono text-xs font-bold text-foreground">
              {row.original.code}
            </span>
            {row.original.is_system && (
              <span className="rounded bg-secondary px-1.5 py-0.5 text-[10px] font-semibold text-muted-foreground">
                SYSTEM
              </span>
            )}
          </div>
        ),
      },
      {
        accessorKey: "label",
        header: "Label & Deskripsi",
        cell: ({ row }) => (
          <div>
            <p className="font-medium text-foreground">{row.original.label}</p>
            <p className="text-[11px] text-muted-foreground line-clamp-1">
              {row.original.description || "-"}
            </p>
          </div>
        ),
      },
      ...(activeCat === "FUEL_TYPE"
        ? [
            {
              id: "price_per_liter",
              header: "Harga Acuan / Liter",
              cell: ({ row }: { row: { original: ReferenceItem } }) => {
                const p = Number(row.original.metadata?.price_per_liter);
                return (
                  <span className="font-mono text-xs font-semibold text-primary tabular-nums">
                    {Number.isFinite(p) && p > 0 ? formatCurrencyIDR(p) : "-"}
                  </span>
                );
              },
            },
          ]
        : []),
      {
        accessorKey: "is_active",
        header: "Status",
        cell: ({ row }) => (
          <StatusBadge status={row.original.is_active ? "ACTIVE" : "INACTIVE"} />
        ),
      },
      {
        id: "actions",
        header: "",
        enableSorting: false,
        cell: ({ row }) =>
          canEdit ? (
            <div className="flex justify-end gap-1">
              <Button
                variant="ghost"
                size="icon"
                className="h-7 w-7"
                aria-label={`Edit ${row.original.code}`}
                onClick={() => openEdit(row.original)}
              >
                <Edit3 className="h-3.5 w-3.5" />
              </Button>
              <Button
                variant="ghost"
                size="icon"
                className="h-7 w-7"
                disabled={row.original.is_system}
                aria-label={`Hapus ${row.original.code}`}
                title={row.original.is_system ? "Item sistem tidak dapat dihapus" : "Hapus item"}
                onClick={() => setDeleteTarget(row.original)}
              >
                <Trash2 className="h-3.5 w-3.5 text-status-overdue" />
              </Button>
            </div>
          ) : null,
      },
    ],
    [canEdit, activeCat]
  );

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-xl font-semibold text-foreground">
            Master Referensi Dinamis
          </h1>
          <p className="text-sm text-muted-foreground">
            6 kategori dropdown tenant dari sys_reference_items (51 seed item awal).
          </p>
        </div>
        <div className="flex items-center gap-2">
          <Button variant="outline" size="sm" onClick={loadData} disabled={loading}>
            <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
            Muat Ulang
          </Button>
          {canEdit && (
            <Button variant="accent" size="sm" onClick={openCreate}>
              <Plus className="h-3.5 w-3.5" />
              Tambah Item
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

      {/* Split-Pane Layout per DESIGN.md Section 8D */}
      <div className="grid grid-cols-1 gap-5 lg:grid-cols-[260px_1fr]">
        <Card className="p-2 h-fit space-y-0.5">
          {CATEGORIES.map((c) => (
            <button
              key={c.key}
              type="button"
              onClick={() => setActiveCat(c.key)}
              className={cn(
                "flex w-full flex-col rounded-md px-3 py-2 text-left transition-colors",
                activeCat === c.key
                  ? "bg-primary text-primary-foreground"
                  : "text-foreground hover:bg-secondary"
              )}
            >
              <span className="text-sm font-medium">{c.label}</span>
              <span
                className={cn(
                  "font-mono text-[10px]",
                  activeCat === c.key ? "text-primary-foreground/80" : "text-muted-foreground"
                )}
              >
                {c.key}
              </span>
            </button>
          ))}
        </Card>

        <DataTable
          columns={columns}
          data={items}
          loading={loading}
          emptyMessage="Belum ada item referensi pada kategori ini."
        />
      </div>

      <DrawerModal
        open={modalOpen}
        onClose={() => setModalOpen(false)}
        title={editing ? `Edit ${editing.code}` : `Tambah Referensi (${activeCat})`}
        size="md"
        footer={
          <>
            <Button variant="outline" onClick={() => setModalOpen(false)}>Batal</Button>
            <Button variant="accent" form="ref-form" type="submit" disabled={saving}>
              {saving ? "Menyimpan..." : "Simpan"}
            </Button>
          </>
        }
      >
        <form id="ref-form" onSubmit={handleSave} className="space-y-4">
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label>Kode</Label>
              <Input value={code} onChange={(e) => setCode(e.target.value)} disabled={Boolean(editing)} className="font-mono uppercase" required />
            </div>
            <div className="space-y-1.5">
              <Label>Urutan</Label>
              <Input type="number" value={sortOrder} onChange={(e) => setSortOrder(e.target.value)} className="tabular-nums" />
            </div>
          </div>
          <div className="space-y-1.5">
            <Label>Label</Label>
            <Input value={label} onChange={(e) => setLabel(e.target.value)} required />
          </div>
          {activeCat === "FUEL_TYPE" && (
            <div className="space-y-1.5">
              <Label htmlFor="ref-fuel-price">Harga Acuan / Liter (Rp)</Label>
              <Input
                id="ref-fuel-price"
                type="number"
                min={0}
                value={fuelPrice}
                onChange={(e) => setFuelPrice(e.target.value)}
                placeholder="Contoh: 10000"
                className="font-mono tabular-nums"
              />
              <p className="text-[11px] text-muted-foreground">
                Dipakai otomatis saat input bon BBM di Web &amp; Mobile bila kolom liter dikosongkan.
              </p>
            </div>
          )}
          <div className="space-y-1.5">
            <Label>Deskripsi</Label>
            <Textarea value={desc} onChange={(e) => setDesc(e.target.value)} />
          </div>
          <label className="inline-flex items-center gap-2 text-xs font-medium cursor-pointer">
            <input type="checkbox" checked={isActive} onChange={(e) => setIsActive(e.target.checked)} className="h-4 w-4 accent-primary" />
            Aktif ditampilkan pada dropdown
          </label>
        </form>
      </DrawerModal>

      <ConfirmDialog
        open={Boolean(deleteTarget)}
        onClose={() => setDeleteTarget(null)}
        onConfirm={handleDelete}
        loading={saving}
        title="Hapus Item Referensi"
        description={`Hapus item ${deleteTarget?.code} (${deleteTarget?.label})?`}
        confirmLabel="Hapus"
        destructive
      />
    </div>
  );
}

export default function ReferencesPage() {
  return (
    <RouteGuard permission="view:master">
      <ReferencesContent />
    </RouteGuard>
  );
}
