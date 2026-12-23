# start-pool-station.ps1
# Starts Pool Station Web (3002) and Go API (8088) if not already listening,
# then verifies ports 3002, 8088, and PostgreSQL (5434).

$RootDir = "D:\Rana Nugraha\Documents\AntiGravity\pool-station"
$WebDir = Join-Path $RootDir "apps\web"
$WebPort = 3002
$ApiPort = 8088
$DbPort = 5434
$WebCmd = "npx next dev -p $WebPort"

# Locate go.mod (defaults to apps\api, falls back to repo root if needed)
$ApiDir = Join-Path $RootDir "apps\api"
if (-not (Test-Path (Join-Path $ApiDir "go.mod"))) {
    $foundMod = Get-ChildItem -Path $RootDir -Recurse -Filter "go.mod" -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -notmatch '\\(node_modules|\.git)\\' } |
    Select-Object -First 1
    if ($foundMod) {
        $ApiDir = $foundMod.DirectoryName
    }
}

# Locate main.go relative to $ApiDir (prefers cmd\api or cmd\server over utility scripts)
$ApiCmd = $null
if (Test-Path $ApiDir) {
    $mainFile = Get-ChildItem -Path $ApiDir -Recurse -Filter "main.go" -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -notmatch '\\(node_modules|\.git)\\' } |
    Sort-Object @{ Expression = {
            if ($_.FullName -match '\\cmd\\(api|server)\\main\.go$') { 0 }
            elseif ($_.DirectoryName -eq $ApiDir) { 1 }
            else { 2 }
        } 
    }, FullName |
    Select-Object -First 1

    if ($mainFile) {
        $relDir = $mainFile.DirectoryName.Substring($ApiDir.Length).TrimStart('\')
        $pkgPath = if ([string]::IsNullOrEmpty($relDir)) { "." } else { "./" + ($relDir -replace '\\', '/') }
        $ApiCmd = "go run $pkgPath"
    }
}

if (-not $ApiCmd) {
    Write-Host "[WARN] Could not locate main.go automatically under $ApiDir. Set `$ApiCmd manually." -ForegroundColor Yellow
    $ApiCmd = "go run ./cmd/server"
}

$WaitTimeoutSec = 45

function Test-PortListening {
    param([int]$Port)
    return Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1
}

function Start-ServiceWindow {
    param(
        [string]$Title,
        [string]$WorkDir,
        [string]$Command
    )
    if (-not (Test-Path $WorkDir)) {
        Write-Host "[WARN] Directory not found for ${Title}: $WorkDir" -ForegroundColor Yellow
        return
    }
    Write-Host "[START] Launching $Title in a new window ($WorkDir -> $Command)..." -ForegroundColor Cyan
    Start-Process powershell.exe -WorkingDirectory $WorkDir -ArgumentList @(
        "-NoExit",
        "-Command",
        "`$host.UI.RawUI.WindowTitle = '$Title'; Write-Host '=== $Title ===' -ForegroundColor Cyan; $Command"
    ) | Out-Null
}

# 1. Start Go API (8088) if not listening
if (-not (Test-PortListening -Port $ApiPort)) {
    Start-ServiceWindow -Title "Pool Station Go API ($ApiPort)" -WorkDir $ApiDir -Command $ApiCmd
}
else {
    Write-Host "[SKIP]  Go API (:$ApiPort) is already listening." -ForegroundColor DarkGray
}

# 2. Start Pool Station Web (3002) if not listening
if (-not (Test-PortListening -Port $WebPort)) {
    Start-ServiceWindow -Title "Pool Station Web ($WebPort)" -WorkDir $WebDir -Command $WebCmd
}
else {
    Write-Host "[SKIP]  Pool Station Web (:$WebPort) is already listening." -ForegroundColor DarkGray
}

# 3. Wait for newly launched ports (3002, 8088) to come up
$deadline = (Get-Date).AddSeconds($WaitTimeoutSec)
while ((Get-Date) -lt $deadline) {
    $webUp = [bool](Test-PortListening -Port $WebPort)
    $apiUp = [bool](Test-PortListening -Port $ApiPort)
    if ($webUp -and $apiUp) { break }
    Start-Sleep -Seconds 1
}

# 4. Verify all three services
Write-Host "`n--- Port & Health Verification ---" -ForegroundColor White
$services = @(
    @{ Name = "Pool Station Web"; Port = $WebPort; Url = "http://localhost:$WebPort" },
    @{ Name = "Go API"; Port = $ApiPort; Url = "http://localhost:$ApiPort/health" },
    @{ Name = "PostgreSQL"; Port = $DbPort; Url = $null }
)

foreach ($svc in $services) {
    $conn = Test-PortListening -Port $svc.Port
    if ($conn) {
        $proc = Get-Process -Id $conn.OwningProcess -ErrorAction SilentlyContinue
        $status = "LISTENING (PID $($conn.OwningProcess) - $($proc.ProcessName))"
        if ($svc.Url) {
            try {
                $resp = Invoke-WebRequest -Uri $svc.Url -UseBasicParsing -TimeoutSec 3 -ErrorAction Stop
                $status += " | HTTP $($resp.StatusCode)"
            }
            catch {
                $code = if ($_.Exception.Response) { $_.Exception.Response.StatusCode.value__ } else { $null }
                $status += if ($code) { " | HTTP $code" } else { " | HTTP Probe Failed" }
            }
        }
        Write-Host "[OK]   $($svc.Name) (:$($svc.Port)) -> $status" -ForegroundColor Green
    }
    else {
        Write-Host "[DOWN] $($svc.Name) (:$($svc.Port)) -> Not listening" -ForegroundColor Red
    }
}