// [Oultra29] Service refund order dengan idempotency SHA-256
import crypto from 'node:crypto';
import type { Pool } from 'pg';
import { PosRefundRepository } from './posRefund.repository.js';

export interface RefundOrderInput {
  orderId: string;
  refundedBy: string;
  refundReason?: string;
  idempotencyKey: string;
}

export interface RefundOrderResult {
  statusCode: number;
  replayed: boolean;
  body: Record<string, unknown>;
}

export class IdempotencyConflictError extends Error {
  readonly code = 'IDEMPOTENCY_CONFLICT';
  constructor(message = 'Idempotency-Key sudah dipakai dengan payload berbeda') {
    super(message);
    this.name = 'IdempotencyConflictError';
  }
}

export class IdempotencyInProgressError extends Error {
  readonly code = 'IDEMPOTENCY_IN_PROGRESS';
  constructor(message = 'Permintaan refund dengan Idempotency-Key ini sedang diproses') {
    super(message);
    this.name = 'IdempotencyInProgressError';
  }
}

export class OrderNotFoundError extends Error {
  readonly code = 'ORDER_NOT_FOUND';
  constructor(orderId: string) {
    super(`Order tidak ditemukan: ${orderId}`);
    this.name = 'OrderNotFoundError';
  }
}

export class PosRefundService {
  private readonly repo: PosRefundRepository;
  private readonly scope = 'POS_REFUND_ORDER';

  constructor(pool: Pool) {
    this.repo = new PosRefundRepository(pool);
  }

  private hashPayload(payload: { orderId: string; refundedBy: string; refundReason: string }): string {
    const canonical = JSON.stringify({
      orderId: payload.orderId,
      refundedBy: payload.refundedBy,
      refundReason: payload.refundReason,
    });
    return crypto.createHash('sha256').update(canonical).digest('hex');
  }

  async refundOrder(input: RefundOrderInput): Promise<RefundOrderResult> {
    const refundReason = (input.refundReason ?? 'CUSTOMER_REFUND').trim() || 'CUSTOMER_REFUND';
    const requestHash = this.hashPayload({
      orderId: input.orderId,
      refundedBy: input.refundedBy,
      refundReason,
    });

    return this.repo.withTransaction(async (client) => {
      const claim = await this.repo.claimIdempotencyKey(client, {
        scope: this.scope,
        key: input.idempotencyKey,
        targetId: input.orderId,
        requestHash,
        ttlHours: 24,
      });

      if (claim.state === 'CONFLICT') {
        throw new IdempotencyConflictError();
      }

      if (claim.state === 'IN_PROGRESS') {
        throw new IdempotencyInProgressError();
      }

      if (claim.state === 'REPLAY' && claim.record.response_json?.body) {
        return {
          statusCode: claim.record.response_json.statusCode ?? 200,
          replayed: true,
          body: claim.record.response_json.body,
        };
      }

      const row = await this.repo.executeRefundTx(client, {
        orderId: input.orderId,
        refundedBy: input.refundedBy,
        refundReason,
      });

      if (!row) {
        throw new OrderNotFoundError(input.orderId);
      }

      const responseBody: Record<string, unknown> = {
        ok: true,
        developerId: 'Oultra29',
        orderId: row.order_id,
        orderNo: row.order_no,
        status: row.status,
        subtotalCents: String(row.subtotal_cents),
        transitionedNow: Boolean(row.transitioned_now),
        refundReason: row.refund_reason,
        refundedBy: input.refundedBy,
        voidedLedgerCount: Number(row.voided_ledger_count),
        remainingActiveLedgerEntries: Number(row.remaining_active_ledger_entries),
      };

      const statusCode = 200;
      await this.repo.saveIdempotencyResponse(client, {
        scope: this.scope,
        key: input.idempotencyKey,
        statusCode,
        responseBody,
      });

      return {
        statusCode,
        replayed: false,
        body: responseBody,
      };
    });
  }
}
