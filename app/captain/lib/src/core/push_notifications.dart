import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'captain_api.dart';

class PushNotifications {
  PushNotifications._();
  static final instance = PushNotifications._();
  bool _started = false;
  String? _registeredToken;
  String? _registeredUid;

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
    FirebaseAuth.instance.authStateChanges().listen((_) => unawaited(sync()));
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
    if (!_supported || CaptainApi.instance.token == null) return;
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      final permission = await FirebaseMessaging.instance.requestPermission();
      if (permission.authorizationStatus != AuthorizationStatus.authorized &&
          permission.authorizationStatus != AuthorizationStatus.provisional) {
        return;
      }
      // The backend currently stores FCM registration tokens for Admin SDK send().
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return;
      if (_registeredToken == token && _registeredUid == user.uid) return;
      final idToken = await user.getIdToken();
      if (idToken == null) return;
      final response = await http.post(
        Uri.parse('${CaptainApi.baseUrl}/api/devices/register-token'),
        headers: {
          'Authorization': 'Bearer $idToken',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'token': token,
          'platform': defaultTargetPlatform == TargetPlatform.iOS
              ? 'IOS'
              : 'ANDROID',
        }),
      );
      if (response.statusCode == 200) {
        _registeredToken = token;
        _registeredUid = user.uid;
      }
    } catch (_) {
      // Retry when the session or FCM token changes, or on next app start.
    }
  }

  Future<void> unregister() async {
    final token = _registeredToken;
    _registeredToken = null;
    _registeredUid = null;
    if (!_supported || token == null) return;
    try {
      final idToken = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (idToken == null) return;
      await http.delete(
        Uri.parse('${CaptainApi.baseUrl}/api/devices/register-token'),
        headers: {
          'Authorization': 'Bearer $idToken',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'token': token}),
      );
    } catch (_) {}
  }
}
