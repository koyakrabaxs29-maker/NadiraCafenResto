BEGIN;
SET LOCAL lock_timeout = '3s';
SET LOCAL statement_timeout = '8s';

WITH params AS (
    SELECT
        :'idempotency_key'::text                                        AS idempotency_key,
        :'created_by'::uuid                                             AS created_by,
        COALESCE(NULLIF(:'order_type', ''), 'DINE_IN')::text            AS order_type,
        string_to_array(:'table_ids_csv', ',')::uuid[]                  AS table_ids,
        :'items_json'::jsonb                                            AS items
),
locked_tables AS (
    SELECT t_id, pg_advisory_xact_lock(hashtext(t_id::text))
    FROM (
        SELECT DISTINCT UNNEST(table_ids) AS t_id
        FROM params
    ) u
    ORDER BY t_id
),
ins_order AS (
    INSERT INTO nadira_pos.orders (
        id,
        order_no,
        idempotency_key,
        order_type,
        status,
        subtotal_cents,
        created_by
    )
    SELECT
        gen_random_uuid(),
        'ORD-' || TO_CHAR(now(), 'YYYYMMDD-HH24MISS') || '-' || SUBSTRING(md5(p.idempotency_key) FROM 1 FOR 6),
        p.idempotency_key,
        p.order_type,
        'IN_PROGRESS',
        0,
        p.created_by
    FROM params p
    ON CONFLICT (idempotency_key) DO NOTHING
    RETURNING id, order_no, status
),
active_order AS (
    SELECT id, order_no, status FROM ins_order
    UNION ALL
    SELECT o.id, o.order_no, o.status
    FROM nadira_pos.orders o
    JOIN params p ON p.idempotency_key = o.idempotency_key
    WHERE NOT EXISTS (SELECT 1 FROM ins_order)
),
ins_tables AS (
    INSERT INTO nadira_pos.order_tables (order_id, table_id, is_primary)
    SELECT
        ao.id,
        lt.t_id,
        (lt.t_id = (SELECT table_ids[1] FROM params))
    FROM active_order ao
    CROSS JOIN locked_tables lt
    ON CONFLICT (order_id, table_id) DO NOTHING
    RETURNING table_id
),
parsed_items AS (
    SELECT
        (elem->>'menu_item_id')::uuid       AS menu_item_id,
        UPPER(TRIM(elem->>'station'))        AS station,
        (elem->>'qty')::integer             AS qty,
        (elem->>'unit_price_cents')::bigint AS unit_price
    FROM params p
    CROSS JOIN LATERAL jsonb_array_elements(p.items) AS elem
),
ins_tickets AS (
    INSERT INTO nadira_pos.kitchen_tickets (order_id, station, status)
    SELECT DISTINCT
        ao.id,
        pi.station,
        'QUEUED'
    FROM active_order ao
    JOIN parsed_items pi ON pi.station IN ('BAR', 'KITCHEN')
    ON CONFLICT (order_id, station) DO NOTHING
    RETURNING id, order_id, station
),
all_tickets AS (
    SELECT id, order_id, station FROM ins_tickets
    UNION ALL
    SELECT kt.id, kt.order_id, kt.station
    FROM nadira_pos.kitchen_tickets kt
    JOIN active_order ao ON ao.id = kt.order_id
    WHERE NOT EXISTS (SELECT 1 FROM ins_tickets)
),
ins_items AS (
    INSERT INTO nadira_pos.order_items (
        id,
        order_id,
        ticket_id,
        menu_item_id,
        station,
        qty,
        unit_price,
        status
    )
    SELECT
        gen_random_uuid(),
        ao.id,
        at.id,
        pi.menu_item_id,
        pi.station,
        pi.qty,
        pi.unit_price,
        'QUEUED'
    FROM active_order ao
    JOIN parsed_items pi ON true
    JOIN all_tickets at ON at.order_id = ao.id AND at.station = pi.station
    ON CONFLICT (order_id, menu_item_id, station) DO NOTHING
    RETURNING order_id
)
SELECT id FROM ins_order;

UPDATE nadira_pos.orders o
SET subtotal_cents = COALESCE((
    SELECT SUM(oi.qty::bigint * oi.unit_price)
    FROM nadira_pos.order_items oi
    WHERE oi.order_id = o.id
), 0)
WHERE o.idempotency_key = :'idempotency_key'::text;

SELECT
    o.id                AS order_id,
    o.order_no,
    o.status,
    o.subtotal_cents,
    (SELECT COUNT(*) FROM nadira_pos.order_tables ot WHERE ot.order_id = o.id AND ot.released_at IS NULL) AS merged_table_count,
    (SELECT COUNT(*) FROM nadira_pos.kitchen_tickets kt WHERE kt.order_id = o.id)                          AS ticket_count
FROM nadira_pos.orders o
WHERE o.idempotency_key = :'idempotency_key'::text;

COMMIT;
