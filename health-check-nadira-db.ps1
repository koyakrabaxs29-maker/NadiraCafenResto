# [Oultra29] Health-check & alerting ringan nadira_db + backup freshness
[CmdletBinding()]
param(
  [string]$PgHost = 'localhost',
  [int]$PgPort = 5432,
  [string]$PgUser = 'postgres',
  [string]$PgDatabase = 'nadira_db',
  [string]$BackupDir = 'D:\Backups\NadiraCafe',
  [int]$StaleMinutes = 2,
  [int]$MaxBackupAgeHours = 26,
  [double]$MinFreeDiskGb = 5.0,
  [string]$WebhookUrl = ''
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$env:PGCLIENTENCODING = 'UTF8'
$alerts = [System.Collections.Generic.List[string]]::new()

# 1. Cek idempotency IN_PROGRESS / stale
$staleCountRaw = (@"
SELECT COUNT(*)
FROM nadira_pos.idempotency_keys
WHERE status = 'IN_PROGRESS'
  AND created_at < NOW() - make_interval(mins => $StaleMinutes);
"@ | & psql -h $PgHost -p $PgPort -U $PgUser -d $PgDatabase -t -A -v ON_ERROR_STOP=1).Trim()
$staleInProgress = [int64]$staleCountRaw
if ($staleInProgress -gt 0) {
  $alerts.Add("STALE_IN_PROGRESS=$staleInProgress (threshold > $StaleMinutes min)")
}

# 2. Cek konsistensi ledger REFUNDED
$ledgerBadRaw = (@"
SELECT COUNT(*)
FROM (
  SELECT o.id
  FROM nadira_pos.orders o
  LEFT JOIN nadira_ledger.ledger_entries le ON le.order_id = o.id
  WHERE o.status = 'REFUNDED'
  GROUP BY o.id
  HAVING COUNT(le.id) FILTER (WHERE le.source_type = 'POS_ORDER' AND le.voided_at IS NULL) > 0
) t;
"@ | & psql -h $PgHost -p $PgPort -U $PgUser -d $PgDatabase -t -A -v ON_ERROR_STOP=1).Trim()
$refundedWithActiveLedger = [int64]$ledgerBadRaw
if ($refundedWithActiveLedger -gt 0) {
  $alerts.Add("REFUNDED_WITH_ACTIVE_LEDGER=$refundedWithActiveLedger")
}

# 3. Cek deadlocks & lock wait aktif
$dbMetricRaw = (@"
SELECT deadlocks,
       (SELECT COUNT(*) FROM pg_stat_activity
        WHERE datname = '$PgDatabase' AND pid <> pg_backend_pid() AND wait_event_type = 'Lock')
FROM pg_stat_database
WHERE datname = '$PgDatabase';
"@ | & psql -h $PgHost -p $PgPort -U $PgUser -d $PgDatabase -t -A -v ON_ERROR_STOP=1).Trim()
$parts = $dbMetricRaw -split '\|'
$deadlocks = [int64]$parts[0]
$lockWaits = [int64]$parts[1]
if ($deadlocks -gt 0) {
  $alerts.Add("DEADLOCKS=$deadlocks")
}
if ($lockWaits -gt 0) {
  $alerts.Add("LOCK_WAITS=$lockWaits")
}

# 4. Cek freshness backup terbaru
$latestDump = $null
$backupAgeHours = $null
if (Test-Path -LiteralPath $BackupDir) {
  $latestDump = Get-ChildItem -LiteralPath $BackupDir -Filter "${PgDatabase}_*.dump" -File |
    Sort-Object LastWriteTime -Descending |
    Select-Object -First 1
}
if (-not $latestDump) {
  $alerts.Add("BACKUP_MISSING in $BackupDir")
} else {
  $backupAgeHours = [Math]::Round(((Get-Date) - $latestDump.LastWriteTime).TotalHours, 2)
  if ($backupAgeHours -gt $MaxBackupAgeHours) {
    $alerts.Add("BACKUP_STALE age_hours=$backupAgeHours (max=$MaxBackupAgeHours)")
  }
}

# 5. Cek ruang kosong drive D:
$driveD = Get-PSDrive -Name 'D' -ErrorAction SilentlyContinue
$freeGb = if ($driveD) { [Math]::Round($driveD.Free / 1GB, 2) } else { $null }
if ($null -ne $freeGb -and $freeGb -lt $MinFreeDiskGb) {
  $alerts.Add("LOW_DISK_D free_gb=$freeGb (min=$MinFreeDiskGb)")
}

$status = if ($alerts.Count -eq 0) { 'OK' } else { 'ALERT' }
$report = [PSCustomObject]@{
  checked_at                   = (Get-Date).ToString('o')
  database                     = $PgDatabase
  status                       = $status
  stale_in_progress            = $staleInProgress
  refunded_with_active_ledger  = $refundedWithActiveLedger
  deadlocks                    = $deadlocks
  lock_waits                   = $lockWaits
  latest_backup                = if ($latestDump) { $latestDump.Name } else { $null }
  backup_age_hours             = $backupAgeHours
  disk_d_free_gb               = $freeGb
  alerts                       = $alerts.ToArray()
}

if (Test-Path -LiteralPath $BackupDir) {
  $jsonPath = Join-Path $BackupDir 'health-latest.json'
  $jsonText = ($report | ConvertTo-Json -Depth 4)
  [System.IO.File]::WriteAllText($jsonPath, ($jsonText -replace "`r?`n", "`r`n"), [System.Text.UTF8Encoding]::new($false))
}

$report | Format-List

if ($alerts.Count -gt 0 -and -not [string]::IsNullOrWhiteSpace($WebhookUrl)) {
  $payload = @{ text = "[NadiraCafe][Oultra29] $status : " + ($alerts -join '; ') } | ConvertTo-Json
  Invoke-RestMethod -Method Post -Uri $WebhookUrl -ContentType 'application/json' -Body $payload -TimeoutSec 10 | Out-Null
}

if ($alerts.Count -gt 0) {
  exit 1
}
exit 0