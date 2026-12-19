// [Oultra29] Service settle order PAID dengan idempotency PostgreSQL (multi-instance)
import { createHash } from 'node:crypto';
import type { PaymentMethod, PosSettleRepository } from './posSettle.repository.js';

export interface SettleOrderCommand {
  orderId: string;
  settledBy: string;
  idempotencyKey: string;
  paymentMethod: PaymentMethod;
  category?: string;
  releaseReason?: string;
}

export interface SettleOrderResult {
  idempotencyKey: string;
  orderId: string;
  orderNo: string;
  status: string;
  subtotalCents: number;
  transitionedNow: boolean;
  paymentMethod: PaymentMethod;
  releaseReason: string;
  releasedTableCount: number;
  insertedLedgerCount: number;
  verification: {
    remainingActiveTables: number;
    activeLedgerEntries: number;
  };
}

export class PosSettleError extends Error {
  constructor(
    public readonly statusCode: number,
    public readonly code: string,
    message: string,
  ) {
    super(message);
    this.name = 'PosSettleError';
  }
}

const UUID_REGEX =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

const VALID_METHODS = new Set<PaymentMethod>(['CASH', 'QRIS', 'EDC', 'TRANSFER']);
const IDEMPOTENCY_SCOPE = 'POS_SETTLE_ORDER_PAID';

function buildRequestHash(params: {
  orderId: string;
  settledBy: string;
  paymentMethod: PaymentMethod;
  category: string;
  releaseReason: string;
}): string {
  const canonical = JSON.stringify({
    orderId: params.orderId,
    settledBy: params.settledBy,
    paymentMethod: params.paymentMethod,
    category: params.category,
    releaseReason: params.releaseReason,
  });
  return createHash('sha256').update(canonical).digest('hex');
}

export class PosSettleService {
  constructor(private readonly repo: PosSettleRepository) {}

  async settleOrderPaid(cmd: SettleOrderCommand): Promise<SettleOrderResult> {
    const idempotencyKey = cmd.idempotencyKey.trim();
    if (idempotencyKey.length < 8 || idempotencyKey.length > 128) {
      throw new PosSettleError(
        400,
        'INVALID_IDEMPOTENCY_KEY',
        'Header Idempotency-Key harus 8-128 karakter.',
      );
    }

    if (!UUID_REGEX.test(cmd.orderId)) {
      throw new PosSettleError(400, 'INVALID_ORDER_ID', 'orderId harus berupa UUID valid.');
    }

    if (!UUID_REGEX.test(cmd.settledBy)) {
      throw new PosSettleError(400, 'INVALID_SETTLED_BY', 'settledBy harus berupa UUID valid.');
    }

    const method = cmd.paymentMethod.toUpperCase() as PaymentMethod;
    if (!VALID_METHODS.has(method)) {
      throw new PosSettleError(
        400,
        'INVALID_PAYMENT_METHOD',
        'paymentMethod harus salah satu dari CASH, QRIS, EDC, TRANSFER.',
      );
    }

    const category = (cmd.category ?? 'POS_SALES').trim() || 'POS_SALES';
    const releaseReason = (cmd.releaseReason ?? 'PAID_SETTLEMENT').trim() || 'PAID_SETTLEMENT';
    const requestHash = buildRequestHash({
      orderId: cmd.orderId,
      settledBy: cmd.settledBy,
      paymentMethod: method,
      category,
      releaseReason,
    });

    const claim = await this.repo.claimIdempotencyKey<SettleOrderResult>({
      scope: IDEMPOTENCY_SCOPE,
      idempotencyKey,
      targetId: cmd.orderId,
      requestHash,
    });

    if (claim.status === 'COMPLETED_MATCH' && claim.responseJson !== null) {
      return claim.responseJson;
    }

    if (claim.status === 'CONFLICT') {
      throw new PosSettleError(
        409,
        'IDEMPOTENCY_KEY_CONFLICT',
        'Idempotency-Key sudah digunakan untuk order atau payload yang berbeda.',
      );
    }

    if (claim.status === 'IN_PROGRESS') {
      throw new PosSettleError(
        409,
        'IDEMPOTENCY_IN_PROGRESS',
        'Settlement dengan Idempotency-Key ini sedang diproses, silakan retry sesaat lagi.',
      );
    }

    try {
      const { row, verification } = await this.repo.executeSettleTx({
        orderId: cmd.orderId,
        settledBy: cmd.settledBy,
        paymentMethod: method,
        category,
        releaseReason,
      });

      if (!row) {
        await this.repo.releaseIdempotencyKey({ scope: IDEMPOTENCY_SCOPE, idempotencyKey });
        throw new PosSettleError(404, 'ORDER_NOT_FOUND', `Order ${cmd.orderId} tidak ditemukan.`);
      }

      if (row.status === 'CANCELLED') {
        await this.repo.releaseIdempotencyKey({ scope: IDEMPOTENCY_SCOPE, idempotencyKey });
        throw new PosSettleError(
          409,
          'ORDER_CANCELLED',
          `Order ${row.order_no} sudah CANCELLED dan tidak dapat di-settle.`,
        );
      }

      if (!row.payment_method) {
        await this.repo.releaseIdempotencyKey({ scope: IDEMPOTENCY_SCOPE, idempotencyKey });
        throw new PosSettleError(
          400,
          'PAYMENT_METHOD_REJECTED',
          'Metode pembayaran tidak valid atau subtotal order tidak lebih dari 0.',
        );
      }

      const result: SettleOrderResult = {
        idempotencyKey,
        orderId: row.order_id,
        orderNo: row.order_no,
        status: row.status,
        subtotalCents: Number(row.subtotal_cents),
        transitionedNow: Boolean(row.transitioned_now),
        paymentMethod: row.payment_method,
        releaseReason: row.release_reason,
        releasedTableCount: Number(row.released_table_count),
        insertedLedgerCount: Number(row.inserted_ledger_count),
        verification: {
          remainingActiveTables: verification?.remainingActiveTables ?? 0,
          activeLedgerEntries: verification?.activeLedgerEntries ?? 0,
        },
      };

      await this.repo.completeIdempotencyKey({
        scope: IDEMPOTENCY_SCOPE,
        idempotencyKey,
        responseJson: result,
      });

      return result;
    } catch (err) {
      await this.repo.releaseIdempotencyKey({ scope: IDEMPOTENCY_SCOPE, idempotencyKey }).catch(() => {});
      throw err;
    }
  }
}
