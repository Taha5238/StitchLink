/// AI Studio: design consultation (69–74).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../domain/customer_api.dart';
import '../../presentation/common.dart';
import '../../presentation/view_models.dart';
import '../booking/booking_model.dart';

String chatRoute({String? conversationId, String? prompt}) => Uri(
  path: '/studio/chat',
  queryParameters: conversationId == null && prompt == null ? null : {'id': ?conversationId, 'prompt': ?prompt},
).toString();

/// 69.
class StudioPage extends StatelessWidget {
  const StudioPage({super.key});

  @override
  Widget build(BuildContext context) => SlPage(
    titleWidget: const SlLogo(height: 24),
    children: [
      Text('AI Studio', style: Theme.of(context).textTheme.headlineSmall),
      const Text('Your personal AI fashion assistant for design, style and try-on.'),
      const Gap(),
      SlTiles([
        SlTile(
          title: 'AI Design Assistant',
          subtitle: 'Get outfit ideas & style recommendations',
          icon: Icons.chat_bubble_outline,
          onTap: () => context.push(chatRoute()),
        ),
        SlTile(
          title: 'Virtual Try-On',
          subtitle: 'See how designs look on you',
          icon: Icons.checkroom,
          onTap: () => context.push('/tryon'),
        ),
        SlTile(
          title: 'Your Designs',
          subtitle: 'Designs the assistant has suggested',
          icon: Icons.auto_awesome_outlined,
          onTap: () => context.push('/studio/designs'),
        ),
        SlTile(
          title: 'Conversation History',
          subtitle: 'Continue an earlier chat',
          icon: Icons.history,
          onTap: () => context.push('/studio/history'),
        ),
      ]),
      SectionTitle('Quick Prompts', action: 'View All', onAction: () => context.push('/studio/prompts')),
      QueryView(
        Queries.prompts(),
        builder: (context, data) => Wrap(
          spacing: SlSpace.xs,
          runSpacing: SlSpace.xs,
          children: [
            for (final p in asRows(data).take(4))
              ActionChip(
                label: Text(p.text('text'), overflow: TextOverflow.ellipsis),
                onPressed: () => context.push(chatRoute(prompt: p.text('text'))),
              ),
          ],
        ),
      ),
    ],
  );
}

/// 71.
class PromptsPage extends StatefulWidget {
  const PromptsPage({super.key});

  @override
  State<PromptsPage> createState() => _PromptsPageState();
}

class _PromptsPageState extends State<PromptsPage> {
  String _category = '';

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Design Prompts',
    children: [
      const Text('Not sure what to ask? Try these ready prompts to get started.', textAlign: TextAlign.center),
      const Gap(),
      QueryView(
        Queries.prompts(),
        builder: (context, data) {
          final rows = asRows(data);
          final categories = {for (final p in rows) p.text('category')};
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SlChoices<String>(
                row: true,
                options: {'': 'All', for (final c in categories) c: SlFormat.title(c)},
                value: _category,
                onChanged: (v) => setState(() => _category = v),
              ),
              const Gap(),
              SlTiles([
                for (final p in rows.where((p) => _category.isEmpty || p['category'] == _category))
                  SlTile(
                    title: p.text('text'),
                    icon: Icons.auto_awesome_outlined,
                    onTap: () => context.pushReplacement(chatRoute(prompt: p.text('text'))),
                  ),
              ]),
            ],
          );
        },
      ),
    ],
  );
}

/// 70.
class DesignChatPage extends ConsumerStatefulWidget {
  const DesignChatPage({super.key, this.conversationId, this.prompt});

  final String? conversationId;
  final String? prompt;

  @override
  ConsumerState<DesignChatPage> createState() => _DesignChatPageState();
}

