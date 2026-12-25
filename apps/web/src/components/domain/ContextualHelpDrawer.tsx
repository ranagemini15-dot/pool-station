"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { BookOpen, CheckCircle2, Info, ExternalLink } from "lucide-react";
import { DrawerModal } from "@/components/ui/DrawerModal";
import { Button, buttonVariants } from "@/components/ui/button";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { getContextualHelpForPath } from "@/lib/help-content";
import { ROLE_LABELS } from "@/lib/rbac";
import { useRole } from "./RoleContext";

interface ContextualHelpDrawerProps {
  open: boolean;
  onClose: () => void;
}

export function ContextualHelpDrawer({
  open,
  onClose,
}: ContextualHelpDrawerProps) {
  const pathname = usePathname() || "/dashboard";
  const { persona } = useRole();
  const help = getContextualHelpForPath(pathname);

  return (
    <DrawerModal
      open={open}
      onClose={onClose}
      title={help.title}
      description={`Panduan cepat kontekstual untuk halaman ${pathname}`}
      size="md"
      footer={
        <div className="flex w-full items-center justify-between gap-2">
          <Button variant="outline" size="sm" onClick={onClose}>
            Tutup
          </Button>
          <Link
            href="/help"
            onClick={onClose}
            className={buttonVariants({ variant: "accent", size: "sm" })}
          >
            <BookOpen className="h-4 w-4" />
            Buka Pusat Bantuan Lengkap
            <ExternalLink className="h-3.5 w-3.5 opacity-80" />
          </Link>
        </div>
      }
    >
      <div className="space-y-5">
        <div className="flex flex-wrap items-center gap-2">
          <span className="inline-flex items-center rounded-full border border-primary/25 bg-accent px-2.5 py-0.5 text-[11px] font-semibold text-primary">
            Role aktif: {ROLE_LABELS[persona.role]}
          </span>
          <span className="inline-flex items-center rounded-full border border-border bg-secondary px-2.5 py-0.5 font-mono text-[11px] font-medium text-muted-foreground tabular-nums">
            {help.pathPattern}
          </span>
        </div>

        <p className="text-sm leading-relaxed text-foreground">{help.summary}</p>

        <section className="space-y-2.5">
          <h3 className="flex items-center gap-1.5 font-heading text-xs font-bold uppercase tracking-wider text-muted-subtle">
            <CheckCircle2 className="h-3.5 w-3.5 text-primary" />
            Langkah Cepat
          </h3>
          <ol className="space-y-2">
            {help.steps.map((stepText, idx) => (
              <li
                key={idx}
                className="flex items-start gap-3 rounded-xl border border-border bg-card p-3"
              >
                <span className="flex h-6 w-6 shrink-0 items-center justify-center rounded-full bg-accent text-xs font-bold text-primary tabular-nums">
                  {idx + 1}
                </span>
                <span className="text-xs leading-relaxed text-foreground">
                  {stepText}
                </span>
              </li>
            ))}
          </ol>
        </section>

        {help.tips.length > 0 && (
          <section className="space-y-2 rounded-xl border border-primary/20 bg-accent/60 p-3.5">
            <h3 className="flex items-center gap-1.5 text-xs font-bold text-primary">
              <Info className="h-3.5 w-3.5" />
              Catatan SOP & RBAC
            </h3>
            <ul className="space-y-1.5">
              {help.tips.map((tip, idx) => (
                <li
                  key={idx}
                  className="text-xs leading-relaxed text-foreground/90"
                >
                  • {tip}
                </li>
              ))}
            </ul>
          </section>
        )}

        {help.relevantStatuses.length > 0 && (
          <section className="space-y-2">
            <h3 className="font-heading text-xs font-bold uppercase tracking-wider text-muted-subtle">
              Status Terkait di Halaman Ini
            </h3>
            <div className="flex flex-wrap gap-2">
              {help.relevantStatuses.map((status) => (
                <StatusBadge key={status} status={status} />
              ))}
            </div>
          </section>
        )}
      </div>
    </DrawerModal>
  );
}
