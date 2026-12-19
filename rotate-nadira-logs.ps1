param(
  [string]$BackupDir = 'D:\Backups\NadiraCafe',
  [string]$AppDir    = 'D:\Aplikasi\NadiraCafe',
  [int]$MaxLogMB     = 5,
  [int]$KeepDays     = 14
)

Set-StrictMode -Version Latest; $ErrorActionPreference = 'Stop'

# [Oultra29] Rotasi health.log & log pengujian server NadiraCafe
$archiveDir = Join-Path $BackupDir 'logs-archive'
$encNoBom   = [System.Text.UTF8Encoding]::new($false)

function Invoke-RotateFile {
  param(
    [string]$FilePath,
    [string]$Prefix,
    [int]$ThresholdMB,
    [string]$ArchiveRoot
  )
  if (-not (Test-Path -LiteralPath $FilePath)) { return }
  $fi = Get-Item -LiteralPath $FilePath
  if ($fi.Length -ge ($ThresholdMB * 1MB)) {
    New-Item -ItemType Directory -Path $ArchiveRoot -Force | Out-Null
    $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
    $dest  = Join-Path $ArchiveRoot "${Prefix}_${stamp}.log"
    Move-Item -LiteralPath $FilePath -Destination $dest -Force
    [System.IO.File]::WriteAllText($FilePath, '', $encNoBom)
    Write-Host "Rotated $FilePath -> $dest"
  } else {
    Write-Host ("OK {0} ({1:N2} MB < {2} MB)" -f $FilePath, ($fi.Length / 1MB), $ThresholdMB)
  }
}

Invoke-RotateFile -FilePath (Join-Path $BackupDir 'health.log') -Prefix 'health' -ThresholdMB $MaxLogMB -ArchiveRoot $archiveDir
Invoke-RotateFile -FilePath (Join-Path $AppDir 'server-test.out.log') -Prefix 'server-test-out' -ThresholdMB $MaxLogMB -ArchiveRoot $archiveDir
Invoke-RotateFile -FilePath (Join-Path $AppDir 'server-test.err.log') -Prefix 'server-test-err' -ThresholdMB $MaxLogMB -ArchiveRoot $archiveDir

if (Test-Path -LiteralPath $archiveDir) {
  Get-ChildItem -LiteralPath $archiveDir -Filter '*.log' |
    Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-$KeepDays) } |
    Remove-Item -Force
}