import 'dart:async';
import 'package:captain/src/core/captain_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final api = CaptainApi.instance;

  test('simultaneous screen and polling reads share a request without caching later refreshes', () async {
    var calls = 0;
    final gate = Completer<void>();
    await http.runWithClient(() async {
      final a = api.request('GET', '/dashboard');
      final b = api.request('GET', '/dashboard');
      gate.complete();
      await Future.wait([a, b]);
      expect(calls, 1);
      await api.request('GET', '/dashboard');
      expect(calls, 2);
    }, () => MockClient((_) async {
      calls++;
      await gate.future;
      return http.Response('{}', 200);
    }));
  });

  test('late unauthorized response cannot sign out a new session', () async {
    api.token = 'old-session';
    await http.runWithClient(() async {
      await expectLater(api.request('GET', '/captain/me'), throwsA(isA<CaptainApiException>()));
      expect(api.token, 'new-session');
    }, () => MockClient((_) async {
      api.token = 'new-session';
      return http.Response('{"error":"Session expired"}', 401);
    }));
    api.token = null;
  });

  test('read recovers from gateway HTML without clearing session', () async {
    api.token = 'recovery-session';
    var calls = 0;
    await http.runWithClient(() async {
      expect(await api.request('GET', '/dashboard'), {'online': true});
    }, () => MockClient((_) async {
      calls++;
      return calls == 1
          ? http.Response('<html>Bad gateway</html>', 502)
          : http.Response('{"online":true}', 200);
    }));
    expect(calls, 2);
    expect(api.token, 'recovery-session');
    api.token = null;
  });

  test('uncertain order action is never automatically repeated', () async {
    var calls = 0;
    await http.runWithClient(() async {
      await expectLater(api.request('POST', '/orders/test/accept', {}),
          throwsA(isA<CaptainApiException>().having((e) => e.isNetwork, 'network', true)));
    }, () => MockClient((_) async {
      calls++;
      throw http.ClientException('Connection reset');
    }));
    expect(calls, 1);
  });

  test('interrupted document upload explains retry without repeating the upload', () async {
    var calls = 0;
    await http.runWithClient(() async {
      await expectLater(api.uploadKycDocument('identity', [1, 2, 3], 'id.jpg'),
          throwsA(isA<CaptainApiException>()
              .having((e) => e.isNetwork, 'network', true)
              .having((e) => e.message, 'message', contains('Completed uploads are kept'))));
    }, () => MockClient((_) async {
      calls++;
      throw http.ClientException('Connection reset');
    }));
    expect(calls, 1);
  });

  test('gateway HTML during document upload gives a readable error', () async {
    await http.runWithClient(() async {
      await expectLater(api.uploadKycDocument('identity', [1, 2, 3], 'id.jpg'),
          throwsA(isA<CaptainApiException>().having(
              (e) => e.message, 'message', contains('could not be confirmed'))));
    }, () => MockClient((_) async => http.Response('<html>Gateway timeout</html>', 504)));
  });
}
