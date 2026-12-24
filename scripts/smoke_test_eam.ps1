param(
    [string]$ApiBase  = "http://127.0.0.1:8080/api/v1",
    [string]$TenantId = "11111111-1111-1111-1111-111111111111"
)

$ErrorActionPreference = "Stop"
$runTag = Get-Date -Format "yyyyMMddHHmmss"

$Actors = @{
    SUPER_ADMIN = @{ Id = "33333333-3333-3333-3333-333333333301"; Role = "SUPER_ADMIN" }
    ADMIN_GA    = @{ Id = "33333333-3333-3333-3333-333333333302"; Role = "ADMIN_GA" }
    APPROVER    = @{ Id = "33333333-3333-3333-3333-333333333303"; Role = "APPROVER" }
    SECURITY    = @{ Id = "33333333-3333-3333-3333-333333333304"; Role = "SECURITY" }
    USER        = @{ Id = "33333333-3333-3333-3333-333333333305"; Role = "USER" }
}

$PoolHQ = "22222222-2222-2222-2222-222222222201"
$PoolWH = "22222222-2222-2222-2222-222222222202"

$script:passed = 0
$script:failed = 0
$script:skipped = 0

function Invoke-Api {
    param(
        [Parameter(Mandatory = $true)][string]$Method,
        [Parameter(Mandatory = $true)][string]$Path,
        [string]$Actor = "SUPER_ADMIN",
        [object]$Body = $null,
        [hashtable]$ExtraHeaders = @{}
    )

    $headers = @{
        "Accept"     = "application/json"
        "X-Platform" = "API"
    }
    if ($Actor -ne "PUBLIC") {
        $act = $Actors[$Actor]
        $headers["X-Tenant-ID"] = $TenantId
        $headers["X-User-ID"]   = $act.Id
        $headers["X-User-Role"] = $act.Role
    }
    foreach ($k in $ExtraHeaders.Keys) {
        $headers[$k] = $ExtraHeaders[$k]
    }

    $uri = "$($ApiBase.TrimEnd('/'))$Path"
    $params = @{
        Uri         = $uri
        Method      = $Method
        Headers     = $headers
        ErrorAction = "Stop"
    }
    if ($null -ne $Body) {
        $params["ContentType"] = "application/json; charset=utf-8"
        $params["Body"]        = ($Body | ConvertTo-Json -Depth 10 -Compress)
    }

    try {
        $resp = Invoke-WebRequest @params -UseBasicParsing
        $parsed = $null
        if (-not [string]::IsNullOrWhiteSpace($resp.Content)) {
            try { $parsed = $resp.Content | ConvertFrom-Json } catch { $parsed = $resp.Content }
        }
        return [pscustomobject]@{
            Status = [int]$resp.StatusCode
            Body   = $parsed
            Raw    = $resp.Content
        }
    } catch {
        $statusCode = 0
        $rawText = ""
        if ($_.Exception.Response) {
            try { $statusCode = [int]$_.Exception.Response.StatusCode } catch {}
            try {
                $stream = $_.Exception.Response.GetResponseStream()
                if ($stream) {
                    $reader = New-Object System.IO.StreamReader($stream)
                    $rawText = $reader.ReadToEnd()
                    $reader.Close()
                }
            } catch {}
        }
        if ([string]::IsNullOrWhiteSpace($rawText) -and $_.ErrorDetails) {
            $rawText = $_.ErrorDetails.Message
        }
        $parsed = $null
        if (-not [string]::IsNullOrWhiteSpace($rawText)) {
            try { $parsed = $rawText | ConvertFrom-Json } catch { $parsed = $rawText }
        }
        return [pscustomobject]@{
            Status = $statusCode
            Body   = $parsed
            Raw    = $rawText
        }
    }
}

function Assert-Test {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][bool]$Condition,
        [string]$Detail = ""
    )
    if ($Condition) {
        $script:passed++
        Write-Host "[PASS] $Name" -ForegroundColor Green
        if ($Detail) { Write-Host "       $Detail" -ForegroundColor DarkGray }
    } else {
        $script:failed++
        Write-Host "[FAIL] $Name" -ForegroundColor Red
        if ($Detail) { Write-Host "       $Detail" -ForegroundColor Yellow }
    }
}

