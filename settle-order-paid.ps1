[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$OrderId,

    [Parameter(Mandatory = $true)]
    [string]$SettledBy,

    [ValidateSet('CASH', 'QRIS', 'EDC', 'TRANSFER')]
    [string]$PaymentMethod = 'CASH',

    [string]$Category = 'POS_SALES',
    [string]$ReleaseReason = 'PAID_SETTLEMENT',
    [string]$DbHost = 'localhost',
    [int]$DbPort = 5432,
    [string]$DbName = 'nadira_db',
    [string]$DbUser = 'postgres'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# [Oultra29] Runner transaksi atomik settle order PAID + release meja + posting ledger
[void][Guid]::Parse($OrderId)
[void][Guid]::Parse($SettledBy)

$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$txFile     = Join-Path $scriptRoot 'backend\src\db\pos\05_settle_order_paid_tx.sql'
$idxSql     = "CREATE UNIQUE INDEX IF NOT EXISTS uq_nadira_ledger_pos_order_active ON nadira_ledger.ledger_entries (order_id) WHERE source_type = 'POS_ORDER' AND order_id IS NOT NULL AND voided_at IS NULL;"

if (-not (Test-Path -LiteralPath $txFile)) {
    throw "File transaksi SQL tidak ditemukan: $txFile"
}

& psql -h $DbHost -p $DbPort -U $DbUser -d $DbName -v ON_ERROR_STOP=1 -c $idxSql | Out-Null
if ($LASTEXITCODE -ne 0) {
    throw "Gagal memastikan partial unique index uq_nadira_ledger_pos_order_active."
}

$psqlArgs = @(
    '-h', $DbHost,
    '-p', $DbPort.ToString(),
    '-U', $DbUser,
    '-d', $DbName,
    '-v', 'ON_ERROR_STOP=1',
    '-v', "order_id=$OrderId",
    '-v', "settled_by=$SettledBy",
    '-v', "payment_method=$PaymentMethod",
    '-v', "category=$Category",
    '-v', "release_reason=$ReleaseReason",
    '-f', $txFile
)

& psql @psqlArgs
if ($LASTEXITCODE -ne 0) {
    throw "Transaksi settle order PAID gagal untuk order $OrderId."
}

$verifySql = "SELECT o.id AS order_id, o.status, (SELECT COUNT(*) FROM nadira_pos.order_tables ot WHERE ot.order_id = o.id AND ot.released_at IS NULL) AS remaining_active_tables, (SELECT COUNT(*) FROM nadira_ledger.ledger_entries le WHERE le.order_id = o.id AND le.source_type = 'POS_ORDER' AND le.voided_at IS NULL) AS active_ledger_entries FROM nadira_pos.orders o WHERE o.id = '$OrderId'::uuid;"

Write-Host "=== Verifikasi Post-Commit ===" -ForegroundColor Cyan
& psql -h $DbHost -p $DbPort -U $DbUser -d $DbName -v ON_ERROR_STOP=1 -c $verifySql