class _DesignChatPageState extends ConsumerState<DesignChatPage> {
  late final _text = TextEditingController(text: widget.prompt ?? '');
  late String? _conversation = widget.conversationId;
  String? _sending;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final message = _text.text.trim();
    if (message.isEmpty || _sending != null) return;
    setState(() => _sending = message);
    final (ok, data) = await perform(context, ref, Commands.ask(message, _conversation));
    if (!mounted) return;
    setState(() {
      _sending = null;
      if (ok) {
        _conversation = '${asMap(data).at('conversation.id')}';
        _text.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final id = _conversation;
    final query = id == null ? null : Queries.conversation(id);
    final value = query == null ? null : ref.watch(queryProvider(query));
    final messages = value != null && value.hasValue ? asMap(value.value).rows('messages') : const <JsonMap>[];
    final items = <Widget>[
      const _Bubble(
        mine: false,
        text:
            "Hi! I'm your StitchLink AI stylist ✨ Tell me what kind of outfit you want. "
            'I can suggest designs, fabrics, colors and styles.',
      ),
      for (final m in messages) ...[
        _Bubble(mine: m['role'] == 'user', text: m.text('content', '')),
        if (m.rows('designs').isNotEmpty) _Designs(m.rows('designs')),
      ],
      if (_sending != null) ...[
        _Bubble(mine: true, text: _sending!),
        const Padding(padding: EdgeInsets.all(SlSpace.sm), child: LinearProgressIndicator()),
      ],
      if (value != null && value.hasError && messages.isEmpty)
        errorState(value.error!, () => ref.invalidate(queryProvider(query!))),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Design Assistant'),
        actions: [
          IconButton(
            tooltip: 'Conversation history',
            onPressed: () => context.push('/studio/history'),
            icon: const SlGlyph(Icons.history),
          ),
        ],
      ),
      body: ListView.builder(
        reverse: true,
        padding: const EdgeInsets.all(SlSpace.md),
        itemCount: items.length,
        itemBuilder: (context, i) => items[items.length - 1 - i],
      ),
      bottomNavigationBar: SlBottomBar(
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _text,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                decoration: const InputDecoration(labelText: 'Type your message'),
              ),
            ),
            const Gap(SlSpace.xs),
            IconButton.filled(
              tooltip: 'Send',
              onPressed: _sending == null ? _send : null,
              icon: const SlGlyph(Icons.arrow_forward),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.mine, required this.text});

  final bool mine;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.8),
        margin: const EdgeInsets.only(bottom: SlSpace.xs),
        padding: const EdgeInsets.all(SlSpace.sm),
        decoration: BoxDecoration(
          color: mine ? scheme.primary : scheme.surface,
          borderRadius: BorderRadius.circular(SlRadius.large),
          border: mine ? null : Border.all(color: scheme.outlineVariant),
        ),
        child: Text(text, style: TextStyle(color: mine ? SlColors.onPrimary : scheme.onSurface)),
      ),
    );
  }
}

class _Designs extends StatelessWidget {
  const _Designs(this.designs);

  final List<JsonMap> designs;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: SlSpace.xs),
    child: SlTiles([for (final d in designs) designTile(context, d)]),
  );
}

Widget designTile(BuildContext context, JsonMap d) => SlTile(
  leading: StoredImage(d['image_file_id'] as String?, height: 56),
  title: d.text('title'),
  subtitle: d.strings('tags').join(' • '),
  onTap: () => context.push('/studio/designs/${d['id']}'),
);

class DesignsPage extends StatelessWidget {
  const DesignsPage({super.key});

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Your Designs',
    children: [
      QueryView(
        Queries.designs(),
        builder: (context, data) {
          final rows = asRows(data);
          if (rows.isEmpty) {
            return SlMessageState(
              title: 'No designs yet',
              message: 'Ask the AI assistant for ideas.',
              icon: Icons.auto_awesome_outlined,
              actionLabel: 'Ask the Assistant',
              onAction: () => context.push(chatRoute()),
            );
          }
          return SlTiles([for (final d in rows) designTile(context, d)]);
        },
      ),
    ],
  );
}

/// 73.
class ConversationHistoryPage extends ConsumerStatefulWidget {
  const ConversationHistoryPage({super.key});

  @override
  ConsumerState<ConversationHistoryPage> createState() => _ConversationHistoryPageState();
}

class _ConversationHistoryPageState extends ConsumerState<ConversationHistoryPage> {
  String _search = '';

