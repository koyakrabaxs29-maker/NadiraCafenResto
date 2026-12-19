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