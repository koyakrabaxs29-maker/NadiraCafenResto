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
-- [Oultra29] Menjamin maksimal 1 entri ledger POS_ORDER aktif per order_id
CREATE UNIQUE INDEX IF NOT EXISTS uq_nadira_ledger_pos_order_active
  ON nadira_ledger.ledger_entries (order_id)
  WHERE source_type = 'POS_ORDER'
    AND voided_at IS NULL
    AND order_id IS NOT NULL;
