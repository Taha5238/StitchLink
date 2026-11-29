/// Help center (136), support and issue reporting (137), FAQs and legal pages.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

import '../domain/admin_api.dart';
import '../presentation/view_models.dart';
import '../presentation/widgets/common.dart';
import '../presentation/widgets/form_dialog.dart';
import '../presentation/widgets/resource_table.dart';
import 'settings_pages.dart';

const _tabs = [
  ('Tickets', '/support'),
  ('Help Center', '/help'),
  ('Manage FAQs', '/help/faqs'),
  ('Content Pages', '/help/pages'),
];

const ticketCategories = {
  'order': 'Order',
  'pickup': 'Pickup',
  'delivery': 'Delivery',
  'payment': 'Payment',
  'account': 'Account',
  'measurement': 'Measurement',
  'technical': 'Technical',
  'feature_request': 'Feature request',
  'other': 'Other',
};

const _priorities = {'low': 'Low', 'medium': 'Medium', 'high': 'High'};
const _statuses = {'open': 'Open', 'in_progress': 'In Progress', 'resolved': 'Resolved', 'closed': 'Closed'};
const _audiences = {'customer': 'Customers', 'tailor': 'Tailors', 'rider': 'Riders', 'admin': 'Admins'};

/// 137.
class TicketsPage extends StatelessWidget {
  const TicketsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageBody(
      title: 'Support & Issue Reporting',
      tabs: const ModuleTabs(_tabs),
      actions: [
        FilledButton.icon(
          icon: const SlGlyph(Icons.add),
          label: const Text('Report an Issue'),
          onPressed: () => showFormDialog(
            context,
            title: 'Report an Issue',
            fields: const [
              Field('category', 'Category', type: FieldType.select, options: ticketCategories),
              Field('priority', 'Priority', type: FieldType.select, options: _priorities, initial: 'medium'),
              Field('subject', 'Subject'),
              Field('description', 'Description', type: FieldType.multiline),
            ],
            action: 'Submit',
            submit: Commands.openTicket,
          ),
        ),
      ],
      children: [
        QueryView(
          Queries.ticketStats(),
          skeletonRows: 1,
          builder: (context, data) {
            final s = asMap(data);
            return SlGrid(
              children: [
                SlStatCard(label: 'Total', value: '${s['total']}', icon: Icons.confirmation_number_outlined),
                SlStatCard(
                  label: 'Open',
                  value: '${s['open']}',
                  icon: Icons.mark_email_unread_outlined,
                  color: SlColors.error,
                ),
                SlStatCard(
                  label: 'In Progress',
                  value: '${s['in_progress']}',
                  icon: Icons.timelapse,
                  color: SlColors.warning,
                ),
                SlStatCard(label: 'Resolved', value: '${s['resolved']}', icon: Icons.task_alt, color: SlColors.success),
              ],
            );
          },
        ),
        ResourceTable(
          id: 'tickets',
          query: Queries.tickets(),
          searchHint: 'Search by ticket ID or subject…',
          tabs: [
            const ('All', {}),
            for (final e in _statuses.entries) (e.value, {'status': e.key}),
          ],
          filters: const [FilterOption('category', 'Category', ticketCategories)],
          emptyTitle: 'No support tickets',
          columns: [
            Col.text('Ticket', 'code'),
            Col.text('Subject', 'subject'),
            Col.person('From', 'user_name', subtitle: 'user_type'),
            Col.titled('Category', 'category'),
            Col.badge('Priority', 'priority'),
            Col.badge('Status', 'status'),
            Col.date('Created', 'created_at', sort: 'created_at'),
          ],
          onTap: (context, row) => context.push('/support/${row['id']}'),
        ),
      ],
    );
  }
}

class TicketPage extends ConsumerStatefulWidget {
  const TicketPage(this.id, {super.key});

  final String id;

  @override
  ConsumerState<TicketPage> createState() => _TicketPageState();
}

