import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:captain/src/core/captain_api.dart';
import 'package:captain/src/features/wallet/wallet_view.dart';

void main() {
  Widget wallet() => const MaterialApp(home: WalletView(bottomClearance: 104));

  http.Response json(Object body, [int status = 200]) =>
      http.Response(jsonEncode(body), status);

  testWidgets(
    'wallet history opens the latest month and shows details at 320 dp',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final calls = <String>[];
      await http.runWithClient(
        () async {
          await tester.pumpWidget(wallet());
          await tester.pumpAndSettle();
          expect(find.text('Wallet & Payout'), findsOneWidget);
          expect(
            find.byIcon(Icons.account_balance_wallet_outlined),
            findsWidgets,
          );
          expect(
            find.byWidgetPredicate(
              (widget) =>
                  widget is Image &&
                  widget.image is AssetImage &&
                  (widget.image as AssetImage).assetName ==
                      'assets/images/captain_earnings.png',
            ),
            findsNothing,
          );
          expect(find.text("Today's Earnings"), findsOneWidget);
          expect(find.text('₹72.50'), findsOneWidget);
          expect(find.text('₹1,250.00'), findsOneWidget);
          expect(find.text('Withdrawal Summary'), findsOneWidget);
          expect(find.text('Requests: 0'), findsOneWidget);
          await tester.tap(find.text('Withdraw'));
          await tester.pumpAndSettle();
          expect(find.text('Withdraw Earnings'), findsOneWidget);
          expect(find.text('Bank account'), findsOneWidget);
          expect(
            find.text('Withdrawal requests open every Saturday (IST).'),
            findsOneWidget,
          );
          expect(find.text('Save bank account'), findsOneWidget);
          await tester.enterText(find.byType(TextFormField).at(1), '123');
          await tester.ensureVisible(find.text('Save bank account'));
          await tester.tap(find.text('Save bank account'));
          await tester.pumpAndSettle();
          expect(
            find.text('Enter a valid 9–18 digit account number'),
            findsOneWidget,
          );
          expect(find.text('Enter the account holder name'), findsOneWidget);
          expect(find.text('Enter a valid IFSC code'), findsOneWidget);
          expect(tester.takeException(), isNull);
          Navigator.of(tester.element(find.text('Withdraw Earnings'))).pop();
          await tester.pumpAndSettle();
          await tester.scrollUntilVisible(
            find.text('December 2026'),
            100,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          expect(find.text('December 2026'), findsOneWidget);
          expect(find.textContaining('+ ₹1,000.00'), findsOneWidget);
          expect(find.text('ORD-WALLET'), findsOneWidget);
          expect(calls, [
            '/api/v1/wallet',
            '/api/v1/wallet/transactions?month=2026-12',
          ]);
          await tester.scrollUntilVisible(
            find.byTooltip('Filter transactions'),
            -80,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.tap(find.byTooltip('Filter transactions'));
          await tester.pumpAndSettle();
          await tester.tap(
            find.widgetWithText(PopupMenuItem<bool>, 'Delivery Earnings'),
          );
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text('ORD-WALLET'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('ORD-WALLET'));
          await tester.pumpAndSettle();
          expect(find.text('Transaction Details'), findsOneWidget);
          expect(find.text('Copy Transaction ID'), findsOneWidget);
          expect(find.text('Contact Support'), findsOneWidget);
          Navigator.of(tester.element(find.text('Transaction Details'))).pop();
          await tester.pumpAndSettle();
          final loadMore = find.text('Load more transactions');
          await tester.ensureVisible(loadMore);
          await tester.tap(loadMore);
          await tester.pumpAndSettle();
          expect(find.text('ORD-PREVIOUS'), findsOneWidget);
          expect(find.textContaining('+ ₹1,000.00'), findsOneWidget);
          expect(calls.last, contains('after=ORD-WALLET'));
          expect(tester.takeException(), isNull);
        },
        () => MockClient((request) async {
          calls.add(
            request.url.path +
                (request.url.hasQuery ? '?${request.url.query}' : ''),
          );
          if (request.url.path.endsWith('/transactions')) {
            final older = request.url.queryParameters.containsKey('after');
            final id = older ? 'ORD-PREVIOUS' : 'ORD-WALLET';
            return json({
              'items': [
                {
                  'id': id,
                  'orderId': id,
                  'type': 'delivery_earnings',
                  'amountPaise': 25000,
                  'postedAt': '2026-12-07T09:45:00.000Z',
                },
              ],
              'nextCursor': older ? null : id,
            });
          }
          return json({
            'balancePaise': 125000,
            'todayEarnedPaise': 7250,
            'totalEarnedPaise': 125000,
            'months': [
              {'month': '2026-12', 'earnedPaise': 100000, 'count': 4},
              {'month': '2026-11', 'earnedPaise': 25000, 'count': 2},
            ],
          });
        }),
      );
    },
    skip: !CaptainApi.instance.enabled,
  );

  testWidgets(
    'wallet retries a server error and shows a real zero balance',
    (tester) async {
      var attempts = 0;
      await http.runWithClient(
        () async {
          await tester.pumpWidget(wallet());
          await tester.pumpAndSettle();
          expect(find.text('Server is unavailable'), findsOneWidget);
          await tester.tap(find.text('Try Again'));
          await tester.pumpAndSettle();
          expect(find.text('₹0.00'), findsOneWidget);
          await tester.scrollUntilVisible(
            find.text('No Transactions Yet'),
            100,
            scrollable: find.byType(Scrollable).first,
          );
          expect(find.text('No Transactions Yet'), findsOneWidget);
          expect(attempts, 3);
        },
        () => MockClient((_) async {
          attempts++;
          return attempts <= 2
              ? json({'error': 'Unavailable'}, 503)
              : json({'balancePaise': 0, 'totalEarnedPaise': 0, 'months': []});
        }),
      );
    },
    skip: !CaptainApi.instance.enabled,
  );
}
