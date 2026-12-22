"use client";

import * as React from "react";
import type { ColumnDef } from "@tanstack/react-table";
import { AlertCircle, Edit3, Plus, RefreshCw, Search } from "lucide-react";
import { ApiClientError, createPool, getPools, updatePool } from "@/lib/api";
import type { Pool } from "@/lib/types";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { DataTable } from "@/components/ui/DataTable";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { Textarea } from "@/components/ui/textarea";
import { RouteGuard, useRole } from "@/components/domain/RoleContext";

function PoolsMasterContent() {
  const { can, refreshPools } = useRole();
  const canEdit = can("action:edit_master");

  const [pools, setPools] = React.useState<Pool[]>([]);
  const [search, setSearch] = React.useState("");
  const [statusFilter, setStatusFilter] = React.useState("");
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  const [drawerOpen, setDrawerOpen] = React.useState(false);
  const [editing, setEditing] = React.useState<Pool | null>(null);
  const [saving, setSaving] = React.useState(false);
  const [formError, setFormError] = React.useState<string | null>(null);

  const [code, setCode] = React.useState("");
  const [name, setName] = React.useState("");
  const [address, setAddress] = React.useState("");
  const [latitude, setLatitude] = React.useState("-6.9435");
  const [longitude, setLongitude] = React.useState("107.6512");
  const [radiusMeters, setRadiusMeters] = React.useState("150");
  const [isActive, setIsActive] = React.useState(true);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const list = await getPools();
      setPools(list);
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? err.message : "Gagal memuat lokasi pool.");
    } finally {
      setLoading(false);
    }
  }, []);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  const openCreate = () => {
    setEditing(null);
    setCode("");
    setName("");
    setAddress("");
    setLatitude("-6.9435");
    setLongitude("107.6512");
    setRadiusMeters("150");
    setIsActive(true);
    setFormError(null);
    setDrawerOpen(true);
  };

  const openEdit = (p: Pool) => {
    setEditing(p);
    setCode(p.code);
    setName(p.name);
    setAddress(p.address ?? "");
    setLatitude(String(p.latitude));
    setLongitude(String(p.longitude));
    setRadiusMeters(String(p.radius_meters));
    setIsActive(p.is_active);
    setFormError(null);
    setDrawerOpen(true);
  };

  const handleSave = async (e: React.FormEvent) => {
    e.preventDefault();
    const lat = Number(latitude);
    const lon = Number(longitude);
    const rad = Number(radiusMeters);

    if (!editing && !code.trim()) {
      setFormError("Kode pool wajib diisi.");
      return;
    }
    if (!name.trim()) {
      setFormError("Nama pool wajib diisi.");
      return;
    }
    if (Number.isNaN(lat) || lat < -90 || lat > 90) {
      setFormError("Latitude harus angka di antara -90 dan 90.");
      return;
    }
    if (Number.isNaN(lon) || lon < -180 || lon > 180) {
      setFormError("Longitude harus angka di antara -180 dan 180.");
      return;
    }
    if (Number.isNaN(rad) || rad <= 0) {
      setFormError("Radius check-in harus lebih besar dari 0 meter.");
      return;
    }

    setSaving(true);
    setFormError(null);
    try {
      if (editing) {
        await updatePool(editing.id, {
          name: name.trim(),
          address: address.trim(),
          latitude: lat,
          longitude: lon,
          radius_meters: rad,
          is_active: isActive,
        });
      } else {
        await createPool({
          code: code.trim().toUpperCase(),
          name: name.trim(),
          address: address.trim() || undefined,
          latitude: lat,
          longitude: lon,
          radius_meters: rad,
        });
      }
      setDrawerOpen(false);
      await loadData();
      refreshPools();
    } catch (err) {
      setFormError(err instanceof ApiClientError ? `[${err.code}] ${err.message}` : "Gagal menyimpan pool.");
    } finally {
      setSaving(false);
    }
  };

  const filtered = React.useMemo(() => {
    const q = search.trim().toLowerCase();
    return pools.filter((p) => {
      if (statusFilter === "ACTIVE" && !p.is_active) return false;
      if (statusFilter === "INACTIVE" && p.is_active) return false;
      if (!q) return true;
      return p.code.toLowerCase().includes(q) || p.name.toLowerCase().includes(q);
    });
  }, [pools, search, statusFilter]);

  const columns = React.useMemo<ColumnDef<Pool, unknown>[]>(
    () => [
      {
        accessorKey: "code",
        header: "Kode",
        cell: ({ row }) => (
          <span className="font-mono text-xs font-bold text-foreground tabular-nums">
            {row.original.code}
          </span>
        ),
      },
      {
        accessorKey: "name",
        header: "Nama Pool & Alamat",
        cell: ({ row }) => (
          <div>
            <p className="font-medium text-foreground">{row.original.name}</p>
            <p className="text-xs text-muted-foreground">{row.original.address || "-"}</p>
          </div>
        ),
      },
      {
        id: "coords",
        header: "Koordinat PostGIS (SRID 4326)",
        enableSorting: false,
        cell: ({ row }) => (
          <span className="font-mono text-xs text-muted-foreground tabular-nums">
            {row.original.latitude.toFixed(5)}, {row.original.longitude.toFixed(5)}
          </span>
        ),
      },
      {
        accessorKey: "radius_meters",
        header: "Radius Check-In",
        cell: ({ row }) => (
          <span className="font-mono text-xs font-medium text-foreground tabular-nums">
            {row.original.radius_meters} m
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
            <Button
              size="sm"
              variant="ghost"
              onClick={(e) => {
                e.stopPropagation();
                openEdit(row.original);
              }}
            >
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
            Master Lokasi Pools
          </h1>
          <p className="text-sm text-muted-foreground">
            Titik koordinat PostGIS (SRID 4326) dan radius validasi Check-In unit.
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
              Tambah Pool
            </Button>
          )}
        </div>
      </div>

      <Card className="p-4">
        <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
          <div className="space-y-1 sm:col-span-2">
            <Label htmlFor="pool-search">Cari Kode / Nama Pool</Label>
            <div className="relative">
              <Search className="absolute left-2.5 top-2.5 h-4 w-4 text-muted-subtle" />
              <Input
                id="pool-search"
                className="pl-8"
                placeholder="Mis. POOL-BDG-HQ..."
                value={search}
                onChange={(e) => setSearch(e.target.value)}
              />
            </div>
          </div>
          <div className="space-y-1">
            <Label htmlFor="pool-status">Status</Label>
            <Select
              id="pool-status"
              value={statusFilter}
              onChange={(e) => setStatusFilter(e.target.value)}
            >
              <option value="">Semua Status</option>
              <option value="ACTIVE">Aktif</option>
              <option value="INACTIVE">Nonaktif</option>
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
        data={filtered}
        loading={loading}
        emptyMessage="Belum ada data lokasi pool."
        emptyActionLabel={canEdit ? "Tambah Pool" : undefined}
        onEmptyAction={canEdit ? openCreate : undefined}
      />

      <DrawerModal
        open={drawerOpen}
        onClose={() => setDrawerOpen(false)}
        title={editing ? `Edit Pool ${editing.code}` : "Tambah Lokasi Pool"}
        description="Koordinat disimpan sebagai geography(Point, 4326) di PostGIS."
        size="md"
        footer={
          <>
            <Button variant="outline" onClick={() => setDrawerOpen(false)}>
              Batal
            </Button>
            <Button type="submit" form="pool-form" disabled={saving}>
              {saving ? "Menyimpan..." : "Simpan Pool"}
            </Button>
          </>
        }
      >
        <form id="pool-form" onSubmit={handleSave} className="space-y-4">
          {formError && (
            <div className="rounded-md border border-status-overdue/30 bg-status-overdue-soft p-3 text-xs text-status-overdue">
              {formError}
            </div>
          )}
          <div className="space-y-1.5">
            <Label htmlFor="pf-code">Kode Pool</Label>
            <Input
              id="pf-code"
              value={code}
              onChange={(e) => setCode(e.target.value)}
              disabled={Boolean(editing)}
              placeholder="POOL-JKT-01"
              required
            />
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="pf-name">Nama Pool</Label>
            <Input
              id="pf-name"
              value={name}
              onChange={(e) => setName(e.target.value)}
              placeholder="Pool Kantor Jakarta"
              required
            />
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="pf-address">Alamat Lengkap</Label>
            <Textarea
              id="pf-address"
              value={address}
              onChange={(e) => setAddress(e.target.value)}
              placeholder="Jl. ..."
            />
          </div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label htmlFor="pf-lat">Latitude (-90..90)</Label>
              <Input
                id="pf-lat"
                type="number"
                step="any"
                className="font-mono tabular-nums"
                value={latitude}
                onChange={(e) => setLatitude(e.target.value)}
                required
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="pf-lon">Longitude (-180..180)</Label>
              <Input
                id="pf-lon"
                type="number"
                step="any"
                className="font-mono tabular-nums"
                value={longitude}
                onChange={(e) => setLongitude(e.target.value)}
                required
              />
            </div>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="pf-radius">Radius Validasi Check-In (Meter)</Label>
            <Input
              id="pf-radius"
              type="number"
              min={10}
              className="font-mono tabular-nums"
              value={radiusMeters}
              onChange={(e) => setRadiusMeters(e.target.value)}
              required
            />
          </div>
          {editing && (
            <label className="inline-flex items-center gap-2 text-xs font-medium text-foreground cursor-pointer">
              <input
                type="checkbox"
                checked={isActive}
                onChange={(e) => setIsActive(e.target.checked)}
                className="h-4 w-4 rounded border-border accent-primary"
              />
              Pool aktif digunakan
            </label>
          )}
        </form>
      </DrawerModal>
    </div>
  );
}

export default function MasterPoolsPage() {
  return (
    <RouteGuard permission="view:master">
      <PoolsMasterContent />
    </RouteGuard>
  );
}
