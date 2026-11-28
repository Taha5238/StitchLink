/// The successful AI measurement path. The development backend has no pose model, so the live suite
/// only reaches the failure screen.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

void main() {
  testWidgets('estimates are reviewed, corrected and saved as a profile', (tester) async {
    final app = await TestApp.start(tester, {
      '/services/garments': [
        {'id': 'g1', 'name': 'Shirt'},
      ],
      '/measurements/profiles/p1': {'id': 'p1', 'name': 'Office Fit', 'unit': 'in', 'versions': <Object>[]},
      '/ai/measurements/j1': {
        'id': 'j1',
        'status': 'succeeded',
        'unit': 'in',
        'confidence': '0.82',
        'disclaimer': 'These are AI estimates.',
        'warnings': <String>[],
        'estimates': [
          {'code': 'chest', 'label': 'Chest', 'value': '40.0', 'confidence': 0.8},
        ],
      },
    });
    app.data.results['POST /ai/measurements'] = {'id': 'j1'};
    app.data.results['POST /ai/measurements/j1/save'] = {'id': 'p1'};
    await app.open('/measurements/ai?garment=g1');
    await app.press('Start Measurement');
    await app.type('Your Height', '60');
    await app.press('Continue');
    expect(find.text('Enter your height between 90 and 230 cm.'), findsOneWidget);
    await app.type('Your Height', '170');
    ScaffoldMessenger.of(tester.element(find.text('Enter Your Height'))).removeCurrentSnackBar();
    await tester.pumpAndSettle();
    await app.press('Continue');
    await app.press('Allow Camera Access');
    await app.press('Take or Choose Photo');
    await app.press('Take or Choose Photo');
    await app.press('Continue');

    final started = app.data.command('POST /ai/measurements').body as Map;
    expect(started['consent'], isTrue);
    expect(started['height'], 170);
    expect(find.text('AI Estimated • 82% confidence'), findsOneWidget);

    await app.press('Edit Measurements');
    await app.type('Chest', '41');
    await app.type('Profile Name', 'Office Fit');
    await app.press('Save Measurements');
    final saved = app.data.command('POST /ai/measurements/j1/save').body as Map;
    expect(saved['values'], {'chest': 41});
    expect(saved['name'], 'Office Fit');
  });
}
