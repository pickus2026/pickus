import 'package:captain/src/features/dashboard/application_submitted_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'delivery_success_test.dart' show flutterTestFont;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader('Roboto')..addFont(flutterTestFont().readAsBytes().then(ByteData.sublistView))).load();
    await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  testWidgets('submitted page fits small phones and checks status', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var checks = 0;
    await tester.pumpWidget(MaterialApp(home: ApplicationSubmittedScreen(onCheckStatus: () => checks++)));
    expect(tester.takeException(), isNull);
    expect(find.text('24 hours.'), findsOneWidget);
    await tester.ensureVisible(find.text('Check Status'));
    await tester.tap(find.text('Check Status'));
    expect(checks, 1);
    await expectLater(find.byType(ApplicationSubmittedScreen), matchesGoldenFile('goldens/application_submitted.png'));
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.5)), child: child!),
      home: ApplicationSubmittedScreen(onCheckStatus: () {}),
    ));
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Check Status'));
  });
}
