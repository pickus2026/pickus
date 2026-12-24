import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:captain/src/core/captain_api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.rydo.captain/battery');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.android);
  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test('battery below 10 percent blocks online and order acceptance gate', () async {
    messenger.setMockMethodCallHandler(channel, (_) async => 9);
    await expectLater(CaptainApi.instance.requireSufficientBattery(),
        throwsA(isA<CaptainApiException>().having((e) => e.message, 'message', contains('Your battery is low'))));
  });

  test('battery at 10 percent passes the gate', () async {
    messenger.setMockMethodCallHandler(channel, (_) async => 10);
    await CaptainApi.instance.requireSufficientBattery();
  });
}
