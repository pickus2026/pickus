import 'package:captain/src/core/offer_time.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('offer countdown uses the actual deadline and expires at zero', () {
    final now = DateTime.utc(2026, 12, 26, 10);
    final expiry = now
        .add(const Duration(minutes: 14, seconds: 59))
        .toIso8601String();
    expect(offerCountdown(offerSecondsRemaining(expiry, now)), '14:59');
    expect(
      offerSecondsRemaining(expiry, now.add(const Duration(minutes: 15))),
      0,
    );
    expect(offerSecondsRemaining('invalid', now), 0);
  });
}
