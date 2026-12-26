import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:captain/src/features/order_details/pickup_navigation_view.dart';

void main() {
  testWidgets('customer address expands while the map stays visible', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(home: PickupNavigationView(
      orderId: '',
      pickup: false,
      destination: const {
        'name': 'Customer', 'address': '12 Long Street, Second Floor',
        'area': 'Erode', 'plusCode': '7J3V8P2J+2C',
      },
      positionReader: () async => throw Exception('GPS unavailable'),
      onArrived: () async {},
      onModules: () {},
    )));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Customer location'), findsOneWidget);
    expect(find.text('12 Long Street, Second Floor, Erode, 7J3V8P2J+2C'), findsNothing);
    await tester.tap(find.text('Customer location'));
    await tester.pump();
    expect(find.text('12 Long Street, Second Floor, Erode, 7J3V8P2J+2C'), findsOneWidget);
    expect(find.text('Destination coordinates are unavailable.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Customer location'));
    await tester.pump();
    expect(find.text('12 Long Street, Second Floor, Erode, 7J3V8P2J+2C'), findsNothing);
  });

  testWidgets('admin-confirmed shop arrival can continue without GPS', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var continued = false;
    await tester.pumpWidget(
      MaterialApp(
        home: PickupNavigationView(
          orderId: '',
          arrivalConfirmed: true,
          destination: const {
            'name': 'Test pickup',
            'latitude': 11.341,
            'longitude': 77.7172,
          },
          positionReader: () async => throw Exception('GPS unavailable'),
          onArrived: () async {
            continued = true;
          },
          onModules: () {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    final button = tester.widget<FilledButton>(
      find.byWidgetPredicate((widget) => widget is FilledButton),
    );
    expect(button.onPressed, isNotNull);
    await tester.ensureVisible(find.text('Reached shop'));
    await tester.tap(find.text('Reached shop'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(continued, isTrue);
  });

  testWidgets('arrival needs nearby accurate GPS and turns green', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var arrived = false;
    const mapsChannel = MethodChannel('com.rydo.captain/google_maps');
    String? navigationUrl;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      mapsChannel,
      (call) async {
        expect(call.method, 'openDirections');
        navigationUrl = call.arguments as String;
        return true;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        mapsChannel,
        null,
      ),
    );
    var latitude = 11.351;
    var accuracy = 20.0;
    var age = Duration.zero;
    await tester.pumpWidget(
      MaterialApp(
        home: PickupNavigationView(
          orderId: '',
          positionReader: () async => Position(
            latitude: latitude,
            longitude: 77.7172,
            timestamp: DateTime.now().subtract(age),
            accuracy: accuracy,
            altitude: 0,
            altitudeAccuracy: 0,
            heading: 0,
            headingAccuracy: 0,
            speed: 0,
            speedAccuracy: 0,
          ),
          destination: {
            'name': 'Test pickup',
            'address': 'Test pickup, Erode',
            'latitude': 11.341,
            'longitude': 77.7172,
          },
          onArrived: () async {
            arrived = true;
          },
          onModules: () {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Navigate in Google Maps'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      Uri.parse(navigationUrl!).queryParameters['destination'],
      '11.341,77.7172',
    );
    expect(Uri.parse(navigationUrl!).queryParameters['dir_action'], 'navigate');
    expect(arrived, isFalse);
    FilledButton button() => tester.widget<FilledButton>(
      find.byWidgetPredicate((widget) => widget is FilledButton),
    );
    expect(button().onPressed, isNull);
    latitude = 11.341;
    accuracy = 500;
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 100));
    expect(button().onPressed, isNull);
    accuracy = 20;
    age = const Duration(minutes: 3);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 100));
    expect(button().onPressed, isNull);
    age = Duration.zero;
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 100));
    expect(button().onPressed, isNotNull);
    expect(
      button().style!.backgroundColor!.resolve({}),
      const Color(0xFF18A957),
    );
    await tester.ensureVisible(find.text('Reached shop'));
    await tester.tap(find.text('Reached shop'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(arrived, isTrue);
    latitude = 11.351;
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 100));
    // A confirmed arrival stays complete even if the rider subsequently moves.
    expect(button().onPressed, isNotNull);
    expect(tester.takeException(), isNull);
  });
}
