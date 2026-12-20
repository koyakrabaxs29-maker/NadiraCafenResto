// [Oultra29] Pemetaan label domain UI (kategori, kanal, status, filter) dengan fallback aman
import type { SupportedLocale } from './index'

const CATEGORY_EN: Record<string, string> = {
  'Penjualan POS': 'POS Sales',
  'Belanja Bahan': 'Ingredient Spend',
  'Operasional': 'Operations',
  'Refund / Retur': 'Refund / Return',
}

const CHANNEL_EN: Record<string, string> = {
  'Tunai': 'Cash',
  'Kas Kecil': 'Petty Cash',
  'Transfer': 'Bank Transfer',
  'QRIS': 'QRIS',
  'EDC': 'EDC',
  'POS Refund': 'POS Refund',
}

const STATUS_EN: Record<string, string> = {
  'Dikonfirmasi': 'Confirmed',
  'Menunggu': 'Pending',
  'Check-In': 'Checked In',
  'Batal': 'Cancelled',
  'Tersedia': 'Available',
}

export function translateDomainLabel(
  kind: 'category' | 'channel' | 'status',
  value: string | null | undefined,
  locale: string
): string {
  const raw = String(value ?? '').trim()
  if (!raw) return ''
  const loc = (locale === 'en' ? 'en' : 'id') as SupportedLocale
  if (loc === 'id') return raw
  if (kind === 'category') return CATEGORY_EN[raw] ?? raw
  if (kind === 'channel') return CHANNEL_EN[raw] ?? raw
  return STATUS_EN[raw] ?? raw
}