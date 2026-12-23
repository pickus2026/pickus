import 'package:captain/src/core/accept_order_slider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('slow full swipe accepts once; short fast swipe resets', (tester) async {
    var count = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: SizedBox(width: 280,
      child: AcceptOrderSlider(onAccept: () => count++))))));
    final slider = find.byType(AcceptOrderSlider);
    final start = tester.getTopLeft(slider) + const Offset(28,29);
    await tester.timedDragFrom(start, const Offset(40,0), const Duration(milliseconds: 80));
    await tester.pump();
    expect(count, 0);
    await tester.timedDragFrom(start, const Offset(215,0), const Duration(seconds: 2));
    await tester.pump();
    expect(count, 1);
    await tester.timedDrag(slider, const Offset(215,0), const Duration(seconds: 1));
    expect(count, 1);
  });
  testWidgets('failed accept can retry after busy resets; disabled cannot accept', (tester) async {
    var count = 0, busy = false, enabled = true;
    late StateSetter update;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: StatefulBuilder(builder: (context,setState) {
      update = setState;
      return SizedBox(width:280,child:AcceptOrderSlider(busy:busy, enabled:enabled,
        onAccept:(){count++;setState(()=>busy=true);}));
    }))));
    final slider=find.byType(AcceptOrderSlider);
    Future<void> swipe() async {
      await tester.timedDragFrom(tester.getTopLeft(slider)+const Offset(28,29),const Offset(215,0),const Duration(seconds:1));
      await tester.pump();
    }
    await swipe();expect(count,1);
    update(()=>busy=false);await tester.pump();await swipe();expect(count,2);
    update((){busy=false;enabled=false;});await tester.pump();await swipe();expect(count,2);
  });
}
