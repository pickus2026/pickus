import 'accept_order_slider.dart';
import 'offer_time.dart';
import 'proof_binding.dart';
import 'dart:async';
import 'dart:convert';
import 'field_validation.dart';
import 'proof_camera.dart';
import 'media_access.dart';
import 'package:flutter/services.dart';

import 'package:flutter/material.dart';
import 'captain_locale.dart';

import 'order_alert.dart';
import 'google_maps_navigation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'app_palette.dart';

import 'module_catalog.dart';
import 'captain_api.dart';
import 'phone_call.dart';
import '../features/dashboard/home_dashboard_view.dart';
import '../features/order_details/delivery_task_view.dart';
import '../features/order_details/delivery_verification_view.dart';
import '../features/order_details/pickup_navigation_view.dart';
import '../features/order_request/package_orders_view.dart';

const captainBlue = AppPalette.navy;
const captainNavy = AppPalette.ink;
const captainBackground = AppPalette.surface;

class ModuleScreen extends StatefulWidget {
  const ModuleScreen({super.key, required this.id, this.bottomClearance});

  final String id;
  final double? bottomClearance;

  @override
  State<ModuleScreen> createState() => _ModuleScreenState();
}

class _ModuleScreenState extends State<ModuleScreen> {
  Uint8List? proofPhoto;
  String? proofOrderId;
  String? proofAction;
  String? get expectedProofAction =>
      ['pickup_verification', 'package_handover'].contains(widget.id)
      ? 'picked_up'
      : widget.id == 'delivery_verification'
      ? 'delivered'
      : null;
  Uint8List? get currentProofPhoto =>
      !api.enabled ||
          proofMatches(
            capturedOrderId: proofOrderId,
            currentOrderId: activeOrder?['id'] as String? ?? api.currentOrderId,
            capturedAction: proofAction,
            requestedAction: expectedProofAction,
          )
      ? proofPhoto
      : null;
  bool capturingPhoto = false;
  bool submittingProof = false;
  String? proofError;
  Future<void> captureProofPhoto() async {
    if (capturingPhoto || submittingProof) return;
    setState(() => capturingPhoto = true);
    try {
      final bytes = await capturePackagePhoto();
      if (bytes == null) return;
      if (bytes.length > 350000) {
        if (mounted) message('Photo too large. Please retake it.');
        return;
      }
      if (mounted) {
        setState(() {
          proofPhoto = bytes;
          proofOrderId = activeOrder?['id'] as String? ?? api.currentOrderId;
          proofAction = expectedProofAction;
          proofError = null;
        });
      }
    } on PlatformException catch (error) {
      if (mounted) {
        if (isMediaPermissionError(error)) {
          await showMediaAccessHelp(context);
        } else {
          message('Could not open camera. Please try again.');
        }
      }
    } catch (_) {
      if (mounted) message('Allow camera permission and try again.');
    } finally {
      if (mounted) setState(() => capturingPhoto = false);
    }
  }

  Future<void> confirmWithPhoto(
    String action,
    String next,
    Map<String, dynamic> data,
  ) async {
    if (submittingProof) return;
    final currentProofOrderId =
        activeOrder?['id'] as String? ?? api.currentOrderId;
    if (proofPhoto == null ||
        capturingPhoto ||
        (api.enabled &&
            !proofMatches(
              capturedOrderId: proofOrderId,
              currentOrderId: currentProofOrderId,
              capturedAction: proofAction,
              requestedAction: action,
            ))) {
      if (proofOrderId != currentProofOrderId || proofAction != action) {
        setState(() {
          proofPhoto = null;
          proofOrderId = null;
          proofAction = null;
        });
      }
      setState(() => proofError = 'Take a package photo before confirming.');
      message('Take a product photo before confirming.');
      return;
    }
    if (action == 'picked_up' && data['sealIntact'] != true) {
      message('Confirm that the package seal is intact.');
      return;
    }
    setState(() {
      submittingProof = true;
      proofError = null;
    });
    try {
      await runApi(() async {
        try {
          await api.orderAction(action, {
            ...data,
            'photo': 'data:image/jpeg;base64,${base64Encode(proofPhoto!)}',
          });
        } catch (error) {
          if (mounted) setState(() => proofError = error.toString());
          rethrow;
        }
        if (!mounted) return;
        setState(() {
          proofPhoto = null;
          proofOrderId = null;
          proofAction = null;
        });
        go(next);
      });
    } finally {
      if (mounted) setState(() => submittingProof = false);
    }
  }

  Widget photoCapture() => _card(
    Column(
      children: [
        if (currentProofPhoto == null) ...[
          const Icon(Icons.add_a_photo_outlined, size: 56, color: captainBlue),
          const SizedBox(height: 12),
          const CaptainText('A clear package photo is required to continue.'),
          const SizedBox(height: 16),
        ],
        if (currentProofPhoto != null)
          Image.memory(currentProofPhoto!, height: 180, fit: BoxFit.contain),
        _outline(
          capturingPhoto
              ? 'Opening camera...'
              : currentProofPhoto == null
              ? 'Take package photo'
              : 'Retake package photo',
          captureProofPhoto,
        ),
      ],
    ),
  );
  bool online = false;
  bool checked = false;
  String selected = '';
  final phone = TextEditingController();
  final name = TextEditingController();
  final email = TextEditingController();
  final city = TextEditingController();
  final api = CaptainApi.instance;
  Map<String, dynamic>? dashboardData;
  bool dashboardLoadFailed = false;
  Map<String, dynamic>? dashboardProfile;
  Map<String, dynamic>? availableOrder;
  Map<String, dynamic>? activeOrder;
  List<Map<String, dynamic>> historyOrders = [];
  bool orderLoaded = false;
  Timer? orderTimer;
  Timer? notificationTimer;
  int _unreadNotifications = 0;
  bool _checkingNotifications = false;
  Timer? alertTimer;
  String? alertedOrderId;
  String? declinedOrderId;
  bool acceptingOrder = false;
  List<Map<String, dynamic>> packageOrders = [];
  Object? packageError;
  String? pickingOrderId;
  bool packageLoading = true;
  bool _refreshingPackages = false;
  bool _changingPackageAvailability = false;
  int _packageRevision = 0;
  static const demoOrder = <String, dynamic>{
    'id': 'ORD-98214',
    'fee': 72,
    'status': 'accepted',
    'items': 3,
    'estimatedMinutes': 18,
    'createdAt': 'demo',
    'pickupKm': 2.4,
    'deliveryKm': 6.8,
    'store': {
      'name': 'CityCare Pharmacy',
      'area': 'Velachery',
      'address': 'Velachery Main Road, Chennai – 600042',
    },
    'customer': {
      'name': 'Ananya R.',
      'area': 'Adyar',
      'address':
          'No. 12, Lake View Apartments, B-Block, Velachery, Chennai – 600042',
    },
  };

