import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posfrontend/features/shop/presentation/screens/shop_screen.dart';
import 'package:posfrontend/features/shop/presentation/widgets/fun_mode_choice.dart';
import 'package:posfrontend/shared/theme/app_theme.dart';

Future<void> pumpShop(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const ShopScreen(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> chooseMode(WidgetTester tester, String label) async {
  await tester.tap(find.bySemanticsLabel(label));
  await tester.pumpAndSettle();
  await tester.tap(find.bySemanticsLabel('Continue'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('step 1 offers exactly two fun options; branches diverge', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpShop(tester);

    expect(find.bySemanticsLabel('Create Shop'), findsOneWidget);
    expect(find.bySemanticsLabel('Link Shop'), findsOneWidget);
    expect(find.bySemanticsLabel('Continue'), findsOneWidget);
    expect(find.text('Create Shop'), findsOneWidget); // top title
    expect(find.text('Link Shop'), findsNothing);
    expect(find.text('Create shop or link shop?'), findsNothing);
    expect(find.text('Enter shop name'), findsNothing);
    expect(find.text('Search shop by name, address or owner'), findsNothing);

    await chooseMode(tester, 'Create Shop');
    expect(find.text('Step 1 of 7'), findsOneWidget);
    expect(find.text('Shop Image'), findsAny);
    expect(find.text('Enter shop name'), findsNothing); // one input per screen
    expect(find.text('Search shop by name, address or owner'), findsNothing);
    expect(find.bySemanticsLabel('Create Shop'), findsNothing);

    await tester.tap(find.text('Continue')); // image -> shop name
    await tester.pumpAndSettle();
    expect(find.text('Enter shop name'), findsOneWidget);
    expect(find.text('Select type'), findsNothing);

    await tester.tap(find.text('Back').first); // shop name -> image
    await tester.pumpAndSettle();
    await tester.tap(find.text('Back').first); // image -> choice
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Create Shop'), findsOneWidget);
    expect(find.bySemanticsLabel('Link Shop'), findsOneWidget);

    await chooseMode(tester, 'Link Shop');
    expect(
      find.text('Search shop by name, address or owner'),
      findsOneWidget,
    ); // link flow
    expect(find.text('Enter shop name'), findsNothing);
    expect(find.bySemanticsLabel('Link Shop'), findsNothing);
  });

  testWidgets('create shop uses one screen per input', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpShop(tester);
    await chooseMode(tester, 'Create Shop');

    expect(find.text('Step 1 of 7'), findsOneWidget);
    expect(find.text('Shop Image'), findsAny);
    expect(find.text('Enter shop name'), findsNothing);
    expect(find.text('Select type'), findsNothing);
  });

  testWidgets('cards stay visual; no extra status text remains', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpShop(tester);

    final choiceScaffold = tester.widget<Scaffold>(
      find.descendant(
        of: find.byType(ShopFunModeChoice),
        matching: find.byType(Scaffold),
      ),
    );
    expect(choiceScaffold.backgroundColor, Colors.white);
    expect(choiceScaffold.backgroundColor, isNot(Colors.black));
    expect(find.text('9:30 PM'), findsNothing);
    expect(
      find.descendant(
        of: find.bySemanticsLabel('Create Shop'),
        matching: find.byType(Text),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.bySemanticsLabel('Link Shop'),
        matching: find.byType(Text),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.bySemanticsLabel('Continue'),
        matching: find.byType(Text),
      ),
      findsNothing,
    );
  });
}
