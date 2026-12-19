BEGIN;
SET LOCAL lock_timeout = '3s';
SET LOCAL statement_timeout = '8s';

WITH params AS (
    SELECT
        :'order_id'::uuid                                  AS order_id,
        NULLIF(TRIM(:'released_reason'), '')::text        AS released_reason
),
target_order AS (
    SELECT o.id, o.order_no, o.status
    FROM nadira_pos.orders o
    JOIN params p ON p.order_id = o.id
    FOR UPDATE OF o
),
locked_tables AS (
    SELECT ot.table_id, pg_advisory_xact_lock(hashtext(ot.table_id::text))
    FROM (
        SELECT DISTINCT ot2.table_id
        FROM nadira_pos.order_tables ot2
        JOIN target_order to_ord ON to_ord.id = ot2.order_id
        WHERE ot2.released_at IS NULL
        ORDER BY ot2.table_id
    ) ot
),
released_rows AS (
    UPDATE nadira_pos.order_tables ot
    SET released_at = now()
    FROM target_order to_ord
    WHERE ot.order_id = to_ord.id
      AND ot.released_at IS NULL
      AND to_ord.status IN ('PAID', 'CANCELLED')
    RETURNING ot.order_id, ot.table_id, ot.released_at
)
SELECT
    to_ord.id                                           AS order_id,
    to_ord.order_no,
    to_ord.status,
    COALESCE(p.released_reason, to_ord.status)          AS release_reason,
    (SELECT COUNT(*) FROM released_rows)                AS released_table_count,
    (SELECT COUNT(*) FROM nadira_pos.order_tables ot
     WHERE ot.order_id = to_ord.id
       AND ot.released_at IS NULL)                      AS remaining_active_tables
FROM target_order to_ord
CROSS JOIN params p;

COMMIT;
