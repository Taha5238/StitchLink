/// Customer to tailor and rider chat.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../domain/customer_api.dart';
import '../../presentation/view_models.dart';

/// Opens the conversation with the order's tailor or rider.
Future<void> openOrderChat(BuildContext context, WidgetRef ref, String orderId, {required String role}) async {
  final actions = ref.read(actionProvider.notifier);
  final found = await actions.read(Queries.chatContacts(orderId));
  if (!context.mounted) return;
  if (found is ActionFailure) return showMessage(context, found.message, error: true);
  final contact = asRows(
    (found as ActionSuccess).data,
  ).where((c) => '${c['role']}'.toLowerCase() == role.toLowerCase()).firstOrNull;
  if (contact == null) {
    return showMessage(context, 'Chat opens once the $role has accepted this order.', error: true);
  }
  final (ok, data) = await perform(context, ref, Commands.openChat(orderId, '${contact['user_id']}'));
  if (ok && context.mounted) unawaited(context.push('/chats/${asMap(data)['id']}'));
}

class ChatListPage extends StatelessWidget {
  const ChatListPage({super.key});

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Messages',
    children: [
      QueryView(
        Queries.chats(),
        builder: (context, data) {
          final chats = asRows(data);
          if (chats.isEmpty) {
            return const SlMessageState(
              title: 'No conversations yet',
              message: 'Open an order to message its tailor or rider.',
              icon: Icons.chat_bubble_outline,
            );
          }
          return SlTiles([
            for (final chat in chats)
              SlTile(
                leading: PersonAvatar(chat.text('other.name')),
                title: chat.text('other.name'),
                subtitle: [
                  if (chat['order_code'] != null) '#${chat['order_code']}',
                  chat.text('last_message.body', chat['last_message'] == null ? 'No messages yet' : 'Photo'),
                ].join(' • '),
                trailing: chat.number('unread') > 0 ? Badge(label: Text('${chat['unread']}')) : null,
                onTap: () => context.push('/chats/${chat['id']}'),
              ),
          ]);
        },
      ),
    ],
  );
}

class ChatPage extends ConsumerStatefulWidget {
  const ChatPage(this.chatId, {super.key});

  final String chatId;

  @override
  ConsumerState<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends ConsumerState<ChatPage> {
  final _text = TextEditingController();
  String? _readUpTo;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send({String? fileId}) async {
    final body = _text.text.trim();
    if (body.isEmpty && fileId == null) return;
    final (ok, _) = await perform(context, ref, Commands.sendMessage(widget.chatId, body: body, fileId: fileId));
    if (ok && fileId == null && mounted) _text.clear();
  }

  Future<void> _photo() async {
    final id = await pickAndUpload(context, ref, 'chat');
    if (id != null && mounted) await _send(fileId: id);
  }

  /// Tells the server once per newest message that it has been seen.
  void _markRead(String newest) {
    if (_readUpTo == newest) return;
    _readUpTo = newest;
    ref.read(dataRepositoryProvider).execute(Commands.markChatRead(widget.chatId)).ignore();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final me = session is SignedIn ? session.user.id : '';
    final chats = ref.watch(queryProvider(Queries.chats()));
    final chat = chats.hasValue ? asRows(chats.value).where((c) => c['id'] == widget.chatId).firstOrNull : null;
    final query = Queries.messages(widget.chatId);
    final messages = ref.watch(queryProvider(query));
    final rows = messages.hasValue ? asRows(messages.value) : const <JsonMap>[];
    // Newest last, whatever order the server used.
    final ordered = [...rows]..sort((a, b) => '${a['created_at']}'.compareTo('${b['created_at']}'));
    if (ordered.isNotEmpty && ordered.last['sender_id'] != me) {
      _markRead('${ordered.last['id']}');
    }
    final canSend = chat == null || chat.flag('can_send');
    return Scaffold(
      appBar: AppBar(
        title: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(chat?.text('other.name') ?? 'Chat'),
            if (chat?['order_code'] != null)
              Text('#${chat!['order_code']}', style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
      body: !messages.hasValue
          ? (messages.hasError
                ? errorState(messages.error!, () => ref.invalidate(queryProvider(query)))
                : const SlSkeleton())
          : ordered.isEmpty
          ? const SlMessageState(title: 'Say hello', icon: Icons.chat_bubble_outline)
          : ListView.builder(
              reverse: true,
              padding: const EdgeInsets.all(SlSpace.md),
              itemCount: ordered.length,
              itemBuilder: (context, i) {
                final message = ordered[ordered.length - 1 - i];
                return _Bubble(message, mine: message['sender_id'] == me);
              },
            ),
      bottomNavigationBar: SlBottomBar(
        child: !canSend
            ? const Text('This conversation is closed.', textAlign: TextAlign.center)
            : Row(
                children: [
                  IconButton(tooltip: 'Send a photo', onPressed: _photo, icon: const SlGlyph(Icons.photo_outlined)),
                  Expanded(
                    child: TextField(
                      controller: _text,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 2000,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(labelText: 'Message', counterText: ''),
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
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.message, {required this.mine});

  final JsonMap message;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = mine ? SlColors.onPrimary : scheme.onSurface;
    final body = '${message['body'] ?? ''}';
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.75),
        margin: const EdgeInsets.only(bottom: SlSpace.xs),
        padding: const EdgeInsets.all(SlSpace.sm),
        decoration: BoxDecoration(
          color: mine ? scheme.primary : scheme.surface,
          borderRadius: BorderRadius.circular(SlRadius.large),
          border: mine ? null : Border.all(color: scheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (message['file_id'] != null)
              StoredImage('${message['file_id']}', width: 180, height: 180, openOnTap: true),
            if (body.isNotEmpty) Text(body, style: TextStyle(color: color)),
            Text(
              SlFormat.dateTime(message['created_at']),
              style: TextStyle(color: color.withValues(alpha: 0.7), fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}
