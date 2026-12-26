import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'offer_time.dart';

/// The offer presentation is separate from polling and order mutations.
class DeliveryOfferCard extends StatefulWidget {
  const DeliveryOfferCard({
    super.key,
    required this.order,
    required this.onAccept,
    required this.onMinimize,
    required this.onReject,
    this.accepting = false,
    this.error,
  });
  final Map<String, dynamic> order;
  final VoidCallback onAccept, onMinimize, onReject;
  final bool accepting;
  final String? error;
  @override
  State<DeliveryOfferCard> createState() => _DeliveryOfferCardState();
}

class _DeliveryOfferCardState extends State<DeliveryOfferCard> {
  Timer? _ticker;
  double _minimizeDrag = 0;
  bool _submitted = false;
  bool get _busy => widget.accepting || _submitted;
  static const ink = Color(0xFF080E29);
  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant DeliveryOfferCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.order['id'] != widget.order['id'] ||
        (oldWidget.accepting && !widget.accepting) ||
        (widget.error != null && oldWidget.error != widget.error)) {
      _submitted = false;
    }
  }

  int get _seconds =>
      offerSecondsRemaining(widget.order['expiresAt'], DateTime.now());
  void _accept() {
    if (_busy || _seconds <= 0) return;
    // Block repeated taps immediately, before the parent can rebuild.
    setState(() => _submitted = true);
    widget.onAccept();
  }

  Widget _stop(String title, String detail, Color color) => Expanded(
    child: Row(
      children: [
        Container(
          width: 33,
          height: 33,
          decoration: BoxDecoration(
            color: color.withValues(alpha: .10),
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.location_on_rounded, color: color, size: 26),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                detail,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: Color(0xFF404964)),
              ),
            ],
          ),
        ),
      ],
    ),
  );
  Widget _metric(
    IconData icon,
    Color color,
    String label,
    String value, {
    bool timer = false,
  }) => Row(
    children: [
      Icon(icon, color: color, size: 27),
      const SizedBox(width: 7),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                color: Color(0xFF59617A),
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              value,
              style: TextStyle(
                fontSize: timer ? 19 : 12,
                color: timer ? const Color(0xFFD70022) : ink,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    ],
  );
  @override
  Widget build(BuildContext context) {
    final pickup = widget.order['store'] as Map? ?? {};
    final dropoff = widget.order['customer'] as Map? ?? {};
    num? distance(dynamic value) {
      final parsed = value is num ? value : num.tryParse('$value');
      return parsed != null && parsed.isFinite && parsed >= 0 ? parsed : null;
    }

    final fee = distance(widget.order['fee']);
    final roadKm = distance(widget.order['deliveryRouteKm']);
    final km = roadKm ?? distance(widget.order['deliveryKm']);
    final estimated =
        roadKm == null &&
        widget.order['deliveryDistanceSource'] != 'road_route';
    final seconds = _seconds;
    final countdown = offerCountdown(seconds);
    return Material(
      color: Colors.transparent,
      child: DefaultTextStyle(
        style: const TextStyle(fontFamily: 'Roboto', color: ink),
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 480),
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(34),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFF6F7FF), Colors.white, Color(0xFFF9FAFF)],
            ),
            border: Border.all(color: Colors.white, width: 1.5),
            boxShadow: const [
              BoxShadow(
                color: Color(0x330B1837),
                blurRadius: 28,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 50,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFF9DA8BF),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFF00A5C0),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: const [
                        BoxShadow(color: Color(0x330B7795), blurRadius: 6),
                      ],
                    ),
                    child: const Icon(
                      Icons.delivery_dining,
                      color: Colors.white,
                      size: 29,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    flex: 3,
                    child: Text(
                      'New Delivery\nRequest',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -.6,
                      ),
                    ),
                  ),
                  const Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 80,
                      child: CustomPaint(painter: _ParcelPainter()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F6FF),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: const Color(0xFFE8ECFF)),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x10072E75),
                      blurRadius: 4,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    _stop(
                      'Pickup',
                      '${pickup['name'] ?? pickup['area'] ?? 'Pickup'}',
                      const Color(0xFF008DFF),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Icon(
                        Icons.keyboard_double_arrow_right,
                        size: 23,
                        color: Color(0xFF58617B),
                      ),
                    ),
                    _stop(
                      'Drop-off',
                      '${dropoff['address'] ?? dropoff['area'] ?? 'Delivery'}',
                      const Color(0xFFFF3561),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFFFFECA1), Color(0xFFFFC900)],
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.account_balance_wallet_outlined,
                            size: 29,
                            color: Color(0xFF242000),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Earnings',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    fee == null
                                        ? '₹—'
                                        : '₹${fee.toStringAsFixed(2)}',
                                    style: const TextStyle(
                                      fontSize: 32,
                                      fontWeight: FontWeight.w900,
                                      color: Color(0xFF171700),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 5,
                    child: Column(
                      children: [
                        _metric(
                          Icons.route_rounded,
                          const Color(0xFF009FFF),
                          'Delivery distance',
                          km == null
                              ? 'Distance unavailable'
                              : '${estimated ? 'Approx. ' : ''}${km.toStringAsFixed(km < 1 ? 3 : 1)} km',
                        ),
                        const Divider(height: 15, color: Color(0xFFDDE5F2)),
                        _metric(
                          Icons.access_time_rounded,
                          const Color(0xFF59617A),
                          'Respond in',
                          countdown,
                          timer: true,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 17),
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(32),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: _busy || seconds == 0
                        ? [const Color(0xFF599B65), const Color(0xFF487B51)]
                        : [const Color(0xFF14BE2B), const Color(0xFF008C09)],
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x4035BF58),
                      blurRadius: 10,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: TextButton(
                  key: const ValueKey('accept-order'),
                  onPressed: _busy || seconds == 0 ? null : _accept,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(double.infinity, 60),
                    foregroundColor: Colors.white,
                    disabledForegroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    shape: const StadiumBorder(),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: _busy
                            ? const Padding(
                                padding: EdgeInsets.all(7),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: Color(0xFF008C09),
                                ),
                              )
                            : const Icon(
                                Icons.check_rounded,
                                color: Color(0xFF009B15),
                                size: 29,
                              ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _busy
                              ? 'Accepting…'
                              : seconds == 0
                              ? 'Offer expired'
                              : 'Accept Order',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.keyboard_double_arrow_right, size: 30),
                    ],
                  ),
                ),
              ),
              if (widget.error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    widget.error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.red, fontSize: 13),
                  ),
                ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                key: const ValueKey('decline-order'),
                onPressed: _busy || seconds == 0 ? null : widget.onReject,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                  foregroundColor: const Color(0xFFD40016),
                  side: const BorderSide(color: Color(0xFFFF1645), width: 1.5),
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(Icons.close_rounded, size: 26),
                label: const Text(
                  'Decline Order',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
              GestureDetector(
                onHorizontalDragStart: (_) => _minimizeDrag = 0,
                onHorizontalDragUpdate: (d) => _minimizeDrag += d.delta.dx,
                onHorizontalDragEnd: (_) {
                  if (_minimizeDrag < -45 && !_busy) widget.onMinimize();
                },
                child: TextButton(
                  onPressed: _busy ? null : widget.onMinimize,
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.keyboard_double_arrow_left,
                          color: Color(0xFF63718E),
                          size: 24,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'Swipe Left to ',
                          style: TextStyle(
                            color: Color(0xFF63718E),
                            fontSize: 13,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                        Text(
                          'Minimize',
                          style: TextStyle(
                            color: Color(0xFFF51B43),
                            fontSize: 13,
                            fontStyle: FontStyle.italic,
                            fontWeight: FontWeight.w700,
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
}

class _ParcelPainter extends CustomPainter {
  const _ParcelPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final scale = math.min(size.width / 160, size.height / 68);
    canvas.translate((size.width - 160 * scale) / 2 - 40 * scale,
        (size.height - 68 * scale) / 2);
    canvas.scale(scale);
    final paint = Paint();
    canvas.drawOval(
      const Rect.fromLTWH(13, 42, 214, 16),
      paint..color = const Color(0xFFE7F6FF),
    );
    for (var i = 0; i < 13; i++) {
      final height = 12.0 + (i * 13 % 25);
      canvas.drawRect(
        Rect.fromLTWH(30.0 + i * 14, 50 - height, 9, height),
        paint..color = const Color(0xFFD7F0FF),
      );
    }
    canvas.drawCircle(
      const Offset(120, 32),
      30,
      paint..color = const Color(0xFFDDF5FF),
    );
    void face(List<Offset> points, Color color) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final point in points.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(path..close(), paint..color = color);
    }

    face([
      const Offset(88, 28),
      const Offset(119, 14),
      const Offset(153, 28),
      const Offset(122, 42),
    ], const Color(0xFFFFDA7B));
    face([
      const Offset(88, 28),
      const Offset(122, 42),
      const Offset(122, 66),
      const Offset(88, 53),
    ], const Color(0xFFFFAD35));
    face([
      const Offset(122, 42),
      const Offset(153, 28),
      const Offset(153, 53),
      const Offset(122, 66),
    ], const Color(0xFFFFC54B));
    face([
      const Offset(99, 23),
      const Offset(131, 37),
      const Offset(141, 32),
      const Offset(108, 19),
    ], const Color(0xFFFFF9D7));
    face([
      const Offset(99, 33),
      const Offset(109, 37),
      const Offset(109, 49),
      const Offset(104, 45),
      const Offset(99, 45),
    ], const Color(0xFFFFF5CD));
    face([
      const Offset(131, 49),
      const Offset(147, 43),
      const Offset(147, 49),
      const Offset(131, 55),
    ], Colors.white);
    final pin = Path()
      ..moveTo(145, 28)
      ..cubicTo(137, 18, 133, 14, 135, 8)
      ..cubicTo(139, -4, 156, -2, 158, 9)
      ..cubicTo(160, 16, 151, 24, 145, 28);
    canvas.drawPath(pin, paint..color = const Color(0xFFFF365A));
    canvas.drawCircle(const Offset(146, 10), 4.5, paint..color = Colors.white);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
