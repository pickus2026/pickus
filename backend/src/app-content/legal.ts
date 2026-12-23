import { Router, type Request, type RequestHandler } from 'express';
import type { PrismaClient } from '@prisma/client';
import { z } from 'zod';

export const legalDefaults = [
  { id: 'privacy', visible: true, content: 'Rydo Rider Privacy Policy\n\nWe collect account details, verification documents, vehicle details, location during delivery features, order records, bank details for payouts, support messages and notification tokens. This information supports registration, verification, order matching, navigation, delivery updates, payouts and support.\n\nAuthorised administrators can review rider records. Relevant delivery partners receive assigned rider details, delivery progress and active delivery location. Service providers process information needed for hosting, maps, notifications and email.\n\nManage permissions in device settings. Request account deletion in the app or contact Help & support for privacy requests. Some records may be retained for legal, accounting or dispute purposes.\n\nDraft: the operator must add its legal name, privacy contact, effective date and actual retention periods before publication.' },
  { id: 'disclaimer', visible: true, content: 'Rydo Rider Disclaimer\n\nCheck order details and report discrepancies through Help & support. Routes, distances, arrival times and location updates are estimates. Follow traffic laws and stop safely before using the app.\n\nThe app coordinates deliveries and does not provide medical advice or emergency services. Riders must maintain valid documents and follow lawful handling instructions.\n\nEarnings depend on confirmed delivery records and rider terms. Bank processing and disputes can affect payout timing. Test orders do not create payment entitlement unless separately agreed.\n\nNothing here excludes rights or responsibilities that cannot legally be excluded.\n\nDraft: add operator name, contact and effective date before publication.' },
];
async function documents(db: PrismaClient) {
  const saved = await db.legalDocument.findMany();
  return legalDefaults.map(d => saved.find(s => s.id === d.id) ?? d);
}
export function publicLegalRoutes(db: PrismaClient) {
  const r = Router();
  r.get('/captain/legal', async (_req, res) => {
    res.set('Cache-Control', 'no-store').json((await documents(db)).map(d => ({ ...d, content: d.visible ? d.content : '' })));
  });
  return r;
}
export function legalRoutes(db: PrismaClient, permission: (p: string) => RequestHandler) {
  const r = Router();
  r.get('/', permission('app-content.view'), async (_req, res) => res.json(await documents(db)));
  r.put('/:id', permission('app-content.manage'), async (req, res) => {
    const id = z.enum(['privacy', 'disclaimer']).parse(req.params.id);
    const body = z.object({ content: z.string().trim().min(1).max(50000), visible: z.boolean() }).strict().parse(req.body);
    const result = await db.$transaction(async tx => {
      const saved = await tx.legalDocument.upsert({ where: { id }, create: { id, ...body }, update: body });
      await tx.auditLog.create({ data: { actorId: (req as Request & { identity: { id: string } }).identity.id, action: 'legal.updated', resourceId: id, details: { visible: body.visible } } });
      return saved;
    });
    res.json(result);
  });
  return r;
}
