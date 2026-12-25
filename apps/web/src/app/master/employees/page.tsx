"use client";

import * as React from "react";
import {
  AlertCircle,
  CalendarDays,
  ChevronLeft,
  ChevronRight,
  RefreshCw,
  Search,
  Users,
} from "lucide-react";
import {
  ApiClientError,
  getDriverSchedules,
  getEmployees,
} from "@/lib/api";
import type { DriverScheduleView, Employee } from "@/lib/types";
import { formatDateTimeID } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Select } from "@/components/ui/select";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { RouteGuard } from "@/components/domain/RoleContext";

async function fetchAllEmployees(): Promise<{ items: Employee[]; total: number }> {
  const all: Employee[] = [];
  let page = 1;
  let total = 0;
  const limit = 100;
  for (let i = 0; i < 30; i++) {
    const res = await getEmployees({ page, limit });
    const batch = res.items ?? [];
    all.push(...batch);
    total = res.meta?.total ?? all.length;
    if (batch.length < limit || all.length >= total) {
      break;
    }
    page++;
  }
  return { items: all, total: Math.max(total, all.length) };
}

async function fetchAllDriverSchedules(): Promise<{
  items: DriverScheduleView[];
  total: number;
}> {
  const all: DriverScheduleView[] = [];
  let page = 1;
  let total = 0;
  const limit = 100;
  for (let i = 0; i < 30; i++) {
    const res = await getDriverSchedules({ page, limit });
    const batch = res.items ?? [];
    all.push(...batch);
    total = res.meta?.total ?? all.length;
    if (batch.length < limit || all.length >= total) {
      break;
    }
    page++;
  }
  return { items: all, total: Math.max(total, all.length) };
}

