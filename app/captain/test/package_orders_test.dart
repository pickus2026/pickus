import 'dart:async';
import 'dart:convert';

import 'package:captain/src/app.dart';
import 'package:captain/src/core/captain_api.dart';
import 'package:captain/src/features/order_request/package_orders_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> _offer(String id, String shop) => {
  'id': id,
  'status': 'requested',
  'createdAt': DateTime.now().toIso8601String(),
  'store': {'name': shop, 'address': '42 Main Road'},
  'customer': {
    'name': 'Private Name',
    'address': 'Private address',
    'area': 'Adyar',
  },
  'pickupRouteKm': 1.8,
  'deliveryRouteKm': 6.2,
  'estimatedMinutes': 18,
};

void main() {
  testWidgets('sandbox list shows its quoted approximate delivery distance', (
    tester,
  ) async {
    final order = _offer('sandbox-1', 'Test Pharmacy')
      ..remove('deliveryRouteKm')
      ..['deliveryKm'] = 2.12;
    await tester.pumpWidget(
      MaterialApp(
        home: PackageOrdersView(
          orders: [order],
          online: true,
          loading: false,
          error: null,
          pendingOrderId: null,
          changingAvailability: false,
          onRefresh: () async {},
          onGoOnline: () {},
          onPick: (_) {},
          navigate: (_) {},
        ),
      ),
    );
    await tester.tap(find.text('Test Pharmacy'));
    await tester.pumpAndSettle();
    expect(find.text('Approximate Delivery Distance'), findsOneWidget);
    expect(find.text('2.1 km'), findsOneWidget);
  });
  testWidgets('orders pause when precise GPS is unavailable', (tester) async {
    CaptainApi.instance.locationStatus.value =
        'Orders paused: precise GPS is unavailable.';
    addTearDown(() => CaptainApi.instance.locationStatus.value = null);
    await tester.pumpWidget(
      MaterialApp(
        home: PackageOrdersView(
          orders: const [],
          online: true,
          loading: false,
          error: null,
          pendingOrderId: null,
          changingAvailability: false,
          onRefresh: () async {},
          onGoOnline: () {},
          onPick: (_) {},
          navigate: (_) {},
        ),
      ),
    );
    expect(find.textContaining('Orders paused: precise GPS'), findsOneWidget);
    expect(find.text('Searching for nearby orders...'), findsNothing);
  });
  testWidgets('tabs, offline state, loading, and errors', (tester) async {
    var wentOnline = false;
    Future<void> render({
      bool online = false,
      bool loading = false,
      Object? error,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: PackageOrdersView(
            orders: const [],
            online: online,
            loading: loading,
            error: error,
            pendingOrderId: null,
            changingAvailability: false,
            onRefresh: () async {},
            onGoOnline: () => wentOnline = true,
            onPick: (_) {},
            navigate: (_) {},
          ),
        ),
      );
      await tester.pump();
    }

    await render(loading: true);
    expect(find.bySemanticsLabel('Loading orders...'), findsOneWidget);
    await render();
    expect(find.text('No Orders Yet'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.tap(find.text('Go Online'));
    expect(wentOnline, isTrue);
    await tester.tap(find.text('Passengers'));
    await tester.pumpAndSettle();
    expect(find.text('Coming Soon!'), findsOneWidget);
    expect(find.text('Launching Soon'), findsOneWidget);
    expect(find.text('Pick Order'), findsNothing);
    await tester.tap(find.text('Packages'));
    await tester.pumpAndSettle();
    CaptainApi.instance.locationStatus.value =
        'Nearby orders: within 5.0 km of pickup.';
    await render(online: true);
    expect(find.text('Searching for nearby orders...'), findsOneWidget);
    CaptainApi.instance.locationStatus.value = null;

    for (final (error, title) in [
      (
        const CaptainApiException('No network', isNetwork: true),
        'No internet connection',
      ),
      (
        const CaptainApiException('Server down', statusCode: 503),
        'Server is unavailable',
      ),
      (
        const CaptainApiException('Session expired', statusCode: 401),
        'Session expired',
      ),
    ]) {
      await render(error: error);
      expect(find.text(title), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    }
  });

  for (final width in [320.0, 600.0]) {
    testWidgets('order accordion, route values and privacy at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final first = _offer('1', 'CityCare Pharmacy');
      final second = _offer('2', 'FreshMart')
        ..remove('pickupRouteKm')
        ..remove('deliveryRouteKm')
        ..['pickupKm'] = 99
        ..['pickupDistanceStatus'] = width == 320
            ? 'permission_denied'
            : 'location_off';
      String? picked;
      Future<void> render(
        List<Map<String, dynamic>> orders, {
        String? pending,
      }) async {
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(disableAnimations: width == 600),
              child: child!,
            ),
            home: PackageOrdersView(
              orders: orders,
              online: true,
              loading: false,
              error: null,
              pendingOrderId: pending,
              changingAvailability: false,
              onRefresh: () async {},
              onGoOnline: () {},
              onPick: (id) => picked = id,
              navigate: (_) {},
              bottomClearance: 100,
            ),
          ),
        );
        await tester.pump();
      }

      await render([first, second]);
      expect(find.text('Available Package Orders (2)'), findsOneWidget);
      expect(find.text('Pick Order'), findsNothing);
      expect(find.text('1.8 km away'), findsOneWidget);
      expect(find.text('99 km away'), findsNothing);
      await tester.tap(find.text('CityCare Pharmacy'));
      await tester.pumpAndSettle();
      expect(find.text('6.2 km'), findsOneWidget);
      expect(find.text('18 min'), findsOneWidget);
      expect(find.text('42 Main Road'), findsOneWidget);
      expect(find.text('Adyar'), findsOneWidget);
      expect(find.text('Private Name'), findsNothing);
      expect(find.text('Private address'), findsNothing);
      final pick = find.ancestor(
        of: find.text('Pick Order'),
        matching: find.byWidgetPredicate((widget) => widget is FilledButton),
      );
      await tester.ensureVisible(pick);
      await tester.tap(pick);
      expect(picked, '1');

      await render([first, second], pending: '1');
      final pending = find.ancestor(
        of: find.text('Picking order...'),
        matching: find.byWidgetPredicate((widget) => widget is FilledButton),
      );
      expect(tester.widget<FilledButton>(pending).onPressed, isNull);
      await render([first, second]);
      expect(pick, findsOneWidget);
      await tester.ensureVisible(find.text('FreshMart'));
      await tester.tap(find.text('FreshMart'));
      await tester.pumpAndSettle();
      expect(find.text('6.2 km'), findsNothing);
      expect(
        find.text(
          width == 320
              ? 'Location permission needed'
              : 'Location is turned off',
        ),
        findsOneWidget,
      );
      expect(pick, findsOneWidget);
      await tester.ensureVisible(find.text('FreshMart').first);
      await tester.tap(find.text('FreshMart').first);
      await tester.pumpAndSettle();
      expect(pick, findsNothing);
      await render([second]);
      expect(find.text('Available Package Orders (1)'), findsOneWidget);
      expect(find.text('CityCare Pharmacy'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('existing API polling and acceptance flow', (tester) async {
    const locationChannel = MethodChannel('flutter.baseflow.com/geolocator');
    const batteryChannel = MethodChannel('com.rydo.captain/battery');
    const overlayChannel = MethodChannel('com.rydo.captain/overlay');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(batteryChannel, (_) async => 50);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(overlayChannel, (_) async => true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(locationChannel, (call) async {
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
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(locationChannel, null);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(batteryChannel, null);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(overlayChannel, null);
      api.token = null;
      api.currentOrderId = null;
    });
    api.token = 'test-token';
    final offers = [_offer('1', 'CityCare Pharmacy')];
    final conflicts = Completer<void>();
    var online = false;
    var acceptCalls = 0;
    var pollCalls = 0;
    final client = MockClient((request) async {
      final path = request.url.path;
      if (path == '/api/v1/captain/dispatch') {
        return http.Response(
          jsonEncode({
            'online': online,
            'radiusEnabled': true,
            'radiusMeters': 5000,
          }),
          200,
        );
      }
      if (path == '/api/v1/captain/location') {
        return http.Response('{"ok":true}', 200);
      }
      if (path == '/api/v1/dashboard') {
        return http.Response(jsonEncode({'online': online}), 200);
      }
      if (path == '/api/v1/captain/availability' && request.method == 'PATCH') {
        online = jsonDecode(request.body)['online'] == true;
        return http.Response(jsonEncode({'online': online}), 200);
      }
      if (path == '/api/v1/orders' &&
          request.url.queryParameters['status'] == 'requested') {
        pollCalls++;
        return http.Response(jsonEncode(online ? offers : []), 200);
      }
      if (path == '/api/v1/orders/1/actions/accepted') {
        acceptCalls++;
        await conflicts.future;
        offers.removeWhere((order) => order['id'] == '1');
        return http.Response(
          jsonEncode({'error': 'Order already accepted by another captain'}),
          409,
        );
      }
      if (path == '/api/v1/orders/2/actions/accepted') {
        acceptCalls++;
        offers.clear();
        return http.Response('{}', 200);
      }
      if (path == '/api/v1/orders/2') {
        return http.Response(
          jsonEncode(_offer('2', 'FreshMart')..['status'] = 'accepted'),
          200,
        );
      }
      return http.Response('{}', 404);
    });

    await http.runWithClient(() async {
      await tester.pumpWidget(const CaptainApp(showSplash: false));
      Navigator.of(
        tester.element(find.byType(Scaffold).first),
      ).pushNamed('/order_request');
      await tester.pumpAndSettle();
      expect(find.text('Available Package Orders (0)'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      // The global offer host may poll offline, but no offers are shown.
      expect(find.text('Available Package Orders (0)'), findsOneWidget);
      await tester.ensureVisible(find.text('Go Online'));
      await tester.pump();
      await tester.tap(find.text('Go Online'));
      await tester.pumpAndSettle();
      expect(find.text('Available Package Orders (1)'), findsOneWidget);
      await tester.ensureVisible(find.text('Passengers'));
      await tester.pump();
      final before = pollCalls;
      await tester.tap(find.text('Passengers'));
      await tester.pump();
      expect(find.text('Coming Soon!'), findsOneWidget);
      await tester.tap(find.text('Packages'));
      await tester.pump();
      expect(pollCalls, before);

      await tester.tap(find.text('CityCare Pharmacy'));
      await tester.pumpAndSettle();
      offers[0]['pickupRouteKm'] = 1.3;
      offers.add(_offer('2', 'FreshMart'));
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Available Package Orders (2)'), findsOneWidget);
      expect(find.text('1.3 km away'), findsOneWidget);
      expect(find.text('6.2 km'), findsOneWidget);

      final pick = find.ancestor(
        of: find.text('Pick Order'),
        matching: find.byWidgetPredicate((widget) => widget is FilledButton),
      );
      await tester.ensureVisible(pick);
      await tester.tap(pick);
      await tester.pump();
      final pending = find.ancestor(
        of: find.text('Picking order...'),
        matching: find.byWidgetPredicate((widget) => widget is FilledButton),
      );
      expect(tester.widget<FilledButton>(pending).onPressed, isNull);
      expect(acceptCalls, 1);
      conflicts.complete();
      await tester.pumpAndSettle();
      expect(find.text('This order is no longer available.'), findsOneWidget);
      expect(find.text('CityCare Pharmacy'), findsNothing);
      expect(find.text('Available Package Orders (1)'), findsOneWidget);

      // Let the conflict snackbar close before tapping the next order beneath it.
      await tester.pump(const Duration(seconds: 8));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('FreshMart'));
      await tester.tap(find.text('FreshMart'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(pick);
      await tester.tap(pick);
      await tester.pumpAndSettle();
      expect(api.currentOrderId, '2');
      expect(acceptCalls, 2);
      expect(find.text('Delivery Task'), findsWidgets);
    }, () => client);
  }, skip: !CaptainApi.instance.enabled);
}
