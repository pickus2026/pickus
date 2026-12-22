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
    FirebaseMessaging.instance.onTokenRefresh.listen((_) => unawaited(sync()));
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
    if (state == AppLifecycleState.resumed) unawaited(sync());
  }

  Future<void> _requestPermissionAndSync() async {
    try {
      await FirebaseMessaging.instance.requestPermission();
    } catch (_) {
      // The user can retry from Settings if the platform prompt is unavailable.
    }
    await sync();
  }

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
    unawaited(sync());
    return token;
  }

  Future<void> sync() async {
    final session = CaptainApi.instance.token;
    if (!_supported || Firebase.apps.isEmpty || session == null || _syncing) {
      return;
    }
    _syncing = true;
    try {
      final permission = await FirebaseMessaging.instance
          .getNotificationSettings();
      if (permission.authorizationStatus != AuthorizationStatus.authorized &&
          permission.authorizationStatus != AuthorizationStatus.provisional) {
        return;
      }
      // The backend currently stores FCM registration tokens for Admin SDK send().
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null ||
          token.isEmpty ||
          CaptainApi.instance.token != session) {
        return;
      }
      if (_registeredToken == token && _registeredSession == session) return;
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
      }
    } catch (_) {
      // Retry on app resume, token refresh, and periodically while running.
    } finally {
      _syncing = false;
    }
  }

  Future<void> unregister() async {
    final token = _registeredToken;
    final session = _registeredSession;
    _registeredToken = null;
    _registeredSession = null;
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
