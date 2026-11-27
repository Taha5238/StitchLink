import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

void main() {
  test('money formatting keeps decimal strings exact', () {
    expect(SlFormat.money('4500.00'), 'PKR 4,500');
    expect(SlFormat.money('1234567.5'), 'PKR 1,234,567.50');
    expect(SlFormat.money('-250.00'), '- PKR 250');
    expect(SlFormat.money(null), '—');
  });

  test('titles and dates', () {
    expect(SlFormat.title('awaiting_acceptance'), 'Awaiting Acceptance');
    expect(SlFormat.date('2026-11-06'), '06 Nov 2026');
    expect(SlFormat.date('not a date'), '—');
  });

  test('theme uses the brand tokens', () {
    final theme = buildStitchLinkTheme(useGoogleFonts: false);
    expect(theme.colorScheme.primary, SlColors.primary);
    expect(theme.scaffoldBackgroundColor, SlColors.background);
    expect(buildStitchLinkTheme(brightness: Brightness.dark, useGoogleFonts: false).brightness, Brightness.dark);
  });

  testWidgets('grid adapts its column count to the width', (tester) async {
    Future<double> widthAt(double width) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: width,
              child: const SlGrid(
                minWidth: 200,
                spacing: 0,
                children: [SizedBox(key: Key('a'), height: 10), SizedBox(height: 10), SizedBox(height: 10)],
              ),
            ),
          ),
        ),
      );
      return tester.getSize(find.byKey(const Key('a'))).width;
    }

    expect(await widthAt(600), 200);
    expect(await widthAt(390), 390);
  });

  testWidgets('status badge and states render', (tester) async {
    var retried = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildStitchLinkTheme(useGoogleFonts: false),
        home: Scaffold(
          body: Column(
            children: [
              const SlStatusBadge('in_progress'),
              Expanded(child: SlMessageState.error(message: 'Boom', onAction: () => retried = true)),
            ],
          ),
        ),
      ),
    );
    expect(find.text('In Progress'), findsOneWidget);
    await tester.tap(find.text('Try Again'));
    expect(retried, isTrue);
  });
}
