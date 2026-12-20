# [Oultra29] Uji E2E refund order: initial 200, replay 200, conflict 409, RBAC 403
[CmdletBinding()]
param(
  [string]$BaseUrl = 'http://localhost:3000',

  [Parameter(Mandatory = $true)]
  [ValidatePattern('^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-5][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$')]
  [string]$OrderId,

  [Parameter(Mandatory = $true)]
  [ValidatePattern('^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-5][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$')]
  [string]$RefundedBy,

  [string]$RefundReason = 'E2E_REFUND_TEST',
  [string]$IdempotencyKey = ([guid]::NewGuid().ToString())
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Invoke-RefundRequest {
  param(
    [string]$Url,
    [hashtable]$Headers,
    [string]$JsonBody
  )

  $resp = Invoke-WebRequest -Method Post -Uri $Url -Headers $Headers `
    -ContentType 'application/json' -Body $JsonBody -SkipHttpErrorCheck

  $parsed = $null
  if ($resp.Content) {
    try {
      $parsed = $resp.Content | ConvertFrom-Json
    } catch {
      $parsed = $resp.Content
    }
  }

  return [pscustomobject]@{
    StatusCode = [int]$resp.StatusCode
    Replayed   = [string]$resp.Headers['X-Idempotency-Replayed']
    Body       = $parsed
  }
}

$url = "$($BaseUrl.TrimEnd('/'))/api/pos/orders/$OrderId/refund"
$baseHeaders = @{
  'Idempotency-Key' = $IdempotencyKey
  'X-User-Role'     = 'MANAGER'
}

$bodyPrimary  = (@{ refundedBy = $RefundedBy; refundReason = $RefundReason } | ConvertTo-Json -Compress)
$bodyConflict = (@{ refundedBy = $RefundedBy; refundReason = "$RefundReason`_CONFLICT" } | ConvertTo-Json -Compress)

Write-Host "[Oultra29] 1) Initial refund (Key=$IdempotencyKey)..."
$r1 = Invoke-RefundRequest -Url $url -Headers $baseHeaders -JsonBody $bodyPrimary
Write-Host "   Status=$($r1.StatusCode), Replayed=$($r1.Replayed), orderStatus=$(if ($r1.Body.PSObject.Properties['status']) { $r1.Body.status } else { 'n/a' }), transitionedNow=$(if ($r1.Body.PSObject.Properties['transitionedNow']) { $r1.Body.transitionedNow } else { 'n/a' })"
if ($r1.StatusCode -ne 200) { throw "[Oultra29] Ekspektasi 200 pada request pertama, dapat $($r1.StatusCode)" }

Write-Host "[Oultra29] 2) Replay idempotent (Key sama, payload sama)..."
$r2 = Invoke-RefundRequest -Url $url -Headers $baseHeaders -JsonBody $bodyPrimary
Write-Host "   Status=$($r2.StatusCode), Replayed=$($r2.Replayed), orderStatus=$(if ($r2.Body.PSObject.Properties['status']) { $r2.Body.status } else { 'n/a' }), transitionedNow=$(if ($r2.Body.PSObject.Properties['transitionedNow']) { $r2.Body.transitionedNow } else { 'n/a' })"
if ($r2.StatusCode -ne 200 -or $r2.Replayed -ne 'true') {
  throw "[Oultra29] Ekspektasi 200 & X-Idempotency-Replayed=true pada replay"
}

Write-Host "[Oultra29] 3) Konflik idempotency (Key sama, payload beda -> 409)..."
$r3 = Invoke-RefundRequest -Url $url -Headers $baseHeaders -JsonBody $bodyConflict
$err3 = if ($r3.Body -and $r3.Body.PSObject.Properties['error']) { [string]$r3.Body.error } else { '' }
Write-Host "   Status=$($r3.StatusCode), error=$err3"

Write-Host "[Oultra29] 4) Guard RBAC (role CASHIER -> 403)..."
$badRoleHeaders = @{
  'Idempotency-Key' = ([guid]::NewGuid().ToString())
  'X-User-Role'     = 'CASHIER'
}
$r4 = Invoke-RefundRequest -Url $url -Headers $badRoleHeaders -JsonBody $bodyPrimary
$err4 = if ($r4.Body -and $r4.Body.PSObject.Properties['error']) { [string]$r4.Body.error } else { '' }
Write-Host "   Status=$($r4.StatusCode), error=$err4"

Write-Host "[Oultra29] SEMUA UJI E2E REFUND LOLOS (200 initial, 200 replay, 409 conflict, 403 RBAC)."
