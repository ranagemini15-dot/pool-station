"use client";

import * as React from "react";
import type { ColumnDef } from "@tanstack/react-table";
import { AlertCircle, Plus, RefreshCw, Trash2 } from "lucide-react";
import {
  ApiClientError,
  createCustomFieldDef,
  deleteCustomFieldDef,
  getCustomFieldDefs,
} from "@/lib/api";
import type { CustomFieldDef, CustomFieldEntityType } from "@/lib/types";
import { cn } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { DataTable } from "@/components/ui/DataTable";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { RouteGuard } from "@/components/domain/RoleContext";

const ENTITY_TYPES: CustomFieldEntityType[] = [
  "VEHICLE",
  "BOOKING",
  "ISSUE",
  "WORK_ORDER",
  "EMPLOYEE",
  "VENDOR",
  "INCIDENT",
  "EQUIPMENT",
];

function CustomFieldsContent() {
  const [entityType, setEntityType] = React.useState<CustomFieldEntityType>("VEHICLE");
  const [defs, setDefs] = React.useState<CustomFieldDef[]>([]);
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  const [open, setOpen] = React.useState(false);
  const [fieldKey, setFieldKey] = React.useState("");
  const [label, setLabel] = React.useState("");
  const [dataType, setDataType] = React.useState<CustomFieldDef["data_type"]>("TEXT");
  const [optionsText, setOptionsText] = React.useState("");
  const [isRequired, setIsRequired] = React.useState(false);
  const [showInTable, setShowInTable] = React.useState(false);
  const [saving, setSaving] = React.useState(false);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const list = await getCustomFieldDefs({ entity_type: entityType });
      setDefs(list);
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? err.message : "Gagal memuat definisi custom field.");
    } finally {
      setLoading(false);
    }
  }, [entityType]);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  const handleCreate = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaving(true);
    setErrorMsg(null);
    try {
      await createCustomFieldDef({
        entity_type: entityType,
        field_key: fieldKey.trim().toLowerCase(),
        label: label.trim(),
        data_type: dataType,
        options_json:
          dataType === "SELECT" || dataType === "MULTI_SELECT"
            ? optionsText.split(",").map((s) => s.trim()).filter(Boolean)
            : [],
        is_required: isRequired,
        show_in_table: showInTable,
        show_in_mobile: true,
        sort_order: (defs.length + 1) * 10,
      });
      setOpen(false);
      setFieldKey("");
      setLabel("");
      setOptionsText("");
      await loadData();
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? `[${err.code}] ${err.message}` : "Gagal menyimpan custom field.");
    } finally {
      setSaving(false);
    }
  };

  const columns = React.useMemo<ColumnDef<CustomFieldDef, unknown>[]>(
    () => [
      { accessorKey: "field_key", header: "Key", cell: ({ row }) => <span className="font-mono text-xs font-bold">{row.original.field_key}</span> },
      { accessorKey: "label", header: "Label" },
      { accessorKey: "data_type", header: "Tipe", cell: ({ row }) => <span className="rounded bg-secondary px-1.5 py-0.5 font-mono text-[11px] font-semibold">{row.original.data_type}</span> },
      { accessorKey: "is_required", header: "Wajib", cell: ({ row }) => <StatusBadge status={row.original.is_required ? "OVERDUE" : "OUT_OF_SERVICE"} label={row.original.is_required ? "REQUIRED" : "OPSIONAL"} showDot={false} /> },
      {
        id: "del",
        header: "",
        cell: ({ row }) => (
          <Button
            variant="ghost"
            size="icon"
            className="h-7 w-7"
            onClick={async () => {
              await deleteCustomFieldDef(row.original.id);
              await loadData();
            }}
          >
            <Trash2 className="h-3.5 w-3.5 text-status-overdue" />
          </Button>
        ),
      },
    ],
    [loadData]
  );

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-xl font-semibold text-foreground">
            Custom Field Builder
          </h1>
          <p className="text-sm text-muted-foreground">
            Otomatis dirender oleh DynamicFieldRenderer pada form Kendaraan, Booking, Issue, dan Work Order tanpa ALTER TABLE.
          </p>
        </div>
        <div className="flex items-center gap-2">
          <Button variant="outline" size="sm" onClick={loadData} disabled={loading}>
            <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
            Muat Ulang
          </Button>
          <Button variant="accent" size="sm" onClick={() => setOpen(true)}>
            <Plus className="h-3.5 w-3.5" />
            Tambah Field
          </Button>
        </div>
      </div>

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-md border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      <div className="grid grid-cols-1 gap-5 lg:grid-cols-[240px_1fr]">
        <Card className="p-2 h-fit space-y-0.5">
          {ENTITY_TYPES.map((et) => (
            <button
              key={et}
              type="button"
              onClick={() => setEntityType(et)}
              className={cn(
                "flex w-full rounded-md px-3 py-2 text-left font-mono text-xs font-medium transition-colors",
                entityType === et ? "bg-primary text-primary-foreground" : "text-foreground hover:bg-secondary"
              )}
            >
              {et}
            </button>
          ))}
        </Card>

        <DataTable columns={columns} data={defs} loading={loading} emptyMessage={`Belum ada custom field untuk ${entityType}.`} />
      </div>

      <DrawerModal open={open} onClose={() => setOpen(false)} title={`Tambah Custom Field (${entityType})`} size="md" footer={<><Button variant="outline" onClick={() => setOpen(false)}>Batal</Button><Button variant="accent" form="cf-form" type="submit" disabled={saving}>Simpan</Button></>}>
        <form id="cf-form" onSubmit={handleCreate} className="space-y-4">
          <div className="space-y-1.5"><Label>Field Key (snake_case)</Label><Input placeholder="gps_vendor_id" value={fieldKey} onChange={(e) => setFieldKey(e.target.value)} className="font-mono" required /></div>
          <div className="space-y-1.5"><Label>Label</Label><Input value={label} onChange={(e) => setLabel(e.target.value)} required /></div>
          <div className="space-y-1.5"><Label>Tipe Data</Label><Select value={dataType} onChange={(e) => setDataType(e.target.value as CustomFieldDef["data_type"])}><option value="TEXT">TEXT</option><option value="NUMBER">NUMBER</option><option value="DATE">DATE</option><option value="BOOLEAN">BOOLEAN</option><option value="SELECT">SELECT</option><option value="MULTI_SELECT">MULTI_SELECT</option></Select></div>
          {(dataType === "SELECT" || dataType === "MULTI_SELECT") && (
            <div className="space-y-1.5"><Label>Opsi (pisahkan koma)</Label><Input placeholder="Opsi A, Opsi B, Opsi C" value={optionsText} onChange={(e) => setOptionsText(e.target.value)} required /></div>
          )}
          <div className="flex flex-col gap-2 text-xs">
            <label className="inline-flex items-center gap-2 cursor-pointer"><input type="checkbox" checked={isRequired} onChange={(e) => setIsRequired(e.target.checked)} className="h-4 w-4 accent-primary" />Wajib diisi (is_required)</label>
            <label className="inline-flex items-center gap-2 cursor-pointer"><input type="checkbox" checked={showInTable} onChange={(e) => setShowInTable(e.target.checked)} className="h-4 w-4 accent-primary" />Tampilkan di tabel</label>
          </div>
        </form>
      </DrawerModal>
    </div>
  );
}

export default function CustomFieldsPage() {
  return (
    <RouteGuard permission="view:settings_custom_fields">
      <CustomFieldsContent />
    </RouteGuard>
  );
}
