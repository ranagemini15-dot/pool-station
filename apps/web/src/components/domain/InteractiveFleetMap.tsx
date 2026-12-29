"use client";

import dynamic from "next/dynamic";
import { Loader2 } from "lucide-react";
import type { LeafletFleetMapProps } from "./LeafletFleetMap";

const DynamicLeafletFleetMap = dynamic(
  () => import("./LeafletFleetMap").then((m) => m.LeafletFleetMap),
  {
    ssr: false,
    loading: () => (
      <div className="flex h-[480px] w-full flex-col items-center justify-center gap-2 rounded-xl border border-border bg-card text-xs text-muted-foreground">
        <Loader2 className="h-5 w-5 animate-spin text-primary" />
        <span>Memuat peta OpenStreetMap...</span>
      </div>
    ),
  }
);

export function InteractiveFleetMap(props: LeafletFleetMapProps) {
  return <DynamicLeafletFleetMap {...props} />;
}
