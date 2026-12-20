// [Oultra29] Kontrak sesi login & break-glass pengembang (siap dihubungkan ke Fastify auth)
import { normalizeRole, type RoleCode } from '../config/roleNav'

export interface AuthSession {
  userId: string
  displayName: string
  role: RoleCode
  authMode: 'session' | 'dev-switcher' | 'break-glass'
  breakGlassReason?: string
  expiresAt?: string
}

export function buildAuthHeaders(session: AuthSession): Record<string, string> {
  const headers: Record<string, string> = {
    'x-user-role': normalizeRole(session.role),
    'x-actor-id': session.userId,
  }
  if (session.authMode === 'break-glass' && session.breakGlassReason) {
    headers['x-break-glass-reason'] = session.breakGlassReason
  }
  return headers
}

export async function loginWithCredentials(payload: {
  username: string
  password: string
  breakGlassReason?: string
}): Promise<AuthSession> {
  const res = await fetch('/api/auth/login', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    credentials: 'include',
    body: JSON.stringify(payload),
  })
  if (!res.ok) {
    throw new Error(`Login gagal (HTTP ${res.status})`)
  }
  const data = (await res.json()) as {
    userId: string
    displayName: string
    role: string
    authMode?: 'session' | 'break-glass'
    breakGlassReason?: string
    expiresAt?: string
  }
  return {
    userId: data.userId,
    displayName: data.displayName,
    role: normalizeRole(data.role),
    authMode: data.authMode ?? 'session',
    breakGlassReason: data.breakGlassReason,
    expiresAt: data.expiresAt,
  }
}