import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:captain/src/core/delivery_offer_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('render reference card preview', (tester) async {
    tester.view.physicalSize = const Size(430, 560);
    tester.view.devicePixelRatio = 1;
    final loader = FontLoader('Roboto');
    for (final weight in ['Regular', 'Medium', 'Bold', 'Black']) {
      loader.addFont(
        Future.value(
          ByteData.sublistView(
            File(
              'D:/flutter/bin/cache/dart-sdk/bin/resources/devtools/assets/fonts/Roboto/Roboto-$weight.ttf',
            ).readAsBytesSync(),
          ),
        ),
      );
    }
    await loader.load();
    await (FontLoader('MaterialIcons')..addFont(
          Future.value(
            ByteData.sublistView(
              File(
                'D:/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
              ).readAsBytesSync(),
            ),
          ),
        ))
        .load();
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: key,
          child: Scaffold(
            backgroundColor: const Color(0xFF677783),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: DeliveryOfferCard(
                  order: {
                    'id': 'preview',
                    'fee': 19.20,
                    'deliveryKm': .405,
                    'expiresAt': DateTime.now()
                        .add(const Duration(minutes: 14, seconds: 44))
                        .toIso8601String(),
                    'store': {'name': 'Test Pickup'},
                    'customer': {'area': 'Erode'},
                  },
                  onAccept: () {},
                  onReject: () {},
                  onMinimize: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(() async {
      final image =
          await (key.currentContext!.findRenderObject()
                  as RenderRepaintBoundary)
              .toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final output = File('artifacts/order-card-preview.png');
      output.parent.createSync(recursive: true);
      output.writeAsBytesSync(data!.buffer.asUint8List());
      image.dispose();
    });
    await tester.pumpWidget(const SizedBox());
  });
}
