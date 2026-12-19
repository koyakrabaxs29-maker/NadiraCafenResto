// [Oultra29] Repository PostgreSQL untuk refund order & idempotency_keys (skema aktual)
import type { Pool, PoolClient } from 'pg';

export interface IdempotencyRecord {
  scope: string;
  idempotency_key: string;
  target_id: string;
  request_hash: string;
  status: 'IN_PROGRESS' | 'COMPLETED';
  response_json: { statusCode?: number; body?: Record<string, unknown> } | null;
  expires_at: string;
}

export interface RefundTxRow {
  order_id: string;
  order_no: string;
  status: string;
  subtotal_cents: string | number;
  transitioned_now: boolean;
  refund_reason: string;
  voided_ledger_count: string | number;
  remaining_active_ledger_entries: string | number;
}

export class PosRefundRepository {
  constructor(private readonly pool: Pool) {}

  async withTransaction<T>(fn: (client: PoolClient) => Promise<T>): Promise<T> {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      await client.query("SET LOCAL lock_timeout = '3s'");
      await client.query("SET LOCAL statement_timeout = '8s'");
      const result = await fn(client);
      await client.query('COMMIT');
      return result;
    } catch (err) {
      try {
        await client.query('ROLLBACK');
      } catch {
        // Abaikan error rollback sekunder
      }
      throw err;
    } finally {
      client.release();
    }
  }

  async claimIdempotencyKey(
    client: PoolClient,
    params: {
      scope: string;
      key: string;
      targetId: string;
      requestHash: string;
      ttlHours?: number;
    }
  ): Promise<{ state: 'CLAIMED' | 'REPLAY' | 'IN_PROGRESS' | 'CONFLICT'; record: IdempotencyRecord }> {
    const ttlHours = params.ttlHours ?? 24;

    const inserted = await client.query<IdempotencyRecord>(
      `
      INSERT INTO nadira_pos.idempotency_keys (
        scope,
        idempotency_key,
        target_id,
        request_hash,
        status,
        response_json,
        expires_at
      )
      VALUES ($1, $2, $3::uuid, $4, 'IN_PROGRESS', NULL, NOW() + ($5 || ' hours')::interval)
      ON CONFLICT (scope, idempotency_key) DO NOTHING
      RETURNING
        scope,
        idempotency_key,
        target_id::text AS target_id,
        request_hash,
        status,
        response_json,
        expires_at::text AS expires_at
      `,
      [params.scope, params.key, params.targetId, params.requestHash, String(ttlHours)]
    );

    if (inserted.rows[0]) {
      return { state: 'CLAIMED', record: inserted.rows[0] };
    }

    const existing = await client.query<IdempotencyRecord>(
      `
      SELECT
        scope,
        idempotency_key,
        target_id::text AS target_id,
        request_hash,
        status,
        response_json,
        expires_at::text AS expires_at
      FROM nadira_pos.idempotency_keys
      WHERE scope = $1
        AND idempotency_key = $2
      FOR UPDATE
      `,
      [params.scope, params.key]
    );

    const rec = existing.rows[0];
    if (!rec) {
      throw new Error('[Oultra29] Idempotency record hilang setelah konflik');
    }

    const expCheck = await client.query<{ expired: boolean }>(
      `
      SELECT (expires_at <= NOW()) AS expired
      FROM nadira_pos.idempotency_keys
      WHERE scope = $1
        AND idempotency_key = $2
      `,
      [params.scope, params.key]
    );

    if (expCheck.rows[0]?.expired) {
      const refreshed = await client.query<IdempotencyRecord>(
        `
        UPDATE nadira_pos.idempotency_keys
        SET target_id = $3::uuid,
            request_hash = $4,
            status = 'IN_PROGRESS',
            response_json = NULL,
            updated_at = NOW(),
            expires_at = NOW() + ($5 || ' hours')::interval
        WHERE scope = $1
          AND idempotency_key = $2
        RETURNING
          scope,
          idempotency_key,
          target_id::text AS target_id,
          request_hash,
          status,
          response_json,
          expires_at::text AS expires_at
        `,
        [params.scope, params.key, params.targetId, params.requestHash, String(ttlHours)]
      );
      return { state: 'CLAIMED', record: refreshed.rows[0] };
    }

    if (rec.request_hash !== params.requestHash) {
      return { state: 'CONFLICT', record: rec };
    }

    if (rec.status === 'COMPLETED' && rec.response_json) {
      return { state: 'REPLAY', record: rec };
    }

    return { state: 'IN_PROGRESS', record: rec };
  }

  async saveIdempotencyResponse(
    client: PoolClient,
    params: {
      scope: string;
      key: string;
      statusCode: number;
      responseBody: Record<string, unknown>;
    }
  ): Promise<void> {
    const envelope = {
      statusCode: params.statusCode,
      body: params.responseBody,
    };

    await client.query(
      `
      UPDATE nadira_pos.idempotency_keys
      SET status = 'COMPLETED',
          response_json = $3::jsonb,
          updated_at = NOW()
      WHERE scope = $1
        AND idempotency_key = $2
      `,
      [params.scope, params.key, JSON.stringify(envelope)]
    );
  }

  async executeRefundTx(
    client: PoolClient,
    params: {
      orderId: string;
      refundedBy: string;
      refundReason: string;
    }
  ): Promise<RefundTxRow | null> {
    const res = await client.query<RefundTxRow>(
      `
      WITH locked_order AS (
        SELECT
          o.id,
          o.order_no,
          o.status,
          o.subtotal_cents
        FROM nadira_pos.orders o
        WHERE o.id = $1::uuid
        FOR UPDATE
      ),
      voided_ledger AS (
        UPDATE nadira_ledger.ledger_entries le
        SET voided_at = NOW()
        FROM locked_order lo
        WHERE le.order_id = lo.id
          AND le.source_type = 'POS_ORDER'
          AND le.voided_at IS NULL
          AND lo.status IN ('PAID', 'REFUNDED')
        RETURNING le.id
      ),
      updated_order AS (
        UPDATE nadira_pos.orders o
        SET status = 'REFUNDED'
        FROM locked_order lo
        WHERE o.id = lo.id
          AND lo.status = 'PAID'
        RETURNING
          o.id AS order_id,
          o.order_no,
          o.status,
          o.subtotal_cents,
          TRUE AS transitioned_now
      )
      SELECT
        lo.id AS order_id,
        lo.order_no,
        COALESCE(uo.status, lo.status) AS status,
        lo.subtotal_cents,
        COALESCE(uo.transitioned_now, FALSE) AS transitioned_now,
        $2::text AS refund_reason,
        (SELECT COUNT(*) FROM voided_ledger) AS voided_ledger_count,
        (
          SELECT COUNT(*)
          FROM nadira_ledger.ledger_entries le
          WHERE le.order_id = lo.id
            AND le.source_type = 'POS_ORDER'
            AND le.voided_at IS NULL
        ) AS remaining_active_ledger_entries
      FROM locked_order lo
      LEFT JOIN updated_order uo ON uo.order_id = lo.id
      `,
      [params.orderId, params.refundReason]
    );

    return res.rows[0] ?? null;
  }
}
