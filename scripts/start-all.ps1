# ==============================================================================
# Pool Station + HRIS Bridge -- Unified Launcher (Dev & Prod)
# Simpan di: D:\Rana Nugraha\Documents\AntiGravity\pool-station\scripts\start-all.ps1
# Kompatibel Windows PowerShell 5.1 & PowerShell 7 (ASCII murni)
#
# Service yang dikelola:
#   1. HRIS Bridge API    (services\hris-bridge, default port 8081)
#   2. Pool Station API   (apps\api, default port 8080)
#   3. Pool Station Web   (apps\web, default/auto port 3002)
#
# Contoh pemakaian (dari folder root atau folder scripts):
#   .\scripts\start-all.ps1                  -> Start semua (mode dev)
#   .\scripts\start-all.ps1 -ForceRestart    -> Restart paksa port yang aktif lalu start semua
#   .\scripts\start-all.ps1 -OpenBrowser     -> Start semua + buka Dashboard
#   .\scripts\start-all.ps1 -Mode prod       -> Build exe & next build, lalu jalankan
#   .\scripts\start-all.ps1 -CheckOnly       -> Cek prasyarat & status ke-3 port saja
#   .\scripts\start-all.ps1 -SkipWeb         -> Hanya jalankan HRIS Bridge + Pool Station API
#   .\scripts\start-all.ps1 -SkipHris        -> Hanya jalankan Pool Station API + Web
#   .\scripts\start-all.ps1 -Stop            -> Hentikan semua service pada port aktif
#   .\scripts\start-all.ps1 -Stop -SkipHris  -> Hentikan Pool Station saja, HRIS tetap hidup
# ==============================================================================

[CmdletBinding()]
param(
    [ValidateSet("dev", "prod")]
    [string]$Mode = "dev",

    [int]$HrisPort = 0,
    [int]$ApiPort = 0,
    [int]$WebPort = 0,

    [switch]$Stop,
    [switch]$ForceRestart,
    [switch]$SkipHris,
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
} else {
    $root = Split-Path -Parent $scriptDir
}

$hrisDir = Join-Path $root "services\hris-bridge"
$apiDir  = Join-Path $root "apps\api"
$webDir  = Join-Path $root "apps\web"

$hrisEnvFile = Join-Path $hrisDir ".env"
$apiEnvFile  = Join-Path $apiDir ".env"
$webPkgFile  = Join-Path $webDir "package.json"
$webEnvLocal = Join-Path $webDir ".env.local"

function Get-EnvValue {
    param([string]$Path, [string]$Key)
    if (-not (Test-Path -Path $Path -PathType Leaf)) {
        return $null
    }
    $escapedKey = [regex]::Escape($Key)
    foreach ($line in (Get-Content -Path $Path -ErrorAction SilentlyContinue)) {
        if ($line -match "^\s*$escapedKey\s*=\s*(.*)$") {
            $val = $Matches[1].Trim()
            if ($val.Length -ge 2) {
                if (($val.StartsWith('"') -and $val.EndsWith('"')) -or ($val.StartsWith("'") -and $val.EndsWith("'"))) {
                    $val = $val.Substring(1, $val.Length - 2)
                }
            }
            return $val.Trim()
        }
    }
    return $null
}

function Get-EnvPort {
    param([string]$Path, [int]$DefaultPort, [string[]]$Keys = @("APP_PORT"))
    foreach ($k in $Keys) {
        $raw = Get-EnvValue -Path $Path -Key $k
        if (-not [string]::IsNullOrWhiteSpace($raw)) {
            $clean = ($raw -split '\s+#', 2)[0].Trim()
            $parsed = 0
            if ([int]::TryParse($clean, [ref]$parsed) -and $parsed -gt 0 -and $parsed -le 65535) {
                return $parsed
            }
        }
    }
    return $DefaultPort
}

