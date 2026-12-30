import test from 'node:test';
import assert from 'node:assert/strict';
import { once } from 'node:events';
import { randomUUID } from 'node:crypto';
import express from 'express';
import jwt from 'jsonwebtoken';
import { prisma } from '../dist/db.js';
import { bookingRouter } from '../dist/routes/booking.routes.js';
import { orderRouter } from '../dist/routes/order.routes.js';
import { adminRouter } from '../dist/routes/admin.routes.js';

test('booking concurrency, full dispatch pool, owner confirmation and mixed warranties', async t => {
  const db = new URL(process.env.DATABASE_URL);
  assert.ok(['localhost', '127.0.0.1'].includes(db.hostname) && db.pathname === '/fixilex_ci');
  process.env.JWT_SECRET = randomUUID();
  process.env.SERVICE_AREA_CITIES = 'Bengaluru';
  const app = express();
  app.use(express.json());
  app.use('/bookings', bookingRouter);
  app.use('/orders', orderRouter);
  app.use('/admin', adminRouter);
  const server = app.listen(0, '127.0.0.1');
  await once(server, 'listening');
  t.after(async () => {
    server.close();
    await prisma.$disconnect();
  });
  const users = await Promise.all(['CUSTOMER', 'CUSTOMER', 'ADMIN', 'TECHNICIAN'].map((role, i) =>
    prisma.user.create({ data: { role, phoneNumber: 'test' + i, isVerified: true } })));
  async function call(i, path, body, method = body ? 'POST' : 'GET') {
    const token = jwt.sign({ userId: users[i].id, tokenVersion: 1, portal: users[i].role }, process.env.JWT_SECRET);
    const res = await fetch('http://127.0.0.1:' + server.address().port + path, {
      method, headers: { Authorization: 'Bearer ' + token, 'Content-Type': 'application/json' },
      body: JSON.stringify(body),
    });
    const data = await res.json();
    return { status: res.status, ...data };
  }
  await prisma.technician.createMany({ data: Array.from({ length: 101 }, (_, i) => ({
    fullName: 'Tech ' + i, phoneNumber: i === 100 ? 'test3' : 'tech' + i, rating: i === 100 ? 5 : 4,
  })) });
  const model = await prisma.deviceModel.create({ data: {
    name: 'Test', slug: 'test', series: 'Test', brand: { create: { name: 'Test', slug: 'test' } },
    repairs: { create: [60, 180].map(days => ({ title: 'Service ' + days, description: 'Test',
      category: days === 60 ? 'WATER_DAMAGE' : 'SCREEN', price: 100, warrantyDays: days })) },
  }, include: { repairs: true } });
  const draft = { deviceModelId: model.id, repairServiceIds: model.repairs.map(r => r.id),
    scheduledDate: new Date(Date.now() + 86400000).toISOString(), timeSlot: '10:00 AM - 12:00 PM',
    address: { addressLine1: 'Test Street', postalCode: '560001' } };
  const book = key => call(0, '/bookings', { ...draft, clientRequestId: key });
  const key = randomUUID();
  const first = await book(key);
  assert.equal(first.status, 201, JSON.stringify(first));
  const id = first.booking.id;
  const booking = await prisma.booking.findUnique({ where: { id }, include: { assignedTech: true } });
  assert.equal(booking.assignedTech.fullName, 'Tech 100');
  assert.match(booking.problemNotes, /Service 60: 60 days/);
  assert.equal((await book(randomUUID())).status, 201);
  const race = await Promise.all([book(randomUUID()), book(randomUUID())]);
  assert.deepEqual(race.map(r => r.status).sort(), [201, 409]);
  assert.equal((await book(key)).booking.id, id);
  assert.equal(await prisma.booking.count(), 3);

  const path = '/orders/' + id;
  const confirm = (i, amount = 200) => call(i, path + '/confirm-payment', { amount });
  assert.equal((await confirm(0)).status, 409);
  const payment = { paymentAmount: 200, paymentMethod: 'CASH', customerConfirmed: true };
  const advance = () => call(3, path + '/advance-stage', payment);
  for (let stage = 3; stage <= 11; stage++) {
    const evidence = stage === 5 ? { sealCode: 'TEST123' } :
      [4, 11].includes(stage) ? { checklistSummary: 'Checked' } : {};
    if (Object.keys(evidence).length) {
      assert.equal((await call(3, path + '/advance-stage', {})).status, 400);
    }
    const result = await call(3, path + '/advance-stage', evidence);
    assert.equal(result.status, 200, JSON.stringify(result));
  }
  assert.equal((await advance()).status, 409);
  assert.equal((await call(2, '/admin/orders/' + id + '/status', { paymentStatus: 'PAID', ...payment }, 'PATCH')).status, 409);
  assert.equal((await confirm(1)).status, 404);
  assert.equal((await confirm(3)).status, 403);
  assert.equal((await confirm(0, 100)).status, 409);
  assert.equal((await call(0, path + '/warranty')).status, 409);
  assert.equal((await confirm(0)).status, 200);
  assert.equal((await call(0, path + '/track')).order.paymentAcknowledged, true);
  assert.equal((await advance()).status, 200);
  assert.equal((await advance()).status, 200);
  assert.equal((await prisma.technician.findUnique({ where: { id: booking.assignedTechId } })).totalJobs, 1);
  const { warranty } = await call(0, path + '/warranty');
  assert.equal(warranty.expiresAt, undefined);
  assert.deepEqual(warranty.items.map(i => (Date.parse(i.expiresAt) - Date.parse(warranty.issuedAt)) / 86400000)
    .sort((a, b) => a - b), [60, 180]);
});
