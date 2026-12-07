import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posfrontend/shared/theme/app_palette.dart';
import 'package:posfrontend/shared/widgets/exact_value_reveal.dart';

Widget _app(Widget child) {
  return MaterialApp(
    theme: ThemeData(extensions: const [AppPalette.light]),
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  testWidgets('hover reveals the exact value at the centre', (tester) async {
    await tester.pumpWidget(
      _app(
        const ExactValueReveal(
          exact: 'MMK 3,500,000',
          label: 'Monthly revenue',
          child: Text(
            'MMK 3.5M',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );

    expect(find.text('MMK 3.5M'), findsOneWidget);
    expect(find.text('MMK 3,500,000'), findsNothing);

    final location = tester.getCenter(find.text('MMK 3.5M'));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(location);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('MMK 3,500,000'), findsOneWidget);
    expect(find.text('Monthly revenue'), findsOneWidget);

    // The popup is centred on the screen.
    expect(
      tester.getCenter(find.text('MMK 3,500,000')).dx,
      moreOrLessEquals(tester.getCenter(find.byType(Scaffold)).dx),
    );

    // Moving away removes it.
    await mouse.moveTo(const Offset(4, 4));
    await tester.pump();
    expect(find.text('MMK 3,500,000'), findsNothing);
    await mouse.removePointer();
  });

  testWidgets('tap opens a centred dialog with the exact value', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const ExactValueReveal(
          exact: 'MMK 3,500,000',
          label: 'Monthly revenue',
          child: Text('MMK 3.5M'),
        ),
      ),
    );

    await tester.tap(find.text('MMK 3.5M'));
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsOneWidget);
    expect(find.text('MMK 3,500,000'), findsOneWidget);

    // Dismiss and confirm the reveal can open again.
    Navigator.of(tester.element(find.byType(Dialog))).pop();
    await tester.pumpAndSettle();
    expect(find.text('MMK 3,500,000'), findsNothing);
  });
}
