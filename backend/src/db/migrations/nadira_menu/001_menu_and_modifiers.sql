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