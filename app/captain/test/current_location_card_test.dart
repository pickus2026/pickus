import 'package:captain/src/core/widgets/current_location_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:captain/src/core/captain_api.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const channel = MethodChannel('flutter.baseflow.com/geolocator');
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => CaptainApi.instance.currentPosition.value = null);

  tearDown(() {
    CaptainApi.instance.currentPosition.value = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('location card reflects automatic backend location updates', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: CurrentLocationCard())),
    );
    final position = Position(
      latitude: 11.519647,
      longitude: 77.436162,
      timestamp: DateTime.now(),
      accuracy: 15,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );
    var addressRequests = 0;
    await tester.runAsync(
      () => http.runWithClient(
        () async {
          CaptainApi.instance.currentPosition.value = position;
          await Future<void>.delayed(const Duration(milliseconds: 20));
        },
        () => MockClient((request) async {
          addressRequests++;
          expect(request.url.path, '/api/v1/captain/location/address');
          return http.Response('{"address":"Perundurai, Tamil Nadu"}', 200);
        }),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('11.519647, 77.436162'), findsOneWidget);
    expect(find.text('Perundurai, Tamil Nadu'), findsOneWidget);
    // A new GPS tick must preserve the address without another lookup.
    CaptainApi.instance.currentPosition.value = Position(
      latitude: position.latitude + 0.00001,
      longitude: position.longitude,
      timestamp: DateTime.now(),
      accuracy: 15,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );
    await tester.pump();
    expect(find.text('Perundurai, Tamil Nadu'), findsOneWidget);
    expect(addressRequests, 1);
    CaptainApi.instance.currentPosition.value = null;
    await tester.pump();
    expect(find.text('11.519647, 77.436162'), findsNothing);
  });

  testWidgets('requests location only on tap and handles disabled GPS', (
    tester,
  ) async {
    var calls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls++;
          if (call.method == 'isLocationServiceEnabled') return false;
          return null;
        });
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: CurrentLocationCard())),
    );
    expect(calls, 0);
    await tester.tap(find.byTooltip('Refresh location'));
    await tester.pumpAndSettle();
    expect(
      find.text('Turn on device location, then try again.'),
      findsOneWidget,
    );
    expect(find.text('Open settings'), findsOneWidget);
  });

  testWidgets('permanently denied permission offers settings', (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'isLocationServiceEnabled') return true;
          if (call.method == 'checkPermission') return 1;
          return null;
        });
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: CurrentLocationCard())),
    );
    await tester.tap(find.byTooltip('Refresh location'));
    await tester.pumpAndSettle();
    expect(
      find.text('Allow location access in app settings, then try again.'),
      findsOneWidget,
    );
  });
}
