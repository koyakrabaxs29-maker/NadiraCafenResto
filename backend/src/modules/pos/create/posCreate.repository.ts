// [Oultra29] Repository eksekusi 02_create_order_tx.sql + idempotency PostgreSQL
import { readFile } from 'node:fs/promises';
import path from 'node:path';
import type { Pool, PoolClient } from 'pg';

export type OrderType = 'DINE_IN' | 'TAKEAWAY' | 'DELIVERY';

export interface CreateOrderItemInput {
  menuItemId: string;
  qty: number;
  note?: string;
  idemLineKey?: string;
}

export interface CreateOrderTxInput {
  createdBy: string;
  orderType: OrderType;
  tableIds: string[];
  items: CreateOrderItemInput[];
  idempotencyKey: string;
  note?: string;
}

export interface CreateOrderTxRow {
  order_id: string;
  order_no: string;
  status: string;
  order_type: OrderType;
  subtotal_cents: string;
  item_count: string;
  table_count: string;
  ticket_count: string;
  idempotent_replayed?: boolean;
}

export type CreateIdempotencyClaimStatus =
  | 'CLAIMED'
  | 'COMPLETED_MATCH'
  | 'IN_PROGRESS'
  | 'CONFLICT';

export interface CreateIdempotencyRecord<T = unknown> {
  status: CreateIdempotencyClaimStatus;
  targetId: string | null;
  requestHash: string | null;
  responseJson: T | null;
}

const TX_FILE_PATH = path.resolve(
  process.cwd(),
  'backend/src/db/pos/02_create_order_tx.sql',
);

let cachedSql: string | null = null;

async function loadCreateOrderSql(): Promise<string> {
  if (cachedSql !== null) return cachedSql;
  const raw = await readFile(TX_FILE_PATH, 'utf8');
  const normalizedSql = raw.replace(/^\uFEFF/, '');
  cachedSql = normalizedSql;
  return normalizedSql;
}

function toParameterizedSql(rawSql: string): string {
  // [Oultra29] Lepas wrapper psql & konversi :var ke bind parameter $1..$6
  const withoutTxWrappers = rawSql
    .replace(/^\s*BEGIN;\s*/im, '')
    .replace(/^\s*SET\s+LOCAL\s+lock_timeout\s*=\s*'[^']+';\s*/im, '')
    .replace(/^\s*SET\s+LOCAL\s+statement_timeout\s*=\s*'[^']+';\s*/im, '')
    .replace(/;\s*COMMIT;\s*$/im, ';');

  return withoutTxWrappers
    .replace(/:'created_by'::uuid/g, '$1::uuid')
    .replace(/:'order_type'/g, '$2')
    .replace(/:'table_ids_json'::jsonb/g, '$3::jsonb')
    .replace(/:'items_json'::jsonb/g, '$4::jsonb')
    .replace(/:'idempotency_key'/g, '$5')
    .replace(/:'note'/g, '$6');
}

export class PosCreateRepository {
  constructor(private readonly pool: Pool) {}

  async claimIdempotencyKey<T = unknown>(params: {
    scope: string;
    idempotencyKey: string;
    placeholderTargetId: string;
    requestHash: string;
    ttlHours?: number;
  }): Promise<CreateIdempotencyRecord<T>> {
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
      [
        params.scope,
        params.idempotencyKey,
        params.placeholderTargetId,
        params.requestHash,
        ttlHours,
      ],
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
        [
          params.scope,
          params.idempotencyKey,
          params.placeholderTargetId,
          params.requestHash,
          ttlHours,
        ],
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

    if (row.request_hash !== params.requestHash) {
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
    targetId: string;
    responseJson: unknown;
  }): Promise<void> {
    await this.pool.query(
      `
      UPDATE nadira_pos.idempotency_keys
      SET target_id = $3::uuid,
          status = 'COMPLETED',
          response_json = $4::jsonb,
          updated_at = NOW()
      WHERE scope = $1 AND idempotency_key = $2
      `,
      [
        params.scope,
        params.idempotencyKey,
        params.targetId,
        JSON.stringify(params.responseJson),
      ],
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

  async executeCreateOrderTx(input: CreateOrderTxInput): Promise<CreateOrderTxRow | null> {
    const rawSql = await loadCreateOrderSql();
    const sql = toParameterizedSql(rawSql);
    const client: PoolClient = await this.pool.connect();

    try {
      await client.query('BEGIN');
      await client.query("SET LOCAL lock_timeout = '3s'");
      await client.query("SET LOCAL statement_timeout = '8s'");

      const res = await client.query<CreateOrderTxRow>(sql, [
        input.createdBy,
        input.orderType,
        JSON.stringify(input.tableIds),
        JSON.stringify(input.items),
        input.idempotencyKey,
        input.note ?? null,
      ]);

      await client.query('COMMIT');
      return res.rows[0] ?? null;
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
