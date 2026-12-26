import 'package:captain/src/core/captain_api.dart';
import 'package:captain/src/core/order_offer_host.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('native acceptance retries verification and opens delivery once', (
    tester,
  ) async {
    const overlay = MethodChannel('com.rydo.captain/overlay');
    const alert = MethodChannel('com.rydo.captain/order_alert');
    const location = MethodChannel('flutter.baseflow.com/geolocator');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    String? pending = 'native-order';
    var acknowledgments = 0;
    var ready = false;
    var destinations = 0;
    final calls = <String>[];
    messenger.setMockMethodCallHandler(overlay, (call) async {
      calls.add(call.method);
      if (call.method == 'takeAcceptedOrder') return pending;
      if (call.method == 'acknowledgeAcceptedOrder') {
        expect(call.arguments, pending);
        acknowledgments++;
        pending = null;
      }
      return call.method == 'setOnline' ? true : null;
    });
    messenger.setMockMethodCallHandler(alert, (_) async => null);
    messenger.setMockMethodCallHandler(location, (call) async {
      if (call.method == 'isLocationServiceEnabled') return true;
      if (call.method == 'checkPermission') return 2;
      return null;
    });
    final api = CaptainApi.instance;
    api.token = 'native-session';
    api.currentOrderId = null;
    addTearDown(() {
      api.token = null;
      api.currentOrderId = null;
      messenger.setMockMethodCallHandler(overlay, null);
      messenger.setMockMethodCallHandler(alert, null);
      messenger.setMockMethodCallHandler(location, null);
    });
    final client = MockClient((request) async {
      calls.add('${request.url.path}:$ready');
      if (request.url.path.endsWith('/orders/native-order')) {
        return ready
            ? http.Response(
                '{"id":"native-order","captainId":"rider","status":"accepted"}',
                200,
              )
            : http.Response('{"error":"Temporarily unavailable"}', 503);
      }
      if (request.url.path.endsWith('/orders')) return http.Response('[]', 200);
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
            '/order_details': (_) {
              destinations++;
              return const Scaffold(body: Text('Assigned delivery'));
            },
          },
        ),
      );
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(acknowledgments, 0);
      expect(pending, 'native-order');
      expect(find.text('Assigned delivery'), findsNothing);
      ready = true;
      await tester.pump(const Duration(seconds: 2));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Assigned delivery'), findsOneWidget, reason: calls.join(', '));
      expect(api.currentOrderId, 'native-order');
      expect(acknowledgments, 1);
      await tester.pump(const Duration(seconds: 4));
      expect(destinations, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }, () => client);
  });
}
