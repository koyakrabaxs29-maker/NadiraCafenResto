# [Oultra29] Restore drill terisolasi nadira_db dari file .dump + verifikasi SHA-256 & audit ledger
[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)][string]$DumpPath,
  [string]$PgHost = 'localhost',
  [int]$PgPort = 5432,
  [string]$PgUser = 'postgres',
  [string]$DrillDb = 'nadira_db_restore_drill',
  [switch]$KeepDrillDb
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $DumpPath)) {
  throw "File dump tidak ditemukan: $DumpPath"
}

$hashPath = "$DumpPath.sha256"
if (Test-Path -LiteralPath $hashPath) {
  $expected = ((Get-Content -LiteralPath $hashPath -Raw).Trim() -split '\s+')[0].ToLowerInvariant()
  $actual   = (Get-FileHash -LiteralPath $DumpPath -Algorithm SHA256).Hash.ToLowerInvariant()
  if ($expected -ne $actual) {
    throw "Checksum SHA-256 tidak cocok! Expected=$expected Actual=$actual"
  }
  Write-Host "SHA-256 OK: $actual"
}

$env:PGCLIENTENCODING = 'UTF8'

# Buat DB drill bersih
$dropSql = "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname = '$DrillDb' AND pid <> pg_backend_pid(); DROP DATABASE IF EXISTS $DrillDb;"
$dropSql | & psql -h $PgHost -p $PgPort -U $PgUser -d postgres -v ON_ERROR_STOP=1 -f - | Out-Null

$createSql = "CREATE DATABASE $DrillDb;"
$createSql | & psql -h $PgHost -p $PgPort -U $PgUser -d postgres -v ON_ERROR_STOP=1 -f - | Out-Null

try {
  & pg_restore -h $PgHost -p $PgPort -U $PgUser -d $DrillDb `
    --no-owner --no-privileges --exit-on-error $DumpPath

  if ($LASTEXITCODE -ne 0) {
    throw "pg_restore gagal dengan exit code $LASTEXITCODE"
  }

  $auditSql = @"
\pset pager off
\pset border 2
SELECT COUNT(*) AS refunded_with_active_ledger
FROM (
  SELECT o.id
  FROM nadira_pos.orders o
  LEFT JOIN nadira_ledger.ledger_entries le ON le.order_id = o.id
  WHERE o.status = 'REFUNDED'
  GROUP BY o.id
  HAVING COUNT(le.id) FILTER (WHERE le.source_type = 'POS_ORDER' AND le.voided_at IS NULL) > 0
) t;

SELECT scope, status, COUNT(*) AS total_rows, COUNT(*) FILTER (WHERE expires_at <= NOW()) AS expired_rows
FROM nadira_pos.idempotency_keys
GROUP BY scope, status
ORDER BY scope, status;
"@
  Write-Host '=== AUDIT HASIL RESTORE DRILL ==='
  $auditSql | & psql -h $PgHost -p $PgPort -U $PgUser -d $DrillDb -v ON_ERROR_STOP=1 -f -
} finally {
  if (-not $KeepDrillDb) {
    $cleanupSql = "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname = '$DrillDb' AND pid <> pg_backend_pid(); DROP DATABASE IF EXISTS $DrillDb;"
    $cleanupSql | & psql -h $PgHost -p $PgPort -U $PgUser -d postgres -v ON_ERROR_STOP=1 -f - | Out-Null
    Write-Host "Drill DB dibersihkan: $DrillDb"
  }
}