function EmployeesContent() {
  const [tab, setTab] = React.useState<"employees" | "schedules">("employees");
  const [employees, setEmployees] = React.useState<Employee[]>([]);
  const [schedules, setSchedules] = React.useState<DriverScheduleView[]>([]);
  const [loading, setLoading] = React.useState(true);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  // Filters for Employees
  const [search, setSearch] = React.useState("");
  const [roleFilter, setRoleFilter] = React.useState("");
  const [simFilter, setSimFilter] = React.useState<"" | "HAS_SIM" | "NO_SIM">("");
  const [empPage, setEmpPage] = React.useState(1);
  const [empPageSize, setEmpPageSize] = React.useState(25);

  // Filters for Schedules tab
  const [schedDriverFilter, setSchedDriverFilter] = React.useState("");
  const [schedTypeFilter, setSchedTypeFilter] = React.useState("");
  const [schedPage, setSchedPage] = React.useState(1);
  const schedPageSize = 25;

  const loadData = React.useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const [empRes, schedRes] = await Promise.all([
        fetchAllEmployees(),
        fetchAllDriverSchedules(),
      ]);
      setEmployees(empRes.items);
      setSchedules(schedRes.items);
    } catch (err) {
      setErrorMsg(
        err instanceof ApiClientError
          ? err.message
          : "Gagal memuat data karyawan dan jadwal HRIS."
      );
    } finally {
      setLoading(false);
    }
  }, []);

  React.useEffect(() => {
    loadData();
  }, [loadData]);

  React.useEffect(() => {
    setEmpPage(1);
  }, [search, roleFilter, simFilter, empPageSize]);

  React.useEffect(() => {
    setSchedPage(1);
  }, [schedDriverFilter, schedTypeFilter]);

  const roleCounts = React.useMemo(() => {
    const counts: Record<string, number> = {};
    for (const e of employees) {
      const r = (e.role || "USER").toUpperCase();
      counts[r] = (counts[r] || 0) + 1;
    }
    return counts;
  }, [employees]);

  const filteredEmployees = React.useMemo(() => {
    const q = search.trim().toLowerCase();
    return employees.filter((e) => {
      if (roleFilter && (e.role || "").toUpperCase() !== roleFilter) {
        return false;
      }
      if (simFilter === "HAS_SIM" && !e.sim_number) {
        return false;
      }
      if (simFilter === "NO_SIM" && e.sim_number) {
        return false;
      }
      if (!q) return true;
      return (
        (e.full_name || "").toLowerCase().includes(q) ||
        (e.employee_id || "").toLowerCase().includes(q) ||
        (e.email || "").toLowerCase().includes(q) ||
        (e.department || "").toLowerCase().includes(q) ||
        (e.job_title || "").toLowerCase().includes(q)
      );
    });
  }, [employees, search, roleFilter, simFilter]);

  const empTotalPages = Math.max(
    1,
    Math.ceil(filteredEmployees.length / empPageSize)
  );
  const safeEmpPage = Math.min(empPage, empTotalPages);
  const pagedEmployees = React.useMemo(() => {
    const start = (safeEmpPage - 1) * empPageSize;
    return filteredEmployees.slice(start, start + empPageSize);
  }, [filteredEmployees, safeEmpPage, empPageSize]);

  const uniqueDrivers = React.useMemo(() => {
    const map = new Map<string, { id: string; name: string; empNo: string }>();
    for (const s of schedules) {
      if (!map.has(s.driver_id)) {
        map.set(s.driver_id, {
          id: s.driver_id,
          name: s.driver_name,
          empNo: s.employee_id,
        });
      }
    }
    return Array.from(map.values()).sort((a, b) =>
      a.name.localeCompare(b.name, "id")
    );
  }, [schedules]);

  const filteredSchedules = React.useMemo(() => {
    return schedules.filter((s) => {
      if (schedDriverFilter && s.driver_id !== schedDriverFilter) return false;
      if (schedTypeFilter && s.schedule_type !== schedTypeFilter) return false;
      return true;
    });
  }, [schedules, schedDriverFilter, schedTypeFilter]);

  const schedTotalPages = Math.max(
    1,
    Math.ceil(filteredSchedules.length / schedPageSize)
  );
  const safeSchedPage = Math.min(schedPage, schedTotalPages);
  const pagedSchedules = React.useMemo(() => {
    const start = (safeSchedPage - 1) * schedPageSize;
    return filteredSchedules.slice(start, start + schedPageSize);
  }, [filteredSchedules, safeSchedPage]);

  const empStartIdx =
    filteredEmployees.length === 0 ? 0 : (safeEmpPage - 1) * empPageSize + 1;
  const empEndIdx = Math.min(
    safeEmpPage * empPageSize,
    filteredEmployees.length
  );

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="font-heading text-xl font-semibold text-foreground">
            Karyawan, Status SIM &amp; Jadwal Supir HRIS
          </h1>
          <p className="text-sm text-muted-foreground">
            Cache lokal sinkronisasi HRIS untuk validasi peminjam, atasan approval, status SIM, dan jadwal SHIFT/LEAVE.
          </p>
        </div>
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
      </div>

      {/* Ringkasan Cepat */}
      <div className="grid grid-cols-2 gap-3 sm:grid-cols-4 tabular-nums">
        <Card className="p-3.5">
          <p className="text-xs text-muted-foreground">Total Karyawan</p>
          <p className="mt-1 font-heading text-xl font-bold text-foreground">
            {employees.length.toLocaleString("id-ID")}
          </p>
        </Card>
        <Card className="p-3.5">
          <p className="text-xs text-muted-foreground">Approver / Pimpinan</p>
          <p className="mt-1 font-heading text-xl font-bold text-primary">
            {(roleCounts["APPROVER"] ?? 0).toLocaleString("id-ID")}
          </p>
        </Card>
        <Card className="p-3.5">
          <p className="text-xs text-muted-foreground">Supir Internal</p>
          <p className="mt-1 font-heading text-xl font-bold text-status-available">
            {(roleCounts["DRIVER"] ?? 0).toLocaleString("id-ID")}
          </p>
        </Card>
        <Card className="p-3.5">
          <p className="text-xs text-muted-foreground">Baris Jadwal Supir</p>
          <p className="mt-1 font-heading text-xl font-bold text-foreground">
            {schedules.length.toLocaleString("id-ID")}{" "}
            <span className="text-xs font-normal text-muted-foreground">
              ({uniqueDrivers.length} supir)
            </span>
          </p>
        </Card>
      </div>

      {/* Tabs */}
      <div className="flex flex-wrap items-center gap-2">
        <Button
          size="sm"
          variant={tab === "employees" ? "accent" : "outline"}
          onClick={() => setTab("employees")}
          className="tabular-nums"
        >
          <Users className="h-3.5 w-3.5" />
          Karyawan &amp; SIM ({employees.length})
        </Button>
        <Button
          size="sm"
          variant={tab === "schedules" ? "accent" : "outline"}
          onClick={() => setTab("schedules")}
          className="tabular-nums"
        >
          <CalendarDays className="h-3.5 w-3.5" />
          Jadwal SHIFT / LEAVE ({schedules.length})
        </Button>
      </div>

      {errorMsg && (
        <div className="flex items-start gap-2 rounded-md border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5 text-sm text-status-overdue">
          <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
          <span>{errorMsg}</span>
        </div>
      )}

      {tab === "employees" && (
        <div className="space-y-4">
          <Card className="p-4">
            <div className="grid grid-cols-1 gap-3 md:grid-cols-12">
              <div className="space-y-1 md:col-span-6">
                <Label>Cari Nama / NIP / Email / Jabatan / Departemen</Label>
                <div className="relative">
                  <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-subtle" />
                  <Input
                    placeholder="Mis. Enjang, Direktur, 1.05.0028, General Affairs..."
                    value={search}
                    onChange={(e) => setSearch(e.target.value)}
                    className="pl-9"
                  />
                </div>
              </div>
              <div className="space-y-1 md:col-span-3">
                <Label>Filter Role</Label>
                <Select
                  value={roleFilter}
                  onChange={(e) => setRoleFilter(e.target.value)}
                >
                  <option value="">Semua Role ({employees.length})</option>
                  <option value="DRIVER">
                    DRIVER ({roleCounts["DRIVER"] ?? 0})
                  </option>
                  <option value="APPROVER">
                    APPROVER ({roleCounts["APPROVER"] ?? 0})
                  </option>
                  <option value="ADMIN_GA">
                    ADMIN_GA ({roleCounts["ADMIN_GA"] ?? 0})
                  </option>
                  <option value="SUPER_ADMIN">
                    SUPER_ADMIN ({roleCounts["SUPER_ADMIN"] ?? 0})
                  </option>
                  <option value="SECURITY">
                    SECURITY ({roleCounts["SECURITY"] ?? 0})
                  </option>
                  <option value="USER">
                    USER ({roleCounts["USER"] ?? 0})
                  </option>
                </Select>
              </div>
              <div className="space-y-1 md:col-span-3">
                <Label>Filter SIM</Label>
                <Select
                  value={simFilter}
                  onChange={(e) =>
                    setSimFilter(e.target.value as "" | "HAS_SIM" | "NO_SIM")
                  }
                >
                  <option value="">Semua Status SIM</option>
                  <option value="HAS_SIM">Punya SIM</option>
                  <option value="NO_SIM">Tanpa SIM</option>
                </Select>
              </div>
            </div>
          </Card>

          <Card className="overflow-hidden">
            <div className="overflow-x-auto">
              <table className="w-full text-left text-sm">
                <thead className="border-b border-border bg-muted text-xs font-medium text-muted-foreground">
                  <tr>
                    <th className="px-4 py-3">NIP / ID</th>
                    <th className="px-4 py-3">Nama &amp; Email</th>
                    <th className="px-4 py-3">Departemen &amp; Jabatan</th>
                    <th className="px-4 py-3">Role</th>
                    <th className="px-4 py-3">Status SIM</th>
                    <th className="px-4 py-3">Status HRIS</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-border">
                  {loading ? (
                    <tr>
                      <td
                        colSpan={6}
                        className="px-4 py-8 text-center text-sm text-muted-foreground"
                      >
                        Memuat seluruh data karyawan...
                      </td>
                    </tr>
                  ) : pagedEmployees.length === 0 ? (
                    <tr>
                      <td
                        colSpan={6}
                        className="px-4 py-8 text-center text-sm text-muted-foreground"
                      >
                        Tidak ada karyawan yang cocok dengan filter pencarian.
                      </td>
                    </tr>
                  ) : (
                    pagedEmployees.map((emp) => (
                      <tr
                        key={emp.id}
                        className="hover:bg-secondary/30 transition-colors"
                      >
                        <td className="px-4 py-3 font-mono text-xs font-semibold tabular-nums whitespace-nowrap">
                          {emp.employee_id}
                        </td>
                        <td className="px-4 py-3">
                          <p className="font-semibold text-foreground">
                            {emp.full_name}
                          </p>
                          <p className="text-xs text-muted-foreground">
                            {emp.email}
                          </p>
                        </td>
                        <td className="px-4 py-3">
                          <p className="text-sm text-foreground">
                            {emp.department || "-"}
                          </p>
                          {emp.job_title && (
                            <p className="text-xs text-muted-foreground">
                              {emp.job_title}
                            </p>
                          )}
                        </td>
                        <td className="px-4 py-3">
                          <span className="inline-flex rounded-md border border-border bg-secondary px-2 py-0.5 font-mono text-[11px] font-semibold text-foreground">
                            {emp.role}
                          </span>
                        </td>
                        <td className="px-4 py-3 text-xs">
                          {emp.sim_number ? (
                            <div>
                              <p className="font-mono font-semibold text-foreground tabular-nums">
                                {emp.sim_number}
                              </p>
                              {emp.sim_expiry_date && (
                                <p className="text-[11px] text-muted-foreground tabular-nums">
                                  Exp: {emp.sim_expiry_date}
                                </p>
                              )}
                            </div>
                          ) : (
                            <StatusBadge status="OUT_OF_SERVICE" label="Tanpa SIM" />
                          )}
                        </td>
                        <td className="px-4 py-3">
                          <StatusBadge status={emp.status} />
                        </td>
                      </tr>
                    ))
                  )}
                </tbody>
              </table>
            </div>

            {/* Pagination Footer */}
            <div className="flex flex-wrap items-center justify-between gap-3 border-t border-border bg-muted/40 px-4 py-3 text-xs text-muted-foreground">
              <div className="tabular-nums">
                Menampilkan{" "}
                <span className="font-semibold text-foreground">
                  {empStartIdx}-{empEndIdx}
                </span>{" "}
                dari{" "}
                <span className="font-semibold text-foreground">
                  {filteredEmployees.length.toLocaleString("id-ID")}
                </span>{" "}
                karyawan
              </div>
              <div className="flex items-center gap-2">
                <Select
                  value={String(empPageSize)}
                  onChange={(e) => setEmpPageSize(Number(e.target.value))}
                  className="h-8 w-24 text-xs"
                >
                  <option value="25">25 / hal</option>
                  <option value="50">50 / hal</option>
                  <option value="100">100 / hal</option>
                </Select>
                <Button
                  size="sm"
                  variant="outline"
                  disabled={safeEmpPage <= 1}
                  onClick={() => setEmpPage((p) => Math.max(1, p - 1))}
                  className="h-8 px-2"
                >
                  <ChevronLeft className="h-4 w-4" />
                </Button>
                <span className="tabular-nums font-medium text-foreground">
                  Hal {safeEmpPage} / {empTotalPages}
                </span>
                <Button
                  size="sm"
                  variant="outline"
                  disabled={safeEmpPage >= empTotalPages}
                  onClick={() =>
                    setEmpPage((p) => Math.min(empTotalPages, p + 1))
                  }
                  className="h-8 px-2"
                >
                  <ChevronRight className="h-4 w-4" />
                </Button>
              </div>
            </div>
          </Card>
        </div>
      )}

      {tab === "schedules" && (
        <div className="space-y-4">
          <Card className="p-4">
            <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
              <div className="space-y-1">
                <Label>Filter Supir ({uniqueDrivers.length} supir)</Label>
                <Select
                  value={schedDriverFilter}
                  onChange={(e) => setSchedDriverFilter(e.target.value)}
                >
                  <option value="">Semua Supir</option>
                  {uniqueDrivers.map((d) => (
                    <option key={d.id} value={d.id}>
                      {d.name} ({d.empNo})
                    </option>
                  ))}
                </Select>
              </div>
              <div className="space-y-1">
                <Label>Filter Tipe Jadwal</Label>
                <Select
                  value={schedTypeFilter}
                  onChange={(e) => setSchedTypeFilter(e.target.value)}
                >
                  <option value="">Semua Tipe</option>
                  <option value="SHIFT">SHIFT</option>
                  <option value="LEAVE">CUTI (LEAVE)</option>
                  <option value="SICK">SAKIT (SICK)</option>
                  <option value="PERMIT">IZIN (PERMIT)</option>
                  <option value="OFF">OFF / LIBUR</option>
                </Select>
              </div>
            </div>
          </Card>

          <Card className="overflow-hidden">
            <div className="overflow-x-auto">
              <table className="w-full text-left text-sm">
                <thead className="border-b border-border bg-muted text-xs font-medium text-muted-foreground">
                  <tr>
                    <th className="px-4 py-3">Supir</th>
                    <th className="px-4 py-3">Tipe Jadwal</th>
                    <th className="px-4 py-3">Rentang Waktu</th>
                    <th className="px-4 py-3">Ref HRIS</th>
                    <th className="px-4 py-3">Catatan</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-border">
                  {pagedSchedules.length === 0 ? (
                    <tr>
                      <td
                        colSpan={5}
                        className="px-4 py-8 text-center text-sm text-muted-foreground"
                      >
                        Belum ada data jadwal supir untuk filter ini.
                      </td>
                    </tr>
                  ) : (
                    pagedSchedules.map((s) => (
                      <tr
                        key={s.id}
                        className="hover:bg-secondary/30 transition-colors"
                      >
                        <td className="px-4 py-3">
                          <p className="font-semibold text-foreground">
                            {s.driver_name}
                          </p>
                          <p className="font-mono text-[11px] text-muted-foreground tabular-nums">
                            {s.employee_id} &middot; SIM {s.sim_type || "-"}
                          </p>
                        </td>
                        <td className="px-4 py-3">
                          <StatusBadge status={s.schedule_type} />
                        </td>
                        <td className="px-4 py-3 font-mono text-xs tabular-nums whitespace-nowrap">
                          {formatDateTimeID(s.start_time)} -{" "}
                          {formatDateTimeID(s.end_time)}
                        </td>
                        <td className="px-4 py-3 font-mono text-xs text-muted-foreground">
                          {s.hris_ref_id || "-"}
                        </td>
                        <td className="px-4 py-3 text-xs text-muted-foreground">
                          {s.notes || "-"}
                        </td>
                      </tr>
                    ))
                  )}
                </tbody>
              </table>
            </div>

            <div className="flex flex-wrap items-center justify-between gap-3 border-t border-border bg-muted/40 px-4 py-3 text-xs text-muted-foreground">
              <span className="tabular-nums">
                Total {filteredSchedules.length.toLocaleString("id-ID")} baris
                jadwal
              </span>
              <div className="flex items-center gap-2">
                <Button
                  size="sm"
                  variant="outline"
                  disabled={safeSchedPage <= 1}
                  onClick={() => setSchedPage((p) => Math.max(1, p - 1))}
                  className="h-8 px-2"
                >
                  <ChevronLeft className="h-4 w-4" />
                </Button>
                <span className="tabular-nums font-medium text-foreground">
                  Hal {safeSchedPage} / {schedTotalPages}
                </span>
                <Button
                  size="sm"
                  variant="outline"
                  disabled={safeSchedPage >= schedTotalPages}
                  onClick={() =>
                    setSchedPage((p) => Math.min(schedTotalPages, p + 1))
                  }
                  className="h-8 px-2"
                >
                  <ChevronRight className="h-4 w-4" />
                </Button>
              </div>
            </div>
          </Card>
        </div>
      )}
    </div>
  );
}

export default function MasterEmployeesPage() {
  return (
    <RouteGuard permission="view:master">
      <EmployeesContent />
    </RouteGuard>
  );
}
