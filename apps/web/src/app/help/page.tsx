"use client";

import * as React from "react";
import Link from "next/link";
import {
  ArrowUpRight,
  BookOpen,
  ChevronDown,
  ChevronRight,
  HelpCircle,
  PhoneCall,
  Printer,
  Search,
  ShieldCheck,
} from "lucide-react";
import { Button, buttonVariants } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { StatusBadge } from "@/components/ui/StatusBadge";
import { useRole } from "@/components/domain/RoleContext";
import {
  FAQ_ITEMS,
  GLOSSARY_ITEMS,
  ROLE_GUIDES,
  STATUS_LEGEND_ENTRIES,
  SUPPORT_CONTACTS,
} from "@/lib/help-content";
import type { UserRole } from "@/lib/types";
import { cn } from "@/lib/utils";

const PLATFORM_LABELS: Record<string, string> = {
  WEB: "Web",
  MOBILE: "Mobile",
  WEB_MOBILE: "Web & Mobile",
  KIOSK: "Mode Kiosk",
};

export default function HelpCenterPage() {
  const { persona, can } = useRole();
  const [selectedRole, setSelectedRole] = React.useState<UserRole>(persona.role);
  const [query, setQuery] = React.useState("");
  const [openWorkflows, setOpenWorkflows] = React.useState<Record<string, boolean>>({});
  const [openFaqs, setOpenFaqs] = React.useState<Record<string, boolean>>({});
  const [faqCategory, setFaqCategory] = React.useState<string>("SEMUA");

  React.useEffect(() => {
    setSelectedRole(persona.role);
  }, [persona.role]);

  const activeGuide =
    ROLE_GUIDES.find((g) => g.role === selectedRole) ?? ROLE_GUIDES[0];

  React.useEffect(() => {
    const defaults: Record<string, boolean> = {};
    activeGuide.workflows.forEach((wf, idx) => {
      defaults[wf.id] = idx === 0;
    });
    setOpenWorkflows(defaults);
  }, [activeGuide]);

  const q = query.trim().toLowerCase();

  const filteredWorkflows = React.useMemo(() => {
    if (!q) return activeGuide.workflows;
    return activeGuide.workflows.filter(
      (wf) =>
        wf.title.toLowerCase().includes(q) ||
        wf.summary.toLowerCase().includes(q) ||
        wf.steps.some(
          (s) =>
            s.title.toLowerCase().includes(q) ||
            s.detail.toLowerCase().includes(q) ||
            (s.tip && s.tip.toLowerCase().includes(q))
        )
    );
  }, [activeGuide, q]);

  const filteredStatuses = React.useMemo(() => {
    if (!q) return STATUS_LEGEND_ENTRIES;
    return STATUS_LEGEND_ENTRIES.filter(
      (s) =>
        s.status.toLowerCase().includes(q) ||
        s.group.toLowerCase().includes(q) ||
        s.meaning.toLowerCase().includes(q) ||
        s.action.toLowerCase().includes(q)
    );
  }, [q]);

  const faqCategories = React.useMemo(
    () => ["SEMUA", ...Array.from(new Set(FAQ_ITEMS.map((f) => f.category)))],
    []
  );

  const filteredFaqs = React.useMemo(() => {
    return FAQ_ITEMS.filter((item) => {
      const catOk = faqCategory === "SEMUA" || item.category === faqCategory;
      if (!catOk) return false;
      if (!q) return true;
      return (
        item.question.toLowerCase().includes(q) ||
        item.answer.toLowerCase().includes(q) ||
        item.category.toLowerCase().includes(q)
      );
    });
  }, [faqCategory, q]);

  const filteredGlossary = React.useMemo(() => {
    if (!q) return GLOSSARY_ITEMS;
    return GLOSSARY_ITEMS.filter(
      (g) =>
        g.term.toLowerCase().includes(q) || g.definition.toLowerCase().includes(q)
    );
  }, [q]);

  const toggleWorkflow = (id: string) =>
    setOpenWorkflows((prev) => ({ ...prev, [id]: !prev[id] }));

  const toggleFaq = (id: string) =>
    setOpenFaqs((prev) => ({ ...prev, [id]: !prev[id] }));

  return (
    <div className="mx-auto max-w-6xl space-y-6 pb-10">
      {/* Header Banner */}
      <section className="rounded-xl border border-border bg-primary p-5 text-primary-foreground sm:p-6">
        <div className="flex flex-col gap-4 md:flex-row md:items-start md:justify-between">
          <div className="space-y-1.5">
            <div className="inline-flex items-center gap-1.5 rounded-full bg-primary-foreground/15 px-2.5 py-0.5 text-[11px] font-semibold">
              <BookOpen className="h-3.5 w-3.5" />
              SOP v2.8 &amp; Manual Operasional
            </div>
            <h1 className="font-heading text-2xl font-bold tracking-tight">
              Pusat Bantuan & Panduan Pemakaian
            </h1>
            <p className="max-w-2xl text-sm text-primary-foreground/85">
              Panduan operasional resmi Pool Station sesuai menu aktual Web &
              Mobile untuk seluruh 6 role, lengkap dengan arti warna status, FAQ
              lapangan, dan glosarium.
            </p>
          </div>
          <div className="no-print flex shrink-0 items-center gap-2">
            <Button
              type="button"
              variant="outline"
              size="sm"
              onClick={() => window.print()}
              className="border-primary-foreground/30 bg-primary-foreground/10 text-primary-foreground hover:bg-primary-foreground/20 hover:text-primary-foreground"
            >
              <Printer className="h-4 w-4" />
              Cetak Panduan
            </Button>
          </div>
        </div>

        {/* Search Input */}
        <div className="no-print relative mt-4 max-w-xl">
          <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-subtle" />
          <Input
            type="search"
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder="Cari SOP, status MEL NO_GO, Fallback Close, Offline, QR Gate Pass, GPS..."
            className="h-10 rounded-lg border-transparent bg-card pl-9 text-sm text-foreground placeholder:text-muted-subtle"
          />
        </div>
      </section>

      {/* Role Selector Tabs */}
      <section className="no-print space-y-2">
        <p className="text-[11px] font-semibold uppercase tracking-wider text-muted-subtle">
          Pilih Panduan Berdasarkan Role
        </p>
        <div className="flex flex-wrap gap-2">
          {ROLE_GUIDES.map((guide) => {
            const isSelected = guide.role === selectedRole;
            const isCurrentUser = guide.role === persona.role;
            return (
              <button
                key={guide.role}
                type="button"
                onClick={() => setSelectedRole(guide.role)}
                className={cn(
                  "inline-flex items-center gap-1.5 rounded-lg border px-3 py-2 text-xs font-semibold transition-colors",
                  isSelected
                    ? "border-primary bg-primary text-primary-foreground"
                    : "border-border bg-card text-foreground hover:border-primary/50 hover:bg-accent hover:text-primary"
                )}
              >
                <span>{guide.shortLabel}</span>
                {isCurrentUser && (
                  <span
                    className={cn(
                      "rounded-full px-1.5 py-0.5 text-[10px] font-bold",
                      isSelected
                        ? "bg-primary-foreground/20 text-primary-foreground"
                        : "bg-accent text-primary"
                    )}
                  >
                    Role Anda
                  </span>
                )}
              </button>
            );
          })}
        </div>
      </section>

      {/* Active Role Summary + Quick Links */}
      <section className="rounded-xl border border-border bg-card p-5 space-y-4">
        <div className="flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between">
          <div className="space-y-1">
            <div className="flex flex-wrap items-center gap-2">
              <h2 className="font-heading text-lg font-bold text-foreground">
                {activeGuide.title}
              </h2>
              <span className="inline-flex items-center rounded-full border border-border bg-secondary px-2.5 py-0.5 text-[11px] font-semibold text-muted-foreground">
                {activeGuide.primaryPlatform}
              </span>
            </div>
            <p className="text-sm text-muted-foreground">{activeGuide.summary}</p>
          </div>
          {activeGuide.quickLinks.length > 0 && (
            <div className="no-print flex flex-wrap gap-2">
              {activeGuide.quickLinks
                .filter((lnk) => !lnk.permission || can(lnk.permission))
                .map((lnk) => (
                  <Link
                    key={lnk.href}
                    href={lnk.href}
                    className={buttonVariants({ variant: "outline", size: "sm" })}
                  >
                    {lnk.label}
                    <ArrowUpRight className="h-3.5 w-3.5" />
                  </Link>
                ))}
            </div>
          )}
        </div>

        {/* SOP Stepper / Accordion */}
        <div className="space-y-3 pt-1">
          {filteredWorkflows.length === 0 ? (
            <div className="rounded-xl border border-dashed border-border bg-muted/40 p-6 text-center text-xs text-muted-foreground">
              Tidak ada langkah SOP pada role ini yang cocok dengan pencarian{" "}
              <span className="font-semibold text-foreground">&ldquo;{query}&rdquo;</span>.
            </div>
          ) : (
            filteredWorkflows.map((wf) => {
              const expanded = q.length > 0 || Boolean(openWorkflows[wf.id]);
              const canOpenRoute =
                Boolean(wf.route) && (!wf.permission || can(wf.permission));

              return (
                <div
                  key={wf.id}
                  className="overflow-hidden rounded-xl border border-border bg-card"
                >
                  <button
                    type="button"
                    onClick={() => toggleWorkflow(wf.id)}
                    className="flex w-full items-center justify-between gap-3 bg-muted/50 px-4 py-3 text-left transition-colors hover:bg-accent/50"
                  >
                    <div className="min-w-0 space-y-0.5">
                      <div className="flex flex-wrap items-center gap-2">
                        <span className="font-heading text-sm font-bold text-foreground">
                          {wf.title}
                        </span>
                        <span className="inline-flex items-center rounded-full border border-border bg-card px-2 py-0.5 text-[10px] font-semibold text-muted-foreground">
                          {PLATFORM_LABELS[wf.platform] ?? wf.platform}
                        </span>
                      </div>
                      <p className="text-xs text-muted-foreground">{wf.summary}</p>
                    </div>
                    <span className="no-print shrink-0 text-muted-subtle">
                      {expanded ? (
                        <ChevronDown className="h-4 w-4" />
                      ) : (
                        <ChevronRight className="h-4 w-4" />
                      )}
                    </span>
                  </button>

                  {expanded && (
                    <div className="space-y-3 border-t border-border p-4">
                      <ol className="space-y-2.5">
                        {wf.steps.map((s) => (
                          <li
                            key={s.step}
                            className="flex items-start gap-3 rounded-lg border border-border/70 bg-background/60 p-3"
                          >
                            <span className="flex h-6 w-6 shrink-0 items-center justify-center rounded-full bg-accent text-xs font-bold text-primary tabular-nums">
                              {s.step}
                            </span>
                            <div className="min-w-0 space-y-1">
                              <p className="text-xs font-bold text-foreground">
                                {s.title}
                              </p>
                              <p className="text-xs leading-relaxed text-muted-foreground">
                                {s.detail}
                              </p>
                              {s.tip && (
                                <p className="rounded-md border border-primary/20 bg-accent/60 px-2.5 py-1 text-[11px] font-medium text-primary">
                                  Catatan: {s.tip}
                                </p>
                              )}
                            </div>
                          </li>
                        ))}
                      </ol>

                      {canOpenRoute && wf.route && (
                        <div className="no-print flex justify-end pt-1">
                          <Link
                            href={wf.route}
                            className={buttonVariants({ variant: "outline", size: "sm" })}
                          >
                            {wf.routeLabel ?? `Buka ${wf.route}`}
                            <ArrowUpRight className="h-3.5 w-3.5" />
                          </Link>
                        </div>
                      )}
                    </div>
                  )}
                </div>
              );
            })
          )}
        </div>
      </section>

      {/* Semantic Status & Color Legend */}
      <section className="rounded-xl border border-border bg-card p-5 space-y-4">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <div>
            <h2 className="font-heading text-lg font-bold text-foreground">
              Arti Warna & Status Operasional
            </h2>
            <p className="text-xs text-muted-foreground">
              Mengacu pada sistem warna semantik resmi DESIGN.md v2.7 (konsisten Web & Mobile).
            </p>
          </div>
          <span className="inline-flex items-center gap-1.5 rounded-full border border-border bg-secondary px-2.5 py-0.5 text-[11px] font-medium text-muted-foreground tabular-nums">
            <ShieldCheck className="h-3.5 w-3.5 text-primary" />
            {filteredStatuses.length} status
          </span>
        </div>

        <div className="overflow-x-auto">
          <table className="w-full border-collapse text-left text-xs">
            <thead>
              <tr className="border-b border-border bg-muted/60 text-muted-foreground">
                <th className="px-3 py-2.5 font-semibold">Status</th>
                <th className="px-3 py-2.5 font-semibold">Kategori</th>
                <th className="px-3 py-2.5 font-semibold">Makna Operasional</th>
                <th className="px-3 py-2.5 font-semibold">Tindakan yang Diperlukan</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-border">
              {filteredStatuses.map((item) => (
                <tr key={item.status} className="hover:bg-accent/30">
                  <td className="px-3 py-2.5 align-top">
                    <StatusBadge status={item.status} />
                  </td>
                  <td className="px-3 py-2.5 align-top font-medium text-muted-foreground whitespace-nowrap">
                    {item.group}
                  </td>
                  <td className="px-3 py-2.5 align-top text-foreground">
                    {item.meaning}
                  </td>
                  <td className="px-3 py-2.5 align-top text-muted-foreground">
                    {item.action}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </section>

      {/* FAQ & Troubleshooting */}
      <section className="rounded-xl border border-border bg-card p-5 space-y-4">
        <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
          <div>
            <h2 className="flex items-center gap-2 font-heading text-lg font-bold text-foreground">
              <HelpCircle className="h-5 w-5 text-primary" />
              FAQ & Troubleshooting
            </h2>
            <p className="text-xs text-muted-foreground">
              Solusi cepat untuk kendala peminjaman, QR Gate Pass, GPS Watchdog, dan integrasi.
            </p>
          </div>
          <div className="no-print flex flex-wrap gap-1.5">
            {faqCategories.map((cat) => (
              <button
                key={cat}
                type="button"
                onClick={() => setFaqCategory(cat)}
                className={cn(
                  "rounded-full border px-2.5 py-1 text-[11px] font-semibold transition-colors",
                  faqCategory === cat
                    ? "border-primary bg-accent text-primary"
                    : "border-border bg-card text-muted-foreground hover:bg-secondary"
                )}
              >
                {cat}
              </button>
            ))}
          </div>
        </div>

        <div className="space-y-2">
          {filteredFaqs.length === 0 ? (
            <p className="py-6 text-center text-xs text-muted-foreground">
              Tidak ada FAQ yang sesuai filter pencarian.
            </p>
          ) : (
            filteredFaqs.map((faq) => {
              const isOpen = q.length > 0 || Boolean(openFaqs[faq.id]);
              return (
                <div
                  key={faq.id}
                  className="overflow-hidden rounded-lg border border-border"
                >
                  <button
                    type="button"
                    onClick={() => toggleFaq(faq.id)}
                    className="flex w-full items-center justify-between gap-3 px-4 py-3 text-left transition-colors hover:bg-accent/40"
                  >
                    <div className="min-w-0 space-y-0.5">
                      <span className="inline-block text-[10px] font-semibold uppercase tracking-wider text-primary">
                        {faq.category}
                      </span>
                      <p className="text-xs font-bold text-foreground">
                        {faq.question}
                      </p>
                    </div>
                    <span className="no-print shrink-0 text-muted-subtle">
                      {isOpen ? (
                        <ChevronDown className="h-4 w-4" />
                      ) : (
                        <ChevronRight className="h-4 w-4" />
                      )}
                    </span>
                  </button>
                  {isOpen && (
                    <div className="border-t border-border bg-muted/40 px-4 py-3 text-xs leading-relaxed text-muted-foreground">
                      {faq.answer}
                    </div>
                  )}
                </div>
              );
            })
          )}
        </div>
      </section>

      {/* Glossary + Support Contacts */}
      <div className="grid gap-6 lg:grid-cols-3">
        <section className="rounded-xl border border-border bg-card p-5 space-y-3 lg:col-span-2">
          <h2 className="font-heading text-lg font-bold text-foreground">
            Glosarium Istilah
          </h2>
          <div className="grid gap-2.5 sm:grid-cols-2">
            {filteredGlossary.map((g) => (
              <div
                key={g.term}
                className="rounded-lg border border-border bg-background/60 p-3 space-y-1"
              >
                <p className="text-xs font-bold text-primary">{g.term}</p>
                <p className="text-xs leading-relaxed text-muted-foreground">
                  {g.definition}
                </p>
              </div>
            ))}
          </div>
        </section>

        <section className="rounded-xl border border-border bg-card p-5 space-y-3">
          <h2 className="flex items-center gap-2 font-heading text-lg font-bold text-foreground">
            <PhoneCall className="h-4 w-4 text-primary" />
            Kontak Bantuan
          </h2>
          <div className="space-y-2.5">
            {SUPPORT_CONTACTS.map((c) => (
              <div
                key={c.team}
                className="rounded-lg border border-border bg-muted/40 p-3 space-y-1"
              >
                <p className="text-xs font-bold text-foreground">{c.team}</p>
                <p className="text-[11px] leading-relaxed text-muted-foreground">
                  {c.scope}
                </p>
                <p className="text-[11px] font-medium text-primary">{c.hours}</p>
                <p className="text-[11px] text-muted-subtle">{c.channel}</p>
              </div>
            ))}
          </div>
        </section>
      </div>
    </div>
  );
}
