/// Notifications and communication (111–120).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

import '../domain/admin_api.dart';
import '../presentation/view_models.dart';
import '../presentation/widgets/charts.dart';
import '../presentation/widgets/common.dart';
import '../presentation/widgets/form_dialog.dart';
import '../presentation/widgets/resource_table.dart';
import 'order_pages.dart';
import 'settings_pages.dart';

const _tabs = [
  ('Overview', '/notifications'),
  ('Customer Templates', '/notifications/templates/customer'),
  ('Tailor Templates', '/notifications/templates/tailor'),
  ('Rider Templates', '/notifications/templates/rider'),
  ('Email Preview', '/notifications/email'),
  ('SMS', '/notifications/sms'),
  ('Campaigns', '/notifications/campaigns'),
  ('Broadcast', '/notifications/broadcast'),
  ('Delivery Logs', '/notifications/deliveries'),
  ('Providers', '/notifications/providers'),
];

const notificationChannels = {'in_app': 'In-App', 'push': 'Push', 'email': 'Email', 'sms': 'SMS'};

const _categories = {
  'orders': 'Orders',
  'fittings': 'Fittings',
  'revisions': 'Revisions',
  'pickups': 'Pickups',
  'deliveries': 'Deliveries',
  'reminders': 'Reminders',
  'payments': 'Payments',
  'deadlines': 'Deadlines',
  'assignments': 'Assignments',
  'promotions': 'Promotions',
  'support': 'Support',
  'security': 'Security',
  'general': 'General',
};

const _audiences = {'customer': 'Customers', 'tailor': 'Tailors', 'rider': 'Riders'};

/// Replaces `{name}` placeholders with readable samples for previews.
String sampleText(String template) =>
    template.replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) => '[${SlFormat.title(m[1])}]');

/// Number of SMS parts: 160 characters for one part, 153 per part when split (70 / 67 for Unicode).
int smsParts(String text) {
  if (text.isEmpty) return 0;
  final unicode = text.runes.any((r) => r > 127);
  final single = unicode ? 70 : 160;
  if (text.length <= single) return 1;
  return (text.length / (unicode ? 67 : 153)).ceil();
}

