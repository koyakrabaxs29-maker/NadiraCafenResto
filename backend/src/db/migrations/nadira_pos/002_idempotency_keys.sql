-- [Oultra29] Tabel idempotency_keys untuk multi-instance & restart-safe POS
CREATE SCHEMA IF NOT EXISTS nadira_pos;

CREATE TABLE IF NOT EXISTS nadira_pos.idempotency_keys (
  scope          TEXT        NOT NULL,
  idempotency_key TEXT       NOT NULL,
  target_id      UUID        NOT NULL,
  request_hash   TEXT        NOT NULL,
  status         TEXT        NOT NULL CHECK (status IN ('IN_PROGRESS', 'COMPLETED')),
  response_json  JSONB       NULL,
  created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  expires_at     TIMESTAMPTZ NOT NULL DEFAULT (NOW() + INTERVAL '24 hours'),
  PRIMARY KEY (scope, idempotency_key)
);

CREATE INDEX IF NOT EXISTS idx_nadira_pos_idem_expires
  ON nadira_pos.idempotency_keys (expires_at);

CREATE INDEX IF NOT EXISTS idx_nadira_pos_idem_target
  ON nadira_pos.idempotency_keys (scope, target_id);
