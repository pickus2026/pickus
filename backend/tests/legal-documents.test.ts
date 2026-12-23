import { test } from 'node:test';
import assert from 'node:assert/strict';
import express from 'express';
import type { AddressInfo } from 'node:net';
import { legalRoutes, publicLegalRoutes } from '../src/app-content/legal.js';

test('admin edits persist, hidden documents omit text, and manage permission is required', async () => {
  const rows = new Map<string, any>();
  const audit: any[] = [];
  const db: any = {
    legalDocument: {
      findMany: async () => [...rows.values()],
      upsert: async ({ where, create, update }: any) => {
        const row = { ...(rows.get(where.id) ?? create), ...update };
        rows.set(where.id, row); return row;
      },
    },
    auditLog: { create: async ({ data }: any) => audit.push(data) },
    $transaction: async (fn: any) => fn(db),
  };
  const app = express();
  app.use(express.json());
  app.use('/public', publicLegalRoutes(db));
  app.use('/admin', (req, _res, next) => { (req as any).identity = { id: 'admin' }; next(); }, legalRoutes(db, p => (req, res, next) => {
    if (p === 'app-content.manage' && req.get('X-Manage') !== 'true') { res.sendStatus(403); return; }
    next();
  }));
  const server = app.listen(0, '127.0.0.1');
  await new Promise<void>(resolve => server.once('listening', resolve));
  const base = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
  try {
    const update = (visible: boolean, authorised = true) => fetch(base + '/admin/privacy', { method: 'PUT', headers: { 'Content-Type': 'application/json', 'X-Manage': String(authorised) }, body: JSON.stringify({ content: 'Updated privacy text', visible }) });
    assert.equal((await update(true, false)).status, 403);
    assert.equal((await update(true)).status, 200);
    let docs = await (await fetch(base + '/public/captain/legal')).json();
    assert.equal(docs.find((d: any) => d.id === 'privacy').content, 'Updated privacy text');
    await update(false);
    docs = await (await fetch(base + '/public/captain/legal')).json();
    assert.equal(docs.find((d: any) => d.id === 'privacy').visible, false);
    assert.equal(docs.find((d: any) => d.id === 'privacy').content, '');
    const admin = await (await fetch(base + '/admin')).json();
    assert.equal(admin.find((d: any) => d.id === 'privacy').content, 'Updated privacy text');
    assert.equal(audit.length, 2);
  } finally { await new Promise<void>(resolve => server.close(() => resolve())); }
});
