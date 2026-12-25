import { API_BASE_URL, getActiveTenantId } from "./api";
import { getStoredAccessToken } from "./auth";

export type RealtimeStatus =
  | "connecting"
  | "live"
  | "reconnecting"
  | "offline";

export interface RealtimeEventMessage {
  id: string;
  event: string;
  tenant_id?: string;
  timestamp?: string;
  payload?: Record<string, unknown>;
}

export interface RealtimeToastDescriptor {
  title: string;
  detail: string;
  href: string;
  tone: "info" | "success" | "warning";
}

interface StartStreamOptions {
  onStatusChange: (status: RealtimeStatus) => void;
  onEvent: (event: RealtimeEventMessage) => void;
}

const BACKOFF_MS = [2000, 4000, 8000, 15000, 30000];

/**
 * Menjalankan stream SSE terautentikasi menggunakan fetch() ReadableStream
 * sehingga JWT dikirim via header Authorization (bukan query string URL).
 */
export function startRealtimeStream({
  onStatusChange,
  onEvent,
}: StartStreamOptions): () => void {
  let stopped = false;
  let attempt = 0;
  let abortCtrl: AbortController | null = null;
  let retryTimer: number | null = null;

  const clearRetry = () => {
    if (retryTimer !== null) {
      window.clearTimeout(retryTimer);
      retryTimer = null;
    }
  };

  const scheduleReconnect = () => {
    if (stopped) return;
    clearRetry();
    onStatusChange(attempt === 0 ? "reconnecting" : "reconnecting");
    const delay = BACKOFF_MS[Math.min(attempt, BACKOFF_MS.length - 1)];
    attempt++;
    retryTimer = window.setTimeout(() => {
      void connect();
    }, delay);
  };

  const connect = async () => {
    if (stopped) return;
    if (typeof window !== "undefined" && !navigator.onLine) {
      onStatusChange("offline");
      return;
    }
    const token = getStoredAccessToken();
    if (!token) {
      onStatusChange("offline");
      return;
    }

    abortCtrl?.abort();
    abortCtrl = new AbortController();
    onStatusChange(attempt === 0 ? "connecting" : "reconnecting");

    try {
      const res = await fetch(`${API_BASE_URL}/events/stream`, {
        method: "GET",
        headers: {
          Accept: "text/event-stream",
          Authorization: `Bearer ${token}`,
          "X-Tenant-ID": getActiveTenantId(),
          "X-Platform": "WEB",
        },
        signal: abortCtrl.signal,
        cache: "no-store",
      });

      if (!res.ok || !res.body) {
        if (res.status === 401 || res.status === 403) {
          onStatusChange("offline");
          return;
        }
        scheduleReconnect();
        return;
      }

      attempt = 0;
      onStatusChange("live");

      const reader = res.body.getReader();
      const decoder = new TextDecoder("utf-8");
      let buffer = "";

      while (!stopped) {
        const { done, value } = await reader.read();
        if (done) break;
        buffer += decoder.decode(value, { stream: true });

        let sepIdx = buffer.indexOf("\n\n");
        while (sepIdx !== -1) {
          const block = buffer.slice(0, sepIdx);
          buffer = buffer.slice(sepIdx + 2);
          sepIdx = buffer.indexOf("\n\n");

          let eventName = "message";
          let dataLines: string[] = [];
          for (const rawLine of block.split(/\r?\n/)) {
            if (!rawLine || rawLine.startsWith(":")) continue;
            if (rawLine.startsWith("event:")) {
              eventName = rawLine.slice(6).trim();
            } else if (rawLine.startsWith("data:")) {
              dataLines.push(rawLine.slice(5).trim());
            }
          }
          if (dataLines.length === 0 || eventName === "connected") continue;

          try {
            const parsed = JSON.parse(dataLines.join("\n")) as RealtimeEventMessage;
            onEvent({
              id: parsed.id || `${Date.now()}`,
              event: parsed.event || eventName,
              tenant_id: parsed.tenant_id,
              timestamp: parsed.timestamp,
              payload: parsed.payload,
            });
          } catch {
            onEvent({
              id: `${Date.now()}`,
              event: eventName,
            });
          }
        }
      }

      if (!stopped) {
        scheduleReconnect();
      }
    } catch (err) {
      if (stopped || (err instanceof DOMException && err.name === "AbortError")) {
        return;
      }
      scheduleReconnect();
    }
  };

  const handleOnline = () => {
    if (stopped) return;
    attempt = 0;
    clearRetry();
    void connect();
  };

  const handleOffline = () => {
    if (stopped) return;
    abortCtrl?.abort();
    clearRetry();
    onStatusChange("offline");
  };

  const handleVisibility = () => {
    if (stopped) return;
    if (document.visibilityState === "visible" && retryTimer !== null) {
      attempt = 0;
      clearRetry();
      void connect();
    }
  };

  window.addEventListener("online", handleOnline);
  window.addEventListener("offline", handleOffline);
  document.addEventListener("visibilitychange", handleVisibility);

  void connect();

  return () => {
    stopped = true;
    clearRetry();
    abortCtrl?.abort();
    window.removeEventListener("online", handleOnline);
    window.removeEventListener("offline", handleOffline);
    document.removeEventListener("visibilitychange", handleVisibility);
  };
}

