import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Keeps Android's online service in step with the authenticated rider.
class RiderPresence {
  static const channel = MethodChannel('com.rydo.captain/overlay');
  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  static final status = ValueNotifier<String?>(null);

  static Future<void> update({required bool online, required String? session,
    required String apiUrl, bool requestPermission = false}) async {
    if (!supported) return;
    try {
      final result = await channel.invokeMethod<bool>('setOnline', {
        'online': online && session != null, 'token': session, 'apiUrl': apiUrl,
        'requestPermission': requestPermission,
      });
      status.value = online && result == false
          ? 'Allow display over other apps in Settings to show the rider logo.' : null;
    } on MissingPluginException {
      status.value = 'Install the updated Rider app to enable the floating logo.';
    } on PlatformException {
      status.value = 'Could not start online alerts. Check location and display-over-apps access.';
    }
  }

  static Future<void> dismiss(String id) async {
    if (!supported) return;
    try { await channel.invokeMethod<void>('dismiss', id); } catch (_) {}
  }

  static Future<void> sessionEnded({required bool expired}) async {
    if (!supported) return;
    try { await channel.invokeMethod<void>('sessionEnded', expired); } catch (_) {}
  }
}
