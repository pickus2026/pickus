import 'package:captain/src/core/delivery_offer_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> offer({bool expired = false}) => {
  'id': 'synthetic-offer',
  'fee': 19.20,
  'deliveryKm': .405,
  'deliveryDistanceSource': 'sandbox_estimate',
  'expiresAt': DateTime.now()
      .add(Duration(minutes: expired ? -1 : 15))
      .toIso8601String(),
  'store': {'name': 'Test Pickup'},
  'customer': {'area': 'Erode'},
};

void main() {
  testWidgets(
    'one tap locks all actions and repeated taps cannot accept twice',
    (tester) async {
      var accepted = 0;
      var rejected = 0;
      var minimized = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DeliveryOfferCard(
              order: offer(),
              onAccept: () => accepted++,
              onReject: () => rejected++,
              onMinimize: () => minimized++,
            ),
          ),
        ),
      );
      final accept = find.byKey(const ValueKey('accept-order'));
      final decline = find.byKey(const ValueKey('decline-order'));
      expect(tester.getSize(accept).width, tester.getSize(decline).width);
      // The left and right areas of the full-width control are both tappable.
      await tester.tapAt(tester.getTopLeft(accept) + const Offset(12, 30));
      await tester.tapAt(tester.getTopRight(accept) + const Offset(-12, 30));
      await tester.pump();
      expect(accepted, 1);
      expect(find.text('Accepting…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(decline);
      await tester.tap(find.text('Minimize'));
      expect(rejected, 0);
      expect(minimized, 0);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('failed acceptance allows one explicit retry', (tester) async {
    var accepted = 0;
    var busy = false;
    String? error;
    late StateSetter update;
    final order = offer();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (_, set) {
              update = set;
              return DeliveryOfferCard(
                order: order,
                accepting: busy,
                error: error,
                onAccept: () {
                  accepted++;
                  update(() {
                    busy = true;
                    error = null;
                  });
                },
                onReject: () {},
                onMinimize: () {},
              );
            },
          ),
        ),
      ),
    );
    await tester.tap(find.text('Accept Order'));
    await tester.pump();
    expect(accepted, 1);
    update(() {
      busy = false;
      error = 'Connection unavailable. Please retry.';
    });
    await tester.pump();
    expect(find.text('Connection unavailable. Please retry.'), findsOneWidget);
    await tester.tap(find.text('Accept Order'));
    await tester.pump();
    expect(accepted, 2);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('expired offer cannot be accepted', (tester) async {
    var accepted = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DeliveryOfferCard(
            order: offer(expired: true),
            onAccept: () => accepted++,
            onReject: () {},
            onMinimize: () {},
          ),
        ),
      ),
    );
    expect(find.text('Offer expired'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('accept-order')));
    expect(accepted, 0);
    await tester.pumpWidget(const SizedBox());
  });

  for (final width in [320.0, 430.0]) {
    testWidgets(
      'reference layout fits a $width phone and supports decline/minimize',
      (tester) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var rejected = 0;
        var minimized = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: DeliveryOfferCard(
                order: offer(),
                onAccept: () {},
                onReject: () => rejected++,
                onMinimize: () => minimized++,
              ),
            ),
          ),
        );
        expect(find.text('₹19.20'), findsOneWidget);
        expect(find.text('Approx. 0.405 km'), findsOneWidget);
        expect(tester.takeException(), isNull);
        expect(
          tester.getSize(find.byKey(const ValueKey('accept-order'))).width,
          greaterThan(width - 45),
        );
        await tester.tap(find.text('Decline Order'));
        await tester.drag(find.text('Minimize'), const Offset(-70, 0));
        expect(rejected, 1);
        expect(minimized, 1);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets('quoted road distance overrides estimate', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DeliveryOfferCard(
            order: {...offer(), 'deliveryRouteKm': 38.75, 'deliveryKm': 12.0},
            onAccept: () {},
            onReject: () {},
            onMinimize: () {},
          ),
        ),
      ),
    );
    expect(find.text('38.8 km'), findsOneWidget);
    expect(find.text('12.0 km'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