function Get-WebScriptPortInfo {
    param([string]$PkgPath, [string]$ScriptName)
    $info = [PSCustomObject]@{ HasPortFlag = $false; Port = 0 }
    if (-not (Test-Path -Path $PkgPath -PathType Leaf)) {
        return $info
    }
    try {
        $pkg = Get-Content -Path $PkgPath -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
        if ($null -ne $pkg.scripts -and $null -ne $pkg.scripts.$ScriptName) {
            $cmdText = [string]$pkg.scripts.$ScriptName
            if ($cmdText -match '(?:^|\s)(?:-p|--port)(?:\s+|=)(\d+)') {
                $info.HasPortFlag = $true
                $info.Port = [int]$Matches[1]
            }
        }
    } catch {
        # Abaikan error parsing package.json dan gunakan default
    }
    return $info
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
    } catch {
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
        } catch {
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

    $answer = Read-Host "Hentikan proses di port $Port ($Label) lalu jalankan ulang? [Y/N]"
    if ($answer -match '^[Yy]') {
        Stop-ServiceOnPort -Label $Label -Port $Port
        Start-Sleep -Milliseconds 600
        return (@(Get-ListeningPids -Port $Port).Count -eq 0)
    }

    Write-Host "[SKIP] $Label tidak dijalankan ulang (memakai proses yang sudah aktif di port $Port)." -ForegroundColor Cyan
    return $false
}

function Wait-JsonHealth {
    param([string]$Url, [int]$Port, [string]$WindowLabel, [int]$TimeoutSec = 30)
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        try {
            $res = Invoke-RestMethod -Uri $Url -Method GET -TimeoutSec 2 -ErrorAction Stop
            if ($res.success -and $res.data -and $res.data.database -eq "connected") {
                return [PSCustomObject]@{ Ready = $true; Message = "OK (database connected)" }
            }
            if ($res.success) {
                return [PSCustomObject]@{ Ready = $true; Message = "OK (API merespons)" }
            }
            return [PSCustomObject]@{ Ready = $false; Message = "Merespons tapi success=false (cek jendela $WindowLabel)" }
        } catch {
            Start-Sleep -Seconds 1
        }
    }
    if (@(Get-ListeningPids -Port $Port).Count -gt 0) {
        return [PSCustomObject]@{ Ready = $false; Message = "Port $Port aktif, tapi health check gagal/503 (cek jendela $WindowLabel)" }
    }
    return [PSCustomObject]@{ Ready = $false; Message = "Belum merespons dalam ${TimeoutSec}s (cek jendela $WindowLabel)" }
}

function Wait-PortListening {
    param([int]$Port, [string]$WindowLabel, [int]$TimeoutSec = 45)
    $deadline = (Get-Date).AddSeconds($TimeoutSec)
    while ((Get-Date) -lt $deadline) {
        if (@(Get-ListeningPids -Port $Port).Count -gt 0) {
            return [PSCustomObject]@{ Ready = $true; Message = "Listening pada port $Port" }
        }
        Start-Sleep -Seconds 1
    }
    return [PSCustomObject]@{ Ready = $false; Message = "Belum listening dalam ${TimeoutSec}s (cek jendela $WindowLabel)" }
}

# --- Tentukan Port masing-masing service ---
$hrisPortOverridden = ($HrisPort -gt 0)
if (-not $hrisPortOverridden) {
    $HrisPort = Get-EnvPort -Path $hrisEnvFile -DefaultPort 8081 -Keys @("APP_PORT")
}

$apiPortOverridden = ($ApiPort -gt 0)
if (-not $apiPortOverridden) {
    $ApiPort = Get-EnvPort -Path $apiEnvFile -DefaultPort 8080 -Keys @("APP_PORT")
}

$webScriptName = if ($Mode -eq "prod") { "start" } else { "dev" }
$webScriptInfo = Get-WebScriptPortInfo -PkgPath $webPkgFile -ScriptName $webScriptName

$webPortOverridden = ($WebPort -gt 0)
if (-not $webPortOverridden) {
    if ($webScriptInfo.HasPortFlag -and $webScriptInfo.Port -gt 0) {
        $WebPort = $webScriptInfo.Port
    } else {
        $WebPort = Get-EnvPort -Path $webEnvLocal -DefaultPort 3002 -Keys @("PORT", "APP_PORT")
    }
}

Write-Host ""
Write-Host "=== Pool Station + HRIS Bridge Launcher (Mode: $Mode) ===" -ForegroundColor Cyan
Write-Host "Root      : $root"
Write-Host "HRIS Port : $HrisPort | API Port : $ApiPort | Web Port : $WebPort"

# --- Validasi bentrok port antar-service sendiri ---
$activePorts = @{}
if (-not $SkipHris) {
    $activePorts["HRIS Bridge"] = $HrisPort
}
if (-not $SkipApi) {
    if ($activePorts.Values -contains $ApiPort) {
        Write-Host "[ERR] Port konflik: Pool Station API ($ApiPort) sama dengan service lain." -ForegroundColor Red
        exit 1
    }
    $activePorts["Pool Station API"] = $ApiPort
}
if (-not $SkipWeb) {
    if ($activePorts.Values -contains $WebPort) {
        Write-Host "[ERR] Port konflik: Pool Station Web ($WebPort) sama dengan service lain." -ForegroundColor Red
        exit 1
    }
}

