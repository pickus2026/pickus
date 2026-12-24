import 'order_alert.dart';
import 'dart:convert';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'captain_location.dart';
import 'push_notifications.dart';
import 'rider_presence.dart';
import 'session_storage_init.dart'
    if (dart.library.js_interop) 'session_storage_init_web.dart';

import 'package:http/http.dart' as http;

Future<List<Map<String, dynamic>>> loadLegalDocuments() async {
  final api = CaptainApi.instance;
  if (!api.enabled) return [];
  final response = await http
      .get(Uri.parse('${CaptainApi.baseUrl}/api/public/captain/legal'))
      .timeout(const Duration(seconds: 15));
  if (response.statusCode != 200) {
    throw Exception('Could not load legal documents');
  }
  return (jsonDecode(response.body) as List)
      .map((item) => Map<String, dynamic>.from(item as Map))
      .toList();
}

class CaptainApiException implements Exception {
  const CaptainApiException(
    this.message, {
    this.statusCode,
    this.isNetwork = false,
  });
  final String message;
  final int? statusCode;
  final bool isNetwork;
  @override
  String toString() => message;
}

class CaptainApi {
  static const _battery = MethodChannel('com.rydo.captain/battery');

  Future<void> requireSufficientBattery() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final int? level;
    try {
      level = await _battery.invokeMethod<int>('level');
    } on PlatformException {
      throw const CaptainApiException('Could not check battery level. Please try again.');
    } on MissingPluginException {
      throw const CaptainApiException('Could not check battery level. Please restart the app.');
    }
    if (level == null || level < 0 || level > 100) {
      throw const CaptainApiException('Could not check battery level. Please try again.');
    }
    if (level < 10) {
      throw const CaptainApiException('Your battery is low. Charge to at least 10% to go online or accept orders.');
    }
  }

  CaptainApi._() {
    if (kReleaseMode) {
      final endpoint = Uri.tryParse(baseUrl);
      if (endpoint == null ||
          endpoint.scheme != 'https' ||
          endpoint.host.isEmpty ||
          endpoint.userInfo.isNotEmpty ||
          endpoint.hasQuery ||
          endpoint.hasFragment) {
        throw StateError('Release builds require an HTTPS API endpoint.');
      }
    }
    initializeSessionStorage();
  }

  static final instance = CaptainApi._();
  static const _sessionStorage = FlutterSecureStorage();
  static const _sessionKey = 'rider_session_token';
  static const _profileStatusKey = 'rider_profile_status';
  static const baseUrl = String.fromEnvironment(
    'CAPTAIN_API_URL',
    defaultValue: 'https://pickus-production.up.railway.app',
  );

  String? token;
  Map<String, dynamic>? lastProfile;

  Future<void> saveSession(String? value) async {
    if (value == null || value.isEmpty) {
      await clearSession();
      return;
    }
    await _sessionStorage.write(key: _sessionKey, value: value);
    await RiderPresence.sessionEnded(expired: false);
    token = value;
    lastProfile = null;
    await _sessionStorage.delete(key: _profileStatusKey);
    unawaited(PushNotifications.instance.sync());
  }

  Future<void> clearSession({bool expired = false}) async {
    token = null;
    lastProfile = null;
    await RiderPresence.sessionEnded(expired: expired);
    availabilityChanges.value = false;
    await RiderPresence.update(online: false, session: null, apiUrl: baseUrl);
    await PushNotifications.instance.unregister();
    currentPosition.value = null;
    currentOrderId = null;
    try {
      completedDelivery = null;
      await _sessionStorage.delete(key: _sessionKey);
      await _sessionStorage.delete(key: _profileStatusKey);
    } catch (_) {
      // The in-memory session must still be cleared if storage is unavailable.
    }
  }

  Future<bool> restoreSession({bool validate = true}) async {
    try {
      final saved = await _sessionStorage.read(key: _sessionKey);
      if (saved == null || saved.isEmpty) return false;
      token = saved;
      final savedStatus = await _sessionStorage.read(key: _profileStatusKey);
      lastProfile = savedStatus == null ? null : {'kyc': {'status': savedStatus}};
      unawaited(PushNotifications.instance.sync());
      if (validate) await profile();
      return token != null;
    } on CaptainApiException catch (error) {
      if (error.statusCode == 401) return false;
      return token != null;
    } catch (_) {
      return token != null;
    }
  }

  final locationStatus = ValueNotifier<String?>(null);
  final currentPosition = ValueNotifier<Position?>(null);
  static const locationRefreshInterval = Duration(seconds: 10);
  final availabilityChanges = ValueNotifier<bool?>(null);
  DateTime? _lastLocationAttempt;
  String? _locationSession;
  Future<void>? _locationSync;
  bool _locationFailed = false;

  Future<void> pauseForLocation() async {
    if (token == null || !enabled) return;
    availabilityChanges.value = false;
    locationStatus.value =
        'Location is required. Restore access and go online again.';
    await request('PATCH', '/captain/availability', {'online': false});
    await request('DELETE', '/captain/location');
  }

  Future<void> requireLocationAccess({bool requestPermission = false}) async {
    if (await checkCaptainLocationAccess(
          requestPermission: requestPermission,
        ) !=
        CaptainLocationAccess.allowed) {
      throw const CaptainApiException(
        'Turn on location and allow access in Settings to continue.',
      );
    }
  }

  Future<void> syncDispatchLocation({
    bool force = false,
    bool goingOnline = false,
  }) async {
    if (token == null || !enabled) return;
    if (_locationSession != token) {
      _locationSession = token;
      _lastLocationAttempt = null;
      _locationFailed = false;
      locationStatus.value = null;
      currentPosition.value = null;
    }
    if (_locationSync != null) await _locationSync;
    if (!force &&
        _lastLocationAttempt != null &&
        DateTime.now().difference(_lastLocationAttempt!) <
            (_locationFailed
                ? const Duration(seconds: 10)
                : locationRefreshInterval)) {
      return;
    }
    final session = token;
    _lastLocationAttempt = DateTime.now();
    final work = () async {
      try {
        final config = await request('GET', '/captain/dispatch') as Map;
        if (session != token) return;
        if (!goingOnline && config['online'] is bool) {
          availabilityChanges.value = config['online'] == true;
        }
        if (!goingOnline && config['online'] != true) {
          locationStatus.value = null;
          _locationFailed = false;
          return;
        }
        final position = await readCaptainPosition(
          requestPermission: goingOnline,
        );
        if (session != token) return;
        await request('PUT', '/captain/location', {
          'latitude': position.latitude,
          'longitude': position.longitude,
          'accuracy': position.accuracy,
          'capturedAt': position.timestamp.toUtc().toIso8601String(),
        });
        if (session != token) return;
        currentPosition.value = position;
        _locationFailed = false;
        locationStatus.value = config['radiusEnabled'] == true
            ? 'Nearby orders: within ${(config['radiusMeters'] as num) / 1000} km of pickup.'
            : 'Location active. Pickup distance filter is off.';
      } catch (error) {
        if (session != token) return;
        currentPosition.value = null;
        _locationFailed = true;
        locationStatus.value = error is CaptainApiException && error.isNetwork
            ? 'Orders paused: could not sync location. Check your connection. Retrying automatically.'
            : 'Orders paused: precise GPS is unavailable. Enable precise location and refresh. Retrying automatically.';
        try {
          await request('DELETE', '/captain/location');
        } catch (_) {
          // Preserve the original failure when clearing stale location fails.
        }
        if (goingOnline) {
          if (error is CaptainApiException) rethrow;
          if (error is StateError) {
            throw CaptainApiException(error.message.toString());
          }
          throw const CaptainApiException(
            'Enable precise GPS and allow location access to go online.',
          );
        }
      }
    }();
    _locationSync = work;
    try {
      await work;
    } finally {
      _locationSync = null;
    }
  }

  String? _offerSession;
  final _rejectedOrders = <String>{};
  void rejectOrder(String id) {
    _rejectedOrders.add(id);
    unawaited(RiderPresence.dismiss(id));
    playOrderDecision(false);
  }

  String? currentOrderId;
  Map<String, dynamic>? completedDelivery;
  bool get enabled => baseUrl.isNotEmpty;
  final _pendingReads = <String, Future<dynamic>>{};

  Future<dynamic> request(
    String method,
    String path, [
    Map<String, dynamic>? data,
  ]) async {
    if (method != 'GET') return _requestWithRetry(method, path, data);
    final key = '${token ?? ''}:$path';
    final existing = _pendingReads[key];
    if (existing != null) return existing;
    final work = _requestWithRetry(method, path, data);
    _pendingReads[key] = work;
    try {
      return await work;
    } finally {
      if (identical(_pendingReads[key], work)) _pendingReads.remove(key);
    }
  }

  Future<dynamic> _requestWithRetry(
    String method, String path, Map<String, dynamic>? data,
  ) async {
    final session = token;
    try {
      return await _requestOnce(method, path, data);
    } on CaptainApiException catch (error) {
      // Only reads can be repeated safely after an uncertain network failure.
      if (method != 'GET' || session != token ||
          !(error.isNetwork || [502, 503, 504].contains(error.statusCode))) {
        rethrow;
      }
      await Future<void>.delayed(const Duration(milliseconds: 400));
      if (session != token) rethrow;
      return _requestOnce(method, path, data);
    }
  }

  Future<dynamic> _requestOnce(
    String method,
    String path, [
    Map<String, dynamic>? data,
  ]) async {
    if (!enabled) return null;
    final requestSession = token;
    final response = http.Request(method, Uri.parse('$baseUrl/api/v1$path'));
    response.headers['accept'] = 'application/json';
    if (token != null) response.headers['authorization'] = 'Bearer $token';
    if (data != null) {
      response.headers['content-type'] = 'application/json';
      response.body = jsonEncode(data);
    }
    final timeout = data?['photo'] is String
        ? const Duration(seconds: 60)
        : const Duration(seconds: 15);
    final client = http.Client();
    try {
      final result = await client.send(response).timeout(timeout);
      final body = await result.stream.bytesToString().timeout(timeout);
      dynamic decoded;
      try {
        decoded = body.isEmpty ? null : jsonDecode(body);
      } on FormatException {
        throw CaptainApiException('The service is temporarily unavailable. Try again shortly.',
            statusCode: result.statusCode >= 400 ? result.statusCode : 502);
      }
      if (result.statusCode >= 400) {
        if (result.statusCode == 401 && token == requestSession) {
          await clearSession(expired: true);
        }
        throw CaptainApiException(
          decoded is Map
              ? '${decoded['error'] ?? 'Request failed'}'
              : 'Request failed',
          statusCode: result.statusCode,
        );
      }
      return decoded;
    } on http.ClientException catch (_) {
      throw const CaptainApiException(
        'Check your connection and try again.',
        isNetwork: true,
      );
    } on TimeoutException catch (_) {
      throw CaptainApiException(
        data?['photo'] is String
            ? 'Photo upload timed out. Check your connection, then retry.'
            : 'The connection timed out.',
        isNetwork: true,
      );
    } finally {
      client.close();
    }
  }

  Future<String> uploadKycDocument(
    String kind,
    List<int> bytes,
    String filename,
  ) async {
    if (bytes.isEmpty || bytes.length > 5 * 1024 * 1024) {
      throw const CaptainApiException('Choose a valid file smaller than 5 MB.');
    }
    final upload =
        http.MultipartRequest(
            'POST',
            Uri.parse('$baseUrl/api/v1/captain/documents'),
          )
          ..headers['authorization'] = 'Bearer $token'
          ..fields['kind'] = kind
          ..files.add(
            http.MultipartFile.fromBytes('file', bytes, filename: filename),
          );
    final client = http.Client();
    try {
      final response = await http.Response.fromStream(await client.send(upload));
      dynamic body;
      try {
        body = jsonDecode(response.body);
      } on FormatException {
        throw const CaptainApiException('Document upload could not be confirmed. Tap Verify & Continue to retry.');
      }
      if (response.statusCode >= 400) {
        if (response.statusCode == 401) await clearSession(expired: true);
        throw CaptainApiException(
          body is Map ? '${body['error'] ?? 'Document upload failed'}' : 'Document upload failed',
          statusCode: response.statusCode,
        );
      }
      if (body is! Map || body['id'] is! String) {
        throw const CaptainApiException('Document upload could not be confirmed. Tap Verify & Continue to retry.');
      }
      return body['id'] as String;
    } on http.ClientException {
      throw const CaptainApiException(
        'Document upload connection was interrupted. Tap Verify & Continue to retry. Completed uploads are kept.',
        isNetwork: true,
      );
    } finally {
      client.close();
    }
  }

  Future<void> register(Map<String, dynamic> details) async {
    final result = await request('POST', '/auth/register', details);
    await saveSession(result?['token'] as String?);
    currentOrderId = null;
  }

  Future<void> login(String identifier, String password) async {
    final result = await request('POST', '/auth/login', {
      'identifier': identifier,
      'password': password,
    });
    await saveSession(result?['token'] as String?);
    currentOrderId = null;
  }

  Future<void> setCredentials(String username, String password) async {
    await request('POST', '/auth/credentials', {
      'username': username,
      'password': password,
    });
  }

  Future<void> setAvailability(bool online) async {
    if (online) await requireSufficientBattery();
    if (!online) {
      final orders = await orderHistory();
      if (orders.whereType<Map>().any(
        (order) =>
            const {
              'accepted',
              'at_pickup',
              'picked_up',
              'at_delivery',
              'return_requested',
            }.contains(order['status']) ||
            (order['status'] == 'failed' && order['returnRequired'] == true),
      )) {
        throw const CaptainApiException(
          'Complete or resolve your active delivery before going offline.',
        );
      }
    }
    if (online) await requireLocationAccess(requestPermission: true);
    if (online) await syncDispatchLocation(force: true, goingOnline: true);
    await request('PATCH', '/captain/availability', {'online': online});
    availabilityChanges.value = online;
    await RiderPresence.update(online: online, session: token, apiUrl: baseUrl,
        requestPermission: online);
    if (!online) locationStatus.value = null;
  }

  Future<Map<String, dynamic>?> dashboard() async =>
      (await request('GET', '/dashboard')) as Map<String, dynamic>?;

  Future<Map<String, dynamic>?> wallet() async =>
      (await request('GET', '/wallet')) as Map<String, dynamic>?;

  Future<void> saveBankAccount(String name, String number, String ifsc) async =>
      request('PUT', '/wallet/bank-account', {
        'accountHolderName': name.trim(),
        'accountNumber': number.trim(),
        'ifscCode': ifsc.trim().toUpperCase(),
      });

  Future<void> requestWithdrawal() async =>
      request('POST', '/wallet/withdrawals', {});

  Future<List<dynamic>> notifications() async =>
      (await request('GET', '/notifications')) as List<dynamic>? ?? [];

  Future<int> notificationUnreadCount() async {
    final summary = await request('GET', '/notifications?summary=1');
    return summary is Map ? summary['unreadCount'] as int? ?? 0 : 0;
  }

  Future<List<dynamic>> markNotificationsRead({String? id}) async {
    final action = id == null ? 'read-all' : '${Uri.encodeComponent(id)}/read';
    final result =
        await request('PATCH', '/notifications/$action')
            as Map<String, dynamic>;
    return result['notifications'] as List<dynamic>;
  }

  Future<Map<String, dynamic>> notificationOrder(String id) async =>
      await request('GET', '/orders/${Uri.encodeComponent(id)}')
          as Map<String, dynamic>;

  Future<Map<String, dynamic>> notificationTransaction(String id) async {
    final query = Uri(queryParameters: {'id': id}).query;
    return await request('GET', '/wallet/transactions?$query')
        as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> walletTransactions(
    String month, {
    String? after,
  }) async {
    final query = Uri(
      queryParameters: {'month': month, if (after != null) 'after': after},
    ).query;
    return await request('GET', '/wallet/transactions?$query')
        as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>?> profile() async {
    final result = (await request('GET', '/captain/me')) as Map<String, dynamic>?;
    lastProfile = result;
    final status = result?['kyc'];
    if (status is Map && status['status'] is String) {
      try {
        await _sessionStorage.write(key: _profileStatusKey,
            value: status['status'] as String);
      } catch (_) {
        // Profile remains available when local cache storage fails.
      }
    }
    if (result?['online'] is bool) availabilityChanges.value = result!['online'] == true;
    return result;
  }

  Future<Map<String, dynamic>?> updateProfile(
    Map<String, dynamic> changes,
  ) async =>
      (await request('PATCH', '/captain/me', changes)) as Map<String, dynamic>?;

  Future<void> deleteAccount() async {
    await request('DELETE', '/captain/me');
    await clearSession();
  }

  Future<Map<String, dynamic>?> settings() async =>
      (await request('GET', '/captain/settings')) as Map<String, dynamic>?;

  Future<Map<String, dynamic>?> updateSettings(
    Map<String, dynamic> changes,
  ) async =>
      (await request('PATCH', '/captain/settings', changes))
          as Map<String, dynamic>?;

  Future<List<dynamic>> supportTickets() async =>
      (await request('GET', '/support/tickets')) as List<dynamic>? ?? [];

  Future<Map<String, dynamic>> createSupportTicket(
    String subject,
    String message, {
    String? category,
    String? orderId,
    String? requestId,
  }) async =>
      await request('POST', '/support/tickets', {
            'subject': subject,
            'message': message,
            if (category != null) 'category': category,
            if (orderId != null) 'orderId': orderId,
            if (requestId != null) 'requestId': requestId,
          })
          as Map<String, dynamic>;

  Future<List<dynamic>> orderHistory() async =>
      (await request('GET', '/orders')) as List<dynamic>? ?? [];

  Future<List<Map<String, dynamic>>> loadAvailableOrders() async {
    if (token != null &&
        await checkCaptainLocationAccess() != CaptainLocationAccess.allowed) {
      return [];
    }
    if (_offerSession != token) {
      _offerSession = token;
      _rejectedOrders.clear();
    }
    final result = await request('GET', '/orders?status=requested') as List?;
    return [
      for (final order in result ?? const [])
        if (order is Map && !_rejectedOrders.contains(order['id']))
          Map<String, dynamic>.from(order),
    ];
  }

  Future<Map<String, dynamic>?> loadAvailableOrder() async =>
      (await loadAvailableOrders()).firstOrNull;

  Future<void> acceptOrder(String orderId) async {
    await requireSufficientBattery();
    await requireLocationAccess();
    await syncDispatchLocation(force: true);
    await request('POST', '/orders/$orderId/actions/accepted', {});
    completedDelivery = null;
    currentOrderId = orderId;
    unawaited(RiderPresence.dismiss(orderId));
    playOrderDecision(true);
  }

  Future<Map<String, dynamic>?> createTestOrder() async =>
      (await request('POST', '/dev/orders', {})) as Map<String, dynamic>?;

  Future<Map<String, dynamic>?> loadCurrentOrder() async {
    await _restoreActiveOrderId();
    if (currentOrderId == null) return null;
    return (await request('GET', '/orders/$currentOrderId'))
        as Map<String, dynamic>?;
  }

  String? _routeSession;
  final _routeCache = <String, ({DateTime at, Position origin, Map<String, dynamic> route})>{};

  Future<Map<String, dynamic>> drivingRoute(
    String orderId, {
    bool pickup = true,
    Position? position,
  }) async {
    final session = token;
    if (_routeSession != session) {
      _routeSession = session;
      _routeCache.clear();
    }
    bool fresh(Position? point) => point != null &&
        point.accuracy.isFinite && point.accuracy >= 0 && point.accuracy <= 200 &&
        DateTime.now().difference(point.timestamp).inMilliseconds >= -10000 &&
        DateTime.now().difference(point.timestamp).inSeconds <= 15;
    final origin = fresh(position) ? position! : fresh(currentPosition.value)
        ? currentPosition.value! : await readCaptainPosition();
    final key = '$orderId/${pickup ? 'pickup' : 'delivery'}';
    final cached = _routeCache[key];
    if (cached != null && DateTime.now().difference(cached.at).inSeconds < 25 &&
        Geolocator.distanceBetween(origin.latitude, origin.longitude,
            cached.origin.latitude, cached.origin.longitude) <= 50) {
      return Map<String, dynamic>.from(cached.route);
    }
    if (session != token) throw const CaptainApiException('Session changed. Reopen this delivery.');
    // Reuse a position already uploaded by availability or the previous route.
    final uploaded = currentPosition.value;
    final alreadyUploaded = uploaded != null &&
        uploaded.timestamp.isAtSameMomentAs(origin.timestamp) &&
        DateTime.now().difference(uploaded.timestamp).inSeconds <= 60 &&
        Geolocator.distanceBetween(uploaded.latitude, uploaded.longitude,
            origin.latitude, origin.longitude) <= 10;
    if (!alreadyUploaded) {
      await request('PUT', '/captain/location', {
        'latitude': origin.latitude, 'longitude': origin.longitude,
        'accuracy': origin.accuracy, 'capturedAt': origin.timestamp.toUtc().toIso8601String(),
      });
    }
    if (session != token) throw const CaptainApiException('Session changed. Reopen this delivery.');
    currentPosition.value = origin;
    final route = Map<String, dynamic>.from(
      await request(
            'GET',
            '/orders/$orderId/route?stop=${pickup ? 'pickup' : 'delivery'}',
          )
          as Map,
    );
    if (session == token) {
      if (_routeCache.length >= 16) _routeCache.remove(_routeCache.keys.first);
      _routeCache[key] = (at: DateTime.now(), origin: origin, route: route);
    }
    return route;
  }

  Future<void> _restoreActiveOrderId() async {
    if (!enabled || currentOrderId != null || token == null) return;
    final orders = await orderHistory();
    for (final order in orders.whereType<Map>()) {
      if (const {
        'accepted',
        'at_pickup',
        'picked_up',
        'at_delivery',
        'return_requested',
      }.contains(order['status'])) {
        currentOrderId = order['id'] as String?;
        return;
      }
    }
  }

  Future<void> orderAction(String action, [Map<String, dynamic>? data]) async {
    await _restoreActiveOrderId();
    if (enabled && currentOrderId == null) {
      throw const CaptainApiException(
        'No active delivery found. Return to Orders and reopen the delivery.',
      );
    }
    if (enabled &&
        const {
          'at_pickup',
          'picked_up',
          'at_delivery',
          'delivered',
        }.contains(action)) {
      try {
        final position = await readCaptainPosition(requestPermission: true);
        await request('PUT', '/captain/location', {
          'latitude': position.latitude,
          'longitude': position.longitude,
          'accuracy': position.accuracy,
          'capturedAt': position.timestamp.toUtc().toIso8601String(),
        });
      } catch (error) {
        if (error is CaptainApiException) rethrow;
        throw CaptainApiException(
          'Could not verify your current location. Turn on precise GPS and try again.',
        );
      }
    }
    final result = await request(
      'POST',
      '/orders/$currentOrderId/actions/$action',
      data ?? {},
    );
    if (action == 'delivered' && result is Map) {
      completedDelivery = Map<String, dynamic>.from(result);
      // Keep the confirmed receipt, but release the active order for the next offer.
      currentOrderId = null;
    }
  }
}
