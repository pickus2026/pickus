import 'dart:async';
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
  double _slide = 0, _minimizeDrag = 0;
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
        (oldWidget.accepting && !widget.accepting)) {
      _slide = 0;
    }
  }

  int get _seconds =>
      offerSecondsRemaining(widget.order['expiresAt'], DateTime.now());
  void _accept() {
    if (!widget.accepting && _seconds > 0) widget.onAccept();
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
  @override
  Widget build(BuildContext context) {
    final pickup = widget.order['store'] as Map? ?? {};
    final dropoff = widget.order['customer'] as Map? ?? {};
    num? distance(dynamic value) {
      final parsed = value is num ? value : num.tryParse('$value');
      return parsed != null && parsed.isFinite && parsed >= 0 ? parsed : null;
    }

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
              const SizedBox(height: 4),
              const SizedBox(
                height: 68,
                width: 240,
                child: CustomPaint(painter: _ParcelPainter()),
              ),
              const Text(
                'New Delivery Request',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -.6,
                ),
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
              const SizedBox(height: 9),
              Container(
                height: 51,
                padding: const EdgeInsets.symmetric(horizontal: 19),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xFFFFE878),
                      Color(0xFFFFC500),
                      Color(0xFFFFB600),
                    ],
                  ),
                  border: Border.all(
                    color: const Color(0xFFFFE998),
                    width: 1.5,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x55FFA900),
                      blurRadius: 7,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.account_balance_wallet_outlined,
                      color: Color(0xFF673700),
                      size: 26,
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'Earnings',
                      style: TextStyle(
                        color: Color(0xFF482400),
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Container(
                      width: 1,
                      height: 28,
                      color: const Color(0xFFFFF1AA),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '₹${(widget.order['fee'] as num? ?? 0).toStringAsFixed(2)}',
                          style: const TextStyle(
                            color: Color(0xFF432000),
                            fontSize: 35,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 9),
              Container(
                height: 45,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: const Color(0xFFE4E9FE)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    const Icon(
                      Icons.route_rounded,
                      color: Color(0xFF119EFF),
                      size: 26,
                    ),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            'Delivery distance',
                            style: TextStyle(
                              fontSize: 10,
                              color: Color(0xFF59617A),
                            ),
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              km == null
                                  ? 'Distance unavailable'
                                  : '${estimated ? 'Approx. ' : ''}${km.toStringAsFixed(km < 1 ? 3 : 1)} km',
                              style: TextStyle(
                                fontSize: km == null || estimated ? 12 : 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 24,
                      color: const Color(0xFFB4BDD0),
                    ),
                    const Icon(
                      Icons.access_time_rounded,
                      color: Color(0xFF59617A),
                      size: 27,
                    ),
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          'Respond in',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          countdown,
                          style: const TextStyle(
                            color: Color(0xFFFF1717),
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 4),
                  ],
                ),
              ),
              const SizedBox(height: 17),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 0),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final travel = (box.maxWidth - 64).clamp(
                      1.0,
                      double.infinity,
                    );
                    return Semantics(
                      label: 'Swipe right to accept order',
                      button: true,
                      onTap: widget.accepting || seconds == 0 ? null : _accept,
                      child: GestureDetector(
                        onTap: widget.accepting || seconds == 0
                            ? null
                            : _accept,
                        onHorizontalDragUpdate: widget.accepting || seconds == 0
                            ? null
                            : (details) => setState(
                                () => _slide =
                                    (_slide + details.delta.dx / travel).clamp(
                                      0.0,
                                      1.0,
                                    ),
                              ),
                        onHorizontalDragEnd: widget.accepting || seconds == 0
                            ? null
                            : (_) {
                                if (_slide >= .8) {
                                  _accept();
                                } else {
                                  setState(() => _slide = 0);
                                }
                              },
                        child: Container(
                          height: 60,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(32),
                            gradient: const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0xFF24C32E), Color(0xFF008520)],
                            ),
                            border: Border.all(
                              color: const Color(0xFFB5F5B0),
                              width: 3,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x5535DF81),
                                blurRadius: 15,
                                offset: Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(
                                  left: 64,
                                  right: 64,
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    widget.accepting
                                        ? 'Accepting…'
                                        : seconds == 0
                                        ? 'Offer expired'
                                        : 'Accept Order',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                              const Positioned(
                                right: 17,
                                child: Icon(
                                  Icons.keyboard_double_arrow_right,
                                  color: Colors.white,
                                  size: 28,
                                ),
                              ),
                              Positioned(
                                left: widget.accepting
                                    ? 2
                                    : 2 + _slide * travel,
                                child: Container(
                                  width: 58,
                                  height: 46,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(28),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Color(0x22005016),
                                        blurRadius: 4,
                                      ),
                                    ],
                                  ),
                                  child: widget.accepting
                                      ? const Padding(
                                          padding: EdgeInsets.all(13),
                                          child: CircularProgressIndicator(
                                            strokeWidth: 3,
                                            color: Color(0xFF008520),
                                          ),
                                        )
                                      : const Icon(
                                          Icons.keyboard_double_arrow_right,
                                          color: Color(0xFF00A32E),
                                          size: 30,
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  TextButton(
                    onPressed: widget.accepting ? null : widget.onReject,
                    child: const Text(
                      'Cancel',
                      style: TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onHorizontalDragStart: (_) => _minimizeDrag = 0,
                      onHorizontalDragUpdate: (d) =>
                          _minimizeDrag += d.delta.dx,
                      onHorizontalDragEnd: (_) {
                        if (_minimizeDrag < -45 && !widget.accepting) {
                          widget.onMinimize();
                        }
                      },
                      child: TextButton(
                        onPressed: widget.accepting ? null : widget.onMinimize,
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.keyboard_double_arrow_left,
                                size: 21,
                                color: Color(0xFF525D76),
                              ),
                              SizedBox(width: 4),
                              Text(
                                'Swipe Left to ',
                                style: TextStyle(
                                  color: Color(0xFF525D76),
                                  fontSize: 12,
                                ),
                              ),
                              Text(
                                'Minimize',
                                style: TextStyle(
                                  color: Colors.red,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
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
    canvas.scale(size.width / 240, size.height / 68);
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
