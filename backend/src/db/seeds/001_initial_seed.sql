BEGIN;

-- 1. Akun staf 5 peran (pin_hash placeholder; ganti dengan hash Argon2/bcrypt produksi)
INSERT INTO nadira_core.users (id, full_name, username, role, station, pin_hash, is_active)
VALUES
  ('11111111-1111-4111-8111-000000000001', 'Owner Nadira',   'owner_nadira',   'OWNER',   'ALL',     'CHANGE_ME_PIN_HASH', TRUE),
  ('11111111-1111-4111-8111-000000000002', 'Cashier Utama',  'cashier_1',      'CASHIER', 'ALL',     'CHANGE_ME_PIN_HASH', TRUE),
  ('11111111-1111-4111-8111-000000000003', 'Waiter Lantai',  'waiter_1',       'WAITER',  'ALL',     'CHANGE_ME_PIN_HASH', TRUE),
  ('11111111-1111-4111-8111-000000000004', 'Barista Bar',    'barista_1',      'BARISTA', 'BAR',     'CHANGE_ME_PIN_HASH', TRUE),
  ('11111111-1111-4111-8111-000000000005', 'Chef Dapur',     'chef_1',         'CHEF',    'KITCHEN', 'CHANGE_ME_PIN_HASH', TRUE)
ON CONFLICT (username) DO NOTHING;

-- 2. 30 meja permanen (T-01 s.d. T-30) menggunakan UUID deterministik dari pgcrypto/md5
WITH owner_ref AS (
  SELECT id AS owner_id FROM nadira_core.users WHERE username = 'owner_nadira' LIMIT 1
),
seq AS (
  SELECT
    g AS num,
    'T-' || LPAD(g::text, 2, '0') AS table_code,
    CASE
      WHEN g <= 12 THEN 'Indoor'
      WHEN g <= 22 THEN 'Smoking'
      ELSE 'Teras Nobar'
    END AS zone_name,
    CASE
      WHEN g IN (6, 12, 18, 24, 30) THEN 6
      ELSE 4
    END AS capacity
  FROM generate_series(1, 30) AS g
)
INSERT INTO nadira_core.cafe_tables (
  id, table_code, zone_name, capacity, table_kind, event_session_id, status, created_by
)
SELECT
  (
    SUBSTRING(md5('nadira-perm-' || seq.table_code) FROM 1 FOR 8) || '-' ||
    SUBSTRING(md5('nadira-perm-' || seq.table_code) FROM 9 FOR 4) || '-' ||
    '4' || SUBSTRING(md5('nadira-perm-' || seq.table_code) FROM 14 FOR 3) || '-' ||
    '8' || SUBSTRING(md5('nadira-perm-' || seq.table_code) FROM 18 FOR 3) || '-' ||
    SUBSTRING(md5('nadira-perm-' || seq.table_code) FROM 21 FOR 12)
  )::uuid,
  seq.table_code,
  seq.zone_name,
  seq.capacity,
  'PERMANENT',
  NULL,
  'AVAILABLE',
  owner_ref.owner_id
FROM seq
CROSS JOIN owner_ref
WHERE NOT EXISTS (
  SELECT 1
  FROM nadira_core.cafe_tables ct
  WHERE ct.table_code = seq.table_code
    AND ct.table_kind = 'PERMANENT'
    AND ct.event_session_id IS NULL
);

-- 3. Menu awal (BAR & KITCHEN)
INSERT INTO nadira_menu.menu_items (id, sku, name, category, station, price_cents, is_available)
VALUES
  ('22222222-2222-4222-8222-000000000001', 'BAR-ESP-01',  'Espresso',           'Coffee',    'BAR',     1800000, TRUE),
  ('22222222-2222-4222-8222-000000000002', 'BAR-LAT-01',  'Cafe Latte',         'Coffee',    'BAR',     2800000, TRUE),
  ('22222222-2222-4222-8222-000000000003', 'BAR-KSA-01',  'Kopi Susu Nadira',   'Signature', 'BAR',     2500000, TRUE),
  ('22222222-2222-4222-8222-000000000004', 'BAR-TEA-01',  'Lemon Tea',          'Non-Coffee','BAR',     1800000, TRUE),
  ('33333333-3333-4333-8333-000000000001', 'KIT-NSG-01',  'Nasi Goreng Nadira', 'Main Dish', 'KITCHEN', 3200000, TRUE),
  ('33333333-3333-4333-8333-000000000002', 'KIT-MIE-01',  'Mie Goreng Spesial', 'Main Dish', 'KITCHEN', 2900000, TRUE),
  ('33333333-3333-4333-8333-000000000003', 'KIT-FMS-01',  'Kentang Goreng',     'Snack',     'KITCHEN', 2000000, TRUE)
ON CONFLICT (sku) DO NOTHING;

-- 4. Add-on telur, sambal, susu, adjustment rasa, & catatan bebas
INSERT INTO nadira_menu.modifiers (id, code, name, modifier_type, price_delta, station_hint, is_available)
VALUES
  ('44444444-4444-4444-8444-000000000001', 'ADD-EGG-DADAR',   'Tambah Telur Dadar',   'PAID_ADDON', 600000,  'KITCHEN', TRUE),
  ('44444444-4444-4444-8444-000000000002', 'ADD-EGG-CEPLOK',  'Tambah Telur Ceplok',  'PAID_ADDON', 600000,  'KITCHEN', TRUE),
  ('44444444-4444-4444-8444-000000000003', 'ADD-SAMBAL',      'Tambah Sambal',        'PAID_ADDON', 400000,  'KITCHEN', TRUE),
  ('44444444-4444-4444-8444-000000000004', 'ADD-MILK',        'Tambah Susu',          'PAID_ADDON', 500000,  'BAR',     TRUE),
  ('44444444-4444-4444-8444-000000000005', 'ADJ-EXTRA-SUGAR', 'Tambah Gula',          'ADJUSTMENT', 0,       'BAR',     TRUE),
  ('44444444-4444-4444-8444-000000000006', 'ADJ-NO-SUGAR',    'Tanpa Gula',           'ADJUSTMENT', 0,       'BAR',     TRUE),
  ('44444444-4444-4444-8444-000000000007', 'ADJ-NO-MILK',     'Tanpa Susu',           'ADJUSTMENT', 0,       'BAR',     TRUE),
  ('44444444-4444-4444-8444-000000000008', 'ADJ-EXTRA-SPICY', 'Tambah Pedas',         'ADJUSTMENT', 0,       'KITCHEN', TRUE),
  ('44444444-4444-4444-8444-000000000009', 'NOTE-CUSTOM',     'Catatan Khusus Tamu',  'CUSTOM_NOTE',0,       'ALL',     TRUE)
ON CONFLICT (code) DO NOTHING;

COMMIT;