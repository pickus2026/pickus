import 'package:flutter/material.dart';

const _navy = Color(0xFF09245E);

class ApplicationSubmittedScreen extends StatelessWidget {
  const ApplicationSubmittedScreen({super.key, required this.onCheckStatus});
  final VoidCallback onCheckStatus;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    body: LayoutBuilder(builder: (context, viewport) {
      return SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: viewport.maxHeight),
          child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              SafeArea(
                bottom: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(children: [
                        const SizedBox(height: 16),
                        SizedBox(
                          width: 320, height: (viewport.maxWidth * .52).clamp(170.0, 230.0),
                          child: const ExcludeSemantics(child: CustomPaint(painter: _DocumentPainter())),
                        ),
                        const SizedBox(height: 12),
                        const Text('Application Successfully\nSubmitted!',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: _navy, fontSize: 28,
                            height: 1.13, fontWeight: FontWeight.w800, letterSpacing: -.6)),
                        const SizedBox(height: 16),
                        Text.rich(
                          TextSpan(children: [
                            const TextSpan(text: 'Your documents are under review. An admin will review your application within the next '),
                            WidgetSpan(alignment: PlaceholderAlignment.middle,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                                decoration: BoxDecoration(color: const Color(0xFFDDF4FF), borderRadius: BorderRadius.circular(8)),
                                child: const Text('24 hours.', style: TextStyle(color: _navy, fontWeight: FontWeight.w800, fontSize: 15)),
                              )),
                          ]),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(0xFF526582), fontSize: 15, height: 1.45, fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
                          decoration: BoxDecoration(color: const Color(0xFFEDF9FE), borderRadius: BorderRadius.circular(24)),
                          child: const Row(children: [
                            Icon(Icons.info_outline_rounded, color: Color(0xFF00A3E8), size: 28),
                            SizedBox(width: 14),
                            Expanded(child: Text('If all documents are correct and your application is approved, our team will contact you by email or phone.',
                              style: TextStyle(color: Color(0xFF172C50), fontSize: 13, height: 1.4))),
                          ]),
                        ),
                        const SizedBox(height: 28),
                        Container(
                          width: 280,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(30),
                            gradient: const LinearGradient(colors: [Color(0xFF009ADB), Color(0xFF064397)]),
                            boxShadow: const [BoxShadow(color: Color(0x22008CD3), blurRadius: 18, offset: Offset(0, 8))],
                          ),
                          child: Material(color: Colors.transparent, child: InkWell(
                            borderRadius: BorderRadius.circular(30), onTap: onCheckStatus,
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                                Icon(Icons.find_in_page_outlined, color: Colors.white, size: 26),
                                SizedBox(width: 12),
                                Flexible(child: Text('Check Status', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700))),
                              ]),
                            ),
                          )),
                        ),
                        const SizedBox(height: 24),
                      ]),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 115, width: double.infinity,
                child: ExcludeSemantics(child: CustomPaint(painter: _CityPainter()))),
            ]),
        ),
      );
    }),
  );
}

