"use client";

import * as React from "react";
import type { ColumnDef } from "@tanstack/react-table";
import { AlertCircle, Copy, History, Plus, RefreshCw, RotateCcw, Send } from "lucide-react";
import {
  ApiClientError,
  createWebhook,
  getWebhookDeliveries,
  getWebhooks,
  replayWebhookDelivery,
  rotateWebhookSecret,
  testWebhook,
} from "@/lib/api";
import type { Webhook, WebhookDelivery } from "@/lib/types";
import { formatDateTimeID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { DataTable } from "@/components/ui/DataTable";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { RouteGuard, useRole } from "@/components/domain/RoleContext";

function WebhooksContent() {
  const { can } = useRole();
  const canManage = can("action:manage_integrations");

  const [tab, setTab] = React.useState<"OUTBOUND" | "INBOUND">("OUTBOUND");
  const [hooks, setHooks] = React.useState<Webhook[]>([]);
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  const [createOpen, setCreateOpen] = React.useState(false);
  const [name, setName] = React.useState("");
  const [targetUrl, setTargetUrl] = React.useState("https://");
  const [eventsText, setEventsText] = React.useState("booking.approved,booking.overdue");
  const [plainSecret, setPlainSecret] = React.useState<string | null>(null);
  const [saving, setSaving] = React.useState(false);

  // Delivery Log Drawer
  const [logHook, setLogHook] = React.useState<Webhook | null>(null);
  const [deliveries, setDeliveries] = React.useState<WebhookDelivery[]>([]);
  const [selectedDel, setSelectedDel] = React.useState<WebhookDelivery | null>(null);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const list = await getWebhooks(tab);
      setHooks(list);
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? err.message : "Gagal memuat daftar webhook.");
    } finally {
      setLoading(false);
    }
  }, [tab]);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  const openDeliveries = async (hook: Webhook) => {
    setLogHook(hook);
    setSelectedDel(null);
    const res = await getWebhookDeliveries(hook.id).catch(() => ({ items: [] }));
    setDeliveries(res.items);
  };

  const handleCreate = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaving(true);
    setErrorMsg(null);
    try {
      const res = await createWebhook({
        direction: tab,
        name: name.trim(),
        target_url: tab === "OUTBOUND" ? targetUrl.trim() : undefined,
        events: eventsText.split(",").map((s) => s.trim()).filter(Boolean),
      });
      setPlainSecret(res.signing_secret);
      setName("");
      await loadData();
    } catch (err) {
      setErrorMsg(err instanceof ApiClientError ? `[${err.code}] ${err.message}` : "Gagal membuat webhook.");
    } finally {
      setSaving(false);
    }
  };

  const columns = React.useMemo<ColumnDef<Webhook, unknown>[]>(
    () => [
      {
        accessorKey: "name",
        header: "Nama & Endpoint",
        cell: ({ row }) => (
          <div>
            <p className="font-semibold text-foreground">{row.original.name}</p>
            <p className="font-mono text-[11px] text-muted-foreground truncate max-w-[260px]">
              {row.original.direction === "OUTBOUND"
                ? row.original.target_url
                : `/webhooks/inbound/${row.original.endpoint_token}`}
            </p>
          </div>
        ),
      },
      {
        accessorKey: "events",
        header: "Events",
        cell: ({ row }) => (
          <span className="font-mono text-[11px] text-muted-foreground">
            {row.original.events.join(", ")}
          </span>
        ),
      },
      {
        accessorKey: "is_active",
        header: "Status",
        cell: ({ row }) => <StatusBadge status={row.original.is_active ? "ACTIVE" : "INACTIVE"} />,
      },
      {
        id: "actions",
        header: "Aksi",
        enableSorting: false,
        cell: ({ row }) => (
          <div className="flex flex-wrap gap-1.5" onClick={(e) => e.stopPropagation()}>
            <Button size="sm" variant="outline" className="h-7 px-2 text-xs" onClick={() => openDeliveries(row.original)}>
              <History className="h-3 w-3" />
              Logs
            </Button>
            {row.original.direction === "OUTBOUND" && (
              <Button
                size="sm"
                variant="outline"
                className="h-7 px-2 text-xs"
                onClick={async () => {
                  await testWebhook(row.original.id);
                  await openDeliveries(row.original);
                }}
              >
                <Send className="h-3 w-3" />
                Test
              </Button>
            )}
            {canManage && (
              <Button
                size="sm"
                variant="secondary"
                className="h-7 px-2 text-xs"
                onClick={async () => {
                  const res = await rotateWebhookSecret(row.original.id, 24);
                  setPlainSecret(res.signing_secret);
                  setCreateOpen(true);
                  await loadData();
                }}
              >
                <RotateCcw className="h-3 w-3" />
                Rotate
              </Button>
            )}
          </div>
        ),
      },
    ],
    // eslint-disable-next-line react-hooks/exhaustive-deps
    [canManage, loadData]
  );

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-xl font-semibold text-foreground">
            Inbound & Outbound Webhooks
          </h1>
          <p className="text-sm text-muted-foreground">
            Rotasi HMAC secret (grace period 24 jam), Send Test Event, Delivery Logs, dan Replay.
          </p>
        </div>
        <div className="flex items-center gap-2">
          <Button variant="outline" size="sm" onClick={loadData} disabled={loading}>
            <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
            Muat Ulang
          </Button>
          {canManage && (
            <Button variant="accent" size="sm" onClick={() => { setPlainSecret(null); setCreateOpen(true); }}>
              <Plus className="h-3.5 w-3.5" />
              Tambah Webhook
            </Button>
          )}
        </div>
      </div>

      <div className="flex gap-2 border-b border-border pb-2">
        <Button size="sm" variant={tab === "OUTBOUND" ? "default" : "ghost"} onClick={() => setTab("OUTBOUND")}>Outbound (WA / n8n / ERP)</Button>
        <Button size="sm" variant={tab === "INBOUND" ? "default" : "ghost"} onClick={() => setTab("INBOUND")}>Inbound (HRIS / GPS)</Button>
      </div>

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-md border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      <DataTable columns={columns} data={hooks} loading={loading} emptyMessage={`Belum ada webhook ${tab}.`} />

      {/* Create / Secret Display Drawer */}
      <DrawerModal open={createOpen} onClose={() => setCreateOpen(false)} title={plainSecret ? "Signing Secret Webhook" : `Tambah Webhook ${tab}`} size="md" footer={<Button variant="outline" onClick={() => setCreateOpen(false)}>Tutup</Button>}>
        {plainSecret ? (
          <Card className="space-y-3 border-status-available/40 bg-status-available-soft p-4">
            <p className="text-xs font-semibold text-status-available">Salin Signing Secret (hanya tampil 1 kali)</p>
            <div className="flex items-center gap-2">
              <Input readOnly value={plainSecret} className="font-mono text-xs bg-card" />
              <Button size="sm" variant="secondary" onClick={() => navigator.clipboard.writeText(plainSecret)}>
                <Copy className="h-3.5 w-3.5" />
                Copy
              </Button>
            </div>
          </Card>
        ) : (
          <form onSubmit={handleCreate} className="space-y-4">
            <div className="space-y-1.5"><Label>Nama Webhook</Label><Input value={name} onChange={(e) => setName(e.target.value)} required /></div>
            {tab === "OUTBOUND" && (
              <div className="space-y-1.5"><Label>Target URL</Label><Input value={targetUrl} onChange={(e) => setTargetUrl(e.target.value)} className="font-mono" required /></div>
            )}
            <div className="space-y-1.5"><Label>Events (pisahkan koma)</Label><Input value={eventsText} onChange={(e) => setEventsText(e.target.value)} className="font-mono text-xs" required /></div>
            <Button type="submit" variant="accent" className="w-full" disabled={saving}>Simpan Webhook</Button>
          </form>
        )}
      </DrawerModal>

      {/* Delivery Logs Drawer */}
      <DrawerModal open={Boolean(logHook)} onClose={() => setLogHook(null)} title={logHook ? `Delivery Logs · ${logHook.name}` : ""} size="xl">
        <div className="space-y-4">
          <div className="divide-y divide-border rounded-lg border border-border">
            {deliveries.length === 0 ? (
              <p className="p-6 text-center text-xs text-muted-foreground">Belum ada riwayat pengiriman.</p>
            ) : (
              deliveries.map((d) => (
                <div key={d.id} className="flex flex-wrap items-center justify-between gap-2 px-4 py-2.5 text-xs hover:bg-secondary/40 cursor-pointer" onClick={() => setSelectedDel(d)}>
                  <div className="space-y-0.5">
                    <div className="flex items-center gap-2">
                      <StatusBadge status={d.status} />
                      <span className="font-mono font-semibold">{d.event_name}</span>
                      <span className="font-mono text-muted-foreground tabular-nums">HTTP {d.response_status ?? "-"} · {d.duration_ms ?? 0} ms · #{d.attempt_count}</span>
                    </div>
                    <p className="font-mono text-[10px] text-muted-foreground tabular-nums">{formatDateTimeID(d.created_at)}</p>
                  </div>
                  {d.direction === "OUTBOUND" && (
                    <Button
                      size="sm"
                      variant="outline"
                      className="h-7 text-xs"
                      onClick={async (e) => {
                        e.stopPropagation();
                        await replayWebhookDelivery(d.id);
                        if (logHook) await openDeliveries(logHook);
                      }}
                    >
                      <RotateCcw className="h-3 w-3" />
                      Replay
                    </Button>
                  )}
                </div>
              ))
            )}
          </div>
          {selectedDel && (
            <div className="space-y-2 rounded-lg border border-border bg-secondary/30 p-3 text-xs">
              <p className="font-semibold">Payload JSON</p>
              <pre className="max-h-40 overflow-auto rounded bg-card p-2 font-mono text-[11px]">{JSON.stringify(selectedDel.request_payload, null, 2)}</pre>
              {selectedDel.response_body && (
                <>
                  <p className="font-semibold">Response Body</p>
                  <pre className="max-h-32 overflow-auto rounded bg-card p-2 font-mono text-[11px]">{selectedDel.response_body}</pre>
                </>
              )}
            </div>
          )}
        </div>
      </DrawerModal>
    </div>
  );
}

export default function WebhooksPage() {
  return (
    <RouteGuard permission="view:settings_webhooks">
      <WebhooksContent />
    </RouteGuard>
  );
}
