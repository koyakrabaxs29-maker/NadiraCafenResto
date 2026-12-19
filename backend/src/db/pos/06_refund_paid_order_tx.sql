-- [Oultra29] Transaksi atomik refund order PAID & void entri ledger POS_ORDER
BEGIN;
SET LOCAL lock_timeout = '3s';
SET LOCAL statement_timeout = '8s';

WITH locked_order AS (
  SELECT
    o.id,
    o.order_no,
    o.status,
    o.subtotal_cents
  FROM nadira_pos.orders o
  WHERE o.id = :'order_id'::uuid
  FOR UPDATE
),
voided_ledger AS (
  UPDATE nadira_ledger.ledger_entries le
  SET voided_at = NOW()
  FROM locked_order lo
  WHERE le.order_id = lo.id
    AND le.source_type = 'POS_ORDER'
    AND le.voided_at IS NULL
    AND lo.status IN ('PAID', 'REFUNDED')
  RETURNING le.id
),
updated_order AS (
  UPDATE nadira_pos.orders o
  SET status = 'REFUNDED'
  FROM locked_order lo
  WHERE o.id = lo.id
    AND lo.status = 'PAID'
  RETURNING
    o.id AS order_id,
    o.order_no,
    o.status,
    o.subtotal_cents,
    TRUE AS transitioned_now
)
SELECT
  lo.id AS order_id,
  lo.order_no,
  COALESCE(uo.status, lo.status) AS status,
  lo.subtotal_cents,
  COALESCE(uo.transitioned_now, FALSE) AS transitioned_now,
  :'refund_reason' AS refund_reason,
  (SELECT COUNT(*) FROM voided_ledger) AS voided_ledger_count,
  (
    SELECT COUNT(*)
    FROM nadira_ledger.ledger_entries le
    WHERE le.order_id = lo.id
      AND le.source_type = 'POS_ORDER'
      AND le.voided_at IS NULL
  ) AS remaining_active_ledger_entries
FROM locked_order lo
LEFT JOIN updated_order uo ON uo.order_id = lo.id;

COMMIT;