# --- Mode -Stop ---
if ($Stop) {
    if (-not $SkipWeb)  { Stop-ServiceOnPort -Label "Pool Station Web" -Port $WebPort }
    if (-not $SkipApi)  { Stop-ServiceOnPort -Label "Pool Station API" -Port $ApiPort }
    if (-not $SkipHris) { Stop-ServiceOnPort -Label "HRIS Bridge API" -Port $HrisPort }
    Write-Host "Selesai." -ForegroundColor Green
    return
}

# --- Validasi Struktur & Prasyarat ---
$hasError = $false
$needGo = (-not $SkipHris) -or (-not $SkipApi)
if ($needGo -and $null -eq (Get-Command go -ErrorAction SilentlyContinue)) {
    Write-Host "[ERR] 'go' belum terdeteksi di PATH." -ForegroundColor Red
    $hasError = $true
}

if (-not $SkipHris) {
    if (-not (Test-Path -Path $hrisDir -PathType Container)) {
        Write-Host "[ERR] Folder tidak ditemukan: $hrisDir" -ForegroundColor Red
        $hasError = $true
    } elseif (-not (Test-Path -Path (Join-Path $hrisDir "cmd\server\main.go") -PathType Leaf)) {
        Write-Host "[ERR] File cmd\server\main.go tidak ditemukan di $hrisDir" -ForegroundColor Red
        $hasError = $true
    }
    if (-not (Test-Path -Path $hrisEnvFile -PathType Leaf)) {
        Write-Host "[ERR] File services\hris-bridge\.env belum ditemukan." -ForegroundColor Red
        $hasError = $true
    } else {
        $hrisUser = Get-EnvValue -Path $hrisEnvFile -Key "HRIS_DB_USER"
        if ($hrisUser -eq "postgres") {
            Write-Host "[WARN] HRIS_DB_USER masih memakai superuser 'postgres'. Disarankan ganti ke role read-only hris_ro_pool sebelum produksi." -ForegroundColor Yellow
        }
        $leaveCodes  = Get-EnvValue -Path $hrisEnvFile -Key "LEAVE_APPROVED_CODES"
        $permitCodes = Get-EnvValue -Path $hrisEnvFile -Key "PERMIT_APPROVED_CODES"
        if ([string]::IsNullOrWhiteSpace($leaveCodes) -or [string]::IsNullOrWhiteSpace($permitCodes)) {
            Write-Host "[INFO] LEAVE_APPROVED_CODES / PERMIT_APPROVED_CODES masih kosong (mode verifikasi awal /meta/lookups)." -ForegroundColor DarkGray
        }
    }
}

