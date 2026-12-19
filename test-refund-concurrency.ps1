# [Oultra29] Uji konkurensi POST /api/pos/orders/:orderId/refund via HttpClient & ukur delta pg_stat_database
[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)][string]$OrderId,
  [string]$RefundedBy = '11111111-1111-4111-8111-000000000001',
  [string]$RefundReason = 'peak-hours-concurrency',
  [string]$UserRole = 'ADMIN',
  [string]$BaseUrl = 'http://127.0.0.1:3000',
  [int]$Concurrency = 8,
  [string]$PgHost = 'localhost',
  [int]$PgPort = 5432,
  [string]$PgUser = 'postgres',
  [string]$PgDatabase = 'nadira_db',
  [int]$StaleMinutes = 2
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$env:PGCLIENTENCODING = 'UTF8'
$statSql = "SELECT xact_commit, xact_rollback, deadlocks FROM pg_stat_database WHERE datname = '$PgDatabase';"

function Get-DbStats {
  $raw = ($statSql | & psql -h $PgHost -p $PgPort -U $PgUser -d $PgDatabase -t -A -v ON_ERROR_STOP=1).Trim()
  $parts = $raw -split '\|'
  [PSCustomObject]@{
    xact_commit   = [int64]$parts[0]
    xact_rollback = [int64]$parts[1]
    deadlocks     = [int64]$parts[2]
  }
}

$before = Get-DbStats
$idemKey = "conc-refund-$([guid]::NewGuid().ToString('N'))"
$bodyJson = "{`"refundedBy`":`"$RefundedBy`",`"refundReason`":`"$RefundReason`"}"

$pool = [runspacefactory]::CreateRunspacePool(1, [Math]::Max(1, $Concurrency))
$pool.Open()

$tasks = @()
try {
  $scriptBlock = {
    param($url, $oid, $key, $role, $body, $i)
    Add-Type -AssemblyName System.Net.Http
    $client = [System.Net.Http.HttpClient]::new()
    $client.Timeout = [TimeSpan]::FromSeconds(15)
    $sw = [Diagnostics.Stopwatch]::StartNew()
    try {
      $req = [System.Net.Http.HttpRequestMessage]::new([System.Net.Http.HttpMethod]::Post, "$url/api/pos/orders/$oid/refund")
      $req.Headers.TryAddWithoutValidation('Idempotency-Key', $key) | Out-Null
      if (-not [string]::IsNullOrWhiteSpace($role)) {
        $req.Headers.TryAddWithoutValidation('x-user-role', $role) | Out-Null
      }
      $req.Content = [System.Net.Http.StringContent]::new($body, [System.Text.Encoding]::UTF8, 'application/json')

      $resp = $client.SendAsync($req).GetAwaiter().GetResult()
      $replayed = $null
      if ($resp.Headers.Contains('X-Idempotency-Replayed')) {
        $replayed = ($resp.Headers.GetValues('X-Idempotency-Replayed') -join ',')
      }
      [PSCustomObject]@{
        worker   = $i
        status   = [int]$resp.StatusCode
        replayed = $replayed
        ms       = $sw.ElapsedMilliseconds
        err      = $null
      }
    } catch {
      [PSCustomObject]@{
        worker   = $i
        status   = -1
        replayed = $null
        ms       = $sw.ElapsedMilliseconds
        err      = $_.Exception.Message
      }
    } finally {
      $client.Dispose()
    }
  }

  for ($idx = 1; $idx -le $Concurrency; $idx++) {
    $ps = [powershell]::Create().AddScript($scriptBlock).AddArgument($BaseUrl).AddArgument($OrderId).AddArgument($idemKey).AddArgument($UserRole).AddArgument($bodyJson).AddArgument($idx)
    $ps.RunspacePool = $pool
    $tasks += [PSCustomObject]@{
      PowerShell = $ps
      Handle     = $ps.BeginInvoke()
    }
  }

  $results = foreach ($t in $tasks) {
    $out = $t.PowerShell.EndInvoke($t.Handle)
    $t.PowerShell.Dispose()
    $out
  }
} finally {
  $pool.Close()
  $pool.Dispose()
}

$after = Get-DbStats

Write-Host '=== RINGKASAN HTTP ==='
$results | Group-Object status | Select-Object Name, Count | Format-Table -AutoSize
$results | Sort-Object worker | Format-Table -AutoSize

Write-Host '=== DELTA PG_STAT_DATABASE ==='
[PSCustomObject]@{
  delta_xact_commit   = $after.xact_commit - $before.xact_commit
  delta_xact_rollback = $after.xact_rollback - $before.xact_rollback
  delta_deadlocks     = $after.deadlocks - $before.deadlocks
} | Format-Table -AutoSize

Write-Host '=== AUDIT PASCA-UJI ==='
& 'D:\Aplikasi\NadiraCafe\audit-peak-hours.ps1' -PgHost $PgHost -PgPort $PgPort -PgUser $PgUser -PgDatabase $PgDatabase -StaleMinutes $StaleMinutes