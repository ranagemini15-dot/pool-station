"use client";

import * as React from "react";
import { useSearchParams } from "next/navigation";
import {
  AlertCircle,
  AlertTriangle,
  Bell,
  CheckCircle2,
  HardDrive,
  Pencil,
  Play,
  PlugZap,
  Plus,
  Power,
  RefreshCw,
  Trash2,
} from "lucide-react";
import {
  ApiClientError,
  createConnector,
  deleteConnector,
  dryRunConnector,
  getConnectors,
  syncConnector,
  testConnector,
  updateConnector,
} from "@/lib/api";
import type { ConnectorTestResponse, IntegrationConnector } from "@/lib/types";
import { formatDateTimeID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { Textarea } from "@/components/ui/textarea";
import { ObjectStorageSettingsPanel } from "@/components/domain/ObjectStorageSettingsPanel";
import { PushNotificationSettingsPanel } from "@/components/domain/PushNotificationSettingsPanel";
import { RouteGuard, useRole } from "@/components/domain/RoleContext";

const HEADER_NAME_REGEX = /^[A-Za-z0-9-]+$/;

function sanitizeBaseUrlInput(raw: string): string {
  let s = raw.trim().replace(/^["']+|["']+$/g, "");
  if (s.startsWith("[") && s.endsWith("]")) {
    const inner = s.slice(1, -1).trim();
    if (/^https?:\/\//i.test(inner)) {
      s = inner;
    }
  }
  const dupMatch = s.match(/^https?:\/\/\[?(https?:\/\/.+?)\]?$/i);
  if (dupMatch && dupMatch[1]) {
    s = dupMatch[1].trim();
  }
  return s.replace(/\/+$/, "");
}

function isValidHeaderName(raw: string): boolean {
  const s = raw.trim();
  return s.length > 0 && s.length <= 64 && HEADER_NAME_REGEX.test(s);
}

function defaultDateOffsetYMD(days: number): string {
  const d = new Date();
  d.setDate(d.getDate() + days);
  const yyyy = d.getFullYear();
  const mm = String(d.getMonth() + 1).padStart(2, "0");
  const dd = String(d.getDate()).padStart(2, "0");
  return `${yyyy}-${mm}-${dd}`;
}

interface HRISSectionSummary {
  fetched?: number;
  created?: number;
  updated?: number;
  skipped?: number;
  failed?: number;
  from?: string;
  to?: string;
  leave_filter_active?: boolean;
  permit_filter_active?: boolean;
}

function asSection(
  summary: Record<string, unknown>,
  key: string
): HRISSectionSummary | null {
  const val = summary[key];
  if (!val || typeof val !== "object" || Array.isArray(val)) return null;
  return val as HRISSectionSummary;
}

function asStringArray(summary: Record<string, unknown>, key: string): string[] {
  const val = summary[key];
  if (!Array.isArray(val)) return [];
  return val.filter((v): v is string => typeof v === "string" && v.trim() !== "");
}

function IntegrationsContent() {
  const { can } = useRole();
  const searchParams = useSearchParams();
  const canManage = can("action:manage_integrations");
  const initialTabParam = searchParams.get("tab");
  const [pageTab, setPageTab] = React.useState<"connectors" | "storage" | "push">(
    initialTabParam === "storage"
      ? "storage"
      : initialTabParam === "push"
        ? "push"
        : "connectors"
  );

  const [connectors, setConnectors] = React.useState<IntegrationConnector[]>([]);
  const [statusFilter, setStatusFilter] = React.useState<
    "ALL" | "ACTIVE" | "INACTIVE"
  >("ALL");
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [successMsg, setSuccessMsg] = React.useState<string | null>(null);

  // Shared Create / Edit Connector Drawer
  const [formOpen, setFormOpen] = React.useState(false);
  const [editingConnector, setEditingConnector] =
    React.useState<IntegrationConnector | null>(null);
  const [code, setCode] = React.useState("");
  const [name, setName] = React.useState("");
  const [ctype, setCtype] =
    React.useState<IntegrationConnector["connector_type"]>("HRIS");
  const [baseUrl, setBaseUrl] = React.useState("");
  const [authType, setAuthType] =
    React.useState<IntegrationConnector["auth_type"]>("API_KEY");
  const [headerName, setHeaderName] = React.useState("X-API-Key");
  const [headerInvalidNotice, setHeaderInvalidNotice] = React.useState<
    string | null
  >(null);
  const [apiKeyVal, setApiKeyVal] = React.useState("");
  const [basicUser, setBasicUser] = React.useState("");
  const [basicPass, setBasicPass] = React.useState("");
  const [syncCron, setSyncCron] = React.useState("0 */6 * * *");
  const [syncEnabled, setSyncEnabled] = React.useState(true);
  const [isActive, setIsActive] = React.useState(true);
  const [saving, setSaving] = React.useState(false);

  // Quick Toggle Active / Inactive state
  const [togglingId, setTogglingId] = React.useState<string | null>(null);

  // Delete Confirmation Modal
  const [deleteTarget, setDeleteTarget] =
    React.useState<IntegrationConnector | null>(null);
  const [deleting, setDeleting] = React.useState(false);

  // Detail Drawer (3 Tabs)
  const [selected, setSelected] = React.useState<IntegrationConnector | null>(
    null
  );
  const [drawerTab, setDrawerTab] = React.useState<"auth" | "mapping" | "sync">(
    "auth"
  );
  const [testing, setTesting] = React.useState(false);
  const [testResult, setTestResult] =
    React.useState<ConnectorTestResponse | null>(null);
  const [mappingText, setMappingText] = React.useState(
    '{\n  "employee_id": "employee_id",\n  "full_name": "full_name",\n  "email": "email",\n  "phone": "phone",\n  "department": "emp_departemen",\n  "job_title": "job_title",\n  "status": "normalized_status"\n}'
  );
  const [sampleText, setSampleText] = React.useState(
    '[\n  { "employee_id": "1.05.0028", "full_name": "Enjang Mida", "email": "emp-99@hris.local", "phone": "6282214012703", "emp_departemen": "General Affairs", "job_title": "Driver", "normalized_status": "ACTIVE" }\n]'
  );
  const [dryRunResult, setDryRunResult] = React.useState<Array<
    Record<string, unknown>
  > | null>(null);
  const [mappingSaving, setMappingSaving] = React.useState(false);
  const [syncing, setSyncing] = React.useState(false);
  const [attFrom, setAttFrom] = React.useState(() => defaultDateOffsetYMD(-7));
  const [attTo, setAttTo] = React.useState(() => defaultDateOffsetYMD(14));

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const list = await getConnectors();
      setConnectors(list);
      setSelected((prev) =>
        prev ? list.find((item) => item.id === prev.id) ?? null : null
      );
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal memuat konektor integrasi."
      );
    } finally {
      setLoading(false);
    }
  }, []);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  const activeCount = React.useMemo(
    () => connectors.filter((c) => c.is_active).length,
    [connectors]
  );
  const inactiveCount = connectors.length - activeCount;

  const filteredConnectors = React.useMemo(() => {
    if (statusFilter === "ACTIVE") return connectors.filter((c) => c.is_active);
    if (statusFilter === "INACTIVE")
      return connectors.filter((c) => !c.is_active);
    return connectors;
  }, [connectors, statusFilter]);

  const openCreateModal = () => {
    setEditingConnector(null);
    setCode("");
    setName("");
    setCtype("HRIS");
    setBaseUrl("");
    setAuthType("API_KEY");
    setHeaderName("X-API-Key");
    setHeaderInvalidNotice(null);
    setApiKeyVal("");
    setBasicUser("");
    setBasicPass("");
    setSyncCron("0 */6 * * *");
    setSyncEnabled(true);
    setIsActive(true);
    setErrorMsg(null);
    setFormOpen(true);
  };

  const openEditModal = (c: IntegrationConnector) => {
    setEditingConnector(c);
    setCode(c.code);
    setName(c.name);
    setCtype(c.connector_type);
    setBaseUrl(sanitizeBaseUrlInput(c.base_url));
    setAuthType(c.auth_type);

    const storedHdr = (c.auth_header_name || "").trim();
    if (storedHdr && !isValidHeaderName(storedHdr)) {
      setHeaderName("X-API-Key");
      setHeaderInvalidNotice(
        `Header Name lama (${storedHdr}) tidak valid dan otomatis direset ke X-API-Key. Klik Simpan Perubahan untuk memperbaiki.`
      );
    } else {
      setHeaderName(storedHdr || "X-API-Key");
      setHeaderInvalidNotice(null);
    }

    setApiKeyVal("");
    setBasicUser("");
    setBasicPass("");
    setSyncCron(c.sync_cron || "0 */6 * * *");
    setSyncEnabled(c.sync_enabled);
    setIsActive(c.is_active);
    setErrorMsg(null);
    setFormOpen(true);
  };

  const buildAuthConfig = (
    isEdit: boolean
  ): Record<string, unknown> | undefined => {
    if (authType === "NONE") {
      return {};
    }
    if (authType === "API_KEY") {
      const cleanHdr = headerName.trim() || "X-API-Key";
      const key = apiKeyVal.trim();
      const cfg: Record<string, unknown> = { header_name: cleanHdr };
      if (key) {
        cfg.api_key = key;
      }
      return cfg;
    }
    if (authType === "BEARER") {
      const tok = apiKeyVal.trim();
      if (!tok) {
        return isEdit ? undefined : {};
      }
      return { token: tok };
    }
    if (authType === "BASIC") {
      const u = basicUser.trim();
      const p = basicPass;
      if (!u && !p) {
        return isEdit ? undefined : {};
      }
      return { username: u, password: p };
    }
    if (authType === "OAUTH2_CLIENT") {
      const tok = apiKeyVal.trim();
      if (!tok) {
        return isEdit ? undefined : {};
      }
      return { client_secret: tok };
    }
    return isEdit ? undefined : {};
  };

  const handleSaveConnector = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaving(true);
    setErrorMsg(null);
    setSuccessMsg(null);

    const cleanedUrl = sanitizeBaseUrlInput(baseUrl);
    if (!/^https?:\/\/[^/\s]+/i.test(cleanedUrl)) {
      setErrorMsg(
        "Base URL tidak valid. Gunakan awalan http:// atau https:// tanpa tanda kurung siku (contoh: http://127.0.0.1:8081/api/v1/hris)."
      );
      setSaving(false);
      return;
    }

    if (authType === "API_KEY" && !isValidHeaderName(headerName)) {
      setErrorMsg(
        `Header Name "${headerName}" tidak valid. Gunakan huruf, angka, dan tanda '-' saja tanpa spasi atau URL (contoh: X-API-Key).`
      );
      setSaving(false);
      return;
    }

    try {
      if (editingConnector) {
        const payload: Record<string, unknown> = {
          code: code.trim().toUpperCase(),
          name: name.trim(),
          connector_type: ctype,
          base_url: cleanedUrl,
          auth_type: authType,
          sync_enabled: syncEnabled,
          sync_cron: syncCron.trim() || "0 */6 * * *",
          is_active: isActive,
        };
        const authCfg = buildAuthConfig(true);
        if (authCfg !== undefined) {
          payload.auth_config = authCfg;
        }
        const updated = await updateConnector(editingConnector.id, payload);
        setFormOpen(false);
        setEditingConnector(null);
        setHeaderInvalidNotice(null);
        setTestResult(null);
        if (selected?.id === updated.id) {
          setSelected(updated);
        }
        setSuccessMsg(`Konektor "${updated.name}" berhasil diperbarui.`);
      } else {
        const created = await createConnector({
          code: code.trim().toUpperCase(),
          name: name.trim(),
          connector_type: ctype,
          base_url: cleanedUrl,
          auth_type: authType,
          auth_config: buildAuthConfig(false) ?? {},
          sync_enabled: syncEnabled,
          sync_cron: syncCron.trim() || "0 */6 * * *",
        });
        setFormOpen(false);
        setSuccessMsg(`Konektor "${created.name}" berhasil ditambahkan.`);
      }
      await loadData();
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal menyimpan konektor."
      );
    } finally {
      setSaving(false);
    }
  };

  const handleToggleActive = async (c: IntegrationConnector) => {
    setTogglingId(c.id);
    setErrorMsg(null);
    setSuccessMsg(null);
    const nextActive = !c.is_active;
    try {
      const updated = await updateConnector(c.id, { is_active: nextActive });
      setConnectors((prev) =>
        prev.map((item) => (item.id === updated.id ? updated : item))
      );
      if (selected?.id === updated.id) {
        setSelected(updated);
      }
      setSuccessMsg(
        nextActive
          ? `Konektor "${updated.name}" berhasil diaktifkan.`
          : `Konektor "${updated.name}" berhasil dinonaktifkan.`
      );
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal mengubah status aktif konektor."
      );
    } finally {
      setTogglingId(null);
    }
  };

  const handleConfirmDelete = async () => {
    if (!deleteTarget) return;
    setDeleting(true);
    setErrorMsg(null);
    setSuccessMsg(null);
    try {
      const removedName = deleteTarget.name;
      const removedId = deleteTarget.id;
      await deleteConnector(removedId);
      setDeleteTarget(null);
      if (selected?.id === removedId) {
        setSelected(null);
      }
      setSuccessMsg(`Konektor "${removedName}" berhasil dihapus.`);
      await loadData();
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal menghapus konektor."
      );
    } finally {
      setDeleting(false);
    }
  };

  const handleTestConnection = async () => {
    if (!selected) return;
    setTesting(true);
    setErrorMsg(null);
    try {
      const res = await testConnector(selected.id);
      setTestResult(res);
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal menjalankan Test Connection."
      );
    } finally {
      setTesting(false);
    }
  };

  const handleDryRun = async () => {
    if (!selected) return;
    setErrorMsg(null);
    try {
      const mapping = JSON.parse(mappingText) as Record<string, string>;
      const sample = JSON.parse(sampleText) as Array<Record<string, unknown>>;
      const preview = await dryRunConnector(selected.id, {
        sample_payload: sample,
        field_mapping_json: mapping,
      });
      setDryRunResult(preview);
    } catch (err) {
      setErrorMsg(
        err instanceof Error ? err.message : "Format JSON tidak valid."
      );
    }
  };

  const handleSaveMapping = async () => {
    if (!selected) return;
    setMappingSaving(true);
    setErrorMsg(null);
    setSuccessMsg(null);
    try {
      const mapping = JSON.parse(mappingText) as Record<string, string>;
      const updated = await updateConnector(selected.id, {
        field_mapping_json: mapping,
      });
      setSelected(updated);
      setSuccessMsg("Field mapping berhasil disimpan.");
      await loadData();
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : err instanceof Error
            ? err.message
            : "Gagal menyimpan field mapping."
      );
    } finally {
      setMappingSaving(false);
    }
  };

  const handleSyncNow = async () => {
    if (!selected) return;
    setSyncing(true);
    setErrorMsg(null);
    setSuccessMsg(null);
    try {
      const updated = await syncConnector(selected.id, [], {
        attendance_from: attFrom,
        attendance_to: attTo,
      });
      setSelected(updated);
      const sum = (updated.last_sync_summary || {}) as Record<string, unknown>;
      const created = Number(sum.created ?? 0);
      const upd = Number(sum.updated ?? 0);
      const failed = Number(sum.failed ?? 0);
      setSuccessMsg(
        `Sinkronisasi "${updated.name}" selesai (${updated.last_sync_status || "OK"}): +${created} baru, ${upd} diperbarui, ${failed} gagal.`
      );
      await loadData();
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? `[${err.code}] ${err.message}`
          : "Gagal menjalankan sinkronisasi konektor."
      );
    } finally {
      setSyncing(false);
    }
  };

  const selectedSummary = (selected?.last_sync_summary || {}) as Record<
    string,
    unknown
  >;
  const empSum = asSection(selectedSummary, "employees");
  const hierSum = asSection(selectedSummary, "hierarchy");
  const drvSum = asSection(selectedSummary, "drivers");
  const attSum = asSection(selectedSummary, "attendance");
  const syncWarnings = asStringArray(selectedSummary, "warnings");
  const syncErrors = asStringArray(selectedSummary, "errors");

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-xl font-semibold text-foreground">
            Integration Hub (HRIS, ERP, WA &amp; GPS)
          </h1>
          <p className="text-sm text-muted-foreground">
            Kredensial terenkripsi AES-256-GCM, Test Connection, Dynamic Field
            Mapping, dan tarik data langsung dari HRIS Bridge.
          </p>
        </div>
        <div className="flex items-center gap-2">
          {pageTab === "connectors" && (
            <>
              <Button
                variant="outline"
                size="sm"
                onClick={loadData}
                disabled={loading}
              >
                <RefreshCw
                  className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`}
                />
                Muat Ulang
              </Button>
              {canManage && (
                <Button variant="accent" size="sm" onClick={openCreateModal}>
                  <Plus className="h-3.5 w-3.5" />
                  Tambah Konektor
                </Button>
              )}
            </>
          )}
        </div>
      </div>

      {/* Top Page Tabs: Konektor API vs Object Storage */}
      <div className="inline-flex rounded-lg border border-border bg-card p-1">
        <button
          type="button"
          onClick={() => setPageTab("connectors")}
          className={`inline-flex items-center gap-1.5 rounded-md px-3 py-1.5 text-xs font-semibold transition-colors ${
            pageTab === "connectors"
              ? "bg-primary text-primary-foreground"
              : "text-muted-foreground hover:text-foreground"
          }`}
        >
          <PlugZap className="h-3.5 w-3.5" />
          Konektor API (HRIS / ERP / WA / GPS)
        </button>
        <button
          type="button"
          onClick={() => setPageTab("storage")}
          className={`inline-flex items-center gap-1.5 rounded-md px-3 py-1.5 text-xs font-semibold transition-colors ${
            pageTab === "storage"
              ? "bg-primary text-primary-foreground"
              : "text-muted-foreground hover:text-foreground"
          }`}
        >
          <HardDrive className="h-3.5 w-3.5" />
          Object Storage (MinIO / RustFS / GCS / S3)
        </button>
        <button
          type="button"
          onClick={() => setPageTab("push")}
          className={`inline-flex items-center gap-1.5 rounded-md px-3 py-1.5 text-xs font-semibold transition-colors ${
            pageTab === "push"
              ? "bg-primary text-primary-foreground"
              : "text-muted-foreground hover:text-foreground"
          }`}
        >
          <Bell className="h-3.5 w-3.5" />
          Push Notification (FCM)
        </button>
      </div>

      {pageTab === "storage" ? (
        <ObjectStorageSettingsPanel canManage={canManage} />
      ) : pageTab === "push" ? (
        <PushNotificationSettingsPanel canManage={canManage} />
      ) : (
        <>
      {connectors.length > 0 && (
        <div className="flex flex-wrap items-center gap-1.5">
          <Button
            type="button"
            size="sm"
            variant={statusFilter === "ALL" ? "default" : "outline"}
            onClick={() => setStatusFilter("ALL")}
            className="h-7 px-2.5 text-xs tabular-nums"
          >
            Semua ({connectors.length})
          </Button>
          <Button
            type="button"
            size="sm"
            variant={statusFilter === "ACTIVE" ? "default" : "outline"}
            onClick={() => setStatusFilter("ACTIVE")}
            className="h-7 px-2.5 text-xs tabular-nums"
          >
            Aktif ({activeCount})
          </Button>
          <Button
            type="button"
            size="sm"
            variant={statusFilter === "INACTIVE" ? "default" : "outline"}
            onClick={() => setStatusFilter("INACTIVE")}
            className="h-7 px-2.5 text-xs tabular-nums"
          >
            Nonaktif ({inactiveCount})
          </Button>
        </div>
      )}

      {successMsg && (
        <div className="flex items-start gap-2 rounded-md border border-status-available/30 bg-status-available-soft px-3.5 py-2.5 text-sm text-status-available">
          <CheckCircle2 className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{successMsg}</span>
        </div>
      )}

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-md border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      {loading ? (
        <div className="grid grid-cols-1 gap-4 md:grid-cols-2 lg:grid-cols-3">
          {[1, 2, 3].map((i) => (
            <div
              key={i}
              className="h-44 animate-pulse rounded-lg bg-secondary"
            />
          ))}
        </div>
      ) : filteredConnectors.length === 0 ? (
        <Card className="p-10 text-center space-y-2">
          <PlugZap className="mx-auto h-7 w-7 text-muted-subtle" />
          <p className="text-sm text-muted-foreground">
            {connectors.length === 0
              ? "Belum ada konektor integrasi eksternal."
              : "Tidak ada konektor pada filter status ini."}
          </p>
          {connectors.length === 0 && canManage && (
            <Button size="sm" variant="outline" onClick={openCreateModal}>
              Tambah Konektor Pertama
            </Button>
          )}
        </Card>
      ) : (
        <div className="grid grid-cols-1 gap-4 md:grid-cols-2 lg:grid-cols-3">
          {filteredConnectors.map((c) => {
            const isToggling = togglingId === c.id;
            const badHdr =
              c.auth_type === "API_KEY" &&
              Boolean(c.auth_header_name) &&
              !isValidHeaderName(c.auth_header_name || "");
            return (
              <Card
                key={c.id}
                className={`cursor-pointer hover:bg-secondary/30 transition-colors ${
                  c.is_active ? "" : "opacity-80 border-dashed"
                }`}
                onClick={() => {
                  setSelected(c);
                  setDrawerTab("auth");
                  setTestResult(null);
                  setDryRunResult(null);
                  if (Object.keys(c.field_mapping_json || {}).length > 0) {
                    setMappingText(
                      JSON.stringify(c.field_mapping_json, null, 2)
                    );
                  }
                }}
              >
                <CardHeader className="pb-2 flex flex-row items-start justify-between space-y-0 gap-2">
                  <div className="min-w-0">
                    <CardTitle className="text-sm truncate">{c.name}</CardTitle>
                    <p className="font-mono text-[11px] text-muted-foreground">
                      {c.code} &middot; {c.connector_type}
                    </p>
                  </div>
                  <StatusBadge
                    status={
                      c.is_active
                        ? c.last_sync_status || "CONNECTED"
                        : "INACTIVE"
                    }
                  />
                </CardHeader>
                <CardContent className="space-y-3 text-xs text-muted-foreground">
                  <p className="font-mono truncate" title={c.base_url}>
                    {c.base_url}
                  </p>
                  {badHdr && (
                    <p className="flex items-center gap-1 text-[11px] text-status-overdue font-medium">
                      <AlertTriangle className="h-3.5 w-3.5 shrink-0" />
                      Header Name perlu diperbaiki (klik Edit)
                    </p>
                  )}
                  <p className="tabular-nums truncate">
                    Sync terakhir:{" "}
                    {c.last_sync_at
                      ? formatDateTimeID(c.last_sync_at)
                      : "Belum pernah"}
                  </p>
                  {canManage && (
                    <div
                      className="flex flex-wrap items-center justify-between gap-1.5 pt-2 border-t border-border/60"
                      onClick={(e) => e.stopPropagation()}
                    >
                      <Button
                        type="button"
                        variant="outline"
                        size="sm"
                        className={`h-7 px-2.5 text-xs ${
                          c.is_active
                            ? "text-muted-foreground hover:text-foreground"
                            : "border-status-available/40 text-status-available hover:bg-status-available-soft"
                        }`}
                        disabled={isToggling}
                        onClick={() => handleToggleActive(c)}
                        title={
                          c.is_active
                            ? "Nonaktifkan konektor"
                            : "Aktifkan konektor"
                        }
                      >
                        <Power className="h-3.5 w-3.5" />
                        {isToggling
                          ? "Memproses..."
                          : c.is_active
                            ? "Nonaktifkan"
                            : "Aktifkan"}
                      </Button>

                      <div className="flex items-center gap-1">
                        <Button
                          type="button"
                          variant="ghost"
                          size="sm"
                          className="h-7 px-2 text-xs"
                          onClick={() => openEditModal(c)}
                          title="Edit konektor"
                        >
                          <Pencil className="h-3.5 w-3.5" />
                          Edit
                        </Button>
                        <Button
                          type="button"
                          variant="ghost"
                          size="sm"
                          className="h-7 px-2 text-xs text-status-overdue hover:text-status-overdue hover:bg-status-overdue-soft"
                          onClick={() => setDeleteTarget(c)}
                          title="Hapus konektor"
                        >
                          <Trash2 className="h-3.5 w-3.5" />
                          Hapus
                        </Button>
                      </div>
                    </div>
                  )}
                </CardContent>
              </Card>
            );
          })}
        </div>
      )}

      {/* Detail Drawer (3 Tabs) */}
      <DrawerModal
        open={Boolean(selected)}
        onClose={() => setSelected(null)}
        title={selected ? `${selected.name} (${selected.code})` : ""}
        description={selected?.base_url}
        size="xl"
      >
        {selected && (
          <div className="space-y-4">
            <div className="flex flex-wrap items-center justify-between gap-2 border-b border-border pb-2">
              <div className="flex gap-1.5">
                <Button
                  size="sm"
                  variant={drawerTab === "auth" ? "default" : "ghost"}
                  onClick={() => setDrawerTab("auth")}
                >
                  Koneksi &amp; Auth
                </Button>
                <Button
                  size="sm"
                  variant={drawerTab === "mapping" ? "default" : "ghost"}
                  onClick={() => setDrawerTab("mapping")}
                >
                  Field Mapping &amp; Dry-Run
                </Button>
                <Button
                  size="sm"
                  variant={drawerTab === "sync" ? "default" : "ghost"}
                  onClick={() => setDrawerTab("sync")}
                >
                  Jadwal &amp; Sync
                </Button>
              </div>
              {canManage && (
                <div className="flex flex-wrap items-center gap-1.5">
                  <Button
                    size="sm"
                    variant="outline"
                    disabled={togglingId === selected.id}
                    className={
                      selected.is_active
                        ? ""
                        : "border-status-available/40 text-status-available hover:bg-status-available-soft"
                    }
                    onClick={() => handleToggleActive(selected)}
                  >
                    <Power className="h-3.5 w-3.5" />
                    {togglingId === selected.id
                      ? "Memproses..."
                      : selected.is_active
                        ? "Nonaktifkan"
                        : "Aktifkan"}
                  </Button>
                  <Button
                    size="sm"
                    variant="outline"
                    onClick={() => openEditModal(selected)}
                  >
                    <Pencil className="h-3.5 w-3.5" />
                    Edit
                  </Button>
                  <Button
                    size="sm"
                    variant="outline"
                    className="border-status-overdue/30 text-status-overdue hover:bg-status-overdue-soft hover:text-status-overdue"
                    onClick={() => setDeleteTarget(selected)}
                  >
                    <Trash2 className="h-3.5 w-3.5" />
                    Hapus
                  </Button>
                </div>
              )}
            </div>

            {!selected.is_active && (
              <div className="flex items-start gap-2 rounded-md border border-border bg-secondary/50 px-3 py-2 text-xs text-muted-foreground">
                <AlertCircle className="mt-0.5 h-3.5 w-3.5 shrink-0" />
                <span>
                  Konektor ini sedang <strong>Nonaktif</strong>. Sinkronisasi
                  otomatis dan Sync Now dinonaktifkan sampai konektor diaktifkan
                  kembali.
                </span>
              </div>
            )}

            {drawerTab === "auth" && (
              <div className="space-y-4 text-sm">
                <div className="grid grid-cols-1 sm:grid-cols-2 gap-3 rounded-md border border-border bg-secondary/40 p-3 text-xs">
                  <div className="sm:col-span-2">
                    <p className="text-muted-foreground">Base URL</p>
                    <p className="font-mono font-semibold break-all">
                      {selected.base_url}
                    </p>
                  </div>
                  <div>
                    <p className="text-muted-foreground">Status Konektor</p>
                    <div className="mt-1">
                      <StatusBadge
                        status={selected.is_active ? "ACTIVE" : "INACTIVE"}
                      />
                    </div>
                  </div>
                  <div>
                    <p className="text-muted-foreground">Tipe Auth</p>
                    <p className="font-mono font-semibold">
                      {selected.auth_type}
                    </p>
                  </div>
                  {selected.auth_type === "API_KEY" && (
                    <div>
                      <p className="text-muted-foreground">Header Name</p>
                      <p
                        className={`font-mono font-semibold break-all ${
                          selected.auth_header_name &&
                          !isValidHeaderName(selected.auth_header_name)
                            ? "text-status-overdue"
                            : ""
                        }`}
                      >
                        {selected.auth_header_name || "X-API-Key"}
                      </p>
                    </div>
                  )}
                  <div>
                    <p className="text-muted-foreground">
                      Kredensial (Masked)
                    </p>
                    <p className="font-mono font-semibold">
                      {selected.auth_config_mask}
                    </p>
                  </div>
                </div>
                <Button
                  size="sm"
                  variant="accent"
                  onClick={handleTestConnection}
                  disabled={testing}
                >
                  <Play className="h-3.5 w-3.5" />
                  {testing ? "Menguji..." : "Test Connection"}
                </Button>
                {testResult && (
                  <div
                    className={`rounded-md border p-3 text-xs tabular-nums ${
                      testResult.reachable
                        ? "border-status-available/30 bg-status-available-soft text-status-available"
                        : "border-status-overdue/30 bg-status-overdue-soft text-status-overdue"
                    }`}
                  >
                    <p className="font-semibold flex items-center gap-1.5">
                      {testResult.reachable ? (
                        <CheckCircle2 className="h-4 w-4 shrink-0" />
                      ) : (
                        <AlertCircle className="h-4 w-4 shrink-0" />
                      )}
                      <span>{testResult.message}</span>
                    </p>
                  </div>
                )}
              </div>
            )}

            {drawerTab === "mapping" && (
              <div className="space-y-3 text-xs">
                <div className="space-y-1">
                  <Label>
                    field_mapping_json (Target -&gt; Source Dot-Path)
                  </Label>
                  <Textarea
                    value={mappingText}
                    onChange={(e) => setMappingText(e.target.value)}
                    className="font-mono text-xs min-h-[120px]"
                  />
                </div>
                <div className="space-y-1">
                  <Label>Sample Payload JSON (Maks. 5 Baris)</Label>
                  <Textarea
                    value={sampleText}
                    onChange={(e) => setSampleText(e.target.value)}
                    className="font-mono text-xs min-h-[100px]"
                  />
                </div>
                <div className="flex gap-2">
                  <Button size="sm" variant="outline" onClick={handleDryRun}>
                    Dry-Run Preview
                  </Button>
                  {canManage && (
                    <Button
                      size="sm"
                      variant="accent"
                      onClick={handleSaveMapping}
                      disabled={mappingSaving}
                    >
                      {mappingSaving ? "Menyimpan..." : "Simpan Mapping"}
                    </Button>
                  )}
                </div>
                {dryRunResult && (
                  <pre className="max-h-48 overflow-auto rounded-md border border-border bg-secondary/40 p-3 font-mono text-[11px]">
                    {JSON.stringify(dryRunResult, null, 2)}
                  </pre>
                )}
              </div>
            )}

            {drawerTab === "sync" && (
              <div className="space-y-4 text-xs">
                <div className="flex flex-wrap items-center justify-between gap-2 rounded-md border border-border bg-secondary/40 p-3">
                  <div className="space-y-1">
                    <p className="text-muted-foreground">
                      Cron Schedule:{" "}
                      <span className="font-mono font-semibold text-foreground">
                        {selected.sync_cron || "0 */6 * * *"}
                      </span>
                    </p>
                    <p className="text-muted-foreground tabular-nums">
                      Sync Terakhir:{" "}
                      <span className="font-semibold text-foreground">
                        {selected.last_sync_at
                          ? formatDateTimeID(selected.last_sync_at)
                          : "Belum pernah"}
                      </span>
                    </p>
                  </div>
                  <StatusBadge
                    status={selected.last_sync_status || "CONNECTED"}
                  />
                </div>

                {selected.connector_type === "HRIS" && (
                  <div className="rounded-md border border-border p-3 space-y-3">
                    <div>
                      <p className="font-semibold text-foreground">
                        Rentang Penarikan Jadwal &amp; Kehadiran Supir
                      </p>
                      <p className="text-[11px] text-muted-foreground">
                        Sync Now akan menarik sekaligus Master Karyawan
                        (/employees), Hierarki Atasan (/approvals/hierarchy),
                        Master Supir (/drivers), dan Kehadiran/Shift
                        (/drivers/attendance) tanpa menimpa data SIM manual.
                      </p>
                    </div>
                    <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                      <div className="space-y-1">
                        <Label>Dari Tanggal</Label>
                        <Input
                          type="date"
                          value={attFrom}
                          onChange={(e) => setAttFrom(e.target.value)}
                          className="font-mono text-xs tabular-nums"
                        />
                      </div>
                      <div className="space-y-1">
                        <Label>Sampai Tanggal</Label>
                        <Input
                          type="date"
                          value={attTo}
                          onChange={(e) => setAttTo(e.target.value)}
                          className="font-mono text-xs tabular-nums"
                        />
                      </div>
                    </div>
                  </div>
                )}

                <Button
                  size="sm"
                  variant="accent"
                  onClick={handleSyncNow}
                  disabled={syncing || !selected.is_active}
                  title={
                    !selected.is_active
                      ? "Aktifkan konektor terlebih dahulu untuk menjalankan Sync Now"
                      : undefined
                  }
                >
                  <RefreshCw
                    className={`h-3.5 w-3.5 ${syncing ? "animate-spin" : ""}`}
                  />
                  {syncing
                    ? "Menarik data dari HRIS Bridge..."
                    : "Sync Now (Tarik Data)"}
                </Button>

                {(empSum || hierSum || drvSum || attSum) ? (
                  <div className="space-y-3">
                    <div className="grid grid-cols-2 gap-2.5 sm:grid-cols-4 tabular-nums">
                      {empSum && (
                        <div className="rounded-md border border-border bg-secondary/30 p-2.5">
                          <p className="text-[11px] text-muted-foreground">
                            Karyawan
                          </p>
                          <p className="text-sm font-bold text-foreground">
                            {empSum.fetched ?? 0} ditarik
                          </p>
                          <p className="text-[11px] text-muted-foreground">
                            +{empSum.created ?? 0} baru &middot;{" "}
                            {empSum.updated ?? 0} upd &middot;{" "}
                            {empSum.failed ?? 0} gagal
                          </p>
                        </div>
                      )}
                      {hierSum && (
                        <div className="rounded-md border border-border bg-secondary/30 p-2.5">
                          <p className="text-[11px] text-muted-foreground">
                            Hierarki Atasan
                          </p>
                          <p className="text-sm font-bold text-foreground">
                            {hierSum.updated ?? 0} diset
                          </p>
                          <p className="text-[11px] text-muted-foreground">
                            {hierSum.fetched ?? 0} baca &middot;{" "}
                            {hierSum.skipped ?? 0} skip
                          </p>
                        </div>
                      )}
                      {drvSum && (
                        <div className="rounded-md border border-border bg-secondary/30 p-2.5">
                          <p className="text-[11px] text-muted-foreground">
                            Master Supir
                          </p>
                          <p className="text-sm font-bold text-foreground">
                            {drvSum.fetched ?? 0} supir
                          </p>
                          <p className="text-[11px] text-muted-foreground">
                            +{drvSum.created ?? 0} baru &middot;{" "}
                            {drvSum.updated ?? 0} upd
                          </p>
                        </div>
                      )}
                      {attSum && (
                        <div className="rounded-md border border-border bg-secondary/30 p-2.5">
                          <p className="text-[11px] text-muted-foreground">
                            Jadwal &amp; Absen
                          </p>
                          <p className="text-sm font-bold text-foreground">
                            {attSum.fetched ?? 0} baris
                          </p>
                          <p className="text-[11px] text-muted-foreground">
                            +{attSum.created ?? 0} baru &middot;{" "}
                            {attSum.updated ?? 0} upd &middot;{" "}
                            {attSum.skipped ?? 0} skip
                          </p>
                        </div>
                      )}
                    </div>

                    {syncWarnings.length > 0 && (
                      <div className="rounded-md border border-status-due-soon/40 bg-status-due-soon-soft p-3 text-xs text-foreground space-y-1">
                        <p className="font-semibold flex items-center gap-1.5">
                          <AlertTriangle className="h-3.5 w-3.5 shrink-0" />
                          Catatan Sinkronisasi
                        </p>
                        <ul className="list-disc pl-4 space-y-0.5 text-[11px]">
                          {syncWarnings.map((w, idx) => (
                            <li key={idx}>{w}</li>
                          ))}
                        </ul>
                      </div>
                    )}

                    {syncErrors.length > 0 && (
                      <div className="rounded-md border border-status-overdue/30 bg-status-overdue-soft p-3 text-xs text-status-overdue space-y-1">
                        <p className="font-semibold">
                          Sample Error Record ({syncErrors.length})
                        </p>
                        <ul className="list-disc pl-4 space-y-0.5 font-mono text-[11px]">
                          {syncErrors.map((er, idx) => (
                            <li key={idx}>{er}</li>
                          ))}
                        </ul>
                      </div>
                    )}
                  </div>
                ) : (
                  <p className="text-muted-foreground">
                    Summary Terakhir:{" "}
                    <span className="font-mono break-all">
                      {JSON.stringify(selected.last_sync_summary)}
                    </span>
                  </p>
                )}
              </div>
            )}
          </div>
        )}
      </DrawerModal>

      {/* Create / Edit Connector Drawer */}
      <DrawerModal
        open={formOpen}
        onClose={() => {
          setFormOpen(false);
          setEditingConnector(null);
        }}
        title={
          editingConnector
            ? `Edit Konektor: ${editingConnector.code}`
            : "Tambah Konektor Integrasi"
        }
        description={
          editingConnector
            ? "Kosongkan kolom API Key / Token bila tidak ingin mengganti kredensial tersimpan."
            : "Kredensial akan dienkripsi AES-256-GCM sebelum disimpan ke database."
        }
        size="md"
        footer={
          <>
            <Button
              variant="outline"
              onClick={() => {
                setFormOpen(false);
                setEditingConnector(null);
              }}
            >
              Batal
            </Button>
            <Button
              variant="accent"
              form="conn-form"
              type="submit"
              disabled={saving}
            >
              {saving
                ? "Menyimpan..."
                : editingConnector
                  ? "Simpan Perubahan"
                  : "Simpan"}
            </Button>
          </>
        }
      >
        <form
          id="conn-form"
          onSubmit={handleSaveConnector}
          autoComplete="off"
          className="space-y-4"
        >
          {headerInvalidNotice && (
            <div className="flex items-start gap-2 rounded-md border border-status-due-soon/40 bg-status-due-soon-soft p-2.5 text-xs text-foreground">
              <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0" />
              <span>{headerInvalidNotice}</span>
            </div>
          )}

          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label>Kode</Label>
              <Input
                name="connector_code"
                autoComplete="off"
                placeholder="HRIS-SYGMA"
                value={code}
                onChange={(e) => setCode(e.target.value)}
                className="font-mono uppercase"
                required
              />
            </div>
            <div className="space-y-1.5">
              <Label>Tipe</Label>
              <Select
                value={ctype}
                onChange={(e) =>
                  setCtype(
                    e.target.value as IntegrationConnector["connector_type"]
                  )
                }
              >
                <option value="HRIS">HRIS</option>
                <option value="ERP">ERP</option>
                <option value="WHATSAPP">WHATSAPP</option>
                <option value="GPS_TRACKER">GPS_TRACKER</option>
                <option value="SSO_OIDC">SSO_OIDC</option>
              </Select>
            </div>
          </div>

          <div className="space-y-1.5">
            <Label>Nama Konektor</Label>
            <Input
              name="connector_display_name"
              autoComplete="off"
              placeholder="HRIS Bridge Syaamil Group"
              value={name}
              onChange={(e) => setName(e.target.value)}
              required
            />
          </div>

          <div className="space-y-1.5">
            <Label>Base URL</Label>
            <Input
              name="connector_base_url"
              autoComplete="off"
              spellCheck={false}
              placeholder="http://127.0.0.1:8081/api/v1/hris"
              value={baseUrl}
              onChange={(e) => setBaseUrl(e.target.value)}
              onBlur={() => setBaseUrl((prev) => sanitizeBaseUrlInput(prev))}
              className="font-mono text-xs"
              required
            />
            <p className="text-[11px] text-muted-foreground">
              Awali dengan <span className="font-mono">http://</span> atau{" "}
              <span className="font-mono">https://</span> tanpa tanda kurung
              siku.
            </p>
          </div>

          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5">
              <Label>Auth Type</Label>
              <Select
                value={authType}
                onChange={(e) =>
                  setAuthType(
                    e.target.value as IntegrationConnector["auth_type"]
                  )
                }
              >
                <option value="API_KEY">API_KEY</option>
                <option value="BEARER">BEARER</option>
                <option value="BASIC">BASIC</option>
                <option value="OAUTH2_CLIENT">OAUTH2_CLIENT</option>
                <option value="NONE">NONE</option>
              </Select>
            </div>

            {authType === "API_KEY" && (
              <div className="space-y-1.5">
                <Label>Header Name</Label>
                <Input
                  name="connector_http_header_key"
                  autoComplete="off"
                  autoCorrect="off"
                  autoCapitalize="off"
                  spellCheck={false}
                  placeholder="X-API-Key"
                  value={headerName}
                  onChange={(e) => setHeaderName(e.target.value)}
                  className={`font-mono text-xs ${
                    headerName.trim() !== "" && !isValidHeaderName(headerName)
                      ? "border-status-overdue"
                      : ""
                  }`}
                  required
                />
                {headerName.trim() !== "" && !isValidHeaderName(headerName) && (
                  <p className="text-[11px] text-status-overdue">
                    Hanya huruf, angka, dan &apos;-&apos; (contoh: X-API-Key).
                  </p>
                )}
              </div>
            )}

            {(authType === "BEARER" || authType === "OAUTH2_CLIENT") && (
              <div className="space-y-1.5">
                <Label>
                  {authType === "BEARER" ? "Bearer Token" : "Client Secret"}
                </Label>
                <Input
                  name="connector_bearer_secret"
                  type="password"
                  autoComplete="new-password"
                  placeholder={
                    editingConnector
                      ? "Kosongkan jika tidak diubah"
                      : "Masukkan token"
                  }
                  value={apiKeyVal}
                  onChange={(e) => setApiKeyVal(e.target.value)}
                />
              </div>
            )}
          </div>

          {authType === "API_KEY" && (
            <div className="space-y-1.5">
              <Label>API Key / Token</Label>
              <Input
                name="connector_api_key_secret"
                type="password"
                autoComplete="new-password"
                placeholder={
                  editingConnector
                    ? "Kosongkan jika tidak mengubah API Key lama"
                    : "Masukkan API Key dari .env service"
                }
                value={apiKeyVal}
                onChange={(e) => setApiKeyVal(e.target.value)}
              />
            </div>
          )}

          {authType === "BASIC" && (
            <div className="grid grid-cols-2 gap-3">
              <div className="space-y-1.5">
                <Label>Username</Label>
                <Input
                  name="connector_basic_user"
                  autoComplete="off"
                  placeholder={
                    editingConnector ? "Kosongkan jika tetap" : "Username"
                  }
                  value={basicUser}
                  onChange={(e) => setBasicUser(e.target.value)}
                />
              </div>
              <div className="space-y-1.5">
                <Label>Password</Label>
                <Input
                  name="connector_basic_pass"
                  type="password"
                  autoComplete="new-password"
                  placeholder={
                    editingConnector ? "Kosongkan jika tetap" : "Password"
                  }
                  value={basicPass}
                  onChange={(e) => setBasicPass(e.target.value)}
                />
              </div>
            </div>
          )}

          <div className="grid grid-cols-2 gap-3 pt-1">
            <div className="space-y-1.5">
              <Label>Jadwal Sync (Cron)</Label>
              <Input
                name="connector_sync_cron"
                autoComplete="off"
                placeholder="0 */6 * * *"
                value={syncCron}
                onChange={(e) => setSyncCron(e.target.value)}
                className="font-mono text-xs"
              />
            </div>
            <div className="flex flex-col justify-end gap-2 pb-1 text-xs">
              <label className="flex items-center gap-2 cursor-pointer">
                <input
                  type="checkbox"
                  checked={syncEnabled}
                  onChange={(e) => setSyncEnabled(e.target.checked)}
                  className="h-4 w-4 rounded border-border"
                />
                <span>Aktifkan Jadwal Sync</span>
              </label>
              {editingConnector && (
                <label className="flex items-center gap-2 cursor-pointer">
                  <input
                    type="checkbox"
                    checked={isActive}
                    onChange={(e) => setIsActive(e.target.checked)}
                    className="h-4 w-4 rounded border-border"
                  />
                  <span>Status Konektor Aktif</span>
                </label>
              )}
            </div>
          </div>
        </form>
      </DrawerModal>

      {/* Delete Confirmation Modal */}
      <DrawerModal
        open={Boolean(deleteTarget)}
        onClose={() => !deleting && setDeleteTarget(null)}
        title="Hapus Konektor Integrasi"
        description="Tindakan ini akan menghapus konektor dari Integration Hub dan dicatat pada Audit Log."
        size="md"
        footer={
          <>
            <Button
              variant="outline"
              onClick={() => setDeleteTarget(null)}
              disabled={deleting}
            >
              Batal
            </Button>
            <Button
              variant="default"
              className="bg-status-overdue text-white hover:bg-status-overdue/90"
              onClick={handleConfirmDelete}
              disabled={deleting}
            >
              <Trash2 className="h-3.5 w-3.5" />
              {deleting ? "Menghapus..." : "Ya, Hapus Konektor"}
            </Button>
          </>
        }
      >
        {deleteTarget && (
          <div className="space-y-3 text-sm">
            <p>
              Apakah Anda yakin ingin menghapus konektor{" "}
              <span className="font-semibold text-foreground">
                {deleteTarget.name}
              </span>{" "}
              (<span className="font-mono text-xs">{deleteTarget.code}</span>)?
            </p>
            <div className="rounded-md border border-border bg-secondary/40 p-3 text-xs space-y-1">
              <p className="text-muted-foreground">Base URL:</p>
              <p className="font-mono break-all text-foreground">
                {deleteTarget.base_url}
              </p>
            </div>
            <p className="text-xs text-muted-foreground">
              Webhook yang terhubung ke konektor ini tidak ikut terhapus, namun
              relasi konektornya akan dilepas.
            </p>
          </div>
        )}
      </DrawerModal>
        </>
      )}
    </div>
  );
}

export default function IntegrationsPage() {
  return (
    <RouteGuard permission="view:settings_integrations">
      <React.Suspense
        fallback={
          <div className="rounded-xl border border-border bg-card p-8 text-center text-sm text-muted-foreground">
            Memuat pengaturan integrasi...
          </div>
        }
      >
        <IntegrationsContent />
      </React.Suspense>
    </RouteGuard>
  );
}
