import 'package:captain/src/core/delivery_offer_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('accept tap shows loading and disables actions', (tester) async {
    var accepted = 0;
    var busy = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, update) => DeliveryOfferCard(
              order: {
                'id': 'one',
                'expiresAt': DateTime.now()
                    .add(const Duration(minutes: 1))
                    .toIso8601String(),
              },
              accepting: busy,
              onAccept: () {
                accepted++;
                update(() => busy = true);
              },
              onMinimize: () {},
              onReject: () {},
            ),
          ),
        ),
      ),
    );
    final label = find.text('Accept Order');
    final control = find
        .ancestor(of: label, matching: find.byType(GestureDetector))
        .first;
    expect(
      tester.getCenter(label).dx,
      closeTo(tester.getCenter(control).dx, 1),
    );
    await tester.tap(label);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.text('Accepting…'));
    await tester.pump();
    expect(accepted, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'offer fits a narrow phone and requires a completed accept swipe',
    (tester) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var accepted = 0;
      var minimized = 0;
      var rejected = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: DeliveryOfferCard(
                order: {
                  'id': 'offer-1',
                  'fee': 65.99,
                  'deliveryRouteKm': 2.4,
                  'expiresAt': DateTime.now()
                      .add(const Duration(minutes: 1))
                      .toIso8601String(),
                  'store': {'name': 'Test pickup'},
                  'customer': {'area': 'Erode'},
                },
                onAccept: () => accepted++,
                onMinimize: () => minimized++,
                onReject: () => rejected++,
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('₹65.99'), findsOneWidget);
      final slider = find.text('Accept Order');
      await tester.drag(slider, const Offset(30, 0));
      await tester.pump();
      expect(accepted, 0);
      await tester.drag(slider, const Offset(260, 0));
      await tester.pump();
      expect(accepted, 1);
      await tester.tap(find.text('Minimize'));
      expect(minimized, 1);
      await tester.tap(find.text('Cancel'));
      expect(rejected, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('far offer shows the quoted road distance', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: DeliveryOfferCard(
          order: {
            'id': 'far-offer',
            'deliveryRouteKm': 38.75,
            'deliveryKm': 12.0,
            'deliveryDistanceSource': 'road_route',
            'expiresAt': DateTime.now()
                .add(const Duration(minutes: 1))
                .toIso8601String(),
          },
          onAccept: () {},
          onMinimize: () {},
          onReject: () {},
        ),
      ),
    ));
    expect(find.text('Delivery distance'), findsOneWidget);
    expect(find.text('38.8 km'), findsOneWidget);
    expect(find.text('12.0 km'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
