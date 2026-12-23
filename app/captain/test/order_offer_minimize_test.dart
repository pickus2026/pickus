import 'dart:convert';

import 'package:captain/src/core/captain_api.dart';
import 'package:captain/src/core/delivery_offer_card.dart';
import 'package:captain/src/core/module_screen.dart';
import 'package:captain/src/core/order_offer_host.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  for (final screen in ['dashboard', 'order_request']) {
    testWidgets('minimized offer stays available on $screen', (tester) async {
      const location = MethodChannel('flutter.baseflow.com/geolocator');
      const overlay = MethodChannel('com.rydo.captain/overlay');
      final overlayCalls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(overlay, (call) async {
            overlayCalls.add(call);
            return call.method == 'setOnline' ? true : null;
          });
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(location, (call) async {
            if (call.method == 'isLocationServiceEnabled') return true;
            if (call.method == 'checkPermission') return 2;
            return null;
          });
      final api = CaptainApi.instance;
      api.token = 'minimize-$screen';
      api.currentOrderId = null;
      api.availabilityChanges.value = true;
      addTearDown(() {
        api.token = null;
        api.currentOrderId = null;
        api.availabilityChanges.value = null;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(overlay, null);
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(location, null);
      });
      final orders = <Map<String, dynamic>>[
        {
          'id': 'offer-1',
          'status': 'requested',
          'fee': 40,
          'expiresAt': DateTime.now()
              .add(const Duration(minutes: 5))
              .toIso8601String(),
          'store': {
            'name': 'Test pickup',
            'address': 'Simulated pickup, Erode',
          },
          'customer': {'area': 'Erode'},
        },
      ];
      final client = MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/v1/orders') {
          return http.Response(jsonEncode(orders), 200);
        }
        if (path == '/api/v1/dashboard') {
          return http.Response('{"online":true,"environment":"test"}', 200);
        }
        // Location updates are covered separately; keep this test about offers.
        if (path == '/api/v1/captain/dispatch') {
          return http.Response('{}', 200);
        }
        return http.Response('{}', 200);
      });
      await http.runWithClient(() async {
        final navigator = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: navigator,
            builder: (_, child) =>
                OrderOfferHost(navigatorKey: navigator, child: child!),
            home: ModuleScreen(id: screen),
          ),
        );
        for (var frame = 0; frame < 5; frame++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.pump(const Duration(seconds: 2));
        for (var frame = 0; frame < 5; frame++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.byType(DeliveryOfferCard), findsOneWidget);
        expect(overlayCalls.any((call) => call.method == 'offer' &&
            call.arguments['id'] == 'offer-1' && call.arguments['duration'] > 30000), isTrue);
        await tester.ensureVisible(find.text('Minimize'));
        await tester.tap(find.text('Minimize'));
        await tester.pump();
        expect(find.byType(DeliveryOfferCard), findsNothing);
        await tester.pump(const Duration(seconds: 4));
        for (var frame = 0; frame < 5; frame++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.byType(DeliveryOfferCard), findsNothing);
        final available = await tester.runAsync(api.loadAvailableOrders);
        expect(available!.single['id'], 'offer-1');
        if (screen == 'order_request') {
          expect(find.text('Available Package Orders (1)'), findsOneWidget);
          expect(find.text('Test pickup'), findsOneWidget);
        } else {
          expect(find.text('Swipe Right to Accept'), findsOneWidget);
        }
        // A different offer still gets its own popup.
        orders.add({...orders.first, 'id': 'offer-2'});
        await tester.pump(const Duration(seconds: 2));
        for (var frame = 0; frame < 5; frame++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(
          tester
              .widget<DeliveryOfferCard>(find.byType(DeliveryOfferCard))
              .order['id'],
          'offer-2',
        );
        orders.clear();
        await tester.pump(const Duration(seconds: 2));
        for (var frame = 0; frame < 5; frame++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.byType(DeliveryOfferCard), findsNothing);
        expect(await tester.runAsync(api.loadAvailableOrders), isEmpty);
        await tester.pumpWidget(const SizedBox());
      }, () => client);
    });
  }
}
