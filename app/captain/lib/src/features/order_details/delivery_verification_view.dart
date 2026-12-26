import 'dart:typed_data';
import 'package:flutter/material.dart';

class DeliveryVerificationView extends StatelessWidget {
  const DeliveryVerificationView({
    super.key,
    required this.pickup,
    required this.photo,
    required this.capturing,
    required this.submitting,
    required this.sealIntact,
    required this.onSealChanged,
    required this.onPhoto,
    required this.onConfirm,
    required this.onUnable,
    required this.onCallCustomer,
    required this.onModules,
    this.error,
  });
  final bool pickup, capturing, submitting, sealIntact;
  final Uint8List? photo;
  final String? error;
  final ValueChanged<bool> onSealChanged;
  final VoidCallback onPhoto, onConfirm, onUnable, onCallCustomer, onModules;
  static const teal = Color(0xFF00BDBF), ink = Color(0xFF151A29);

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final photoHeight = (screenHeight * 0.38).clamp(160.0, 280.0);
    return Theme(
    data: Theme.of(context).copyWith(
      textTheme: Theme.of(context).textTheme.apply(fontFamily: 'Roboto'),
    ),
    child: Scaffold(
      backgroundColor: const Color(0xFFEBFCFD),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              SizedBox(
                height: 44,
                child: Row(
                  children: [
                    IconButton(
                      onPressed: submitting
                          ? null
                          : () => Navigator.maybePop(context),
                      icon: const Icon(
                        Icons.arrow_back,
                        color: Color(0xFF006475),
                      ),
                      tooltip: 'Back',
                    ),
                    Expanded(
                      child: Text(
                        pickup
                            ? 'Pickup Verification'
                            : 'Delivery Verification',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: ink,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: submitting ? null : onModules,
                      icon: const Icon(Icons.apps, color: Color(0xFF006475)),
                      tooltip: 'All modules',
                    ),
                  ],
                ),
              ),
              Image.asset(
                'assets/images/orders/verification_banner.png',
                width: double.infinity,
                height: (screenHeight * 0.21).clamp(138.0, 190.0),
                fit: BoxFit.cover,
              ),
              Transform.translate(
                offset: const Offset(0, -14),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
                  decoration: const BoxDecoration(
                    color: Color(0xFFF7FEFE),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(30),
                    ),
                  ),
                  child: Column(
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            const TextSpan(text: 'Confirm '),
                            TextSpan(
                              text: pickup ? 'Pickup' : 'Delivery',
                              style: const TextStyle(color: Color(0xFF007C89)),
                            ),
                          ],
                        ),
                        style: const TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          fontStyle: FontStyle.italic,
                          color: ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        pickup
                            ? 'Take a photo before picking up the package.'
                            : 'Take a photo before completing delivery.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 12, color: ink),
                      ),
                      if (!pickup) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: onCallCustomer,
                            icon: const Icon(Icons.call_outlined),
                            label: const Text('Call Customer'),
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x12007988),
                              blurRadius: 14,
                              offset: Offset(0, 5),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                const CircleAvatar(
                                  radius: 17,
                                  backgroundColor: Color(0xFFE0FAFB),
                                  child: Icon(
                                    Icons.photo_camera_outlined,
                                    color: teal,
                                    size: 21,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    pickup
                                        ? 'Upload a clear photo of the pickup package.'
                                        : 'Upload a clear photo of the delivered package.',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: ink,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            CustomPaint(
                              foregroundPainter: _DashedPhotoBorder(),
                              child: Container(
                                width: double.infinity,
                                constraints: BoxConstraints(minHeight: photoHeight),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF0FCFD),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: photo != null
                                    ? ClipRRect(
                                        borderRadius: BorderRadius.circular(10),
                                        child: Image.memory(
                                          photo!,
                                          height: photoHeight - 24,
                                          fit: BoxFit.contain,
                                        ),
                                      )
                                    : Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          const CircleAvatar(
                                            radius: 23,
                                            backgroundColor: Color(0xFFD6F6F8),
                                            child: Icon(
                                              Icons
                                                  .add_photo_alternate_outlined,
                                              color: Color(0xFF008D99),
                                              size: 29,
                                            ),
                                          ),
                                          const SizedBox(height: 5),
                                          const Text(
                                            'Package Photo Required',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: ink,
                                              fontSize: 13,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          const Text(
                                            'A clear package photo is required to continue.',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: Color(0xFF505766),
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF00838D),
                                  side: const BorderSide(color: teal),
                                  minimumSize: const Size(0, 42),
                                  shape: const StadiumBorder(),
                                ),
                                onPressed: capturing || submitting
                                    ? null
                                    : onPhoto,
                                icon: const Icon(Icons.photo_camera_outlined),
                                label: Text(
                                  capturing
                                      ? 'Opening camera...'
                                      : photo == null
                                      ? 'Take Package Photo'
                                      : 'Retake Package Photo',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            if (pickup)
                              CheckboxListTile(
                                contentPadding: EdgeInsets.zero,
                                dense: true,
                                activeColor: teal,
                                value: sealIntact,
                                onChanged: submitting
                                    ? null
                                    : (value) => onSealChanged(value ?? false),
                                title: const Text(
                                  'Package seal is intact',
                                  style: TextStyle(fontSize: 13),
                                ),
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      if (error != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            error!,
                            style: const TextStyle(color: Colors.red),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(26),
                          gradient: const LinearGradient(
                            colors: [Color(0xFF0CCBD0), Color(0xFF007B87)],
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x3300AEB8),
                              blurRadius: 10,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                        child: SizedBox(
                          width: double.infinity,
                          child: TextButton.icon(
                            onPressed: submitting || capturing
                                ? null
                                : onConfirm,
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                              disabledForegroundColor: Colors.white70,
                              minimumSize: const Size(0, 46),
                            ),
                            icon: submitting
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.check_circle),
                            label: Text(
                              submitting
                                  ? 'Uploading photo...'
                                  : pickup
                                  ? 'Confirm Pickup'
                                  : 'Complete Delivery',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (!pickup) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: submitting ? null : onUnable,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: ink,
                              side: const BorderSide(color: Color(0xFF9BB6BB)),
                              shape: const StadiumBorder(),
                              minimumSize: const Size(0, 42),
                            ),
                            icon: const Icon(Icons.cancel_outlined, size: 20),
                            label: const Text(
                              'Unable to Deliver',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  }
}

class _DashedPhotoBorder extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14)),
      );
    final paint = Paint()
      ..color = const Color(0xFF35D1DD)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final metric in path.computeMetrics()) {
      for (double offset = 0; offset < metric.length; offset += 7) {
        canvas.drawPath(metric.extractPath(offset, offset + 4), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
