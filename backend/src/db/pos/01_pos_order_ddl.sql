BEGIN;

CREATE SCHEMA IF NOT EXISTS nadira_pos;

CREATE TABLE IF NOT EXISTS nadira_pos.orders (
    id                  uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    idempotency_key     text NOT NULL,
    primary_table_id    uuid NOT NULL,
    shift_id            uuid,
    status              text NOT NULL DEFAULT 'OPEN'
                        CHECK (status IN ('OPEN', 'SENT', 'PAID', 'VOID')),
    subtotal_cents      bigint NOT NULL DEFAULT 0 CHECK (subtotal_cents >= 0),
    created_by          uuid NOT NULL,
    created_at          timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT orders_idempotency_key_uq UNIQUE (idempotency_key)
);

CREATE TABLE IF NOT EXISTS nadira_pos.order_tables (
    order_id            uuid NOT NULL REFERENCES nadira_pos.orders(id) ON DELETE CASCADE,
    table_id            uuid NOT NULL,
    is_primary          boolean NOT NULL DEFAULT false,
    merged_at           timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (order_id, table_id)
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_order_tables_active_table
    ON nadira_pos.order_tables (table_id)
    WHERE released_at IS NULL;

CREATE TABLE IF NOT EXISTS nadira_pos.kitchen_tickets (
    id                  uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id            uuid NOT NULL REFERENCES nadira_pos.orders(id) ON DELETE CASCADE,
    station             text NOT NULL CHECK (station IN ('BAR', 'KITCHEN')),
    status              text NOT NULL DEFAULT 'QUEUED'
                        CHECK (status IN ('QUEUED', 'PREPARING', 'READY', 'SERVED')),
    created_at          timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT kitchen_tickets_order_station_uq UNIQUE (order_id, station)
);

CREATE TABLE IF NOT EXISTS nadira_pos.order_items (
    id                  uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id            uuid NOT NULL REFERENCES nadira_pos.orders(id) ON DELETE CASCADE,
    ticket_id           uuid NOT NULL REFERENCES nadira_pos.kitchen_tickets(id) ON DELETE CASCADE,
    menu_item_id        uuid NOT NULL,
    station             text NOT NULL CHECK (station IN ('BAR', 'KITCHEN')),
    qty                 integer NOT NULL CHECK (qty > 0),
    unit_price_cents    bigint NOT NULL CHECK (unit_price_cents >= 0),
    line_total_cents    bigint GENERATED ALWAYS AS (qty::bigint * unit_price_cents) STORED,
    note                text
);

COMMIT;
CREATE UNIQUE INDEX IF NOT EXISTS uq_order_items_idem_line
    ON nadira_pos.order_items (order_id, menu_item_id, station);
