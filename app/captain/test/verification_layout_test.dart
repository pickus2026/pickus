import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:captain/src/features/kyc/verification_layout.dart';

void main() {
  testWidgets('verification progress and actions reflect selected documents', (tester) async {
    tester.view.physicalSize = const Size(443, 717);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    int? opened;
    var submitted = false;
    Widget page(bool saving) => MaterialApp(home: VerificationLayout(
      files: const {0: 'identity.jpg', 1: 'licence.jpg'},
      titles: const ['Identity Proof', 'Driving Licence', 'Vehicle RC', 'Selfie Verification'],
      details: const ['Aadhaar / Voter ID', 'Upload your licence', 'Registration certificate', 'Capture and verify your face'],
      icons: const [Icons.badge, Icons.badge, Icons.two_wheeler, Icons.camera_alt],
      saving: saving, error: null,
      onOpen: (index) => opened = index,
      onSubmit: () => submitted = true,
    ));
    await tester.pumpWidget(page(false));
    await tester.pumpAndSettle();
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('2 of 4 documents selected'), findsOneWidget);
    expect(find.text('Selected'), findsNWidgets(2));
    expect(tester.getCenter(find.text('Verify & Continue')).dx,
        closeTo(tester.getCenter(find.byType(ElevatedButton)).dx, 1));
    await tester.ensureVisible(find.text('Capture'));
    await tester.tap(find.text('Capture'));
    expect(opened, 3);
    await tester.tap(find.text('Verify & Continue'));
    expect(submitted, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(page(true));
    await tester.pump();
    expect(tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed, isNull);
    for (final button in tester.widgetList<FilledButton>(find.byType(FilledButton))) {
      expect(button.onPressed, isNull);
    }
  });
}