if (-not $SkipApi) {
    if (-not (Test-Path -Path $apiDir -PathType Container)) {
        Write-Host "[ERR] Folder tidak ditemukan: $apiDir" -ForegroundColor Red
        $hasError = $true
    }
    if (-not (Test-Path -Path $apiEnvFile -PathType Leaf)) {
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
    if (-not (Test-Path -Path (Join-Path $webDir "node_modules") -PathType Container)) {
        Write-Host "[ERR] Folder apps\web\node_modules belum ada. Jalankan 'npm install' di apps\web dulu." -ForegroundColor Red
        $hasError = $true
    }
}

if ($CheckOnly) {
    Write-Host ""
    Write-Host "--- Status Port Saat Ini ---" -ForegroundColor Cyan
    $hrisPids = @(Get-ListeningPids -Port $HrisPort)
    $apiPids  = @(Get-ListeningPids -Port $ApiPort)
    $webPids  = @(Get-ListeningPids -Port $WebPort)
    Write-Host ("HRIS Bridge ({0}) : {1}" -f $HrisPort, $(if ($hrisPids.Count -gt 0) { "AKTIF (PID: $($hrisPids -join ', '))" } else { "kosong" }))
    Write-Host ("Pool API    ({0}) : {1}" -f $ApiPort,  $(if ($apiPids.Count  -gt 0) { "AKTIF (PID: $($apiPids  -join ', '))" } else { "kosong" }))
    Write-Host ("Pool Web    ({0}) : {1}" -f $WebPort,  $(if ($webPids.Count  -gt 0) { "AKTIF (PID: $($webPids  -join ', '))" } else { "kosong" }))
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
$shouldStartHris = $false
$shouldStartApi  = $false
$shouldStartWeb  = $false

if (-not $SkipHris) {
    $shouldStartHris = Ensure-PortReady -Label "HRIS Bridge API" -Port $HrisPort -AutoKill:$ForceRestart
}
if (-not $SkipApi) {
    $shouldStartApi = Ensure-PortReady -Label "Pool Station API" -Port $ApiPort -AutoKill:$ForceRestart
}
if (-not $SkipWeb) {
    $shouldStartWeb = Ensure-PortReady -Label "Pool Station Web" -Port $WebPort -AutoKill:$ForceRestart
}

# --- Build terlebih dahulu bila Mode = prod ---
if ($Mode -eq "prod") {
    if ($shouldStartHris) {
        Write-Host "`n[BUILD] Mengompilasi HRIS Bridge API..." -ForegroundColor Cyan
        Push-Location $hrisDir
        try {
            New-Item -ItemType Directory -Force -Path (Join-Path $hrisDir "bin") | Out-Null
            go build -o "bin\hris-bridge.exe" ./cmd/server
            if ($LASTEXITCODE -ne 0) {
                throw "go build hris-bridge gagal (exit code $LASTEXITCODE)."
            }
        } finally {
            Pop-Location
        }
        Write-Host "[OK] Binary HRIS Bridge siap: services\hris-bridge\bin\hris-bridge.exe" -ForegroundColor Green
    }

    if ($shouldStartApi) {
        Write-Host "`n[BUILD] Mengompilasi Pool Station API..." -ForegroundColor Cyan
        Push-Location $apiDir
        try {
            New-Item -ItemType Directory -Force -Path (Join-Path $apiDir "bin") | Out-Null
            go build -o "bin\pool-station-api.exe" ./cmd/server
            if ($LASTEXITCODE -ne 0) {
                throw "go build pool-station-api gagal (exit code $LASTEXITCODE)."
            }
        } finally {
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
        } finally {
            Pop-Location
        }
        Write-Host "[OK] Build Next.js selesai." -ForegroundColor Green
    }
}

# --- Pilih executable PowerShell untuk jendela baru ---
$shellCmd = Get-Command powershell.exe -ErrorAction SilentlyContinue
if ($null -ne $shellCmd) {
    $shellExe = $shellCmd.Source
} else {
    $shellExe = (Get-Process -Id $PID).Path
}

# --- 1. Jalankan HRIS Bridge terlebih dahulu (agar siap sebelum Pool API sync) ---
if ($shouldStartHris) {
    $hrisTitle     = "HRIS Bridge API ($Mode) - Port $HrisPort"
    $hrisEnvPrefix = if ($hrisPortOverridden) { "`$env:APP_PORT='$HrisPort'; " } else { "" }
    $hrisRunCmd    = if ($Mode -eq "prod") { ".\bin\hris-bridge.exe" } else { "go run ./cmd/server" }
    $hrisCmd       = "`$Host.UI.RawUI.WindowTitle = '$hrisTitle'; ${hrisEnvPrefix}Write-Host '=== $hrisTitle ===' -ForegroundColor Cyan; $hrisRunCmd"

    Start-Process -FilePath $shellExe -WorkingDirectory $hrisDir `
        -ArgumentList @("-NoExit", "-ExecutionPolicy", "Bypass", "-Command", $hrisCmd) | Out-Null
    Write-Host "[LAUNCH] Jendela HRIS Bridge dibuka ($hrisRunCmd)." -ForegroundColor Green

    Write-Host "Menunggu kesiapan HRIS Bridge (maks 25s)..." -ForegroundColor Cyan
    $hrisWarmup = Wait-JsonHealth -Url "http://127.0.0.1:$HrisPort/api/v1/hris/health" -Port $HrisPort -WindowLabel $hrisTitle -TimeoutSec 25
    $hrisWarmColor = if ($hrisWarmup.Ready) { "Green" } else { "Yellow" }
    Write-Host ("HRIS : {0}" -f $hrisWarmup.Message) -ForegroundColor $hrisWarmColor
}

# --- 2. Jalankan Pool Station Backend API ---
if ($shouldStartApi) {
    $apiTitle     = "Pool Station API ($Mode) - Port $ApiPort"
    $apiEnvPrefix = if ($apiPortOverridden) { "`$env:APP_PORT='$ApiPort'; " } else { "" }
    $apiRunCmd    = if ($Mode -eq "prod") { ".\bin\pool-station-api.exe" } else { "go run ./cmd/server" }
    $apiCmd       = "`$Host.UI.RawUI.WindowTitle = '$apiTitle'; ${apiEnvPrefix}Write-Host '=== $apiTitle ===' -ForegroundColor Cyan; $apiRunCmd"

    Start-Process -FilePath $shellExe -WorkingDirectory $apiDir `
        -ArgumentList @("-NoExit", "-ExecutionPolicy", "Bypass", "-Command", $apiCmd) | Out-Null
    Write-Host "[LAUNCH] Jendela Pool Station API dibuka ($apiRunCmd)." -ForegroundColor Green
}

# --- 3. Jalankan Pool Station Frontend Web ---
if ($shouldStartWeb) {
    $webTitle = "Pool Station Web ($Mode) - Port $WebPort"
    $needPortArg = $false
    if ($webPortOverridden) {
        $needPortArg = $true
    } elseif (-not $webScriptInfo.HasPortFlag -and $WebPort -ne 3000) {
        $needPortArg = $true
    }
    $webPortArg = if ($needPortArg) { " -- -p $WebPort" } else { "" }
    $webRunCmd  = "npm run $webScriptName$webPortArg"
    $webCmd     = "`$Host.UI.RawUI.WindowTitle = '$webTitle'; Write-Host '=== $webTitle ===' -ForegroundColor Cyan; $webRunCmd"

    Start-Process -FilePath $shellExe -WorkingDirectory $webDir `
        -ArgumentList @("-NoExit", "-ExecutionPolicy", "Bypass", "-Command", $webCmd) | Out-Null
    Write-Host "[LAUNCH] Jendela Pool Station Web dibuka ($webRunCmd)." -ForegroundColor Green
}

# --- Verifikasi akhir seluruh service yang tidak di-skip ---
Write-Host ""
Write-Host "--- Verifikasi Health Service ---" -ForegroundColor Cyan

if (-not $SkipHris) {
    $hrisCheck = Wait-JsonHealth -Url "http://127.0.0.1:$HrisPort/api/v1/hris/health" -Port $HrisPort -WindowLabel "HRIS Bridge API" -TimeoutSec 5
    $hrisColor = if ($hrisCheck.Ready) { "Green" } else { "Yellow" }
    Write-Host ("HRIS ({0}) : {1}" -f $HrisPort, $hrisCheck.Message) -ForegroundColor $hrisColor
}
if (-not $SkipApi) {
    $apiCheck = Wait-JsonHealth -Url "http://127.0.0.1:$ApiPort/api/v1/health" -Port $ApiPort -WindowLabel "Pool Station API" -TimeoutSec 30
    $apiColor = if ($apiCheck.Ready) { "Green" } else { "Yellow" }
    Write-Host ("API  ({0}) : {1}" -f $ApiPort, $apiCheck.Message) -ForegroundColor $apiColor
}
if (-not $SkipWeb) {
    $webCheck = Wait-PortListening -Port $WebPort -WindowLabel "Pool Station Web" -TimeoutSec 45
    $webColor = if ($webCheck.Ready) { "Green" } else { "Yellow" }
    Write-Host ("Web  ({0}) : {1}" -f $WebPort, $webCheck.Message) -ForegroundColor $webColor
}

Write-Host ""
Write-Host "=== URL Akses Lokal ===" -ForegroundColor Cyan
if (-not $SkipHris) {
    Write-Host "HRIS Health  : http://127.0.0.1:$HrisPort/api/v1/hris/health"
    Write-Host "HRIS Lookups : http://127.0.0.1:$HrisPort/api/v1/hris/meta/lookups (header X-API-Key)"
}
if (-not $SkipApi) {
    Write-Host "API Health   : http://127.0.0.1:$ApiPort/api/v1/health"
}
if (-not $SkipWeb) {
    Write-Host "Dashboard    : http://localhost:$WebPort/dashboard"
    Write-Host "Bookings     : http://localhost:$WebPort/bookings"
    Write-Host "Approvals    : http://localhost:$WebPort/approvals"
    Write-Host "Board        : http://localhost:$WebPort/board"
    Write-Host "Integrations : http://localhost:$WebPort/settings/integrations"
}
Write-Host "Untuk stop   : .\scripts\stop-all.ps1  (atau .\scripts\start-all.ps1 -Stop)"
Write-Host ""

if ($OpenBrowser -and -not $SkipWeb) {
    Start-Process "http://localhost:$WebPort/dashboard"
}
