// [Oultra29] Route Fastify POST /api/v1/pos/orders/:orderId/settle
import type { FastifyInstance, FastifyPluginAsync } from 'fastify';
import { PosSettleError, type PosSettleService } from './posSettle.service.js';
import type { PaymentMethod } from './posSettle.repository.js';

interface SettleParams {
  orderId: string;
}

interface SettleHeaders {
  'idempotency-key'?: string;
}

interface SettleBody {
  settledBy: string;
  paymentMethod: PaymentMethod;
  category?: string;
  releaseReason?: string;
}

export function createPosSettleRoutes(service: PosSettleService): FastifyPluginAsync {
  const plugin: FastifyPluginAsync = async (app: FastifyInstance) => {
    app.post<{
      Params: SettleParams;
      Headers: SettleHeaders;
      Body: SettleBody;
    }>(
      '/api/v1/pos/orders/:orderId/settle',
      {
        schema: {
          params: {
            type: 'object',
            required: ['orderId'],
            properties: {
              orderId: { type: 'string', minLength: 36, maxLength: 36 },
            },
          },
          headers: {
            type: 'object',
            required: ['idempotency-key'],
            properties: {
              'idempotency-key': { type: 'string', minLength: 8, maxLength: 128 },
            },
          },
          body: {
            type: 'object',
            required: ['settledBy', 'paymentMethod'],
            properties: {
              settledBy: { type: 'string', minLength: 36, maxLength: 36 },
              paymentMethod: { type: 'string', enum: ['CASH', 'QRIS', 'EDC', 'TRANSFER'] },
              category: { type: 'string', minLength: 1, maxLength: 64 },
              releaseReason: { type: 'string', minLength: 1, maxLength: 64 },
            },
          },
        },
      },
      async (req, reply) => {
        const idemKey = req.headers['idempotency-key'] ?? '';

        try {
          const data = await service.settleOrderPaid({
            orderId: req.params.orderId,
            settledBy: req.body.settledBy,
            idempotencyKey: idemKey,
            paymentMethod: req.body.paymentMethod,
            category: req.body.category,
            releaseReason: req.body.releaseReason,
          });

          return reply.code(200).send({
            ok: true,
            idempotentReplay: !data.transitionedNow && data.insertedLedgerCount === 0,
            data,
          });
        } catch (err) {
          if (err instanceof PosSettleError) {
            return reply.code(err.statusCode).send({
              ok: false,
              code: err.code,
              message: err.message,
            });
          }

          const pgErr = err as { code?: string };
          if (pgErr?.code === '55P03' || pgErr?.code === '57014') {
            return reply.code(503).send({
              ok: false,
              code: 'DB_LOCK_TIMEOUT',
              message: 'Database sedang sibuk (lock/statement timeout), silakan retry.',
            });
          }

          req.log.error({ err, orderId: req.params.orderId }, '[Oultra29] Settle order gagal');
          return reply.code(500).send({
            ok: false,
            code: 'INTERNAL_SETTLE_ERROR',
            message: 'Terjadi kesalahan saat memproses settlement order.',
          });
        }
      },
    );
  };

  return plugin;
}