Write-Host "==================================================================" -ForegroundColor Cyan
Write-Host " Pool Station EAM API -- Smoke Test End-to-End ($runTag)" -ForegroundColor Cyan
Write-Host " Base URL : $ApiBase" -ForegroundColor Cyan
Write-Host "==================================================================" -ForegroundColor Cyan

# 1. Health Check
$rHealth = Invoke-Api -Method GET -Path "/health" -Actor "PUBLIC"
Assert-Test -Name "01. GET /health API aktif" `
    -Condition ($rHealth.Status -eq 200) `
    -Detail "HTTP $($rHealth.Status) | version=$($rHealth.Body.data.version)"

if ($rHealth.Status -ne 200) {
    throw "Server API tidak merespons di $ApiBase. Jalankan 'go run ./cmd/server' di apps\api terlebih dahulu."
}

# 2. RBAC Negatif: USER tidak punya asset:view
$rUserList = Invoke-Api -Method GET -Path "/assets" -Actor "USER"
Assert-Test -Name "02. RBAC Negatif: USER ditolak GET /assets (403)" `
    -Condition ($rUserList.Status -eq 403) `
    -Detail "HTTP $($rUserList.Status) | code=$($rUserList.Body.error.code)"

# 3. RBAC Positif: SECURITY & ADMIN_GA dapat membaca ast_assets (hasil backfill)
$rSecList = Invoke-Api -Method GET -Path "/assets" -Actor "SECURITY"
$assetCount = if ($rSecList.Body.data) { @($rSecList.Body.data).Count } else { 0 }
Assert-Test -Name "03. RBAC Positif: SECURITY baca GET /assets (200, >= 3 kendaraan)" `
    -Condition ($rSecList.Status -eq 200 -and $assetCount -ge 3) `
    -Detail "HTTP $($rSecList.Status) | total_returned=$assetCount"

# 4. RBAC Negatif: SECURITY tidak boleh POST /assets (butuh asset:manage)
$rSecCreate = Invoke-Api -Method POST -Path "/assets" -Actor "SECURITY" -Body @{
    asset_code  = "DENY-$runTag"
    name        = "Uji Tolak Security"
    asset_class = "EQUIPMENT"
}
Assert-Test -Name "04. RBAC Negatif: SECURITY ditolak POST /assets (403)" `
    -Condition ($rSecCreate.Status -eq 403) `
    -Detail "HTTP $($rSecCreate.Status) | code=$($rSecCreate.Body.error.code)"

# 5. CRUD Aset Operasional oleh ADMIN_GA (POST + PATCH)
$newAssetCode = "IT-SMK-$runTag"
$rCreate = Invoke-Api -Method POST -Path "/assets" -Actor "ADMIN_GA" -Body @{
    asset_code           = $newAssetCode
    name                 = "Laptop Uji Smoke EAM $runTag"
    asset_class          = "IT_DEVICE"
    pool_id              = $PoolHQ
    location_note        = "Ruang IT Lantai 2"
    acquisition_cost     = 18500000
    book_value           = 15000000
    monthly_depreciation = 385000
}
$createdAssetId = $rCreate.Body.data.id
$createdAssetQr = $rCreate.Body.data.qr_code
Assert-Test -Name "05. ADMIN_GA buat aset baru POST /assets (201)" `
    -Condition ($rCreate.Status -eq 201 -and -not [string]::IsNullOrWhiteSpace($createdAssetId)) `
    -Detail "HTTP $($rCreate.Status) | id=$createdAssetId | qr=$createdAssetQr"

$rPatch = Invoke-Api -Method PATCH -Path "/assets/$createdAssetId" -Actor "ADMIN_GA" -Body @{
    location_note    = "Ruang Server Lantai 3 (Updated)"
    condition_status = "GOOD"
}
Assert-Test -Name "06. ADMIN_GA ubah atribut operasional PATCH /assets/{id} (200)" `
    -Condition ($rPatch.Status -eq 200 -and $rPatch.Body.data.location_note -like "*Lantai 3*") `
    -Detail "HTTP $($rPatch.Status) | location=$($rPatch.Body.data.location_note)"

