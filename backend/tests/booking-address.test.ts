import { test } from 'node:test';
import assert from 'node:assert/strict';
import { bookingInput } from '../src/delivery/config.js';

test('pickup and dropoff address can be omitted or shorter than five characters', () => {
  const stop = { latitude: 11.341, longitude: 77.7172, plusCode: '7J3V8PR8+CV',
    name: 'Sample', phone: '9999999999', area: 'Erode' };
  const body = { quoteId: '00000000-0000-4000-8000-000000000001', externalOrderId: 'address-optional',
    paymentMode: 'PREPAID', pickup: stop, dropoff: { ...stop, address: '' } };
  const parsed = bookingInput.parse(body);
  assert.equal(parsed.pickup.address, undefined);
  assert.equal(parsed.dropoff.address, '');
  assert.equal(bookingInput.parse({ ...body, pickup: { ...stop, address: 'A' } }).pickup.address, 'A');
});
