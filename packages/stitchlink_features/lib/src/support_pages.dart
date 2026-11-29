import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import 'common.dart';
import 'device.dart';
import 'session.dart';
import 'shared_api.dart';

const _categories = [
  'order',
  'pickup',
  'delivery',
  'payment',
  'account',
  'measurement',
  'technical',
  'feature_request',
  'other',
];

class HelpPage extends ConsumerWidget {
  const HelpPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SlPage(
    title: 'Help & Support',
    children: [
      Text('How can we help you today?', style: Theme.of(context).textTheme.headlineSmall),
      const Gap(),
      SlTiles([
        for (final (title, subtitle, icon, route) in const [
          ('FAQs', 'Find quick answers', Icons.help_outline, '/help/faq'),
          ('My Support Tickets', 'Track and manage your requests', Icons.confirmation_number_outlined, '/help/tickets'),
          ('Create a Ticket', 'Facing a problem? Let us know', Icons.report_problem_outlined, '/help/new-ticket'),
        ])
          SlTile(title: title, subtitle: subtitle, icon: icon, onTap: () => context.push(route)),
      ]),
      QueryView(
        SharedQueries.supportContact(),
        skeletonRows: 1,
        builder: (context, data) {
          final contact = asMap(data);
          final phone = contact.text('support_phone', '');
          final email = contact.text('support_email', '');
          final device = ref.read(deviceProvider);
          return SlTiles([
            if (phone.isNotEmpty)
              SlTile(
                title: 'Call Us',
                subtitle: contact.text('support_hours', phone),
                icon: Icons.call_outlined,
                onTap: () => useDevice(context, () => device.call(phone)),
              ),
            if (email.isNotEmpty)
              SlTile(
                title: 'Email Us',
                subtitle: email,
                icon: Icons.mail_outline,
                onTap: () => useDevice(context, () => device.open('mailto:$email')),
              ),
          ]);
        },
      ),
    ],
  );
}

class FaqPage extends ConsumerStatefulWidget {
  const FaqPage({super.key});

  @override
  ConsumerState<FaqPage> createState() => _FaqPageState();
}

class _FaqPageState extends ConsumerState<FaqPage> {
  String _search = '';

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Frequently Asked Questions',
    children: [
      TextField(
        textInputAction: TextInputAction.search,
        decoration: const InputDecoration(labelText: 'Search questions', prefixIcon: SlGlyph(Icons.search)),
        onSubmitted: (v) => setState(() => _search = v.trim()),
      ),
      const Gap(),
      QueryView(
        SharedQueries.faqs(ref.watch(appSpecProvider).accountType, _search),
        builder: (context, data) {
          final rows = asRows(data);
          if (rows.isEmpty) return const SlMessageState(title: 'No Results Found', icon: Icons.search_off);
          return SlTiles([
            for (final faq in rows)
              Card(
                key: ValueKey(faq['id']),
                child: ExpansionTile(
                  shape: const Border(),
                  title: Text(faq.text('question')),
                  childrenPadding: const EdgeInsets.fromLTRB(SlSpace.md, 0, SlSpace.md, SlSpace.md),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [Text(faq.text('answer'))],
                ),
              ),
          ]);
        },
      ),
    ],
  );
}

class NewTicketPage extends ConsumerStatefulWidget {
  const NewTicketPage({super.key, this.orderId});

  final String? orderId;

  @override
  ConsumerState<NewTicketPage> createState() => _NewTicketPageState();
}

class _NewTicketPageState extends ConsumerState<NewTicketPage> {
  final _subject = TextEditingController();
  final _description = TextEditingController();
  late String _category = widget.orderId == null ? 'other' : 'order';
  List<String> _photos = const [];

  @override
  void dispose() {
    _subject.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_subject.text.trim().length < 3 || _description.text.trim().length < 5) {
      return showMessage(context, 'Add a subject and describe the problem.', error: true);
    }
    final (ok, data) = await perform(
      context,
      ref,
      SharedCommands.createTicket({
        'category': _category,
        'subject': _subject.text.trim(),
        'description': _description.text.trim(),
        'order_id': ?widget.orderId,
        'file_ids': _photos,
      }),
      success: 'Ticket created',
    );
    if (ok && mounted) context.pushReplacement('/help/tickets/${asMap(data)['id']}');
  }

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Create a Ticket',
    bottom: SlSubmitButton('Submit', busy: ref.watch(actionProvider), onPressed: _submit),
    children: [
      DropdownButtonFormField<String>(
        initialValue: _category,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Category'),
        items: [for (final c in _categories) DropdownMenuItem(value: c, child: Text(SlFormat.title(c)))],
        onChanged: (v) => setState(() => _category = v!),
      ),
      const Gap(),
      TextField(
        controller: _subject,
        decoration: const InputDecoration(labelText: 'Subject'),
      ),
      const Gap(),
      TextField(
        controller: _description,
        minLines: 4,
        maxLines: 8,
        maxLength: 1000,
        decoration: const InputDecoration(labelText: 'Describe the problem'),
      ),
      UploadStrip(fileIds: _photos, purpose: 'issue', max: 5, onChanged: (v) => setState(() => _photos = v)),
    ],
  );
}

