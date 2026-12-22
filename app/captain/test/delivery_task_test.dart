import 'package:captain/src/core/captain_api.dart';
import 'package:captain/src/app.dart';
import 'package:captain/src/core/phone_call.dart';
import 'package:captain/src/features/order_details/delivery_task_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('phone links only accept ordinary phone numbers', () {
    expect(normalizedPhone('+91 (98765) 43210'), '+919876543210');
    expect(normalizedPhone('tel:12345678'), isNull);
    expect(normalizedPhone('*123#'), isNull);
    expect(normalizedPhone(null), isNull);
  });
  for (final width in [320.0, 382.0]) {
    testWidgets('expanded task shows full partner ID at width $width', (tester) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(MaterialApp(home: DeliveryTaskView(
        order: const {'id': '852b42e9-40ba-47e6-a97e-c872bbcfe111', 'externalOrderId': 'UR-11111-1', 'status': 'accepted', 'store': {'name': 'Medical Shop', 'address': 'A long street address near the pharmacy in Erode'}},
        loading: false, demo: false, navigate: (_) {}, refresh: () async {},
      )));
      await tester.pumpAndSettle();
      expect(find.text('Order #UR-11111-1'), findsOneWidget);
      await tester.ensureVisible(find.text('Go to Pickup').last);
      final action = find.ancestor(of: find.text('Go to Pickup').last, matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton)).first;
      expect(tester.getSize(action).height, greaterThanOrEqualTo(58));
      expect(tester.takeException(), isNull);
    });
    testWidgets('delivery task fits width $width and preserves actions', (tester) async {
      tester.view.physicalSize = Size(width, 750);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const CaptainApp(showSplash: false));
      Navigator.of(tester.element(find.byType(Scaffold).first)).pushNamed('/order_details');
      await tester.pumpAndSettle();
      expect(find.text('Delivery Task'), findsOneWidget);
      expect(find.text('Order #ORD-98214'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Call').first);
      await tester.tap(find.text('Call').first);
      await tester.pumpAndSettle();
      expect(find.text('No contact number is available for this stop.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Package Details'));
      await tester.tap(find.text('Package Details'));
      await tester.pumpAndSettle();
      expect(find.text('Payment: Prepaid'), findsOneWidget);
      await tester.ensureVisible(find.text('Go to Pickup').last);
      await tester.tap(find.text('Go to Pickup').last);
      await tester.pumpAndSettle();
      expect(find.text('Pickup Navigation'), findsWidgets);
      expect(tester.takeException(), isNull);
    }, skip: CaptainApi.instance.enabled);
  }
  testWidgets('picked-up orders continue toward the customer', (tester) async {
    String? route;
    await tester.pumpWidget(MaterialApp(home: DeliveryTaskView(order: const {'id': 'test', 'status': 'picked_up'}, loading: false, demo: false, navigate: (value) => route = value, refresh: () async {})));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Continue to Customer'));
    await tester.tap(find.text('Continue to Customer'));
    expect(route, 'delivery_navigation');
  });
  testWidgets('shows quoted total distance for a test order', (tester) async {
    await tester.pumpWidget(MaterialApp(home: DeliveryTaskView(
      order: const {'id': 'sample', 'status': 'accepted', 'deliveryKm': 0.1},
      loading: false, demo: false, navigate: (_) {}, refresh: () async {},
    )));
    await tester.pumpAndSettle();
    expect(find.text('0.10 km'), findsOneWidget);
  });
}