  Future<void> _delete(String id) async {
    final yes = await confirmSheet(
      context,
      title: 'Delete Conversation?',
      message: 'The messages of this chat will be removed.',
      action: 'Delete',
      icon: Icons.delete_outline,
      destructive: true,
    );
    if (yes && mounted) await perform(context, ref, Commands.deleteConversation(id), success: 'Conversation deleted');
  }

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Conversation History',
    children: [
      TextField(
        textInputAction: TextInputAction.search,
        decoration: const InputDecoration(labelText: 'Search conversations', prefixIcon: SlGlyph(Icons.search)),
        onSubmitted: (v) => setState(() => _search = v.trim()),
      ),
      const Gap(),
      PagedView(
        Queries.conversations().withParams({if (_search.isNotEmpty) 'q': _search}),
        empty: const SlMessageState(title: 'No conversations', icon: Icons.chat_bubble_outline),
        itemBuilder: (context, c) => SlTile(
          title: c.text('title'),
          subtitle: SlFormat.dateTime(c['updated_at']),
          icon: Icons.chat_bubble_outline,
          trailing: IconButton(
            tooltip: 'Delete conversation',
            onPressed: () => _delete('${c['id']}'),
            icon: const SlGlyph(Icons.delete_outline),
          ),
          onTap: () => context.push(chatRoute(conversationId: '${c['id']}')),
        ),
      ),
    ],
  );
}

/// 72 and 74.
class DesignDetailsPage extends ConsumerWidget {
  const DesignDetailsPage(this.designId, {super.key});

  final String designId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = Queries.design(designId);
    final value = ref.watch(queryProvider(query));
    final design = value.hasValue ? asMap(value.value) : null;
    return SlPage(
      title: 'Design Details',
      children: [
        if (design == null)
          value.hasError ? errorState(value.error!, () => ref.invalidate(queryProvider(query))) : const SlSkeleton()
        else ...[
          StoredImage(
            design['image_file_id'] as String?,
            width: double.infinity,
            height: 220,
            placeholder: Icons.auto_awesome,
            openOnTap: true,
          ),
          const Gap(),
          Text(design.text('title'), style: Theme.of(context).textTheme.headlineSmall),
          Wrap(spacing: SlSpace.xxs, children: [for (final tag in design.strings('tags')) Tag(tag)]),
          const SectionTitle('Design Description'),
          Text(design.text('description')),
          const SectionTitle('AI Recommendations'),
          SlSection(
            child: Column(
              children: [
                SlInfoRow('Fabric', design.strings('fabrics').join(', ')),
                SlInfoRow('Colors', design.strings('colors').join(', ')),
                SlInfoRow('Style Details', design.text('style_details')),
                SlInfoRow('Occasion', design.text('occasion')),
              ],
            ),
          ),
          const Gap(),
          FilledButton.icon(
            onPressed: () {
              // The design travels with the order as a written instruction.
              final booking = ref.read(bookingProvider.notifier)..start('stitching');
              booking.update(
                (d) => d.copyWith(
                  instructions: '${design.text('title')}: ${design.text('style_details', '')}'.trim(),
                  referencePhotos: const [],
                ),
              );
              context.push('/book/flow');
            },
            icon: const SlGlyph(Icons.shopping_cart_outlined),
            label: const Text('Use in New Order'),
          ),
          const Gap(SlSpace.xs),
          OutlinedButton.icon(
            onPressed: () => perform(
              context,
              ref,
              Commands.saveDesign(design.text('title'), designId: designId),
              success: 'Saved to your collection',
            ),
            icon: const SlGlyph(Icons.bookmark_border),
            label: const Text('Save to Collection'),
          ),
          const Gap(SlSpace.xs),
          OutlinedButton.icon(
            onPressed: () => context.push(chatRoute(prompt: 'Suggest another version of "${design.text('title')}"')),
            icon: const SlGlyph(Icons.refresh),
            label: const Text('Generate Another Version'),
          ),
          const Gap(SlSpace.xs),
          OutlinedButton.icon(
            onPressed: () => useDevice(
              context,
              () => ref.read(deviceProvider).shareText('${design.text('title')} — ${design.text('description')}'),
            ),
            icon: const SlGlyph(Icons.share_outlined),
            label: const Text('Share Design'),
          ),
        ],
      ],
    );
  }
}
