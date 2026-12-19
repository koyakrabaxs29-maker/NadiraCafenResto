-- [Oultra29] Pembersihan bertahap baris expired pada nadira_pos.idempotency_keys
BEGIN;
SET LOCAL lock_timeout = '3s';
SET LOCAL statement_timeout = '10s';

WITH expired_batch AS (
  SELECT ctid
  FROM nadira_pos.idempotency_keys
  WHERE expires_at <= NOW()
  LIMIT :batch_size
),
deleted_rows AS (
  DELETE FROM nadira_pos.idempotency_keys k
  USING expired_batch b
  WHERE k.ctid = b.ctid
  RETURNING 1
)
SELECT
  COUNT(*) AS deleted_count,
  (SELECT COUNT(*) FROM nadira_pos.idempotency_keys WHERE expires_at <= NOW()) AS remaining_expired_count,
  (SELECT COUNT(*) FROM nadira_pos.idempotency_keys WHERE expires_at > NOW()) AS active_count
FROM deleted_rows;

COMMIT;
