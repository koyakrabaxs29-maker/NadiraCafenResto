// [Oultra29] Kamus peran & navigasi RBAC Nadira Cafe
export type RoleCode = 'owner' | 'waiter' | 'barista' | 'chef' | 'cashier' | 'developer'
export type LegacyRoleInput = RoleCode | 'bar' | 'kitchen' | 'kasir'

export type AppViewId =
  | 'owner-overview'
  | 'owner-ledger'
  | 'owner-menu'
  | 'owner-staff'
  | 'owner-refund-audit'
  | 'reservations'
  | 'pos-refund'
  | 'tables-floor'
  | 'bar-queue'
  | 'kitchen-queue'
  | 'dev-diagnostics'
  | 'ops-thresholds'

export interface RoleNavItem {
  id: AppViewId
  label: string
}

export interface RoleMeta {
  code: RoleCode
  label: string
  isOperationalShift: boolean
  defaultView: AppViewId
  items: RoleNavItem[]
}

export function normalizeRole(input?: string | null): RoleCode {
  switch ((input ?? '').toLowerCase().trim()) {
    case 'owner':
      return 'owner'
    case 'waiter':
      return 'waiter'
    case 'barista':
    case 'bar':
      return 'barista'
    case 'chef':
    case 'kitchen':
      return 'chef'
    case 'cashier':
    case 'kasir':
      return 'cashier'
    case 'developer':
      return 'developer'
    default:
      return 'cashier'
  }
}

export const ROLE_NAV: Record<RoleCode, RoleMeta> = {
  owner: {
    code: 'owner',
    label: 'Owner',
    isOperationalShift: true,
    defaultView: 'owner-overview',
    items: [
      { id: 'reservations', label: 'Reservasi' },
      { id: 'owner-overview', label: 'Ringkasan Owner' },
      { id: 'owner-ledger', label: 'Pembukuan' },
      { id: 'owner-menu', label: 'Manajemen Menu' },
      { id: 'owner-staff', label: 'Manajemen Staf' },
      { id: 'reservations', label: 'Reservasi' },
      { id: 'owner-refund-audit', label: 'Audit Refund' },
      { id: 'tables-floor', label: 'Denah Meja' },
      { id: 'bar-queue', label: 'Antrean Barista' },
      { id: 'kitchen-queue', label: 'Antrean Chef' },
    ],
  },
  waiter: {
    code: 'waiter',
    label: 'Waiter',
    isOperationalShift: true,
    defaultView: 'tables-floor',
    items: [
      { id: 'reservations', label: 'Reservasi' },{ id: 'tables-floor', label: 'Denah Meja' }],
  },
  barista: {
    code: 'barista',
    label: 'Barista',
    isOperationalShift: true,
    defaultView: 'bar-queue',
    items: [{ id: 'bar-queue', label: 'Antrean Barista' }],
  },
  chef: {
    code: 'chef',
    label: 'Chef',
    isOperationalShift: true,
    defaultView: 'kitchen-queue',
    items: [{ id: 'kitchen-queue', label: 'Antrean Chef' }],
  },
  cashier: {
    code: 'cashier',
    label: 'Cashier',
    isOperationalShift: true,
    defaultView: 'pos-refund',
    items: [
      { id: 'pos-refund', label: 'Kasir & Refund' },
      { id: 'tables-floor', label: 'Denah Meja' },
      { id: 'owner-ledger', label: 'Ledger Shift' },
    ],
  },
  developer: {
    code: 'developer',
    label: 'Developer (Break-Glass)',
    isOperationalShift: false,
    defaultView: 'dev-diagnostics',
    items: [
      { id: 'dev-diagnostics', label: 'Diagnostik & RBAC' },
      { id: 'ops-thresholds', label: 'Ambang Batas Ops' },
      { id: 'owner-refund-audit', label: 'Audit Refund' },
    ],
  },
}

export function getSelectableRoles(options?: {
  isProduction?: boolean
  devToolsEnabled?: boolean
  breakGlassActive?: boolean
}): RoleMeta[] {
  const isProd = Boolean(options?.isProduction)
  const devTools = Boolean(options?.devToolsEnabled)
  const breakGlass = Boolean(options?.breakGlassActive)

  return Object.values(ROLE_NAV).filter((meta) => {
    if (meta.code !== 'developer') return true
    if (!isProd) return devTools || breakGlass
    return breakGlass
  })
}