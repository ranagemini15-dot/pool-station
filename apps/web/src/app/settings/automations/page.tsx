"use client";

import * as React from "react";
import {
  AlertCircle,
  Play,
  Plus,
  RefreshCw,
  Trash2,
  Zap,
} from "lucide-react";
import {
  createWorkflowRule,
  deleteWorkflowRule,
  getWorkflowRules,
  testWorkflowRule,
  updateWorkflowRule,
  type TestWorkflowResult,
  type WorkflowAction,
  type WorkflowCondition,
  type WorkflowRule,
} from "@/lib/fleetio-api";
import { formatDateTimeID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card, CardContent } from "@/components/ui/card";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { FilterToolbar } from "@/components/ui/FilterToolbar";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { MetricStatCard } from "@/components/ui/MetricStatCard";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { Textarea } from "@/components/ui/textarea";
import { RouteGuard, useRole } from "@/components/domain/RoleContext";

const TRIGGER_EVENTS = [
  "booking.created",
  "booking.approved",
  "booking.rejected",
  "booking.cancelled",
  "booking.overdue",
  "booking.auto_released",
  "booking.approval_sla_breached",
  "vehicle.checked_out",
  "vehicle.checked_in",
  "work_order.created",
  "compliance.document_expiring",
  "fleet.contract_expiring",
  "maintenance.pm_due",
  "geofence.after_hours",
  "*",
];

