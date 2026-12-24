"use client";

import * as React from "react";
import type { ColumnDef } from "@tanstack/react-table";
import {
  AlertCircle,
  ArrowRightLeft,
  Boxes,
  CheckCircle2,
  Database,
  Eye,
  Play,
  Plus,
  QrCode,
  RefreshCw,
  RotateCcw,
  ScanLine,
  Send,
  UploadCloud,
} from "lucide-react";
import { ApiClientError, getEmployees, getPools } from "@/lib/api";
import {
  AssetApiError,
  createAsset,
  createOpnameSession,
  getAssetByQR,
  getOpnameSessionDetail,
  listAssets,
  listERPOutbox,
  listOpnameSessions,
  processERPOutboxNow,
  queueAssetERPAction,
  recordOpnameScan,
  replayERPOutbox,
  syncAssetsFromERP,
  updateAsset,
  updateOpnameSessionStatus,
  type AssetClass,
  type AssetConditionStatus,
  type AssetItem,
  type AssetOperationalStatus,
  type CreateAssetInput,
  type ERPOutboxEventType,
  type ERPOutboxItem,
  type OpnameScanItem,
  type OpnameSessionDetail,
  type OpnameSessionItem,
} from "@/lib/asset-api";
import type { Employee, Pool } from "@/lib/types";
import { formatDateTimeID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { DataTable } from "@/components/ui/DataTable";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { FilterToolbar } from "@/components/ui/FilterToolbar";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { Textarea } from "@/components/ui/textarea";
import { RouteGuard, useRole } from "@/components/domain/RoleContext";

const ASSET_CLASSES: Array<{ value: AssetClass; label: string }> = [
  { value: "VEHICLE", label: "Kendaraan (VEHICLE)" },
  { value: "MACHINERY", label: "Mesin (MACHINERY)" },
  { value: "IT_DEVICE", label: "Perangkat IT (IT_DEVICE)" },
  { value: "EQUIPMENT", label: "Perlengkapan (EQUIPMENT)" },
  { value: "FURNITURE", label: "Furnitur (FURNITURE)" },
  { value: "BUILDING", label: "Bangunan (BUILDING)" },
];

const ASSET_STATUSES: AssetOperationalStatus[] = [
  "PENDING_ONBOARDING",
  "ACTIVE",
  "IN_USE",
  "MAINTENANCE",
  "RETURNED",
  "RETIRED",
  "LOST",
];

const CONDITION_STATUSES: AssetConditionStatus[] = [
  "GOOD",
  "MINOR_DAMAGE",
  "MAJOR_DAMAGE",
  "UNUSABLE",
];

const SAMPLE_ERP_SYNC_JSON = JSON.stringify(
  [
    {
      asset_code: "MCH-GENSET-001",
      name: "Genset Cummins 150 KVA (Gedung Pusat)",
      asset_class: "MACHINERY",
      erp_ass_oid: "99999999-9999-9999-9999-999999990001",
      erp_ass_id: 104501,
      erp_dom_id: 1,
      erp_en_id: 10,
      erp_loc_id: 201,
      erp_emp_dept_id: 30,
      erp_fabk_id: 1,
      acquisition_cost: 325000000,
      book_value: 260000000,
      monthly_depreciation: 5416667,
      notes: "Sync contoh dari ass_mstr + assbk_mstr + mch_mstr",
    },
  ],
  null,
  2
);

function formatIDR(amount: number): string {
  return new Intl.NumberFormat("id-ID", {
    style: "currency",
    currency: "IDR",
    maximumFractionDigits: 0,
  }).format(Number.isFinite(amount) ? amount : 0);
}

function formatErr(err: unknown, fallback: string): string {
  if (err instanceof AssetApiError) return `[${err.code}] ${err.message}`;
  if (err instanceof ApiClientError) return `[${err.code}] ${err.message}`;
  return fallback;
}

function AssetsPageContent() {
  const { can, activePoolId } = useRole();
  const canManageAssets = can("action:manage_assets");
  const canExecuteOpname = can("action:execute_opname");
  const canViewOutbox = can("view:erp_sync");
  const canManageErpSync = can("action:manage_erp_sync");

  const [tab, setTab] = React.useState<"register" | "opname" | "outbox">("register");
  const [search, setSearch] = React.useState("");
  const [classFilter, setClassFilter] = React.useState("");
  const [statusFilter, setStatusFilter] = React.useState("");
  const [outboxStatusFilter, setOutboxStatusFilter] = React.useState("");

  const [assets, setAssets] = React.useState<AssetItem[]>([]);
  const [opnameSessions, setOpnameSessions] = React.useState<OpnameSessionItem[]>([]);
  const [outboxItems, setOutboxItems] = React.useState<ERPOutboxItem[]>([]);
  const [pools, setPools] = React.useState<Pool[]>([]);
  const [employees, setEmployees] = React.useState<Employee[]>([]);
  const [loading, setLoading] = React.useState(true);
  const [saving, setSaving] = React.useState(false);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [successMsg, setSuccessMsg] = React.useState<string | null>(null);

  // Create Asset Drawer
  const [createOpen, setCreateOpen] = React.useState(false);
  const [newCode, setNewCode] = React.useState("");
  const [newQr, setNewQr] = React.useState("");
  const [newName, setNewName] = React.useState("");
  const [newClass, setNewClass] = React.useState<AssetClass>("MACHINERY");
  const [newPool, setNewPool] = React.useState("");
  const [newCustodian, setNewCustodian] = React.useState("");
  const [newLocNote, setNewLocNote] = React.useState("");
  const [newAcqCost, setNewAcqCost] = React.useState("0");
  const [newBookVal, setNewBookVal] = React.useState("0");
  const [newDeprec, setNewDeprec] = React.useState("0");
  const [newNotes, setNewNotes] = React.useState("");

  // Inspect / Edit / ERP Action Drawer
  const [selectedAsset, setSelectedAsset] = React.useState<AssetItem | null>(null);
  const [editStatus, setEditStatus] = React.useState<AssetOperationalStatus>("ACTIVE");
  const [editCondition, setEditCondition] = React.useState<AssetConditionStatus>("GOOD");
  const [editPool, setEditPool] = React.useState("");
  const [editCustodian, setEditCustodian] = React.useState("");
  const [editLocNote, setEditLocNote] = React.useState("");

  const [erpActionType, setErpActionType] =
    React.useState<ERPOutboxEventType>("ASSET_TRANSFER");
  const [erpReason, setErpReason] = React.useState("");
  const [erpTargetPool, setErpTargetPool] = React.useState("");
  const [erpTargetCustodian, setErpTargetCustodian] = React.useState("");
  const [erpDeptTo, setErpDeptTo] = React.useState("");
  const [erpReasonCode, setErpReasonCode] = React.useState("");

  // Sync Batch ERP Drawer
  const [syncOpen, setSyncOpen] = React.useState(false);
  const [syncJsonText, setSyncJsonText] = React.useState(SAMPLE_ERP_SYNC_JSON);

  // Create Opname Session Drawer
  const [opnCreateOpen, setOpnCreateOpen] = React.useState(false);
  const [opnTitle, setOpnTitle] = React.useState("");
  const [opnPool, setOpnPool] = React.useState("");
  const [opnNotes, setOpnNotes] = React.useState("");

  // Opname Detail & Scan Drawer
  const [opnDetail, setOpnDetail] = React.useState<OpnameSessionDetail | null>(null);
  const [opnDetailLoading, setOpnDetailLoading] = React.useState(false);
  const [scanQrInput, setScanQrInput] = React.useState("");
  const [scanAssetId, setScanAssetId] = React.useState("");
  const [scanAssetHint, setScanAssetHint] = React.useState<string | null>(null);
  const [scanFoundStatus, setScanFoundStatus] =
    React.useState<OpnameScanItem["found_status"]>("MATCH");
  const [scanCondition, setScanCondition] =
    React.useState<AssetConditionStatus>("GOOD");
  const [scanAutoQueue, setScanAutoQueue] = React.useState(false);
  const [scanNotes, setScanNotes] = React.useState("");

  // Outbox JSON Inspector Drawer
  const [selectedOutbox, setSelectedOutbox] = React.useState<ERPOutboxItem | null>(null);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [assetRes, sessList, poolList, empRes, outboxRes] = await Promise.all([
        listAssets({
          pool_id: activePoolId || undefined,
          limit: 200,
        }),
        listOpnameSessions().catch(() => [] as OpnameSessionItem[]),
        getPools().catch(() => [] as Pool[]),
        getEmployees({ limit: 100 }).catch(() => ({ items: [] as Employee[] })),
        canViewOutbox
          ? listERPOutbox({ limit: 100 }).catch(() => ({
              items: [] as ERPOutboxItem[],
              total: 0,
              page: 1,
              limit: 100,
            }))
          : Promise.resolve({
              items: [] as ERPOutboxItem[],
              total: 0,
              page: 1,
              limit: 100,
            }),
      ]);

      setAssets(assetRes.items);
      setOpnameSessions(sessList);
      setPools(poolList);
      setEmployees(empRes.items);
      setOutboxItems(outboxRes.items);
    } catch (err) {
      setErrorMsg(formatErr(err, "Gagal memuat data EAM Asset Register."));
    } finally {
      setLoading(false);
    }
  }, [activePoolId, canViewOutbox]);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  const poolMap = React.useMemo(
    () => new Map(pools.map((p) => [p.id, `${p.code}  ${p.name}`])),
    [pools]
  );
  const empMap = React.useMemo(
    () => new Map(employees.map((e) => [e.id, e.full_name])),
    [employees]
  );

  const openAssetDetail = React.useCallback((item: AssetItem) => {
    setSelectedAsset(item);
    setEditStatus(item.operational_status);
    setEditCondition(item.condition_status);
    setEditPool(item.pool_id ?? "");
    setEditCustodian(item.custodian_user_id ?? "");
    setEditLocNote(item.location_note ?? "");
    setErpActionType("ASSET_TRANSFER");
    setErpReason("");
    setErpTargetPool(item.pool_id ?? "");
    setErpTargetCustodian(item.custodian_user_id ?? "");
    setErpDeptTo(item.erp_emp_dept_id ? String(item.erp_emp_dept_id) : "");
    setErpReasonCode("");
    setErrorMsg(null);
    setSuccessMsg(null);
  }, []);

  const openOpnameDetail = React.useCallback(async (sessionId: string) => {
    setOpnDetailLoading(true);
    setErrorMsg(null);
    try {
      const detail = await getOpnameSessionDetail(sessionId);
      setOpnDetail(detail);
      setScanQrInput("");
      setScanAssetId("");
      setScanAssetHint(null);
      setScanFoundStatus("MATCH");
      setScanCondition("GOOD");
      setScanAutoQueue(false);
      setScanNotes("");
    } catch (err) {
      setErrorMsg(formatErr(err, "Gagal memuat detail sesi opname."));
    } finally {
      setOpnDetailLoading(false);
    }
  }, []);

  const handleCreateAsset = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaving(true);
    setErrorMsg(null);
    setSuccessMsg(null);
    try {
      await createAsset({
        asset_code: newCode.trim().toUpperCase(),
        qr_code: newQr.trim() || undefined,
        name: newName.trim(),
        asset_class: newClass,
        pool_id: newPool || null,
        custodian_user_id: newCustodian || null,
        location_note: newLocNote.trim() || null,
        acquisition_cost: Number(newAcqCost) || 0,
        book_value: Number(newBookVal) || 0,
        monthly_depreciation: Number(newDeprec) || 0,
        notes: newNotes.trim() || null,
      });
      setCreateOpen(false);
      setNewCode("");
      setNewQr("");
      setNewName("");
      setNewLocNote("");
      setNewNotes("");
      setSuccessMsg("Aset operasional baru berhasil didaftarkan.");
      await loadData();
    } catch (err) {
      setErrorMsg(formatErr(err, "Gagal mendaftarkan aset."));
    } finally {
      setSaving(false);
    }
  };

  const handleUpdateAsset = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!selectedAsset) return;
    setSaving(true);
    setErrorMsg(null);
    setSuccessMsg(null);
    try {
      const updated = await updateAsset(selectedAsset.id, {
        operational_status: editStatus,
        condition_status: editCondition,
        pool_id: editPool || null,
        custodian_user_id: editCustodian || null,
        location_note: editLocNote.trim() || null,
      });
      setSelectedAsset(updated);
      setSuccessMsg(`Atribut operasional ${updated.asset_code} berhasil disimpan.`);
      await loadData();
    } catch (err) {
      setErrorMsg(formatErr(err, "Gagal memperbarui aset."));
    } finally {
      setSaving(false);
    }
  };

  const handleQueueErpAction = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!selectedAsset) return;
    setSaving(true);
    setErrorMsg(null);
    setSuccessMsg(null);
    try {
      const out = await queueAssetERPAction(selectedAsset.id, {
        event_type: erpActionType,
        target_pool_id: erpTargetPool || null,
        target_custodian_user_id: erpTargetCustodian || null,
        erp_dept_id_to: erpDeptTo ? Number(erpDeptTo) : null,
        asrtrd_reason: erpReasonCode ? Number(erpReasonCode) : null,
        reason: erpReason.trim(),
      });
      setErpReason("");
      setSuccessMsg(
        `Perintah ${out.event_type} berhasil masuk antrean sys_erp_outbox (${out.idempotency_key}).`
      );
      await loadData();
    } catch (err) {
      setErrorMsg(formatErr(err, "Gagal mengirim perintah ke ERP Outbox."));
    } finally {
      setSaving(false);
    }
  };

  const handleSyncErpBatch = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaving(true);
    setErrorMsg(null);
    setSuccessMsg(null);
    try {
      const parsed = JSON.parse(syncJsonText) as CreateAssetInput[];
      if (!Array.isArray(parsed) || parsed.length === 0) {
        throw new Error("JSON harus berupa array berisi minimal 1 objek aset.");
      }
      const res = await syncAssetsFromERP(parsed);
      setSyncOpen(false);
      setSuccessMsg(
        `Sync ERP selesai: ${res.processed} diproses (${res.created} baru, ${res.updated} diperbarui).`
      );
      await loadData();
    } catch (err) {
      setErrorMsg(
        err instanceof Error && !(err instanceof AssetApiError)
          ? err.message
          : formatErr(err, "Gagal memproses batch sync ERP.")
      );
    } finally {
      setSaving(false);
    }
  };

  const handleCreateOpname = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaving(true);
    setErrorMsg(null);
    setSuccessMsg(null);
    try {
      const created = await createOpnameSession({
        title: opnTitle.trim(),
        pool_id: opnPool || null,
        notes: opnNotes.trim() || null,
      });
      setOpnCreateOpen(false);
      setOpnTitle("");
      setOpnNotes("");
      setSuccessMsg(`Sesi opname ${created.session_code} berhasil dibuat.`);
      await loadData();
      await openOpnameDetail(created.id);
    } catch (err) {
      setErrorMsg(formatErr(err, "Gagal membuat sesi opname."));
    } finally {
      setSaving(false);
    }
  };

  const handleLookupQr = async () => {
    if (!scanQrInput.trim()) return;
    setErrorMsg(null);
    try {
      const found = await getAssetByQR(scanQrInput.trim());
      setScanAssetId(found.id);
      setScanAssetHint(`${found.asset_code}  ${found.name} (${found.asset_class})`);
    } catch (err) {
      setScanAssetHint(null);
      setErrorMsg(formatErr(err, "QR aset tidak ditemukan."));
    }
  };

  const handleRecordScan = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!opnDetail) return;
    if (!scanAssetId && !scanQrInput.trim()) {
      setErrorMsg("Isi QR Code atau pilih aset terlebih dahulu.");
      return;
    }
    setSaving(true);
    setErrorMsg(null);
    setSuccessMsg(null);
    try {
      const sc = await recordOpnameScan(opnDetail.session.id, {
        asset_id: scanAssetId || undefined,
        qr_code: !scanAssetId ? scanQrInput.trim() : undefined,
        found_status: scanFoundStatus,
        condition_status: scanCondition,
        auto_queue_erp_outbox: scanAutoQueue,
        notes: scanNotes.trim() || null,
      });
      setScanQrInput("");
      setScanAssetId("");
      setScanAssetHint(null);
      setScanNotes("");
      setSuccessMsg(`Scan ${sc.asset_code || sc.asset_id} dicatat (${sc.found_status}).`);
      await openOpnameDetail(opnDetail.session.id);
      await loadData();
    } catch (err) {
      setErrorMsg(formatErr(err, "Gagal mencatat scan opname."));
    } finally {
      setSaving(false);
    }
  };

  const handleCompleteOpname = async () => {
    if (!opnDetail) return;
    setSaving(true);
    setErrorMsg(null);
    try {
      await updateOpnameSessionStatus(opnDetail.session.id, "COMPLETED");
      setSuccessMsg(`Sesi opname ${opnDetail.session.session_code} ditandai COMPLETED.`);
      await openOpnameDetail(opnDetail.session.id);
      await loadData();
    } catch (err) {
      setErrorMsg(formatErr(err, "Gagal menyelesaikan sesi opname."));
    } finally {
      setSaving(false);
    }
  };

  const handleProcessOutbox = async () => {
    setSaving(true);
    setErrorMsg(null);
    setSuccessMsg(null);
    try {
      const res = await processERPOutboxNow();
      setSuccessMsg(
        `Siklus ERP Outbox selesai: ${res.processed_count} item diproses.`
      );
      await loadData();
    } catch (err) {
      setErrorMsg(formatErr(err, "Gagal memproses ERP Outbox."));
    } finally {
      setSaving(false);
    }
  };

  const handleReplayOutbox = async (id: string) => {
    setSaving(true);
    setErrorMsg(null);
    setSuccessMsg(null);
    try {
      await replayERPOutbox(id);
      setSuccessMsg("Item outbox direset ke PENDING untuk dikirim ulang.");
      await loadData();
    } catch (err) {
      setErrorMsg(formatErr(err, "Gagal melakukan replay outbox."));
    } finally {
      setSaving(false);
    }
  };

  // KPI Metrics
  const erpLinkedCount = React.useMemo(
    () => assets.filter((a) => Boolean(a.erp_ass_oid || a.erp_ass_id)).length,
    [assets]
  );
  const totalBookValue = React.useMemo(
    () => assets.reduce((acc, a) => acc + (Number(a.book_value) || 0), 0),
    [assets]
  );
  const pendingOutboxCount = React.useMemo(
    () =>
      outboxItems.filter((o) =>
        ["PENDING", "FAILED", "DEAD_LETTER"].includes(o.status)
      ).length,
    [outboxItems]
  );

  // Filtered tables
  const filteredAssets = React.useMemo(() => {
    const q = search.trim().toLowerCase();
    return assets.filter((a) => {
      if (classFilter && a.asset_class !== classFilter) return false;
      if (statusFilter && a.operational_status !== statusFilter) return false;
      if (!q) return true;
      return (
        a.asset_code.toLowerCase().includes(q) ||
        a.qr_code.toLowerCase().includes(q) ||
        a.name.toLowerCase().includes(q) ||
        (a.erp_ass_id ? String(a.erp_ass_id).includes(q) : false)
      );
    });
  }, [assets, search, classFilter, statusFilter]);

  const filteredOpname = React.useMemo(() => {
    const q = search.trim().toLowerCase();
    if (!q) return opnameSessions;
    return opnameSessions.filter(
      (s) =>
        s.session_code.toLowerCase().includes(q) ||
        s.title.toLowerCase().includes(q) ||
        s.status.toLowerCase().includes(q)
    );
  }, [opnameSessions, search]);

  const filteredOutbox = React.useMemo(() => {
    const q = search.trim().toLowerCase();
    return outboxItems.filter((o) => {
      if (outboxStatusFilter && o.status !== outboxStatusFilter) return false;
      if (!q) return true;
      return (
        o.event_type.toLowerCase().includes(q) ||
        o.idempotency_key.toLowerCase().includes(q) ||
        (o.erp_external_ref?.toLowerCase().includes(q) ?? false) ||
        (o.last_error?.toLowerCase().includes(q) ?? false)
      );
    });
  }, [outboxItems, search, outboxStatusFilter]);

  // Columns: Asset Register
  const assetCols = React.useMemo<ColumnDef<AssetItem, unknown>[]>(
    () => [
      {
        accessorKey: "asset_code",
        header: "Kode & QR Aset",
        cell: ({ row }) => (
          <div>
            <p className="font-mono text-xs font-bold text-primary">
              {row.original.asset_code}
            </p>
            <p className="inline-flex items-center gap-1 font-mono text-[10px] text-muted-subtle">
              <QrCode className="h-3 w-3" />
              {row.original.qr_code}
            </p>
          </div>
        ),
      },
      {
        accessorKey: "name",
        header: "Nama & Kelas Aset",
        cell: ({ row }) => (
          <div className="min-w-[180px]">
            <p className="text-xs font-semibold text-foreground">
              {row.original.name}
            </p>
            <div className="mt-0.5 flex flex-wrap items-center gap-1.5">
              <span className="rounded bg-accent px-1.5 py-0.5 font-mono text-[10px] font-semibold text-primary">
                {row.original.asset_class}
              </span>
              {row.original.vehicle_id && (
                <span className="rounded bg-secondary px-1.5 py-0.5 text-[10px] text-muted-foreground">
                  Linked Fleet
                </span>
              )}
              {row.original.erp_mch_oid && (
                <span className="rounded bg-secondary px-1.5 py-0.5 text-[10px] text-muted-foreground">
                  mch_mstr
                </span>
              )}
            </div>
          </div>
        ),
      },
      {
        id: "status",
        header: "Status & Kondisi",
        cell: ({ row }) => (
          <div className="space-y-1">
            <StatusBadge status={row.original.operational_status} />
            <p className="font-mono text-[10px] text-muted-foreground">
              Kondisi: {row.original.condition_status}
            </p>
          </div>
        ),
      },
      {
        id: "location",
        header: "Lokasi & Custodian",
        cell: ({ row }) => (
          <div className="space-y-0.5 text-xs">
            <p className="font-medium text-foreground">
              {row.original.pool_id
                ? poolMap.get(row.original.pool_id) ?? "Pool"
                : row.original.location_note || "-"}
            </p>
            <p className="text-[11px] text-muted-foreground">
              PIC:{" "}
              {row.original.custodian_user_id
                ? empMap.get(row.original.custodian_user_id) ?? "-"
                : "Pool / Belum ditugaskan"}
            </p>
          </div>
        ),
      },
      {
        id: "erp_financial",
        header: "ERP Dual-Key & NBV",
        cell: ({ row }) => {
          const a = row.original;
          const linked = Boolean(a.erp_ass_oid || a.erp_ass_id);
          return (
            <div className="space-y-0.5 text-xs tabular-nums">
              <p className="font-semibold text-foreground">
                {formatIDR(a.book_value)}
              </p>
              {linked ? (
                <p className="font-mono text-[10px] text-status-available">
                  ERP #{a.erp_ass_id ?? a.erp_ass_oid?.slice(0, 8)}
                </p>
              ) : (
                <p className="font-mono text-[10px] text-muted-subtle">
                  Belum tertaut ass_mstr
                </p>
              )}
            </div>
          );
        },
      },
      {
        id: "actions",
        header: "",
        enableSorting: false,
        cell: ({ row }) => (
          <div className="flex justify-end">
            <Button
              size="sm"
              variant="outline-teal"
              className="h-8 px-2.5 text-xs"
              onClick={() => openAssetDetail(row.original)}
            >
              <ArrowRightLeft className="h-3.5 w-3.5" />
              Detail & ERP
            </Button>
          </div>
        ),
      },
    ],
    [poolMap, empMap, openAssetDetail]
  );

  // Columns: Opname Sessions
  const opnameCols = React.useMemo<ColumnDef<OpnameSessionItem, unknown>[]>(
    () => [
      {
        accessorKey: "session_code",
        header: "Kode Sesi",
        cell: ({ row }) => (
          <span className="font-mono text-xs font-bold text-primary">
            {row.original.session_code}
          </span>
        ),
      },
      {
        accessorKey: "title",
        header: "Judul Audit Fisik",
        cell: ({ row }) => (
          <div>
            <p className="text-xs font-semibold text-foreground">
              {row.original.title}
            </p>
            <p className="text-[11px] text-muted-foreground">
              {row.original.pool_id
                ? poolMap.get(row.original.pool_id) ?? "-"
                : "Seluruh Lokasi"}
            </p>
          </div>
        ),
      },
      {
        accessorKey: "status",
        header: "Status",
        cell: ({ row }) => <StatusBadge status={row.original.status} />,
      },
      {
        accessorKey: "started_at",
        header: "Mulai / Selesai",
        cell: ({ row }) => (
          <div className="font-mono text-[11px] text-muted-foreground tabular-nums">
            <p>{formatDateTimeID(row.original.started_at)}</p>
            {row.original.completed_at && (
              <p className="text-[10px] text-status-available">
                Selesai: {formatDateTimeID(row.original.completed_at)}
              </p>
            )}
          </div>
        ),
      },
      {
        id: "act",
        header: "",
        cell: ({ row }) => (
          <div className="flex justify-end">
            <Button
              size="sm"
              variant="outline-teal"
              className="h-8 px-2.5 text-xs"
              onClick={() => openOpnameDetail(row.original.id)}
            >
              <ScanLine className="h-3.5 w-3.5" />
              Buka & Scan QR
            </Button>
          </div>
        ),
      },
    ],
    [poolMap, openOpnameDetail]
  );

  // Columns: ERP Outbox
  const outboxCols = React.useMemo<ColumnDef<ERPOutboxItem, unknown>[]>(
    () => [
      {
        accessorKey: "event_type",
        header: "Event Business Object",
        cell: ({ row }) => (
          <div>
            <span className="rounded bg-accent px-2 py-0.5 font-mono text-[11px] font-bold text-primary">
              {row.original.event_type}
            </span>
            <p className="mt-1 font-mono text-[10px] text-muted-subtle truncate max-w-[220px]">
              {row.original.idempotency_key}
            </p>
          </div>
        ),
      },
      {
        id: "erp_ref",
        header: "Target ERP / Ref Dokumen",
        cell: ({ row }) => (
          <div className="font-mono text-[11px] space-y-0.5">
            <p className="text-foreground">
              ass_id: {row.original.erp_ass_id ?? "-"}
            </p>
            {row.original.erp_external_ref && (
              <p className="text-status-available font-semibold">
                Ref: {row.original.erp_external_ref}
              </p>
            )}
          </div>
        ),
      },
      {
        accessorKey: "status",
        header: "Status & Retry",
        cell: ({ row }) => (
          <div className="space-y-0.5">
            <StatusBadge status={row.original.status} />
            <p className="font-mono text-[10px] text-muted-subtle tabular-nums">
              Percobaan: {row.original.attempt_count}x
            </p>
          </div>
        ),
      },
      {
        accessorKey: "last_error",
        header: "Catatan / Error Terakhir",
        cell: ({ row }) => (
          <p className="max-w-[240px] truncate text-xs text-muted-foreground">
            {row.original.last_error || "Siap / Terkirim"}
          </p>
        ),
      },
      {
        id: "act",
        header: "",
        cell: ({ row }) => (
          <div className="flex items-center justify-end gap-1.5">
            <Button
              size="sm"
              variant="outline"
              className="h-8 px-2 text-xs"
              onClick={() => setSelectedOutbox(row.original)}
            >
              <Eye className="h-3.5 w-3.5" />
            </Button>
            {canManageErpSync && row.original.status !== "SUCCEEDED" && (
              <Button
                size="sm"
                variant="outline-teal"
                className="h-8 px-2.5 text-xs"
                disabled={saving}
                onClick={() => handleReplayOutbox(row.original.id)}
              >
                <RotateCcw className="h-3.5 w-3.5" />
                Replay
              </Button>
            )}
          </div>
        ),
      },
    ],
    [canManageErpSync, saving]
  );

  return (
    <div className="space-y-5">
      <FilterToolbar
        title="Asset Register (EAM) & ERP Bridge"
        count={
          tab === "register"
            ? filteredAssets.length
            : tab === "opname"
              ? filteredOpname.length
              : filteredOutbox.length
        }
        countLabel={
          tab === "register" ? "aset" : tab === "opname" ? "sesi" : "outbox"
        }
        subtitle="Lapisan induk ast_assets (cerminan ass_mstr/assbk_mstr/mch_mstr), audit fisik QR Stock Opname, & antrean Business Objects ERP."
        searchValue={search}
        onSearchChange={setSearch}
        searchPlaceholder="Cari kode aset, QR code, nama aset, atau idempotency key..."
        extraActions={
          <div className="flex items-center gap-2">
            {tab === "register" && canManageErpSync && (
              <Button
                variant="outline-teal"
                className="h-10"
                onClick={() => setSyncOpen(true)}
              >
                <UploadCloud className="h-4 w-4" />
                Sync ERP
              </Button>
            )}
            {tab === "outbox" && canManageErpSync && (
              <Button
                variant="outline-teal"
                className="h-10"
                onClick={handleProcessOutbox}
                disabled={saving}
              >
                <Play className="h-4 w-4" />
                Proses Sekarang
              </Button>
            )}
            <Button
              variant="outline"
              className="h-10"
              onClick={loadData}
              disabled={loading}
            >
              <RefreshCw className={`h-4 w-4 ${loading ? "animate-spin" : ""}`} />
              Muat Ulang
            </Button>
          </div>
        }
        primaryAction={
          tab === "register" && canManageAssets
            ? {
                label: "Tambah Aset",
                icon: <Plus className="h-4 w-4" />,
                onClick: () => setCreateOpen(true),
              }
            : tab === "opname" && (canManageAssets || canExecuteOpname)
              ? {
                  label: "Buat Sesi Opname",
                  icon: <ScanLine className="h-4 w-4" />,
                  onClick: () => setOpnCreateOpen(true),
                }
              : undefined
        }
      />

      {/* KPI Summary Strip */}
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
        <Card className="p-4">
          <div className="flex items-center justify-between">
            <p className="text-xs font-medium text-muted-foreground">
              Total Aset Terdaftar
            </p>
            <Boxes className="h-4 w-4 text-primary" />
          </div>
          <p className="mt-1.5 font-heading text-2xl font-bold text-foreground tabular-nums">
            {assets.length}
          </p>
          <p className="mt-0.5 text-[11px] text-muted-subtle tabular-nums">
            {assets.filter((a) => a.asset_class === "VEHICLE").length} kendaraan {" "}
            {assets.filter((a) => a.asset_class !== "VEHICLE").length} non-kendaraan
          </p>
        </Card>

        <Card className="p-4">
          <div className="flex items-center justify-between">
            <p className="text-xs font-medium text-muted-foreground">
              Tertaut ERP (ass_mstr)
            </p>
            <Database className="h-4 w-4 text-status-available" />
          </div>
          <p className="mt-1.5 font-heading text-2xl font-bold text-primary tabular-nums">
            {erpLinkedCount}
          </p>
          <p className="mt-0.5 text-[11px] text-muted-subtle tabular-nums">
            Dual-key UUID + BIGINT sinkron
          </p>
        </Card>

        <Card className="p-4">
          <p className="text-xs font-medium text-muted-foreground">
            Total Nilai Buku (assbk_mstr)
          </p>
          <p className="mt-1.5 font-heading text-xl font-bold text-foreground tabular-nums">
            {formatIDR(totalBookValue)}
          </p>
          <p className="mt-0.5 text-[11px] text-muted-subtle">
            Snapshot komersial read-only
          </p>
        </Card>

        <Card className="p-4">
          <div className="flex items-center justify-between">
            <p className="text-xs font-medium text-muted-foreground">
              Antrean ERP Outbox
            </p>
            <Send className="h-4 w-4 text-status-due-soon" />
          </div>
          <p className="mt-1.5 font-heading text-2xl font-bold text-foreground tabular-nums">
            {pendingOutboxCount}
          </p>
          <p className="mt-0.5 text-[11px] text-muted-subtle tabular-nums">
            Dari total {outboxItems.length} log transaksi BO
          </p>
        </Card>
      </div>

      {/* Teal-Underlined Tabs */}
      <div className="flex items-center gap-2 overflow-x-auto border-b border-border">
        {[
          { key: "register" as const, label: "Asset Register", count: assets.length, visible: true },
          { key: "opname" as const, label: "QR Stock Opname", count: opnameSessions.length, visible: true },
          { key: "outbox" as const, label: "ERP Outbox Monitor", count: outboxItems.length, visible: canViewOutbox },
        ]
          .filter((t) => t.visible)
          .map((t) => {
            const active = tab === t.key;
            return (
              <button
                key={t.key}
                type="button"
                onClick={() => setTab(t.key)}
                className={`relative inline-flex items-center gap-2 whitespace-nowrap px-3 py-3 text-sm transition-colors ${
                  active
                    ? "font-semibold text-foreground"
                    : "font-medium text-muted-foreground hover:text-foreground"
                }`}
              >
                <span>{t.label}</span>
                <span
                  className={`rounded-full px-1.5 py-0.5 text-[11px] font-semibold tabular-nums ${
                    active
                      ? "bg-accent text-primary"
                      : "bg-secondary text-muted-foreground"
                  }`}
                >
                  {t.count}
                </span>
                {active && (
                  <span className="absolute inset-x-0 bottom-0 h-[2.5px] rounded-t bg-primary" />
                )}
              </button>
            );
          })}
      </div>

      {/* Sub-Filters */}
      {tab === "register" && (
        <div className="flex flex-wrap items-center gap-2.5">
          <Select
            className="h-9 w-52 text-xs"
            value={classFilter}
            onChange={(e) => setClassFilter(e.target.value)}
            aria-label="Filter kelas aset"
          >
            <option value="">Semua Kelas Aset</option>
            {ASSET_CLASSES.map((c) => (
              <option key={c.value} value={c.value}>
                {c.label}
              </option>
            ))}
          </Select>
          <Select
            className="h-9 w-52 text-xs"
            value={statusFilter}
            onChange={(e) => setStatusFilter(e.target.value)}
            aria-label="Filter status operasional"
          >
            <option value="">Semua Status Operasional</option>
            {ASSET_STATUSES.map((s) => (
              <option key={s} value={s}>
                {s}
              </option>
            ))}
          </Select>
        </div>
      )}

      {tab === "outbox" && (
        <div className="flex flex-wrap items-center gap-2.5">
          <Select
            className="h-9 w-52 text-xs"
            value={outboxStatusFilter}
            onChange={(e) => setOutboxStatusFilter(e.target.value)}
            aria-label="Filter status outbox"
          >
            <option value="">Semua Status Outbox</option>
            {["PENDING", "PROCESSING", "SUCCEEDED", "FAILED", "DEAD_LETTER"].map((s) => (
              <option key={s} value={s}>
                {s}
              </option>
            ))}
          </Select>
        </div>
      )}

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-xl border border-status-overdue/30 bg-status-overdue-soft px-4 py-3 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      {successMsg && (
        <div className="flex items-start gap-2 rounded-xl border border-status-available/30 bg-status-available-soft px-4 py-3 text-sm text-status-available">
          <CheckCircle2 className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{successMsg}</span>
        </div>
      )}

      {tab === "register" && (
        <DataTable
          columns={assetCols}
          data={filteredAssets}
          loading={loading}
          emptyMessage="Belum ada aset terdaftar pada filter ini."
        />
      )}

      {tab === "opname" && (
        <DataTable
          columns={opnameCols}
          data={filteredOpname}
          loading={loading}
          emptyMessage="Belum ada sesi Stock Opname QR. Klik 'Buat Sesi Opname' untuk memulai audit fisik."
        />
      )}

      {tab === "outbox" && canViewOutbox && (
        <DataTable
          columns={outboxCols}
          data={filteredOutbox}
          loading={loading}
          emptyMessage="Antrean sys_erp_outbox masih kosong."
        />
      )}

      {/* Drawer: Tambah Aset Baru */}
      <DrawerModal
        open={createOpen}
        onClose={() => setCreateOpen(false)}
        title="Daftarkan Aset Operasional (EAM)"
        description="Aset non-kendaraan (Mesin, IT, Perlengkapan) maupun kendaraan dapat dikelola dalam 1 register QR."
        size="lg"
        footer={
          <>
            <Button variant="outline" onClick={() => setCreateOpen(false)}>
              Batal
            </Button>
            <Button variant="accent" form="create-asset-form" type="submit" disabled={saving}>
              {saving ? "Menyimpan..." : "Simpan Aset"}
            </Button>
          </>
        }
      >
        <form id="create-asset-form" onSubmit={handleCreateAsset} className="space-y-4">
          <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
            <div className="space-y-1.5">
              <Label htmlFor="ca-code">Kode Aset (Unik)</Label>
              <Input
                id="ca-code"
                placeholder="IT-LPT-001"
                value={newCode}
                onChange={(e) => setNewCode(e.target.value.toUpperCase())}
                className="font-mono"
                required
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="ca-qr">Kode QR (Opsional, auto jika kosong)</Label>
              <Input
                id="ca-qr"
                placeholder="QR-AST-IT-LPT-001"
                value={newQr}
                onChange={(e) => setNewQr(e.target.value)}
                className="font-mono"
              />
            </div>
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="ca-name">Nama Aset</Label>
            <Input
              id="ca-name"
              placeholder="Laptop ThinkPad X1 Carbon Gen 12"
              value={newName}
              onChange={(e) => setNewName(e.target.value)}
              required
            />
          </div>

          <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
            <div className="space-y-1.5">
              <Label htmlFor="ca-class">Kelas Aset</Label>
              <Select
                id="ca-class"
                value={newClass}
                onChange={(e) => setNewClass(e.target.value as AssetClass)}
              >
                {ASSET_CLASSES.map((c) => (
                  <option key={c.value} value={c.value}>
                    {c.label}
                  </option>
                ))}
              </Select>
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="ca-pool">Lokasi Pool / Cabang</Label>
              <Select
                id="ca-pool"
                value={newPool}
                onChange={(e) => setNewPool(e.target.value)}
              >
                <option value="">-- Tidak terikat pool --</option>
                {pools.map((p) => (
                  <option key={p.id} value={p.id}>
                    {p.code}  {p.name}
                  </option>
                ))}
              </Select>
            </div>
          </div>

          <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
            <div className="space-y-1.5">
              <Label htmlFor="ca-cust">Custodian / Penanggung Jawab</Label>
              <Select
                id="ca-cust"
                value={newCustodian}
                onChange={(e) => setNewCustodian(e.target.value)}
              >
                <option value="">-- Belum ditugaskan --</option>
                {employees.map((emp) => (
                  <option key={emp.id} value={emp.id}>
                    {emp.employee_id}  {emp.full_name}
                  </option>
                ))}
              </Select>
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="ca-loc">Catatan Ruangan / Rak</Label>
              <Input
                id="ca-loc"
                placeholder="Lantai 2  Ruang Server"
                value={newLocNote}
                onChange={(e) => setNewLocNote(e.target.value)}
              />
            </div>
          </div>

          <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
            <div className="space-y-1.5">
              <Label htmlFor="ca-acq">Nilai Perolehan (IDR)</Label>
              <Input
                id="ca-acq"
                type="number"
                min={0}
                value={newAcqCost}
                onChange={(e) => setNewAcqCost(e.target.value)}
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="ca-nbv">Nilai Buku (IDR)</Label>
              <Input
                id="ca-nbv"
                type="number"
                min={0}
                value={newBookVal}
                onChange={(e) => setNewBookVal(e.target.value)}
              />
            </div>
            <div className="space-y-1.5">
              <Label htmlFor="ca-dep">Penyusutan / Bln</Label>
              <Input
                id="ca-dep"
                type="number"
                min={0}
                value={newDeprec}
                onChange={(e) => setNewDeprec(e.target.value)}
              />
            </div>
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="ca-notes">Catatan</Label>
            <Textarea
              id="ca-notes"
              value={newNotes}
              onChange={(e) => setNewNotes(e.target.value)}
            />
          </div>
        </form>
      </DrawerModal>

      {/* Drawer: Detail Aset + Update Operasional + Kirim Perintah ERP */}
      <DrawerModal
        open={Boolean(selectedAsset)}
        onClose={() => setSelectedAsset(null)}
        title={
          selectedAsset
            ? `${selectedAsset.asset_code}  ${selectedAsset.name}`
            : ""
        }
        description="Atribut operasional lokal & jembatan transaksi Business Objects ke ERP (sys_erp_outbox)."
        size="xl"
        footer={
          <Button variant="outline" onClick={() => setSelectedAsset(null)}>
            Tutup
          </Button>
        }
      >
        {selectedAsset && (
          <div className="space-y-5">
            {/* Deep Teal ERP Snapshot Card */}
            <div className="rounded-xl bg-primary p-4 text-primary-foreground space-y-2">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <div>
                  <p className="font-mono text-xs opacity-85">
                    {selectedAsset.qr_code}  {selectedAsset.asset_class}
                  </p>
                  <p className="font-heading text-base font-bold">
                    NBV: {formatIDR(selectedAsset.book_value)}
                  </p>
                </div>
                <StatusBadge status={selectedAsset.operational_status} />
              </div>
              <div className="grid grid-cols-2 gap-2 border-t border-primary-foreground/20 pt-2 text-[11px] font-mono sm:grid-cols-4">
                <div>
                  <span className="block opacity-75">erp_ass_id</span>
                  <span>{selectedAsset.erp_ass_id ?? "-"}</span>
                </div>
                <div>
                  <span className="block opacity-75">erp_ass_oid</span>
                  <span className="truncate block">
                    {selectedAsset.erp_ass_oid
                      ? selectedAsset.erp_ass_oid.slice(0, 8) + ""
                      : "-"}
                  </span>
                </div>
                <div>
                  <span className="block opacity-75">Perolehan</span>
                  <span>{formatIDR(selectedAsset.acquisition_cost)}</span>
                </div>
                <div>
                  <span className="block opacity-75">Penyusutan/Bln</span>
                  <span>{formatIDR(selectedAsset.monthly_depreciation)}</span>
                </div>
              </div>
            </div>

            {/* Form 1: Update Operasional Lokal */}
            {canManageAssets && (
              <form
                onSubmit={handleUpdateAsset}
                className="space-y-3 rounded-xl border border-border bg-card p-4"
              >
                <p className="font-heading text-sm font-bold text-foreground">
                  1. Perbarui Status & Custody Operasional
                </p>
                <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                  <div className="space-y-1">
                    <Label>Status Operasional</Label>
                    <Select
                      value={editStatus}
                      onChange={(e) =>
                        setEditStatus(e.target.value as AssetOperationalStatus)
                      }
                    >
                      {ASSET_STATUSES.map((s) => (
                        <option key={s} value={s}>
                          {s}
                        </option>
                      ))}
                    </Select>
                  </div>
                  <div className="space-y-1">
                    <Label>Kondisi Fisik</Label>
                    <Select
                      value={editCondition}
                      onChange={(e) =>
                        setEditCondition(e.target.value as AssetConditionStatus)
                      }
                    >
                      {CONDITION_STATUSES.map((c) => (
                        <option key={c} value={c}>
                          {c}
                        </option>
                      ))}
                    </Select>
                  </div>
                  <div className="space-y-1">
                    <Label>Lokasi Pool</Label>
                    <Select
                      value={editPool}
                      onChange={(e) => setEditPool(e.target.value)}
                    >
                      <option value="">-- Tanpa Pool --</option>
                      {pools.map((p) => (
                        <option key={p.id} value={p.id}>
                          {p.code}  {p.name}
                        </option>
                      ))}
                    </Select>
                  </div>
                  <div className="space-y-1">
                    <Label>Custodian (emp_user)</Label>
                    <Select
                      value={editCustodian}
                      onChange={(e) => setEditCustodian(e.target.value)}
                    >
                      <option value="">-- Pool / Tanpa PIC --</option>
                      {employees.map((e) => (
                        <option key={e.id} value={e.id}>
                          {e.full_name}
                        </option>
                      ))}
                    </Select>
                  </div>
                </div>
                <div className="space-y-1">
                  <Label>Catatan Lokasi Fisik</Label>
                  <Input
                    value={editLocNote}
                    onChange={(e) => setEditLocNote(e.target.value)}
                  />
                </div>
                <div className="flex justify-end">
                  <Button type="submit" size="sm" variant="outline-teal" disabled={saving}>
                    Simpan Atribut Operasional
                  </Button>
                </div>
              </form>
            )}

            {/* Form 2: Kirim Perintah ke ERP Outbox */}
            {canManageAssets && (
              <form
                onSubmit={handleQueueErpAction}
                className="space-y-3 rounded-xl border border-primary/25 bg-accent/30 p-4"
              >
                <div>
                  <p className="font-heading text-sm font-bold text-primary">
                    2. Kirim Transaksi ke Business Objects ERP (sys_erp_outbox)
                  </p>
                  <p className="text-xs text-muted-foreground">
                    Dilindungi guard anti-mutasi: kendaraan berstatus CHECKED_OUT otomatis ditolak (409).
                  </p>
                </div>

                <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                  <div className="space-y-1">
                    <Label>Jenis Transaksi ERP</Label>
                    <Select
                      value={erpActionType}
                      onChange={(e) =>
                        setErpActionType(e.target.value as ERPOutboxEventType)
                      }
                    >
                      <option value="ASSET_TRANSFER">ASSET_TRANSFER (astrnfd_det)</option>
                      <option value="ASSET_RETURN">ASSET_RETURN (asrtrd_det)</option>
                      <option value="ASSET_RETIRE">ASSET_RETIRE (Asset Retirement)</option>
                      <option value="PR_CREATE">PR_CREATE (reqd_det Pengadaan/Servis)</option>
                    </Select>
                  </div>
                  <div className="space-y-1">
                    <Label>Pool Tujuan (Opsional)</Label>
                    <Select
                      value={erpTargetPool}
                      onChange={(e) => setErpTargetPool(e.target.value)}
                    >
                      <option value="">-- Tidak berubah --</option>
                      {pools.map((p) => (
                        <option key={p.id} value={p.id}>
                          {p.code}  {p.name}
                        </option>
                      ))}
                    </Select>
                  </div>
                  <div className="space-y-1">
                    <Label>Custodian Tujuan (Opsional)</Label>
                    <Select
                      value={erpTargetCustodian}
                      onChange={(e) => setErpTargetCustodian(e.target.value)}
                    >
                      <option value="">-- Tidak berubah --</option>
                      {employees.map((e) => (
                        <option key={e.id} value={e.id}>
                          {e.full_name}
                        </option>
                      ))}
                    </Select>
                  </div>
                  <div className="space-y-1">
                    <Label>
                      {erpActionType === "ASSET_TRANSFER"
                        ? "ERP Dept ID Tujuan (astrnfd_dept_id_to)"
                        : "ERP Return Reason ID (asrtrd_reason)"}
                    </Label>
                    <Input
                      type="number"
                      placeholder="Opsional (int4)"
                      value={
                        erpActionType === "ASSET_TRANSFER"
                          ? erpDeptTo
                          : erpReasonCode
                      }
                      onChange={(e) =>
                        erpActionType === "ASSET_TRANSFER"
                          ? setErpDeptTo(e.target.value)
                          : setErpReasonCode(e.target.value)
                      }
                    />
                  </div>
                </div>

                <div className="space-y-1">
                  <Label>Alasan Bisnis / Audit (Wajib)</Label>
                  <Textarea
                    placeholder="Mis. Mutasi permanen ke Pool Gudang Gedebage per SK GA-2026-12"
                    value={erpReason}
                    onChange={(e) => setErpReason(e.target.value)}
                    required
                  />
                </div>

                <div className="flex justify-end">
                  <Button type="submit" size="sm" variant="accent" disabled={saving}>
                    <Send className="h-3.5 w-3.5" />
                    {saving ? "Mengirim..." : `Antrekan ${erpActionType}`}
                  </Button>
                </div>
              </form>
            )}
          </div>
        )}
      </DrawerModal>

      {/* Drawer: Sync Batch ERP JSON */}
      <DrawerModal
        open={syncOpen}
        onClose={() => setSyncOpen(false)}
        title="Sync Batch Aset dari ERP (ass_mstr + assbk_mstr)"
        description="Idempoten: memperbarui data finansial & ERP tanpa menimpa QR fisik, pool lokal, atau tanggal opname."
        size="lg"
        footer={
          <>
            <Button variant="outline" onClick={() => setSyncOpen(false)}>
              Batal
            </Button>
            <Button variant="accent" form="sync-erp-form" type="submit" disabled={saving}>
              {saving ? "Memproses..." : "Jalankan Sync Batch"}
            </Button>
          </>
        }
      >
        <form id="sync-erp-form" onSubmit={handleSyncErpBatch} className="space-y-3">
          <div className="flex items-center justify-between">
            <Label htmlFor="sync-json">Payload Array JSON (`items`)</Label>
            <button
              type="button"
              onClick={() => setSyncJsonText(SAMPLE_ERP_SYNC_JSON)}
              className="text-xs font-semibold text-primary hover:underline"
            >
              Reset Contoh Payload
            </button>
          </div>
          <Textarea
            id="sync-json"
            rows={14}
            value={syncJsonText}
            onChange={(e) => setSyncJsonText(e.target.value)}
            className="font-mono text-xs"
            required
          />
        </form>
      </DrawerModal>

      {/* Drawer: Buat Sesi Opname */}
      <DrawerModal
        open={opnCreateOpen}
        onClose={() => setOpnCreateOpen(false)}
        title="Buat Sesi Stock Opname Fisik QR"
        description="Audit keberadaan, lokasi, dan kondisi aset operasional untuk rekonsiliasi dengan ERP."
        size="md"
        footer={
          <>
            <Button variant="outline" onClick={() => setOpnCreateOpen(false)}>
              Batal
            </Button>
            <Button variant="accent" form="opn-create-form" type="submit" disabled={saving}>
              {saving ? "Membuat..." : "Mulai Sesi Opname"}
            </Button>
          </>
        }
      >
        <form id="opn-create-form" onSubmit={handleCreateOpname} className="space-y-4">
          <div className="space-y-1.5">
            <Label htmlFor="opn-title">Judul Sesi Opname</Label>
            <Input
              id="opn-title"
              placeholder="Opname Semester II  Pool Pusat Bandung"
              value={opnTitle}
              onChange={(e) => setOpnTitle(e.target.value)}
              required
            />
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="opn-pool">Target Pool / Lokasi (Opsional)</Label>
            <Select
              id="opn-pool"
              value={opnPool}
              onChange={(e) => setOpnPool(e.target.value)}
            >
              <option value="">-- Seluruh Lokasi --</option>
              {pools.map((p) => (
                <option key={p.id} value={p.id}>
                  {p.code}  {p.name}
                </option>
              ))}
            </Select>
          </div>
          <div className="space-y-1.5">
            <Label htmlFor="opn-notes">Catatan</Label>
            <Textarea
              id="opn-notes"
              value={opnNotes}
              onChange={(e) => setOpnNotes(e.target.value)}
            />
          </div>
        </form>
      </DrawerModal>

      {/* Drawer: Detail Sesi Opname & Form Scan QR */}
      <DrawerModal
        open={Boolean(opnDetail) || opnDetailLoading}
        onClose={() => setOpnDetail(null)}
        title={
          opnDetail
            ? `${opnDetail.session.session_code}  ${opnDetail.session.title}`
            : "Memuat Sesi Opname..."
        }
        description="Pindai QR fisik aset atau pilih dari daftar untuk mencatat hasil audit dan memicu tindak lanjut ERP."
        size="xl"
        footer={
          <div className="flex w-full items-center justify-between gap-2">
            {opnDetail &&
            (canManageAssets || canExecuteOpname) &&
            opnDetail.session.status !== "COMPLETED" &&
            opnDetail.session.status !== "CANCELLED" ? (
              <Button
                variant="outline-teal"
                disabled={saving}
                onClick={handleCompleteOpname}
              >
                <CheckCircle2 className="h-4 w-4" />
                Tandai Selesai (COMPLETED)
              </Button>
            ) : (
              <span />
            )}
            <Button variant="outline" onClick={() => setOpnDetail(null)}>
              Tutup
            </Button>
          </div>
        }
      >
        {opnDetail && (
          <div className="space-y-5">
            <div className="grid grid-cols-3 gap-3">
              <Card className="p-3 text-center">
                <p className="text-[11px] text-muted-foreground">Total Scan</p>
                <p className="font-heading text-xl font-bold text-foreground tabular-nums">
                  {opnDetail.total_scanned}
                </p>
              </Card>
              <Card className="p-3 text-center">
                <p className="text-[11px] text-muted-foreground">Sesuai (MATCH)</p>
                <p className="font-heading text-xl font-bold text-status-available tabular-nums">
                  {opnDetail.matched_count}
                </p>
              </Card>
              <Card className="p-3 text-center">
                <p className="text-[11px] text-muted-foreground">Exception</p>
                <p className="font-heading text-xl font-bold text-status-overdue tabular-nums">
                  {opnDetail.exception_count}
                </p>
              </Card>
            </div>

            {canExecuteOpname &&
              opnDetail.session.status !== "COMPLETED" &&
              opnDetail.session.status !== "CANCELLED" && (
                <form
                  onSubmit={handleRecordScan}
                  className="space-y-3 rounded-xl border border-border bg-muted p-4"
                >
                  <p className="font-heading text-sm font-bold text-foreground">
                    Catat Scan QR Aset
                  </p>
                  <div className="flex items-end gap-2">
                    <div className="flex-1 space-y-1">
                      <Label>Kode QR Aset</Label>
                      <Input
                        placeholder="Mis. QR-VEH-D1001SYG"
                        value={scanQrInput}
                        onChange={(e) => setScanQrInput(e.target.value)}
                        className="bg-card font-mono text-xs"
                      />
                    </div>
                    <Button
                      type="button"
                      variant="outline-teal"
                      className="h-10"
                      onClick={handleLookupQr}
                    >
                      Cek QR
                    </Button>
                  </div>
                  {scanAssetHint && (
                    <p className="text-xs font-semibold text-status-available">
                      Ditemukan: {scanAssetHint}
                    </p>
                  )}

                  <div className="space-y-1">
                    <Label>Atau Pilih Aset Langsung</Label>
                    <Select
                      value={scanAssetId}
                      onChange={(e) => setScanAssetId(e.target.value)}
                    >
                      <option value="">-- Gunakan Kode QR di atas --</option>
                      {assets.map((a) => (
                        <option key={a.id} value={a.id}>
                          {a.asset_code}  {a.name}
                        </option>
                      ))}
                    </Select>
                  </div>

                  <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                    <div className="space-y-1">
                      <Label>Hasil Temuan</Label>
                      <Select
                        value={scanFoundStatus}
                        onChange={(e) =>
                          setScanFoundStatus(
                            e.target.value as OpnameScanItem["found_status"]
                          )
                        }
                      >
                        <option value="MATCH">MATCH (Sesuai)</option>
                        <option value="WRONG_LOCATION">WRONG_LOCATION (Salah Lokasi)</option>
                        <option value="WRONG_CUSTODIAN">WRONG_CUSTODIAN (Salah PIC)</option>
                        <option value="DAMAGED">DAMAGED (Rusak)</option>
                        <option value="MISSING">MISSING (Hilang)</option>
                      </Select>
                    </div>
                    <div className="space-y-1">
                      <Label>Kondisi Fisik</Label>
                      <Select
                        value={scanCondition}
                        onChange={(e) =>
                          setScanCondition(e.target.value as AssetConditionStatus)
                        }
                      >
                        {CONDITION_STATUSES.map((c) => (
                          <option key={c} value={c}>
                            {c}
                          </option>
                        ))}
                      </Select>
                    </div>
                  </div>

                  <div className="space-y-1">
                    <Label>Catatan Lapangan</Label>
                    <Input
                      value={scanNotes}
                      onChange={(e) => setScanNotes(e.target.value)}
                      placeholder="Opsional..."
                      className="bg-card"
                    />
                  </div>

                  {scanFoundStatus !== "MATCH" && (
                    <label className="inline-flex items-center gap-2 text-xs font-medium text-primary cursor-pointer">
                      <input
                        type="checkbox"
                        checked={scanAutoQueue}
                        onChange={(e) => setScanAutoQueue(e.target.checked)}
                        className="h-4 w-4 accent-primary"
                      />
                      Otomatis antrekan rekomendasi aksi ke sys_erp_outbox
                    </label>
                  )}

                  <div className="flex justify-end">
                    <Button type="submit" size="sm" variant="accent" disabled={saving}>
                      <ScanLine className="h-3.5 w-3.5" />
                      {saving ? "Menyimpan..." : "Simpan Hasil Scan"}
                    </Button>
                  </div>
                </form>
              )}

            <div className="space-y-2">
              <p className="font-heading text-xs font-bold uppercase tracking-wider text-muted-foreground">
                Riwayat Scan Sesi ({opnDetail.scans.length})
              </p>
              {opnDetail.scans.length === 0 ? (
                <p className="rounded-xl border border-border p-4 text-center text-xs text-muted-foreground">
                  Belum ada aset yang dipindai dalam sesi ini.
                </p>
              ) : (
                <div className="divide-y divide-border rounded-xl border border-border bg-card">
                  {opnDetail.scans.map((sc) => (
                    <div
                      key={sc.id}
                      className="flex flex-wrap items-center justify-between gap-2 p-3 text-xs"
                    >
                      <div>
                        <p className="font-semibold text-foreground">
                          <span className="font-mono text-primary">
                            {sc.asset_code}
                          </span>{" "}
                           {sc.asset_name}
                        </p>
                        <p className="text-[11px] text-muted-foreground">
                          Kondisi: {sc.condition_status}  Aksi ERP:{" "}
                          <span className="font-mono font-semibold">
                            {sc.recommended_erp_action}
                          </span>
                          {sc.notes ? `  ${sc.notes}` : ""}
                        </p>
                      </div>
                      <StatusBadge
                        status={sc.found_status === "MATCH" ? "ACTIVE" : "OVERDUE"}
                        showDot={false}
                      />
                    </div>
                  ))}
                </div>
              )}
            </div>
          </div>
        )}
      </DrawerModal>

      {/* Drawer: Inspector JSON Outbox */}
      <DrawerModal
        open={Boolean(selectedOutbox)}
        onClose={() => setSelectedOutbox(null)}
        title={selectedOutbox ? `Outbox  ${selectedOutbox.event_type}` : ""}
        description={selectedOutbox?.idempotency_key}
        size="lg"
        footer={
          <Button variant="outline" onClick={() => setSelectedOutbox(null)}>
            Tutup
          </Button>
        }
      >
        {selectedOutbox && (
          <div className="space-y-4 text-xs">
            <div className="space-y-1.5">
              <Label>Payload Dikirim ke ERP</Label>
              <pre className="max-h-64 overflow-auto rounded-xl border border-border bg-muted p-3 font-mono text-[11px]">
                {JSON.stringify(selectedOutbox.payload_json, null, 2)}
              </pre>
            </div>
            <div className="space-y-1.5">
              <Label>Respons Terakhir ERP</Label>
              <pre className="max-h-64 overflow-auto rounded-xl border border-border bg-muted p-3 font-mono text-[11px]">
                {JSON.stringify(
                  selectedOutbox.erp_response_json ?? {
                    status: selectedOutbox.status,
                    last_error: selectedOutbox.last_error ?? null,
                  },
                  null,
                  2
                )}
              </pre>
            </div>
          </div>
        )}
      </DrawerModal>
    </div>
  );
}

export default function AssetsPage() {
  return (
    <RouteGuard permission="view:assets">
      <AssetsPageContent />
    </RouteGuard>
  );
}
