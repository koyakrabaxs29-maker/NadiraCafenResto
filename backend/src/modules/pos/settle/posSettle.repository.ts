// [Oultra29] Repository eksekusi 05_settle_order_paid_tx.sql + idempotency PostgreSQL
import { readFile } from 'node:fs/promises';
import path from 'node:path';
import type { Pool, PoolClient } from 'pg';

export type PaymentMethod = 'CASH' | 'QRIS' | 'EDC' | 'TRANSFER';

export interface SettleOrderTxInput {
  orderId: string;
  settledBy: string;
  paymentMethod: PaymentMethod;
  category: string;
  releaseReason: string;
}

export interface SettleOrderTxRow {
  order_id: string;
  order_no: string;
  status: string;
  subtotal_cents: string;
  transitioned_now: boolean;
  payment_method: PaymentMethod | null;
  release_reason: string;
  released_table_count: string;
  inserted_ledger_count: string;
}

export interface SettleOrderVerification {
  orderId: string;
  status: string;
  remainingActiveTables: number;
  activeLedgerEntries: number;
}

export type IdempotencyClaimStatus =
  | 'CLAIMED'
  | 'COMPLETED_MATCH'
  | 'IN_PROGRESS'
  | 'CONFLICT';

export interface IdempotencyRecord<T = unknown> {
  status: IdempotencyClaimStatus;
  targetId: string | null;
  requestHash: string | null;
  responseJson: T | null;
}

const TX_FILE_PATH = path.resolve(
  process.cwd(),
  'backend/src/db/pos/05_settle_order_paid_tx.sql',
);

let cachedSql: string | null = null;

async function loadSettleSql(): Promise<string> {
  if (cachedSql !== null) return cachedSql;
  const raw = await readFile(TX_FILE_PATH, 'utf8');
  const normalizedSql = raw.replace(/^\uFEFF/, '');
  cachedSql = normalizedSql;
  return normalizedSql;
}

function toParameterizedSql(rawSql: string): string {
  // [Oultra29] Konversi psql :var ke bind parameter $1..$5 agar aman di pg Pool
  const withoutTxWrappers = rawSql
    .replace(/^\s*BEGIN;\s*/im, '')
    .replace(/^\s*SET\s+LOCAL\s+lock_timeout\s*=\s*'[^']+';\s*/im, '')
    .replace(/^\s*SET\s+LOCAL\s+statement_timeout\s*=\s*'[^']+';\s*/im, '')
    .replace(/;\s*COMMIT;\s*$/im, ';');

  return withoutTxWrappers
    .replace(/:'order_id'::uuid/g, '$1::uuid')
    .replace(/:'settled_by'::uuid/g, '$2::uuid')
    .replace(/:'payment_method'/g, '$3')
    .replace(/:'category'/g, '$4')
    .replace(/:'release_reason'/g, '$5');
}

export class PosSettleRepository {
  constructor(private readonly pool: Pool) {}

