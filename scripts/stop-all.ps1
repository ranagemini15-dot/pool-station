# ==============================================================================
# Pool Station + HRIS Bridge -- Helper Stop All Services
# Simpan di: D:\Rana Nugraha\Documents\AntiGravity\pool-station\scripts\stop-all.ps1
# Kompatibel Windows PowerShell 5.1 & PowerShell 7 (ASCII murni)
# ==============================================================================

[CmdletBinding()]
param(
    [int]$HrisPort = 0,
    [int]$ApiPort = 0,
    [int]$WebPort = 0,
    [switch]$SkipHris,
    [switch]$SkipApi,
    [switch]$SkipWeb
)

$startAllScript = Join-Path $PSScriptRoot "start-all.ps1"
if (-not (Test-Path -Path $startAllScript -PathType Leaf)) {
    throw "File start-all.ps1 tidak ditemukan di folder: $PSScriptRoot"
}

$forward = @{ Stop = $true }
if ($HrisPort -gt 0) { $forward["HrisPort"] = $HrisPort }
if ($ApiPort -gt 0)  { $forward["ApiPort"]  = $ApiPort }
if ($WebPort -gt 0)  { $forward["WebPort"]  = $WebPort }
if ($SkipHris)       { $forward["SkipHris"] = $true }
if ($SkipApi)        { $forward["SkipApi"]  = $true }
if ($SkipWeb)        { $forward["SkipWeb"]  = $true }

& $startAllScript @forward
