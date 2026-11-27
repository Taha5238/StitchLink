import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

import '../../core/api_exception.dart';
import '../../core/realtime.dart';
import '../../domain/admin_api.dart';
import '../../domain/entities.dart';
import '../view_models.dart';

typedef Row$ = Map<String, dynamic>;

/// Safe access to nested JSON: `row.at('user.full_name')`.
extension JsonPath on Map<String, dynamic> {
  Object? at(String path) {
    Object? value = this;
    for (final key in path.split('.')) {
      if (value is! Map) return null;
      value = value[key];
    }
    return value;
  }

  String text(String path, [String fallback = '—']) {
    final value = at(path);
    return value == null || '$value'.isEmpty ? fallback : '$value';
  }

  List<Map<String, dynamic>> rows(String path) => [
    for (final item in (at(path) as List? ?? const [])) (item as Map).cast<String, dynamic>(),
  ];
}

Map<String, dynamic> asMap(Object? value) => (value as Map? ?? const {}).cast<String, dynamic>();

List<Map<String, dynamic>> asRows(Object? value) => [for (final item in (value as List? ?? const [])) asMap(item)];

/// Scrollable page with the design's title block and header actions.
class PageBody extends StatelessWidget {
  const PageBody({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.tabs,
    required this.children,
    this.back = false,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget? tabs;
  final List<Widget> children;
  final bool back;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final narrow = MediaQuery.sizeOf(context).width < SlBreakpoints.mobile;
    return ListView(
      padding: EdgeInsets.all(narrow ? SlSpace.sm : SlSpace.xl),
      children: [
        ?tabs,
        if (tabs != null) const SizedBox(height: SlSpace.md),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: SlSpace.md,
          runSpacing: SlSpace.sm,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (back)
                  IconButton(
                    tooltip: 'Back',
                    onPressed: () => context.canPop() ? context.pop() : context.go('/dashboard'),
                    icon: const Icon(Icons.arrow_back),
                  ),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.headlineSmall),
                      if (subtitle != null) Text(subtitle!, style: theme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
            if (actions.isNotEmpty) Wrap(spacing: SlSpace.xs, runSpacing: SlSpace.xs, children: actions),
          ],
        ),
        const SizedBox(height: SlSpace.md),
        for (final child in children) ...[child, const SizedBox(height: SlSpace.md)],
      ],
    );
  }
}

/// Sub navigation between the screens of a module.
class ModuleTabs extends StatelessWidget {
  const ModuleTabs(this.items, {super.key});

  /// (label, route)
  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).uri.path;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (label, route) in items)
            Padding(
              padding: const EdgeInsets.only(right: SlSpace.xs),
              child: ChoiceChip(label: Text(label), selected: location == route, onSelected: (_) => context.go(route)),
            ),
        ],
      ),
    );
  }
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
    if (value.hasValue && !value.hasError) return builder(context, value.value);
    if (value.hasError) {
      return errorState(value.error!, () => ref.invalidate(queryProvider(query)));
    }
    return SlSkeleton(rows: skeletonRows);
  }
}

Widget errorState(Object error, VoidCallback retry) {
  final api = error is ApiException ? error : null;
  if (api?.isNetwork ?? false) return SlMessageState.offline(onAction: retry);
  return SlMessageState.error(message: api?.message ?? 'Unexpected error.', onAction: retry);
}

void showMessage(BuildContext context, String text, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), backgroundColor: error ? SlColors.error : SlColors.success));
}

/// Run a command and report the outcome. Returns the response data on success.
Future<(bool, Object?)> perform(BuildContext context, WidgetRef ref, Command command, {String? success}) async {
  final result = await ref.read(actionProvider.notifier).run(command);
  if (!context.mounted) return (result is ActionSuccess, null);
  switch (result) {
    case ActionSuccess(:final data):
      if (success != null) showMessage(context, success);
      return (true, data);
    case ActionFailure(:final message):
      showMessage(context, message, error: true);
      return (false, null);
  }
}

Future<void> exportFile(BuildContext context, WidgetRef ref, Query query, String filename) async {
  final result = await ref.read(actionProvider.notifier).export(query, filename);
  if (context.mounted && result is ActionFailure) showMessage(context, result.message, error: true);
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  String action = 'Confirm',
  bool destructive = false,
}) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      icon: Icon(
        destructive ? Icons.warning_amber_rounded : Icons.help_outline,
        color: destructive ? SlColors.error : null,
      ),
      title: Text(title, textAlign: TextAlign.center),
      content: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 380), child: Text(message)),
      actions: [
        OutlinedButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(action)),
      ],
    ),
  );
  return answer ?? false;
}

/// Subscribes to live updates of [orderIds] while [child] is on screen.
class WatchOrders extends ConsumerStatefulWidget {
  const WatchOrders({super.key, required this.orderIds, required this.child});

  final Set<String> orderIds;
  final Widget child;

  @override
  ConsumerState<WatchOrders> createState() => _WatchOrdersState();
}

class _WatchOrdersState extends ConsumerState<WatchOrders> {
  RealtimeClient? _client;
  Set<String> _watched = const {};

  void _sync() {
    final next = widget.orderIds;
    _watched.difference(next).forEach((id) => _client?.unwatch(id));
    next.difference(_watched).forEach((id) => _client?.watch(id));
    _watched = {...next};
  }

  @override
  void initState() {
    super.initState();
    _client = ref.read(realtimeProvider);
    _sync();
  }

  @override
  void didUpdateWidget(WatchOrders oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    for (final id in _watched) {
      _client?.unwatch(id);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// An image stored privately, fetched through a short lived signed link.
class StoredImage extends ConsumerWidget {
  const StoredImage(this.fileId, {super.key, this.width, this.height = 120, this.openOnTap = true});

  final String? fileId;
  final double? width;
  final double height;
  final bool openOnTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget box(Widget child) => Container(
      width: width ?? height,
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: SlColors.ivory, borderRadius: BorderRadius.circular(SlRadius.medium)),
      child: child,
    );
    final id = fileId;
    if (id == null) return box(const Icon(Icons.image_not_supported_outlined, color: SlColors.muted));
    final link = ref.watch(queryProvider(Queries.fileUrl(id)));
    final url = link.hasValue ? asMap(link.value)['url'] as String? : null;
    if (url == null) {
      return box(Icon(link.hasError ? Icons.lock_outline : Icons.hourglass_empty, color: SlColors.muted));
    }
    final image = Image.network(
      url,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => const Icon(Icons.description_outlined, color: SlColors.primary),
    );
    if (!openOnTap) return box(image);
    return InkWell(
      onTap: () => showDialog<void>(
        context: context,
        builder: (context) => Dialog(
          child: InteractiveViewer(
            child: Image.network(
              url,
              errorBuilder: (_, _, _) {
                return const Padding(
                  padding: EdgeInsets.all(SlSpace.xl),
                  child: Text('This file cannot be previewed.'),
                );
              },
            ),
          ),
        ),
      ),
      child: box(image),
    );
  }
}

class PersonAvatar extends StatelessWidget {
  const PersonAvatar(this.name, {super.key, this.radius = 16});

  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final initials = name.trim().split(RegExp(r'\s+')).take(2).map((w) => w.isEmpty ? '' : w[0]).join();
    return CircleAvatar(
      radius: radius,
      backgroundColor: SlColors.blush,
      child: Text(
        initials.toUpperCase(),
        style: TextStyle(color: SlColors.primary, fontSize: radius * 0.75, fontWeight: FontWeight.w700),
      ),
    );
  }
}
