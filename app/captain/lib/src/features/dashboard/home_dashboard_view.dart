import 'package:captain/src/core/widgets/bike_loader.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/captain_locale.dart';
import '../../core/captain_api.dart';
import '../../core/widgets/current_location_card.dart';
import '../support/support_screen.dart';
import '../profile/profile_screen.dart' show captainProfilePhoto;

const _accent = Color(0xFF05A5C9);
const _accentTint = Color(0xFFEAF8FC);
const _accentInk = Color(0xFF006B7D);
const _surface = Color(0xFFFAFCFE);
const _routeSurface = Color(0xFFECF7FC);
const _panelShadow = BoxShadow(
  color: Color(0x260B4662),
  blurRadius: 12,
  offset: Offset(0, 6),
);
const _offlineRed = Color(0xFFB42336);
const _ink = Color(0xFF0C192C);

enum _DayPeriod {
  morning('Good Morning!'),
  afternoon('Good Afternoon!'),
  evening('Good Evening!'),
  night('Good Night!');

  const _DayPeriod(this.greeting);
  final String greeting;

  static _DayPeriod at(int hour) => switch (hour) {
    >= 5 && < 12 => morning,
    >= 12 && < 17 => afternoon,
    >= 17 && < 21 => evening,
    _ => night,
  };
}

class HomeDashboardView extends StatefulWidget {
  const HomeDashboardView({
    super.key,
    required this.online,
    required this.demo,
    required this.onAvailability,
    required this.navigate,
    required this.refresh,
    this.summary,
    this.profile,
    this.order,
    this.offer,
    this.unreadNotifications = 0,
    this.bottomClearance,
    this.changingAvailability = false,
    this.loading = false,
  });

  final bool online, demo;
  final bool changingAvailability;
  final bool loading;
  final ValueChanged<bool> onAvailability;
  final ValueChanged<String> navigate;
  final Future<void> Function() refresh;
  final Map<String, dynamic>? summary, profile, order;
  final Widget? offer;
  final int unreadNotifications;
  final double? bottomClearance;

  @override
  State<HomeDashboardView> createState() => _HomeDashboardViewState();
}

class _HomeDashboardViewState extends State<HomeDashboardView> {
  late _DayPeriod _period;
  late final Timer _greetingTimer;

