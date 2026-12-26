import 'dart:async';
import 'dart:convert';
import 'package:captain/src/core/captain_api.dart';
import 'package:captain/src/core/order_offer_host.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  for (final success in [true, false]) {
    testWidgets(
      'single tap waits for backend ${success ? "success before navigation" : "conflict without navigation"}',
      (tester) async {
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        const location = MethodChannel('flutter.baseflow.com/geolocator');
        const battery = MethodChannel('com.rydo.captain/battery');
        const overlay = MethodChannel('com.rydo.captain/overlay');
        const alert = MethodChannel('com.rydo.captain/order_alert');
        messenger.setMockMethodCallHandler(battery, (_) async => 50);
        messenger.setMockMethodCallHandler(
          overlay,
          (call) async => call.method == 'setOnline' ? true : null,
        );
        messenger.setMockMethodCallHandler(alert, (_) async => null);
        messenger.setMockMethodCallHandler(location, (call) async {
          if (call.method == 'isLocationServiceEnabled') return true;
          if (call.method == 'checkPermission') return 2;
          if (call.method == 'getCurrentPosition') {
            return {
              'latitude': 13.0,
              'longitude': 80.0,
              'accuracy': 10.0,
              'timestamp': DateTime.now().millisecondsSinceEpoch,
              'altitude': 0.0,
              'altitude_accuracy': 0.0,
              'heading': 0.0,
              'heading_accuracy': 0.0,
              'speed': 0.0,
              'speed_accuracy': 0.0,
            };
          }
          return null;
        });
        final api = CaptainApi.instance;
        api.token = 'synthetic-$success';
        api.currentOrderId = null;
        api.availabilityChanges.value = true;
        addTearDown(() {
          api.token = null;
          api.currentOrderId = null;
          api.availabilityChanges.value = null;
          for (final channel in [location, battery, overlay, alert]) {
            messenger.setMockMethodCallHandler(channel, null);
          }
        });
        final response = Completer<http.Response>();
        var requests = 0;
        var offered = true;
        final order = {
          'id': 'synthetic-order',
          'status': 'requested',
          'fee': 19.2,
          'expiresAt': DateTime.now()
              .add(const Duration(minutes: 15))
              .toIso8601String(),
        };
        final client = MockClient((request) async {
          if (request.url.path == '/api/v1/orders') {
            return http.Response(jsonEncode(offered ? [order] : []), 200);
          }
          if (request.url.path == '/api/v1/captain/dispatch') {
            return http.Response('{"online":true}', 200);
          }
          if (request.url.path ==
              '/api/v1/orders/synthetic-order/actions/accepted') {
            expect(request.method, 'POST');
            requests++;
            return response.future;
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
              home: const Scaffold(body: Text('Home')),
              routes: {
                '/order_details': (_) =>
                    const Scaffold(body: Text('Assigned delivery')),
              },
            ),
          );
          for (var i = 0; i < 8; i++) {
            await tester.pump(const Duration(milliseconds: 50));
          }
          final accept = find.byKey(const ValueKey('accept-order'));
          expect(accept, findsOneWidget);
          await tester.tap(accept);
          await tester.tap(accept);
          for (var i = 0; i < 8; i++) {
            await tester.pump(const Duration(milliseconds: 50));
          }
          expect(requests, 1);
          expect(find.text('Accepting…'), findsOneWidget);
          expect(find.text('Assigned delivery'), findsNothing);
          offered = false;
          response.complete(
            success
                ? http.Response('{"status":"accepted"}', 200)
                : http.Response(
                    '{"error":"Order is no longer available"}',
                    409,
                  ),
          );
          for (var i = 0; i < 10; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(requests, 1);
          expect(
            find.text('Assigned delivery'),
            success ? findsOneWidget : findsNothing,
          );
          expect(api.currentOrderId, success ? 'synthetic-order' : null);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        }, () => client);
      },
    );
  }
}
