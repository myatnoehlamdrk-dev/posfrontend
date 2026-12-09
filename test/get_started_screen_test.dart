import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posfrontend/features/onboarding/presentation/screens/get_started_screen.dart';

void main() {
  testWidgets('uses SmartPOS branding', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: GetStartedScreen()));
    await tester.pump();

    expect(find.text('SmartPOS'), findsOneWidget);
    expect(find.text('SmartPos'), findsNothing);
  });

  testWidgets('lays out on a small phone without overflowing', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: GetStartedScreen()));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Get started'), findsOneWidget);
  });
}
