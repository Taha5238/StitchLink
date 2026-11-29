import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

import '../../domain/entities.dart';
import '../view_models.dart';
import 'common.dart';

class Col {
  const Col(this.label, this.cell, {this.sort});

  final String label;
  final Widget Function(Row$ row) cell;

  /// API sort field, when the column can be sorted.
  final String? sort;

  static Col text(String label, String path, {String? sort}) => Col(label, (r) => Text(r.text(path)), sort: sort);

  static Col titled(String label, String path) => Col(label, (r) => Text(SlFormat.title(r.at(path))));

  static Col money(String label, String path, {String? sort}) =>
      Col(label, (r) => Text(SlFormat.money(r.at(path), r.text('currency', 'PKR'))), sort: sort);

  static Col date(String label, String path, {String? sort}) =>
      Col(label, (r) => Text(SlFormat.date(r.at(path))), sort: sort);

  static Col time(String label, String path, {String? sort}) =>
      Col(label, (r) => Text(SlFormat.dateTime(r.at(path))), sort: sort);

  static Col badge(String label, String path) =>
      Col(label, (r) => r.at(path) == null ? const Text('—') : SlStatusBadge(r.at(path)));

  static Col person(String label, String path, {String? subtitle, String? sort}) => Col(
    label,
    (r) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PersonAvatar(r.text(path, '?'), radius: 14),
        const SizedBox(width: SlSpace.xs),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(r.text(path)),
            if (subtitle != null)
              Text(r.text(subtitle), style: const TextStyle(fontSize: 11, color: SlColors.textSecondary)),
          ],
        ),
      ],
    ),
    sort: sort,
  );
}

class RowAction {
  const RowAction(this.label, this.icon, this.run, {this.visible});

  final String label;
  final IconData icon;
  final Future<void> Function(BuildContext context, WidgetRef ref, Row$ row) run;
  final bool Function(Row$ row)? visible;
}

class FilterOption {
  const FilterOption(this.key, this.label, this.options);

  final String key;
  final String label;
  final Map<String, String> options;
}

/// Searchable, filterable, paginated table. Becomes a card list on narrow screens.
class ResourceTable extends ConsumerStatefulWidget {
  const ResourceTable({
    super.key,
    required this.id,
    required this.query,
    required this.columns,
    this.tabs = const [],
    this.filters = const [],
    this.actions = const [],
    this.onTap,
    this.searchHint,
    this.emptyTitle = 'Nothing here yet',
    this.title,
  });

  /// Keeps search and page state separate between screens.
  final String id;
  final Query query;
  final List<Col> columns;

  /// (label, query parameters)
  final List<(String, Map<String, String>)> tabs;
  final List<FilterOption> filters;
  final List<RowAction> actions;
  final void Function(BuildContext context, Row$ row)? onTap;
  final String? searchHint;
  final String emptyTitle;
  final String? title;

  @override
  ConsumerState<ResourceTable> createState() => _ResourceTableState();
}

class _ResourceTableState extends ConsumerState<ResourceTable> {
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Query _query(ListState state) => Query(widget.query.path, {
    ...widget.query.params,
    if (widget.tabs.isNotEmpty) ...widget.tabs[state.tab].$2,
    ...state.filters,
    if (state.search.isNotEmpty) 'q': state.search,
    if (state.sort != null) 'sort': state.sort,
    'page': state.page,
  });

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(listProvider(widget.id));
    final model = ref.read(listProvider(widget.id).notifier);
    final query = _query(state);
    final page = ref.watch(pageProvider(query));