  @override
  void initState() {
    super.initState();
    _period = _DayPeriod.at(DateTime.now().hour);
    _greetingTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      final period = _DayPeriod.at(DateTime.now().hour);
      if (period != _period) setState(() => _period = period);
    });
  }

  @override
  void dispose() {
    _greetingTimer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: widget.online
        ? const Color(0xFFEAF7FD)
        : const Color(0xFFFDECEF),
    body: widget.loading
        ? Center(
            child: Semantics(
              label: 'Loading home',
              child: const CircularProgressIndicator(),
            ),
          )
        : Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image(
                    color: widget.online ? null : const Color(0xFFE96678),
                    colorBlendMode: widget.online ? null : BlendMode.hue,
                    image: const AssetImage(
                      'assets/images/greetings/sky_blue_delivery_roadscape.png',
                    ),
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                    excludeFromSemantics: true,
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: widget.online
                            ? const [
                                Color(0x00F8FCFE),
                                Color(0xFFF8FCFE),
                                Color(0xFFF8FCFE),
                                Color(0xDDF0FAFE),
                              ]
                            : const [
                                Color(0x00FFF5F6),
                                Color(0xFFFFF5F6),
                                Color(0xFFFFF5F6),
                                Color(0xDDFCE8EC),
                              ],
                        stops: [0, .35, .69, 1],
                      ),
                    ),
                  ),
                  BikeRefreshIndicator(
                    onRefresh: widget.refresh,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.only(
                        bottom:
                            widget.bottomClearance ??
                            MediaQuery.paddingOf(context).bottom,
                      ),
                      child: SafeArea(
                        bottom: false,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _header(context),
                              if (widget.summary?['environment'] == 'test')
                                const Card(
                                  child: Padding(
                                    padding: EdgeInsets.all(16),
                                    child: Text(
                                      'Test mode: demo orders only. Go online to receive test delivery requests. Admin approval is required for live deliveries.',
                                    ),
                                  ),
                                ),
                              if (!widget.demo &&
                                  widget.summary?['environment'] != 'test' &&
                                  widget.profile?['kyc'] is Map &&
                                  widget.profile!['kyc']['status'] !=
                                      'approved')
                                Card(
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Text(
                                      widget.profile!['kyc']['status'] ==
                                              'rejected'
                                          ? 'Registration rejected. ${widget.profile!['kyc']['reason'] ?? 'Contact support for help.'}'
                                          : 'Your registration is awaiting admin approval. You can go online and accept orders once approved. Pull down to refresh your status.',
                                    ),
                                  ),
                                ),
                              _summary(),
                              if (!widget.demo && widget.online)
                                ValueListenableBuilder<String?>(
                                  valueListenable:
                                      CaptainApi.instance.locationStatus,
                                  builder: (context, status, _) => Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    child: Text(
                                      status ??
                                          'Checking location for nearby orders…',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color:
                                            CaptainApi
                                                    .instance
                                                    .currentPosition
                                                    .value ==
                                                null
                                            ? _offlineRed
                                            : _accentInk,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              if (!widget.demo) const CurrentLocationCard(),
                              const SizedBox(height: 16),
                              _earnings(),
                              const SizedBox(height: 16),
                              _AvailabilitySlider(
                                online: widget.online,
                                busy: widget.changingAvailability,
                                onChanged: widget.onAvailability,
                              ),
                              const SizedBox(height: 16),
                              if (widget.offer != null) ...[
                                widget.offer!,
                                const SizedBox(height: 16),
                              ],
                              _activeOrder(),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
  );

  Widget _header(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final illustrationWidth = constraints.maxWidth * .41;
      return Stack(
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 30),
            child: Row(
              children: [
                Image.asset(
                  widget.online
                      ? 'assets/images/greetings/boy_morning.png'
                      : 'assets/images/greetings/boy_evening.png',
                  width: illustrationWidth,
                  fit: BoxFit.contain,
                  alignment: Alignment.bottomCenter,
                  excludeFromSemantics: true,
                ),
                const SizedBox(width: 3),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CaptainText(
                          _period.greeting,
                          style: const TextStyle(
                            color: _ink,
                            fontSize: 16,
                            height: 1.2,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        CaptainText(
                          '${widget.profile?['name'] ?? (widget.demo ? 'Suryaprakash S.' : 'Rider')}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: widget.online ? _accentInk : _offlineRed,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            height: 1.08,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _RiderStatusBadge(online: widget.online),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: 13,
            right: 5,
            child: Row(
              children: [
                _headerAction(
                  Icons.notifications_none_rounded,
                  context.tr('Notifications'),
                  'notifications',
                  badgeCount: widget.unreadNotifications,
                ),
                const SizedBox(width: 9),
                _headerAction(
                  Icons.account_circle_outlined,
                  context.tr('Profile'),
                  'profile',
                ),
              ],
            ),
          ),
        ],
      );
    },
  );

  Widget _headerAction(
    IconData icon,
    String tooltip,
    String destination, {
    int badgeCount = 0,
  }) {
    final photo = destination == 'profile'
        ? captainProfilePhoto(widget.profile?['photoData'])
        : null;
    return IconButton(
      tooltip: tooltip,
      onPressed: () => widget.navigate(destination),
      style: IconButton.styleFrom(
        backgroundColor: const Color(0xEFFFFFFF),
        foregroundColor: _ink,
        minimumSize: const Size.square(44),
      ),
      icon: Badge(
        isLabelVisible: badgeCount > 0,
        label: Text(badgeCount > 99 ? '99+' : '$badgeCount'),
        backgroundColor: const Color(0xFFE2384D),
        child: photo == null
            ? Icon(icon, size: 24)
            : CircleAvatar(
                radius: 14,
                foregroundImage: photo,
                onForegroundImageError: (_, _) {},
                child: Icon(icon, size: 24),
              ),
      ),
    );
  }

  Widget _summary() {
    final summary = widget.summary;
    final completed =
        summary?['completed'] ??
        summary?['deliveries'] ??
        (widget.demo ? 9 : 0);
    final active = summary?['inProgress'] ?? (widget.demo ? 3 : 0);
    final cancelled = summary?['cancelled'] ?? summary?['failed'] ?? 0;
    final total = [completed, active, cancelled]
        .map((count) => int.tryParse('$count') ?? 0)
        .reduce((sum, count) => sum + count);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [_panelShadow],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 17),
        child: IntrinsicHeight(
          child: Row(
            children: [
              _stat(Icons.inventory_2_outlined, total, 'Orders', _ink),
              _statDivider,
              _stat(
                Icons.local_fire_department,
                active,
                'Active',
                const Color(0xFFEF6F31),
              ),
              _statDivider,
              _stat(Icons.thumb_up_alt, completed, 'Completed', _accentInk),
              _statDivider,
              _stat(Icons.thumb_down_alt, cancelled, 'Cancelled', _accentInk),
            ],
          ),
        ),
      ),
    );
  }

  static const _statDivider = VerticalDivider(
    width: 1,
    thickness: 1,
    color: Color(0xFFDFECF2),
  );

  Widget _stat(IconData icon, Object value, String label, Color color) =>
      Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(
            children: [
              Icon(icon, size: 23, color: color),
              const SizedBox(height: 10),
              Text(
                '$value',
                style: const TextStyle(
                  color: _ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              CaptainText(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF465365),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      );

  Widget _earnings() {
    final amount = '${widget.summary?['earnings'] ?? (widget.demo ? 1260 : 0)}'
        .replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [_panelShadow],
      ),
      child: Material(
        color: const Color(0xFF007A8F),
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF008C99), Color(0xFF00AAB5), Color(0xFF3DD0D4)],
            ),
          ),
          child: InkWell(
            onTap: () => widget.navigate('wallet'),
            child: CustomPaint(
              painter: const _EarningsWaves(),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 13,
                ),
                child: Row(
                  children: [
                    _earningsIcon(Icons.account_balance_wallet_outlined, 42),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const CaptainText(
                            "Today's Earnings",
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '₹$amount',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 25,
                              height: 1.15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const ExcludeSemantics(
                      child: SizedBox(
                        width: 66,
                        height: 44,
                        child: CustomPaint(painter: _CoinStacks()),
                      ),
                    ),
                    const SizedBox(width: 16),
                    const CircleAvatar(
                      radius: 19,
                      backgroundColor: Colors.white,
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        color: Color(0xFF00A9B2),
                        size: 24,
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
  }

  Widget _earningsIcon(IconData icon, double size) => SizedBox.square(
    dimension: size,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: const Color(0xFF00AAB4), size: 24),
    ),
  );

  Widget _activeOrder() {
    final order = widget.order;
    if (order == null) {
      return Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFFCFDFF), Color(0xFFF3F9FC)],
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: const [
            BoxShadow(
              color: Color(0x140092A4),
              blurRadius: 10,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Center(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const CaptainText(
                    'Live order tracking',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  if (widget.online)
                    ValueListenableBuilder<String?>(
                      valueListenable: CaptainApi.instance.locationStatus,
                      builder: (context, status, _) =>
                          widget.demo ||
                              (status?.startsWith('Nearby orders:') == true ||
                                  status?.startsWith('Location active.') ==
                                      true)
                          ? const _SearchingOrders()
                          : CaptainText(
                              status ?? 'Checking location for nearby orders…',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: _offlineRed,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    )
                  else
                    const CaptainText(
                      'No active delivery. Go online to receive orders.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFF475569),
                        fontSize: 12,
                        height: 1.3,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    final minutes = order['estimatedMinutes'];
    final fare = order['fee'];
    final status = order['status'];
    final orderId = order['id'] as String?;
    final stage = switch (status) {
      'accepted' => 'Heading to pickup',
      'at_pickup' => 'Waiting for handoff',
      'picked_up' => 'En route to customer',
      'at_delivery' => 'At drop-off',
      _ => 'Delivery in progress',
    };
    final isPickupLeg = status == 'accepted';
    final distance = switch (status) {
      'accepted' => order['pickupKm'],
      'at_pickup' || 'picked_up' => order['deliveryKm'],
      _ => null,
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [_panelShadow],
      ),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const CaptainText(
              'Live order tracking',
              style: TextStyle(
                color: _ink,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            ...[
              _DeliveryProgress(status: '$status'),
              const SizedBox(height: 14),
              CaptainText(
                stage,
                style: const TextStyle(
                  color: _accentInk,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (fare is num || minutes != null || distance != null) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (fare is num)
                      _orderMetric(Icons.payments_outlined, 'Fare: ₹{amount}', {
                        'amount': fare.toStringAsFixed(2),
                      }),
                    if (minutes != null)
                      _orderMetric(Icons.schedule, '{minutes} min', {
                        'minutes': '$minutes',
                      }),
                    if (distance != null)
                      _orderMetric(
                        Icons.near_me_outlined,
                        isPickupLeg
                            ? '{distance} km to pickup'
                            : '{distance} km to drop-off',
                        {'distance': '$distance'},
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: _routeSurface,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  child: Stack(
                    children: [
                      const Positioned(
                        left: 11,
                        top: 14,
                        bottom: 14,
                        width: 1.5,
                        child: CustomPaint(painter: _RouteConnector()),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _stop(
                            Icons.radio_button_checked,
                            order['store'],
                            'Pickup',
                          ),
                          const SizedBox(height: 14),
                          _stop(
                            Icons.location_on_outlined,
                            order['customer'],
                            'Drop-off',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => widget.navigate(switch (status) {
                  'picked_up' => 'delivery_navigation',
                  'at_delivery' => 'delivery_verification',
                  'at_pickup' => 'pickup_verification',
                  _ => 'order_details',
                }),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF007E95),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                icon: Icon(
                  status == 'at_pickup' || status == 'at_delivery'
                      ? Icons.arrow_forward
                      : Icons.map_outlined,
                  size: 19,
                ),
                label: CaptainText(
                  status == 'at_pickup' || status == 'at_delivery'
                      ? 'Continue Delivery'
                      : 'View Map',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              if (orderId != null && orderId.isNotEmpty)
                TextButton.icon(
                  onPressed: () async {
                    await showSupportTicketDialog(context, orderId: orderId);
                  },
                  style: TextButton.styleFrom(foregroundColor: _accentInk),
                  icon: const Icon(Icons.flag_outlined, size: 18),
                  label: const CaptainText('Report an issue'),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _orderMetric(
    IconData icon,
    String label,
    Map<String, String> values,
  ) => DecoratedBox(
    decoration: const ShapeDecoration(
      color: _accentTint,
      shape: StadiumBorder(),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: _accentInk),
          const SizedBox(width: 5),
          Flexible(
            child: CaptainText(
              label,
              values: values,
              style: const TextStyle(
                color: _accentInk,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _stop(IconData icon, dynamic stop, String label) {
    final name = stop?['name'];
    final area = stop?['area']?.toString();
    final details = [
      name,
      area,
    ].whereType<String>().where((value) => value.trim().isNotEmpty).join(', ');
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        ColoredBox(
          color: _routeSurface,
          child: Icon(icon, color: _accentInk, size: 24),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CaptainText(
                label,
                style: const TextStyle(
                  color: Color(0xFF566779),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (details.isNotEmpty)
                Text(
                  details,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RiderStatusBadge extends StatelessWidget {
  const _RiderStatusBadge({required this.online});

  final bool online;

  @override
  Widget build(BuildContext context) {
    final color = online ? const Color(0xFF157347) : _offlineRed;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 320);
    final status = context.tr(online ? 'Online' : 'Offline');
    return Semantics(
      label: status,
      liveRegion: true,
      excludeSemantics: true,
      child: Tooltip(
        message: status,
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeInOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: online ? const Color(0xFFE6F6ED) : const Color(0xFFFCECEF),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withValues(alpha: .22)),
          ),
          child: AnimatedSize(
            duration: duration,
            curve: Curves.easeInOutCubic,
            child: AnimatedSwitcher(
              duration: duration,
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                  scale: Tween<double>(begin: .85, end: 1).animate(animation),
                  child: child,
                ),
              ),
              child: Row(
                key: ValueKey(online),
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, size: 8, color: color),
                  const SizedBox(width: 6),
                  Flexible(
                    child: CaptainText(
                      online ? 'Online' : 'Offline',
                      style: TextStyle(
                        color: color,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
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
}

class _AvailabilitySlider extends StatefulWidget {
  const _AvailabilitySlider({
    required this.online,
    required this.onChanged,
    this.busy = false,
  });

  final bool online;
  final ValueChanged<bool> onChanged;
  final bool busy;

  @override
  State<_AvailabilitySlider> createState() => _AvailabilitySliderState();
}

class _AvailabilitySliderState extends State<_AvailabilitySlider> {
  double _progress = 0;

  void _finish({required bool commit}) {
    if (widget.busy) return;
    setState(() => _progress = 0);
    if (commit) widget.onChanged(!widget.online);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final thumbWidth = constraints.maxWidth * .19;
      final travel = constraints.maxWidth - thumbWidth - 6;
      final action = context.tr(
        widget.busy
            ? 'Updating availability...'
            : widget.online
            ? 'Go Offline'
            : 'Go Online',
      );
      final background = widget.online ? _offlineRed : const Color(0xFF7CDEE2);
      final foreground = widget.online ? Colors.white : _ink;
      return Semantics(
        button: true,
        enabled: !widget.busy,
        label: action,
        onTap: () => _finish(commit: true),
        excludeSemantics: true,
        child: GestureDetector(
          onHorizontalDragUpdate: (details) {
            if (widget.busy) return;
            if (travel <= 0) return;
            setState(() {
              _progress = (_progress + details.delta.dx / travel).clamp(0, 1);
            });
          },
          onHorizontalDragEnd: (_) => _finish(commit: _progress >= .65),
          onHorizontalDragCancel: () => _finish(commit: false),
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1800AAB5),
                  blurRadius: 9,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Material(
              elevation: 3,
              shadowColor: background.withValues(alpha: .3),
              borderRadius: BorderRadius.circular(26),
              color: background,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => _finish(commit: true),
                child: SizedBox(
                  height: 44,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        left: thumbWidth,
                        right: 8,
                        child: Center(
                          child: AnimatedOpacity(
                            opacity: 1 - _progress,
                            duration: const Duration(milliseconds: 80),
                            child: CaptainText(
                              widget.busy
                                  ? 'Updating availability...'
                                  : widget.online
                                  ? 'Swipe to Go Offline'
                                  : 'Swipe to Go Online',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: foreground,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 3 + (_progress * travel),
                        top: 3,
                        bottom: 3,
                        width: thumbWidth,
                        child: DecoratedBox(
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.all(Radius.circular(24)),
                          ),
                          child: Icon(
                            Icons.keyboard_double_arrow_right,
                            color: widget.online
                                ? _offlineRed
                                : const Color(0xFF00ADB7),
                            size: 34,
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
    },
  );
}

class _RouteConnector extends CustomPainter {
  const _RouteConnector();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = _accentInk
      ..strokeWidth = size.width;
    for (double y = 0; y < size.height; y += 5) {
      canvas.drawLine(
        Offset(0, y),
        Offset(0, (y + 3).clamp(0, size.height)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RouteConnector oldDelegate) => false;
}

class _CoinStacks extends CustomPainter {
  const _CoinStacks();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 66, size.height / 44);
    canvas.drawOval(
      const Rect.fromLTWH(4, 34, 58, 8),
      Paint()..color = const Color(0x22005259),
    );
    void stack(double x, double bottom, int count) {
      for (var i = 0; i < count; i++) {
        final y = bottom - i * 6;
        final rect = Rect.fromLTWH(x, y - 8, 30, 10);
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(4)),
          Paint()
            ..shader = const LinearGradient(
              colors: [Color(0xFFFFB000), Color(0xFFFFDC29), Color(0xFFFFA000)],
            ).createShader(rect),
        );
        canvas.drawOval(
          Rect.fromLTWH(x, y - 13, 30, 11),
          Paint()..color = const Color(0xFFFFD632),
        );
        canvas.drawOval(
          Rect.fromLTWH(x + 2, y - 12, 26, 8),
          Paint()
            ..color = const Color(0xFFFFE76E)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4,
        );
      }
    }

    stack(5, 34, 4);
    stack(29, 39, 2);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _EarningsWaves extends CustomPainter {
  const _EarningsWaves();

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final wave = Path()
      ..moveTo(width * .54, height)
      ..cubicTo(width * .7, height * .16, width * .8, height * .95, width, 0)
      ..lineTo(width, height)
      ..close();
    final crest = Path()
      ..moveTo(width * .65, height)
      ..cubicTo(
        width * .87,
        height * .74,
        width * .72,
        height * .04,
        width,
        height * .03,
      )
      ..lineTo(width, height)
      ..close();
    canvas.drawPath(wave, Paint()..color = const Color(0x287DF2FB));
    canvas.drawPath(crest, Paint()..color = const Color(0x357DF2FB));
  }

  @override
  bool shouldRepaint(covariant _EarningsWaves oldDelegate) => false;
}

class _SearchingOrders extends StatelessWidget {
  const _SearchingOrders();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 18),
    child: Column(
      children: [
        Semantics(
          label: 'Searching for delivery requests',
          child: ExcludeSemantics(
            child: SizedBox(
              width: 82,
              height: 82,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox.expand(
                    child: CircularProgressIndicator(
                      value: MediaQuery.disableAnimationsOf(context)
                          ? 0.75
                          : null,
                      strokeWidth: 3,
                      color: _accent,
                      backgroundColor: _accentTint,
                    ),
                  ),
                  const CircleAvatar(
                    radius: 32,
                    backgroundColor: _accentTint,
                    child: Icon(
                      Icons.delivery_dining,
                      color: _accentInk,
                      size: 36,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        const CaptainText(
          'Searching for orders…',
          style: TextStyle(
            color: _accentInk,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        const CaptainText(
          'You are online. New delivery requests will appear here.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Color(0xFF64748B)),
        ),
      ],
    ),
  );
}

class _DeliveryProgress extends StatelessWidget {
  const _DeliveryProgress({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final step = switch (status) {
      'accepted' => 0,
      'at_pickup' => 1,
      'picked_up' => 2,
      'at_delivery' || 'delivered' => 3,
      _ => -1,
    };
    if (step < 0) return const SizedBox.shrink();
    const labels = ['Accepted', 'Pickup', 'On the way', 'Drop-off'];
    const icons = [
      Icons.check,
      Icons.storefront_outlined,
      Icons.delivery_dining,
      Icons.location_on_outlined,
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: List.generate(
        4,
        (index) => Expanded(
          child: Column(
            children: [
              AnimatedContainer(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 300),
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: index <= step ? _accent : _accentTint,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icons[index],
                  size: 19,
                  color: index <= step ? Colors.white : _accentInk,
                ),
              ),
              const SizedBox(height: 6),
              CaptainText(
                labels[index],
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: index == step ? FontWeight.w800 : FontWeight.w500,
                  color: _ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