  @override
  void initState() {
    super.initState();
    api.availabilityChanges.addListener(_availabilityChanged);
    if (widget.id == 'availability') {
      runApi(() async {
        final data = await api.dashboard();
        if (mounted && data != null) {
          setState(() {
            dashboardData = data;
            online = data['online'] == true;
          });
          if (online) await refreshOrder();
        }
      });
    }
    if (widget.id == 'dashboard') {
      if (api.enabled) {
        refreshDashboard();
        refreshOrder();
        _refreshUnreadNotifications();
        notificationTimer = Timer.periodic(const Duration(seconds: 30), (_) {
          if (WidgetsBinding.instance.lifecycleState ==
                  AppLifecycleState.resumed &&
              ModalRoute.of(context)?.isCurrent == true) {
            _refreshUnreadNotifications();
          }
        });
        orderTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
          setState(() {});
          if (ModalRoute.of(context)?.isCurrent == true) {
            refreshOrder();
            if (timer.tick % 5 == 0) _refreshAdminAvailability();
          }
        });
      } else {
        online = true;
        activeOrder = {...demoOrder, 'status': 'accepted'};
        orderLoaded = true;
      }
    }
    if (widget.id == 'order_request' && api.enabled) {
      _refreshPackages();
      orderTimer = Timer.periodic(const Duration(seconds: 2), (_) {
        if (api.token != null &&
            (online || packageLoading || packageError != null) &&
            ModalRoute.of(context)?.isCurrent == true) {
          _refreshPackages();
        }
      });
    }
    if ([
      'order_details',
      'pickup_navigation',
      'delivery_navigation',
      'delivery_success',
    ].contains(widget.id)) {
      if (api.enabled) {
        runApi(() async {
          try {
            final order = await api.loadCurrentOrder();
            if (mounted) {
              setState(() {
                activeOrder = order;
                orderLoaded = true;
              });
            }
          } catch (_) {
            if (mounted) setState(() => orderLoaded = true);
            rethrow;
          }
        });
      } else {
        activeOrder = demoOrder;
        orderLoaded = true;
      }
    }
    if (api.enabled && widget.id == 'pickup_navigation') {
      orderTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
        if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
        try {
          final order = await api.loadCurrentOrder();
          if (mounted && order != null) setState(() => activeOrder = order);
        } catch (_) {
          // The next refresh will retry; the rider can still use the current order.
        }
      });
    }
    if (api.enabled && widget.id == 'history') {
      runApi(() async {
        final orders = await api.orderHistory();
        if (mounted) {
          setState(
            () => historyOrders = orders
                .whereType<Map>()
                .map((order) => Map<String, dynamic>.from(order))
                .where((order) => order['status'] != 'requested')
                .toList(),
          );
        }
      });
    }
  }

  @override
  void dispose() {
    api.availabilityChanges.removeListener(_availabilityChanged);
    orderTimer?.cancel();
    notificationTimer?.cancel();
    alertTimer?.cancel();
    phone.dispose();
    name.dispose();
    email.dispose();
    city.dispose();
    super.dispose();
  }

  Future<void> go(String id) async {
    await Navigator.of(context).pushNamed('/$id');
    if (mounted && widget.id == 'dashboard' && id == 'notifications') {
      await _refreshUnreadNotifications();
    }
    if (mounted && widget.id == 'dashboard') await refreshDashboard();
    if (mounted && widget.id == 'order_details') await refreshTask();
  }

  Future<void> _refreshUnreadNotifications() async {
    if (_checkingNotifications || !api.enabled || api.token == null) return;
    _checkingNotifications = true;
    try {
      final count = await api.notificationUnreadCount();
      if (mounted && count != _unreadNotifications) {
        setState(() => _unreadNotifications = count);
      }
    } catch (_) {
      if (mounted && api.token == null) {
        setState(() => _unreadNotifications = 0);
      }
    } finally {
      _checkingNotifications = false;
    }
  }

  Future<void> refreshTask() async {
    if (!api.enabled) return;
    await runApi(() async {
      final order = await api.loadCurrentOrder();
      if (mounted) {
        setState(() {
          activeOrder = order;
          orderLoaded = true;
        });
      }
    });
  }

  bool _refreshingAdminAvailability = false;
  Future<void> _refreshAdminAvailability() async {
    if (_refreshingAdminAvailability || api.token == null) return;
    _refreshingAdminAvailability = true;
    try {
      final profile = await api.profile();
      if (!mounted || profile == null) return;
      final value = profile['online'] == true;
      if (value != online) {
        setState(() => online = value);
        api.availabilityChanges.value = value;
        await refreshOrder();
      }
    } catch (_) {
      // Existing dashboard requests handle connection and session errors.
    } finally {
      _refreshingAdminAvailability = false;
    }
  }

  Future<void> refreshDashboard() async {
    if (!api.enabled || api.token == null) return;
    await runApi(() async {
      try {
        final results = await Future.wait<dynamic>([
          api.dashboard(),
          api.profile(),
          api.orderHistory(),
        ]);
        if (!mounted) return;
        final orders = (results[2] as List).whereType<Map>();
        final active = orders.where(
          (order) => [
            'accepted',
            'at_pickup',
            'picked_up',
            'at_delivery',
          ].contains(order['status']),
        );
        setState(() {
          dashboardData = results[0] as Map<String, dynamic>?;
          dashboardLoadFailed = false;
          dashboardProfile = results[1] as Map<String, dynamic>?;
          online = dashboardData?['online'] == true;
          activeOrder = active.isEmpty
              ? null
              : Map<String, dynamic>.from(active.first);
          dashboardData?['cancelled'] = orders
              .where(
                (order) =>
                    ['failed', 'return_requested'].contains(order['status']),
              )
              .length;
          api.currentOrderId = activeOrder?['id'] as String?;
        });
        await refreshOrder();
      } catch (_) {
        if (mounted) setState(() => dashboardLoadFailed = true);
        rethrow;
      }
    });
  }

  void message(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: CaptainText(text),
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.fromLTRB(16, 8, 16, 16),
        duration: const Duration(seconds: 7),
      ),
    );

  Future<void> runApi(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      if (error is CaptainApiException) {
        final route = error.statusCode == 401 ? '/error/session_expired' : null;
        if (route != null) {
          final retry = await Navigator.of(context).pushNamed(route);
          if (retry == true && mounted) await runApi(action);
          return;
        }
        if (error.isNetwork || (error.statusCode ?? 0) >= 500) {
          message('Could not reach the service. Please try again shortly.');
          return;
        }
      }
      message(error.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> advance(
    String action,
    String next, [
    Map<String, dynamic>? data,
  ]) => runApi(() async {
    await api.orderAction(action, data);
    if (mounted) go(next);
  });

  Future<void> _refreshPackages({bool refreshAvailability = false}) async {
    if (!api.enabled ||
        _refreshingPackages ||
        acceptingOrder ||
        _changingPackageAvailability) {
      return;
    }
    if (api.token == null) {
      if (packageError == null) {
        setState(() {
          packageLoading = false;
          packageOrders = [];
          availableOrder = null;
          packageError = const CaptainApiException(
            'Session expired',
            statusCode: 401,
          );
        });
        _syncAlert();
      }
      return;
    }
    _refreshingPackages = true;
    final revision = _packageRevision;
    try {
      final checkAvailability =
          refreshAvailability || packageLoading || packageError != null;
      final results = await Future.wait([
        api.loadAvailableOrders(),
        if (checkAvailability) api.dashboard(),
      ]);
      if (!mounted || revision != _packageRevision) return;
      final orders = results.first as List<Map<String, dynamic>>;
      final ids = <String>{};
      setState(() {
        if (checkAvailability) {
          online = (results[1] as Map<String, dynamic>?)?['online'] == true;
        }
        packageOrders = [
          if (online)
            for (final order in orders)
              if (order['id'] case final String id
                  when id.isNotEmpty && ids.add(id))
                order,
        ];
        availableOrder = packageOrders.firstOrNull;
        packageError = null;
        packageLoading = false;
      });
      _syncAlert();
    } catch (error) {
      if (mounted && revision == _packageRevision) {
        setState(() {
          packageError = error;
          packageLoading = false;
          availableOrder = null;
        });
        _syncAlert();
      }
    } finally {
      _refreshingPackages = false;
    }
  }

  void _availabilityChanged() {
    final value = api.availabilityChanges.value;
    if (mounted && value != null) {
      setState(() => online = value);
      _syncAlert();
    }
  }

  Future<void> changeAvailability(bool value) async {
    final isPackages = widget.id == 'order_request';
    if (_changingPackageAvailability) return;
    setState(() => _changingPackageAvailability = true);
    if (isPackages) {
      _packageRevision++;
    }
    try {
      await runApi(() async {
        if (value) prepareOrderAlert();
        await api.setAvailability(value);
        if (mounted) {
          setState(() => online = value);
          _syncAlert();
          if (value && widget.id == 'dashboard' && api.enabled) {
            await refreshOrder();
          }
        }
      });
    } finally {
      if (mounted) {
        setState(() => _changingPackageAvailability = false);
        if (isPackages) await _refreshPackages(refreshAvailability: true);
      }
    }
  }

  bool _refreshingHomeOrder = false;

  Future<void> refreshOrder() async {
    if (!mounted ||
        !api.enabled ||
        api.token == null ||
        (!online && activeOrder == null) ||
        _refreshingHomeOrder ||
        acceptingOrder) {
      return;
    }
    _refreshingHomeOrder = true;
    try {
      if (activeOrder != null) {
        final current = await api.loadCurrentOrder();
        if (!mounted) return;
        if (current != null &&
            ['delivered', 'failed', 'cancelled'].contains(current['status'])) {
          api.currentOrderId = null;
        }
        setState(() {
          activeOrder =
              current != null &&
                  ![
                    'delivered',
                    'failed',
                    'cancelled',
                  ].contains(current['status'])
              ? current
              : null;
        });
      }
      final order = online && activeOrder == null
          ? await api.loadAvailableOrder()
          : null;
      if (!mounted) return;
      final id = order?['id'] as String?;
      if (id != null && id != alertedOrderId) {
        alertedOrderId = id;
      }
      setState(() {
        availableOrder = order;
        orderLoaded = true;
      });
      _syncAlert();
    } catch (error) {
      if (mounted) message(error.toString());
    } finally {
      _refreshingHomeOrder = false;
    }
  }

  int get secondsRemaining {
    if (!api.enabled && availableOrder?['expiresAt'] == null) return 30;
    return offerSecondsRemaining(availableOrder?['expiresAt'], DateTime.now());
  }

  void _syncAlert() {}

  @override
  Widget build(BuildContext context) {
    if (widget.id == 'pickup_navigation' ||
        widget.id == 'delivery_navigation') {
      if (api.enabled && !orderLoaded) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (api.enabled && activeOrder == null) {
        return Scaffold(
          body: Center(
            child: TextButton(
              onPressed: refreshTask,
              child: const Text('Delivery unavailable. Retry'),
            ),
          ),
        );
      }
      final pickup = widget.id == 'pickup_navigation';
      return PickupNavigationView(
        orderId: '${activeOrder?['id'] ?? ''}',
        pickup: pickup,
        arrivalConfirmed: pickup && activeOrder?['status'] == 'at_pickup',
        testMode: activeOrder?['environment'] == 'test',
        destination:
            activeOrder?[pickup ? 'store' : 'customer']
                as Map<String, dynamic>?,
        onArrived: () {
          if (!pickup) return advance('at_delivery', 'delivery_verification');
          if (activeOrder?['status'] == 'at_pickup') {
            return go('pickup_verification');
          }
          return advance('at_pickup', 'pickup_verification');
        },
        onModules: () => _showModules(context),
      );
    }
    if (const {
      'pickup_verification',
      'package_handover',
      'delivery_verification',
    }.contains(widget.id)) {
      final pickup = widget.id != 'delivery_verification';
      return DeliveryVerificationView(
        pickup: pickup,
        photo: currentProofPhoto,
        capturing: capturingPhoto,
        submitting: submittingProof,
        sealIntact: checked,
        error: proofError,
        onSealChanged: (value) => setState(() => checked = value),
        onPhoto: captureProofPhoto,
        onConfirm: () => pickup
            ? confirmWithPhoto('picked_up', 'delivery_navigation', {
                'sealIntact': checked,
              })
            : confirmWithPhoto('delivered', 'delivery_success', {
                'proofType': 'photo',
              }),
        onUnable: () => go('failed_delivery'),
        onCallCustomer: () async {
          final customer = activeOrder?['customer'];
          final phone = customer is Map
              ? customer['phone'] ?? customer['phoneNumber']
              : null;
          if (normalizedPhone(phone) == null) {
            message('No customer contact number is available.');
          } else if (!await openPhoneDialer(phone)) {
            message('Could not open the phone dialer on this device.');
          }
        },
        onModules: () => _showModules(context),
      );
    }
    if (widget.id == 'order_details') {
      return DeliveryTaskView(
        order: activeOrder,
        loading: !orderLoaded,
        demo: !api.enabled,
        navigate: go,
        refresh: refreshTask,
      );
    }
    if (widget.id == 'order_request') {
      return PackageOrdersView(
        orders: packageOrders,
        online: online,
        loading: api.enabled && packageLoading,
        error: packageError,
        pendingOrderId: pickingOrderId,
        changingAvailability: _changingPackageAvailability,
        onRefresh: () => _refreshPackages(refreshAvailability: true),
        onGoOnline: () => changeAvailability(true),
        onPick: _acceptOrder,
        navigate: go,
        bottomClearance: widget.bottomClearance,
      );
    }
    if (widget.id == 'dashboard') {
      if (dashboardLoadFailed && dashboardData == null) {
        return Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Could not load Home.'),
                TextButton(
                  onPressed: () {
                    setState(() => dashboardLoadFailed = false);
                    refreshDashboard();
                  },
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        );
      }
      return HomeDashboardView(
        unreadNotifications: _unreadNotifications,
        bottomClearance: widget.bottomClearance,
        online: online,
        demo: !api.enabled,
        loading:
            api.enabled && (dashboardData == null || dashboardProfile == null),
        summary: dashboardData,
        profile: dashboardProfile,
        order: activeOrder,
        onAvailability: changeAvailability,
        changingAvailability: _changingPackageAvailability,
        navigate: go,
        refresh: refreshDashboard,
        offer: online && availableOrder != null && secondsRemaining > 0
            ? _requestCard()
            : null,
      );
    }
    final module = moduleById(widget.id);
    return Scaffold(
      backgroundColor: captainBackground,
      appBar: AppBar(
        title: CaptainText(
          module.title,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        backgroundColor: Colors.white,
        foregroundColor: captainNavy,
        actions: [
          IconButton(
            tooltip: context.tr('All modules'),
            onPressed: () => _showModules(context),
            icon: const Icon(Icons.apps_rounded),
          ),
        ],
      ),
      body: SafeArea(
        bottom: widget.bottomClearance == null,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            18,
            18,
            18,
            widget.bottomClearance ?? 18,
          ),
          children: [..._content(), if (!api.enabled) _flowLinks()],
        ),
      ),
    );
  }

  List<Widget> _content() => switch (widget.id) {
    'login' => [
      _hero(Icons.person, 'Welcome Back', 'Enter your credentials'),
      _button('Continue', () => Navigator.of(context).pushNamed('/login')),
    ],
    'registration' => [
      _hero(
        Icons.person_add_alt_1,
        'Create Your Account',
        'Basic details to get started',
      ),
      _field('Full name', 'Your name', name),
      _field('Email', 'you@example.com', email),
      _field('City', 'Your city', city),
      _button(
        'Continue',
        () => runApi(() async {
          final errors = [
            FieldValidation.text(name.text, 'your full name', min: 2),
            FieldValidation.email(email.text),
            FieldValidation.text(city.text, 'your city'),
          ].whereType<String>();
          if (errors.isNotEmpty) throw CaptainApiException(errors.first);
          await api.request('PATCH', '/captain/me', {
            'name': name.text,
            'email': email.text,
            'city': city.text,
          });
          if (mounted) go('kyc');
        }),
      ),
    ],
    'kyc' => [
      _hero(
        Icons.verified_user,
        'Complete KYC',
        'Verify your identity to start',
      ),
      _tile(
        'Identity proof',
        'Aadhaar / Voter ID',
        Icons.badge_outlined,
        onTap: () => message('Document upload coming soon'),
      ),
      _tile(
        'Driving licence',
        'Upload your licence',
        Icons.person_outline,
        onTap: () => message('Document upload coming soon'),
      ),
      _tile(
        'Vehicle RC',
        'Registration certificate',
        Icons.directions_car_outlined,
        onTap: () => message('Document upload coming soon'),
      ),
      _tile(
        'Selfie verification',
        'Capture and verify',
        Icons.camera_alt_outlined,
        onTap: () => message('Camera verification coming soon'),
      ),
      _button('Continue', () => go('vehicle')),
    ],
    'vehicle' => [
      _hero(Icons.two_wheeler, 'My Vehicle', 'Manage your delivery vehicle'),
      _card(
        Column(
          children: [
            const Icon(Icons.two_wheeler, size: 90, color: captainBlue),
            const CaptainText(
              'TN 09 AB 4321',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const CaptainText('Honda Activa 6G'),
            const SizedBox(height: 8),
            _badge('Active', AppPalette.cyan),
          ],
        ),
      ),
      _tile('Vehicle details', 'Registration and model', Icons.info_outline),
      _tile('Documents', 'RC and insurance', Icons.folder_outlined),
      _tile(
        'Renewal alerts',
        'Stay up to date',
        Icons.notification_important_outlined,
      ),
      _button('Continue to Dashboard', () => go('dashboard')),
    ],
    'dashboard' => [
      _hero(
        Icons.waving_hand,
        'Good Morning, Rider!',
        'Your delivery overview',
      ),
      _tile(
        'Status',
        online ? 'Online' : 'Offline',
        Icons.circle,
        trailing: Switch(value: online, onChanged: changeAvailability),
      ),
      if (!api.enabled)
        _tile(
          'Demo mode',
          'Run with CAPTAIN_API_URL to receive live orders',
          Icons.info_outline,
        ),
      if (api.enabled && api.token == null)
        _tile(
          'Sign in required',
          'Sign in to receive orders',
          Icons.login,
          onTap: () => go('login'),
        ),
      if (online && availableOrder != null && secondsRemaining > 0)
        _requestCard(),
      if (api.enabled && online && availableOrder == null)
        _tile(
          'Waiting for orders',
          orderLoaded
              ? 'No new orders yet. Checking every 2 seconds.'
              : 'Checking for orders...',
          Icons.inbox_outlined,
        ),
      if (api.enabled && api.token != null)
        _outline('Test order sound and vibration', () async {
          message(await testOrderAlert());
        }),
      if (api.enabled && api.token != null)
        _outline(
          'Create test order',
          () => runApi(() async {
            prepareOrderAlert();
            await api.createTestOrder();
            if (mounted) {
              await refreshOrder();
              final data = await api.dashboard();
              if (mounted) setState(() => dashboardData = data);
            }
          }),
        ),
      _summary(
        'Today’s Summary',
        '${dashboardData?['deliveries'] ?? (api.enabled ? 0 : 12)}',
        'Deliveries',
        '₹${dashboardData?['earnings'] ?? (api.enabled ? 0 : '1,260')}',
        'Earnings',
      ),
      Row(
        children: [
          Expanded(
            child: _stat(
              'New Orders',
              '${dashboardData?['newOrders'] ?? 3}',
              Icons.shopping_bag_outlined,
              () => go('order_request'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _stat(
              'In Progress',
              '${dashboardData?['inProgress'] ?? 1}',
              Icons.inventory_2_outlined,
              () => go('order_details'),
            ),
          ),
        ],
      ),
      _section('Quick access'),
      _tile(
        'Go Online',
        'Manage availability',
        Icons.toggle_on_outlined,
        onTap: () => go('availability'),
      ),
      _tile(
        'Order history',
        'Past deliveries',
        Icons.history,
        onTap: () => go('history'),
      ),
    ],
    'availability' => [
      _hero(
        Icons.toggle_on_outlined,
        online ? 'You are Online' : 'Go Online',
        online
            ? 'You will receive nearby delivery orders.'
            : 'Start receiving delivery requests',
      ),
      _card(Switch.adaptive(value: online, onChanged: changeAvailability)),
      _button(online ? 'View New Orders' : 'Go Online', () {
        if (online) {
          go('order_request');
        } else {
          changeAvailability(true);
        }
      }),
      if (online) _outline('Go Offline', () => changeAvailability(false)),
    ],
    'order_details' => [
      _orderHeader(),
      _tile(
        'Pickup',
        '${activeOrder?['store']?['name'] ?? 'Loading...'}, ${activeOrder?['store']?['address'] ?? activeOrder?['store']?['area'] ?? ''}',
        Icons.local_pharmacy_outlined,
      ),
      _tile(
        'Customer',
        '${activeOrder?['customer']?['name'] ?? 'Loading...'}',
        Icons.person_outline,
      ),
      _tile(
        'Items',
        '${activeOrder?['items'] ?? 0} items',
        Icons.inventory_2_outlined,
      ),
      _tile(
        'Payment',
        activeOrder?['collect'] == null
            ? 'Prepaid'
            : context.tr('Collect ₹{amount}', {
                'amount': '${activeOrder?['collect']}',
              }),
        Icons.payments_outlined,
      ),
      _button('Navigate to Pickup', () => go('pickup_navigation')),
    ],
    'pickup_navigation' => [
      _navigationCard(
        'Pickup',
        activeOrder?['store'] as Map<String, dynamic>?,
        true,
      ),
      _button(
        'Arrived at Pickup',
        () => advance('at_pickup', 'pickup_verification'),
      ),
    ],
    'pickup_verification' || 'package_handover' => [
      _hero(
        Icons.photo_camera_outlined,
        widget.id == 'pickup_verification'
            ? 'Pickup Verification'
            : 'Verify Pickup',
        'Take a photo of the package at pickup',
      ),
      _tile('Package count', '1 package', Icons.shopping_bag_outlined),
      _tile(
        'Seal intact',
        checked ? 'Yes' : 'Tap to confirm',
        Icons.verified_outlined,
        onTap: () => setState(() => checked = !checked),
      ),
      photoCapture(),
      _button(
        submittingProof ? 'Uploading photo...' : 'Confirm Pickup',
        () => confirmWithPhoto('picked_up', 'delivery_navigation', {
          'sealIntact': checked,
        }),
      ),
    ],
    'delivery_navigation' => [
      _navigationCard(
        'Delivery',
        (const {
              'picked_up',
              'at_delivery',
              'delivered',
              'failed',
              'return_requested',
            }).contains(activeOrder?['status'])
            ? (activeOrder?['customer'] as Map<String, dynamic>?)
            : null,
        false,
      ),
      _button(
        'Arrived at Delivery',
        () => advance('at_delivery', 'delivery_verification'),
      ),
    ],
    'delivery_verification' => [
      _hero(
        Icons.photo_camera_outlined,
        'Confirm Delivery',
        'Take a photo before completing delivery',
      ),
      const CaptainText('Take a clear photo of the delivered package.'),
      photoCapture(),
      _button(
        submittingProof ? 'Uploading photo...' : 'Complete Delivery',
        () => confirmWithPhoto('delivered', 'delivery_success', {
          'proofType': 'photo',
        }),
      ),
      if (submittingProof) const LinearProgressIndicator(),
      if (proofError != null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: CaptainText(
            proofError!,
            style: const TextStyle(color: Colors.red),
          ),
        ),
      _outline('Unable to Deliver', () => go('failed_delivery')),
    ],
    'delivery_success' => [
      _hero(
        Icons.check_circle,
        'Delivery Completed!',
        '#${activeOrder?['id'] ?? 'Order'}',
      ),
      _summary(
        'Earned',
        '₹${activeOrder?['fee'] ?? 0}',
        'Distance',
        '${activeOrder?['deliveryKm'] ?? 0} km',
        'Delivery',
      ),
      _button('Back to Home', () => go('dashboard')),
    ],
    'failed_delivery' => [
      _hero(
        Icons.assignment_return_outlined,
        'Delivery Failed?',
        'Select a reason',
      ),
      for (final reason in ['Customer not reachable'])
        _tile(
          reason,
          '',
          selected == reason
              ? Icons.radio_button_checked
              : Icons.radio_button_unchecked,
          onTap: () => setState(() => selected = reason),
        ),
      _button(
        'Request Return',
        () => selected.isEmpty
            ? message('Select a reason first')
            : runApi(() async {
                await api.orderAction('failed', {
                  'reason': 'customer_not_reachable',
                });
                await api.orderAction('return_requested');
                if (mounted) message('Return request recorded');
              }),
      ),
    ],
    'history' => [
      _hero(Icons.history, 'Order History', 'Your orders'),
      if (api.enabled && historyOrders.isEmpty)
        _tile(
          'No completed orders',
          'Delivered orders will appear here',
          Icons.history,
        ),
      if (api.enabled)
        for (final order in historyOrders)
          _tile(
            '${order['id']} · ${order['status']}',
            '₹${order['fee'] ?? 0}',
            Icons.receipt_long,
          ),
      if (!api.enabled)
        _tile(
          '#ORD-98234 · Delivered',
          'Today · ₹72',
          Icons.check_circle_outline,
        ),
    ],
    'support' => [
      _hero(Icons.support_agent, 'Help & Support', 'How can we help?'),
      _tile(
        'FAQs',
        'Common questions',
        Icons.help_outline,
        onTap: () => message('FAQ content coming soon'),
      ),
      _tile(
        'Raise a Ticket',
        'Get support from our team',
        Icons.confirmation_number_outlined,
        onTap: () => message('Support ticket integration coming soon'),
      ),
      _tile(
        'My Tickets',
        'Track your requests',
        Icons.folder_outlined,
        onTap: () => message('No tickets yet'),
      ),
      _tile(
        'Contact Support',
        'Call or chat with us',
        Icons.phone_outlined,
        onTap: () => message('Contact details coming soon'),
      ),
    ],
    'safety' => [
      _hero(Icons.shield_outlined, 'Safety', 'Get help during a delivery'),
      _card(const Icon(Icons.sos, size: 116, color: AppPalette.navy)),
      _button('SOS', () => message('SOS service integration coming soon')),
      _tile(
        'Share Live Location',
        'Keep trusted contacts informed',
        Icons.location_on_outlined,
      ),
      _tile(
        'Emergency Contacts',
        'Manage your contacts',
        Icons.contacts_outlined,
      ),
      _tile(
        'Report an Incident',
        'Tell us what happened',
        Icons.report_outlined,
      ),
    ],
    'profile' => [
      _hero(
        Icons.account_circle,
        'My Profile',
        'Suryaprakash S. · Rider ID: CPT1024',
      ),
      _tile('View / Edit Profile', 'Personal information', Icons.edit_outlined),
      _tile(
        'KYC Status',
        'Verified',
        Icons.verified_user_outlined,
        onTap: () => go('kyc'),
      ),
      _tile(
        'Vehicle Details',
        'TN 09 AB 4321',
        Icons.two_wheeler,
        onTap: () => go('vehicle'),
      ),
      _tile(
        'Bank Account',
        '•••• 6789',
        Icons.account_balance_outlined,
        onTap: () => go('wallet'),
      ),
    ],
    'settings' => [
      _hero(Icons.settings_outlined, 'Settings', 'App preferences'),
      _tile('Language', 'English', Icons.language_outlined),
      _tile(
        'Notifications',
        'Enabled',
        Icons.notifications_outlined,
        trailing: Switch(
          value: checked,
          onChanged: (value) => setState(() => checked = value),
        ),
      ),
      _tile('Navigation App', 'Google Maps', Icons.navigation_outlined),
      _tile('App Update', 'v1.0.0', Icons.system_update_outlined),
      _tile(
        'Privacy & Terms',
        '',
        Icons.privacy_tip_outlined,
        onTap: () => Navigator.pushNamed(context, '/privacy'),
      ),
      _outline(
        'Logout',
        () => runApi(() async {
          await api.request('POST', '/auth/logout');
          await api.clearSession();
          if (mounted) go('login');
        }),
      ),
    ],
    _ => [_hero(Icons.dashboard, 'Rider', 'Choose a module')],
  };

  Widget _hero(IconData icon, String title, String subtitle) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Column(
      children: [
        CircleAvatar(
          radius: 38,
          backgroundColor: AppPalette.mint.withValues(alpha: .22),
          child: Icon(icon, size: 40, color: captainBlue),
        ),
        const SizedBox(height: 16),
        CaptainText(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.w800,
            color: captainNavy,
          ),
        ),
        const SizedBox(height: 6),
        CaptainText(
          subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, color: AppPalette.navy),
        ),
      ],
    ),
  );

  Widget _requestCard() {
    final order = availableOrder!;
    final green = const Color(0xFF00B995);
    return Container(
      margin: const EdgeInsets.only(top: 18, bottom: 18),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22024A73),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 52,
              height: 5,
              margin: const EdgeInsets.only(bottom: 22),
              decoration: BoxDecoration(
                color: const Color(0xFFA7B1BC),
                borderRadius: BorderRadius.circular(5),
              ),
            ),
          ),
          Row(
            children: [
              _badge('✚  New Order', green),
              const Spacer(),
              _badge(
                '◷  ${offerCountdown(secondsRemaining)}',
                Colors.redAccent,
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              CaptainText(
                '₹${order['fee'] ?? 72}',
                style: const TextStyle(
                  fontSize: 38,
                  fontWeight: FontWeight.w800,
                  color: captainNavy,
                ),
              ),
              const SizedBox(width: 14),
              _badge('📍 ${order['pickupKm'] ?? 2.4} km', green),
            ],
          ),
          const SizedBox(height: 15),
          _requestStop(
            Icons.storefront,
            Colors.green,
            context.tr('Pickup – {name}', {
              'name': '${order['store']?['name'] ?? 'City Care Medicals'}',
            }),
            '${order['store']?['address'] ?? order['store']?['area'] ?? ''}',
            Icons.near_me_outlined,
          ),
          const SizedBox(height: 15),
          _requestStop(
            Icons.location_on,
            Colors.redAccent,
            context.tr('Drop-off'),
            '${order['customer']?['area'] ?? ''}',
            Icons.phone_outlined,
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F9FC),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _requestFact(
                    Icons.medication_outlined,
                    'Items',
                    '${order['items'] ?? 3} Items',
                  ),
                ),
                const SizedBox(height: 38, child: VerticalDivider(width: 1)),
                Expanded(
                  child: _requestFact(
                    Icons.inventory_2_outlined,
                    'Weight',
                    '${order['weightKg'] ?? '~ 1.2'} kg',
                  ),
                ),
                const SizedBox(height: 38, child: VerticalDivider(width: 1)),
                Expanded(
                  child: _requestFact(
                    Icons.payments_outlined,
                    'Collect',
                    order['collect'] == null
                        ? 'Prepaid'
                        : '₹${order['collect']}',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          AcceptOrderSlider(
            key: ValueKey(order['id']),
            enabled: secondsRemaining > 0 && online,
            busy: acceptingOrder,
            onAccept: _acceptOrder,
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.close_rounded, size: 18),
              onPressed: () {
                declinedOrderId = '${availableOrder?['id']}';
                api.rejectOrder(declinedOrderId!);
                setState(() {
                  availableOrder = null;
                  alertedOrderId = null;
                });
                _syncAlert();
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF64748B),
                side: const BorderSide(color: Color(0xFFD8E2EA)),
                minimumSize: const Size(0, 46),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              label: const CaptainText('Decline order'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _requestStop(
    IconData icon,
    Color color,
    String title,
    String subtitle,
    IconData action,
  ) => Row(
    children: [
      CircleAvatar(
        backgroundColor: color,
        child: Icon(icon, color: Colors.white),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CaptainText(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: captainNavy,
              ),
            ),
            CaptainText(
              subtitle,
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
        ),
      ),
      Icon(action, color: captainBlue),
    ],
  );

  Widget _requestFact(IconData icon, String label, String value) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, color: const Color(0xFF00976D), size: 20),
      const SizedBox(height: 4),
      CaptainText(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 11, color: Colors.black54),
      ),
      CaptainText(
        value,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
      ),
    ],
  );

  Future<void> _acceptOrder([String? requestedId]) async {
    if (acceptingOrder) return;
    if (requestedId == null &&
        (secondsRemaining == 0 || availableOrder == null)) {
      return;
    }
    if (!online) {
      message('Go online to receive delivery requests.');
      return;
    }
    if (requestedId != null &&
        !packageOrders.any((order) => order['id'] == requestedId)) {
      message('This order is no longer available.');
      return;
    }
    final orderId = requestedId ?? availableOrder!['id'] as String;
    _packageRevision++;
    setState(() {
      acceptingOrder = true;
      pickingOrderId = requestedId;
    });
    _syncAlert();
    try {
      await api.acceptOrder(orderId);
      if (!mounted) return;
      _removeAcceptedOffer(orderId);
      unawaited(
        go('order_details').then((_) {
          if (requestedId != null && mounted) return _refreshPackages();
        }),
      );
    } catch (error) {
      if (!mounted) return;
      if (error is CaptainApiException &&
          (error.statusCode == 404 ||
              (error.statusCode == 409 &&
                  (error.message.contains('no longer available') ||
                      error.message.contains('already accepted')))) &&
          !error.message.startsWith('Go online')) {
        _removeAcceptedOffer(orderId);
        message('This order is no longer available.');
      } else if (requestedId != null &&
          error is CaptainApiException &&
          (error.statusCode == 401 ||
              error.isNetwork ||
              (error.statusCode ?? 0) >= 500)) {
        setState(() => packageError = error);
      } else {
        message(error.toString());
      }
    } finally {
      if (mounted) {
        setState(() {
          acceptingOrder = false;
          pickingOrderId = null;
        });
        _syncAlert();
        if (requestedId != null &&
            packageError == null &&
            ModalRoute.of(context)?.isCurrent == true) {
          unawaited(_refreshPackages(refreshAvailability: true));
        }
      }
    }
  }

  void _removeAcceptedOffer(String id) {
    setState(() {
      packageOrders = packageOrders
          .where((order) => order['id'] != id)
          .toList();
      if (availableOrder?['id'] == id) {
        availableOrder = packageOrders.firstOrNull;
      }
    });
  }

  Widget _card(Widget child) => Card(
    color: Colors.white,
    elevation: 0,
    margin: const EdgeInsets.only(bottom: 12),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    child: Padding(padding: const EdgeInsets.all(20), child: child),
  );

  Widget _tile(
    String title,
    String subtitle,
    IconData icon, {
    VoidCallback? onTap,
    Widget? trailing,
  }) => _card(
    ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: AppPalette.mint.withValues(alpha: .22),
        child: Icon(icon, color: captainBlue),
      ),
      title: CaptainText(
        title,
        style: const TextStyle(fontWeight: FontWeight.w700, color: captainNavy),
      ),
      subtitle: subtitle.isEmpty ? null : CaptainText(subtitle),
      trailing:
          trailing ?? (onTap == null ? null : const Icon(Icons.chevron_right)),
      onTap: onTap,
    ),
  );

  Widget _field(
    String label,
    String hint, [
    TextEditingController? controller,
    TextInputType? type,
  ]) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextFormField(
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: (value) => label == 'Email'
          ? FieldValidation.email(value)
          : FieldValidation.text(
              value,
              label,
              min: label == 'Full name' ? 2 : 1,
            ),
      controller: controller,
      keyboardType: type,
      decoration: InputDecoration(
        labelText: context.tr(label),
        hintText: context.tr(hint),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    ),
  );

  Widget _button(String label, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(top: 10, bottom: 8),
    child: SizedBox(
      width: double.infinity,
      height: 52,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: captainBlue,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: CaptainText(
          label,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    ),
  );

  Widget _outline(String label, VoidCallback onTap) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton(onPressed: onTap, child: CaptainText(label)),
    ),
  );

  Widget _summary(
    String title,
    String value1,
    String label1,
    String value2,
    String label2,
  ) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [AppPalette.cyan, AppPalette.navy],
      ),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CaptainText(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: _summaryValue(value1, label1)),
            Expanded(child: _summaryValue(value2, label2)),
          ],
        ),
      ],
    ),
  );

  Widget _summaryValue(String value, String label) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      CaptainText(
        value,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 24,
          fontWeight: FontWeight.w800,
        ),
      ),
      CaptainText(label, style: const TextStyle(color: Colors.white70)),
    ],
  );

  Widget _stat(String label, String value, IconData icon, VoidCallback onTap) =>
      InkWell(
        onTap: onTap,
        child: _card(
          Column(
            children: [
              Icon(icon, color: captainBlue),
              const SizedBox(height: 8),
              CaptainText(label),
              CaptainText(
                value,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      );

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 12, 2, 10),
    child: CaptainText(
      title,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: captainNavy,
      ),
    ),
  );

  Widget _badge(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: CaptainText(
      text,
      style: TextStyle(color: color, fontWeight: FontWeight.bold),
    ),
  );

  Widget _orderHeader() => Column(
    children: [
      _hero(
        Icons.receipt_long,
        'Order Details',
        '#${activeOrder?['id'] ?? 'Order'}',
      ),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _badge('Pickup', AppPalette.cyan),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 10),
            child: Icon(Icons.arrow_forward, size: 18),
          ),
          _badge('Deliver', captainBlue),
        ],
      ),
      const SizedBox(height: 20),
    ],
  );

  Widget _navigationCard(
    String stop,
    Map<String, dynamic>? destination,
    bool isPickup,
  ) {
    final directions = googleMapsDirections(
      destination,
      allowPlaceSearch: isPickup,
    );
    final name = '${destination?['name'] ?? 'Destination unavailable'}';
    final address = '${destination?['address'] ?? destination?['area'] ?? ''}';
    final latitude = destination?['latitude'] ?? destination?['lat'];
    final longitude = destination?['longitude'] ?? destination?['lng'];
    final lat = latitude is num
        ? latitude.toDouble()
        : double.tryParse('$latitude');
    final lng = longitude is num
        ? longitude.toDouble()
        : double.tryParse('$longitude');
    final position =
        lat != null &&
            lng != null &&
            lat >= -90 &&
            lat <= 90 &&
            lng >= -180 &&
            lng <= 180
        ? LatLng(lat, lng)
        : null;
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.map_outlined, size: 70, color: captainBlue),
          const SizedBox(height: 12),
          CaptainText(
            '$stop navigation',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: captainNavy,
            ),
          ),
          const SizedBox(height: 8),
          CaptainText(
            name,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if (address.isNotEmpty) CaptainText(address),
          if (position != null) ...[
            const SizedBox(height: 14),
            SizedBox(
              height: 220,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: GoogleMap(
                  initialCameraPosition: CameraPosition(
                    target: position,
                    zoom: 15,
                  ),
                  markers: {
                    Marker(
                      markerId: const MarkerId('destination'),
                      position: position,
                    ),
                  },
                  myLocationButtonEnabled: false,
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          CaptainText(
            directions == null
                ? 'A precise address or coordinates are needed for safe navigation. Ask for the correct location before travelling.'
                : destination?['address'] == null &&
                      destination?['latitude'] == null &&
                      destination?['lat'] == null
                ? 'Check the exact shop in Google Maps before travelling.'
                : 'Google Maps will open with driving directions from your current location.',
          ),
          if (directions != null)
            _button('Open Google Maps', () async {
              try {
                if (!await openGoogleMapsDirections(
                      destination,
                      allowPlaceSearch: isPickup,
                    ) &&
                    mounted) {
                  message('Could not open Google Maps on this device.');
                }
              } catch (_) {
                if (mounted) {
                  message('Could not open Google Maps on this device.');
                }
              }
            }),
        ],
      ),
    );
  }

  Widget _flowLinks() {
    final previous = previousModule(widget.id);
    final next = nextModule(widget.id);
    return Padding(
      padding: const EdgeInsets.only(top: 28, bottom: 16),
      child: Row(
        children: [
          if (previous != null)
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => Navigator.of(
                  context,
                ).pushReplacementNamed('/${previous.id}'),
                icon: const Icon(Icons.arrow_back, size: 18),
                label: CaptainText(
                  'Previous: {section}',
                  values: {'section': context.tr(previous.title)},
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          if (previous != null && next != null) const SizedBox(width: 10),
          if (next != null)
            Expanded(
              child: FilledButton.icon(
                onPressed: () =>
                    Navigator.of(context).pushReplacementNamed('/${next.id}'),
                icon: const Icon(Icons.arrow_forward, size: 18),
                label: CaptainText(
                  'Next: {section}',
                  values: {'section': context.tr(next.title)},
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showModules(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .75,
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(18),
              child: CaptainText(
                'Rider Modules',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: captainModules.length,
                itemBuilder: (context, index) {
                  final module = captainModules[index];
                  return ListTile(
                    leading: Icon(module.icon, color: captainBlue),
                    title: CaptainText(
                      '${index + 1}. ${context.tr(module.title)}',
                    ),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      go(module.id);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