/// 111.
class NotificationDashboardPage extends StatelessWidget {
  const NotificationDashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PeriodPage(
      title: 'Notification Dashboard',
      subtitle: 'Messages sent across every channel',
      tabs: const ModuleTabs(_tabs),
      build: (context, days) => [
        QueryView(
          Queries.notificationDashboard(days),
          builder: (context, data) {
            final d = asMap(data);
            return Column(
              children: [
                SlGrid(
                  children: [
                    SlStatCard(label: 'Total Sent', value: value$(d, 'total_sent'), icon: Icons.send_outlined),
                    SlStatCard(
                      label: 'Delivery Rate',
                      value: d['delivery_rate'] == null ? '—' : '${d['delivery_rate']}%',
                      icon: Icons.mark_email_read_outlined,
                      color: SlColors.success,
                    ),
                    SlStatCard(
                      label: 'Failed',
                      value: '${asMap(d['statuses'])['failed'] ?? 0}',
                      icon: Icons.error_outline,
                      color: SlColors.error,
                    ),
                    SlStatCard(
                      label: 'Active Templates',
                      value: value$(d, 'active_templates'),
                      icon: Icons.description_outlined,
                    ),
                    SlStatCard(label: 'Campaigns', value: value$(d, 'campaigns'), icon: Icons.campaign_outlined),
                  ],
                ),
                const SizedBox(height: SlSpace.md),
                SlGrid(
                  minWidth: 360,
                  children: [
                    SlSection(
                      title: 'By Channel',
                      child: DonutChart({
                        for (final e in asMap(d['by_channel']).entries) notificationChannels[e.key] ?? e.key: e.value,
                      }, caption: 'Messages'),
                    ),
                    SlSection(
                      title: 'Top Events',
                      child: d.rows('top_events').isEmpty
                          ? const Text('No notifications in this period.')
                          : Column(
                              children: [
                                for (final e in d.rows('top_events'))
                                  SlInfoRow(SlFormat.title('${e['code']}'.replaceAll('.', ' ')), '${e['count']}'),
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

/// 112–114.
class TemplatesPage extends StatelessWidget {
  const TemplatesPage(this.audience, {super.key});

  /// customer | tailor | rider
  final String audience;

  @override
  Widget build(BuildContext context) {
    return PageBody(
      title: '${SlFormat.title(audience)} Notification Templates',
      subtitle: 'Words in {braces} are replaced with real values when sent',
      tabs: const ModuleTabs(_tabs),
      children: [
        CrudSection(
          key: ValueKey(audience),
          id: 'templates-$audience',
          path: '/admin/notifications/templates',
          noun: 'Template',
          params: {'filter_field': 'audience', 'filter_value': audience},
          columns: [
            Col.text('Template', 'name'),
            Col.text('Event', 'code'),
            Col.titled('Category', 'category'),
            Col('Channels', (r) => Text((r['channels'] as List).map((c) => notificationChannels[c] ?? c).join(', '))),
            Col('Status', (r) => SlStatusBadge(r['is_active'] == true ? 'active' : 'inactive')),
          ],
          fields: (row) => [
            Field('name', 'Template name', initial: row?['name']),
            Field('code', 'Event code (e.g. order.accepted)', initial: row?['code']),
            Field('category', 'Category', type: FieldType.select, options: _categories, initial: row?['category']),
            Field(
              'channels',
              'Channels',
              type: FieldType.multi,
              options: notificationChannels,
              initial: row?['channels'] ?? const ['in_app'],
            ),
            Field('title_template', 'Title', initial: row?['title_template']),
            Field('body_template', 'Message', type: FieldType.multiline, initial: row?['body_template']),
            Field('is_active', 'Active', type: FieldType.toggle, initial: row?['is_active'] ?? true),
          ],
          transform: (body, _) => {...body, 'audience': audience},
        ),
      ],
    );
  }
}

/// 115 and 116: previews built from the real templates.
class TemplatePreviewPage extends ConsumerStatefulWidget {
  const TemplatePreviewPage({super.key, required this.sms});

  final bool sms;

  @override
  ConsumerState<TemplatePreviewPage> createState() => _TemplatePreviewPageState();
}

class _TemplatePreviewPageState extends ConsumerState<TemplatePreviewPage> {
  String? _id;
  String? _draft;

  @override
  Widget build(BuildContext context) {
    final channel = widget.sms ? 'sms' : 'email';
    return PageBody(
      title: widget.sms ? 'SMS Template Editor' : 'Email Template Preview',
      tabs: const ModuleTabs(_tabs),
      children: [
        QueryView(
          Queries.collection('/admin/notifications/templates', {'page_size': 100}),
          builder: (context, data) {
            final rows = asRows(data).where((r) => (r['channels'] as List).contains(channel)).toList();
            if (rows.isEmpty) {
              return SlMessageState(
                title: 'No template uses ${notificationChannels[channel]} yet',
                message: 'Enable the channel on a template first.',
                actionLabel: 'Open templates',
                onAction: () => context.go('/notifications/templates/customer'),
              );
            }
            final selected = rows.firstWhere((r) => r['id'] == _id, orElse: () => rows.first);
            final body = _draft ?? '${selected['body_template']}';
            final preview = sampleText(body);
            return SlGrid(
              minWidth: 360,
              children: [
                SlSection(
                  title: 'Template',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: '${selected['id']}',
                        items: [
                          for (final r in rows)
                            DropdownMenuItem(
                              value: '${r['id']}',
                              child: Text('${r['name']} (${r['audience']})', overflow: TextOverflow.ellipsis),
                            ),
                        ],
                        onChanged: (v) => setState(() {
                          _id = v;
                          _draft = null;
                        }),
                      ),
                      const SizedBox(height: SlSpace.sm),
                      TextFormField(
                        key: ValueKey(selected['id']),
                        initialValue: '${selected['body_template']}',
                        maxLines: 6,
                        maxLength: 1000,
                        decoration: const InputDecoration(labelText: 'Message'),
                        onChanged: (v) => setState(() => _draft = v),
                      ),
                      if (widget.sms)
                        Text('${preview.length} characters · ${smsParts(preview)} SMS part(s) in this preview'),
                      const SizedBox(height: SlSpace.sm),
                      FilledButton(
                        onPressed: _draft == null || _draft!.trim().isEmpty
                            ? null
                            : () async {
                                final (ok, _) = await perform(
                                  context,
                                  ref,
                                  Commands.replace('/admin/notifications/templates', '${selected['id']}', {
                                    for (final k in const [
                                      'code',
                                      'audience',
                                      'name',
                                      'category',
                                      'channels',
                                      'title_template',
                                      'is_active',
                                    ])
                                      k: selected[k],
                                    'body_template': _draft,
                                  }),
                                  success: 'Template saved.',
                                );
                                if (ok && mounted) setState(() => _draft = null);
                              },
                        child: const Text('Save Template'),
                      ),
                    ],
                  ),
                ),
                SlSection(
                  title: 'Preview',
                  child: Card(
                    color: SlColors.ivory,
                    child: Padding(
                      padding: const EdgeInsets.all(SlSpace.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (!widget.sms) ...[
                            const SlLogo(height: 28),
                            const Divider(),
                            Text(
                              sampleText('${selected['title_template']}'),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: SlSpace.sm),
                          ],
                          Text(preview),
                        ],
                      ),
                    ),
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

/// 117 and 118: campaigns list; `broadcast` opens straight to every audience.
class CampaignsPage extends StatelessWidget {
  const CampaignsPage({super.key});

  @override
  Widget build(BuildContext context) {
    bool open(Row$ r) => r['status'] == 'draft' || r['status'] == 'scheduled';
    return PageBody(
      title: 'Push Notification Campaigns',
      tabs: const ModuleTabs(_tabs),
      actions: [
        FilledButton.icon(
          icon: const SlGlyph(Icons.add),
          label: const Text('Create Campaign'),
          onPressed: () => context.go('/notifications/broadcast'),
        ),
      ],
      children: [
        ResourceTable(
          id: 'campaigns',
          query: Queries.campaigns(),
          searchHint: 'Search campaigns…',
          tabs: const [
            ('All', {}),
            ('Draft', {'status': 'draft'}),
            ('Scheduled', {'status': 'scheduled'}),
            ('Sent', {'status': 'sent'}),
          ],
          emptyTitle: 'No campaigns yet',
          columns: [
            Col.text('Campaign', 'name'),
            Col.text('Title', 'title'),
            Col('Audience', (r) => Text((r['audiences'] as List).map((a) => _audiences[a] ?? a).join(', '))),
            Col('Channels', (r) => Text((r['channels'] as List).map((c) => notificationChannels[c] ?? c).join(', '))),
            Col.badge('Status', 'status'),
            Col.text('Recipients', 'recipient_count'),
            Col.time('Scheduled', 'scheduled_at'),
            Col.time('Sent', 'sent_at'),
          ],
          actions: [
            for (final (action, label, icon) in const [
              ('send', 'Send now', Icons.send),
              ('cancel', 'Cancel campaign', Icons.close),
            ])
              RowAction(label, icon, (context, ref, row) async {
                final ok = await confirm(
                  context,
                  title: '$label?',
                  message: '"${row['name']}"',
                  action: label,
                  destructive: action == 'cancel',
                );
                if (ok && context.mounted) {
                  await perform(context, ref, Commands.campaignAction('${row['id']}', action), success: 'Done.');
                }
              }, visible: open),
          ],
        ),
      ],
    );
  }
}

class BroadcastPage extends ConsumerStatefulWidget {
  const BroadcastPage({super.key});

  @override
  ConsumerState<BroadcastPage> createState() => _BroadcastPageState();
}

class _BroadcastPageState extends ConsumerState<BroadcastPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _when = TextEditingController();
  final _selectedAudiences = <String>{'customer'};
  final _selectedChannels = <String>{'in_app'};
  bool _schedule = false;

  @override
  void dispose() {
    for (final c in [_name, _title, _body, _when]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_selectedAudiences.isEmpty || _selectedChannels.isEmpty) {
      showMessage(context, 'Choose at least one audience and one channel.', error: true);
      return;
    }
    final at = _schedule ? DateTime.parse(_when.text.trim().replaceFirst(' ', 'T')).toUtc() : null;
    final ok = await confirm(
      context,
      title: _schedule ? 'Schedule campaign?' : 'Send broadcast now?',
      message: '"${_title.text}" will go to ${_selectedAudiences.map((a) => _audiences[a]).join(', ')}.',
      action: _schedule ? 'Schedule' : 'Send Now',
    );
    if (!ok || !mounted) return;
    final (sent, _) = await perform(
      context,
      ref,
      Commands.createCampaign({
        'name': _name.text.trim(),
        'title': _title.text.trim(),
        'body': _body.text.trim(),
        'audiences': [..._selectedAudiences],
        'channels': [..._selectedChannels],
        'scheduled_at': at?.toIso8601String(),
        'send_now': !_schedule,
      }),
      success: _schedule ? 'Campaign scheduled.' : 'Broadcast sent.',
    );
    if (sent && mounted) context.go('/notifications/campaigns');
  }

  Widget _chips(Map<String, String> options, Set<String> selected) => Wrap(
    spacing: SlSpace.xs,
    runSpacing: SlSpace.xs,
    children: [
      for (final e in options.entries)
        FilterChip(
          label: Text(e.value),
          selected: selected.contains(e.key),
          onSelected: (on) => setState(() => on ? selected.add(e.key) : selected.remove(e.key)),
        ),
    ],
  );

  String? _required(String? v) => (v ?? '').trim().length < 2 ? 'Required' : null;

  @override
  Widget build(BuildContext context) {
    return PageBody(
      title: 'Broadcast Message Management',
      subtitle: 'Compose, choose the audience, then send now or schedule',
      tabs: const ModuleTabs(_tabs),
      children: [
        Form(
          key: _form,
          child: SlGrid(
            minWidth: 360,
            children: [
              SlSection(
                title: '1. Compose',
                child: Column(
                  children: [
                    TextFormField(
                      controller: _name,
                      decoration: const InputDecoration(labelText: 'Campaign name *'),
                      validator: _required,
                    ),
                    const SizedBox(height: SlSpace.sm),
                    TextFormField(
                      controller: _title,
                      maxLength: 150,
                      decoration: const InputDecoration(labelText: 'Title *'),
                      validator: _required,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: SlSpace.sm),
                    TextFormField(
                      controller: _body,
                      maxLength: 1000,
                      maxLines: 4,
                      decoration: const InputDecoration(labelText: 'Message *'),
                      validator: _required,
                      onChanged: (_) => setState(() {}),
                    ),
                  ],
                ),
              ),
              SlSection(
                title: '2. Audience & channels',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _chips(_audiences, _selectedAudiences),
                    if (_selectedAudiences.isNotEmpty)
                      QueryView(
                        Queries.audienceSize((_selectedAudiences.toList()..sort()).join(',')),
                        skeletonRows: 1,
                        builder: (_, data) => Text('${asMap(data)['recipients']} recipients'),
                      ),
                    const Divider(),
                    _chips(notificationChannels, _selectedChannels),
                  ],
                ),
              ),
              SlSection(
                title: '3. Schedule & review',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Schedule for later'),
                      value: _schedule,
                      onChanged: (v) => setState(() => _schedule = v),
                    ),
                    if (_schedule)
                      TextFormField(
                        controller: _when,
                        decoration: const InputDecoration(labelText: 'Send at (YYYY-MM-DD HH:MM) *'),
                        validator: (v) {
                          final at = DateTime.tryParse((v ?? '').trim().replaceFirst(' ', 'T'));
                          if (at == null) return 'Use YYYY-MM-DD HH:MM';
                          return at.isAfter(DateTime.now()) ? null : 'Choose a future time';
                        },
                      ),
                    const SizedBox(height: SlSpace.sm),
                    ListTile(
                      leading: const SlMark(),
                      title: Text(_title.text.isEmpty ? 'Title preview' : _title.text),
                      subtitle: Text(_body.text.isEmpty ? 'Message preview' : _body.text),
                    ),
                    const SizedBox(height: SlSpace.sm),
                    FilledButton.icon(
                      onPressed: ref.watch(actionProvider) ? null : _submit,
                      icon: SlGlyph(_schedule ? Icons.schedule_send : Icons.send),
                      label: Text(_schedule ? 'Schedule Campaign' : 'Send Broadcast'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 119.
class DeliveryLogsPage extends StatelessWidget {
  const DeliveryLogsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageBody(
      title: 'Notification Delivery Logs',
      subtitle: 'Email, SMS and push delivery status. Destinations are masked.',
      tabs: const ModuleTabs(_tabs),
      children: [
        ResourceTable(
          id: 'deliveries',
          query: Queries.deliveries(),
          searchHint: 'Search by subject…',
          filters: const [
            FilterOption('channel', 'Channel', {'push': 'Push', 'email': 'Email', 'sms': 'SMS'}),
            FilterOption('status', 'Status', {'pending': 'Pending', 'sent': 'Sent', 'failed': 'Failed'}),
          ],
          emptyTitle: 'No deliveries yet',
          columns: [
            Col.text('Recipient', 'user_name'),
            Col.titled('Type', 'audience'),
            Col('Channel', (r) => Text(notificationChannels[r['channel']] ?? '${r['channel']}')),
            Col.text('Destination', 'destination'),
            Col.text('Subject', 'subject'),
            Col.badge('Status', 'status'),
            Col.text('Attempts', 'attempts'),
            Col.text('Error', 'error'),
            Col.time('Created', 'created_at'),
          ],
          actions: [
            RowAction(
              'Retry',
              Icons.refresh,
              (context, ref, row) async =>
                  perform(context, ref, Commands.retryDelivery('${row['id']}'), success: 'Queued again.'),
              visible: (r) => r['status'] == 'failed',
            ),
          ],
        ),
      ],
    );
  }
}

/// 120.
class ProvidersPage extends StatelessWidget {
  const ProvidersPage({super.key});

  @override
  Widget build(BuildContext context) {
    Widget test(String channel, String label, String destination) => Builder(
      builder: (context) => OutlinedButton.icon(
        icon: const SlGlyph(Icons.send_outlined),
        label: Text('Send test $label'),
        onPressed: () => showFormDialog(
          context,
          title: 'Send test $label',
          message: 'Credentials are configured on the server; this checks that delivery works.',
          fields: [
            Field('destination', destination, type: channel == 'email' ? FieldType.email : FieldType.text),
            const Field('message', 'Message', initial: 'This is a test message from StitchLink.'),
          ],
          action: 'Send',
          submit: (b) => Commands.testMessage(channel, '${b['destination']}', '${b['message']}'),
        ),
      ),
    );
    return PageBody(
      title: 'Provider & Integration Settings',
      subtitle: 'Provider keys are server environment settings and are never shown here',
      tabs: const ModuleTabs(_tabs),
      children: [
        const SettingsCard(
          section: 'providers',
          title: 'Channels',
          fields: [
            ('email_enabled', 'Send email', FieldType.toggle),
            ('sms_enabled', 'Send SMS', FieldType.toggle),
            ('push_enabled', 'Send push notifications', FieldType.toggle),
          ],
        ),
        SlSection(
          title: 'Test delivery',
          child: Wrap(
            spacing: SlSpace.sm,
            runSpacing: SlSpace.sm,
            children: [test('email', 'email', 'Email address'), test('sms', 'SMS', 'Phone number')],
          ),
        ),
        QueryView(
          Queries.settingsOverview(),
          skeletonRows: 2,
          builder: (context, data) => SlSection(
            title: 'Connection status',
            child: Column(
              children: [
                for (final e in asMap(asMap(data)['checks']).entries)
                  if (e.key.endsWith('provider') || e.key == 'Payment gateway')
                    SlInfoRow(e.key, e.value == true ? 'Configured' : 'Not configured (test mode or off)'),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
