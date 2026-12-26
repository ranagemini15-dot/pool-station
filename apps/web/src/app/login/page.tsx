"use client";

import * as React from "react";
import Link from "next/link";
import { useRouter, useSearchParams } from "next/navigation";
import {
  AlertCircle,
  ArrowRight,
  Eye,
  EyeOff,
  KeyRound,
  Lock,
  ShieldCheck,
  UserCheck,
} from "lucide-react";
import {
  homeRouteForRole,
  isAllowedDriverWebPath,
  isDriverOnlyRole,
  resolvePrimaryRole,
  saveAuthSession,
} from "@/lib/auth";
import { loginWithPassword, RbacApiError } from "@/lib/rbac-api";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { useRole } from "@/components/domain/RoleContext";

function LoginContent() {
  const router = useRouter();
  const searchParams = useSearchParams();
  const nextPath = searchParams.get("next");
  const { isAuthenticated, role, roles, authReady, applyLoginSession } = useRole();

  const [identifier, setIdentifier] = React.useState("");
  const [password, setPassword] = React.useState("");
  const [showPw, setShowPw] = React.useState(false);
  const [submitting, setSubmitting] = React.useState(false);
  const [errorMsg, setErrorMsg] = React.useState<string | null>(null);

  React.useEffect(() => {
    if (authReady && isAuthenticated) {
      const driverOnly = isDriverOnlyRole(roles, role);
      const validNext =
        nextPath &&
        nextPath.startsWith("/") &&
        !nextPath.startsWith("/login") &&
        (!driverOnly || isAllowedDriverWebPath(nextPath));
      const target = validNext ? nextPath : homeRouteForRole(role);
      router.replace(target);
    }
  }, [authReady, isAuthenticated, role, roles, nextPath, router]);

  const doLogin = async (idVal: string, pwVal: string) => {
    setErrorMsg(null);
    if (!idVal.trim()) {
      setErrorMsg("Email atau NIK karyawan wajib diisi.");
      return;
    }
    if (!pwVal) {
      setErrorMsg("Password wajib diisi.");
      return;
    }
    setSubmitting(true);
    try {
      const res = await loginWithPassword({
        identifier: idVal.trim(),
        password: pwVal,
        device_name: "Pool Station Web Console",
        session_type: "WEB",
      });
      saveAuthSession({
        accessToken: res.access_token,
        refreshToken: res.refresh_token,
        user: res.user,
        roles: res.roles,
      });
      applyLoginSession(res);

      const primaryRole = resolvePrimaryRole(res.roles, res.user.role);
      const driverOnly = isDriverOnlyRole(res.roles, res.user.role);
      const validNext =
        nextPath &&
        nextPath.startsWith("/") &&
        !nextPath.startsWith("/login") &&
        (!driverOnly || isAllowedDriverWebPath(nextPath));
      const target = validNext ? nextPath : homeRouteForRole(primaryRole);
      router.replace(target);
    } catch (err) {
      if (err instanceof RbacApiError) {
        setErrorMsg(err.message);
      } else {
        setErrorMsg(
          "Tidak dapat terhubung ke server API. Pastikan backend berjalan di localhost:8080."
        );
      }
    } finally {
      setSubmitting(false);
    }
  };

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    void doLogin(identifier, password);
  };

  return (
    <div className="flex min-h-screen items-center justify-center bg-background px-4 py-10">
      <div className="grid w-full max-w-4xl grid-cols-1 overflow-hidden rounded-2xl border border-border bg-card shadow-card-overlap md:grid-cols-12">
        {/* Left Brand Panel */}
        <div className="flex flex-col justify-between bg-primary p-8 text-primary-foreground md:col-span-5">
          <div className="space-y-4">
            <div className="inline-flex h-11 w-11 items-center justify-center rounded-xl bg-primary-foreground/15">
              <ShieldCheck className="h-6 w-6 text-primary-foreground" />
            </div>
            <div>
              <h1 className="font-heading text-2xl font-bold tracking-tight">
                PoolStation
              </h1>
              <p className="mt-1 text-xs font-medium text-primary-foreground/80">
                Enterprise Motor Pool & Fleet Command Center
              </p>
            </div>
            <p className="text-sm leading-relaxed text-primary-foreground/85">
              Terintegrasi langsung dengan data karyawan HRIS (emp_mstr), autentikasi JWT aman, dan otorisasi RBAC 3.5 Dimensi.
            </p>
          </div>

          <div className="mt-8 space-y-2.5 border-t border-primary-foreground/20 pt-5 text-xs text-primary-foreground/85">
            <div className="flex items-center gap-2">
              <UserCheck className="h-4 w-4 shrink-0" />
              <span>Akses otomatis aktif selama berstatus karyawan</span>
            </div>
            <div className="flex items-center gap-2">
              <Lock className="h-4 w-4 shrink-0" />
              <span>Isolasi Multi-Tenant RLS & Audit Log Immutable</span>
            </div>
            <div className="pt-2">
              <Link
                href="/book"
                className="inline-flex items-center gap-1.5 rounded-lg bg-primary-foreground/15 px-3 py-2 text-xs font-semibold text-primary-foreground transition-colors hover:bg-primary-foreground/25"
              >
                Buka Portal Pinjam Cepat (/book)
                <ArrowRight className="h-3.5 w-3.5" />
              </Link>
            </div>
          </div>
        </div>

        {/* Right Login Form Panel */}
        <div className="p-7 sm:p-9 md:col-span-7">
          <div className="mb-6">
            <h2 className="font-heading text-xl font-bold text-foreground">
              Masuk ke Akun Anda
            </h2>
            <p className="mt-1 text-xs text-muted-foreground">
              Masukkan <strong>Email</strong> atau <strong>NIK Karyawan</strong> beserta password Anda.
            </p>
          </div>

          {errorMsg && (
            <div className="mb-4 flex items-start gap-2 rounded-xl border border-status-overdue/30 bg-status-overdue-soft px-3.5 py-2.5 text-xs text-status-overdue">
              <AlertCircle className="mt-0.5 h-4 w-4 shrink-0" />
              <span>{errorMsg}</span>
            </div>
          )}

          <form onSubmit={handleSubmit} className="space-y-4">
            <div className="space-y-1.5">
              <Label htmlFor="login-identifier">Email atau NIK Karyawan</Label>
              <Input
                id="login-identifier"
                type="text"
                autoComplete="username"
                placeholder="Mis. rana.nugraha@gmail.com atau 1.00.0006"
                value={identifier}
                onChange={(e) => setIdentifier(e.target.value)}
                disabled={submitting}
                required
              />
            </div>

            <div className="space-y-1.5">
              <Label htmlFor="login-password">Password</Label>
              <div className="relative">
                <Input
                  id="login-password"
                  type={showPw ? "text" : "password"}
                  autoComplete="current-password"
                  placeholder="Masukkan password"
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  disabled={submitting}
                  className="pr-10"
                  required
                />
                <button
                  type="button"
                  onClick={() => setShowPw((v) => !v)}
                  className="absolute right-2.5 top-1/2 -translate-y-1/2 rounded p-1 text-muted-foreground hover:text-foreground"
                  aria-label="Tampilkan atau sembunyikan password"
                >
                  {showPw ? (
                    <EyeOff className="h-4 w-4" />
                  ) : (
                    <Eye className="h-4 w-4" />
                  )}
                </button>
              </div>
              <p className="text-[11px] text-muted-foreground">
                Login pertama kali? Gunakan <strong>NIK</strong> Anda atau password awal{" "}
                <code className="rounded bg-muted px-1 py-0.5 font-mono text-[10px]">
                  poolstation123
                </code>
                .
              </p>
            </div>

            <Button
              type="submit"
              variant="accent"
              className="h-10 w-full font-semibold"
              disabled={submitting}
            >
              <KeyRound className="h-4 w-4" />
              {submitting ? "Memverifikasi..." : "Masuk"}
            </Button>
          </form>
        </div>
      </div>
    </div>
  );
}

export default function LoginPage() {
  return (
    <React.Suspense
      fallback={
        <div className="flex min-h-screen items-center justify-center bg-background text-sm text-muted-foreground">
          Memuat halaman login...
        </div>
      }
    >
      <LoginContent />
    </React.Suspense>
  );
}
