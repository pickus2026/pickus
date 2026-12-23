import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lottie/lottie.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/captain_api.dart';

const navy = Color(0xFF092952);

class DeliverySuccessScreen extends StatefulWidget {
  const DeliverySuccessScreen({super.key, this.order});
  final Map<String, dynamic>? order;
  @override
  State<DeliverySuccessScreen> createState() => _SuccessState();
}

class _SuccessState extends State<DeliverySuccessScreen>
    with SingleTickerProviderStateMixin {
  late final controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  );
  Map<String, dynamic>? order;
  String? error;
  bool reduced = false, sounded = false, pressed = false;
  static final seen = <String>{};
  @override
  void initState() {
    super.initState();
    controller.addListener(sound);
    load();
  }

  Future<void> load() async {
    try {
      final value =
          widget.order ??
          CaptainApi.instance.completedDelivery ??
          await CaptainApi.instance.loadCurrentOrder();
      if (!mounted) return;
      if (value == null || value['status'] != 'delivered') {
        setState(() => error = 'Delivery confirmation is not available yet.');
        return;
      }
      setState(() {
        order = value;
        error = null;
      });
      final key = 'delivery_celebrated_${value['id']}';
      var played = seen.contains(key);
      try {
        final prefs = await SharedPreferences.getInstance();
        played = played || prefs.getBool(key) == true;
        await prefs.setBool(key, true);
      } catch (_) {}
      seen.add(key);
      if (!mounted) return;
      if (played || reduced) {
        sounded = true;
        controller.value = 1;
      } else {
        controller.forward();
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Could not load delivery confirmation. Please retry.',
        );
      }
    }
  }

  void sound() {
    if (controller.value < .4 || sounded || reduced) return;
    sounded = true;
    unawaited(() async {
      try {
        await const MethodChannel(
          'com.rydo.captain/order_alert',
        ).invokeMethod<void>('success');
      } on MissingPluginException {
        await SystemSound.play(SystemSoundType.click);
      } on PlatformException {
        /* Sound must not block completion. */
      }
    }());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduced =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    if (reduced) {
      sounded = true;
      controller.value = 1;
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  double phase(double a, double b) =>
      ((controller.value * 3 - a) / (b - a)).clamp(0.0, 1.0);
  double number(String key) {
    final v = order?[key];
    final n = v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
    return n.isFinite && n >= 0 ? n : 0;
  }

  void home() =>
      Navigator.of(context).pushNamedAndRemoveUntil('/dashboard', (_) => false);
  Widget reveal(double t, Widget child, {bool spring = false}) => Opacity(
    opacity: t,
    child: Transform.translate(
      offset: Offset(
        0,
        22 *
            (1 -
                (spring ? Curves.easeOutBack : Curves.easeOutCubic).transform(
                  t,
                )),
      ),
      child: child,
    ),
  );
  Widget metric(IconData icon, String title, String value) => Expanded(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: Colors.white, size: 27),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 7),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, bounds) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: bounds.maxHeight),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: AnimatedBuilder(
                  animation: controller,
                  builder: (context, _) {
                    final t = controller.value,
                        id = '${order?['id'] ?? ''}',
                        counter = Curves.easeOutCubic.transform(phase(2, 2.6));
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          height: 225,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              RepaintBoundary(
                                child: CustomPaint(
                                  size: const Size(400, 225),
                                  painter: SuccessArt(t),
                                ),
                              ),
                              if (!reduced && t < 1 && order != null)
                                IgnorePointer(
                                  child: Lottie.asset(
                                    'assets/animations/delivery_confetti.json',
                                    controller: controller,
                                    width: 400,
                                    height: 225,
                                    repeat: false,
                                    frameRate: FrameRate.max,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (error != null)
                          Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              children: [
                                Text(error!, textAlign: TextAlign.center),
                                TextButton(
                                  onPressed: load,
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          )
                        else if (order == null)
                          const Padding(
                            padding: EdgeInsets.all(20),
                            child: CircularProgressIndicator(),
                          )
                        else ...[
                          reveal(
                            phase(1.5, 2),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              child: Column(
                                children: [
                                  const Text(
                                    'Delivery Completed!',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 29,
                                      fontWeight: FontWeight.w800,
                                      color: navy,
                                      letterSpacing: -.8,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'The order has been delivered successfully.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 15,
                                      color: Color(0xFF284D75),
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  Container(
                                    padding: const EdgeInsets.only(left: 12),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF0FAFF),
                                      borderRadius: BorderRadius.circular(24),
                                      border: Border.all(
                                        color: const Color(0xFFE3F3FC),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.tag,
                                          color: Color(0xFF008DCF),
                                          size: 20,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            id,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: navy,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'Copy order ID',
                                          onPressed: () async {
                                            await Clipboard.setData(
                                              ClipboardData(text: id),
                                            );
                                            if (context.mounted) {
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                    'Order ID copied',
                                                  ),
                                                ),
                                              );
                                            }
                                          },
                                          icon: const Icon(
                                            Icons.copy_outlined,
                                            size: 19,
                                            color: navy,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 28),
                          reveal(
                            phase(2, 2.6),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 24,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(23),
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFF00BCDC),
                                      Color(0xFF0075CD),
                                    ],
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x200071BA),
                                      blurRadius: 12,
                                      offset: Offset(0, 5),
                                    ),
                                  ],
                                ),
                                child: IntrinsicHeight(
                                  child: Row(
                                    children: [
                                      metric(
                                        Icons.toll_outlined,
                                        'Earned',
                                        '₹${(number('fee') * counter).toStringAsFixed(number('fee') % 1 == 0 ? 0 : 2)}',
                                      ),
                                      const VerticalDivider(
                                        color: Colors.white54,
                                        width: 24,
                                      ),
                                      metric(
                                        Icons.location_on_outlined,
                                        'Distance',
                                        '${(number('deliveryKm') * counter).toStringAsFixed(3)} km',
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            spring: true,
                          ),
                        ],
                        const SizedBox(height: 28),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 19),
                          child: AnimatedScale(
                            scale: pressed && !reduced ? .97 : 1,
                            duration: const Duration(milliseconds: 100),
                            child: Listener(
                              onPointerDown: (_) =>
                                  setState(() => pressed = true),
                              onPointerUp: (_) =>
                                  setState(() => pressed = false),
                              onPointerCancel: (_) =>
                                  setState(() => pressed = false),
                              child: Opacity(
                                opacity: .25 + .75 * phase(2.6, 3),
                                alwaysIncludeSemantics: true,
                                child: SizedBox(
                                  width: double.infinity,
                                  height: 56,
                                  child: FilledButton.icon(
                                    onPressed: home,
                                    icon: const Icon(
                                      Icons.home_rounded,
                                      size: 26,
                                    ),
                                    label: const Text(
                                      'Back to Home',
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: const Color(0xFF0067B7),
                                      foregroundColor: Colors.white,
                                      elevation: 5,
                                      shadowColor: const Color(0x440078BD),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 25),
                        RepaintBoundary(
                          child: CustomPaint(
                            size: Size(math.min(bounds.maxWidth, 480), 145),
                            painter: RoadArt(t),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class SuccessArt extends CustomPainter {
  SuccessArt(this.t);
  final double t;
  double phase(double a, double b) => ((t * 3 - a) / (b - a)).clamp(0.0, 1.0);
  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.translate(s.width / 2 - 200, 0);
    final p = Paint();
    p.shader = const RadialGradient(
      colors: [Color(0xFFE3F5FF), Colors.white],
    ).createShader(const Rect.fromLTWH(20, 45, 360, 180));
    c.drawOval(const Rect.fromLTWH(20, 65, 360, 160), p);
    p.shader = null;
    final box = Curves.easeOutBack.transform(phase(0, .5));
    c.save();
    c.translate(0, 60 * (1 - box));
    p.color = const Color(0x150075B4);
    p.maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    c.drawOval(
      Rect.fromCenter(
        center: const Offset(200, 198),
        width: 135 * box.clamp(0, 1),
        height: 15,
      ),
      p,
    );
    p.maskFilter = null;
    void poly(List<Offset> points, Color color) {
      p.color = color.withValues(alpha: phase(0, .3));
      c.drawPath(Path()..addPolygon(points, true), p);
    }

    poly([
      const Offset(145, 137),
      const Offset(201, 147),
      const Offset(201, 201),
      const Offset(145, 190),
    ], const Color(0xFFF6BB70));
    poly([
      const Offset(201, 147),
      const Offset(258, 135),
      const Offset(258, 188),
      const Offset(201, 201),
    ], const Color(0xFFEBA552));
    poly([
      const Offset(145, 137),
      const Offset(201, 125),
      const Offset(258, 135),
      const Offset(201, 147),
    ], const Color(0xFFFFD89A));
    poly([
      const Offset(165, 133),
      const Offset(180, 130),
      const Offset(235, 140),
      const Offset(220, 143),
    ], const Color(0xFFD59B56));
    poly([
      const Offset(165, 141),
      const Offset(178, 143),
      const Offset(178, 164),
      const Offset(165, 161),
    ], const Color(0xFFC88B45));
    final text = TextPainter(
      text: TextSpan(
        text: 'p',
        style: TextStyle(
          fontFamily: 'Roboto',
          color: const Color(0xFF0075B5).withValues(alpha: phase(0, .3)),
          fontSize: 38,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(c, const Offset(217, 143));
    c.restore();
    final badge = Curves.easeOutBack.transform(phase(.5, .85));
    if (badge > 0) {
      c.save();
      c.translate(200, 77);
      c.scale(badge);
      final ripple = phase(.65, 1.2);
      p.color = Color.fromRGBO(18, 197, 124, .15 * (1 - ripple));
      c.drawCircle(Offset.zero, 45 + 20 * ripple, p);
      p.color = Colors.white;
      p.shader = const LinearGradient(
        colors: [Color(0xFF45E394), Color(0xFF00AF78)],
      ).createShader(const Rect.fromLTWH(-45, -45, 90, 90));
      c.drawCircle(Offset.zero, 45, p);
      p.shader = null;
      final path = Path()
        ..moveTo(-22, 0)
        ..lineTo(-6, 16)
        ..lineTo(25, -18);
      final metric = path.computeMetrics().first;
      p
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      c.drawPath(metric.extractPath(0, metric.length * phase(.75, 1.2)), p);
      p.style = PaintingStyle.fill;
      c.restore();
    }
    c.restore();
  }

  @override
  bool shouldRepaint(SuccessArt old) => old.t != t;
}

class RoadArt extends CustomPainter {
  RoadArt(this.t);
  final double t;
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..color = const Color(0xFFE1F3FF);
    for (var i = 0; i < 13; i++) {
      final x = i * s.width / 12, h = 25.0 + (i * 17 % 45);
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, s.height - h, 19, h),
          const Radius.circular(3),
        ),
        p,
      );
    }
    p.color = const Color(0xFFB4DFF7);
    c.drawPath(
      Path()
        ..moveTo(0, s.height)
        ..quadraticBezierTo(s.width * .5, 52, s.width, s.height - 12)
        ..lineTo(s.width, s.height)
        ..close(),
      p,
    );
    final path = Path()
      ..moveTo(s.width * .32, 105)
      ..quadraticBezierTo(s.width * .52, 20, s.width * .74, 49);
    final m = path.computeMetrics().first;
    p
      ..color = const Color(0xFF94CDF7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (double d = 0; d < m.length * t; d += 12) {
      c.drawPath(m.extractPath(d, math.min(d + 6, m.length * t)), p);
    }
    p.style = PaintingStyle.fill;
    final x = s.width * (.25 + .12 * t), y = 103 - 6 * math.sin(t * math.pi);
    p.color = const Color(0xFF519FD4);
    for (final dx in [-18.0, 18.0]) {
      c.drawCircle(Offset(x + dx, y + 13), 9, p);
    }
    p
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    c.drawPath(
      Path()
        ..moveTo(x - 18, y + 10)
        ..lineTo(x + 15, y + 10)
        ..lineTo(x + 12, y - 13)
        ..lineTo(x + 5, y - 13),
      p,
    );
    c.drawPath(
      Path()
        ..moveTo(x - 4, y - 30)
        ..lineTo(x - 8, y - 9)
        ..lineTo(x + 3, y - 5)
        ..lineTo(x + 5, y + 8),
      p,
    );
    c.drawPath(
      Path()
        ..moveTo(x - 4, y - 25)
        ..lineTo(x + 7, y - 15)
        ..lineTo(x + 13, y - 15),
      p,
    );
    p.style = PaintingStyle.fill;
    c.drawCircle(Offset(x - 2, y - 39), 6, p);
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x - 30, y - 26, 17, 19),
        const Radius.circular(2),
      ),
      p,
    );
    final pinY = 42 - 5 * math.sin(t * math.pi * 4) * (1 - t);
    p.color = const Color(0xFF84C5F2);
    c.drawCircle(Offset(s.width * .74, pinY), 11, p);
    c.drawPath(
      Path()
        ..moveTo(s.width * .74 - 8, pinY + 6)
        ..lineTo(s.width * .74, pinY + 20)
        ..lineTo(s.width * .74 + 8, pinY + 6)
        ..close(),
      p,
    );
    p.color = Colors.white;
    c.drawCircle(Offset(s.width * .74, pinY), 4, p);
    p.color = const Color(0xFF63C3D7);
    for (final x in [0.0, 20.0, s.width - 15, s.width]) {
      c.drawCircle(Offset(x, s.height - 6), 20, p);
    }
  }

  @override
  bool shouldRepaint(RoadArt old) => old.t != t;
}
