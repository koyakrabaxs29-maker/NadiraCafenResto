param(
    [string]$PgHost = 'localhost',
    [int]$PgPort = 5432,
    [string]$PgUser = 'postgres',
    [string]$DbName = 'nadira_db',
    [ValidateSet('DAY','WEEK','MONTH','YEAR')][string]$Granularity = 'DAY',
    [string]$StartDate = (Get-Date).AddDays(-30).ToString('yyyy-MM-dd'),
    [string]$EndDate = (Get-Date).ToString('yyyy-MM-dd'),
    [string]$Category = '',
    [string]$SourceType = '',
    [string]$PaymentMethod = '',
    [string]$QueriesDir = 'D:\Aplikasi\NadiraCafe\backend\src\db\queries',
    [string]$OutDir = 'D:\Aplikasi\NadiraCafe\reports'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (-not (Get-Command psql -ErrorAction SilentlyContinue)) {
    throw "psql tidak ditemukan di PATH."
}

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
New-Item -ItemType Directory -Path $OutDir -Force | Out-Null

function Save-CsvUtf8 {
    param([string]$Path, [string[]]$Lines)
    $parent = Split-Path -Parent $Path
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    $text = ($Lines -join "`r`n") + "`r`n"
    [System.IO.File]::WriteAllText($Path, $text, $utf8NoBom)
}

function Invoke-LedgerReport {
    param([string]$SqlPath, [string]$CsvPath, [string[]]$Vars)

    if (-not (Test-Path -LiteralPath $SqlPath)) {
        throw "File SQL tidak ditemukan: $SqlPath"
    }

    $baseArgs = @('-h', $PgHost, '-p', "$PgPort", '-U', $PgUser, '-d', $DbName, '-v', 'ON_ERROR_STOP=1')
    foreach ($v in $Vars) { $baseArgs += @('-v', $v) }

    & psql @baseArgs -P 'pager=off' -f $SqlPath
    if ($LASTEXITCODE -ne 0) { throw "Eksekusi psql gagal: $SqlPath" }

    $csvLines = & psql @baseArgs '--csv' -f $SqlPath
    if ($LASTEXITCODE -ne 0) { throw "Ekspor CSV gagal: $SqlPath" }

    Save-CsvUtf8 -Path $CsvPath -Lines $csvLines
}

$f1 = Join-Path $QueriesDir '01_period_report.sql'
$f2 = Join-Path $QueriesDir '02_kpi_summary.sql'
$f3 = Join-Path $QueriesDir '03_rollups_fast.sql'

& psql -h $PgHost -p "$PgPort" -U $PgUser -d $DbName -v 'ON_ERROR_STOP=1' -c 'REFRESH MATERIALIZED VIEW nadira_ledger.ledger_daily_rollups;'
if ($LASTEXITCODE -ne 0) { throw "REFRESH MATERIALIZED VIEW gagal." }

$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$vars = @(
    "start_date=$StartDate",
    "end_date=$EndDate",
    "granularity=$Granularity",
    "category=$Category",
    "source_type=$SourceType",
    "payment_method=$PaymentMethod"
)

Invoke-LedgerReport -SqlPath $f1 -CsvPath (Join-Path $OutDir "period_${Granularity}_$stamp.csv") -Vars $vars
Invoke-LedgerReport -SqlPath $f2 -CsvPath (Join-Path $OutDir "kpi_$stamp.csv") -Vars $vars
Invoke-LedgerReport -SqlPath $f3 -CsvPath (Join-Path $OutDir "rollups_$stamp.csv") -Vars @()

Write-Host "Selesai. CSV tersimpan di: $OutDir" -ForegroundColor Green