class _TicketPageState extends ConsumerState<TicketPage> {
  final _reply = TextEditingController();

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _reply.text.trim();
    if (text.isEmpty) return;
    final (ok, _) = await perform(context, ref, Commands.replyTicket(widget.id, text), success: 'Reply sent.');
    if (ok && mounted) _reply.clear();
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserProvider);
    return QueryView(
      Queries.ticket(widget.id),
      builder: (context, data) {
        final t = asMap(data);
        DropdownMenu<String> picker(String label, String key, Map<String, String> options) => DropdownMenu<String>(
          key: ValueKey('$key-${t[key]}'),
          label: Text(label),
          initialSelection: '${t[key]}',
          dropdownMenuEntries: [for (final e in options.entries) DropdownMenuEntry(value: e.key, label: e.value)],
          onSelected: (v) {
            if (v != null && v != t[key]) {
              perform(context, ref, Commands.updateTicket(widget.id, {key: v}), success: 'Updated.');
            }
          },
        );
        return PageBody(
          back: true,
          title: '#${t['code']} · ${t['subject']}',
          subtitle: '${t['user_name']} (${SlFormat.title(t['user_type'])})',
          actions: [
            if (me != null && t['assigned_to'] != me.id)
              OutlinedButton(
                onPressed: () => perform(
                  context,
                  ref,
                  Commands.updateTicket(widget.id, {'assigned_to': me.id}),
                  success: 'Assigned to you.',
                ),
                child: const Text('Assign to me'),
              ),
            if (t['order_id'] != null)
              OutlinedButton(
                onPressed: () => context.push('/orders/${t['order_id']}'),
                child: Text('Order #${t['order_code']}'),
              ),
          ],
          children: [
            Wrap(
              spacing: SlSpace.sm,
              runSpacing: SlSpace.sm,
              children: [picker('Status', 'status', _statuses), picker('Priority', 'priority', _priorities)],
            ),
            SlSection(
              title: 'Conversation',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final m in t.rows('messages'))
                    Align(
                      alignment: m['from_staff'] == true ? Alignment.centerRight : Alignment.centerLeft,
                      child: Card(
                        color: m['from_staff'] == true ? SlColors.blush : null,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 520),
                          child: Padding(
                            padding: const EdgeInsets.all(SlSpace.sm),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${m['body']}'),
                                Wrap(
                                  spacing: SlSpace.xs,
                                  children: [
                                    for (final file in m['file_ids'] as List) StoredImage('$file', height: 80),
                                  ],
                                ),
                                Text(SlFormat.dateTime(m['created_at']), style: Theme.of(context).textTheme.bodySmall),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: SlSpace.sm),
                  if (t['status'] == 'closed')
                    const Text('This ticket is closed. Reopen it to reply.')
                  else ...[
                    TextField(
                      controller: _reply,
                      maxLines: 3,
                      maxLength: 2000,
                      decoration: const InputDecoration(hintText: 'Write a reply…'),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton.icon(
                        onPressed: ref.watch(actionProvider) ? null : _send,
                        icon: const SlGlyph(Icons.send),
                        label: const Text('Send Reply'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 136.
class HelpCenterPage extends StatelessWidget {
  const HelpCenterPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageBody(
      title: 'Help Center',
      tabs: const ModuleTabs(_tabs),
      children: [
        QueryView(
          Queries.faqs(),
          builder: (context, data) => SlSection(
            title: 'Frequently asked questions',
            child: asRows(data).isEmpty
                ? const Text('No admin questions have been published yet.')
                : Column(
                    children: [
                      for (final f in asRows(data))
                        ExpansionTile(
                          title: Text('${f['question']}'),
                          childrenPadding: const EdgeInsets.all(SlSpace.sm),
                          children: [Align(alignment: Alignment.centerLeft, child: Text('${f['answer']}'))],
                        ),
                    ],
                  ),
          ),
        ),
        QueryView(
          Queries.supportContact(),
          skeletonRows: 2,
          builder: (context, data) => SlSection(
            title: 'Contact support',
            child: SelectionArea(
              child: Column(
                children: [
                  for (final e in asMap(data).entries)
                    SlInfoRow(SlFormat.title(e.key.replaceFirst('support_', '')), '${e.value ?? '—'}'),
                ],
              ),
            ),
          ),
        ),
        SlSection(
          title: 'Legal',
          child: Column(
            children: [
              for (final (slug, label) in const [('terms', 'Terms of Service'), ('privacy', 'Privacy Policy')])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(label),
                  trailing: const SlGlyph(Icons.chevron_right),
                  onTap: () => context.push('/help/read/$slug'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class ContentPageView extends StatelessWidget {
  const ContentPageView(this.slug, {super.key});

  final String slug;

  @override
  Widget build(BuildContext context) {
    return QueryView(
      Queries.contentPage(slug),
      builder: (context, data) {
        final page = asMap(data);
        return PageBody(
          back: true,
          title: '${page['title']}',
          subtitle: 'Version ${page['version']} · updated ${SlFormat.date(page['updated_at'])}',
          children: [SlSection(child: SelectionArea(child: Text('${page['body']}')))],
        );
      },
    );
  }
}

class FaqAdminPage extends StatelessWidget {
  const FaqAdminPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageBody(
      title: 'FAQ Management',
      tabs: const ModuleTabs(_tabs),
      children: [
        CrudSection(
          id: 'faqs',
          path: '/admin/support/faqs',
          noun: 'FAQ',
          columns: [
            Col('Audience', (r) => Text(_audiences[r['audience']] ?? '${r['audience']}')),
            Col.titled('Category', 'category'),
            Col.text('Question', 'question'),
            Col('Status', (r) => SlStatusBadge(r['is_active'] == true ? 'active' : 'inactive')),
          ],
          fields: (row) => [
            Field('audience', 'Audience', type: FieldType.select, options: _audiences, initial: row?['audience']),
            Field('category', 'Category', initial: row?['category'] ?? 'general'),
            Field('question', 'Question', initial: row?['question']),
            Field('answer', 'Answer', type: FieldType.multiline, initial: row?['answer']),
            Field('sort_order', 'Sort order', type: FieldType.integer, initial: row?['sort_order'] ?? 0),
            Field('is_active', 'Published', type: FieldType.toggle, initial: row?['is_active'] ?? true),
          ],
        ),
      ],
    );
  }
}

class ContentAdminPage extends StatelessWidget {
  const ContentAdminPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageBody(
      title: 'Terms, Privacy & Help Pages',
      tabs: const ModuleTabs(_tabs),
      children: [
        CrudSection(
          id: 'content-pages',
          path: '/admin/support/pages',
          noun: 'Page',
          columns: [
            Col.text('Title', 'title'),
            Col.text('Slug', 'slug'),
            Col.text('Version', 'version'),
            Col.date('Updated', 'updated_at'),
          ],
          fields: (row) => [
            Field('slug', 'Slug (e.g. terms)', initial: row?['slug']),
            Field('title', 'Title', initial: row?['title']),
            Field('body', 'Content', type: FieldType.multiline, initial: row?['body']),
            Field('version', 'Version', type: FieldType.integer, initial: row?['version'] ?? 1),
          ],
        ),
      ],
    );
  }
}
