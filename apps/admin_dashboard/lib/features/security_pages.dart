/// Admin users and roles (008–010) and security, audit and system administration (121–130).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

import '../domain/admin_api.dart';
import '../presentation/view_models.dart';
import '../presentation/widgets/charts.dart';
import '../presentation/widgets/common.dart';
import '../presentation/widgets/form_dialog.dart';
import '../presentation/widgets/resource_table.dart';
import 'order_pages.dart';

const userTabs = [('Admin Users', '/users'), ('Roles & Permissions', '/users/roles')];

const securityTabs = [
  ('Overview', '/security'),
  ('Audit Logs', '/security/audit'),
  ('Login History', '/security/logins'),
  ('Sessions', '/security/sessions'),
  ('API Keys', '/security/api-keys'),
  ('Webhooks', '/security/webhooks'),
  ('Backups', '/security/backups'),
  ('System Health', '/security/health'),
  ('Access Control', '/security/policy'),
];

const _auditModules = {
  'authentication': 'Authentication',
  'security': 'Security',
  'users': 'Users',
  'customers': 'Customers',
  'tailors': 'Tailors',
  'riders': 'Riders',
  'orders': 'Orders',
  'assignments': 'Assignments',
  'operations': 'Operations',
  'deadlines': 'Deadlines',
  'finance': 'Finance',
  'catalog': 'Catalog',
  'settings': 'Settings',
  'notifications': 'Notifications',
  'support': 'Support',
  'ai': 'AI',
};

/// Shows a secret that the server returns exactly once.
Future<void> showSecret(BuildContext context, String title, String secret) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (context) => AlertDialog(
    title: Text(title),
    content: SizedBox(
      width: 480,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Copy it now. It cannot be shown again.'),
          const SizedBox(height: SlSpace.sm),
          SelectableText(secret, style: const TextStyle(fontFamily: 'monospace')),
        ],
      ),
    ),
    actions: [
      TextButton.icon(
        icon: const SlGlyph(Icons.copy),
        label: const Text('Copy'),
        onPressed: () => Clipboard.setData(ClipboardData(text: secret)),
      ),
      FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
    ],
  ),
);