  async claimIdempotencyKey<T = unknown>(params: {
    scope: string;
    idempotencyKey: string;
    targetId: string;
    requestHash: string;
    ttlHours?: number;
  }): Promise<IdempotencyRecord<T>> {
    const ttlHours = params.ttlHours ?? 24;

    const insertRes = await this.pool.query<{
      target_id: string;
      request_hash: string;
    }>(
      `
      INSERT INTO nadira_pos.idempotency_keys (
        scope, idempotency_key, target_id, request_hash, status, expires_at
      )
      VALUES (
        $1, $2, $3::uuid, $4, 'IN_PROGRESS', NOW() + ($5 * INTERVAL '1 hour')
      )
      ON CONFLICT (scope, idempotency_key) DO NOTHING
      RETURNING target_id, request_hash
      `,
      [params.scope, params.idempotencyKey, params.targetId, params.requestHash, ttlHours],
    );

    if (insertRes.rows[0]) {
      return {
        status: 'CLAIMED',
        targetId: insertRes.rows[0].target_id,
        requestHash: insertRes.rows[0].request_hash,
        responseJson: null,
      };
    }

    const existingRes = await this.pool.query<{
      target_id: string;
      request_hash: string;
      status: 'IN_PROGRESS' | 'COMPLETED';
      response_json: T | null;
      expires_at: string;
    }>(
      `
      SELECT target_id, request_hash, status, response_json, expires_at
      FROM nadira_pos.idempotency_keys
      WHERE scope = $1 AND idempotency_key = $2
      `,
      [params.scope, params.idempotencyKey],
    );

    const row = existingRes.rows[0];
    if (!row) {
      return { status: 'IN_PROGRESS', targetId: null, requestHash: null, responseJson: null };
    }

    // Re-claim jika sudah expired
    if (new Date(row.expires_at).getTime() <= Date.now()) {
      const reclaimRes = await this.pool.query<{ target_id: string; request_hash: string }>(
        `
        UPDATE nadira_pos.idempotency_keys
        SET target_id = $3::uuid,
            request_hash = $4,
            status = 'IN_PROGRESS',
            response_json = NULL,
            updated_at = NOW(),
            expires_at = NOW() + ($5 * INTERVAL '1 hour')
        WHERE scope = $1 AND idempotency_key = $2
        RETURNING target_id, request_hash
        `,
        [params.scope, params.idempotencyKey, params.targetId, params.requestHash, ttlHours],
      );
      if (reclaimRes.rows[0]) {
        return {
          status: 'CLAIMED',
          targetId: reclaimRes.rows[0].target_id,
          requestHash: reclaimRes.rows[0].request_hash,
          responseJson: null,
        };
      }
    }

    if (row.target_id !== params.targetId || row.request_hash !== params.requestHash) {
      return {
        status: 'CONFLICT',
        targetId: row.target_id,
        requestHash: row.request_hash,
        responseJson: row.response_json,
      };
    }

    if (row.status === 'COMPLETED' && row.response_json !== null) {
      return {
        status: 'COMPLETED_MATCH',
        targetId: row.target_id,
        requestHash: row.request_hash,
        responseJson: row.response_json,
      };
    }

    return {
      status: 'IN_PROGRESS',
      targetId: row.target_id,
      requestHash: row.request_hash,
      responseJson: row.response_json,
    };
  }

  async completeIdempotencyKey(params: {
    scope: string;
    idempotencyKey: string;
    responseJson: unknown;
  }): Promise<void> {
    await this.pool.query(
      `
      UPDATE nadira_pos.idempotency_keys
      SET status = 'COMPLETED',
          response_json = $3::jsonb,
          updated_at = NOW()
      WHERE scope = $1 AND idempotency_key = $2
      `,
      [params.scope, params.idempotencyKey, JSON.stringify(params.responseJson)],
    );
  }

  async releaseIdempotencyKey(params: {
    scope: string;
    idempotencyKey: string;
  }): Promise<void> {
    await this.pool.query(
      `
      DELETE FROM nadira_pos.idempotency_keys
      WHERE scope = $1 AND idempotency_key = $2 AND status = 'IN_PROGRESS'
      `,
      [params.scope, params.idempotencyKey],
    );
  }

  async executeSettleTx(
    input: SettleOrderTxInput,
  ): Promise<{ row: SettleOrderTxRow | null; verification: SettleOrderVerification | null }> {
    const rawSql = await loadSettleSql();
    const sql = toParameterizedSql(rawSql);
    const client: PoolClient = await this.pool.connect();

    try {
      await client.query('BEGIN');
      await client.query("SET LOCAL lock_timeout = '3s'");
      await client.query("SET LOCAL statement_timeout = '8s'");

      const res = await client.query<SettleOrderTxRow>(sql, [
        input.orderId,
        input.settledBy,
        input.paymentMethod,
        input.category,
        input.releaseReason,
      ]);

      await client.query('COMMIT');

      const row = res.rows[0] ?? null;
      if (!row) {
        return { row: null, verification: null };
      }

      const verifyRes = await client.query<{
        order_id: string;
        status: string;
        remaining_active_tables: string;
        active_ledger_entries: string;
      }>(
        `
        SELECT
          o.id AS order_id,
          o.status,
          (
            SELECT COUNT(*)
            FROM nadira_pos.order_tables ot
            WHERE ot.order_id = o.id AND ot.released_at IS NULL
          ) AS remaining_active_tables,
          (
            SELECT COUNT(*)
            FROM nadira_ledger.ledger_entries le
            WHERE le.order_id = o.id
              AND le.source_type = 'POS_ORDER'
              AND le.voided_at IS NULL
          ) AS active_ledger_entries
        FROM nadira_pos.orders o
        WHERE o.id = $1::uuid
        `,
        [input.orderId],
      );

      const v = verifyRes.rows[0];
      const verification: SettleOrderVerification | null = v
        ? {
            orderId: v.order_id,
            status: v.status,
            remainingActiveTables: Number(v.remaining_active_tables),
            activeLedgerEntries: Number(v.active_ledger_entries),
          }
        : null;

      return { row, verification };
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
}
