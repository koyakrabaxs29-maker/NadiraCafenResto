# [Oultra29] Audit kesiapan peak hours, idempotency IN_PROGRESS, ledger REFUNDED, dan lock PostgreSQL
[CmdletBinding()]
param(
  [string]$PgHost = 'localhost',
  [int]$PgPort = 5432,
  [string]$PgUser = 'postgres',
  [string]$PgDatabase = 'nadira_db',
  [int]$StaleMinutes = 2,
  [switch]$ExportCsv,
  [string]$OutDir = 'D:\Aplikasi\NadiraCafe\reports',
  [switch]$Quiet
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$sql = @"
\pset pager off
\pset border 2

\echo '=== 1. RINGKASAN IDEMPOTENCY_KEYS ==='
SELECT
  scope,
  status,
  COUNT(*) AS total_rows,
  COUNT(*) FILTER (WHERE expires_at <= NOW()) AS expired_rows,
  COUNT(*) FILTER (WHERE expires_at > NOW()) AS active_rows,
  MIN(created_at) AS oldest_created_at,
  MAX(created_at) AS newest_created_at
FROM nadira_pos.idempotency_keys
GROUP BY scope, status
ORDER BY scope, status;

\echo '=== 2. DETAIL IN_PROGRESS & POTENSI STALE LOCK ==='
SELECT
  scope,
  idempotency_key,
  target_id,
  status,
  created_at,
  expires_at,
  ROUND(EXTRACT(EPOCH FROM (NOW() - created_at))::numeric, 1) AS age_seconds,
  (created_at < NOW() - make_interval(mins => $StaleMinutes)) AS is_stale
FROM nadira_pos.idempotency_keys
WHERE status = 'IN_PROGRESS'
ORDER BY created_at ASC;

\echo '=== 3. AUDIT KONSISTENSI LEDGER ORDER REFUNDED ==='
SELECT
  COUNT(*) AS refunded_with_active_ledger
FROM (
  SELECT o.id
  FROM nadira_pos.orders o
  LEFT JOIN nadira_ledger.ledger_entries le ON le.order_id = o.id
  WHERE o.status = 'REFUNDED'
  GROUP BY o.id
  HAVING COUNT(le.id) FILTER (WHERE le.source_type = 'POS_ORDER' AND le.voided_at IS NULL) > 0
) t;

\echo '=== 4. AKTIVITAS & WAIT EVENT LOCK (nadira_db) ==='
SELECT
  pid,
  usename,
  application_name,
  state,
  wait_event_type,
  wait_event,
  ROUND(EXTRACT(EPOCH FROM (NOW() - query_start))::numeric, 2) AS query_age_sec,
  ROUND(EXTRACT(EPOCH FROM (NOW() - xact_start))::numeric, 2) AS tx_age_sec,
  LEFT(REGEXP_REPLACE(query, '\s+', ' ', 'g'), 140) AS query_snippet
FROM pg_stat_activity
WHERE datname = '$PgDatabase'
  AND pid <> pg_backend_pid()
  AND (wait_event_type = 'Lock' OR state IN ('active', 'idle in transaction', 'idle in transaction (aborted)'))
ORDER BY tx_age_sec DESC NULLS LAST, query_age_sec DESC NULLS LAST;

\echo '=== 5. METRIK DEADLOCK & BLOCK DATABASE ==='
SELECT
  datname,
  numbackends,
  xact_commit,
  xact_rollback,
  deadlocks,
  temp_files,
  blk_read_time,
  blk_write_time
FROM pg_stat_database
WHERE datname = '$PgDatabase';
"@

$env:PGCLIENTENCODING = 'UTF8'
$output = $sql | & psql -h $PgHost -p $PgPort -U $PgUser -d $PgDatabase -v ON_ERROR_STOP=1 -f -
if (-not $Quiet) {
  $output
}

if ($ExportCsv) {
  if (-not (Test-Path -LiteralPath $OutDir)) {
    New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
  }
  $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
  $csvPath = Join-Path $OutDir "audit_in_progress_$stamp.csv"

  $csvSql = @"
COPY (
  SELECT
    scope,
    idempotency_key,
    target_id,
    status,
    created_at,
    expires_at,
    ROUND(EXTRACT(EPOCH FROM (NOW() - created_at))::numeric, 1) AS age_seconds,
    (created_at < NOW() - make_interval(mins => $StaleMinutes)) AS is_stale
  FROM nadira_pos.idempotency_keys
  WHERE status = 'IN_PROGRESS'
  ORDER BY created_at ASC
) TO STDOUT WITH (FORMAT CSV, HEADER true);
"@
  $csvRows = $csvSql | & psql -h $PgHost -p $PgPort -U $PgUser -d $PgDatabase -v ON_ERROR_STOP=1 -f -
  $utf8NoBom = [System.Text.UTF8Encoding]::new($false)
  $normalized = ($csvRows -join "`r`n") + "`r`n"
  [System.IO.File]::WriteAllText($csvPath, $normalized, $utf8NoBom)
  if (-not $Quiet) {
    Write-Host "CSV tersimpan: $csvPath"
  }
}