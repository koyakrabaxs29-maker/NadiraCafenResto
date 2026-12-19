# [Oultra29] Uji negatif endpoint POST /api/pos/orders/:orderId/refund via HttpClient
[CmdletBinding()]
param(
  [string]$BaseUrl = 'http://127.0.0.1:3000',
  [string]$RefundedBy = '11111111-1111-4111-8111-000000000001',
  [string]$PgHost = 'localhost',
  [int]$PgPort = 5432,
  [string]$PgUser = 'postgres',
  [string]$PgDatabase = 'nadira_db',
  [switch]$KeepTestData
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName System.Net.Http
$client = [System.Net.Http.HttpClient]::new()
$client.Timeout = [TimeSpan]::FromSeconds(15)

function Invoke-RefundCase {
  param(
    [string]$Name,
    [string]$OrderId,
    [string]$IdempotencyKey,
    [string]$UserRole,
    [string]$BodyJson,
    [int[]]$ExpectedStatuses,
    [string]$ExpectedErrorCode
  )

  $req = [System.Net.Http.HttpRequestMessage]::new(
    [System.Net.Http.HttpMethod]::Post,
    "$BaseUrl/api/pos/orders/$OrderId/refund"
  )
  if (-not [string]::IsNullOrWhiteSpace($IdempotencyKey)) {
    $req.Headers.TryAddWithoutValidation('Idempotency-Key', $IdempotencyKey) | Out-Null
  }
  if (-not [string]::IsNullOrWhiteSpace($UserRole)) {
    $req.Headers.TryAddWithoutValidation('x-user-role', $UserRole) | Out-Null
  }
  if ($null -ne $BodyJson) {
    $req.Content = [System.Net.Http.StringContent]::new($BodyJson, [System.Text.Encoding]::UTF8, 'application/json')
  }

  $resp = $client.SendAsync($req).GetAwaiter().GetResult()
  $status = [int]$resp.StatusCode
  $rawBody = $resp.Content.ReadAsStringAsync().GetAwaiter().GetResult()

  $parsedError = $null
  try {
    $obj = $rawBody | ConvertFrom-Json
    $parsedError = $obj.error
  } catch {
    $parsedError = $null
  }

  $statusOk = $ExpectedStatuses -contains $status
  $errorOk = [string]::IsNullOrWhiteSpace($ExpectedErrorCode) -or ($parsedError -eq $ExpectedErrorCode)
  $passed = $statusOk -and $errorOk

  [PSCustomObject]@{
    Case            = $Name
    Status          = $status
    ExpectedStatus  = ($ExpectedStatuses -join '/')
    ErrorCode       = $parsedError
    ExpectedError   = $ExpectedErrorCode
    Passed          = $passed
    BodySnippet     = ($rawBody.Substring(0, [Math]::Min(140, $rawBody.Length)))
  }
}

$orderId = [guid]::NewGuid().ToString()
$orderNo = "ORD-NEG-$(Get-Date -Format 'HHmmss')"
$idemOrder = "seed-neg-$orderId"
$env:PGCLIENTENCODING = 'UTF8'

@"
INSERT INTO nadira_pos.orders (
  id, order_no, idempotency_key, order_type,
  reservation_id, event_session_id, status, subtotal_cents, created_by, created_at
) VALUES (
  '$orderId', '$orderNo', '$idemOrder', 'TAKEAWAY',
  NULL, NULL, 'PAID', 1800000, '$RefundedBy', NOW()
);
"@ | & psql -h $PgHost -p $PgPort -U $PgUser -d $PgDatabase -v ON_ERROR_STOP=1 -f -

$results = @()
try {
  $validBody = "{`"refundedBy`":`"$RefundedBy`",`"refundReason`":`"negative-test-baseline`"}"
  $conflictBody = "{`"refundedBy`":`"$RefundedBy`",`"refundReason`":`"negative-test-mutated-reason`"}"
  $idemConflict = "neg-conflict-$orderId"

  # 1. MISSING_IDEMPOTENCY_KEY (400)
  $results += Invoke-RefundCase `
    -Name 'MISSING_IDEMPOTENCY_KEY' `
    -OrderId $orderId `
    -IdempotencyKey '' `
    -UserRole 'ADMIN' `
    -BodyJson $validBody `
    -ExpectedStatuses @(400) `
    -ExpectedErrorCode 'MISSING_IDEMPOTENCY_KEY'

  # 2. INVALID_UUID - orderId tidak valid (400)
  $results += Invoke-RefundCase `
    -Name 'INVALID_UUID_ORDER_ID' `
    -OrderId 'not-a-uuid' `
    -IdempotencyKey "neg-uuid-order-$orderId" `
    -UserRole 'ADMIN' `
    -BodyJson $validBody `
    -ExpectedStatuses @(400) `
    -ExpectedErrorCode 'INVALID_UUID'

  # 3. INVALID_UUID - refundedBy tidak valid (400)
  $badRefundBody = '{"refundedBy":"invalid-uuid","refundReason":"bad-uuid"}'
  $results += Invoke-RefundCase `
    -Name 'INVALID_UUID_REFUNDED_BY' `
    -OrderId $orderId `
    -IdempotencyKey "neg-uuid-actor-$orderId" `
    -UserRole 'ADMIN' `
    -BodyJson $badRefundBody `
    -ExpectedStatuses @(400) `
    -ExpectedErrorCode 'INVALID_UUID'

  # 4. FORBIDDEN_REFUND_ROLE (403)
  $results += Invoke-RefundCase `
    -Name 'FORBIDDEN_REFUND_ROLE' `
    -OrderId $orderId `
    -IdempotencyKey "neg-role-$orderId" `
    -UserRole 'CASHIER' `
    -BodyJson $validBody `
    -ExpectedStatuses @(403) `
    -ExpectedErrorCode 'FORBIDDEN_REFUND_ROLE'

  # 4b. ORDER_NOT_FOUND - orderId UUID valid tapi tidak ada di DB (404)
  $missingOrderId = [guid]::NewGuid().ToString()
  $results += Invoke-RefundCase `
    -Name 'ORDER_NOT_FOUND' `
    -OrderId $missingOrderId `
    -IdempotencyKey "neg-missing-$missingOrderId" `
    -UserRole 'ADMIN' `
    -BodyJson $validBody `
    -ExpectedStatuses @(404) `
    -ExpectedErrorCode 'ORDER_NOT_FOUND'
  # 5. IDEMPOTENCY_CONFLICT (baseline 200 lalu payload berbeda -> 409)
  $results += Invoke-RefundCase `
    -Name 'IDEMPOTENCY_BASELINE' `
    -OrderId $orderId `
    -IdempotencyKey $idemConflict `
    -UserRole 'ADMIN' `
    -BodyJson $validBody `
    -ExpectedStatuses @(200) `
    -ExpectedErrorCode ''

  $results += Invoke-RefundCase `
    -Name 'IDEMPOTENCY_CONFLICT' `
    -OrderId $orderId `
    -IdempotencyKey $idemConflict `
    -UserRole 'ADMIN' `
    -BodyJson $conflictBody `
    -ExpectedStatuses @(409) `
    -ExpectedErrorCode ''

  $results | Format-Table -AutoSize

  $failed = @($results | Where-Object { -not $_.Passed })
  if ($failed.Count -gt 0) {
    throw "Pengujian negatif gagal pada $($failed.Count) kasus."
  }
} finally {
  $client.Dispose()
  if (-not $KeepTestData) {
    @"
DELETE FROM nadira_pos.idempotency_keys WHERE target_id = '$orderId';
DELETE FROM nadira_pos.orders WHERE id = '$orderId';
"@ | & psql -h $PgHost -p $PgPort -U $PgUser -d $PgDatabase -v ON_ERROR_STOP=1 -f -
  }
}