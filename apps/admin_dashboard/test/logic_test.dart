import 'package:admin_dashboard/app/navigation.dart';
import 'package:admin_dashboard/app/router.dart';
import 'package:admin_dashboard/features/notification_pages.dart';
import 'package:admin_dashboard/features/security_pages.dart';
import 'package:admin_dashboard/presentation/view_models.dart';
import 'package:admin_dashboard/presentation/widgets/common.dart';
import 'package:admin_dashboard/presentation/widgets/form_dialog.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

void main() {
  group('forms', () {
    const fields = [
      Field('name', 'Name'),
      Field('count', 'Count', type: FieldType.integer),
      Field('note', 'Note', required: false),
      Field('on', 'On', type: FieldType.toggle),
      Field('tags', 'Tags', type: FieldType.multi),
    ];

    test('builds a typed body with blank optional values as null', () {
      expect(
        formBody(fields, {
          'name': ' Kurta ',
          'count': '3',
          'note': '  ',
          'on': true,
          'tags': <String>{'a'},
        }),
        {
          'name': 'Kurta',
          'count': 3,
          'note': null,
          'on': true,
          'tags': ['a'],
        },
      );
    });

    test('validates required, numbers, emails and dates', () {
      expect(validateField(fields[0], ''), 'Name is required');
      expect(validateField(fields[1], '1.5'), isNotNull);
      expect(validateField(fields[2], ''), isNull);
      expect(validateField(fields[4], <String>{}), isNotNull);
      expect(validateField(const Field('p', 'Price', type: FieldType.decimal), '12.50'), isNull);
      expect(validateField(const Field('p', 'Price', type: FieldType.decimal), '12,50'), isNotNull);
      expect(validateField(const Field('e', 'Email', type: FieldType.email), 'nobody'), isNotNull);
      expect(validateField(const Field('d', 'Date', type: FieldType.date), '2026-11-28'), isNull);
      expect(validateField(const Field('d', 'Date', type: FieldType.date), '28/11/2026'), isNotNull);
    });
  });

  test('JSON paths are read safely', () {
    final row = <String, dynamic>{
      'user': {'name': 'Sara', 'phone': ''},
    };
    expect(row.text('user.name'), 'Sara');
    expect(row.text('user.phone'), '—');
    expect(row.at('user.missing.deeper'), isNull);
    expect(row.rows('nothing'), isEmpty);
  });

  test('SMS parts follow the 160/153 and 70/67 limits', () {
    expect(smsParts(''), 0);
    expect(smsParts('a' * 160), 1);
    expect(smsParts('a' * 161), 2);
    expect(smsParts('آ' * 70), 1);
    expect(smsParts('آ' * 71), 2);
  });

  test('template placeholders get readable samples', () {
    expect(sampleText('Order {order_code} is ready'), 'Order [Order Code] is ready');
  });

  test('file sizes are human readable', () {
    expect(fileSize(512), '512 B');
    expect(fileSize(2048), '2.0 KB');
    expect(fileSize(3 * 1024 * 1024), '3.0 MB');
  });

  group('navigation guard', () {
    String? go(SessionState state, String location) => guard(state, Uri.parse(location));
    const signedOut = SessionState.signedOut();

    test('waits on the splash screen while restoring, remembering the target', () {
      expect(go(const SessionState.restoring(), '/orders/list'), '/splash?from=%2Forders%2Flist');
      expect(go(const SessionState.restoring(), '/splash'), isNull);
    });

    test('sends visitors to sign in and back again', () {
      expect(go(signedOut, '/orders'), '/login?from=%2Forders');
      expect(go(signedOut, '/forgot-password'), isNull);
      expect(go(const SessionState.signedIn(superAdmin), '/login?from=%2Forders'), '/orders');
      expect(go(const SessionState.signedIn(superAdmin), '/login'), '/dashboard');
    });

    test('never follows an off-site return address', () {
      expect(go(const SessionState.signedIn(superAdmin), '/login?from=%2F%2Fevil.example'), '/dashboard');
      expect(go(const SessionState.signedIn(superAdmin), '/login?from=https%3A%2F%2Fevil.example'), '/dashboard');
    });

    test('blocks screens the role cannot read', () {
      const state = SessionState.signedIn(viewer);
      expect(go(state, '/orders/list'), isNull);
      expect(go(state, '/security/audit'), '/forbidden');
      expect(go(state, '/help/faqs'), '/forbidden');
      expect(go(state, '/help/read/terms'), isNull);
      expect(go(state, '/profile'), isNull);
      expect(go(state, '/dashboard'), '/orders');
      expect(go(state, '/login'), '/orders');
    });

    test('sidebar entries follow permissions', () {
      expect(
        [
          for (final item in navItems)
            if (item.routeFor(viewer) != null) item.label,
        ],
        ['Orders'],
      );
      expect(homeFor(viewer), '/orders');
      expect(navItems.last.matches('/security/audit'), isTrue);
      expect(permissionFor('/finance/refunds'), 'finance:read');
    });
  });
}
