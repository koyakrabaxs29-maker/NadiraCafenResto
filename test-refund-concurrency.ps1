# [Oultra29] Uji konkurensi POST /api/pos/orders/:orderId/refund & ukur delta pg_stat_database
[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)][string]$OrderId,
  [Parameter(Mandatory = $true)][string]$BearerToken,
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

$pool = [runspacefactory]::CreateRunspacePool(1, [Math]::Max(1, $Concurrency))
$pool.Open()

$tasks = @()
try {
  $scriptBlock = {
    param($url, $oid, $token, $key, $i)
    $headers = @{
      Authorization     = "Bearer $token"
      'Idempotency-Key' = $key
      'Content-Type'    = 'application/json'
    }
    $sw = [Diagnostics.Stopwatch]::StartNew()
    try {
      $resp = Invoke-WebRequest -Method Post -Uri "$url/api/pos/orders/$oid/refund" `
        -Headers $headers -Body '{"reason":"peak-hours-concurrency"}' -TimeoutSec 15
      [PSCustomObject]@{ worker = $i; status = [int]$resp.StatusCode; ms = $sw.ElapsedMilliseconds; err = $null }
    } catch {
      $code = -1
      if ($_.Exception.Response) {
        try { $code = [int]$_.Exception.Response.StatusCode } catch { $code = -1 }
      }
      [PSCustomObject]@{ worker = $i; status = $code; ms = $sw.ElapsedMilliseconds; err = $_.Exception.Message }
    }
  }

  for ($idx = 1; $idx -le $Concurrency; $idx++) {
    $ps = [powershell]::Create().AddScript($scriptBlock).AddArgument($BaseUrl).AddArgument($OrderId).AddArgument($BearerToken).AddArgument($idemKey).AddArgument($idx)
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