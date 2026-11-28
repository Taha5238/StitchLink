/// Confirmations, failure states and actions that need data the live suite cannot create on demand.
library;

import 'package:customer_app/presentation/view_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stitchlink_core/stitchlink_core.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import 'support/harness.dart';

const _order = {
  'id': 'o1',
  'code': 'SL-1',
  'title': 'Shirt',
  'status': 'ready',
  'total': '1000.00',
  'workshop_id': 'w1',
  'workshop_name': 'Classic Tailors',
  'items': <Object>[],
};

void main() {
  testWidgets('account deletion needs the password and signs the visitor out', (tester) async {
    final app = await TestApp.start(tester, {});
    await app.open('/settings/privacy');
    await app.press('Delete My Account');
    expect(find.text('Delete Your Account?'), findsOneWidget);
    await app.type('Password', 'Secret-Pass-1');
    await app.press('Delete Account');
    expect(app.data.command('POST /me/delete').body, {'password': 'Secret-Pass-1'});
    expect(find.text('Your account has been deleted.'), findsOneWidget);
  });

  testWidgets('a refused deletion explains why and keeps the session', (tester) async {
    final app = await TestApp.start(tester, {});
    app.data.failures['POST /me/delete'] = const ApiException('You still have open orders.');
    await app.open('/settings/privacy');
    await app.press('Delete My Account');
    await app.type('Password', 'Secret-Pass-1');
    await app.press('Delete Account');
    expect(find.text('You still have open orders.'), findsOneWidget);
    expect(app.container.read(sessionProvider), isA<SignedIn>());
  });

  testWidgets('password change enforces the rules before sending', (tester) async {
    final app = await TestApp.start(tester, {});
    await app.open('/settings/password');
    await app.type('Current Password', 'Old-Pass-1');
    await app.type('New Password', 'weak');
    await app.type('Confirm New Password', 'weak');
    await app.press('Update Password');
    expect(app.data.calls, isEmpty);
    await app.type('New Password', 'New-Pass-22');
    await app.type('Confirm New Password', 'New-Pass-22');
    await app.press('Update Password');
    expect(app.data.calls, ['POST /auth/change-password']);
  });

  testWidgets('back on the home screen asks before closing the app', (tester) async {
    await TestApp.start(tester, {});
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Exit Application?'), findsOneWidget);
  });

  testWidgets('leaving half entered measurements asks to discard them', (tester) async {
    final app = await TestApp.start(tester, {
      '/services/garments': [
        {
          'id': 'g1',
          'name': 'Shirt',
          'slug': 'shirt',
          'fields': [
            {
              'required': true,
              'field': {'code': 'neck', 'label': 'Neck', 'section': 'upper'},
            },
          ],
        },
      ],
    });
    await app.open('/measurements/enter?garment=g1&name=Fit&unit=in');
    await app.type('Neck', '15');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard Changes?'), findsOneWidget);
    await app.press('Keep Editing');
    expect(find.text('Neck'), findsOneWidget);
  });

  testWidgets('an expired session shows the sign-in-again sheet', (tester) async {
    final app = await TestApp.start(tester, {});
    app.container.read(apiClientProvider).onSessionExpired!();
    await tester.pumpAndSettle();
    expect(find.text('Session Expired'), findsOneWidget);
    await app.press('Log In Again');
    expect(find.text('Create Account'), findsOneWidget);
  });

  testWidgets('the quick report sheet sends the chosen issue', (tester) async {
    final app = await TestApp.start(tester, {
      '/support/contact': {'support_phone': '+920000000000'},
    });
    await app.open('/orders/o1/support');
    await app.press('Quick Report');
    await app.press('Poor finishing quality');
    await app.type('Describe the issue', 'Loose threads on the cuff');
    await app.press('Submit Issue');
    expect(app.data.command('POST /orders/o1/issues').body, containsPair('issue_type', 'quality'));
  });

  testWidgets('booking a fitting sends the chosen time and place', (tester) async {
    final app = await TestApp.start(tester, {
      '/orders/o1': _order,
      '/orders/o1/fittings': <Object>[],
      '/workshops/w1': {'home_fitting': true},
    });
    await app.open('/orders/o1/fittings');
    await app.press('Book Fitting');
    await app.press('Home Fitting');
    await app.press('2:00 PM');
    await app.press('Confirm Appointment');
    final body = app.data.command('POST /orders/o1/fittings').body as Map;
    expect(body['location'], 'home');
    expect(DateTime.parse('${body['starts_at']}').toLocal().hour, 14);
  });

  testWidgets('a scheduled fitting can be moved', (tester) async {
    final app = await TestApp.start(tester, {
      '/orders/o1': _order,
      '/orders/o1/fittings': [
        {'id': 'f1', 'status': 'scheduled', 'starts_at': '2031-01-06T06:00:00Z', 'location': 'shop'},
      ],
    });
    await app.open('/orders/o1/fittings');
    await app.press('Reschedule Appointment');
    await app.press('Confirm New Appointment');
    expect(app.data.calls, ['PUT /orders/o1/fittings/f1']);
  });

  testWidgets('feedback asks for stars then fit, and leads to a revision when needed', (tester) async {
    final app = await TestApp.start(tester, {'/orders/o1': _order});
    await app.open('/orders/o1/fittings/f1/feedback');
    await app.press('Next');
    expect(find.text('Choose a star rating.'), findsOneWidget);
    await app.tap(find.byTooltip('4 stars'));
    await app.press('Next');
    await app.press('Needs Minor Adjustments');
    await app.press('Continue');
    expect(app.data.command('POST /orders/o1/fittings/f1/feedback').body, {
      'rating': 4,
      'satisfaction': 'minor_adjustments',
    });
    expect(find.text('Request a Revision'), findsOneWidget);
  });

  testWidgets('a finished revision is celebrated with the changes made', (tester) async {
    final app = await TestApp.start(tester, {
      '/orders/o1': _order,
      '/orders/o1/revisions': [
        {
          'id': 'r1',
          'status': 'completed',
          'changes': ['sleeves'],
          'completion_notes': 'Tightened sleeves',
          'created_at': '2030-01-01T00:00:00Z',
          'completed_at': '2030-01-03T00:00:00Z',
        },
      ],
    });
    await app.open('/orders/o1/revisions');
    expect(find.text('Revision Completed!'), findsOneWidget);
    expect(find.text('Tightened sleeves'), findsOneWidget);
  });

  testWidgets('a failed delivery can be rescheduled', (tester) async {
    final app = await TestApp.start(tester, {
      '/tracking/orders/o1': [
        {
          'task': {'id': 't1', 'kind': 'delivery', 'status': 'failed', 'failure_note': 'Nobody was home'},
        },
      ],
    });
    await app.open('/orders/o1/reschedule/t1');
    expect(find.text('Delivery Failed'), findsOneWidget);
    await app.press('Delivery Date');
    await app.press('OK');
    await app.press('2:00 PM – 4:00 PM');
    await app.press('Confirm Delivery');
    final body = app.data.command('POST /tracking/tasks/t1/reschedule').body as Map;
    expect(body['slot_start'], '14:00:00');
  });

  testWidgets('a failed try-on offers another attempt', (tester) async {
    final app = await TestApp.start(tester, {
      '/ai/tryon/jobs/j1': {'id': 'j1', 'status': 'failed', 'error': 'The photo is too dark.'},
    });
    await app.open('/tryon/jobs/j1');
    expect(find.text('The photo is too dark.'), findsOneWidget);
    await app.press('Try Again');
    expect(app.data.calls, ['POST /ai/tryon/jobs/j1/retry']);
  });

  testWidgets('a catalogue outfit shows its details and starts a try-on', (tester) async {
    final app = await TestApp.start(tester, {
      '/ai/tryon/outfits': [
        {'id': 'x1', 'name': 'Formal Kurta', 'category': 'formal', 'fabric': 'Lawn'},
      ],
      '/ai/tryon/jobs/j2': {'id': 'j2', 'status': 'failed'},
    });
    app.data.results['POST /ai/tryon/jobs'] = {'id': 'j2'};
    await app.open('/tryon');
    await app.press('Try Virtual Outfit');
    await app.tap(find.byType(Checkbox));
    await app.press('Upload Photo');
    await app.press('Continue');
    await app.press('Formal Kurta');
    expect(find.text('Lawn'), findsOneWidget);
    await app.press('Try This Outfit');
    expect(app.data.command('POST /ai/tryon/jobs').body, containsPair('outfit_id', 'x1'));
  });

  testWidgets('no connection shows the offline state with a retry', (tester) async {
    final app = await TestApp.start(tester, {'/support/faqs': <Object>[]});
    app.data.failures['GET /support/faqs'] = const ApiException('Offline.', code: 'network');
    await app.open('/help/faq');
    expect(find.text('No Internet Connection'), findsOneWidget);
    app.data.failures.clear();
    await app.press('Try Again');
    expect(find.text('No Results Found'), findsOneWidget);
  });
}
