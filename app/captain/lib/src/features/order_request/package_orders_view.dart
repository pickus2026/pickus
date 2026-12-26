import 'package:captain/src/core/widgets/bike_loader.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/captain_api.dart';
import '../../core/captain_locale.dart';
import '../errors/error_screen.dart';

const _brand = Color(0xFF05A5C9);
const _background = Color(0xFFF2F9FC);
const _ink = Color(0xFF101828);
const _muted = Color(0xFF667085);
const _tint = Color(0xFFE5F6FA);
const _tealInk = Color(0xFF006A7E);
const _cardRadius = BorderRadius.all(Radius.circular(18));

class PackageOrdersView extends StatefulWidget {
  const PackageOrdersView({
    super.key,
    required this.orders,
    required this.online,
    required this.loading,
    required this.error,
    required this.pendingOrderId,
    required this.changingAvailability,
    required this.onRefresh,
    required this.onGoOnline,
    required this.onPick,
    required this.navigate,
    this.bottomClearance,
  });

  final List<Map<String, dynamic>> orders;
  final bool online, loading, changingAvailability;
  final Object? error;
  final String? pendingOrderId;
  final Future<void> Function() onRefresh;
  final VoidCallback onGoOnline;
  final ValueChanged<String> onPick;
  final ValueChanged<String> navigate;
  final double? bottomClearance;

  @override
  State<PackageOrdersView> createState() => _PackageOrdersViewState();
}

class _PackageOrdersViewState extends State<PackageOrdersView> {
  bool _packages = true;
  String? _expandedOrder;
  Timer? _revealTimer;

