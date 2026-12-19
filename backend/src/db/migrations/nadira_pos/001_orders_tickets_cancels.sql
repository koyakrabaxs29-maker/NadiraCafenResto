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