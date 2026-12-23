import { test } from 'node:test';
import assert from 'node:assert/strict';
import { priceRoute } from '../src/delivery/pricing.js';

test('road fare respects included km, paise rounding, commission and incentive', async () => {
  const keys = ['GOOGLE_MAPS_API_KEY', 'DELIVERY_OSRM_URL', 'DELIVERY_CENTER_LAT', 'DELIVERY_CENTER_LNG', 'DELIVERY_RADIUS_KM'];
  const previous = keys.map(k => process.env[k]);
  const originalFetch = globalThis.fetch;
  let distance = 1000;
  try {
    for (const k of keys) delete process.env[k];
    process.env.GOOGLE_MAPS_API_KEY = 'test-key';
    globalThis.fetch = async () => new Response(JSON.stringify({ routes: [{ distanceMeters: distance, duration: '100s', polyline: { encodedPolyline: 'abc' } }] }));
    const pricing: any = { enabled: true, taxIncluded: true, baseFeePaise: 5000, includedMeters: 2000, perKmPaise: 1000, minimumFeePaise: 5000, commissionPercent: 20, nightChargePaise: 0, incentivePaise: 0, version: 1 };
    for (const [meters, fare, rider] of [[1000, 5000, 4000], [2000, 5000, 4000], [2001, 5001, 4001], [4925, 7925, 6340], [6987, 9987, 7990], [38750, 41750, 33400]]) {
      distance = meters;
      const result = await priceRoute('live', { latitude: 11.305811, longitude: 77.703288 }, { latitude: 11.3391202, longitude: 77.7105902 }, pricing);
      assert.equal(result.farePaise, fare);
      assert.equal(result.captainFeePaise, rider);
      assert.equal(result.distanceMeters, meters);
      assert.equal(result.distanceSource, 'road_route');
    }
    distance = 6987;
    pricing.incentivePaise = 1500;
    const bonus = await priceRoute('live', { latitude: 11.305811, longitude: 77.703288 }, { latitude: 11.3391202, longitude: 77.7105902 }, pricing);
    assert.equal(bonus.farePaise, 9987);
    assert.equal(bonus.captainFeePaise, 9490);
  } finally {
    globalThis.fetch = originalFetch;
    keys.forEach((k, i) => { if (previous[i] === undefined) delete process.env[k]; else process.env[k] = previous[i]; });
  }
});
