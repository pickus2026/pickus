import 'dart:async';

import 'package:captain/src/core/captain_api.dart';
import 'package:captain/src/core/module_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets(
    'navigation waits for the order and offers retry on load error',
    (tester) async {
      final api = CaptainApi.instance;
      api.token = 'synthetic-navigation';
      api.currentOrderId = 'synthetic-order';
      addTearDown(() {
        api.token = null;
        api.currentOrderId = null;
      });
      final response = Completer<http.Response>();
      await http.runWithClient(() async {
        await tester.pumpWidget(
          const MaterialApp(home: ModuleScreen(id: 'pickup_navigation')),
        );
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.text('Delivery unavailable. Retry'), findsNothing);
        response.complete(http.Response('{"error":"Unavailable"}', 404));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Delivery unavailable. Retry'), findsOneWidget);
      }, () => MockClient((_) => response.future));
    },
    skip: !CaptainApi.instance.enabled,
  );
}
