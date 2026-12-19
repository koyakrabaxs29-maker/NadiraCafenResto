-- [Oultra29] Izinkan status REFUNDED pada nadira_pos.orders
ALTER TABLE nadira_pos.orders
  DROP CONSTRAINT IF EXISTS orders_status_check;

ALTER TABLE nadira_pos.orders
  ADD CONSTRAINT orders_status_check
  CHECK (status = ANY (ARRAY[
    'OPEN'::text,
    'IN_PROGRESS'::text,
    'READY_TO_SERVE'::text,
    'PAID'::text,
    'CANCELLED'::text,
    'REFUNDED'::text
  ]));