/**
 * Mengubah event SSE menjadi notifikasi ringkas berbahasa Indonesia untuk live toast.
 */
export function describeRealtimeEvent(
  ev: RealtimeEventMessage
): RealtimeToastDescriptor | null {
  const code = String(
    ev.payload?.booking_code ||
      ev.payload?.task_code ||
      ev.payload?.assignment_code ||
      ""
  );
  const suffix = code ? ` (${code})` : "";

  switch (ev.event) {
    case "driver.appeal_created":
      return {
        title: "Banding Supir Baru",
        detail: `Supir mengajukan banding${suffix}. Segera tinjau.`,
        href: "/drivers/schedule?tab=appeals",
        tone: "warning",
      };
    case "driver.task_confirmed":
      return {
        title: "Supir Konfirmasi Terima",
        detail: `Jadwal${suffix} kini Terjadwalkan & terkunci.`,
        href: "/drivers/schedule",
        tone: "success",
      };
    case "driver.appeal_reviewed":
      return {
        title: "Banding Supir Diproses",
        detail: `Keputusan banding${suffix} telah diperbarui.`,
        href: "/drivers/schedule?tab=appeals",
        tone: "info",
      };
    case "booking.created":
      return {
        title: "Booking Baru Masuk",
        detail: `Pengajuan baru${suffix} siap dipantau.`,
        href: "/approvals",
        tone: "info",
      };
    case "booking.approved":
      return {
        title: "Booking Disetujui",
        detail: `Tiket${suffix} telah disetujui.`,
        href: "/board",
        tone: "success",
      };
    case "booking.rescheduled":
      return {
        title: "Jadwal Diperbarui",
        detail: `Booking${suffix} berhasil dijadwal ulang.`,
        href: "/board",
        tone: "info",
      };
    case "handover.checked_out":
      return {
        title: "Kendaraan Keluar Pool",
        detail: `Check-out gerbang${suffix} tercatat.`,
        href: "/board",
        tone: "info",
      };
    case "handover.returned_at_gate":
      return {
        title: "Kendaraan Masuk Gerbang",
        detail: `Check-in gerbang${suffix} tercatat.`,
        href: "/handover",
        tone: "success",
      };
    case "handover.completed":
      return {
        title: "Peminjaman Selesai",
        detail: `Kunci diterima & unit${suffix} kembali tersedia.`,
        href: "/board",
        tone: "success",
      };
    case "driver_assignment.created":
    case "driver_assignment.rescheduled":
    case "driver_assignment.status_updated":
      return {
        title: "Jadwal Supir Diperbarui",
        detail: `Penugasan non-pool${suffix} baru saja berubah.`,
        href: "/drivers/schedule",
        tone: "info",
      };
    default:
      return null;
  }
}