class _DocumentPainter extends CustomPainter {
  const _DocumentPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 320, size.height / 230);
    final paint = Paint();
    canvas.drawOval(const Rect.fromLTWH(12, 10, 222, 194), paint..color = const Color(0xFFE0F8FF));
    canvas.drawOval(const Rect.fromLTWH(115, 65, 205, 136), paint..color = const Color(0xFFDDF7FF));
    canvas.save();
    canvas.translate(160, 115);
    canvas.rotate(-.105);
    final back = RRect.fromRectAndRadius(const Rect.fromLTWH(-77, -91, 159, 180), const Radius.circular(18));
    canvas.drawRRect(back, paint..shader = const LinearGradient(colors: [Color(0xFF3CBEF5), Color(0xFF087CD4)]).createShader(back.outerRect));
    final paper = RRect.fromRectAndRadius(const Rect.fromLTWH(-90, -82, 160, 178), const Radius.circular(18));
    canvas.drawShadow(Path()..addRRect(paper), const Color(0xFF118FD3), 8, false);
    canvas.drawRRect(paper, paint..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [Color(0xFFEAF9FF), Colors.white]).createShader(paper.outerRect));
    paint.shader = null;
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-72, -61, 43, 43), const Radius.circular(6)), paint..color = const Color(0xFFD9F2FF));
    canvas.drawCircle(const Offset(-50, -47), 8, paint..color = const Color(0xFF078DDE));
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-62, -36, 24, 15), const Radius.circular(10)), paint);
    void line(double x, double y, double w, [double h = 5]) => canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), const Radius.circular(3)), paint..color = const Color(0xFFC4E1F9));
    line(-18, -54, 64, 6); line(-18, -41, 64); line(-18, -30, 31);
    for (var i = 0; i < 3; i++) {
      final y = 5.0 + i * 26;
      canvas.drawCircle(Offset(-66, y), 8, paint..color = const Color(0xFF3BCE99));
      canvas.drawPath(Path()..moveTo(-70, y)..lineTo(-67, y + 3)..lineTo(-62, y - 4),
        Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 2..strokeCap = StrokeCap.round);
      line(-51, y - 6, i == 0 ? 96 : 72); line(-51, y + 3, 42, 4);
    }
    canvas.restore();
    final badge = Path()..addOval(const Rect.fromLTWH(174, 137, 77, 77));
    canvas.drawShadow(badge, const Color(0xFF00A867), 9, false);
    canvas.drawPath(badge, paint..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
      colors: [Color(0xFF6EE69A), Color(0xFF00B353)]).createShader(const Rect.fromLTWH(174, 137, 77, 77)));
    canvas.drawPath(Path()..moveTo(194, 176)..lineTo(208, 187)..lineTo(232, 158),
      Paint()..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 9..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round);
    paint.shader = null;
    paint..color = const Color(0xFF43CCA3)..strokeWidth = 4..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(241, 14), const Offset(247, 1), paint);
    canvas.drawLine(const Offset(249, 20), const Offset(261, 13), paint);
    canvas.drawLine(const Offset(253, 30), const Offset(266, 31), paint);
    canvas.drawCircle(const Offset(12, 166), 3, paint..color = const Color(0xFFFFBC52));
    canvas.drawCircle(const Offset(290, 193), 3, paint);
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _CityPainter extends CustomPainter {
  const _CityPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 440, size.height / 130);
    final paint = Paint()..color = const Color(0xFFDDF3FD);
    for (final b in [const Rect.fromLTWH(17, 72, 32, 58), const Rect.fromLTWH(58, 53, 32, 77),
      const Rect.fromLTWH(306, 75, 34, 55), const Rect.fromLTWH(357, 62, 32, 68), const Rect.fromLTWH(395, 44, 29, 86)]) {
      canvas.drawRRect(RRect.fromRectAndRadius(b, const Radius.circular(3)), paint..color = const Color(0xFFDDF3FD));
      for (var x = b.left + 7; x < b.right - 5; x += 12) {
        for (var y = b.top + 10; y < b.bottom - 8; y += 13) {
          canvas.drawRect(Rect.fromLTWH(x, y, 5, 4), paint..color = const Color(0xFFF5FCFF));
        }
      }
    }
    final hill = Path()..moveTo(0, 125)..quadraticBezierTo(220, 57, 440, 125)..lineTo(440, 130)..lineTo(0, 130)..close();
    canvas.drawPath(hill, paint..color = const Color(0xFF9FE3FB));
    final route = Path()..moveTo(181, 81)..cubicTo(231, 77, 250, 18, 310, 47);
    final dash = Paint()..color = const Color(0xFF68C7FF)..style = PaintingStyle.stroke..strokeWidth = 1;
    for (final metric in route.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 7) { canvas.drawPath(metric.extractPath(d, d + 4), dash); }
    }
    void icon(IconData icon, Offset offset, double fontSize, Color color) {
      final text = TextPainter(text: TextSpan(text: String.fromCharCode(icon.codePoint),
        style: TextStyle(fontFamily: icon.fontFamily, package: icon.fontPackage, fontSize: fontSize, color: color)), textDirection: TextDirection.ltr)..layout();
      text.paint(canvas, offset);
    }
    icon(Icons.delivery_dining, const Offset(143, 50), 58, const Color(0xFF45AAF3));
    icon(Icons.location_on, const Offset(301, 20), 29, const Color(0xFF4DBBF6));
    paint.color = const Color(0xFF59D0E4);
    for (final p in [const Offset(0, 110), const Offset(19, 125), const Offset(437, 113), const Offset(418, 129)]) {
      canvas.drawCircle(p, 22, paint);
    }
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
