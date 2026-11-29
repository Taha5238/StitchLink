import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import 'common.dart';
import 'session.dart';
import 'shared_api.dart';

/// Opens the conversation with the person of [role] on an order.
Future<void> openOrderChat(BuildContext context, WidgetRef ref, String orderId, {required String role}) async {
  final found = await ref.read(actionProvider.notifier).read(SharedQueries.chatContacts(orderId));
  if (!context.mounted) return;
  if (found is ActionFailure) return showMessage(context, found.message, error: true);
  final contact = asRows(
    (found as ActionSuccess).data,
  ).where((c) => '${c['role']}'.toLowerCase() == role.toLowerCase()).firstOrNull;
  if (contact == null) return showMessage(context, 'No $role is available to message on this order yet.', error: true);
  final (ok, data) = await perform(context, ref, SharedCommands.openChat(orderId, '${contact['user_id']}'));
  if (ok && context.mounted) unawaited(context.push('/chats/${asMap(data)['id']}'));
}

class ChatListPage extends StatelessWidget {
  const ChatListPage({super.key});

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Messages',
    children: [
      QueryView(
        SharedQueries.chats(),
        builder: (context, data) {
          final chats = asRows(data);
          if (chats.isEmpty) {
            return const SlMessageState(
              title: 'No conversations yet',
              message: 'Open an order to send a message.',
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
    final (ok, _) = await perform(context, ref, SharedCommands.sendMessage(widget.chatId, body: body, fileId: fileId));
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
    ref.read(dataRepositoryProvider).execute(SharedCommands.markChatRead(widget.chatId)).ignore();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final me = session is SignedIn ? session.user.id : '';
    final chats = ref.watch(queryProvider(SharedQueries.chats()));
    final chat = chats.hasValue ? asRows(chats.value).where((c) => c['id'] == widget.chatId).firstOrNull : null;
    final query = SharedQueries.messages(widget.chatId);
    final messages = ref.watch(queryProvider(query));
    // Newest last, whatever order the server used.
    final ordered = messages.hasValue ? asRows(messages.value) : <JsonMap>[];
    ordered.sort((a, b) => '${a['created_at']}'.compareTo('${b['created_at']}'));
    if (ordered.isNotEmpty && ordered.last['sender_id'] != me) _markRead('${ordered.last['id']}');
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
                final m = ordered[ordered.length - 1 - i];
                return MessageBubble(
                  mine: m['sender_id'] == me,
                  text: '${m['body'] ?? ''}',
                  fileIds: [if (m['file_id'] != null) '${m['file_id']}'],
                  time: m['created_at'],
                );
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
