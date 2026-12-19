// [Oultra29] Route Fastify untuk refund order POS
import type { FastifyInstance } from 'fastify';
import type { Pool } from 'pg';
import {
  IdempotencyConflictError,
  IdempotencyInProgressError,
  OrderNotFoundError,
  PosRefundService,
} from './posRefund.service.js';

const UUID_REGEX =
  /^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-5][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$/;

interface RefundParams {
  orderId: string;
}

interface RefundBody {
  refundedBy: string;
  refundReason?: string;
}

export function registerPosRefundRoute(app: FastifyInstance, pool: Pool): void {
  const service = new PosRefundService(pool);

  app.post<{ Params: RefundParams; Body: RefundBody }>(
    '/api/pos/orders/:orderId/refund',
    async (request, reply) => {
      const idempotencyKey = String(request.headers['idempotency-key'] ?? '').trim();
      if (!idempotencyKey) {
        return reply.code(400).send({
          ok: false,
          error: 'MISSING_IDEMPOTENCY_KEY',
          message: 'Header Idempotency-Key wajib diisi',
        });
      }

      const orderId = request.params.orderId;
      const refundedBy = String(request.body?.refundedBy ?? '').trim();
      const refundReason = request.body?.refundReason;

      if (!UUID_REGEX.test(orderId) || !UUID_REGEX.test(refundedBy)) {
        return reply.code(400).send({
          ok: false,
          error: 'INVALID_UUID',
          message: 'orderId dan refundedBy harus berupa UUID valid',
        });
      }

      const role = String(request.headers['x-user-role'] ?? '').toUpperCase();
      if (role && !['ADMIN', 'MANAGER', 'OWNER', 'CASHIER_SUPERVISOR'].includes(role)) {
        return reply.code(403).send({
          ok: false,
          error: 'FORBIDDEN_REFUND_ROLE',
          message: 'Role tidak memiliki izin refund order',
        });
      }

      try {
        const result = await service.refundOrder({
          orderId,
          refundedBy,
          refundReason,
          idempotencyKey,
        });

        reply.header('X-Idempotency-Replayed', result.replayed ? 'true' : 'false');
        return reply.code(result.statusCode).send(result.body);
      } catch (err) {
        if (err instanceof IdempotencyConflictError) {
          return reply.code(409).send({
            ok: false,
            error: err.code,
            message: err.message,
          });
        }
        if (err instanceof IdempotencyInProgressError) {
          return reply.code(409).send({
            ok: false,
            error: err.code,
            message: err.message,
          });
        }
        if (err instanceof OrderNotFoundError) {
          return reply.code(404).send({
            ok: false,
            error: err.code,
            message: err.message,
          });
        }
        throw err;
      }
    }
  );
}
