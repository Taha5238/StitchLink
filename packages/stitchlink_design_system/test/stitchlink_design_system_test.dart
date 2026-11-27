import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

void main() {
  testWidgets('icons and logo render from the packaged assets', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Column(children: [SlIcon('scissors'), SlLogo()]))),
    );
    await tester.pumpAndSettle();
    expect(find.text('StitchLink'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
