# ==============================================================================
# Pool Station -- Launcher Dev & Server (Backend Go API + Frontend Next.js)
# Lokasi: D:\Rana Nugraha\Documents\AntiGravity\pool-station\scripts\start-dev.ps1
# Kompatibel Windows PowerShell 5.1 & PowerShell 7
#
# Contoh pemakaian:
#   .\scripts\start-dev.ps1                 -> Jalan mode dev (go run + npm run dev)
#   .\scripts\start-dev.ps1 -ForceRestart   -> Hentikan proses lama di port lalu start
#   .\scripts\start-dev.ps1 -OpenBrowser    -> Start + otomatis buka browser
#   .\scripts\start-dev.ps1 -Mode prod      -> Build & jalan binary API + next start
#   .\scripts\start-dev.ps1 -SkipWeb        -> Hanya jalankan Backend API
#   .\scripts\start-dev.ps1 -SkipApi        -> Hanya jalankan Frontend Web
#   .\scripts\start-dev.ps1 -CheckOnly      -> Cek tool, .env, & status port saja
#   .\scripts\start-dev.ps1 -Stop           -> Hentikan API & Web pada port aktif
# ==============================================================================

[CmdletBinding()]
param(
    [ValidateSet("dev", "prod")]
    [string]$Mode = "dev",

    [int]$ApiPort = 0,
    [int]$WebPort = 3002,

    [switch]$Stop,
    [switch]$ForceRestart,
    [switch]$SkipApi,
    [switch]$SkipWeb,
    [switch]$OpenBrowser,
    [switch]$CheckOnly
)

$ErrorActionPreference = "Stop"

# --- Resolve direktori monorepo ---
$scriptDir = $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($scriptDir)) {
    $root = "D:\Rana Nugraha\Documents\AntiGravity\pool-station"
}
else {
    $root = Split-Path -Parent $scriptDir
}

$apiDir = Join-Path $root "apps\api"
$webDir = Join-Path $root "apps\web"
$envFile = Join-Path $apiDir ".env"

function Get-EnvPort {
    param([string]$Path, [int]$DefaultPort)
    if (-not (Test-Path -Path $Path -PathType Leaf)) {
        return $DefaultPort
    }
    foreach ($line in (Get-Content -Path $Path -ErrorAction SilentlyContinue)) {
        if ($line -match '^\s*APP_PORT\s*=\s*"?''?(\d+)"?''?\s*(#.*)?$') {
            return [int]$Matches[1]
        }
    }
    return $DefaultPort
}

function Get-ListeningPids {
    param([int]$Port)
    $found = New-Object System.Collections.Generic.List[int]
    try {
        $conns = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction Stop
        foreach ($c in $conns) {
            $owner = [int]$c.OwningProcess
            if ($owner -gt 0 -and -not $found.Contains($owner)) {
                $found.Add($owner)
            }
        }
    }
    catch {
        $pattern = ":$Port\s+\S+\s+LISTENING\s+(\d+)\s*$"
        $lines = netstat -ano 2>$null
        foreach ($line in $lines) {
            if ($line -match $pattern) {
                $owner = [int]$Matches[1]
                if ($owner -gt 0 -and -not $found.Contains($owner)) {
                    $found.Add($owner)
                }
            }
        }
    }
    return $found.ToArray()
}

function Stop-ServiceOnPort {
    param([string]$Label, [int]$Port)
    $procIds = @(Get-ListeningPids -Port $Port)
    if ($procIds.Count -eq 0) {
        Write-Host "[OK] $Label (port $Port) tidak sedang berjalan." -ForegroundColor DarkGray
        return
    }
    foreach ($procId in $procIds) {
        $proc = Get-Process -Id $procId -ErrorAction SilentlyContinue
        $pName = if ($null -ne $proc) { $proc.ProcessName } else { "unknown" }
        try {
            Stop-Process -Id $procId -Force -ErrorAction Stop
            Write-Host "[STOP] $Label dihentikan pada port $Port (PID $procId / $pName)." -ForegroundColor Yellow
        }
        catch {
            Write-Host "[ERR] Gagal menghentikan PID $procId ($pName) pada port $Port : $($_.Exception.Message)" -ForegroundColor Red
            Write-Host "      Jalankan PowerShell sebagai Administrator bila muncul Access Denied." -ForegroundColor Yellow
        }
    }
}

