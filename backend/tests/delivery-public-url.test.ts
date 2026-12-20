import assert from 'node:assert/strict';
import test from 'node:test';
import { publicBase } from '../src/delivery/config.js';

test('delivery links require an explicit public URL', () => {
  const oldDelivery = process.env.DELIVERY_PUBLIC_URL;
  try {
    delete process.env.DELIVERY_PUBLIC_URL;
    assert.throws(() => publicBase(), /Configure DELIVERY_PUBLIC_URL/);
    process.env.DELIVERY_PUBLIC_URL = 'https://api.example.com/';
    assert.equal(publicBase(), 'https://api.example.com');
  } finally {
    if (oldDelivery === undefined) delete process.env.DELIVERY_PUBLIC_URL;
    else process.env.DELIVERY_PUBLIC_URL = oldDelivery;
  }
});
