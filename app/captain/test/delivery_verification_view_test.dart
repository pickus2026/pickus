import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:captain/src/features/order_details/delivery_verification_view.dart';

void main() {
  for (final pickup in [true, false]) {
    testWidgets('verification page fits and keeps actions connected: $pickup', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var captured = false;
      var called = false;
      await tester.pumpWidget(
        MaterialApp(
          home: DeliveryVerificationView(
            pickup: pickup,
            photo: null,
            capturing: false,
            submitting: false,
            sealIntact: false,
            onSealChanged: (_) {},
            onPhoto: () => captured = true,
            onConfirm: () {},
            onUnable: () {},
            onCallCustomer: () => called = true,
            onModules: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Take Package Photo'));
      await tester.tap(find.text('Take Package Photo'));
      expect(captured, isTrue);
      if (pickup) {
        expect(find.text('Call Customer'), findsNothing);
      } else {
        await tester.ensureVisible(find.text('Call Customer'));
        await tester.tap(find.text('Call Customer'));
        expect(called, isTrue);
      }
      expect(
        find.text(pickup ? 'Confirm Pickup' : 'Complete Delivery').last,
        findsOneWidget,
      );
    });
  }
}