function Ensure-PortReady {
    param([string]$Label, [int]$Port, [switch]$AutoKill)
    $procIds = @(Get-ListeningPids -Port $Port)
    if ($procIds.Count -eq 0) {
        return $true
    }

    Write-Host "[WARN] Port $Port ($Label) sudah dipakai oleh:" -ForegroundColor Yellow
    foreach ($procId in $procIds) {
        $proc = Get-Process -Id $procId -ErrorAction SilentlyContinue
        $pName = if ($null -ne $proc) { $proc.ProcessName } else { "unknown" }
        $pPath = if ($null -ne $proc -and $proc.Path) { $proc.Path } else { "-" }
        Write-Host "       PID $procId | $pName | $pPath" -ForegroundColor Yellow
    }

    if ($AutoKill) {
        Stop-ServiceOnPort -Label $Label -Port $Port
        Start-Sleep -Milliseconds 600
        return (@(Get-ListeningPids -Port $Port).Count -eq 0)
    }

    $answer = Read-Host "Hentikan proses di port $Port lalu jalankan ulang? [Y/N]"
    if ($answer -match '^[Yy]') {
        Stop-ServiceOnPort -Label $Label -Port $Port
        Start-Sleep -Milliseconds 600
        return (@(Get-ListeningPids -Port $Port).Count -eq 0)
    }

    Write-Host "[SKIP] $Label tidak dijalankan ulang (memakai proses yang sudah aktif)." -ForegroundColor Cyan
    return $false
}

function Wait-ApiReady {
    param([int]$Port, [int]$TimeoutSec = 30)
    $url = "http://localhost:$Port/api/v1/health"
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        try {
            $res = Invoke-RestMethod -Uri $url -Method GET -TimeoutSec 2 -ErrorAction Stop
            if ($res.success -and $res.data -and $res.data.database -eq "connected") {
                return [PSCustomObject]@{ Ready = $true; Message = "OK (database connected)" }
            }
            return [PSCustomObject]@{ Ready = $true; Message = "API merespons ($($res.message))" }
        }
        catch {
            Start-Sleep -Seconds 1
        }
    }
    return [PSCustomObject]@{ Ready = $false; Message = "Belum merespons dalam ${TimeoutSec}s (cek jendela API)" }
}

function Wait-WebReady {
    param([int]$Port, [int]$TimeoutSec = 45)
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        if (@(Get-ListeningPids -Port $Port).Count -gt 0) {
            return [PSCustomObject]@{ Ready = $true; Message = "Listening pada port $Port" }
        }
        Start-Sleep -Seconds 1
    }
    return [PSCustomObject]@{ Ready = $false; Message = "Belum listening dalam ${TimeoutSec}s (cek jendela Web)" }
}

# --- Tentukan Port API ---
$apiPortOverridden = ($ApiPort -gt 0)
if (-not $apiPortOverridden) {
    $ApiPort = Get-EnvPort -Path $envFile -DefaultPort 8088
}

Write-Host ""
Write-Host "=== Pool Station Launcher (Mode: $Mode) ===" -ForegroundColor Cyan
Write-Host "Root     : $root"
Write-Host "API Port : $ApiPort | Web Port : $WebPort"

# --- Mode -Stop ---
if ($Stop) {
    if (-not $SkipApi) { Stop-ServiceOnPort -Label "Backend API" -Port $ApiPort }
    if (-not $SkipWeb) { Stop-ServiceOnPort -Label "Frontend Web" -Port $WebPort }
    Write-Host "Selesai." -ForegroundColor Green
    return
}

# --- Validasi Struktur & Prasyarat ---
$hasError = $false

