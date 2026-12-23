import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:captain/src/features/delivery_success/delivery_success_screen.dart';

void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel=MethodChannel('com.rydo.captain/order_alert');
  final sounds=<String>[];
  setUpAll(() async { final fonts=FontLoader('Roboto')..addFont(flutterTestFont().readAsBytes().then((b)=>ByteData.sublistView(b)));await fonts.load();final icons=FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));await icons.load();});
  setUp((){SharedPreferences.setMockInitialValues({});sounds.clear();TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel,(call)async{sounds.add(call.method);return null;});});
  Widget screen(String id,{bool reduced=false})=>MaterialApp(routes:{'/dashboard':(_)=>const Scaffold(body:Text('Home destination'))},home:MediaQuery(data:MediaQueryData(disableAnimations:reduced),child:RepaintBoundary(key:const ValueKey('success'),child:DeliverySuccessScreen(order:{'id':id,'status':'delivered','fee':73.5,'deliveryKm':1.234}))));
  testWidgets('dynamic receipt, one celebration, and matching final layout',(tester)async{
    tester.view.physicalSize=const Size(445,760);tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(screen('receipt-123'));await tester.pumpAndSettle();
    expect(find.text('₹73.50'),findsOneWidget);expect(find.text('1.234 km'),findsOneWidget);expect(sounds,['success']);expect(tester.takeException(),isNull);
    await expectLater(find.byKey(const ValueKey('success')),matchesGoldenFile('goldens/delivery_success.png'));
    await tester.pumpWidget(const SizedBox());await tester.pumpWidget(screen('receipt-123'));await tester.pumpAndSettle();expect(sounds,['success']);
  });
  testWidgets('home remains usable before entrance completes',(tester)async{
    await tester.pumpWidget(screen('early-home'));await tester.pump();
    await tester.ensureVisible(find.text('Back to Home'));await tester.tap(find.text('Back to Home'));await tester.pumpAndSettle();expect(find.text('Home destination'),findsOneWidget);
  });
  testWidgets('reduced motion shows values immediately with no celebration sound',(tester)async{
    tester.view.physicalSize=const Size(320,700);tester.view.devicePixelRatio=1;addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(screen('accessible-receipt',reduced:true));await tester.pumpAndSettle();expect(find.text('₹73.50'),findsOneWidget);expect(sounds,isEmpty);expect(tester.takeException(),isNull);
  });
}


File flutterTestFont() {
  var directory=File(Platform.resolvedExecutable).parent;
  for(var i=0;i<8;i++){
    final font=File('${directory.path}/dart-sdk/bin/resources/devtools/assets/fonts/Roboto/Roboto-Regular.ttf');
    if(font.existsSync())return font;
    directory=directory.parent;
  }
  throw StateError('Flutter SDK test font not found');
}

