/// Opens every dashboard screen at desktop, tablet and phone width against a running backend and
/// reports loading errors, exceptions and layout overflows. Skipped without LIVE_API (see harness.dart).
library;

import 'package:admin_dashboard/domain/admin_api.dart';
import 'package:admin_dashboard/domain/entities.dart';
import 'package:admin_dashboard/presentation/view_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

const _staticRoutes = [
  '/dashboard',
  '/customers',
  '/customers/list',
  '/tailors',
  '/tailors/list',
  '/tailors/requests',
  '/riders',
  '/riders/list',
  '/riders/requests',
  '/orders',
  '/orders/list',
  '/orders/cancellations',
  '/orders/issues',
  '/assignments',
  '/assignments/unassigned',
  '/assignments/riders',
  '/assignments/config',
  '/assignments/history',
  '/operations',
  '/operations/pickups',
  '/operations/pickups/list',
  '/operations/deliveries',
  '/operations/deliveries/list',
  '/operations/live',
  '/operations/failed',
  '/deadlines',
  '/deadlines/approaching',
  '/deadlines/at-risk',
  '/deadlines/delayed',
  '/deadlines/urgent',
  '/deadlines/escalations',
  '/deadlines/extensions',
  '/deadlines/workload',
  '/deadlines/alerts',
  '/reports',
  '/reports/orders',
  '/reports/customers',
  '/reports/tailors',
  '/reports/riders',
  '/reports/operations',
  '/reports/financial',
  '/reports/commission',
  '/reports/builder',
  '/reports/run/services',
  '/reports/run/reviews',
  '/finance',
  '/finance/refunds',
  '/finance/commissions',
  '/finance/payments',
  '/ai',
  '/ai/recommendations',
  '/ai/assignment',
  '/ai/risk',
  '/ai/usage',
  '/ai/responses',
  '/ai/failures',
  '/ai/requests',
  '/ai/config',
  '/ai/alerts',
  '/settings',
  '/settings/business',
  '/settings/categories',
  '/settings/services',
  '/settings/options',
  '/settings/pricing',
  '/settings/commission',
  '/settings/payments',
  '/settings/locations',
  '/settings/hours',
  '/settings/app',
  '/notifications',
  '/notifications/templates/customer',
  '/notifications/templates/tailor',
  '/notifications/templates/rider',
  '/notifications/email',
  '/notifications/sms',
  '/notifications/campaigns',
  '/notifications/broadcast',
  '/notifications/deliveries',
  '/notifications/providers',
  '/users',
  '/users/roles',
  '/security',
  '/security/audit',
  '/security/logins',
  '/security/sessions',
  '/security/api-keys',
  '/security/webhooks',
  '/security/backups',
  '/security/health',
  '/security/policy',
  '/support',
  '/help',
  '/help/faqs',
  '/help/pages',
  '/help/read/terms',
  '/help/read/privacy',
  '/profile',
  '/profile/security',
  '/profile/notifications',
  '/profile/language',
  '/profile/appearance',
  '/inbox',
  '/search',
  '/search?q=SL',
  '/activity',
];

const _profileTabs = {
  'customers': ['overview', 'orders', 'measurements', 'activity', 'reviews', 'support'],
  'tailors': ['overview', 'documents', 'services', 'portfolio', 'orders', 'performance', 'earnings'],
  'riders': ['overview', 'documents', 'deliveries', 'performance', 'earnings'],
};

/// Buttons whose dialog must open cleanly.
const _dialogButtons = [
  'Add Customer',
  'Add Tailor',
  'Add Rider',
  'Add New Admin',
  'Create Role',
  'Add Category',
  'Add Service',
  'Add Option',
  'Add Location',
  'Add Holiday',
  'Add Template',
  'Add Alert Rule',
  'Add FAQ',
  'Add Page',
  'Add Webhook',
  'Generate Key',
  'Report an Issue',
  'Edit Profile',
];

void main() {
  final binding = initLiveBinding();

  // Tall surfaces so every section of a scrolling page is built and checked.
  for (final width in [1440.0, 820.0, 390.0]) {
    testWidgets(
      'every screen loads at ${width.toInt()} px',
      (tester) => LiveApp.run(tester, binding, Size(width, 3000), (app) async {
        final repository = app.container.read(adminRepositoryProvider);
        final routes = [..._staticRoutes];
        Future<void> detail(Query query, List<String> Function(String id) build) async {
          final found = (await repository.page(query)).items;
          if (found.isEmpty) {
            debugPrint('no data for ${query.path}, detail screen not opened');
            return;
          }
          routes.addAll(build('${found.first['id']}'));
        }

        for (final entry in _profileTabs.entries) {
          await detail(
            Queries.people(entry.key),
            (id) => [for (final tab in entry.value) '/${entry.key}/$id?tab=$tab'],
          );
        }
        await detail(Queries.orders(), (id) => ['/orders/$id', '/assignments/orders/$id', '/deadlines/orders/$id']);
        await detail(Queries.tasks(), (id) => ['/operations/tasks/$id']);
        await detail(Queries.tickets(), (id) => ['/support/$id']);

        for (final route in routes) {
          await app.open(route);
          for (final label in _dialogButtons) {
            final button = find.text(label);
            if (button.evaluate().isEmpty) continue;
            app.current = '$route → $label';
            await app.tap(button.first);
            final cancel = find.widgetWithText(OutlinedButton, 'Cancel');
            if (cancel.evaluate().isEmpty) {
              app.problems.add('${app.current}: no dialog opened');
            } else {
              await app.tap(cancel.last);
            }
            app.current = route;
          }
        }
        debugPrint('checked ${routes.length} screens at ${width.toInt()} px');
      }),
      skip: liveApi.isEmpty,
      timeout: const Timeout(Duration(minutes: 8)),
    );
  }
}