if (-not $SkipApi) {
    if (-not (Test-Path -Path $apiDir -PathType Container)) {
        Write-Host "[ERR] Folder tidak ditemukan: $apiDir" -ForegroundColor Red
        $hasError = $true
    }
    if ($null -eq (Get-Command go -ErrorAction SilentlyContinue)) {
        Write-Host "[ERR] 'go' belum terdeteksi di PATH." -ForegroundColor Red
        $hasError = $true
    }
    if (-not (Test-Path -Path $envFile -PathType Leaf)) {
        Write-Host "[WARN] File apps\api\.env belum ditemukan. Pastikan DB_URL sudah dikonfigurasi." -ForegroundColor Yellow
    }
}

if (-not $SkipWeb) {
    if (-not (Test-Path -Path $webDir -PathType Container)) {
        Write-Host "[ERR] Folder tidak ditemukan: $webDir" -ForegroundColor Red
        $hasError = $true
    }
    if ($null -eq (Get-Command npm -ErrorAction SilentlyContinue)) {
        Write-Host "[ERR] 'npm' (Node.js) belum terdeteksi di PATH." -ForegroundColor Red
        $hasError = $true
    }
    $nodeModulesDir = Join-Path $webDir "node_modules"
    if (-not (Test-Path -Path $nodeModulesDir -PathType Container)) {
        Write-Host "[ERR] Folder apps\web\node_modules belum ada. Jalankan 'npm install' di apps\web dulu." -ForegroundColor Red
        $hasError = $true
    }
}

if ($CheckOnly) {
    Write-Host ""
    Write-Host "--- Status Port Saat Ini ---" -ForegroundColor Cyan
    $apiPids = @(Get-ListeningPids -Port $ApiPort)
    $webPids = @(Get-ListeningPids -Port $WebPort)
    Write-Host ("API ({0}) : {1}" -f $ApiPort, $(if ($apiPids.Count -gt 0) { "AKTIF (PID: $($apiPids -join ', '))" } else { "kosong" }))
    Write-Host ("Web ({0}) : {1}" -f $WebPort, $(if ($webPids.Count -gt 0) { "AKTIF (PID: $($webPids -join ', '))" } else { "kosong" }))
    if ($hasError) {
        Write-Host "`nPengecekan menemukan error prasyarat di atas." -ForegroundColor Red
        exit 1
    }
    Write-Host "`nPrasyarat siap." -ForegroundColor Green
    return
}

if ($hasError) {
    Write-Host "`nLauncher dihentikan karena prasyarat belum lengkap." -ForegroundColor Red
    exit 1
}

# --- Cek & tangani bentrok port sebelum build/launch ---
$shouldStartApi = $false
$shouldStartWeb = $false

if (-not $SkipApi) {
    $shouldStartApi = Ensure-PortReady -Label "Backend API" -Port $ApiPort -AutoKill:$ForceRestart
}
if (-not $SkipWeb) {
    $shouldStartWeb = Ensure-PortReady -Label "Frontend Web" -Port $WebPort -AutoKill:$ForceRestart
}

# --- Build terlebih dahulu bila Mode = prod ---
if ($Mode -eq "prod") {
    if ($shouldStartApi) {
        Write-Host "`n[BUILD] Mengompilasi Backend API..." -ForegroundColor Cyan
        Push-Location $apiDir
        try {
            New-Item -ItemType Directory -Force -Path (Join-Path $apiDir "bin") | Out-Null
            go build -o "bin\pool-station-api.exe" ./cmd/server
            if ($LASTEXITCODE -ne 0) {
                throw "go build gagal (exit code $LASTEXITCODE)."
            }
        }
        finally {
            Pop-Location
        }
        Write-Host "[OK] Binary API siap: apps\api\bin\pool-station-api.exe" -ForegroundColor Green
    }

    if ($shouldStartWeb) {
        Write-Host "`n[BUILD] Menjalankan npm run build di apps\web..." -ForegroundColor Cyan
        Push-Location $webDir
        try {
            npm run build
            if ($LASTEXITCODE -ne 0) {
                throw "npm run build gagal (exit code $LASTEXITCODE)."
            }
        }
        finally {
            Pop-Location
        }
        Write-Host "[OK] Build Next.js selesai." -ForegroundColor Green
    }
}

