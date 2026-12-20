// [Oultra29] Helper pemetaan label domain & deskripsi seed tanpa mengubah nilai kanonis/backend
const CATEGORY_MAP: Record<string, string> = {
  'Penjualan POS': 'POS Sales',
  'Belanja Bahan': 'Ingredients & Supplies',
  'Operasional': 'Operations',
  'Refund / Retur': 'Refund / Return',
}

const CHANNEL_MAP: Record<string, string> = {
  'Tunai': 'Cash',
  'Kas Kecil': 'Petty Cash',
  'Transfer': 'Bank Transfer',
  'QRIS': 'QRIS',
  'EDC': 'EDC',
  'POS Refund': 'POS Refund',
}

const DESCRIPTION_MAP: Record<string, string> = {
  'Biji kopi house blend & susu': 'House blend coffee beans & milk',
  'Kemasan take-away & gas dapur': 'Take-away packaging & kitchen gas',
  'Koreksi item pesanan #ORD-108': 'Order item correction #ORD-108',
  'Meja T-04 · Dine-in': 'Table T-04 · Dine-in',
  'Meja T-11 · Resto & Pastry': 'Table T-11 · Resto & Pastry',
  'Meja T-02 · Sarapan & Kopi': 'Table T-02 · Breakfast & Coffee',
  'Minta area dekat jendela': 'Requesting seat near window',
}

const STATUS_MAP: Record<string, string> = {
  'Menunggu': 'Pending',
  'Dikonfirmasi': 'Confirmed',
  'Check-In': 'Checked-In',
  'Batal': 'Cancelled',
}

export function formatDomainCategory(value: string, locale: string): string {
  if (locale !== 'en') return value
  return CATEGORY_MAP[value] ?? value
}

export function formatDomainChannel(value: string, locale: string): string {
  if (locale !== 'en') return value
  return CHANNEL_MAP[value] ?? value
}

export function formatSeedDescription(value: string, locale: string): string {
  if (locale !== 'en') return value
  return DESCRIPTION_MAP[value] ?? value
}

export function formatReservationStatus(value: string, locale: string): string {
  if (locale !== 'en') return value
  return STATUS_MAP[value] ?? value
}