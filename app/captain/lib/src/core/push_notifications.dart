import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'captain_api.dart';

class PushNotifications with WidgetsBindingObserver {
  PushNotifications._();
  static final instance = PushNotifications._();
  bool _started = false;
  String? _registeredToken;
  String? _registeredSession;
  bool _syncing = false;
  bool _syncAgain = false;
  DateTime? _registeredAt;
  Timer? _retry;
  final connectionStatus = ValueNotifier<String>('Connecting notifications…');

  bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> start(
    GlobalKey<NavigatorState> navigatorKey,
    GlobalKey<ScaffoldMessengerState> messengerKey,
  ) async {
    if (!_supported || _started || Firebase.apps.isEmpty) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    Timer.periodic(const Duration(minutes: 1), (_) => unawaited(sync()));
    FirebaseMessaging.onMessage.listen((message) {
      final notification = message.notification;
      final text = [
        notification?.title,
        notification?.body,
      ].whereType<String>().where((part) => part.isNotEmpty).join(' — ');
      if (text.isNotEmpty) {
        messengerKey.currentState?.showSnackBar(SnackBar(content: Text(text)));
      }
    });
    FirebaseMessaging.onMessageOpenedApp.listen(
      (_) => navigatorKey.currentState?.pushNamed('/notifications'),
    );
    // The server currently sends to FCM registration tokens.
    // ignore: deprecated_member_use
    FirebaseMessaging.instance.onTokenRefresh.listen((_) => unawaited(sync(force: true)));
    try {
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => navigatorKey.currentState?.pushNamed('/notifications'),
        );
      }
    } catch (_) {}
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_requestPermissionAndSync());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(sync(force: true));
  }

  Future<void> _requestPermissionAndSync() async {
    try {
      await FirebaseMessaging.instance.requestPermission();
    } catch (_) {
      // The user can retry from Settings if the platform prompt is unavailable.
    }
    await sync(force: true);
  }

  Future<void> reconnect() => _requestPermissionAndSync();

  Future<String?> deviceTokenForTesting() async {
    if (!_supported || Firebase.apps.isEmpty) return null;
    final permission = await FirebaseMessaging.instance.requestPermission();
    if (permission.authorizationStatus != AuthorizationStatus.authorized &&
        permission.authorizationStatus != AuthorizationStatus.provisional) {
      return null;
    }
    // The backend currently stores FCM registration tokens for Admin SDK send().
    // ignore: deprecated_member_use
    final token = await FirebaseMessaging.instance.getToken();
    unawaited(sync(force: true));
    return token;
  }

  Future<void> sync({bool force = false}) async {
    final session = CaptainApi.instance.token;
    if (!_supported || Firebase.apps.isEmpty) {
      connectionStatus.value = 'Push notifications are unavailable in this build.';
      return;
    }
    if (session == null) {
      connectionStatus.value = 'Sign in to connect notifications.';
      return;
    }
    if (_syncing) {
      _syncAgain = true;
      return;
    }
    _syncing = true;
    _retry?.cancel();
    try {
      final permission = await FirebaseMessaging.instance
          .getNotificationSettings().timeout(const Duration(seconds: 15));
      if (permission.authorizationStatus != AuthorizationStatus.authorized &&
          permission.authorizationStatus != AuthorizationStatus.provisional) {
        connectionStatus.value = 'Allow notifications in phone settings.';
        return;
      }
      await FirebaseMessaging.instance.setAutoInitEnabled(true)
          .timeout(const Duration(seconds: 15));
      if (defaultTargetPlatform == TargetPlatform.iOS &&
          await FirebaseMessaging.instance.getAPNSToken() == null) {
        throw StateError('Apple push registration is still pending. Retrying…');
      }
      // The backend currently stores FCM registration tokens for Admin SDK send().
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken()
          .timeout(const Duration(seconds: 20));
      if (CaptainApi.instance.token != session) return;
      if (token == null || token.isEmpty) {
        throw StateError('Waiting for a notification token. Retrying…');
      }
      if (!force && _registeredToken == token && _registeredSession == session &&
          _registeredAt != null && DateTime.now().difference(_registeredAt!) < const Duration(minutes: 5)) {
        return;
      }
      connectionStatus.value = 'Connecting this phone…';
      final response = await http
          .post(
            Uri.parse(
              '${CaptainApi.baseUrl}/api/v1/captain/devices/register-token',
            ),
            headers: {
              'Authorization': 'Bearer $session',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'token': token,
              'platform': defaultTargetPlatform == TargetPlatform.iOS
                  ? 'IOS'
                  : 'ANDROID',
            }),
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 200 && CaptainApi.instance.token == session) {
        _registeredToken = token;
        _registeredSession = session;
        _registeredAt = DateTime.now();
        final body = jsonDecode(response.body);
        connectionStatus.value = body is Map && body['notificationsEnabled'] == false
            ? 'Phone connected. Notifications are turned off in app settings.'
            : 'This phone is connected for notifications.';
      } else if (CaptainApi.instance.token == session) {
        if (response.statusCode == 401) {
          throw StateError('Sign in again to connect notifications.');
        }
        throw StateError('Could not register this phone (${response.statusCode}). Retrying…');
      }
    } catch (error) {
      if (CaptainApi.instance.token == session) {
        connectionStatus.value = error is StateError ? error.message
            : error is FirebaseException
            ? 'Notification setup failed (${error.code}). Tap reconnect to retry.'
            : 'Notification connection failed. Check internet and retry.';
        _retry = Timer(const Duration(seconds: 15), () => unawaited(sync(force: true)));
      }
    } finally {
      _syncing = false;
      if (_syncAgain || CaptainApi.instance.token != session) {
        _syncAgain = false;
        unawaited(sync(force: true));
      }
    }
  }

  Future<void> unregister() async {
    final token = _registeredToken;
    final session = _registeredSession;
    _registeredToken = null;
    _registeredSession = null;
    _registeredAt = null;
    _retry?.cancel();
    connectionStatus.value = 'Sign in to connect notifications.';
    if (!_supported || token == null || session == null) return;
    try {
      await http
          .delete(
            Uri.parse(
              '${CaptainApi.baseUrl}/api/v1/captain/devices/register-token',
            ),
            headers: {
              'Authorization': 'Bearer $session',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'token': token}),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {}
  }
}
