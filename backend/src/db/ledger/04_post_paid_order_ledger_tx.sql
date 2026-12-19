-- [Oultra29] Posting idempoten order PAID ke nadira_ledger.ledger_entries
BEGIN;
SET LOCAL lock_timeout = '3s';
SET LOCAL statement_timeout = '8s';

WITH params AS (
    SELECT
        :'order_id'::uuid                                                   AS order_id,
        :'created_by'::uuid                                                 AS created_by,
        COALESCE(NULLIF(TRIM(:'category'), ''), 'POS_SALES')::text           AS category,
        NULLIF(UPPER(TRIM(:'payment_method')), '')::text                    AS payment_method
),
paid_order AS (
    SELECT
        o.id,
        o.order_no,
        o.status,
        o.subtotal_cents
    FROM nadira_pos.orders o
    JOIN params p ON p.order_id = o.id
    FOR UPDATE OF o
),
locked_order AS (
    SELECT
        po.*,
        pg_advisory_xact_lock(hashtext('ledger_pos_order:' || po.id::text))
    FROM paid_order po
    WHERE po.status = 'PAID'
      AND po.subtotal_cents > 0
),
ins_entry AS (
    INSERT INTO nadira_ledger.ledger_entries (
        id,
        entry_date,
        occurred_at,
        direction,
        source_type,
        category,
        amount_cents,
        payment_method,
        order_id,
        note,
        created_by
    )
    SELECT
        gen_random_uuid(),
        (now() AT TIME ZONE 'Asia/Jakarta')::date,
        now(),
        'INCOME',
        'POS_ORDER',
        p.category,
        lo.subtotal_cents,
        p.payment_method,
        lo.id,
        'Settlement order ' || lo.order_no,
        p.created_by
    FROM locked_order lo
    CROSS JOIN params p
    WHERE NOT EXISTS (
        SELECT 1
        FROM nadira_ledger.ledger_entries le
        WHERE le.source_type = 'POS_ORDER'
          AND le.order_id = lo.id
          AND le.voided_at IS NULL
    )
    ON CONFLICT (order_id)
        WHERE source_type = 'POS_ORDER'
          AND order_id IS NOT NULL
          AND voided_at IS NULL
    DO NOTHING
    RETURNING id, order_id, amount_cents
)
SELECT
    po.id                                                                   AS order_id,
    po.order_no,
    po.status,
    po.subtotal_cents,
    (SELECT COUNT(*) FROM ins_entry)                                      AS inserted_entries,
    (SELECT COUNT(*) FROM nadira_ledger.ledger_entries le
     WHERE le.source_type = 'POS_ORDER'
       AND le.order_id = po.id
       AND le.voided_at IS NULL)                                            AS active_ledger_entries
FROM paid_order po;

COMMIT;
