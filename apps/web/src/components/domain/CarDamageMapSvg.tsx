"use client";

import * as React from "react";
import { CarFront, MapPin, ZoomIn } from "lucide-react";
import { resolveMediaUrl } from "@/lib/api";
import type { DamagePin } from "@/lib/types";
import { cn, formatDateTimeID } from "@/lib/utils";

interface CarDamageMapSvgProps {
  preflightPins: DamagePin[];
  postflightPins: DamagePin[];
  onSelectPhoto?: (url: string, label: string) => void;
}

interface NormalizedPin extends DamagePin {
  origin: "PRE" | "POST";
  indexLabel: number;
}

const VIEW_LABEL: Record<DamagePin["view"], string> = {
  TOP: "Atap / Atas",
  FRONT: "Depan",
  BACK: "Belakang",
  LEFT: "Samping Kiri",
  RIGHT: "Samping Kanan",
};

export function CarDamageMapSvg({
  preflightPins,
  postflightPins,
  onSelectPhoto,
}: CarDamageMapSvgProps) {
  const allPins = React.useMemo<NormalizedPin[]>(() => {
    const pre = (preflightPins ?? []).map((p, idx) => ({
      ...p,
      origin: "PRE" as const,
      indexLabel: idx + 1,
    }));
    const post = (postflightPins ?? []).map((p, idx) => ({
      ...p,
      origin: "POST" as const,
      indexLabel: pre.length + idx + 1,
    }));
    return [...pre, ...post];
  }, [preflightPins, postflightPins]);

  const [selectedPin, setSelectedPin] = React.useState<NormalizedPin | null>(
    null
  );

  React.useEffect(() => {
    if (allPins.length > 0 && !selectedPin) {
      const firstNew = allPins.find((p) => p.origin === "POST");
      setSelectedPin(firstNew ?? allPins[0]);
    } else if (allPins.length === 0) {
      setSelectedPin(null);
    }
  }, [allPins, selectedPin]);

  return (
    <section className="rounded-xl border border-border bg-card p-4 space-y-3">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div>
          <h3 className="flex items-center gap-1.5 text-sm font-bold text-foreground">
            <CarFront className="h-4 w-4 text-primary" />
            Peta Kerusakan Bodi 2D (Read-Only)
          </h3>
          <p className="text-[11px] text-muted-foreground">
            Klik titik pin pada siluet kendaraan untuk melihat catatan &amp; foto bukti.
          </p>
        </div>
        <div className="flex items-center gap-3 text-[10px] font-semibold text-muted-foreground">
          <span className="inline-flex items-center gap-1">
            <span className="h-2.5 w-2.5 rounded-full bg-muted-foreground" />
            Pin Lama / Pre-Flight ({preflightPins?.length ?? 0})
          </span>
          <span className="inline-flex items-center gap-1">
            <span className="h-2.5 w-2.5 rounded-full bg-status-overdue" />
            Temuan Baru / Post-Flight ({postflightPins?.length ?? 0})
          </span>
        </div>
      </div>

      {allPins.length === 0 ? (
        <div className="flex flex-col items-center justify-center rounded-xl border border-dashed border-border bg-muted/20 py-6 text-center text-xs text-muted-foreground">
          <MapPin className="mb-1.5 h-5 w-5 text-muted-foreground/70" />
          Tidak ada tanda kerusakan bodi yang ditandai supir.
        </div>
      ) : (
        <div className="grid gap-4 md:grid-cols-2">
          {/* Top-down SVG car silhouette with interactive overlay pins */}
          <div className="relative mx-auto flex aspect-[2/1] w-full max-w-md items-center justify-center rounded-xl border border-border bg-muted/30 p-3">
            <svg
              viewBox="0 0 360 180"
              className="h-full w-full"
              role="img"
              aria-label="Siluet kendaraan tampak atas untuk posisi pin kerusakan"
            >
              {/* Outer body */}
              <rect
                x="28"
                y="26"
                width="304"
                height="128"
                rx="38"
                className="fill-card stroke-border"
                strokeWidth="3"
              />
              {/* Front bumper accent */}
              <path
                d="M 52 30 Q 20 90 52 150"
                fill="none"
                className="stroke-primary/40"
                strokeWidth="4"
                strokeLinecap="round"
              />
              {/* Cabin / Roof */}
              <rect
                x="96"
                y="44"
                width="158"
                height="92"
                rx="20"
                className="fill-muted stroke-border"
                strokeWidth="2"
              />
              {/* Windshield (front left side of diagram) */}
              <path
                d="M 98 48 L 122 56 L 122 124 L 98 132 Z"
                className="fill-accent stroke-primary/30"
                strokeWidth="1.5"
              />
              {/* Rear glass */}
              <path
                d="M 252 50 L 234 58 L 234 122 L 252 130 Z"
                className="fill-accent stroke-primary/30"
                strokeWidth="1.5"
              />
              {/* Wheels */}
              <rect x="68" y="18" width="44" height="10" rx="4" className="fill-foreground/70" />
              <rect x="242" y="18" width="44" height="10" rx="4" className="fill-foreground/70" />
              <rect x="68" y="152" width="44" height="10" rx="4" className="fill-foreground/70" />
              <rect x="242" y="152" width="44" height="10" rx="4" className="fill-foreground/70" />
              {/* Side mirrors */}
              <rect x="108" y="14" width="12" height="14" rx="4" className="fill-border" />
              <rect x="108" y="152" width="12" height="14" rx="4" className="fill-border" />
              {/* Labels */}
              <text
                x="62"
                y="94"
                textAnchor="middle"
                className="fill-muted-foreground text-[10px] font-bold"
              >
                DEPAN
              </text>
              <text
                x="294"
                y="94"
                textAnchor="middle"
                className="fill-muted-foreground text-[10px] font-bold"
              >
                BLKG
              </text>
              <text
                x="175"
                y="18"
                textAnchor="middle"
                className="fill-muted-foreground text-[9px] font-semibold"
              >
                SAMPING KIRI
              </text>
              <text
                x="175"
                y="174"
                textAnchor="middle"
                className="fill-muted-foreground text-[9px] font-semibold"
              >
                SAMPING KANAN
              </text>
            </svg>

            {/* Pins positioned via normalized x/y */}
            {allPins.map((pin) => {
              const leftPct = Math.min(96, Math.max(4, (pin.x ?? 0.5) * 100));
              const topPct = Math.min(94, Math.max(6, (pin.y ?? 0.5) * 100));
              const isNew = pin.origin === "POST" && !pin.is_existing;
              const isSelected = selectedPin?.id === pin.id && selectedPin?.origin === pin.origin;
              return (
                <button
                  key={`${pin.origin}-${pin.id}`}
                  type="button"
                  onClick={() => setSelectedPin(pin)}
                  style={{ left: `${leftPct}%`, top: `${topPct}%` }}
                  className={cn(
                    "absolute flex h-6 w-6 -translate-x-1/2 -translate-y-1/2 items-center justify-center rounded-full border-2 border-card text-[10px] font-extrabold shadow-xs transition hover:scale-110 tabular-nums",
                    isNew
                      ? "bg-status-overdue text-primary-foreground"
                      : "bg-muted-foreground text-card",
                    isSelected && "ring-2 ring-primary ring-offset-1"
                  )}
                  title={`${VIEW_LABEL[pin.view]}: ${pin.note || "Tanpa catatan"}`}
                >
                  {pin.indexLabel}
                </button>
              );
            })}
          </div>

          {/* Pin callout inspector */}
          <div className="space-y-2 rounded-xl border border-border bg-muted/20 p-3 text-xs">
            {selectedPin ? (
              <>
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <span className="font-bold text-foreground">
                    Pin #{selectedPin.indexLabel} · {VIEW_LABEL[selectedPin.view]}
                  </span>
                  <span
                    className={cn(
                      "rounded-full px-2 py-0.5 text-[10px] font-bold",
                      selectedPin.origin === "POST" && !selectedPin.is_existing
                        ? "bg-status-overdue-soft text-status-overdue"
                        : "bg-muted text-muted-foreground"
                    )}
                  >
                    {selectedPin.origin === "POST" && !selectedPin.is_existing
                      ? "Temuan Baru (Post-Flight)"
                      : "Pin Lama / Pre-Flight"}
                  </span>
                </div>
                <p className="text-foreground">
                  {selectedPin.note || "Tidak ada catatan tambahan pada pin ini."}
                </p>
                {selectedPin.created_at && (
                  <p className="font-mono text-[10px] text-muted-foreground tabular-nums">
                    Ditandai: {formatDateTimeID(selectedPin.created_at)}
                  </p>
                )}
                {selectedPin.photo_url && (
                  <button
                    type="button"
                    onClick={() =>
                      onSelectPhoto?.(
                        selectedPin.photo_url!,
                        `Pin #${selectedPin.indexLabel} (${VIEW_LABEL[selectedPin.view]}) — ${selectedPin.note || "Foto kerusakan"}`
                      )
                    }
                    className="group relative mt-1 flex h-28 w-full overflow-hidden rounded-lg border border-border bg-card"
                  >
                    {/* eslint-disable-next-line @next/next/no-img-element */}
                    <img
                      src={resolveMediaUrl(selectedPin.photo_url)}
                      alt={selectedPin.note || "Foto kerusakan"}
                      className="h-full w-full object-cover transition group-hover:scale-105"
                    />
                    <span className="absolute bottom-1.5 right-1.5 inline-flex items-center gap-1 rounded bg-foreground/80 px-2 py-0.5 text-[10px] font-bold text-card">
                      <ZoomIn className="h-3 w-3" />
                      Perbesar
                    </span>
                  </button>
                )}
              </>
            ) : (
              <p className="text-muted-foreground">
                Pilih pin pada gambar untuk membaca detail kerusakan.
              </p>
            )}
          </div>
        </div>
      )}
    </section>
  );
}