# 7. RBAC Negatif: ADMIN_GA tidak punya erp_sync:manage (khusus SUPER_ADMIN)
$erpOid   = [guid]::NewGuid().ToString()
$erpAssId = [int64](Get-Date -UFormat "%s")
$syncPayload = @{
    items = @(
        @{
            asset_code           = "MCH-ERP-$runTag"
            name                 = "Genset Sync ERP $runTag"
            asset_class          = "MACHINERY"
            erp_ass_oid          = $erpOid
            erp_ass_id           = $erpAssId
            erp_dom_id           = 1
            erp_en_id            = 10
            erp_loc_id           = 201
            erp_emp_dept_id      = 30
            erp_fabk_id          = 1
            acquisition_cost     = 250000000
            book_value           = 210000000
            monthly_depreciation = 4166667
            erp_mch_meta_json    = @{ mch_cat_id = 5; power_kva = 150 }
        }
    )
}

$rGaSync = Invoke-Api -Method POST -Path "/assets/sync-erp" -Actor "ADMIN_GA" -Body $syncPayload
Assert-Test -Name "07. RBAC Negatif: ADMIN_GA ditolak POST /assets/sync-erp (403)" `
    -Condition ($rGaSync.Status -eq 403) `
    -Detail "HTTP $($rGaSync.Status) | code=$($rGaSync.Body.error.code)"

# 8. Idempotensi Sync Batch ERP oleh SUPER_ADMIN (Run #1 create, Run #2 update)
$rSync1 = Invoke-Api -Method POST -Path "/assets/sync-erp" -Actor "SUPER_ADMIN" -Body $syncPayload
$syncPayload.items[0].book_value = 205833333
$rSync2 = Invoke-Api -Method POST -Path "/assets/sync-erp" -Actor "SUPER_ADMIN" -Body $syncPayload
$syncedAssetId = if ($rSync1.Body.data.asset_ids) { $rSync1.Body.data.asset_ids[0] } else { "" }
Assert-Test -Name "08. SUPER_ADMIN POST /assets/sync-erp idempoten (create=1 lalu update=1)" `
    -Condition ($rSync1.Status -eq 200 -and $rSync1.Body.data.created -eq 1 -and $rSync2.Status -eq 200 -and $rSync2.Body.data.updated -eq 1) `
    -Detail "Run1(c=$($rSync1.Body.data.created),u=$($rSync1.Body.data.updated)) | Run2(c=$($rSync2.Body.data.created),u=$($rSync2.Body.data.updated))"

# 9. QR Lookup kendaraan hasil backfill oleh SECURITY
$rQr = Invoke-Api -Method GET -Path "/assets/by-qr/QR-VEH-D1001SYG" -Actor "SECURITY"
$vehAssetId = $rQr.Body.data.id
Assert-Test -Name "09. SECURITY lookup GET /assets/by-qr/QR-VEH-D1001SYG (200)" `
    -Condition ($rQr.Status -eq 200 -and -not [string]::IsNullOrWhiteSpace($vehAssetId)) `
    -Detail "HTTP $($rQr.Status) | asset_code=$($rQr.Body.data.asset_code) | vehicle_id=$($rQr.Body.data.vehicle_id)"

# 10. Sesi Opname + RBAC APPROVER ditolak scan + SECURITY scan WRONG_LOCATION + Auto-Enqueue Outbox
$rSess = Invoke-Api -Method POST -Path "/assets/opname/sessions" -Actor "SECURITY" -Body @{
    title   = "Opname Smoke Test $runTag"
    pool_id = $PoolHQ
    notes   = "Verifikasi E2E EAM"
}
$sessId = $rSess.Body.data.id
Assert-Test -Name "10a. SECURITY buat sesi opname POST /assets/opname/sessions (201)" `
    -Condition ($rSess.Status -eq 201 -and -not [string]::IsNullOrWhiteSpace($sessId)) `
    -Detail "HTTP $($rSess.Status) | session_code=$($rSess.Body.data.session_code)"

