# [Oultra29] Backup terkompresi nadira_db (pg_dump -Fc + sha256 + retensi)
[CmdletBinding()]
param(
  [string]$PgHost = 'localhost',
  [int]$PgPort = 5432,
  [string]$PgUser = 'postgres',
  [string]$PgDatabase = 'nadira_db',
  [string]$BackupDir = 'D:\Backups\NadiraCafe',
  [int]$KeepDays = 14
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $BackupDir)) {
  New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null
}

$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$dumpPath = Join-Path $BackupDir "${PgDatabase}_${stamp}.dump"
$hashPath = "$dumpPath.sha256"

$env:PGCLIENTENCODING = 'UTF8'
& pg_dump -h $PgHost -p $PgPort -U $PgUser -d $PgDatabase `
  -Fc --compress=zstd --no-owner --no-privileges -f $dumpPath

if ($LASTEXITCODE -ne 0) {
  throw "pg_dump gagal dengan exit code $LASTEXITCODE"
}

$hash = (Get-FileHash -LiteralPath $dumpPath -Algorithm SHA256).Hash.ToLowerInvariant()
$hashLine = "$hash  $(Split-Path -Leaf $dumpPath)"
[System.IO.File]::WriteAllText($hashPath, ($hashLine + "`r`n"), [System.Text.UTF8Encoding]::new($false))

# Retensi file backup lama
$cutoff = (Get-Date).AddDays(-$KeepDays)
Get-ChildItem -LiteralPath $BackupDir -Filter "${PgDatabase}_*.dump*" -File |
  Where-Object { $_.LastWriteTime -lt $cutoff } |
  Remove-Item -Force

[PSCustomObject]@{
  dump_file  = $dumpPath
  size_bytes = (Get-Item -LiteralPath $dumpPath).Length
  sha256     = $hash
  keep_days  = $KeepDays
} | Format-List