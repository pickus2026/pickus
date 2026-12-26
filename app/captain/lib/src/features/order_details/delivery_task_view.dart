import 'package:captain/src/core/widgets/bike_loader.dart';
import 'package:flutter/material.dart';
import '../../core/captain_locale.dart';
import '../../core/phone_call.dart';

const _navy = Color(0xFF112951);
const _blue = Color(0xFF007CF5);
const _teal = Color(0xFF00B7B9);
const _pale = Color(0xFFE5F6FF);

class DeliveryTaskView extends StatelessWidget {
  const DeliveryTaskView({
    super.key,
    required this.order,
    required this.loading,
    required this.demo,
    required this.navigate,
    required this.refresh,
  });
  final Map<String, dynamic>? order;
  final bool loading, demo;
  final ValueChanged<String> navigate;
  final Future<void> Function() refresh;

  bool get _pickedUp => const {
    'picked_up',
    'at_delivery',
    'delivered',
    'failed',
    'return_requested',
  }.contains(_status);

  String get _status => '${order?['status'] ?? 'accepted'}';
  int get _step => switch (_status) {
    'picked_up' => 3,
    'at_delivery' => 3,
    'delivered' => 4,
    'at_pickup' => 1,
    _ => 1,
  };
  String get _statusLabel => switch (_status) {
    'at_pickup' => 'At Pickup',
    'picked_up' => 'Out for Delivery',
    'at_delivery' => 'At Customer',
    'delivered' => 'Delivered',
    'failed' => 'Delivery Failed',
    'return_requested' => 'Return Requested',
    _ => 'Pickup Pending',
  };
  String get _distance {
    final km = order?['deliveryKm'] ?? order?['deliveryRouteKm'];
    if (km is! num) return '— km';
    return '${km.toStringAsFixed(2)} km';
  }

  String get _eta => order?['estimatedMinutes'] != null
      ? '${order!['estimatedMinutes']} min'
      : demo
      ? '18 min'
      : '—';
  Map<String, dynamic>? _destination(String key) =>
      order?[key] is Map ? Map<String, dynamic>.from(order![key] as Map) : null;