$rAppScan = Invoke-Api -Method POST -Path "/assets/opname/sessions/$sessId/scans" -Actor "APPROVER" -Body @{
    qr_code          = $createdAssetQr
    found_status     = "MATCH"
    condition_status = "GOOD"
}
Assert-Test -Name "10b. RBAC Negatif: APPROVER ditolak POST scan opname (403)" `
    -Condition ($rAppScan.Status -eq 403) `
    -Detail "HTTP $($rAppScan.Status) | code=$($rAppScan.Body.error.code)"

$rScan = Invoke-Api -Method POST -Path "/assets/opname/sessions/$sessId/scans" -Actor "SECURITY" -Body @{
    qr_code               = $createdAssetQr
    found_status          = "WRONG_LOCATION"
    condition_status      = "MINOR_DAMAGE"
    actual_pool_id        = $PoolWH
    auto_queue_erp_outbox = $true
    notes                 = "Ditemukan di Pool Gudang Gedebage"
}
Assert-Test -Name "10c. SECURITY scan WRONG_LOCATION + auto-enqueue outbox (201)" `
    -Condition ($rScan.Status -eq 201 -and $rScan.Body.data.recommended_erp_action -eq "ASSET_TRANSFER") `
    -Detail "HTTP $($rScan.Status) | action=$($rScan.Body.data.recommended_erp_action)"

$rSessDet = Invoke-Api -Method GET -Path "/assets/opname/sessions/$sessId" -Actor "APPROVER"
Assert-Test -Name "10d. APPROVER lihat detail sesi opname (matched=0, exception=1)" `
    -Condition ($rSessDet.Status -eq 200 -and $rSessDet.Body.data.total_scanned -eq 1 -and $rSessDet.Body.data.exception_count -eq 1) `
    -Detail "HTTP $($rSessDet.Status) | scanned=$($rSessDet.Body.data.total_scanned) | exceptions=$($rSessDet.Body.data.exception_count)"

$rSessClose = Invoke-Api -Method PATCH -Path "/assets/opname/sessions/$sessId/status" -Actor "ADMIN_GA" -Body @{
    status = "COMPLETED"
}
Assert-Test -Name "10e. ADMIN_GA tutup sesi opname -> COMPLETED (200)" `
    -Condition ($rSessClose.Status -eq 200 -and $rSessClose.Body.data.status -eq "COMPLETED") `
    -Detail "HTTP $($rSessClose.Status) | status=$($rSessClose.Body.data.status)"

# 11. ERP Outbox: RBAC SECURITY (403), ADMIN_GA list (200), manual erp-action (202), & SUPER_ADMIN replay (200)
$rSecOutbox = Invoke-Api -Method GET -Path "/erp/outbox" -Actor "SECURITY"
Assert-Test -Name "11a. RBAC Negatif: SECURITY ditolak GET /erp/outbox (403)" `
    -Condition ($rSecOutbox.Status -eq 403) `
    -Detail "HTTP $($rSecOutbox.Status) | code=$($rSecOutbox.Body.error.code)"

$rGaOutbox = Invoke-Api -Method GET -Path "/erp/outbox?limit=50" -Actor "ADMIN_GA"
$hasOpnameOutbox = $false
if ($rGaOutbox.Body.data) {
    foreach ($o in @($rGaOutbox.Body.data)) {
        if ($o.idempotency_key -like "OPNAME:${sessId}:*") {
            $hasOpnameOutbox = $true
            break
        }
    }
}
Assert-Test -Name "11b. ADMIN_GA lihat GET /erp/outbox & temukan event auto-enqueue opname" `
    -Condition ($rGaOutbox.Status -eq 200 -and $hasOpnameOutbox) `
    -Detail "HTTP $($rGaOutbox.Status) | found_opname_outbox=$hasOpnameOutbox"

