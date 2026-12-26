import 'package:captain/src/core/proof_binding.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a proof photo belongs to one order and delivery stage', () {
    bool matches(String? orderId, String? action) => proofMatches(
      capturedOrderId: 'test-order-1',
      currentOrderId: orderId,
      capturedAction: 'picked_up',
      requestedAction: action,
    );
    expect(matches('test-order-1', 'picked_up'), isTrue);
    expect(matches('test-order-2', 'picked_up'), isFalse);
    expect(matches('test-order-1', 'delivered'), isFalse);
    expect(matches(null, 'picked_up'), isFalse);
  });
}
