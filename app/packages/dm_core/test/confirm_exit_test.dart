import 'package:dm_core/dm_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<List<String>> pump(WidgetTester tester, {required bool onFirstTab}) async {
    final calls = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: ConfirmExit(
          appName: 'DM Guard',
          onFirstTab: onFirstTab,
          goToFirstTab: () => calls.add('first tab'),
          child: const Scaffold(body: Text('tab')),
        ),
      ),
    );
    return calls;
  }

  testWidgets('back on another tab goes to the first tab, without asking', (tester) async {
    final calls = await pump(tester, onFirstTab: false);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(calls, ['first tab']);
    expect(find.text('Quit DM Guard?'), findsNothing);
  });

  testWidgets('back on the first tab asks before closing; Stay keeps the app open', (tester) async {
    final calls = await pump(tester, onFirstTab: true);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Quit DM Guard?'), findsOneWidget);
    expect(find.text('You stay signed in.'), findsOneWidget);

    await tester.tap(find.text('Stay'));
    await tester.pumpAndSettle();
    expect(find.text('Quit DM Guard?'), findsNothing);
    expect(find.text('tab'), findsOneWidget);
    expect(calls, isEmpty);
  });

  testWidgets('a tab navigator inside still tells Android the app handles back (predictive back)', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final handlesBack = <bool>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
        handlesBack.add(call.arguments as bool);
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

    await tester.pumpWidget(
      MaterialApp(
        home: ConfirmExit(
          appName: 'DM Guard',
          onFirstTab: true,
          goToFirstTab: () {},
          child: Navigator(onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => const Text('tab'))),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(handlesBack, isNotEmpty);
    expect(handlesBack.last, isTrue);
    debugDefaultTargetPlatformOverride = null;
  });
}
