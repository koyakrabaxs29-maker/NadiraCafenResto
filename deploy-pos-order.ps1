param(
    [string]$PgHost = 'localhost',
    [int]$PgPort = 5432,
    [string]$PgUser = 'postgres',
    [string]$DbName = 'nadira_db',
    [switch]$RunSampleOrder,
    [string]$IdempotencyKey = 'idem-pos-20261219-001',
    [string]$CreatedBy = '11111111-1111-4111-8111-000000000001',
    [string]$OrderType = 'DINE_IN',
    [string]$TableIdsCsv = '22222222-2222-4222-8222-000000000001,22222222-2222-4222-8222-000000000002',
    [string]$ItemsJson = '[{"menu_item_id":"33333333-3333-4333-8333-000000000001","station":"BAR","qty":2,"unit_price_cents":2800000,"note":"Less ice"},{"menu_item_id":"33333333-3333-4333-8333-000000000002","station":"KITCHEN","qty":1,"unit_price_cents":4500000,"note":"Pedas sedang"}]'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$baseDir = 'D:\Aplikasi\NadiraCafe\backend\src\db\pos'
$ddlFile = Join-Path $baseDir '01_pos_order_ddl.sql'
$txFile  = Join-Path $baseDir '02_create_order_tx.sql'
$opsFile = Join-Path $baseDir '03_peak_hours_notes.txt'

& psql -h $PgHost -p "$PgPort" -U $PgUser -d $DbName -v 'ON_ERROR_STOP=1' -f $ddlFile
if ($LASTEXITCODE -ne 0) { throw "DDL nadira_pos gagal." }

if ($RunSampleOrder) {
    & psql -h $PgHost -p "$PgPort" -U $PgUser -d $DbName -v 'ON_ERROR_STOP=1' `
        -v "idempotency_key=$IdempotencyKey" `
        -v "created_by=$CreatedBy" `
        -v "order_type=$OrderType" `
        -v "table_ids_csv=$TableIdsCsv" `
        -v "items_json=$ItemsJson" `
        -f $txFile
    if ($LASTEXITCODE -ne 0) { throw "Transaksi order POS gagal." }
}

Write-Host "=== Catatan Operasional Peak Hours ===" -ForegroundColor Cyan
Get-Content -LiteralPath $opsFile
