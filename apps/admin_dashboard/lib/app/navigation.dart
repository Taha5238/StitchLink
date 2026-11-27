/// Sidebar entries and the permission each part of the dashboard needs.
library;

import 'package:flutter/material.dart';

import '../domain/entities.dart';

class NavItem {
  const NavItem(this.label, this.icon, this.targets, {this.also = const []});

  final String label;
  final IconData icon;

  /// (route, permission); the first one the admin may open is used.
  final List<(String, String)> targets;

  /// Further route prefixes that highlight this entry.
  final List<String> also;

  String? routeFor(SessionUser user) {
    for (final (route, permission) in targets) {
      if (user.can(permission)) return route;
    }
    return null;
  }

  bool matches(String path) =>
      [...targets.map((t) => t.$1), ...also].any((prefix) => path == prefix || path.startsWith('$prefix/'));
}

/// Same order as the approved sidebar.
const navItems = [
  NavItem('Dashboard', Icons.home_outlined, [('/dashboard', 'dashboard:read')]),
  NavItem('Orders', Icons.receipt_long_outlined, [('/orders', 'orders:read')]),
  NavItem('Customers', Icons.groups_outlined, [('/customers', 'customers:read')]),
  NavItem('Tailors', Icons.content_cut, [('/tailors', 'tailors:read')]),
  NavItem('Riders', Icons.two_wheeler, [('/riders', 'riders:read')]),
  NavItem('Assignments', Icons.assignment_ind_outlined, [('/assignments', 'assignments:read')]),
  NavItem('Operations', Icons.local_shipping_outlined, [('/operations', 'operations:read')]),
  NavItem('Deadline & SLA', Icons.timer_outlined, [('/deadlines', 'deadlines:read')]),
  NavItem('Reports', Icons.bar_chart, [('/reports', 'reports:read'), ('/finance', 'finance:read')]),
  NavItem('AI Monitoring', Icons.auto_awesome_outlined, [('/ai', 'ai:read')]),
  NavItem('Notifications', Icons.campaign_outlined, [('/notifications', 'notifications:read')]),
  NavItem('Settings', Icons.settings_outlined, [
    ('/settings', 'settings:read'),
    ('/users', 'users:read'),
    ('/security', 'security:read'),
  ]),
];

const _permissions = {
  'dashboard': 'dashboard:read',
  'search': 'dashboard:read',
  'activity': 'dashboard:read',
  'orders': 'orders:read',
  'customers': 'customers:read',
  'tailors': 'tailors:read',
  'riders': 'riders:read',
  'assignments': 'assignments:read',
  'operations': 'operations:read',
  'deadlines': 'deadlines:read',
  'reports': 'reports:read',
  'finance': 'finance:read',
  'ai': 'ai:read',
  'notifications': 'notifications:read',
  'support': 'support:read',
  'settings': 'settings:read',
  'users': 'users:read',
  'security': 'security:read',
};

/// The permission needed to open [path]; null means any signed-in admin.
String? permissionFor(String path) {
  final segments = Uri.parse(path).pathSegments;
  if (segments.isEmpty) return null;
  if (segments.first == 'help' && segments.length > 1 && segments[1] != 'read') return 'support:read';
  return _permissions[segments.first];
}

/// The first screen the admin is allowed to see.
String homeFor(SessionUser user) {
  for (final item in navItems) {
    final route = item.routeFor(user);
    if (route != null) return route;
  }
  return '/profile';
}
