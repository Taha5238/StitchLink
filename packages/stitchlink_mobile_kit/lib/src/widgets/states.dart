import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:stitchlink_core/stitchlink_core.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

import '../data.dart';
import '../json.dart';
import '../providers.dart';

Widget errorState(Object error, VoidCallback retry) {
  final api = error is ApiException ? error : null;
  if (api?.isNetwork ?? false) return SlMessageState.offline(onAction: retry);
  return SlMessageState.error(message: api?.message ?? 'Unexpected error.', onAction: retry);
}

/// Loading, error and data for one read request.
class QueryView extends ConsumerWidget {
  const QueryView(this.query, {super.key, required this.builder, this.skeletonRows = 3});

  final Query query;
  final Widget Function(BuildContext context, Object? data) builder;
  final int skeletonRows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(queryProvider(query));
    // A reload keeps the old data on screen.
    if (value.hasValue && !value.hasError) return builder(context, value.value);
    if (value.hasError) return errorState(value.error!, () => ref.invalidate(queryProvider(query)));
    return Padding(
      padding: const EdgeInsets.all(SlSpace.xxs),
      child: SlSkeleton(rows: skeletonRows),
    );
  }
}

/// A growing list with its empty state and a "Load more" button.
class PagedView extends ConsumerWidget {
  const PagedView(this.query, {super.key, required this.itemBuilder, required this.empty, this.header, this.where});

  final Query query;
  final Widget Function(BuildContext context, JsonMap row) itemBuilder;
  final Widget empty;
  final Widget Function(BuildContext context, PageResult result)? header;

  /// Hides loaded rows the server cannot filter out itself.
  final bool Function(JsonMap row)? where;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(pagedProvider(query));
    if (!value.hasValue) {
      if (value.hasError) return errorState(value.error!, () => ref.invalidate(pagedProvider(query)));
      return const Padding(padding: EdgeInsets.all(SlSpace.xxs), child: SlSkeleton());
    }
    final result = value.value!;
    final rows = where == null ? result.items : result.items.where(where!).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?header?.call(context, result),
        if (rows.isEmpty) empty,
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: SlSpace.sm),
            child: itemBuilder(context, row),
          ),
        if (result.hasMore)
          TextButton(
            onPressed: () => ref.read(pagedProvider(query).notifier).loadMore(),
            child: const Text('Load more'),
          ),
      ],
    );
  }
}

void showMessage(BuildContext context, String text, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Row(
          children: [
            SlGlyph(error ? Icons.error_outline : Icons.check_circle_outline, color: SlColors.onPrimary, size: 20),
            const SizedBox(width: SlSpace.xs),
            Expanded(child: Text(text)),
          ],
        ),
        backgroundColor: error ? SlColors.error : SlColors.success,
      ),
    );
}

/// Run a command and report the outcome. Returns whether it worked and the response data.
Future<(bool, Object?)> perform(BuildContext context, WidgetRef ref, Command command, {String? success}) async {
  // The messenger outlives this screen, so the outcome is shown even after navigating away.
  final result = await ref.read(actionProvider.notifier).run(command);
  if (!context.mounted) return (result is ActionSuccess, result is ActionSuccess ? result.data : null);
  switch (result) {
    case ActionSuccess(:final data):
      if (success != null) showMessage(context, success);
      return (true, data);
    case ActionFailure(:final message):
      showMessage(context, message, error: true);
      return (false, null);
  }
}

/// Subscribes to live updates of an order while [child] is on screen.
class WatchOrder extends ConsumerStatefulWidget {
  const WatchOrder(this.orderId, {super.key, required this.child});

  final String orderId;
  final Widget child;

  @override
  ConsumerState<WatchOrder> createState() => _WatchOrderState();
}

class _WatchOrderState extends ConsumerState<WatchOrder> {
  RealtimeClient? _client;

  @override
  void initState() {
    super.initState();
    _client = ref.read(realtimeProvider)?..watch(widget.orderId);
  }

  @override
  void dispose() {
    _client?.unwatch(widget.orderId);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