$rErpAction = Invoke-Api -Method POST -Path "/assets/$syncedAssetId/erp-action" -Actor "ADMIN_GA" `
    -ExtraHeaders @{ "Idempotency-Key" = "smoke-return-$runTag" } `
    -Body @{
        event_type    = "ASSET_RETURN"
        asrtrd_type   = 1
        asrtrd_reason = 10
        reason        = "Penarikan genset untuk overhaul berkala"
    }
$manualOutboxId = $rErpAction.Body.data.id
Assert-Test -Name "11c. ADMIN_GA antrekan POST /assets/{id}/erp-action ASSET_RETURN (202)" `
    -Condition ($rErpAction.Status -eq 202 -and -not [string]::IsNullOrWhiteSpace($manualOutboxId)) `
    -Detail "HTTP $($rErpAction.Status) | outbox_id=$manualOutboxId | status=$($rErpAction.Body.data.status)"

$rReplay = Invoke-Api -Method POST -Path "/erp/outbox/$manualOutboxId/replay" -Actor "SUPER_ADMIN"
Assert-Test -Name "11d. SUPER_ADMIN replay POST /erp/outbox/{id}/replay (200)" `
    -Condition ($rReplay.Status -eq 200 -and $rReplay.Body.data.status -eq "PENDING") `
    -Detail "HTTP $($rReplay.Status) | status=$($rReplay.Body.data.status)"

# 12. Pre-Check Guard 409 VEHICLE_CHECKED_OUT_CONFLICT
$rCheckedOut = Invoke-Api -Method GET -Path "/bookings?status=CHECKED_OUT&limit=10" -Actor "ADMIN_GA"
$activeVehicleId = $null
if ($rCheckedOut.Status -eq 200 -and $rCheckedOut.Body.data) {
    $firstCo = @($rCheckedOut.Body.data) | Select-Object -First 1
    if ($firstCo -and $firstCo.vehicle_id) {
        $activeVehicleId = $firstCo.vehicle_id
    }
}

if ($activeVehicleId) {
    $allAssets = Invoke-Api -Method GET -Path "/assets?asset_class=VEHICLE&limit=100" -Actor "ADMIN_GA"
    $coAsset = @($allAssets.Body.data) | Where-Object { $_.vehicle_id -eq $activeVehicleId } | Select-Object -First 1
    if ($coAsset) {
        $r409 = Invoke-Api -Method POST -Path "/assets/$($coAsset.id)/erp-action" -Actor "ADMIN_GA" `
            -ExtraHeaders @{ "Idempotency-Key" = "smoke-409-$runTag" } `
            -Body @{
                event_type     = "ASSET_TRANSFER"
                target_pool_id = $PoolWH
                reason         = "Uji tolak mutasi kendaraan sedang CHECKED_OUT"
            }
        Assert-Test -Name "12. Pre-Check Anti-Mutasi: Kendaraan CHECKED_OUT ditolak (409 VEHICLE_CHECKED_OUT_CONFLICT)" `
            -Condition ($r409.Status -eq 409 -and $r409.Body.error.code -eq "VEHICLE_CHECKED_OUT_CONFLICT") `
            -Detail "HTTP $($r409.Status) | code=$($r409.Body.error.code)"
    } else {
        $script:skipped++
        Write-Host "[SKIP] 12. Booking CHECKED_OUT ditemukan ($activeVehicleId), tapi belum tertaut di ast_assets." -ForegroundColor Yellow
    }
} else {
    $script:skipped++
    Write-Host "[SKIP] 12. Pre-Check 409 VEHICLE_CHECKED_OUT_CONFLICT: belum ada booking berstatus CHECKED_OUT saat ini." -ForegroundColor Yellow
    Write-Host "       Tips: Lakukan 1 Check-Out di /handover (atau Flutter Mobile), lalu jalankan ulang scripts\smoke_test_eam.ps1." -ForegroundColor DarkGray
}

Write-Host "`n==================================================================" -ForegroundColor Cyan
Write-Host (" RINGKASAN SMOKE TEST EAM : PASS={0} | FAIL={1} | SKIP={2}" -f $script:passed, $script:failed, $script:skipped) -ForegroundColor Cyan
Write-Host "==================================================================" -ForegroundColor Cyan

if ($script:failed -gt 0) {
    exit 1
}
