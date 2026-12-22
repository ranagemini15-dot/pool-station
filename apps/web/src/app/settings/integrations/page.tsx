"use client";

import * as React from "react";
import { AlertCircle, CheckCircle2, Play, PlugZap, Plus, RefreshCw } from "lucide-react";
import {
  ApiClientError,
  createConnector,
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
import { RouteGuard, useRole } from "@/components/domain/RoleContext";

function IntegrationsContent() {
  const { can } = useRole();
  const canManage = can("action:manage_integrations");

  const [connectors, setConnectors] = React.useState<IntegrationConnector[]>([]);
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  const [createOpen, setCreateOpen] = React.useState(false);
  const [code, setCode] = React.useState("");
  const [name, setName] = React.useState("");
  const [ctype, setCtype] = React.useState<IntegrationConnector["connector_type"]>("HRIS");
  const [baseUrl, setBaseUrl] = React.useState("https://");
  const [authType, setAuthType] = React.useState<IntegrationConnector["auth_type"]>("API_KEY");
  const [apiKeyVal, setApiKeyVal] = React.useState("");
  const [saving, setSaving] = React.useState(false);

  // Detail Drawer (3 Tabs)
  const [selected, setSelected] = React.useState<IntegrationConnector | null>(null);
  const [drawerTab, setDrawerTab] = React.useState<"auth" | "mapping" | "sync">("auth");
  const [testResult, setTestResult] = React.useState<ConnectorTestResponse | null>(null);
  const [mappingText, setMappingText] = React.useState('{\n  "employee_id": "emp.id",\n  "full_name": "emp.name",\n  "email": "emp.email"\n}');
  const [sampleText, setSampleText] = React.useState('[\n  { "emp": { "id": "EMP-901", "name": "Dina P.", "email": "dina@sygma.local" } }\n]');
  const [dryRunResult, setDryRunResult] = React.useState<Array<Record<string, unknown>> | null>(null);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const list = await getConnectors();
      setConnectors(list);
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? err.message : "Gagal memuat konektor integrasi.");
    } finally {
      setLoading(false);
    }
  }, []);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  const handleCreate = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaving(true);
    setErrorMsg(null);
    try {
      await createConnector({
        code: code.trim().toUpperCase(),
        name: name.trim(),
        connector_type: ctype,
        base_url: baseUrl.trim(),
        auth_type: authType,
        auth_config: authType === "API_KEY" ? { api_key: apiKeyVal } : authType === "BEARER" ? { token: apiKeyVal } : {},
        sync_enabled: true,
      });
      setCreateOpen(false);
      setCode("");
      setName("");
      setApiKeyVal("");
      await loadData();
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? `[${err.code}] ${err.message}` : "Gagal menyimpan konektor.");
    } finally {
      setSaving(false);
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
      setErrorMsg(err instanceof Error ? err.message : "Format JSON tidak valid.");
    }
  };

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-xl font-semibold text-foreground">
            Integration Hub (HRIS, ERP, WA & GPS)
          </h1>
          <p className="text-sm text-muted-foreground">
            Kredensial terenkripsi AES-256-GCM, Test Connection, Dynamic Field Mapping + Dry-Run Preview.
          </p>
        </div>
        <div className="flex items-center gap-2">
          <Button variant="outline" size="sm" onClick={loadData} disabled={loading}>
            <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
            Muat Ulang
          </Button>
          {canManage && (
            <Button variant="accent" size="sm" onClick={() => setCreateOpen(true)}>
              <Plus className="h-3.5 w-3.5" />
              Tambah Konektor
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

      {loading ? (
        <div className="grid grid-cols-1 gap-4 md:grid-cols-2 lg:grid-cols-3">
          {[1, 2, 3].map((i) => <div key={i} className="h-36 animate-pulse rounded-lg bg-secondary" />)}
        </div>
      ) : connectors.length === 0 ? (
        <Card className="p-10 text-center space-y-2">
          <PlugZap className="mx-auto h-7 w-7 text-muted-subtle" />
          <p className="text-sm text-muted-foreground">Belum ada konektor integrasi eksternal.</p>
          {canManage && (
            <Button size="sm" variant="outline" onClick={() => setCreateOpen(true)}>Tambah Konektor Pertama</Button>
          )}
        </Card>
      ) : (
        <div className="grid grid-cols-1 gap-4 md:grid-cols-2 lg:grid-cols-3">
          {connectors.map((c) => (
            <Card
              key={c.id}
              className="cursor-pointer hover:bg-secondary/30 transition-colors"
              onClick={() => {
                setSelected(c);
                setDrawerTab("auth");
                setTestResult(null);
                setDryRunResult(null);
                if (Object.keys(c.field_mapping_json || {}).length > 0) {
                  setMappingText(JSON.stringify(c.field_mapping_json, null, 2));
                }
              }}
            >
              <CardHeader className="pb-2 flex flex-row items-start justify-between space-y-0">
                <div>
                  <CardTitle className="text-sm">{c.name}</CardTitle>
                  <p className="font-mono text-[11px] text-muted-foreground">{c.code} · {c.connector_type}</p>
                </div>
                <StatusBadge status={c.is_active ? (c.last_sync_status || "CONNECTED") : "INACTIVE"} />
              </CardHeader>
              <CardContent className="space-y-2 text-xs text-muted-foreground">
                <p className="font-mono truncate">{c.base_url}</p>
                <p className="tabular-nums">
                  Sync terakhir: {c.last_sync_at ? formatDateTimeID(c.last_sync_at) : "Belum pernah"}
                </p>
              </CardContent>
            </Card>
          ))}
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
            <div className="flex gap-1.5 border-b border-border pb-2">
              <Button size="sm" variant={drawerTab === "auth" ? "default" : "ghost"} onClick={() => setDrawerTab("auth")}>Koneksi & Auth</Button>
              <Button size="sm" variant={drawerTab === "mapping" ? "default" : "ghost"} onClick={() => setDrawerTab("mapping")}>Field Mapping & Dry-Run</Button>
              <Button size="sm" variant={drawerTab === "sync" ? "default" : "ghost"} onClick={() => setDrawerTab("sync")}>Jadwal & Sync</Button>
            </div>

            {drawerTab === "auth" && (
              <div className="space-y-4 text-sm">
                <div className="grid grid-cols-2 gap-3 rounded-md border border-border bg-secondary/40 p-3 text-xs">
                  <div><p className="text-muted-foreground">Tipe Auth</p><p className="font-mono font-semibold">{selected.auth_type}</p></div>
                  <div><p className="text-muted-foreground">Kredensial (Masked)</p><p className="font-mono font-semibold">{selected.auth_config_mask}</p></div>
                </div>
                <Button
                  size="sm"
                  variant="accent"
                  onClick={async () => {
                    const res = await testConnector(selected.id);
                    setTestResult(res);
                  }}
                >
                  <Play className="h-3.5 w-3.5" />
                  Test Connection
                </Button>
                {testResult && (
                  <div className={`rounded-md border p-3 text-xs tabular-nums ${testResult.reachable ? "border-status-available/30 bg-status-available-soft text-status-available" : "border-status-overdue/30 bg-status-overdue-soft text-status-overdue"}`}>
                    <p className="font-semibold flex items-center gap-1.5">
                      <CheckCircle2 className="h-4 w-4" />
                      {testResult.message}
                    </p>
                  </div>
                )}
              </div>
            )}

            {drawerTab === "mapping" && (
              <div className="space-y-3 text-xs">
                <div className="space-y-1">
                  <Label>field_mapping_json (Target → Source Dot-Path)</Label>
                  <Textarea value={mappingText} onChange={(e) => setMappingText(e.target.value)} className="font-mono text-xs min-h-[120px]" />
                </div>
                <div className="space-y-1">
                  <Label>Sample Payload JSON (Maks. 5 Baris)</Label>
                  <Textarea value={sampleText} onChange={(e) => setSampleText(e.target.value)} className="font-mono text-xs min-h-[100px]" />
                </div>
                <div className="flex gap-2">
                  <Button size="sm" variant="outline" onClick={handleDryRun}>Dry-Run Preview</Button>
                  {canManage && (
                    <Button
                      size="sm"
                      variant="accent"
                      onClick={async () => {
                        const mapping = JSON.parse(mappingText);
                        await updateConnector(selected.id, { field_mapping_json: mapping });
                        await loadData();
                      }}
                    >
                      Simpan Mapping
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
              <div className="space-y-3 text-xs">
                <p className="text-muted-foreground">
                  Cron Schedule: <span className="font-mono font-semibold text-foreground">{selected.sync_cron || "0 */6 * * *"}</span>
                </p>
                <p className="text-muted-foreground">
                  Summary Terakhir: <span className="font-mono">{JSON.stringify(selected.last_sync_summary)}</span>
                </p>
                <Button
                  size="sm"
                  variant="accent"
                  onClick={async () => {
                    const updated = await syncConnector(selected.id, []);
                    setSelected(updated);
                    await loadData();
                  }}
                >
                  <RefreshCw className="h-3.5 w-3.5" />
                  Sync Now
                </Button>
              </div>
            )}
          </div>
        )}
      </DrawerModal>

      {/* Create Connector Drawer */}
      <DrawerModal open={createOpen} onClose={() => setCreateOpen(false)} title="Tambah Konektor Integrasi" size="md" footer={<><Button variant="outline" onClick={() => setCreateOpen(false)}>Batal</Button><Button variant="accent" form="conn-form" type="submit" disabled={saving}>Simpan</Button></>}>
        <form id="conn-form" onSubmit={handleCreate} className="space-y-4">
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5"><Label>Kode</Label><Input placeholder="HRIS-SYGMA" value={code} onChange={(e) => setCode(e.target.value)} className="font-mono uppercase" required /></div>
            <div className="space-y-1.5"><Label>Tipe</Label><Select value={ctype} onChange={(e) => setCtype(e.target.value as IntegrationConnector["connector_type"])}><option value="HRIS">HRIS</option><option value="ERP">ERP</option><option value="WHATSAPP">WHATSAPP</option><option value="GPS_TRACKER">GPS_TRACKER</option><option value="SSO_OIDC">SSO_OIDC</option></Select></div>
          </div>
          <div className="space-y-1.5"><Label>Nama Konektor</Label><Input value={name} onChange={(e) => setName(e.target.value)} required /></div>
          <div className="space-y-1.5"><Label>Base URL</Label><Input value={baseUrl} onChange={(e) => setBaseUrl(e.target.value)} className="font-mono" required /></div>
          <div className="grid grid-cols-2 gap-3">
            <div className="space-y-1.5"><Label>Auth Type</Label><Select value={authType} onChange={(e) => setAuthType(e.target.value as IntegrationConnector["auth_type"])}><option value="API_KEY">API_KEY</option><option value="BEARER">BEARER</option><option value="BASIC">BASIC</option><option value="NONE">NONE</option></Select></div>
            <div className="space-y-1.5"><Label>API Key / Token</Label><Input type="password" value={apiKeyVal} onChange={(e) => setApiKeyVal(e.target.value)} /></div>
          </div>
        </form>
      </DrawerModal>
    </div>
  );
}

export default function IntegrationsPage() {
  return (
    <RouteGuard permission="view:settings_integrations">
      <IntegrationsContent />
    </RouteGuard>
  );
}