class TicketsPage extends StatefulWidget {
  const TicketsPage({super.key});

  @override
  State<TicketsPage> createState() => _TicketsPageState();
}

class _TicketsPageState extends State<TicketsPage> {
  String _status = '';

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'My Support Tickets',
    bottom: FilledButton.icon(
      onPressed: () => context.push('/help/new-ticket'),
      icon: const SlGlyph(Icons.add),
      label: const Text('New Ticket'),
    ),
    children: [
      SlChoices<String>(
        row: true,
        options: const {'': 'All', 'open': 'Open', 'in_progress': 'In Progress', 'resolved': 'Resolved'},
        value: _status,
        onChanged: (v) => setState(() => _status = v),
      ),
      const Gap(),
      PagedView(
        SharedQueries.tickets(_status.isEmpty ? null : _status),
        empty: const SlMessageState(title: 'No tickets', icon: Icons.confirmation_number_outlined),
        itemBuilder: (context, t) => SlTile(
          title: '#${t.text('code')}',
          subtitle: '${t.text('subject')}\n${SlFormat.dateTime(t['created_at'])}',
          icon: Icons.chat_bubble_outline,
          trailing: SlStatusBadge(t['status']),
          onTap: () => context.push('/help/tickets/${t['id']}'),
        ),
      ),
    ],
  );
}

class TicketPage extends ConsumerStatefulWidget {
  const TicketPage(this.ticketId, {super.key});

  final String ticketId;

  @override
  ConsumerState<TicketPage> createState() => _TicketPageState();
}

class _TicketPageState extends ConsumerState<TicketPage> {
  final _text = TextEditingController();
  List<String> _files = const [];

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.isEmpty) return showMessage(context, 'Type a message.', error: true);
    final (ok, _) = await perform(context, ref, SharedCommands.replyTicket(widget.ticketId, body, _files));
    if (!ok || !mounted) return;
    _text.clear();
    setState(() => _files = const []);
  }

  Future<void> _attach() async {
    final id = await pickAndUpload(context, ref, 'issue');
    if (id != null && mounted) setState(() => _files = [..._files, id]);
  }

  @override
  Widget build(BuildContext context) {
    final query = SharedQueries.ticket(widget.ticketId);
    final value = ref.watch(queryProvider(query));
    final ticket = value.hasValue ? asMap(value.value) : null;
    return SlPage(
      title: 'Ticket Details',
      bottom: ticket == null || ticket['status'] == 'closed'
          ? null
          : Row(
              children: [
                IconButton(
                  tooltip: 'Attach a photo',
                  onPressed: _attach,
                  icon: Badge(
                    isLabelVisible: _files.isNotEmpty,
                    label: Text('${_files.length}'),
                    child: const SlGlyph(Icons.attach_file),
                  ),
                ),
                Expanded(
                  child: TextField(
                    controller: _text,
                    minLines: 1,
                    maxLines: 4,
                    decoration: const InputDecoration(labelText: 'Type a message'),
                  ),
                ),
                const Gap(SlSpace.xs),
                IconButton.filled(
                  tooltip: 'Send',
                  onPressed: ref.watch(actionProvider) ? null : _send,
                  icon: const SlGlyph(Icons.send),
                ),
              ],
            ),
      children: [
        if (ticket == null)
          value.hasError ? errorState(value.error!, () => ref.invalidate(queryProvider(query))) : const SlSkeleton()
        else ...[
          Row(
            children: [
              Expanded(child: Text('#${ticket.text('code')}', style: Theme.of(context).textTheme.titleLarge)),
              SlStatusBadge(ticket['status']),
            ],
          ),
          Text(ticket.text('subject')),
          const SectionTitle('Conversation'),
          for (final m in ticket.rows('messages'))
            MessageBubble(
              mine: !m.flag('from_staff'),
              sender: m.flag('from_staff') ? 'Support' : null,
              text: m.text('body'),
              fileIds: m.strings('file_ids'),
              time: m['created_at'],
            ),
        ],
      ],
    );
  }
}
