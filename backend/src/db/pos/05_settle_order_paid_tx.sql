-- [Oultra29] Transaksi atomik: settle order PAID + rilis meja + posting ledger idempoten
BEGIN;
SET LOCAL lock_timeout = '3s';
SET LOCAL statement_timeout = '8s';

WITH params AS (
    SELECT
        :'order_id'::uuid                                                   AS order_id,
        :'settled_by'::uuid                                                 AS settled_by,
        UPPER(TRIM(:'payment_method'))::text                                AS payment_method,
        COALESCE(NULLIF(TRIM(:'category'), ''), 'POS_SALES')::text           AS category,
        NULLIF(TRIM(:'release_reason'), '')::text                           AS release_reason
),
check_method AS (
    SELECT
        CASE
            WHEN payment_method IN ('CASH', 'QRIS', 'EDC', 'TRANSFER') THEN payment_method
            ELSE NULL::text
        END AS valid_payment_method
    FROM params
),
locked_order AS (
    SELECT
        o.id,
        o.order_no,
        o.status,
        o.subtotal_cents,
        pg_advisory_xact_lock(hashtext('settle_order:' || o.id::text)) AS lock_ok
    FROM nadira_pos.orders o
    JOIN params p ON p.order_id = o.id
    FOR UPDATE OF o
),
settled_order AS (
    UPDATE nadira_pos.orders o
    SET status = 'PAID'
    FROM locked_order lo
    CROSS JOIN check_method cm
    WHERE o.id = lo.id
      AND cm.valid_payment_method IS NOT NULL
      AND lo.subtotal_cents > 0
      AND lo.status IN ('IN_PROGRESS', 'OPEN')
    RETURNING o.id, o.order_no, o.status, o.subtotal_cents
),
effective_order AS (
    SELECT id, order_no, status, subtotal_cents, TRUE AS transitioned_now
    FROM settled_order
    UNION ALL
    SELECT lo.id, lo.order_no, lo.status, lo.subtotal_cents, FALSE AS transitioned_now
    FROM locked_order lo
    WHERE NOT EXISTS (SELECT 1 FROM settled_order)
),
locked_tables AS (
    SELECT
        ot.table_id,
        pg_advisory_xact_lock(hashtext('table:' || ot.table_id::text)) AS t_lock
    FROM (
        SELECT DISTINCT ot2.table_id
        FROM nadira_pos.order_tables ot2
        JOIN effective_order eo ON eo.id = ot2.order_id
        WHERE ot2.released_at IS NULL
          AND eo.status = 'PAID'
        ORDER BY ot2.table_id
    ) ot
),
released_tables AS (
    UPDATE nadira_pos.order_tables ot
    SET released_at = now()
    FROM effective_order eo
    WHERE ot.order_id = eo.id
      AND ot.released_at IS NULL
      AND eo.status = 'PAID'
    RETURNING ot.order_id, ot.table_id
),
ins_ledger AS (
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
        eo.subtotal_cents,
        cm.valid_payment_method,
        eo.id,
        'Settlement order ' || eo.order_no,
        p.settled_by
    FROM effective_order eo
    CROSS JOIN params p
    CROSS JOIN check_method cm
    WHERE eo.status = 'PAID'
      AND eo.subtotal_cents > 0
      AND cm.valid_payment_method IS NOT NULL
      AND NOT EXISTS (
          SELECT 1
          FROM nadira_ledger.ledger_entries le
          WHERE le.source_type = 'POS_ORDER'
            AND le.order_id = eo.id
            AND le.voided_at IS NULL
      )
    ON CONFLICT (order_id)
        WHERE source_type = 'POS_ORDER'
          AND order_id IS NOT NULL
          AND voided_at IS NULL
    DO NOTHING
    RETURNING id
)
SELECT
    eo.id                                                                   AS order_id,
    eo.order_no,
    eo.status,
    eo.subtotal_cents,
    eo.transitioned_now,
    cm.valid_payment_method                                                 AS payment_method,
    COALESCE(p.release_reason, 'PAID_SETTLEMENT')                           AS release_reason,
    (SELECT COUNT(*) FROM released_tables)                                  AS released_table_count,
    (SELECT COUNT(*) FROM ins_ledger)                                       AS inserted_ledger_count
FROM effective_order eo
CROSS JOIN params p
CROSS JOIN check_method cm;

COMMIT;
