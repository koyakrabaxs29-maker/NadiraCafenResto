# [Oultra29] Runner PowerShell untuk 06_refund_paid_order_tx.sql
[CmdletBinding()]
param(
  [Parameter(Mandatory = $true)]
  [ValidatePattern('^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-5][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$')]
  [string]$OrderId,
  [Parameter(Mandatory = $true)]
  [ValidatePattern('^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-5][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$')]
  [string]$RefundedBy,
  [string]$RefundReason = 'CUSTOMER_REFUND',
  [string]$PgHost = 'localhost',
  [int]$PgPort = 5432,
  [string]$PgUser = 'postgres',
  [string]$PgDb = 'nadira_db'
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$sqlFile = 'D:\Aplikasi\NadiraCafe\backend\src\db\pos\06_refund_paid_order_tx.sql'
if (-not (Test-Path -LiteralPath $sqlFile -PathType Leaf)) { throw "[Oultra29] File SQL tidak ditemukan: $sqlFile" }
Write-Host "[Oultra29] Refund order $OrderId oleh $RefundedBy (reason=$RefundReason)..."
psql -h $PgHost -p $PgPort -U $PgUser -d $PgDb -v ON_ERROR_STOP=1 -v order_id="$OrderId" -v refund_reason="$RefundReason" -f $sqlFile
$verifySql = "SELECT o.id AS order_id, o.order_no, o.status, COUNT(*) FILTER (WHERE le.source_type = 'POS_ORDER' AND le.voided_at IS NULL) AS active_ledger_count, COUNT(*) FILTER (WHERE le.source_type = 'POS_ORDER' AND le.voided_at IS NOT NULL) AS voided_ledger_count FROM nadira_pos.orders o LEFT JOIN nadira_ledger.ledger_entries le ON le.order_id = o.id WHERE o.id = :'order_id'::uuid GROUP BY o.id, o.order_no, o.status;"
$verifySql | psql -h $PgHost -p $PgPort -U $PgUser -d $PgDb -v ON_ERROR_STOP=1 -v order_id="$OrderId"
