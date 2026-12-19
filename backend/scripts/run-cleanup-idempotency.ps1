# [Oultra29] Runner PowerShell untuk cleanup nadira_pos.idempotency_keys
[CmdletBinding()]
param(
  [ValidateRange(1, 50000)]
  [int]$BatchSize = 1000,
  [ValidateRange(1, 500)]
  [int]$MaxBatches = 50,
  [switch]$DryRun,
  [string]$PgHost = 'localhost',
  [int]$PgPort = 5432,
  [string]$PgUser = 'postgres',
  [string]$PgDb = 'nadira_db'
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$sqlFile = 'D:\Aplikasi\NadiraCafe\backend\src\db\pos\07_cleanup_expired_idempotency_keys.sql'
if (-not (Test-Path -LiteralPath $sqlFile -PathType Leaf)) {
  throw "[Oultra29] File SQL tidak ditemukan: $sqlFile"
}

if ($DryRun) {
  Write-Host "[Oultra29] DryRun cleanup nadira_pos.idempotency_keys..."
  psql -h $PgHost -p $PgPort -U $PgUser -d $PgDb -v ON_ERROR_STOP=1 -c "SELECT COUNT(*) AS expired_count, MIN(expires_at) AS oldest_expired_at, MAX(expires_at) AS newest_expired_at FROM nadira_pos.idempotency_keys WHERE expires_at <= NOW();"
  return
}

$totalDeleted = 0
for ($i = 1; $i -le $MaxBatches; $i++) {
  $rawOut = psql -h $PgHost -p $PgPort -U $PgUser -d $PgDb -t -A -v ON_ERROR_STOP=1 -v batch_size="$BatchSize" -f $sqlFile
  $line = ($rawOut | Where-Object { $_ -match '\|' } | Select-Object -Last 1)
  if (-not $line) { break }
  $parts = $line.Split('|')
  $deleted = [int]$parts[0]
  $remainingExpired = [int]$parts[1]
  $activeCount = [int]$parts[2]
  $totalDeleted += $deleted
  Write-Host "[Oultra29] Batch #${i}: deleted=$deleted, total_deleted=$totalDeleted, remaining_expired=$remainingExpired, active=$activeCount"
  if ($deleted -lt $BatchSize -or $remainingExpired -eq 0) { break }
}

Write-Host "[Oultra29] Selesai cleanup idempotency_keys. Total dihapus=$totalDeleted"