/// 008.
class AdminUsersPage extends StatelessWidget {
  const AdminUsersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageBody(
      title: 'Admin Users',
      subtitle: 'People who can sign in to this dashboard',
      tabs: const ModuleTabs(userTabs),
      children: [
        QueryView(
          Queries.roles(),
          builder: (context, data) {
            final roles = {for (final r in asRows(data)) '${r['id']}': '${r['name']}'};
            List<Field> fields(Row$? row) => [
              Field('full_name', 'Full name', initial: row?['full_name']),
              Field('email', 'Email', type: FieldType.email, initial: row?['email']),
              Field('phone', 'Phone', initial: row?['phone'], required: false),
              Field('role_ids', 'Roles', type: FieldType.multi, options: roles, initial: _roleIds(row, roles)),
              if (row == null) ...const [
                Field(
                  'password',
                  'Temporary password',
                  type: FieldType.password,
                  required: false,
                  help: 'Leave blank to let the server email a sign-in password.',
                ),
                Field('send_email', 'Email the invitation', type: FieldType.toggle, initial: true),
              ],
            ];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    icon: const SlGlyph(Icons.person_add_alt),
                    label: const Text('Add New Admin'),
                    onPressed: () => showFormDialog(
                      context,
                      title: 'Add New Admin',
                      fields: fields(null),
                      submit: Commands.createAdmin,
                    ),
                  ),
                ),
                const SizedBox(height: SlSpace.sm),
                ResourceTable(
                  id: 'admins',
                  query: Queries.adminUsers(),
                  searchHint: 'Search by name or email…',
                  filters: [
                    const FilterOption('status', 'Status', {
                      'active': 'Active',
                      'suspended': 'Suspended',
                      'deactivated': 'Deactivated',
                    }),
                    FilterOption('role_id', 'Role', roles),
                  ],
                  columns: [
                    Col.person('Name', 'full_name', subtitle: 'email', sort: 'name'),
                    Col('Role', (r) => Text((r['roles'] as List).join(', '))),
                    Col.text('Phone', 'phone'),
                    Col.badge('Status', 'status'),
                    Col('2FA', (r) => Text(SlFormat.title(r['two_factor_method']))),
                    Col.time('Created', 'created_at', sort: 'created_at'),
                  ],
                  actions: [
                    RowAction(
                      'Edit',
                      Icons.edit_outlined,
                      (context, ref, row) => showFormDialog(
                        context,
                        title: 'Edit Admin',
                        fields: fields(row),
                        submit: (b) => Commands.editAdmin('${row['id']}', b),
                      ),
                    ),
                    RowAction(
                      'Suspend',
                      Icons.block,
                      (context, ref, row) => showFormDialog(
                        context,
                        title: 'Suspend ${row['full_name']}',
                        fields: const [Field('reason', 'Reason')],
                        action: 'Suspend',
                        submit: (b) => Commands.adminStatus('${row['id']}', 'suspended', '${b['reason']}'),
                      ),
                      visible: (r) => r['status'] == 'active',
                    ),
                    RowAction(
                      'Activate',
                      Icons.check_circle_outline,
                      (context, ref, row) async => perform(
                        context,
                        ref,
                        Commands.adminStatus('${row['id']}', 'active', null),
                        success: 'Activated.',
                      ),
                      visible: (r) => r['status'] != 'active',
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  /// The user payload lists role names; the form needs ids.
  static List<String> _roleIds(Row$? row, Map<String, String> roles) {
    final names = (row?['roles'] as List? ?? const []).toSet();
    return [
      for (final e in roles.entries)
        if (names.contains(e.value)) e.key,
    ];
  }
}

/// 009 and 010 (also 125).
class RolesPage extends ConsumerStatefulWidget {
  const RolesPage({super.key});

  @override
  ConsumerState<RolesPage> createState() => _RolesPageState();
}

class _RolesPageState extends ConsumerState<RolesPage> {
  String? _selected;

  /// Unsaved permission set of the selected role.
  Set<String>? _draft;

  void _select(String? id) => setState(() {
    _selected = id;
    _draft = null;
  });

  @override
  Widget build(BuildContext context) {
    return PageBody(
      title: 'Roles & Permissions',
      subtitle: 'Choose what each role can view and change',
      tabs: const ModuleTabs(userTabs),
      actions: [
        FilledButton.icon(
          icon: const SlGlyph(Icons.add),
          label: const Text('Create Role'),
          onPressed: () => showFormDialog(
            context,
            title: 'Create Role',
            message: 'Permissions are chosen after the role is created.',
            fields: const [Field('name', 'Role name'), Field('description', 'Description', required: false)],
            submit: (b) => Commands.create('/admin/roles', {
              'name': b['name'],
              'description': b['description'] ?? '',
              'permissions': const <String>[],
            }),
          ),
        ),
      ],
      children: [
        QueryView(
          Queries.roles(),
          builder: (context, roleData) => QueryView(
            Queries.permissions(),
            builder: (context, permissionData) {
              final roles = asRows(roleData);
              if (roles.isEmpty) return const SlMessageState(title: 'No roles');
              final role = roles.firstWhere((r) => r['id'] == _selected, orElse: () => roles.first);
              final saved = {...(role['permissions'] as List).cast<String>()};
              final current = _draft ?? saved;
              final locked = role['is_system'] == true && role['name'] == 'Super Admin';
              return SlGrid(
                minWidth: 380,
                children: [
                  SlSection(
                    title: 'Roles',
                    child: Column(
                      children: [
                        for (final r in roles)
                          ListTile(
                            selected: r['id'] == role['id'],
                            selectedTileColor: SlColors.blush,
                            title: Text('${r['name']}'),
                            subtitle: Text('${r['description']} · ${r['user_count']} user(s)'),
                            trailing: r['is_system'] == true
                                ? const SlGlyph(Icons.lock_outline, size: 18)
                                : IconButton(
                                    tooltip: 'Delete role',
                                    icon: const SlGlyph(Icons.delete_outline),
                                    onPressed: () async {
                                      final ok = await confirm(
                                        context,
                                        title: 'Delete role?',
                                        message: '"${r['name']}" will be removed.',
                                        action: 'Delete',
                                        destructive: true,
                                      );
                                      if (ok && context.mounted) {
                                        await perform(
                                          context,
                                          ref,
                                          Commands.remove('/admin/roles', '${r['id']}'),
                                          success: 'Role deleted.',
                                        );
                                        _select(null);
                                      }
                                    },
                                  ),
                            onTap: () => _select('${r['id']}'),
                          ),
                      ],
                    ),
                  ),
                  SlSection(
                    title: 'Permissions · ${role['name']}',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (locked) const Text('Super Admin always has every permission.'),
                        for (final module in asRows(permissionData))
                          Row(
                            children: [
                              Expanded(child: Text('${module['label']}')),
                              for (final code in (module['codes'] as List).cast<String>())
                                Padding(
                                  padding: const EdgeInsets.only(left: SlSpace.xs),
                                  child: FilterChip(
                                    label: Text(code.endsWith(':read') ? 'View' : 'Manage'),
                                    selected: locked || current.contains(code),
                                    onSelected: locked
                                        ? null
                                        : (on) => setState(() {
                                            _selected = '${role['id']}';
                                            final next = {...current};
                                            on ? next.add(code) : next.remove(code);
                                            _draft = next;
                                          }),
                                  ),
                                ),
                            ],
                          ),
                        const SizedBox(height: SlSpace.sm),
                        if (!locked)
                          FilledButton(
                            onPressed: _draft == null
                                ? null
                                : () async {
                                    final (ok, _) = await perform(
                                      context,
                                      ref,
                                      Commands.replace('/admin/roles', '${role['id']}', {
                                        'name': role['name'],
                                        'description': role['description'],
                                        'permissions': current.toList()..sort(),
                                      }),
                                      success: 'Permissions saved.',
                                    );
                                    if (ok && mounted) setState(() => _draft = null);
                                  },
                            child: const Text('Save Permissions'),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

/// 121.
class SecurityDashboardPage extends StatelessWidget {
  const SecurityDashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PeriodPage(
      title: 'System Administration Dashboard',
      subtitle: 'Admin activity, sign-ins and account security',
      tabs: const ModuleTabs(securityTabs),
      build: (context, days) => [
        QueryView(
          Queries.securityOverview(days),
          builder: (context, data) {
            final d = asMap(data);
            return Column(
              children: [
                SlGrid(
                  children: [
                    SlStatCard(label: 'Admin Users', value: value$(d, 'admin_users'), icon: Icons.admin_panel_settings),
                    SlStatCard(label: 'Activities', value: value$(d, 'activities'), icon: Icons.history),
                    SlStatCard(
                      label: 'Successful logins',
                      value: value$(d, 'logins'),
                      icon: Icons.login,
                      color: SlColors.success,
                    ),
                    SlStatCard(
                      label: 'Failed logins',
                      value: value$(d, 'failed_logins'),
                      icon: Icons.gpp_bad_outlined,
                      color: SlColors.error,
                    ),
                    SlStatCard(label: 'Locked accounts', value: value$(d, 'locked_accounts'), icon: Icons.lock_clock),
                    SlStatCard(label: 'Suspended', value: value$(d, 'suspended_accounts'), icon: Icons.person_off),
                  ],
                ),
                const SizedBox(height: SlSpace.md),
                SlGrid(
                  minWidth: 380,
                  children: [
                    SlSection(
                      title: 'Login Attempts',
                      child: TrendChart(
                        rows: asRows(d['trend']),
                        series: const {'Attempts': 'attempts', 'Failed': 'failed'},
                      ),
                    ),
                    SlSection(
                      title: 'Suspicious sign-in activity',
                      child: d.rows('suspicious').isEmpty
                          ? const SlMessageState(title: 'Nothing suspicious', icon: Icons.verified_user_outlined)
                          : Column(
                              children: [
                                for (final s in d.rows('suspicious'))
                                  SlInfoRow(
                                    '${s['identifier']}',
                                    '${s['failures']} failures · ${SlFormat.dateTime(s['last_at'])}',
                                  ),
                              ],
                            ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// 122.
class AuditLogsPage extends StatelessWidget {
  const AuditLogsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageBody(
      title: 'Audit Logs',
      subtitle: 'Who changed what, and when',
      tabs: const ModuleTabs(securityTabs),
      children: [
        ResourceTable(
          id: 'audit',
          query: Queries.auditLogs(),
          searchHint: 'Search user, action or IP…',
          filters: const [FilterOption('module', 'Module', _auditModules)],
          emptyTitle: 'No activity recorded yet',
          columns: [
            Col.time('Time', 'created_at', sort: 'created_at'),
            Col.text('User', 'actor_name'),
            Col.titled('Action', 'action'),
            Col.titled('Module', 'module'),
            Col.text('Details', 'summary'),
            Col.text('IP Address', 'ip_address'),
          ],
          onTap: (context, row) => showDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text('${row['summary']}'),
              content: SizedBox(
                width: 520,
                child: SingleChildScrollView(
                  child: SelectionArea(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final key in const ['actor_name', 'action', 'module', 'entity_type', 'entity_id'])
                          SlInfoRow(SlFormat.title(key), row.text(key)),
                        for (final e in asMap(row['changes']).entries) SlInfoRow(e.key, '${e.value}'),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
            ),
          ),
        ),
      ],
    );
  }
}

/// 123.
class LoginHistoryPage extends StatelessWidget {
  const LoginHistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageBody(
      title: 'Login History',
      tabs: const ModuleTabs(securityTabs),
      children: [
        ResourceTable(
          id: 'logins',
          query: Queries.logins(),
          searchHint: 'Search by email or phone…',
          tabs: const [
            ('All', {}),
            ('Successful', {'success': 'true'}),
            ('Failed', {'success': 'false'}),
          ],
          filters: const [
            FilterOption('account_type', 'Account type (default Admin)', {
              'customer': 'Customer',
              'tailor': 'Tailor',
              'rider': 'Rider',
              'admin': 'Admin',
            }),
          ],
          columns: [
            Col.text('Account', 'identifier'),
            Col.titled('Type', 'account_type'),
            Col('Result', (r) => SlStatusBadge(r['success'] == true ? 'success' : 'failed')),
            Col.titled('Reason', 'reason'),
            Col.text('IP Address', 'ip_address'),
            Col(
              'Device',
              (r) =>
                  SizedBox(width: 220, child: Text(r.text('user_agent'), overflow: TextOverflow.ellipsis, maxLines: 2)),
            ),
            Col.time('Time', 'created_at'),
          ],
        ),
      ],
    );
  }
}

/// 124.
class SessionsPage extends StatelessWidget {
  const SessionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageBody(
      title: 'Active Session Management',
      tabs: const ModuleTabs(securityTabs),
      children: [
        ResourceTable(
          id: 'sessions',
          query: Queries.sessions(),
          searchHint: 'Search user or device…',
          columns: [
            Col.text('User', 'user_name'),
            Col.text('Device', 'device_name'),
            Col.text('Platform', 'platform'),
            Col.text('IP Address', 'ip_address'),
            Col.time('Last active', 'last_used_at'),
            Col.time('Signed in', 'created_at'),
            Col(
              'Current',
              (r) => r['current'] == true ? const SlStatusBadge('active', label: 'This session') : const Text('—'),
            ),
          ],
          actions: [
            RowAction('End session', Icons.logout, (context, ref, row) async {
              final ok = await confirm(
                context,
                title: 'Terminate session?',
                message: '${row['user_name']} will have to sign in again on that device.',
                action: 'Terminate',
                destructive: true,
              );
              if (ok && context.mounted) {
                await perform(context, ref, Commands.endSession('${row['id']}'), success: 'Session ended.');
              }
            }, visible: (r) => r['current'] != true),
          ],
        ),
      ],
    );
  }
}

/// 126.
class ApiKeysPage extends ConsumerWidget {
  const ApiKeysPage({super.key});

  static const _scopes = {
    'orders:read': 'Read orders',
    'catalog:read': 'Read catalogue',
    'reports:read': 'Read reports',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PageBody(
      title: 'API Key Management',
      subtitle: 'Read-only keys for partner integrations. Only a hash of each key is stored.',
      tabs: const ModuleTabs(securityTabs),
      actions: [
        FilledButton.icon(
          icon: const SlGlyph(Icons.vpn_key_outlined),
          label: const Text('Generate Key'),
          onPressed: () async {
            final data = await showFormDialog(
              context,
              title: 'Generate API key',
              fields: const [
                Field('name', 'Name'),
                Field('scopes', 'Scopes', type: FieldType.multi, options: _scopes),
              ],
              action: 'Generate',
              submit: (b) => Commands.create('/admin/api-keys', b),
            );
            if (data is Map && context.mounted) await showSecret(context, 'New API key', '${data['key']}');
          },
        ),
      ],
      children: [
        ResourceTable(
          id: 'api-keys',
          query: Queries.apiKeys(),
          emptyTitle: 'No API keys',
          columns: [
            Col.text('Name', 'name'),
            Col('Key', (r) => Text('${r['prefix']}…')),
            Col('Scopes', (r) => Text((r['scopes'] as List).join(', '))),
            Col('Status', (r) => SlStatusBadge(r['is_active'] == true ? 'active' : 'inactive')),
            Col.time('Last used', 'last_used_at'),
            Col.time('Created', 'created_at'),
          ],
          actions: [
            RowAction(
              'Disable',
              Icons.pause,
              (context, ref, row) async =>
                  perform(context, ref, Commands.toggleApiKey('${row['id']}', false), success: 'Disabled.'),
              visible: (r) => r['is_active'] == true,
            ),
            RowAction(
              'Enable',
              Icons.play_arrow,
              (context, ref, row) async =>
                  perform(context, ref, Commands.toggleApiKey('${row['id']}', true), success: 'Enabled.'),
              visible: (r) => r['is_active'] != true,
            ),
            RowAction('Revoke', Icons.delete_outline, (context, ref, row) async {
              final ok = await confirm(
                context,
                title: 'Revoke key?',
                message: 'Integrations using "${row['name']}" will stop working.',
                action: 'Revoke',
                destructive: true,
              );
              if (ok && context.mounted) {
                await perform(
                  context,
                  ref,
                  Commands.remove('/admin/api-keys', '${row['id']}'),
                  success: 'Key revoked.',
                );
              }
            }),
          ],
        ),
      ],
    );
  }
}

/// 127.
class WebhooksPage extends StatelessWidget {
  const WebhooksPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageBody(
      title: 'Webhook & Integration Management',
      subtitle: 'Signed order events sent to your systems',
      tabs: const ModuleTabs(securityTabs),
      children: [
        QueryView(
          Queries.webhookEvents(),
          builder: (context, data) {
            final events = {for (final e in data as List) '$e': SlFormat.title('$e'.replaceAll('.', ' '))};
            List<Field> fields(Row$? row) => [
              Field('name', 'Name', initial: row?['name']),
              Field('url', 'Endpoint URL (https)', initial: row?['url']),
              Field('events', 'Events', type: FieldType.multi, options: events, initial: row?['events']),
              Field('is_active', 'Active', type: FieldType.toggle, initial: row?['is_active'] ?? true),
            ];
            return Consumer(
              builder: (context, ref, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      icon: const SlGlyph(Icons.add_link),
                      label: const Text('Add Webhook'),
                      onPressed: () async {
                        final created = await showFormDialog(
                          context,
                          title: 'Add Webhook',
                          fields: fields(null),
                          submit: (b) => Commands.create('/admin/webhooks', b),
                        );
                        if (created is Map && context.mounted) {
                          await showSecret(context, 'Signing secret', '${created['secret']}');
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: SlSpace.sm),
                  ResourceTable(
                    id: 'webhooks',
                    query: Queries.webhooks(),
                    emptyTitle: 'No webhooks',
                    columns: [
                      Col.text('Name', 'name'),
                      Col.text('URL', 'url'),
                      Col('Events', (r) => Text('${(r['events'] as List).length}')),
                      Col('Status', (r) => SlStatusBadge(r['is_active'] == true ? 'active' : 'inactive')),
                      Col.time('Created', 'created_at'),
                    ],
                    onTap: (context, row) => showDialog<void>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: Text('Deliveries · ${row['name']}'),
                        content: SizedBox(
                          width: 640,
                          height: 420,
                          child: SingleChildScrollView(
                            child: ResourceTable(
                              id: 'webhook-${row['id']}',
                              query: Queries.collection('/admin/webhooks/${row['id']}/deliveries'),
                              emptyTitle: 'Nothing sent yet',
                              columns: [
                                Col.text('Event', 'event'),
                                Col.badge('Status', 'status'),
                                Col.text('HTTP', 'response_code'),
                                Col.text('Attempts', 'attempts'),
                                Col.time('Time', 'created_at'),
                              ],
                            ),
                          ),
                        ),
                        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
                      ),
                    ),
                    actions: [
                      RowAction(
                        'Edit',
                        Icons.edit_outlined,
                        (context, ref, row) => showFormDialog(
                          context,
                          title: 'Edit Webhook',
                          fields: fields(row),
                          submit: (b) => Commands.replace('/admin/webhooks', '${row['id']}', b),
                        ),
                      ),
                      RowAction('Delete', Icons.delete_outline, (context, ref, row) async {
                        final ok = await confirm(
                          context,
                          title: 'Delete webhook?',
                          message: '"${row['name']}" will stop receiving events.',
                          action: 'Delete',
                          destructive: true,
                        );
                        if (ok && context.mounted) {
                          await perform(
                            context,
                            ref,
                            Commands.remove('/admin/webhooks', '${row['id']}'),
                            success: 'Deleted.',
                          );
                        }
                      }),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

/// 128.
class BackupsPage extends ConsumerWidget {
  const BackupsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PageBody(
      title: 'Database Backup & Restore',
      subtitle: 'Restoring is deliberately a server-side step (scripts/restore_backup.py), never a web action',
      tabs: const ModuleTabs(securityTabs),
      actions: [
        FilledButton.icon(
          icon: const SlGlyph(Icons.backup_outlined),
          label: const Text('Create Backup Now'),
          onPressed: ref.watch(actionProvider)
              ? null
              : () async {
                  final (ok, data) = await perform(context, ref, Commands.createBackup);
                  if (!ok || !context.mounted) return;
                  final failed = data is Map && data['status'] == 'failed';
                  showMessage(context, failed ? 'Backup failed: ${data['error']}' : 'Backup created.', error: failed);
                },
        ),
      ],
      children: [
        ResourceTable(
          id: 'backups',
          query: Queries.backups(),
          emptyTitle: 'No backups yet',
          columns: [
            Col.text('File', 'name'),
            Col.titled('Type', 'kind'),
            Col.badge('Status', 'status'),
            Col('Size', (r) => Text(fileSize(r['size_bytes'] as num))),
            Col.time('Created', 'created_at'),
            Col.text('Error', 'error'),
          ],
          actions: [
            RowAction(
              'Download',
              Icons.download,
              (context, ref, row) => exportFile(context, ref, Queries.backupFile('${row['id']}'), '${row['name']}'),
              visible: (r) => r['status'] == 'completed',
            ),
          ],
        ),
      ],
    );
  }
}

String fileSize(num bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
}

/// 129.
class HealthPage extends ConsumerWidget {
  const HealthPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PageBody(
      title: 'System Health Monitoring',
      tabs: const ModuleTabs(securityTabs),
      actions: [
        OutlinedButton.icon(
          icon: const SlGlyph(Icons.refresh),
          label: const Text('Refresh'),
          onPressed: () => ref.invalidate(queryProvider(Queries.health())),
        ),
      ],
      children: [
        QueryView(
          Queries.health(),
          builder: (context, data) {
            final services = asMap(asMap(data)['services']);
            final system = asMap(asMap(data)['system']);
            final uptime = Duration(seconds: system['uptime_seconds'] as int);
            return Column(
              children: [
                SlGrid(
                  children: [
                    SlStatCard(
                      label: 'Server uptime',
                      value: '${uptime.inDays}d ${uptime.inHours % 24}h ${uptime.inMinutes % 60}m',
                      icon: Icons.schedule,
                    ),
                    for (final (key, label) in const [
                      ('cpu_percent', 'CPU'),
                      ('memory_percent', 'Memory'),
                      ('disk_percent', 'Disk'),
                    ])
                      SlStatCard(label: label, value: '${system[key]}%', icon: Icons.memory),
                  ],
                ),
                const SizedBox(height: SlSpace.md),
                SlSection(
                  title: 'Services',
                  child: Column(
                    children: [
                      for (final e in services.entries)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(SlFormat.title(e.key)),
                          subtitle: Text(
                            [
                              if (asMap(e.value)['latency_ms'] != null) '${asMap(e.value)['latency_ms']} ms',
                              if (asMap(e.value)['error'] != null) '${asMap(e.value)['error']}',
                            ].join(' · '),
                          ),
                          trailing: SlStatusBadge(asMap(e.value)['status']),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// 130.
class SecurityPolicyPage extends StatelessWidget {
  const SecurityPolicyPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageBody(
      title: 'Security & Access Control',
      tabs: const ModuleTabs(securityTabs),
      children: [
        QueryView(
          Queries.securityPolicy(),
          builder: (context, data) {
            final p = asMap(data);
            final allowed = (p['ip_allowlist'] as List? ?? const []).map((e) => '$e').toList();
            return Consumer(
              builder: (context, ref, _) => SlGrid(
                minWidth: 360,
                children: [
                  SlSection(
                    title: 'Sign-in policy',
                    trailing: TextButton(
                      child: const Text('Edit'),
                      onPressed: () => showFormDialog(
                        context,
                        title: 'Sign-in policy',
                        fields: [
                          for (final (key, label) in const [
                            ('password_min_length', 'Minimum password length'),
                            ('session_timeout_minutes', 'Session timeout (minutes, 0 = none)'),
                            ('max_failed_logins', 'Failed logins before lock'),
                            ('lockout_minutes', 'Lock duration (minutes)'),
                          ])
                            Field(key, label, type: FieldType.integer, initial: p[key]),
                        ],
                        submit: Commands.savePolicy,
                      ),
                    ),
                    child: Column(
                      children: [
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Require two-factor authentication for admins'),
                          value: p['require_2fa_for_admins'] == true,
                          onChanged: (on) async {
                            final ok =
                                on ||
                                await confirm(
                                  context,
                                  title: 'Turn off the 2FA requirement?',
                                  message: 'Admin accounts will be protected by a password only.',
                                  action: 'Turn off',
                                  destructive: true,
                                );
                            if (ok && context.mounted) {
                              await perform(
                                context,
                                ref,
                                Commands.savePolicy({'require_2fa_for_admins': on}),
                                success: 'Saved.',
                              );
                            }
                          },
                        ),
                        SlInfoRow('Minimum password length', p.text('password_min_length')),
                        SlInfoRow('Session timeout', '${p['session_timeout_minutes']} minutes'),
                        SlInfoRow('Failed logins before lock', p.text('max_failed_logins')),
                        SlInfoRow('Lock duration', '${p['lockout_minutes']} minutes'),
                      ],
                    ),
                  ),
                  SlSection(
                    title: 'IP allow list',
                    trailing: TextButton(
                      child: const Text('Edit'),
                      onPressed: () => showFormDialog(
                        context,
                        title: 'IP allow list',
                        message: 'One address or range per line. Leave empty to allow any address.',
                        fields: [
                          Field(
                            'ips',
                            'Addresses',
                            type: FieldType.multiline,
                            required: false,
                            initial: allowed.join('\n'),
                          ),
                        ],
                        submit: (b) => Commands.savePolicy({
                          'ip_allowlist': '${b['ips'] ?? ''}'
                              .split(RegExp(r'[\n,]'))
                              .map((e) => e.trim())
                              .where((e) => e.isNotEmpty)
                              .toList(),
                        }),
                      ),
                    ),
                    child: allowed.isEmpty
                        ? const Text('Any IP address can reach the admin API.')
                        : Column(children: [for (final ip in allowed) SlInfoRow(ip, 'Allowed')]),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
