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
}
