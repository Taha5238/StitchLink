import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

void main() {
  testWidgets('icons come from the design pack and keep their size inside a field', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              TextField(decoration: InputDecoration(prefixIcon: SlGlyph(Icons.person_outline))),
              SlGlyph(Icons.star, size: 20),
            ],
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(SlIcon)), const Size(24, 24));
    // A filled icon has no drawing in the pack.
    expect(find.byIcon(Icons.star), findsOneWidget);
  });

  testWidgets('a chosen filter chip keeps a readable label', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildStitchLinkTheme(useGoogleFonts: false),
        home: Scaffold(
          body: Row(
            children: [
              FilterChip(label: const Text('On'), selected: true, onSelected: (_) {}),
              FilterChip(label: const Text('Off'), selected: false, onSelected: (_) {}),
            ],
          ),
        ),
      ),
    );
    Color? colorOf(String label) => DefaultTextStyle.of(tester.element(find.text(label))).style.color;
    expect(colorOf('On')!.toARGB32(), SlColors.onPrimary.toARGB32());
    expect(colorOf('Off')!.toARGB32(), SlColors.textPrimary.toARGB32());
  });
}