    return SlSection(
      title: widget.title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.searchHint != null || widget.filters.isNotEmpty)
            Wrap(
              spacing: SlSpace.sm,
              runSpacing: SlSpace.xs,
              children: [
                if (widget.searchHint != null)
                  SizedBox(
                    width: 320,
                    child: TextFormField(
                      initialValue: state.search,
                      decoration: InputDecoration(hintText: widget.searchHint, prefixIcon: const SlGlyph(Icons.search)),
                      onChanged: (value) {
                        _debounce?.cancel();
                        _debounce = Timer(const Duration(milliseconds: 350), () => model.search(value));
                      },
                    ),
                  ),
                for (final filter in widget.filters)
                  SizedBox(
                    width: 190,
                    child: DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: state.filters[filter.key] ?? '',
                      decoration: InputDecoration(labelText: filter.label),
                      items: [
                        const DropdownMenuItem(value: '', child: Text('All')),
                        for (final e in filter.options.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
                      ],
                      onChanged: (v) => model.filter(filter.key, v),
                    ),
                  ),
              ],
            ),
          if (widget.tabs.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: SlSpace.sm),
              child: Wrap(
                spacing: SlSpace.xs,
                runSpacing: SlSpace.xs,
                children: [
                  for (var i = 0; i < widget.tabs.length; i++)
                    ChoiceChip(
                      label: Text(widget.tabs[i].$1),
                      selected: state.tab == i,
                      onSelected: (_) => model.selectTab(i),
                    ),
                ],
              ),
            )
          else
            const SizedBox(height: SlSpace.sm),
          if (page.hasError)
            errorState(page.error!, () => ref.invalidate(pageProvider(query)))
          else if (!page.hasValue)
            const SlSkeleton(rows: 5, height: 44)
          else if (page.value!.items.isEmpty)
            SlMessageState(
              title: state.search.isNotEmpty || state.filters.isNotEmpty ? 'No results found' : widget.emptyTitle,
              message: state.search.isNotEmpty ? 'Try a different keyword.' : null,
              actionLabel: 'Refresh',
              onAction: () => ref.invalidate(pageProvider(query)),
            )
          else ...[
            LayoutBuilder(
              builder: (context, constraints) => constraints.maxWidth < 620
                  ? _cards(page.value!.items)
                  : _table(page.value!.items, constraints.maxWidth, state, model),
            ),
            _pager(page.value!, model),
          ],
        ],
      ),
    );
  }

  Widget _menu(Row$ row) {
    final visible = widget.actions.where((a) => a.visible?.call(row) ?? true).toList();
    if (visible.isEmpty) return const SizedBox(width: 40);
    return PopupMenuButton<RowAction>(
      tooltip: 'Actions',
      icon: const SlGlyph(Icons.more_vert),
      onSelected: (action) => action.run(context, ref, row),
      itemBuilder: (_) => [
        for (final action in visible)
          PopupMenuItem(
            value: action,
            child: ListTile(dense: true, leading: SlGlyph(action.icon), title: Text(action.label)),
          ),
      ],
    );
  }

  Widget _table(List<Row$> rows, double width, ListState state, ListViewModel model) {
    final sorted = widget.columns.indexWhere((c) => c.sort != null && state.sort?.replaceFirst('-', '') == c.sort);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: width),
        child: DataTable(
          showCheckboxColumn: false,
          columnSpacing: SlSpace.lg,
          horizontalMargin: SlSpace.xs,
          dataRowMaxHeight: 60,
          sortColumnIndex: sorted < 0 ? null : sorted,
          sortAscending: !(state.sort?.startsWith('-') ?? false),
          columns: [
            for (final column in widget.columns)
              DataColumn(
                label: Text(column.label, style: Theme.of(context).textTheme.titleSmall),
                onSort: column.sort == null ? null : (_, _) => model.sortBy(column.sort!),
              ),
            if (widget.actions.isNotEmpty) const DataColumn(label: Text('Action')),
          ],
          rows: [
            for (final row in rows)
              DataRow(
                onSelectChanged: widget.onTap == null ? null : (_) => widget.onTap!(context, row),
                cells: [
                  for (final column in widget.columns) DataCell(column.cell(row)),
                  if (widget.actions.isNotEmpty) DataCell(_menu(row)),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _cards(List<Row$> rows) {
    return Column(
      children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: SlSpace.xs),
            child: Card(
              child: InkWell(
                onTap: widget.onTap == null ? null : () => widget.onTap!(context, row),
                child: Padding(
                  padding: const EdgeInsets.all(SlSpace.sm),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            for (final column in widget.columns)
                              SlInfoRow(
                                column.label,
                                '',
                                trailing: Align(
                                  alignment: Alignment.centerRight,
                                  child: FittedBox(fit: BoxFit.scaleDown, child: column.cell(row)),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (widget.actions.isNotEmpty) _menu(row),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _pager(PageResult page, ListViewModel model) {
    return Padding(
      padding: const EdgeInsets.only(top: SlSpace.xs),
      child: Row(
        children: [
          Expanded(child: Text('${page.total} total', style: Theme.of(context).textTheme.bodySmall)),
          if (page.pages > 1) ...[
            IconButton(
              tooltip: 'Previous page',
              onPressed: page.page > 1 ? () => model.goTo(page.page - 1) : null,
              icon: const SlGlyph(Icons.chevron_left),
            ),
            Text('${page.page} / ${page.pages}'),
            IconButton(
              tooltip: 'Next page',
              onPressed: page.page < page.pages ? () => model.goTo(page.page + 1) : null,
              icon: const SlGlyph(Icons.chevron_right),
            ),
          ],
        ],
      ),
    );
  }
}
