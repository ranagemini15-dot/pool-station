# ==============================================================================
# Pool Station -- Quick Git Commit & Push Helper
# Lokasi: D:\Rana Nugraha\Documents\AntiGravity\pool-station\scripts\git-push.ps1
# Kompatibel Windows PowerShell 5.1 & PowerShell 7
#
# Contoh pemakaian:
#   .\scripts\git-push.ps1
#   .\scripts\git-push.ps1 -Message "feat(bkg): on-behalf booking & GA dispatch"
#   .\scripts\git-push.ps1 -CleanTemp -Message "chore: sync backend & web"
#   .\scripts\git-push.ps1 -DryRun
# ==============================================================================

[CmdletBinding()]
param(
    [Alias("m")]
    [string]$Message = "",
    [switch]$CleanTemp,
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"

# Resolve root monorepo
$scriptDir = $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($scriptDir)) {
    $root = "D:\Rana Nugraha\Documents\AntiGravity\pool-station"
}
else {
    $root = Split-Path -Parent $scriptDir
}

if (-not (Test-Path -Path $root -PathType Container)) {
    Write-Host "[ERR] Folder proyek tidak ditemukan: $root" -ForegroundColor Red
    exit 1
}

Push-Location $root
try {
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
        Write-Host "[ERR] 'git' tidak terdeteksi di PATH." -ForegroundColor Red
        exit 1
    }

    if (-not (Test-Path -Path (Join-Path $root ".git"))) {
        Write-Host "[ERR] Folder ini belum diinisialisasi Git (.git tidak ditemukan)." -ForegroundColor Red
        exit 1
    }

    $branch = (git branch --show-current).Trim()
    if ([string]::IsNullOrWhiteSpace($branch)) {
        Write-Host "[ERR] Branch aktif tidak terdeteksi (detached HEAD)." -ForegroundColor Red
        exit 1
    }

    # Bersihkan file snapshot sementara bila -CleanTemp dipakai
    if ($CleanTemp) {
        Get-ChildItem -Path $root -Filter "_snapshot_*.txt" -File -ErrorAction SilentlyContinue | ForEach-Object {
            Remove-Item -Path $_.FullName -Force
            Write-Host "[CLEAN] Hapus file sementara: $($_.Name)" -ForegroundColor Yellow
        }
    }

    Write-Host ""
    Write-Host "=== Pool Station Git Push ===" -ForegroundColor Cyan
    Write-Host "Root   : $root"
    Write-Host "Branch : $branch"

    # Cek apakah ada perubahan
    $status = git status -s
    if (-not $status) {
        Write-Host "[OK] Working tree bersih. Tidak ada perubahan untuk di-commit." -ForegroundColor Green
        return
    }

    # Stage semua perubahan lalu unstage file sensitif / sementara (termasuk di subfolder)
    git add -A

    $excludePatterns = @("*.env", ".env*", "*.bak", "_snapshot_*.txt", ".patch_backup/*", ".patch_backup/")
    $staged = @(git diff --cached --name-only)
    foreach ($file in $staged) {
        $leaf = Split-Path -Path $file -Leaf
        foreach ($pat in $excludePatterns) {
            if (($file -like $pat -or $leaf -like $pat) -and $leaf -notlike "*.env.example") {
                git reset HEAD -- "$file" | Out-Null
                Write-Host "[SKIP] Di-unstage otomatis (sensitif/sementara): $file" -ForegroundColor Yellow
                break
            }
        }
    }

    Write-Host ""
    Write-Host "--- Daftar file yang akan di-commit ---" -ForegroundColor Cyan
    git status -s

    $finalStaged = @(git diff --cached --name-only)
    if ($finalStaged.Count -eq 0) {
        Write-Host "[OK] Tidak ada file tersisa setelah filter keamanan." -ForegroundColor Green
        return
    }

    if ($DryRun) {
        Write-Host ""
        Write-Host "[DRY-RUN] Tidak ada commit atau push yang dijalankan." -ForegroundColor Yellow
        return
    }

    # Input pesan commit jika belum diberikan lewat -Message
    if ([string]::IsNullOrWhiteSpace($Message)) {
        $defaultMsg = "chore: update Pool Station ($(Get-Date -Format 'yyyy-MM-dd HH:mm'))"
        $inputMsg = Read-Host "`nMasukkan pesan commit (Enter untuk default: '$defaultMsg')"
        if ([string]::IsNullOrWhiteSpace($inputMsg)) {
            $Message = $defaultMsg
        }
        else {
            $Message = $inputMsg.Trim()
        }
    }

    Write-Host ""
    Write-Host "[COMMIT] $Message" -ForegroundColor Cyan
    git commit -m "$Message"
    if ($LASTEXITCODE -ne 0) {
        throw "git commit gagal (exit code $LASTEXITCODE)."
    }

    # Push dengan upstream otomatis tanpa memicu NativeCommandError di PowerShell 5.1
    $prevPref = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    git rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>$null | Out-Null
    $hasUpstream = ($LASTEXITCODE -eq 0)
    $ErrorActionPreference = $prevPref

    Write-Host "[PUSH] Mengirim ke origin/$branch ..." -ForegroundColor Cyan
    if ($hasUpstream) {
        git push origin HEAD
    }
    else {
        git push -u origin $branch
    }

    if ($LASTEXITCODE -ne 0) {
        throw "git push gagal (exit code $LASTEXITCODE). Cek koneksi atau lakukan git pull dulu."
    }

    Write-Host ""
    Write-Host "[SUKSES] Commit & push ke origin/$branch selesai!" -ForegroundColor Green
}
finally {
    Pop-Location
}