param(
    [string]$PgHost = 'localhost',
    [int]$PgPort = 5432,
    [string]$PgUser = 'postgres',
    [string]$DbName = 'nadira_db',
    [string]$MigrationsRoot = 'D:\Aplikasi\NadiraCafe\backend\src\db\migrations'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$psql = Get-Command psql -ErrorAction SilentlyContinue
if (-not $psql) {
    throw "Perintah 'psql' tidak ditemukan di PATH."
}

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Save-SqlMigration {
    param(
        [Parameter(Mandatory = $true)][string]$RelativePath,
        [Parameter(Mandatory = $true)][string]$Sql
    )
    $fullPath = Join-Path $MigrationsRoot $RelativePath
    $dir = Split-Path -Parent $fullPath
    if (-not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    $normalized = ($Sql -replace "`r?`n", "`r`n")
    [System.IO.File]::WriteAllText($fullPath, $normalized, $utf8NoBom)
    return $fullPath
}

$migrations = [ordered]@{
    'nadira_core/001_schemas_and_core.sql' = @"
CREATE SCHEMA IF NOT EXISTS nadira_core;
CREATE SCHEMA IF NOT EXISTS nadira_menu;
CREATE SCHEMA IF NOT EXISTS nadira_pos;
CREATE SCHEMA IF NOT EXISTS nadira_ledger;

CREATE TABLE IF NOT EXISTS nadira_core.users (
  id         UUID PRIMARY KEY,
  full_name  TEXT NOT NULL,
  username   TEXT UNIQUE NOT NULL,
  role       TEXT NOT NULL CHECK (role IN ('WAITER', 'BARISTA', 'CHEF', 'CASHIER', 'OWNER')),
  station    TEXT CHECK (station IN ('BAR', 'KITCHEN', 'ALL')),
  pin_hash   TEXT,
  is_active  BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS nadira_core.shifts (
  id            UUID PRIMARY KEY,
  cashier_id    UUID NOT NULL REFERENCES nadira_core.users(id),
  opened_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  closed_at     TIMESTAMPTZ,
  opening_cash  BIGINT NOT NULL DEFAULT 0,
  closing_cash  BIGINT,
  cash_variance BIGINT,
  status        TEXT NOT NULL CHECK (status IN ('OPEN', 'CLOSED'))
);

CREATE TABLE IF NOT EXISTS nadira_core.event_sessions (
  id               UUID PRIMARY KEY,
  name             TEXT NOT NULL,
  starts_at        TIMESTAMPTZ NOT NULL,
  ends_at          TIMESTAMPTZ,
  max_extra_tables INT NOT NULL DEFAULT 20,
  status           TEXT NOT NULL CHECK (status IN ('DRAFT', 'ACTIVE', 'CLOSED'))
);

CREATE TABLE IF NOT EXISTS nadira_core.cafe_tables (
  id               UUID PRIMARY KEY,
  table_code       TEXT NOT NULL,
  zone_name        TEXT NOT NULL,
  capacity         INT NOT NULL DEFAULT 4,
  table_kind       TEXT NOT NULL CHECK (table_kind IN ('PERMANENT', 'EXTRA')),
  event_session_id UUID REFERENCES nadira_core.event_sessions(id),
  status           TEXT NOT NULL CHECK (status IN ('AVAILABLE', 'OCCUPIED', 'RESERVED', 'MERGED', 'RETIRED')),
  created_by       UUID NOT NULL REFERENCES nadira_core.users(id),
  created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (table_code, event_session_id)
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_nadira_permanent_table_code
  ON nadira_core.cafe_tables (table_code)
  WHERE table_kind = 'PERMANENT' AND event_session_id IS NULL;

CREATE TABLE IF NOT EXISTS nadira_core.reservations (
  id            UUID PRIMARY KEY,
  guest_name    TEXT NOT NULL,
  guest_count   INT NOT NULL CHECK (guest_count > 0),
  reserved_at   TIMESTAMPTZ NOT NULL,
  grace_minutes INT NOT NULL DEFAULT 15,
  status        TEXT NOT NULL CHECK (status IN ('RESERVED', 'CHECKED_IN', 'NO_SHOW', 'CANCELLED', 'COMPLETED')),
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS nadira_core.audit_logs (
  id          BIGSERIAL PRIMARY KEY,
  actor_id    UUID REFERENCES nadira_core.users(id),
  approved_by UUID REFERENCES nadira_core.users(id),
  action      TEXT NOT NULL,
  entity_type TEXT NOT NULL,
  entity_id   TEXT NOT NULL,
  meta_json   JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
"@
    'nadira_menu/001_menu_and_modifiers.sql' = @"
CREATE TABLE IF NOT EXISTS nadira_menu.menu_items (
  id           UUID PRIMARY KEY,
  sku          TEXT UNIQUE NOT NULL,
  name         TEXT NOT NULL,
  category     TEXT NOT NULL,
  station      TEXT NOT NULL CHECK (station IN ('BAR', 'KITCHEN')),
  price_cents  BIGINT NOT NULL CHECK (price_cents >= 0),
  is_available BOOLEAN NOT NULL DEFAULT TRUE,
  updated_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS nadira_menu.modifiers (
  id            UUID PRIMARY KEY,
  code          TEXT UNIQUE NOT NULL,
  name          TEXT NOT NULL,
  modifier_type TEXT NOT NULL CHECK (modifier_type IN ('PAID_ADDON', 'ADJUSTMENT', 'CUSTOM_NOTE')),
  price_delta   BIGINT NOT NULL DEFAULT 0,
  station_hint  TEXT CHECK (station_hint IN ('BAR', 'KITCHEN', 'ALL')),
  is_available  BOOLEAN NOT NULL DEFAULT TRUE
);
"@
    'nadira_pos/001_orders_tickets_cancels.sql' = @"
CREATE TABLE IF NOT EXISTS nadira_pos.orders (
  id               UUID PRIMARY KEY,
  order_no         TEXT UNIQUE NOT NULL,
  idempotency_key  TEXT UNIQUE NOT NULL,
  order_type       TEXT NOT NULL CHECK (order_type IN ('DINE_IN', 'TAKEAWAY', 'EVENT')),
  reservation_id   UUID REFERENCES nadira_core.reservations(id),
  event_session_id UUID REFERENCES nadira_core.event_sessions(id),
  status           TEXT NOT NULL CHECK (status IN ('OPEN', 'IN_PROGRESS', 'READY_TO_SERVE', 'PAID', 'CANCELLED')),
  subtotal_cents   BIGINT NOT NULL DEFAULT 0,
  created_by       UUID NOT NULL REFERENCES nadira_core.users(id),
  created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS nadira_pos.order_tables (
  order_id   UUID NOT NULL REFERENCES nadira_pos.orders(id) ON DELETE CASCADE,
  table_id   UUID NOT NULL REFERENCES nadira_core.cafe_tables(id),
  is_primary BOOLEAN NOT NULL DEFAULT FALSE,
  PRIMARY KEY (order_id, table_id)
);

CREATE TABLE IF NOT EXISTS nadira_pos.order_items (
  id           UUID PRIMARY KEY,
  order_id     UUID NOT NULL REFERENCES nadira_pos.orders(id) ON DELETE CASCADE,
  menu_item_id UUID NOT NULL REFERENCES nadira_menu.menu_items(id),
  station      TEXT NOT NULL CHECK (station IN ('BAR', 'KITCHEN')),
  qty          INT NOT NULL CHECK (qty > 0),
  unit_price   BIGINT NOT NULL CHECK (unit_price >= 0),
  status       TEXT NOT NULL CHECK (status IN ('QUEUED', 'PREPARING', 'READY', 'SERVED', 'CANCELLED'))
);

CREATE TABLE IF NOT EXISTS nadira_pos.order_item_modifiers (
  id            UUID PRIMARY KEY,
  order_item_id UUID NOT NULL REFERENCES nadira_pos.order_items(id) ON DELETE CASCADE,
  modifier_id   UUID REFERENCES nadira_menu.modifiers(id),
  modifier_name TEXT NOT NULL,
  modifier_type TEXT NOT NULL CHECK (modifier_type IN ('PAID_ADDON', 'ADJUSTMENT', 'CUSTOM_NOTE')),
  price_delta   BIGINT NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS nadira_pos.order_tickets (
  id         UUID PRIMARY KEY,
  order_id   UUID NOT NULL REFERENCES nadira_pos.orders(id) ON DELETE CASCADE,
  station    TEXT NOT NULL CHECK (station IN ('BAR', 'KITCHEN')),
  status     TEXT NOT NULL CHECK (status IN ('QUEUED', 'PREPARING', 'READY', 'SERVED', 'CANCELLED')),
  handled_by UUID REFERENCES nadira_core.users(id),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS nadira_pos.order_cancellations (
  id            UUID PRIMARY KEY,
  order_id      UUID NOT NULL REFERENCES nadira_pos.orders(id),
  order_item_id UUID REFERENCES nadira_pos.order_items(id),
  stage         TEXT NOT NULL CHECK (stage IN ('QUEUED', 'IN_PROGRESS', 'PAID_REFUND')),
  reason_code   TEXT NOT NULL,
  note          TEXT,
  requested_by  UUID NOT NULL REFERENCES nadira_core.users(id),
  approved_by   UUID REFERENCES nadira_core.users(id),
  created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS nadira_pos.payments (
  id           UUID PRIMARY KEY,
  order_id     UUID NOT NULL REFERENCES nadira_pos.orders(id),
  shift_id     UUID NOT NULL REFERENCES nadira_core.shifts(id),
  method       TEXT NOT NULL CHECK (method IN ('CASH', 'QRIS', 'EDC', 'TRANSFER')),
  amount_cents BIGINT NOT NULL CHECK (amount_cents > 0),
  paid_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
"@
    'nadira_ledger/001_ledger_and_rollups.sql' = @"
CREATE TABLE IF NOT EXISTS nadira_ledger.ledger_entries (
  id               UUID PRIMARY KEY,
  entry_date       DATE NOT NULL,
  occurred_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  direction        TEXT NOT NULL CHECK (direction IN ('INCOME', 'EXPENSE')),
  source_type      TEXT NOT NULL CHECK (source_type IN ('POS_ORDER', 'REFUND', 'RESTOCK', 'EVENT_FEE', 'MANUAL_OWNER')),
  category         TEXT NOT NULL,
  amount_cents     BIGINT NOT NULL CHECK (amount_cents > 0),
  payment_method   TEXT CHECK (payment_method IN ('CASH', 'QRIS', 'EDC', 'TRANSFER')),
  shift_id         UUID REFERENCES nadira_core.shifts(id),
  order_id         UUID REFERENCES nadira_pos.orders(id),
  event_session_id UUID REFERENCES nadira_core.event_sessions(id),
  note             TEXT,
  receipt_url      TEXT,
  created_by       UUID NOT NULL REFERENCES nadira_core.users(id),
  voided_at        TIMESTAMPTZ,
  void_reason      TEXT
);

CREATE INDEX IF NOT EXISTS idx_nadira_ledger_date_dir
  ON nadira_ledger.ledger_entries (entry_date, direction)
  WHERE voided_at IS NULL;

CREATE MATERIALIZED VIEW IF NOT EXISTS nadira_ledger.ledger_daily_rollups AS
SELECT
  entry_date,
  COALESCE(SUM(CASE WHEN direction = 'INCOME'  THEN amount_cents ELSE 0 END), 0) AS income_cents,
  COALESCE(SUM(CASE WHEN direction = 'EXPENSE' THEN amount_cents ELSE 0 END), 0) AS expense_cents,
  COALESCE(SUM(CASE WHEN direction = 'INCOME'  THEN amount_cents ELSE -amount_cents END), 0) AS net_profit_cents
FROM nadira_ledger.ledger_entries
WHERE voided_at IS NULL
GROUP BY entry_date;

CREATE UNIQUE INDEX IF NOT EXISTS uq_nadira_ledger_daily_rollups_date
  ON nadira_ledger.ledger_daily_rollups (entry_date);
"@
}

$rawDbExists = & psql -h $PgHost -p $PgPort -U $PgUser -d postgres -tAc "SELECT 1 FROM pg_database WHERE datname = '$DbName';" 2>&1
if ($LASTEXITCODE -ne 0) {
    throw "Gagal konek ke PostgreSQL ($PgHost`:$PgPort, user=$PgUser): $($rawDbExists -join [Environment]::NewLine)"
}

$dbExists = (($rawDbExists | Out-String)).Trim()
if ($dbExists -ne '1') {
    & psql -h $PgHost -p $PgPort -U $PgUser -d postgres -v ON_ERROR_STOP=1 -c "CREATE DATABASE $DbName;"
    if ($LASTEXITCODE -ne 0) {
        throw "Gagal membuat database '$DbName'."
    }
}

foreach ($entry in $migrations.GetEnumerator()) {
    $sqlFile = Save-SqlMigration -RelativePath $entry.Key -Sql $entry.Value
    Write-Host "Menjalankan: $($entry.Key)" -ForegroundColor Cyan
    & psql -h $PgHost -p $PgPort -U $PgUser -d $DbName -v ON_ERROR_STOP=1 -f $sqlFile
    if ($LASTEXITCODE -ne 0) {
        throw "Migrasi gagal pada: $($entry.Key)"
    }
}

Write-Host "Migrasi $DbName selesai." -ForegroundColor Green