  void _message(BuildContext context, String text) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: CaptainText(text)));
  Future<void> _call(
    BuildContext context,
    Map<String, dynamic>? destination,
  ) async {
    final phone = destination?['phone'] ?? destination?['phoneNumber'];
    if (normalizedPhone(phone) == null) {
      _message(context, 'No contact number is available for this stop.');
      return;
    }
    if (!await openPhoneDialer(phone) && context.mounted) {
      _message(context, 'Could not open the phone dialer on this device.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF0F9FF),
    body: BikeRefreshIndicator(
      onRefresh: refresh,
      child: LayoutBuilder(
        builder: (context, viewport) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                children: [
                  _header(context),
                  if (loading)
                    const Padding(
                      padding: EdgeInsets.all(40),
                      child: BikeLoader(),
                    )
                  else if (order == null)
                    Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.inventory_2_outlined,
                            size: 48,
                            color: _blue,
                          ),
                          const SizedBox(height: 12),
                          const CaptainText(
                            'No active order selected',
                            style: TextStyle(
                              color: _navy,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          TextButton(
                            onPressed: () => navigate('order_request'),
                            child: const CaptainText('View available orders'),
                          ),
                        ],
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 14, 12, 0),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight:
                              (viewport.maxHeight -
                                      140 -
                                      MediaQuery.paddingOf(context).top -
                                      14)
                                  .clamp(0, double.infinity),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _summary(),
                            const SizedBox(height: 7),
                            _progress(),
                            const SizedBox(height: 8),
                            _mapPreview(context),
                            const SizedBox(height: 8),
                            _card(
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 11,
                                ),
                                child: Column(
                                  children: [
                                    _stop(context, true),
                                    if (_pickedUp)
                                      const Padding(
                                        padding: EdgeInsets.symmetric(
                                          vertical: 10,
                                          horizontal: 12,
                                        ),
                                        child: Divider(
                                          height: 1,
                                          color: Color(0xFFDDEBF6),
                                        ),
                                      ),
                                    if (_pickedUp) _stop(context, false),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 9),
                            _package(),
                            const SizedBox(height: 12),
                            if (![
                              'delivered',
                              'failed',
                              'return_requested',
                            ].contains(_status))
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                child: SizedBox(
                                  width: double.infinity,
                                  child: FilledButton.icon(
                                    onPressed: () => navigate(switch (_status) {
                                      'picked_up' => 'delivery_navigation',
                                      'at_delivery' => 'delivery_verification',
                                      'at_pickup' => 'pickup_verification',
                                      _ => 'pickup_navigation',
                                    }),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: _blue,
                                      minimumSize: const Size.fromHeight(58),
                                      textStyle: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 13,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    icon: const Icon(Icons.near_me),
                                    label: CaptainText(switch (_status) {
                                      'picked_up' => 'Continue to Customer',
                                      'at_delivery' => 'Verify Delivery',
                                      'at_pickup' => 'Verify Pickup',
                                      _ => 'Go to Pickup',
                                    }),
                                  ),
                                ),
                              ),
                            SizedBox(
                              height: MediaQuery.paddingOf(context).bottom + 12,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _header(BuildContext context) => Container(
    height: 140 + MediaQuery.paddingOf(context).top,
    clipBehavior: Clip.antiAlias,
    decoration: const BoxDecoration(
      color: Color(0xFF004984),
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(20)),
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/images/orders/delivery_header.png',
          fit: BoxFit.cover,
        ),
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 9, 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    SizedBox(
                      width: 44,
                      height: 44,
                      child: IconButton(
                        tooltip: context.tr('Back'),
                        padding: EdgeInsets.zero,
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: _navy,
                        ),
                        onPressed: () {
                          if (Navigator.of(context).canPop()) {
                            Navigator.of(context).pop();
                          } else {
                            Navigator.of(
                              context,
                            ).pushReplacementNamed('/dashboard');
                          }
                        },
                        icon: const Icon(Icons.arrow_back, size: 21),
                      ),
                    ),
                    SizedBox(
                      height: 40,
                      child: TextButton.icon(
                        onPressed: () => navigate('support'),
                        style: TextButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: _navy,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        icon: const Icon(Icons.headset_mic_outlined, size: 16),
                        label: const CaptainText(
                          'Help',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                const CaptainText(
                  'Delivery Task',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const CaptainText(
                  'Active Medical Order',
                  style: TextStyle(color: Colors.white, fontSize: 14),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
  Widget _card(Widget child) => Container(
    width: double.infinity,
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Colors.white, Color(0xFFF5FAFF)],
      ),
      border: Border.all(color: const Color(0xFFE1EFF8)),
      borderRadius: BorderRadius.circular(17),
      boxShadow: const [
        BoxShadow(
          color: Color(0x182879A9),
          blurRadius: 4,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: child,
  );
  Widget _badge(String text, {Color color = _pale, Color foreground = _navy}) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(15),
        ),
        child: CaptainText(
          text,
          style: TextStyle(
            color: foreground,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
  Widget _summary() => _card(
    Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 43,
                height: 43,
                decoration: BoxDecoration(
                  color: const Color(0xFFDCF7FA),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.medical_services,
                  color: _teal,
                  size: 28,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CaptainText(
                      'Order #{order}',
                      values: {
                        'order':
                            '${order?['externalOrderId'] ?? order?['id'] ?? ''}',
                      },
                      style: const TextStyle(
                        color: _navy,
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                      ),
                    ),
                    const CaptainText(
                      'Medical Delivery',
                      style: TextStyle(fontSize: 13, color: Color(0xFF556E8D)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Align(alignment: Alignment.centerLeft, child: _badge(_statusLabel)),
          const SizedBox(height: 9),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FAFF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  _metric(
                    Icons.route_outlined,
                    _distance,
                    'Total Distance',
                    _teal,
                  ),
                  const VerticalDivider(width: 1, color: Color(0xFFD8E9F5)),
                  _metric(Icons.access_time, _eta, 'Est. Time', _blue),
                  const VerticalDivider(width: 1, color: Color(0xFFD8E9F5)),
                  _metric(
                    Icons.currency_rupee,
                    order?['fee'] is num
                        ? (order!['fee'] as num).toStringAsFixed(2)
                        : '—',
                    order?['environment'] == 'test'
                        ? 'Test Earnings'
                        : 'Estimated Earnings',
                    _teal,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
  Widget _metric(IconData icon, String value, String label, Color color) =>
      Expanded(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 21),
            const SizedBox(width: 7),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CaptainText(
                    value,
                    style: const TextStyle(
                      color: _navy,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  CaptainText(
                    label,
                    style: const TextStyle(
                      color: Color(0xFF6B7E95),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
  Widget _progress() {
    const labels = [
      'Assigned',
      'Go to Pickup',
      'Picked Up',
      'Out for Delivery',
      'Delivered',
    ];
    return _card(
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: List.generate(
            labels.length,
            (i) => Expanded(
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 2,
                          color: i == 0
                              ? Colors.transparent
                              : i <= _step
                              ? _teal
                              : const Color(0xFFB8D0E3),
                        ),
                      ),
                      Container(
                        width: 19,
                        height: 19,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i < _step || _status == 'delivered'
                              ? _teal
                              : Colors.white,
                          border: Border.all(
                            color: i == _step
                                ? _blue
                                : i < _step
                                ? _teal
                                : const Color(0xFFB0C9DF),
                            width: i == _step ? 3 : 2,
                          ),
                        ),
                        child: i < _step || _status == 'delivered'
                            ? const Icon(
                                Icons.check,
                                size: 13,
                                color: Colors.white,
                              )
                            : null,
                      ),
                      Expanded(
                        child: Container(
                          height: 2,
                          color: i == 4
                              ? Colors.transparent
                              : i < _step
                              ? _teal
                              : const Color(0xFFB8D0E3),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  CaptainText(
                    labels[i],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: i == _step ? _navy : const Color(0xFF5E7B99),
                      fontSize: 11,
                      fontWeight: i == _step
                          ? FontWeight.w800
                          : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _mapPreview(BuildContext context) => _card(
    ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      leading: const Icon(Icons.location_on_outlined, color: _blue),
      title: const CaptainText(
        'View location',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      ),
      subtitle: CaptainText(
        _pickedUp ? 'Deliver to Customer' : 'Pickup from Medical Shop',
      ),
      trailing: const Icon(Icons.route, color: _blue),
      onTap: () =>
          navigate(_pickedUp ? 'delivery_navigation' : 'pickup_navigation'),
    ),
  );
  Widget _stop(BuildContext context, bool pickup) {
    final destination = _destination(pickup ? 'store' : 'customer');
    final addressValue = destination?['address']?.toString().trim();
    final address = addressValue != null && addressValue.isNotEmpty
        ? addressValue
        : '${destination?['area'] ?? 'Address unavailable'}';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(
          pickup ? Icons.storefront : Icons.home_outlined,
          color: pickup ? _teal : const Color(0xFF00A0DA),
          size: 39,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _badge(
                pickup ? 'Pickup from Medical Shop' : 'Deliver to Customer',
              ),
              const SizedBox(height: 4),
              CaptainText(
                '${destination?['name'] ?? (pickup ? 'Medical shop' : 'Customer')}',
                style: const TextStyle(
                  color: _navy,
                  fontWeight: FontWeight.w900,
                  fontSize: 17,
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.location_on,
                    color: Color(0xFF93A9BB),
                    size: 12,
                  ),
                  Expanded(
                    child: CaptainText(
                      address,
                      style: const TextStyle(
                        color: _navy,
                        fontSize: 14,
                        height: 1.25,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 7),
        _stopButton(
          'Call',
          Icons.call,
          false,
          () => _call(context, destination),
        ),
        const SizedBox(width: 6),
        _stopButton(
          'View location',
          Icons.near_me,
          true,
          () => navigate(pickup ? 'pickup_navigation' : 'delivery_navigation'),
        ),
      ],
    );
  }

  Widget _stopButton(
    String label,
    IconData icon,
    bool filled,
    VoidCallback onTap,
  ) => SizedBox(
    width: filled ? 68 : 48,
    height: 64,
    child: Material(
      color: filled ? _blue : const Color(0xFFF8FCFF),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: filled ? _blue : const Color(0xFFD0E6F8)),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: filled ? Colors.white : _blue, size: 22),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: CaptainText(
                  label,
                  style: TextStyle(
                    color: filled ? Colors.white : _navy,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  Widget _package() => _card(
    Theme(
      data: ThemeData(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 8),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: const Color(0xFFDCF7FA),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.inventory, color: _teal, size: 28),
        ),
        title: const CaptainText(
          'Package Details',
          style: TextStyle(
            color: _navy,
            fontSize: 17,
            fontWeight: FontWeight.w900,
          ),
        ),
        subtitle: CaptainText(
          'Medicines ({count} items)',
          values: {'count': '${order?['items'] ?? 0}'},
          style: const TextStyle(color: _navy, fontSize: 12),
        ),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: CaptainText(
              order?['sealIntact'] == true
                  ? 'Package seal confirmed'
                  : 'Check that the package is sealed at pickup.',
              style: const TextStyle(color: _navy, fontSize: 12),
            ),
          ),
          const SizedBox(height: 5),
          Align(
            alignment: Alignment.centerLeft,
            child: CaptainText(
              order?['collect'] == null
                  ? 'Payment: Prepaid'
                  : 'Collect ₹{amount} on delivery',
              values: {'amount': '${order?['collect'] ?? 0}'},
              style: const TextStyle(color: _navy, fontSize: 12),
            ),
          ),
        ],
      ),
    ),
  );
}