# --- Pilih executable PowerShell untuk jendela baru ---
$shellCmd = Get-Command powershell.exe -ErrorAction SilentlyContinue
if ($null -ne $shellCmd) {
    $shellExe = $shellCmd.Source
}
else {
    $shellExe = (Get-Process -Id $PID).Path
}

# --- Jalankan Backend API di jendela terpisah ---
if ($shouldStartApi) {
    $apiTitle = "Pool Station API ($Mode) - Port $ApiPort"
    $apiEnvPrefix = if ($apiPortOverridden) { "`$env:APP_PORT='$ApiPort'; " } else { "" }
    $apiRunCmd = if ($Mode -eq "prod") { ".\bin\pool-station-api.exe" } else { "go run ./cmd/server" }
    $apiCmd = "`$Host.UI.RawUI.WindowTitle = '$apiTitle'; ${apiEnvPrefix}Write-Host '=== $apiTitle ===' -ForegroundColor Cyan; $apiRunCmd"

    Start-Process -FilePath $shellExe -WorkingDirectory $apiDir `
        -ArgumentList @("-NoExit", "-ExecutionPolicy", "Bypass", "-Command", $apiCmd) | Out-Null
    Write-Host "[LAUNCH] Jendela Backend API dibuka ($apiRunCmd)." -ForegroundColor Green
}

# --- Jalankan Frontend Web di jendela terpisah ---
if ($shouldStartWeb) {
    $webTitle = "Pool Station Web ($Mode) - Port $WebPort"
    $webPortArg = if ($WebPort -ne 3002) { " -- -p $WebPort" } else { "" }
    $webRunCmd = if ($Mode -eq "prod") { "npm run start$webPortArg" } else { "npm run dev$webPortArg" }
    $webCmd = "`$Host.UI.RawUI.WindowTitle = '$webTitle'; Write-Host '=== $webTitle ===' -ForegroundColor Cyan; $webRunCmd"

    Start-Process -FilePath $shellExe -WorkingDirectory $webDir `
        -ArgumentList @("-NoExit", "-ExecutionPolicy", "Bypass", "-Command", $webCmd) | Out-Null
    Write-Host "[LAUNCH] Jendela Frontend Web dibuka ($webRunCmd)." -ForegroundColor Green
}

# --- Tunggu kesiapan server ---
if (-not $SkipApi) {
    Write-Host "`nMemeriksa health API..." -ForegroundColor Cyan
    $apiCheck = Wait-ApiReady -Port $ApiPort -TimeoutSec 30
    $apiColor = if ($apiCheck.Ready) { "Green" } else { "Yellow" }
    Write-Host ("API  : {0}" -f $apiCheck.Message) -ForegroundColor $apiColor
}

if (-not $SkipWeb) {
    Write-Host "Memeriksa port Frontend Web..." -ForegroundColor Cyan
    $webCheck = Wait-WebReady -Port $WebPort -TimeoutSec 45
    $webColor = if ($webCheck.Ready) { "Green" } else { "Yellow" }
    Write-Host ("Web  : {0}" -f $webCheck.Message) -ForegroundColor $webColor
}

Write-Host ""
Write-Host "=== URL Akses Lokal ===" -ForegroundColor Cyan
if (-not $SkipApi) {
    Write-Host "API Health : http://localhost:$ApiPort/api/v1/health"
}
if (-not $SkipWeb) {
    Write-Host "Dashboard  : http://localhost:$WebPort/dashboard"
    Write-Host "Bookings   : http://localhost:$WebPort/bookings"
    Write-Host "Approvals  : http://localhost:$WebPort/approvals"
    Write-Host "Board      : http://localhost:$WebPort/board"
}
Write-Host "Untuk stop : .\scripts\start-dev.ps1 -Stop"
Write-Host ""

if ($OpenBrowser -and -not $SkipWeb) {
    Start-Process "http://localhost:$WebPort/dashboard"
}