function AutomationsContent() {
  const { can } = useRole();
  const canManage = can("action:manage_integrations") || can("action:edit_master");

  const [rules, setRules] = React.useState<WorkflowRule[]>([]);
  const [search, setSearch] = React.useState("");
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);
  const [saving, setSaving] = React.useState(false);

  // Create rule drawer
  const [createOpen, setCreateOpen] = React.useState(false);
  const [name, setName] = React.useState("");
  const [desc, setDesc] = React.useState("");
  const [trigger, setTrigger] = React.useState("booking.overdue");
  const [condField, setCondField] = React.useState("");
  const [condOp, setCondOp] = React.useState<WorkflowCondition["operator"]>("eq");
  const [condVal, setCondVal] = React.useState("");
  const [actionType, setActionType] = React.useState<WorkflowAction["type"]>("WRITE_AUDIT_ALERT");
  const [actionMsg, setActionMsg] = React.useState("Eskalasi otomatis terpicu.");

  // Dry-run test drawer
  const [testTarget, setTestTarget] = React.useState<WorkflowRule | null>(null);
  const [sampleJson, setSampleJson] = React.useState('{\n  "plate_number": "D 1001 SYG",\n  "status": "OVERDUE"\n}');
  const [testResult, setTestResult] = React.useState<TestWorkflowResult | null>(null);

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      setRules(await getWorkflowRules());
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : "Gagal memuat aturan otomasi.");
    } finally {
      setLoading(false);
    }
  }, []);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  const handleCreate = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!name.trim()) return;
    setSaving(true);
    setErrorMsg(null);
    try {
      const conditions: WorkflowCondition[] = condField.trim()
        ? [{ field: condField.trim(), operator: condOp, value: condVal }]
        : [];
      const actions: WorkflowAction[] = [
        {
          type: actionType,
          config:
            actionType === "EMIT_WEBHOOK"
              ? { event_name: `workflow.${trigger.replaceAll(".", "_")}` }
              : { message: actionMsg },
        },
      ];
      await createWorkflowRule({
        name: name.trim(),
        description: desc.trim() || undefined,
        trigger_event: trigger,
        conditions_json: conditions,
        actions_json: actions,
      });
      setCreateOpen(false);
      setName("");
      setDesc("");
      setCondField("");
      setCondVal("");
      await loadData();
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : "Gagal menyimpan aturan otomasi.");
    } finally {
      setSaving(false);
    }
  };

  const handleToggle = async (r: WorkflowRule) => {
    try {
      await updateWorkflowRule(r.id, { is_active: !r.is_active });
      await loadData();
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : "Gagal mengubah status aturan.");
    }
  };

  const handleDelete = async (r: WorkflowRule) => {
    try {
      await deleteWorkflowRule(r.id);
      await loadData();
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : "Gagal menghapus aturan.");
    }
  };

  const handleRunTest = async () => {
    if (!testTarget) return;
    setErrorMsg(null);
    try {
      const parsed = JSON.parse(sampleJson) as Record<string, unknown>;
      const res = await testWorkflowRule(testTarget.id, parsed);
      setTestResult(res);
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : "JSON sampel tidak valid.");
    }
  };

  const activeCount = rules.filter((r) => r.is_active).length;
  const totalTriggers = rules.reduce((s, r) => s + r.trigger_count, 0);
  const q = search.trim().toLowerCase();
  const filtered = rules.filter(
    (r) =>
      !q ||
      r.name.toLowerCase().includes(q) ||
      r.trigger_event.toLowerCase().includes(q)
  );

  return (
    <div className="space-y-5">
      <FilterToolbar
        title="Workflow Automations"
        count={rules.length}
        countLabel="aturan"
        subtitle="Rule engine tanpa kode (IF Trigger + Condition → Action) terhubung ke event bus operasional."
        searchValue={search}
        onSearchChange={setSearch}
        searchPlaceholder="Cari nama aturan atau event trigger..."
        extraActions={
          <div className="flex items-center gap-2">
            <Button variant="outline-teal" size="sm" onClick={loadData} disabled={loading}>
              <RefreshCw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
              Muat Ulang
            </Button>
            {canManage && (
              <Button variant="accent" size="sm" onClick={() => setCreateOpen(true)}>
                <Plus className="h-3.5 w-3.5" />
                Buat Aturan
              </Button>
            )}
          </div>
        }
      />

      {errorMsg && (
        <div className="flex items-center gap-2 rounded-xl border border-status-overdue/30 bg-status-overdue-soft px-4 py-3 text-xs text-status-overdue">
          <AlertCircle className="h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
        <MetricStatCard label="Total Rules" value={rules.length} icon={Zap} tone="booked" />
        <MetricStatCard label="Rules Aktif" value={activeCount} icon={Zap} tone="available" />
        <MetricStatCard label="Total Pemicuan" value={totalTriggers} icon={Play} tone="primary" />
      </div>

      <Card>
        <CardContent className="overflow-x-auto pt-4">
          <table className="w-full text-left text-xs">
            <thead className="border-b border-border bg-muted/60 text-muted-foreground">
              <tr>
                <th className="px-3 py-2 font-semibold">Aturan & Deskripsi</th>
                <th className="px-3 py-2 font-semibold">Trigger Event</th>
                <th className="px-3 py-2 font-semibold">Kondisi / Aksi</th>
                <th className="px-3 py-2 font-semibold text-right">Terpicu</th>
                <th className="px-3 py-2 font-semibold">Status</th>
                <th className="px-3 py-2 font-semibold text-right">Aksi</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-border">
              {filtered.map((r) => (
                <tr key={r.id} className="hover:bg-accent/30">
                  <td className="px-3 py-2.5">
                    <p className="font-bold text-foreground">{r.name}</p>
                    <p className="text-[11px] text-muted-foreground">{r.description || "-"}</p>
                  </td>
                  <td className="px-3 py-2.5 font-mono text-primary">{r.trigger_event}</td>
                  <td className="px-3 py-2.5">
                    <p className="text-muted-foreground">{r.conditions_json.length} kondisi</p>
                    <p className="font-mono text-[10px] text-foreground">
                      {r.actions_json.map((a) => a.type).join(", ") || "-"}
                    </p>
                  </td>
                  <td className="px-3 py-2.5 text-right font-mono tabular-nums">
                    <p className="font-bold text-foreground">{r.trigger_count}x</p>
                    {r.last_triggered_at && (
                      <p className="text-[10px] text-muted-subtle">{formatDateTimeID(r.last_triggered_at)}</p>
                    )}
                  </td>
                  <td className="px-3 py-2.5">
                    <StatusBadge status={r.is_active ? "ACTIVE" : "INACTIVE"} />
                  </td>
                  <td className="px-3 py-2.5 text-right">
                    <div className="inline-flex items-center gap-1.5">
                      <Button
                        variant="outline"
                        size="sm"
                        onClick={() => {
                          setTestTarget(r);
                          setTestResult(null);
                        }}
                      >
                        <Play className="h-3 w-3" />
                        Test
                      </Button>
                      {canManage && (
                        <>
                          <Button variant="outline" size="sm" onClick={() => handleToggle(r)}>
                            {r.is_active ? "Nonaktif" : "Aktifkan"}
                          </Button>
                          <Button
                            variant="outline"
                            size="sm"
                            onClick={() => handleDelete(r)}
                            aria-label="Hapus aturan"
                          >
                            <Trash2 className="h-3.5 w-3.5 text-status-overdue" />
                          </Button>
                        </>
                      )}
                    </div>
                  </td>
                </tr>
              ))}
              {filtered.length === 0 && (
                <tr>
                  <td colSpan={6} className="py-10 text-center text-muted-foreground">
                    Belum ada aturan otomasi. Klik &ldquo;Buat Aturan&rdquo; untuk memulai.
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </CardContent>
      </Card>

      <DrawerModal
        open={createOpen}
        onClose={() => setCreateOpen(false)}
        title="Buat Workflow Automation Rule"
        size="md"
        footer={
          <>
            <Button variant="outline" onClick={() => setCreateOpen(false)}>Batal</Button>
            <Button variant="accent" form="wf-form" type="submit" disabled={saving}>Simpan Aturan</Button>
          </>
        }
      >
        <form id="wf-form" onSubmit={handleCreate} className="space-y-4">
          <div className="space-y-1">
            <Label>Nama Aturan</Label>
            <Input value={name} onChange={(e) => setName(e.target.value)} required placeholder="Alert Booking Overdue" />
          </div>
          <div className="space-y-1">
            <Label>Deskripsi</Label>
            <Input value={desc} onChange={(e) => setDesc(e.target.value)} placeholder="Opsional" />
          </div>
          <div className="space-y-1">
            <Label>Trigger Event</Label>
            <Select value={trigger} onChange={(e) => setTrigger(e.target.value)}>
              {TRIGGER_EVENTS.map((ev) => (
                <option key={ev} value={ev}>{ev}</option>
              ))}
            </Select>
          </div>
          <div className="rounded-xl border border-border bg-muted/40 p-3 space-y-2">
            <p className="text-xs font-bold text-foreground">Kondisi Opsional (AND)</p>
            <div className="grid grid-cols-3 gap-2">
              <Input value={condField} onChange={(e) => setCondField(e.target.value)} placeholder="field (mis. status)" />
              <Select value={condOp} onChange={(e) => setCondOp(e.target.value as WorkflowCondition["operator"])}>
                <option value="eq">=</option>
                <option value="neq">!=</option>
                <option value="gt">&gt;</option>
                <option value="gte">&gt;=</option>
                <option value="lt">&lt;</option>
                <option value="lte">&lt;=</option>
                <option value="contains">contains</option>
              </Select>
              <Input value={condVal} onChange={(e) => setCondVal(e.target.value)} placeholder="nilai" />
            </div>
          </div>
          <div className="space-y-1">
            <Label>Aksi</Label>
            <Select value={actionType} onChange={(e) => setActionType(e.target.value as WorkflowAction["type"])}>
              <option value="WRITE_AUDIT_ALERT">WRITE_AUDIT_ALERT (Catat Alert Audit)</option>
              <option value="EMIT_WEBHOOK">EMIT_WEBHOOK (Kirim Webhook Keluar)</option>
              <option value="LOCK_VEHICLE_MAINTENANCE">LOCK_VEHICLE_MAINTENANCE (Kunci Unit)</option>
            </Select>
          </div>
          {actionType !== "EMIT_WEBHOOK" && (
            <div className="space-y-1">
              <Label>Pesan Alert</Label>
              <Input value={actionMsg} onChange={(e) => setActionMsg(e.target.value)} />
            </div>
          )}
        </form>
      </DrawerModal>

      <DrawerModal
        open={Boolean(testTarget)}
        onClose={() => setTestTarget(null)}
        title={testTarget ? `Dry-Run Test · ${testTarget.name}` : "Dry-Run Test"}
        description="Simulasi evaluasi kondisi tanpa mengubah data atau memicu aksi nyata."
        size="md"
        footer={
          <>
            <Button variant="outline" onClick={() => setTestTarget(null)}>Tutup</Button>
            <Button variant="accent" onClick={handleRunTest}>Jalankan Simulasi</Button>
          </>
        }
      >
        <div className="space-y-4">
          <div className="space-y-1">
            <Label>Sample Event Payload (JSON)</Label>
            <Textarea rows={6} className="font-mono text-xs" value={sampleJson} onChange={(e) => setSampleJson(e.target.value)} />
          </div>
          {testResult && (
            <div className="rounded-xl border border-border bg-muted/40 p-4 space-y-2 text-xs">
              <div className="flex items-center justify-between">
                <span className="font-bold text-foreground">Hasil Evaluasi</span>
                <StatusBadge status={testResult.matched ? "AVAILABLE" : "OUT_OF_SERVICE"} label={testResult.matched ? "MATCHED" : "TIDAK COCOK"} />
              </div>
              <p className="text-muted-foreground">
                Aksi direncanakan: <span className="font-mono text-foreground">{testResult.planned_actions.map((a) => a.type).join(", ") || "-"}</span>
              </p>
            </div>
          )}
        </div>
      </DrawerModal>
    </div>
  );
}

export default function AutomationsPage() {
  return (
    <RouteGuard permission="view:settings_integrations">
      <AutomationsContent />
    </RouteGuard>
  );
}
