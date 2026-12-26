import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'captain_api.dart';
import 'order_alert.dart';
import 'delivery_offer_card.dart';
import 'rider_presence.dart';
import 'dart:ui' show ImageFilter;

/// Foreground offers remain visible above every screen without stacking dialogs.
class OrderOfferHost extends StatefulWidget {
  const OrderOfferHost({
    super.key,
    required this.child,
    required this.navigatorKey,
  });
  final Widget child;
  final GlobalKey<NavigatorState> navigatorKey;
  @override
  State<OrderOfferHost> createState() => _OrderOfferHostState();
}

class _OrderOfferHostState extends State<OrderOfferHost>
    with WidgetsBindingObserver {
  final api = CaptainApi.instance;
  Timer? timer;
  Map<String, dynamic>? offer;
  bool polling = false, accepting = false, foreground = true;
  String? error;
  String? offerSession;
  final minimizedOrders = <String>{};
  String? soundingOffer;
  bool openingNativeOrder = false;
  String? openedNativeOrder;
  static const _overlay = MethodChannel('com.rydo.captain/overlay');
  void _syncPresence() {
    if (!foreground && api.availabilityChanges.value == true) return;
    unawaited(
      RiderPresence.update(
        online: api.availabilityChanges.value == true,
        session: api.token,
        apiUrl: CaptainApi.baseUrl,
      ),
    );
  }

  Future<void> _openNativeAcceptedOrder() async {
    if (openingNativeOrder || !foreground || api.token == null) return;
    openingNativeOrder = true;
    final session = api.token;
    try {
      final id = await _overlay.invokeMethod<String>('takeAcceptedOrder');
      if (id == null || !mounted || api.token != session) return;
      if (id == openedNativeOrder) {
        await _overlay.invokeMethod<void>('acknowledgeAcceptedOrder', id);
        return;
      }
      final order = await api.request('GET', '/orders/$id');
      if (!mounted ||
          api.token != session ||
          order is! Map ||
          order['captainId'] == null ||
          ![
            'accepted',
            'at_pickup',
            'picked_up',
            'at_delivery',
          ].contains(order['status'])) {
        return;
      }
      final navigator = widget.navigatorKey.currentState;
      if (navigator == null) return;
      api.currentOrderId = id;
      openedNativeOrder = id;
      silence();
      setState(() => offer = null);
      navigator.pushNamed('/order_details');
      await _overlay.invokeMethod<void>('acknowledgeAcceptedOrder', id);
    } catch (_) {
      // Keep the native handoff until verification and navigation succeed.
    } finally {
      openingNativeOrder = false;
    }
  }

  Future<void> _notifyOverlay(Map<String, dynamic>? next) async {
    final id = next?['id'] as String?;
    final expiry = DateTime.tryParse('${next?['expiresAt']}');
    try {
      await _overlay.invokeMethod<void>('offer', {
        'id': id,
        'duration': expiry == null
            ? 0
            : expiry
                  .difference(DateTime.now())
                  .inMilliseconds
                  .clamp(0, 1800000),
      });
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    api.availabilityChanges.addListener(_syncPresence);
    _syncPresence();
    unawaited(_openNativeAcceptedOrder());
    unawaited(poll(refreshLocation: true));
    timer = Timer.periodic(const Duration(seconds: 2), (_) => poll());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    if (foreground) {
      _syncPresence();
      unawaited(_openNativeAcceptedOrder());
      unawaited(poll(refreshLocation: true));
    } else {
      silence();
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    api.availabilityChanges.removeListener(_syncPresence);
    silence();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> poll({bool refreshLocation = false}) async {
    if (!mounted || polling || accepting) return;
    // Android's foreground service owns location and offers while backgrounded.
    if (!foreground) return;
    if (!mounted || polling) return;
    if (offerSession != api.token) {
      offerSession = api.token;
      minimizedOrders.clear();
      openedNativeOrder = null;
    }
    if (!api.enabled || api.token == null) {
      await _notifyOverlay(null);
      silence();
      if (offer != null) setState(() => offer = null);
      return;
    }
    polling = true;
    final session = api.token;
    try {
      await _openNativeAcceptedOrder();
      // GPS refresh can take several seconds. Fetch offers using the last
      // uploaded location while the refresh proceeds independently.
      unawaited(api.syncDispatchLocation(force: refreshLocation));
      final orders = await api.loadAvailableOrders();
      if (!mounted || accepting || session != api.token) return;
      final valid = orders.where(
        (o) =>
            DateTime.tryParse('${o['expiresAt']}')?.isAfter(DateTime.now()) ==
            true,
      );
      // Minimizing silences only this popup, not the shared available orders.
      final next = valid
          .where((o) => !minimizedOrders.contains(o['id']))
          .firstOrNull;
      if (!foreground) return;
      setState(() {
        if (offer?['id'] != next?['id']) {
          error = null;
        }
        offer = next;
      });
      unawaited(_notifyOverlay(next));
      if (next == null || !foreground) {
        silence();
      } else if (soundingOffer != next['id']) {
        silence();
        soundingOffer = next['id'] as String;
        unawaited(
          startOrderAlert(
            DateTime.parse('${next['expiresAt']}').difference(DateTime.now()),
          ),
        );
      }
    } catch (_) {
      await _notifyOverlay(null);
      // Do not leave a stale, unverified offer actionable after a network failure.
      silence();
      if (mounted) setState(() => offer = null);
    } finally {
      polling = false;
    }
  }

  void silence() {
    soundingOffer = null;
    unawaited(stopOrderAlert());
  }

  Future<void> accept() async {
    if (offer == null || accepting) return;
    if (DateTime.tryParse('${offer!['expiresAt']}')?.isAfter(DateTime.now()) !=
        true) {
      silence();
      setState(() => offer = null);
      return;
    }
    final id = offer!['id'] as String;
    silence();
    setState(() {
      accepting = true;
      error = null;
    });
    try {
      await api.acceptOrder(id);
      if (!mounted) return;
      setState(() => offer = null);
      widget.navigatorKey.currentState?.pushNamed('/order_details');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (e is CaptainApiException &&
            (e.statusCode == 401 ||
                e.statusCode == 404 ||
                (e.statusCode == 409 &&
                    e.message.contains('no longer available')))) {
          offer = null;
        } else {
          error = e.toString();
        }
      });
    } finally {
      if (mounted) setState(() => accepting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      widget.child,
      if (offer != null) ...[
        Positioned.fill(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
            child: const ModalBarrier(
              dismissible: false,
              color: Color(0x660C1830),
            ),
          ),
        ),
        Positioned.fill(
          child: SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
                child: DeliveryOfferCard(
                  key: ValueKey(offer!['id']),
                  order: offer!,
                  accepting: accepting,
                  error: error,
                  onAccept: accept,
                  onReject: () {
                    if (accepting) return;
                    final id = offer!['id'] as String;
                    silence();
                    api.rejectOrder(id);
                    setState(() => offer = null);
                  },
                  onMinimize: () {
                    if (accepting) return;
                    silence();
                    minimizedOrders.add(offer!['id'] as String);
                    unawaited(RiderPresence.dismiss(offer!['id'] as String));
                    setState(() => offer = null);
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    ],
  );
}
