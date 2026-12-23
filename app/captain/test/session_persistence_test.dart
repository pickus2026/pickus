import 'dart:convert';

import 'package:captain/src/core/captain_api.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FlutterSecureStorage.setMockInitialValues({});
  final api = CaptainApi.instance;

  test('reopens a saved session and clears it on logout', () async {
    await api.saveSession('saved-token');
    api.token = null; // Simulate a new app process.

    await http.runWithClient(() async {
      expect(await api.restoreSession(), isTrue);
      expect(api.token, 'saved-token');
      expect((api.lastProfile?['kyc'] as Map?)?['status'], 'approved');
      await api.clearSession();
      expect(await api.restoreSession(), isFalse);
      expect(api.token, isNull);
    }, () => MockClient((request) async {
      expect(request.headers['authorization'], 'Bearer saved-token');
      return http.Response(jsonEncode({'kyc': {'status': 'approved'}}), 200);
    }));
  });

  test('expired saved session is discarded', () async {
    await api.saveSession('expired-token');
    api.token = null;

    await http.runWithClient(() async {
      expect(await api.restoreSession(), isFalse);
      expect(api.token, isNull);
      expect(await api.restoreSession(), isFalse);
    }, () => MockClient((_) async =>
        http.Response(jsonEncode({'error': 'Session expired'}), 401)));
  });

  test('returning launch restores the last screen without waiting for profile', () async {
    await api.saveSession('returning-token');
    await http.runWithClient(() => api.profile(), () => MockClient((_) async =>
        http.Response(jsonEncode({'online': false, 'kyc': {'status': 'submitted'}}), 200)));
    api.token = null;
    api.lastProfile = null;
    var requests = 0;
    await http.runWithClient(() async {
      expect(await api.restoreSession(validate: false), isTrue);
      expect((api.lastProfile?['kyc'] as Map?)?['status'], 'submitted');
      expect(requests, 0);
      await api.clearSession();
    }, () => MockClient((_) async {
      requests++;
      return http.Response('{}', 200);
    }));
  });

  test('expiry keeps a red warning while explicit logout clears the overlay', () async {
    const overlay = MethodChannel('com.rydo.captain/overlay');
    final ended = <bool>[];
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(overlay, (call) async {
      if (call.method == 'sessionEnded') ended.add(call.arguments as bool);
      return call.method == 'setOnline' ? true : null;
    });
    try {
      await api.saveSession('expires-in-background');
      ended.clear();
      await http.runWithClient(() async {
        await expectLater(api.profile(), throwsA(isA<CaptainApiException>()));
      }, () => MockClient((_) async => http.Response('{"error":"Session expired"}', 401)));
      expect(api.token, isNull);
      expect(ended, [true]);
      await api.clearSession();
      expect(ended, [true, false]);
    } finally {
      debugDefaultTargetPlatformOverride = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(overlay, null);
    }
  });
}
