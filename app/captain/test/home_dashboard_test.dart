import 'package:captain/src/core/captain_api.dart';
import 'package:captain/src/app.dart';
import 'package:captain/src/core/captain_tabs.dart';
import 'package:captain/src/features/dashboard/home_dashboard_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('home waits for rider data and pauses search without GPS', (
    tester,
  ) async {
    final api = CaptainApi.instance;
    api.locationStatus.value = 'Orders paused: precise GPS is unavailable.';
    addTearDown(() => api.locationStatus.value = null);
    await tester.pumpWidget(
      MaterialApp(
        home: HomeDashboardView(
          online: true,
          demo: false,
          loading: true,
          onAvailability: (_) {},
          navigate: (_) {},
          refresh: () async {},
        ),
      ),
    );
    expect(find.bySemanticsLabel('Loading home'), findsOneWidget);
    expect(find.text('Rider'), findsNothing);
    await tester.pumpWidget(
      MaterialApp(
        home: HomeDashboardView(
          online: true,
          demo: false,
          summary: const {'earnings': 243.88},
          profile: const {'name': 'Test Rider'},
          onAvailability: (_) {},
          navigate: (_) {},
          refresh: () async {},
        ),
      ),
    );
    expect(find.text('Test Rider'), findsOneWidget);
    expect(find.text('₹243.88'), findsOneWidget);
    expect(find.text('Searching for orders…'), findsNothing);
    expect(find.textContaining('Orders paused: precise GPS'), findsWidgets);
  });
  testWidgets('availability slider ignores repeated input while updating', (
    tester,
  ) async {
    var changes = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: HomeDashboardView(
          online: false,
          demo: true,
          changingAvailability: true,
          onAvailability: (_) => changes++,
          navigate: (_) {},
          refresh: () async {},
        ),
      ),
    );
    final updating = find.text('Updating availability...');
    await tester.ensureVisible(updating);
    await tester.tap(updating);
    await tester.drag(updating, const Offset(300, 0));
    await tester.pump();
    expect(changes, 0);
    expect(find.text('Offline'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('approval status explains pending and rejected registrations', (
    tester,
  ) async {
    for (final status in ['pending', 'rejected', 'approved']) {
      await tester.pumpWidget(
        MaterialApp(
          home: HomeDashboardView(
            online: false,
            demo: false,
            onAvailability: (_) {},
            navigate: (_) {},
            refresh: () async {},
            profile: {
              'kyc': {'status': status, 'reason': 'Contact the reviewer'},
            },
          ),
        ),
      );
      expect(
        find.textContaining('awaiting admin approval'),
        status == 'pending' ? findsOneWidget : findsNothing,
      );
      expect(
        find.textContaining('Registration rejected.'),
        status == 'rejected' ? findsOneWidget : findsNothing,
      );
    }
  });
  Finder tab(CaptainTab value) => find.byKey(ValueKey(value));

  testWidgets('active order shows the stage and next route leg', (
    tester,
  ) async {
    for (final (status, stage, distance) in [
      ('accepted', 'Heading to pickup', '2.4 km to pickup'),
      ('at_pickup', 'Waiting for handoff', '6.8 km to drop-off'),
      ('picked_up', 'En route to customer', '6.8 km to drop-off'),
      ('at_delivery', 'At drop-off', null),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          home: HomeDashboardView(
            online: true,
            demo: true,
            onAvailability: (_) {},
            navigate: (_) {},
            refresh: () async {},
            order: {
              'id': 'ORD-1',
              'status': status,
              'pickupKm': 2.4,
              'deliveryKm': 6.8,
              'estimatedMinutes': 18,
            },
          ),
        ),
      );
      expect(find.text(stage), findsOneWidget);
      expect(find.text('18 min'), findsOneWidget);
      if (distance == null) {
        expect(find.textContaining(' km to '), findsNothing);
      } else {
        expect(find.text(distance), findsOneWidget);
      }
    }
  });

  testWidgets(
    'floating tabs keep their positions and show the selected screen',
    (tester) async {
      tester.view.physicalSize = const Size(800, 680);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const CaptainApp(showSplash: false));
      Navigator.of(
        tester.element(find.byType(Scaffold).first),
      ).pushNamed('/dashboard');
      await tester.pumpAndSettle();

      final home = tab(CaptainTab.home);
      final wallet = tab(CaptainTab.wallet);
      final orders = tab(CaptainTab.orders);
      final highlight = find.byKey(const ValueKey('active-tab-background'));
      const expectedOrder = [
        CaptainTab.wallet,
        CaptainTab.orders,
        CaptainTab.home,
        CaptainTab.support,
        CaptainTab.profile,
      ];
      final centers = expectedOrder
          .map((value) => tester.getCenter(tab(value)))
          .toList();
      expect(centers[2].dx, tester.view.physicalSize.width / 2);
      final gap = centers[1].dx - centers[0].dx;
      expect(gap, greaterThan(0));
      for (var index = 1; index < centers.length; index++) {
        expect(centers[index].dx - centers[index - 1].dx, closeTo(gap, 0.01));
      }

      void expectSelected(CaptainTab selected) {
        for (final value in expectedOrder) {
          final item = tab(value);
          final active = value == selected;
          final foreground = active ? Colors.white : const Color(0xFF595959);
          final icon = tester.widget<Image>(
            find.descendant(of: item, matching: find.byType(Image)),
          );
          final iconScale = tester.widget<Transform>(
            find
                .ancestor(
                  of: find.byWidget(icon),
                  matching: find.byType(Transform),
                )
                .first,
          );
          expect(iconScale.transform.entry(0, 0), active ? 1 : 23 / 30);
          expect(icon.color, foreground);
          expect(
            (icon.image as AssetImage).assetName,
            'assets/images/tabs/${value.name}.png',
          );
          final label = tester.widget<Text>(
            find.descendant(of: item, matching: find.byType(Text)),
          );
          expect(label.style?.color, foreground);
        }
        final tile = tester.widget<DecoratedBox>(
          find.descendant(of: highlight, matching: find.byType(DecoratedBox)),
        );
        final decoration = tile.decoration as BoxDecoration;
        expect(decoration.color, const Color(0xFF05A5C9));
        expect(decoration.borderRadius, BorderRadius.circular(21));
        expect(tester.getSize(highlight), const Size(64, 64));
        expect(tester.getCenter(highlight), tester.getCenter(tab(selected)));
        expect(
          expectedOrder.map((value) => tester.getCenter(tab(value))),
          centers,
        );
      }

      expectSelected(CaptainTab.home);

      await tester.tap(wallet);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 70));
      final inFlight = tester.getCenter(highlight);
      expect(inFlight.dx, greaterThan(centers.first.dx));
      expect(inFlight.dx, lessThan(centers[2].dx));
      expect(tester.getCenter(home), centers[2]);
      for (final value in expectedOrder) {
        final distance = (inFlight.dx - centers[value.index].dx).abs();
        final coverage = (1 - distance / gap).clamp(0.0, 1.0);
        final icon = tester.widget<Image>(
          find.descendant(of: tab(value), matching: find.byType(Image)),
        );
        expect(
          icon.color!.r,
          closeTo(
            Color.lerp(const Color(0xFF595959), Colors.white, coverage)!.r,
            .0001,
          ),
        );
      }

      await tester.tap(tab(CaptainTab.support));
      await tester.pump();
      expect(tester.getCenter(highlight), inFlight);
      await tester.pumpAndSettle();
      expectSelected(CaptainTab.support);

      await tester.tap(wallet);
      await tester.pumpAndSettle();
      expect(find.text('Wallet Balance'), findsOneWidget);
      expectSelected(CaptainTab.wallet);
      await tester.pump(const Duration(seconds: 3));
      expect(home, findsOneWidget);
      expect(orders, findsOneWidget);

      await tester.tap(orders);
      await tester.pumpAndSettle();
      expect(find.text('Available Package Orders (0)'), findsOneWidget);
      expectSelected(CaptainTab.orders);
      expect(home, findsOneWidget);
      expect(wallet, findsOneWidget);
      expect(orders, findsOneWidget);

      await tester.tap(tab(CaptainTab.support));
      await tester.pumpAndSettle();
      expect(find.text('Help & Support'), findsOneWidget);
      expectSelected(CaptainTab.support);

      await tester.tap(tab(CaptainTab.profile));
      await tester.pumpAndSettle();
      expect(find.text('My Profile'), findsOneWidget);
      expectSelected(CaptainTab.profile);
      await tester.scrollUntilVisible(
        find.text('Settings & Account'),
        150,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(find.text('Settings & Account'));
      await tester.pumpAndSettle();
      expect(tab(CaptainTab.profile), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expectSelected(CaptainTab.profile);

      await tester.tap(home);
      await tester.pumpAndSettle();
      expect(find.text('Active Order'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    skip: CaptainApi.instance.enabled,
  );

  for (final width in [320.0, 392.0]) {
    testWidgets(
      'home layout and actions work at width $width',
      (tester) async {
        final bottomInset = width == 320 ? 48.0 : 24.0;
        tester.view.physicalSize = Size(width, 770);
        tester.view.devicePixelRatio = 1;
        tester.view.viewPadding = FakeViewPadding(bottom: bottomInset);
        tester.view.padding = FakeViewPadding(bottom: bottomInset);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetViewPadding);
        addTearDown(tester.view.resetPadding);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpWidget(const CaptainApp(showSplash: false));
        Navigator.of(
          tester.element(find.byType(Scaffold).first),
        ).pushNamed('/dashboard');
        await tester.pumpAndSettle();
        expect(
          tester.getBottomLeft(tab(CaptainTab.home)).dy,
          770 - bottomInset - 12,
        );
        expect(find.text('Active Order'), findsOneWidget);
        expect(find.text('₹1,260'), findsOneWidget);
        expect(find.text('Suryaprakash S.'), findsOneWidget);
        expect(find.text('Completed'), findsOneWidget);
        expect(find.text('Cancelled'), findsOneWidget);
        final greetingAssets = <String, String>{
          'Good Morning!': 'boy_morning.png',
          'Good Afternoon!': 'boy_afternoon.png',
          'Good Evening!': 'boy_evening.png',
          'Good Night!': 'boy_night.png',
        };
        final greeting = greetingAssets.keys.singleWhere(
          (label) => find.text(label).evaluate().isNotEmpty,
        );
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is Image &&
                widget.image is AssetImage &&
                (widget.image as AssetImage).assetName ==
                    'assets/images/greetings/${greetingAssets[greeting]}',
          ),
          findsOneWidget,
        );
        final semantics = tester.ensureSemantics();
        final slider = find.bySemanticsLabel('Go Offline');
        final start = tester.getTopLeft(slider) + const Offset(25, 24);
        Color? sliderColor(Finder slider) => tester
            .widget<Material>(
              find.descendant(of: slider, matching: find.byType(Material)),
            )
            .color;
        expect(sliderColor(slider), const Color(0xFFB42336));
        await tester.dragFrom(start, const Offset(45, 0));
        await tester.pumpAndSettle();
        expect(find.text('Swipe to Go Offline'), findsOneWidget);
        await tester.dragFrom(start, const Offset(255, 0));
        await tester.pumpAndSettle();
        expect(find.text('Swipe to Go Online'), findsOneWidget);
        expect(
          sliderColor(find.bySemanticsLabel('Go Online')),
          const Color(0xFF05A5C9),
        );
        semantics.dispose();
        expect(find.text('Pickup'), findsOneWidget);
        expect(find.text('Drop-off'), findsOneWidget);
        if (width == 320) {
          final report = find.text('Report an issue');
          await tester.ensureVisible(report);
          await tester.tap(report);
          await tester.pumpAndSettle();
          expect(find.text('Order ORD-98214'), findsOneWidget);
          await tester.tap(find.text('Submit Ticket'));
          await tester.pumpAndSettle();
          expect(find.text('This field is required'), findsOneWidget);
          await tester.tap(find.text('Issue'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Pickup location closed').last);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Submit Ticket'));
          await tester.pumpAndSettle();
          expect(
            find.text('Sign in to create a support ticket.'),
            findsOneWidget,
          );
          await tester.tap(find.text('Cancel'));
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.text('View Map'));
        await tester.tap(find.text('View Map'));
        await tester.pumpAndSettle();
        expect(find.text('Delivery Task'), findsWidgets);
        Navigator.of(tester.element(find.byType(Scaffold).first)).pop();
        await tester.pumpAndSettle();
        await tester.tap(tab(CaptainTab.profile));
        await tester.pumpAndSettle();
        expect(find.text('My Profile'), findsOneWidget);
        expect(tester.takeException(), isNull);

        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        tester.view.padding = const FakeViewPadding();
        await tester.pumpAndSettle();
        expect(tab(CaptainTab.profile), findsNothing);
        expect(find.text('My Profile'), findsOneWidget);
        tester.view.resetViewInsets();
        tester.view.padding = FakeViewPadding(bottom: bottomInset);
        await tester.pumpAndSettle();
        expect(tab(CaptainTab.profile), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
      skip: CaptainApi.instance.enabled,
    );
  }
}