  @override
  void didUpdateWidget(covariant PackageOrdersView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_expandedOrder != null &&
        !widget.orders.any((order) => order['id'] == _expandedOrder)) {
      _expandedOrder = null;
      _revealTimer?.cancel();
    }
  }

  @override
  void dispose() {
    _revealTimer?.cancel();
    super.dispose();
  }

  void _toggle(BuildContext cardContext, String id, Duration duration) {
    _revealTimer?.cancel();
    setState(() => _expandedOrder = _expandedOrder == id ? null : id);
    if (_expandedOrder != id) return;
    _revealTimer = Timer(duration, () {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            !cardContext.mounted ||
            !_packages ||
            _expandedOrder != id) {
          return;
        }
        Scrollable.ensureVisible(
          cardContext,
          duration: duration,
          curve: Curves.easeOutCubic,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      });
      WidgetsBinding.instance.scheduleFrame();
    });
  }

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final duration = reducedMotion
        ? Duration.zero
        : const Duration(milliseconds: 240);
    final error = widget.error;
    final available = widget.online
        ? widget.orders
        : const <Map<String, dynamic>>[];
    final indexById = {
      for (var i = 0; i < available.length; i++) available[i]['id']: i,
    };

    return Scaffold(
      backgroundColor: _background,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 550),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ExcludeSemantics(
                child: Image(
                  image: AssetImage(
                    'assets/images/greetings/sky_blue_delivery_roadscape.png',
                  ),
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                ),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x40F2F9FC),
                      _background,
                      _background,
                      Color(0xB8F2F9FC),
                    ],
                    stops: [0, .23, .83, 1],
                  ),
                ),
              ),
              SafeArea(
                bottom: widget.bottomClearance == null,
                child: Padding(
                  padding: EdgeInsets.only(bottom: widget.bottomClearance ?? 0),
                  child: BikeRefreshIndicator(
                    color: _brand,
                    onRefresh: widget.onRefresh,
                    child: CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                          sliver: SliverToBoxAdapter(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _header(context, available.isNotEmpty),
                                const SizedBox(height: 16),
                                _categorySelector(duration),
                                if (_packages) ...[
                                  const SizedBox(height: 18),
                                  Semantics(
                                    header: true,
                                    child: CaptainText(
                                      widget.loading || error != null
                                          ? 'Available Package Orders'
                                          : 'Available Package Orders ({count})',
                                      values: {'count': '${available.length}'},
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                        color: _ink,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        if (!_packages)
                          const _PaddedOrderSection(child: _PassengersPanel())
                        else if (widget.loading)
                          const _PaddedOrderSection(child: _LoadingCards())
                        else if (error != null)
                          _PaddedOrderSection(
                            child: _errorPanel(context, error),
                          )
                        else if (available.isEmpty)
                          _PaddedOrderSection(
                            child: _emptyPanel(animate: !reducedMotion),
                          )
                        else
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            sliver: SliverList(
                              delegate: SliverChildBuilderDelegate(
                                (context, index) {
                                  final order = available[index];
                                  final id = order['id'] as String;
                                  return Padding(
                                    key: ValueKey(id),
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: Builder(
                                      builder: (cardContext) => _OrderCard(
                                        order: order,
                                        expanded: _expandedOrder == id,
                                        duration: duration,
                                        pending: widget.pendingOrderId == id,
                                        enabled: widget.pendingOrderId == null,
                                        onToggle: () =>
                                            _toggle(cardContext, id, duration),
                                        onPick: () => widget.onPick(id),
                                      ),
                                    ),
                                  );
                                },
                                childCount: available.length,
                                findChildIndexCallback: (key) =>
                                    indexById[(key as ValueKey<String>).value],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, bool hasOffers) => Row(
    children: [
      Expanded(
        child: Semantics(
          header: true,
          child: const CaptainText(
            'Orders',
            style: TextStyle(
              color: _ink,
              fontSize: 27,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
      IconButton(
        tooltip: context.tr('Notifications'),
        style: _headerActionStyle,
        onPressed: () => widget.navigate('notifications'),
        icon: Badge(
          isLabelVisible: hasOffers,
          backgroundColor: const Color(0xFFE2384D),
          child: const Icon(Icons.notifications_none_rounded),
        ),
      ),
      const SizedBox(width: 8),
      IconButton(
        tooltip: context.tr('Profile'),
        style: _headerActionStyle,
        onPressed: () => widget.navigate('profile'),
        icon: Image.asset(
          'assets/images/tabs/profile.png',
          width: 24,
          color: _ink,
        ),
      ),
    ],
  );

  static final _headerActionStyle = IconButton.styleFrom(
    backgroundColor: const Color(0xEFFFFFFF),
    foregroundColor: _ink,
    minimumSize: const Size.square(44),
  );

  Widget _categorySelector(Duration duration) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xFFEAF2F7),
      borderRadius: BorderRadius.circular(28),
      border: Border.all(color: Colors.white, width: 3),
      boxShadow: const [
        BoxShadow(
          color: Color(0x10064565),
          blurRadius: 12,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: Padding(
      padding: const EdgeInsets.all(3),
      child: Row(
        children: [
          _category('Passengers', false, duration),
          _category('Packages', true, duration),
        ],
      ),
    ),
  );

  Widget _category(String label, bool packages, Duration duration) {
    final selected = _packages == packages;
    final foreground = selected ? Colors.white : _ink;
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: () {
              if (!selected) setState(() => _packages = packages);
            },
            child: AnimatedContainer(
              duration: duration,
              constraints: const BoxConstraints(minHeight: 46),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              decoration: BoxDecoration(
                color: selected ? _brand : Colors.transparent,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (packages)
                    _PackageIcon(color: foreground)
                  else
                    Icon(Icons.person_outline, color: foreground, size: 21),
                  const SizedBox(width: 7),
                  Flexible(
                    child: CaptainText(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: foreground,
                        fontWeight: FontWeight.w800,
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

  Widget _emptyPanel({required bool animate}) => _MessagePanel(
    image: 'assets/images/onboarding/navigation.png',
    title: 'No Orders Yet',
    description:
        "You're all set, Rider! New delivery requests will appear here.",
    child: widget.online
        ? ValueListenableBuilder<String?>(
            valueListenable: CaptainApi.instance.locationStatus,
            builder: (context, status, _) =>
                status?.startsWith('Nearby orders:') != true &&
                    status?.startsWith('Location active.') != true
                ? CaptainText(
                    status ?? 'Checking location for nearby orders…',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFFB42336),
                      fontWeight: FontWeight.w700,
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (animate) ...[
                        const SizedBox.square(
                          dimension: 14,
                          child: BikeLoader(color: _brand),
                        ),
                        const SizedBox(width: 8),
                      ],
                      const Flexible(
                        child: CaptainText(
                          'Searching for nearby orders...',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _tealInk,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
          )
        : Column(
            children: [
              const CaptainText(
                "You're currently offline. Go online to receive delivery requests.",
                textAlign: TextAlign.center,
                style: TextStyle(color: _muted),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: widget.changingAvailability
                    ? null
                    : widget.onGoOnline,
                style: FilledButton.styleFrom(
                  backgroundColor: _brand,
                  minimumSize: const Size(110, 46),
                ),
                child: CaptainText(
                  widget.changingAvailability ? 'Going online...' : 'Go Online',
                ),
              ),
            ],
          ),
  );

  Widget _errorPanel(BuildContext context, Object error) {
    final kind = switch (error) {
      CaptainApiException(:final statusCode) when statusCode == 401 =>
        CaptainErrorKind.sessionExpired,
      CaptainApiException(isNetwork: true) => CaptainErrorKind.network,
      CaptainApiException(:final statusCode) when (statusCode ?? 0) >= 500 =>
        CaptainErrorKind.server,
      _ => CaptainErrorKind.applicationCrash,
    };
    final sessionExpired = kind == CaptainErrorKind.sessionExpired;
    return _MessagePanel(
      image: kind.image,
      title: kind.title,
      description: kind.description,
      child: FilledButton(
        style: FilledButton.styleFrom(backgroundColor: _brand),
        onPressed: sessionExpired
            ? () => Navigator.of(
                context,
              ).pushNamedAndRemoveUntil('/login', (_) => false)
            : widget.onRefresh,
        child: CaptainText(sessionExpired ? 'Sign In' : 'Try Again'),
      ),
    );
  }
}

class _PaddedOrderSection extends StatelessWidget {
  const _PaddedOrderSection({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SliverPadding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    sliver: SliverToBoxAdapter(child: child),
  );
}

class _PassengersPanel extends StatelessWidget {
  const _PassengersPanel();

  @override
  Widget build(BuildContext context) => const _MessagePanel(
    image: 'assets/images/login/city_rider.png',
    title: 'Coming Soon!',
    description:
        'Passenger rides are on the way. Stay tuned for more opportunities to ride and earn.',
    child: _Badge(label: 'Launching Soon'),
  );
}

class _MessagePanel extends StatelessWidget {
  const _MessagePanel({
    required this.image,
    required this.title,
    required this.description,
    required this.child,
  });

  final String image, title, description;
  final Widget child;

  @override
  Widget build(BuildContext context) => _OrderSurface(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
      child: Column(
        children: [
          Image.asset(
            image,
            height: 155,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
          ),
          const SizedBox(height: 16),
          CaptainText(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _ink,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          CaptainText(
            description,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted, height: 1.4),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    ),
  );
}

class _LoadingCards extends StatelessWidget {
  const _LoadingCards();

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.tr('Loading orders...'),
    child: Column(
      children: [
        const ExcludeSemantics(child: BikeLoader()),
        for (var i = 0; i < 3; i++)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: _OrderSurface(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Row(
                  children: [
                    _SkeletonBlock(width: 44, height: 44),
                    SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _SkeletonBlock(width: 108, height: 14),
                        SizedBox(height: 8),
                        _SkeletonBlock(width: 64, height: 10),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _SkeletonBlock extends StatelessWidget {
  const _SkeletonBlock({required this.width, required this.height});

  final double width, height;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: _tint,
      borderRadius: BorderRadius.circular(8),
    ),
  );
}

class _OrderSurface extends StatelessWidget {
  const _OrderSurface({required this.child, this.expanded = false});

  final Widget child;
  final bool expanded;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      borderRadius: _cardRadius,
      boxShadow: [
        BoxShadow(
          color: Color(0x15064565),
          blurRadius: 12,
          offset: Offset(0, 5),
        ),
      ],
    ),
    child: Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: _cardRadius,
        side: BorderSide(color: expanded ? _brand : Colors.transparent),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    ),
  );
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.expanded,
    required this.duration,
    required this.pending,
    required this.enabled,
    required this.onToggle,
    required this.onPick,
  });

  final Map<String, dynamic> order;
  final bool expanded, pending, enabled;
  final Duration duration;
  final VoidCallback onToggle, onPick;

  @override
  Widget build(BuildContext context) {
    final store = order['store'];
    final customer = order['customer'];
    final shop = _nonEmpty(store is Map ? store['name'] : null);
    final address = store is Map
        ? _nonEmpty(store['address']) ?? _nonEmpty(store['area'])
        : null;
    final destination = _nonEmpty(customer is Map ? customer['area'] : null);
    final locationError = switch (order['pickupDistanceStatus']) {
      'location_off' => CaptainErrorKind.locationOff,
      'permission_denied' => CaptainErrorKind.permissionDenied,
      _ => null,
    };
    final pickup = _distance(
      locationError == null ? order['pickupRouteKm'] : null,
    );
    final delivery = _distance(order['deliveryRouteKm'] ?? order['deliveryKm']);
    final estimatedDelivery =
        order['deliveryRouteKm'] == null && delivery != null;
    final minutes = _positiveNumber(order['estimatedMinutes']);
    final details = expanded
        ? Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _RoutePanel(
                  shop: shop,
                  address: address,
                  destination: destination,
                ),
                if (locationError != null)
                  TextButton.icon(
                    onPressed: () => Navigator.of(
                      context,
                    ).pushNamed('/error/${order['pickupDistanceStatus']}'),
                    icon: const Icon(
                      Icons.location_disabled_outlined,
                      size: 17,
                    ),
                    label: CaptainText(locationError.title),
                  ),
                const SizedBox(height: 8),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: _background,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 9,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _Metric(
                            icon: Icons.route_outlined,
                            label: estimatedDelivery
                                ? 'Approximate Delivery Distance'
                                : 'Estimated Delivery Distance',
                            value: delivery == null
                                ? 'Distance unavailable'
                                : '{distance} km',
                            values: {'distance': delivery ?? ''},
                          ),
                        ),
                        if (minutes != null) ...[
                          const SizedBox(width: 8),
                          const SizedBox(
                            height: 26,
                            child: VerticalDivider(
                              width: 1,
                              color: Color(0xFFD9EAF1),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _Metric(
                              icon: Icons.schedule_outlined,
                              label: 'Estimated Time',
                              value: '{minutes} min',
                              values: {'minutes': '$minutes'},
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: enabled ? onPick : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: _brand,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  icon: pending
                      ? const SizedBox.square(
                          dimension: 16,
                          child: BikeLoader(),
                        )
                      : const _PackageIcon(color: Colors.white),
                  label: CaptainText(
                    pending ? 'Picking order...' : 'Pick Order',
                  ),
                ),
              ],
            ),
          )
        : const SizedBox(width: double.infinity);
    return _OrderSurface(
      expanded: expanded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: expanded,
            child: InkWell(
              onTap: onToggle,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const _StopIcon(icon: Icons.storefront_outlined, size: 44),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CaptainText(
                            shop ?? 'Pickup',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _ink,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(
                                Icons.location_on_outlined,
                                color: _tealInk,
                                size: 15,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: CaptainText(
                                  pickup == null
                                      ? 'Distance unavailable'
                                      : '{distance} km away',
                                  values: {'distance': pickup ?? ''},
                                  style: const TextStyle(
                                    color: _muted,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 7),
                    if (MediaQuery.sizeOf(context).width >= 360)
                      const ExcludeSemantics(
                        child: _Badge(label: 'Package', package: true),
                      ),
                    const SizedBox(width: 5),
                    AnimatedRotation(
                      turns: expanded ? .5 : 0,
                      duration: duration,
                      curve: Curves.easeInOut,
                      child: const Icon(
                        Icons.keyboard_arrow_down,
                        color: _tealInk,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (duration == Duration.zero)
            details
          else
            AnimatedSize(
              duration: duration,
              alignment: Alignment.topCenter,
              curve: Curves.easeInOutCubic,
              child: details,
            ),
        ],
      ),
    );
  }
}

String? _nonEmpty(Object? value) {
  if (value is! String || value.trim().isEmpty) return null;
  return value.trim();
}

num? _positiveNumber(Object? value) {
  final number = value is num ? value : num.tryParse('$value');
  return number != null && number.isFinite && number >= 0 ? number : null;
}

String? _distance(Object? value) {
  final number = _positiveNumber(value);
  if (number == null) return null;
  final fixed = number.toStringAsFixed(1);
  return fixed.endsWith('.0') ? fixed.substring(0, fixed.length - 2) : fixed;
}

class _RoutePanel extends StatelessWidget {
  const _RoutePanel({this.shop, this.address, this.destination});

  final String? shop, address, destination;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: _background,
      borderRadius: BorderRadius.circular(13),
    ),
    child: Padding(
      padding: const EdgeInsets.all(10),
      child: Stack(
        children: [
          const Positioned(
            left: 15,
            top: 21,
            bottom: 21,
            child: SizedBox(
              width: 2,
              child: CustomPaint(painter: _RouteLine()),
            ),
          ),
          Column(
            children: [
              _RouteStop(
                icon: Icons.storefront_outlined,
                label: 'Pickup',
                title: shop ?? 'Pickup',
                subtitle: address ?? 'Address unavailable',
              ),
              const SizedBox(height: 12),
              _RouteStop(
                icon: Icons.location_on_outlined,
                label: 'Drop-off',
                title: destination ?? 'Locality unavailable',
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _RouteStop extends StatelessWidget {
  const _RouteStop({
    required this.icon,
    required this.label,
    required this.title,
    this.subtitle,
  });

  final IconData icon;
  final String label, title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _StopIcon(icon: icon, size: 34),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CaptainText(
              label,
              style: const TextStyle(fontSize: 12, color: _muted),
            ),
            CaptainText(
              title,
              style: const TextStyle(
                color: _ink,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (subtitle != null)
              CaptainText(
                subtitle!,
                style: const TextStyle(fontSize: 12, color: _muted),
              ),
          ],
        ),
      ),
    ],
  );
}

class _StopIcon extends StatelessWidget {
  const _StopIcon({required this.icon, required this.size});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: _tint,
      borderRadius: BorderRadius.circular(13),
    ),
    child: Icon(icon, color: _tealInk, size: size * .56),
  );
}

class _RouteLine extends CustomPainter {
  const _RouteLine();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = _brand
      ..strokeWidth = 1.4;
    for (double y = 0; y < size.height; y += 5) {
      canvas.drawLine(
        Offset(1, y),
        Offset(1, (y + 3).clamp(0, size.height)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RouteLine oldDelegate) => false;
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.icon,
    required this.label,
    required this.value,
    required this.values,
  });

  final IconData icon;
  final String label, value;
  final Map<String, String> values;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 19, color: _tealInk),
      const SizedBox(width: 6),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CaptainText(
              label,
              style: const TextStyle(fontSize: 11, color: _muted),
            ),
            CaptainText(
              value,
              values: values,
              style: const TextStyle(
                fontSize: 13,
                color: _tealInk,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, this.package = false});

  final String label;
  final bool package;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const ShapeDecoration(color: _tint, shape: StadiumBorder()),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (package) ...[
            const _PackageIcon(color: _tealInk, size: 14),
            const SizedBox(width: 3),
          ],
          CaptainText(
            label,
            style: const TextStyle(
              color: _tealInk,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    ),
  );
}

class _PackageIcon extends StatelessWidget {
  const _PackageIcon({required this.color, this.size = 20});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/images/tabs/orders.png',
    width: size,
    height: size,
    color: color,
    excludeFromSemantics: true,
  );
}
