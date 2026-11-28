/// Bottom navigation, home dashboard and discovery (15–18).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../domain/customer_api.dart';
import '../../presentation/common.dart';
import '../../presentation/view_models.dart';
import '../states/states.dart';

class HomeShell extends ConsumerWidget {
  const HomeShell(this.shell, {super.key});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Keeps live updates flowing while the main app is on screen.
    ref.watch(realtimeProvider);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (shell.currentIndex != 0) return shell.goBranch(0);
        await confirmExit(context);
      },
      child: Scaffold(
        body: shell,
        bottomNavigationBar: NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
            NavigationDestination(icon: Icon(Icons.search), label: 'Explore'),
            NavigationDestination(icon: Icon(Icons.receipt_long_outlined), label: 'My Orders'),
            NavigationDestination(icon: Icon(Icons.auto_awesome_outlined), label: 'AI Studio'),
            NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
          ],
        ),
      ),
    );
  }
}

/// 15.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context).textTheme;
    final session = ref.watch(sessionProvider);
    final first = session is SignedIn ? session.user.fullName.split(' ').first : '';
    final counts = ref.watch(queryProvider(Queries.notificationCounts()));
    final unread = counts.hasValue ? asMap(counts.value).number('unread') : 0;
    final addresses = ref.watch(queryProvider(Queries.addresses()));
    final rows = addresses.hasValue ? asRows(addresses.value) : const <JsonMap>[];
    final place = rows.where((a) => a.flag('is_default')).firstOrNull ?? rows.firstOrNull;
    return SlPage(
      titleWidget: const SlLogo(height: 24),
      actions: [
        IconButton(
          tooltip: 'Notifications',
          onPressed: () => context.push('/notifications'),
          icon: Badge(isLabelVisible: unread > 0, label: Text('$unread'), child: const Icon(Icons.notifications_none)),
        ),
      ],
      onRefresh: () async => ref.read(dataVersionProvider.notifier).bump(),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: SlSpace.xs,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Hi, $first 👋', style: theme.titleLarge),
                Text('Ready for your next custom fit?', style: theme.bodySmall),
              ],
            ),
            ActionChip(
              avatar: const Icon(Icons.location_on_outlined, size: 18),
              label: Text(place == null ? 'Add address' : place.text('city')),
              onPressed: () => context.push('/addresses'),
            ),
          ],
        ),
        const Gap(),
        const _Banner(),
        const Gap(),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (icon, label, route) in const [
              (Icons.content_cut, 'New\nStitching', '/book/stitching'),
              (Icons.checkroom, 'Alteration\n& Repairs', '/book/alteration'),
              (Icons.photo_camera_outlined, 'AI\nMeasurement', '/measurements/ai'),
              (Icons.person_search_outlined, 'Virtual\nTry-On', '/tryon'),
            ])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: _QuickAction(icon: icon, label: label, onTap: () => context.push(route)),
                ),
              ),
          ],
        ),
        SectionTitle('Explore Categories', action: 'See All', onAction: () => context.go('/explore')),
        const GarmentStrip(),
        SectionTitle('Active Orders', action: 'See All', onAction: () => context.go('/orders')),
        QueryView(
          Queries.orders('active'),
          skeletonRows: 2,
          builder: (context, data) {
            final orders = asRows(data).take(3);
            if (orders.isEmpty) return Text('You have no active orders.', style: theme.bodySmall);
            return SlTiles([for (final o in orders) OrderCard(o)]);
          },
        ),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(SlSpace.lg),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(SlRadius.large),
      gradient: const LinearGradient(colors: [SlColors.primaryDark, SlColors.primary]),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Custom Stitching\nMade Simple.',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(color: SlColors.onPrimary),
              ),
              const Gap(SlSpace.xxs),
              const Text('Design - Stitch - Fit - Deliver', style: TextStyle(color: SlColors.onPrimary, fontSize: 12)),
              const Gap(),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: SlColors.surface,
                  foregroundColor: SlColors.primary,
                  minimumSize: const Size(64, 40),
                ),
                onPressed: () => context.push('/book/stitching'),
                child: const Text('Start Stitching →'),
              ),
            ],
          ),
        ),
        const ExcludeSemantics(child: Icon(Icons.checkroom, size: 72, color: SlColors.onPrimary)),
      ],
    ),
  );
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: SlSpace.sm, horizontal: 2),
        child: Column(
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const Gap(SlSpace.xxs),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Garments as a horizontal strip; tapping one shows tailors for it.
class GarmentStrip extends StatelessWidget {
  const GarmentStrip({super.key});

  @override
  Widget build(BuildContext context) => QueryView(
    Queries.garments(),
    skeletonRows: 1,
    builder: (context, data) => SizedBox(
      height: 124 + MediaQuery.textScalerOf(context).scale(16),
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final g in asRows(data))
            SizedBox(
              width: 92,
              child: PickTile(
                label: g.text('name'),
                imageId: g['image_file_id'] as String?,
                icon: garmentIcon(g.text('slug')),
                onTap: () => context.push(searchRoute(garment: g)),
              ),
            ),
        ],
      ),
    ),
  );
}

String searchRoute({String? query, JsonMap? garment}) => Uri(
  path: '/search/results',
  queryParameters: {
    'q': ?query,
    if (garment != null) ...{'garment': '${garment['id']}', 'name': '${garment['name']}'},
  },
).toString();

/// 16.
class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final _text = TextEditingController();
  List<String> _recent = const [];

  @override
  void initState() {
    super.initState();
    ref.read(searchHistoryProvider).read().then((terms) {
      if (mounted) setState(() => _recent = terms);
    });
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _search(String raw) {
    final term = raw.trim();
    if (term.isEmpty) return;
    setState(() => _recent = [term, ..._recent.where((t) => t != term)].take(6).toList());
    ref.read(searchHistoryProvider).write(_recent);
    context.push(searchRoute(query: term));
  }

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Search',
    children: [
      TextField(
        controller: _text,
        textInputAction: TextInputAction.search,
        onSubmitted: _search,
        decoration: InputDecoration(
          labelText: 'Search tailors, services, designs',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: IconButton(
            tooltip: 'Search',
            onPressed: () => _search(_text.text),
            icon: const Icon(Icons.arrow_forward),
          ),
        ),
      ),
      if (_recent.isNotEmpty) ...[
        SectionTitle(
          'Recent Searches',
          action: 'Clear All',
          onAction: () {
            setState(() => _recent = const []);
            ref.read(searchHistoryProvider).write(const []);
          },
        ),
        Wrap(
          spacing: SlSpace.xs,
          children: [
            for (final term in _recent)
              ActionChip(
                avatar: const Icon(Icons.history, size: 16),
                label: Text(term),
                onPressed: () => _search(term),
              ),
          ],
        ),
      ],
      const SectionTitle('Popular Searches'),
      QueryView(
        Queries.categories(),
        skeletonRows: 1,
        builder: (context, data) => Wrap(
          spacing: SlSpace.xs,
          children: [
            for (final c in asRows(data))
              ActionChip(label: Text(c.text('name')), onPressed: () => _search(c.text('name'))),
          ],
        ),
      ),
      const SectionTitle('Explore Categories'),
      const GarmentStrip(),
      const Gap(),
      OutlinedButton.icon(
        onPressed: () => context.push(searchRoute()),
        icon: const Icon(Icons.storefront_outlined),
        label: const Text('Browse All Tailors'),
      ),
    ],
  );
}

/// Choices of the filter sheet.
class TailorFilter {
  const TailorFilter({this.distanceKm, this.minRating, this.price, this.specializations = const {}});

  final double? distanceKm;
  final double? minRating;
  final RangeValues? price;
  final Set<String> specializations;

  Map<String, Object?> params() => {
    'max_distance_km': ?distanceKm?.round(),
    'min_rating': ?minRating,
    'min_price': ?price?.start.round(),
    'max_price': ?price?.end.round(),
    if (specializations.isNotEmpty) 'specialization': specializations.toList()..sort(),
  };
}

const specializationNames = {
  'mens_wear': "Men's Wear",
  'womens_wear': "Women's Wear",
  'kids_wear': "Kids' Wear",
  'formal_wear': 'Formal Wear',
  'party_wear': 'Party Wear',
  'bridal_wear': 'Bridal Wear',
  'casual_wear': 'Casual Wear',
  'uniforms': 'Uniforms',
  'custom_stitching': 'Custom Stitching',
  'alterations': 'Alterations',
};

const _sorts = {'recommended': 'Recommended', 'nearby': 'Nearby', 'top_rated': 'Top Rated', 'price': 'Price'};

/// 17 (and 148 when nothing matches).
class SearchResultsPage extends ConsumerStatefulWidget {
  const SearchResultsPage({super.key, this.query, this.garmentId, this.garmentName});

  final String? query;
  final String? garmentId;
  final String? garmentName;

  @override
  ConsumerState<SearchResultsPage> createState() => _SearchResultsPageState();
}

class _SearchResultsPageState extends ConsumerState<SearchResultsPage> {
  String _sort = 'recommended';
  TailorFilter _filter = const TailorFilter();

  Future<void> _openFilter() async {
    final next = await showSlSheet<TailorFilter>(
      context,
      (_) => FilterSheet(initial: _filter, hasLocation: ref.read(locationProvider) != null),
    );
    if (next != null && mounted) setState(() => _filter = next);
  }

  Future<void> _sortBy(String value) async {
    if (value == 'nearby' && ref.read(locationProvider) == null) {
      final problem = await ref.read(locationProvider.notifier).request();
      if (!mounted) return;
      if (problem != null) return showMessage(context, problem, error: true);
    }
    setState(() => _sort = value);
  }

  @override
  Widget build(BuildContext context) {
    final at = ref.watch(locationProvider);
    final query = Queries.workshops({
      'q': ?widget.query,
      'garment_type_id': ?widget.garmentId,
      'sort': _sort,
      'lat': ?at?.$1,
      'lng': ?at?.$2,
      ..._filter.params(),
    });
    final subject = widget.query ?? widget.garmentName;
    return SlPage(
      title: subject == null ? 'Tailors' : 'Tailors for “$subject”',
      children: [
        Row(
          children: [
            Expanded(
              child: DropdownButton<String>(
                value: _sort,
                isExpanded: true,
                underline: const SizedBox.shrink(),
                items: [
                  for (final MapEntry(:key, :value) in _sorts.entries)
                    DropdownMenuItem(
                      value: key,
                      child: Text('Sort: $value', overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => _sortBy(v!),
              ),
            ),
            IconButton.outlined(tooltip: 'Filter tailors', onPressed: _openFilter, icon: const Icon(Icons.tune)),
          ],
        ),
        PagedView(
          query,
          header: (context, result) => Padding(
            padding: const EdgeInsets.only(bottom: SlSpace.xs),
            child: Text(
              '${result.total} ${result.total == 1 ? 'Tailor' : 'Tailors'} Found',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          empty: SlMessageState(
            title: 'No Results Found',
            message: 'Try a different search or remove some filters.',
            icon: Icons.search_off,
            actionLabel: 'Clear Filters',
            onAction: () => setState(() => _filter = const TailorFilter()),
          ),
          itemBuilder: (context, row) => TailorCard(row),
        ),
      ],
    );
  }
}

/// 18.
class FilterSheet extends StatefulWidget {
  const FilterSheet({super.key, required this.initial, required this.hasLocation});

  final TailorFilter initial;
  final bool hasLocation;

  @override
  State<FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<FilterSheet> {
  static const _priceLimit = RangeValues(0, 20000);

  late double? _distance = widget.initial.distanceKm;
  late double? _rating = widget.initial.minRating;
  late RangeValues _price = widget.initial.price ?? _priceLimit;
  late final Set<String> _specializations = {...widget.initial.specializations};

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('Filter Tailors', style: theme.titleLarge)),
            TextButton(onPressed: () => Navigator.pop(context, const TailorFilter()), child: const Text('Reset')),
          ],
        ),
        if (widget.hasLocation) ...[
          SlInfoRow('Distance', _distance == null ? 'Any' : 'Within ${_distance!.round()} km'),
          Slider(
            value: _distance ?? 30,
            min: 1,
            max: 30,
            divisions: 29,
            label: '${(_distance ?? 30).round()} km',
            onChanged: (v) => setState(() => _distance = v >= 30 ? null : v),
          ),
        ] else
          Text('Allow location access to filter by distance.', style: theme.bodySmall),
        Text('Minimum Rating', style: theme.titleSmall),
        const Gap(SlSpace.xs),
        SlChoices<double>(
          options: {0.0: 'Any', 4.0: '4.0+', 4.5: '4.5+', 4.8: '4.8+'},
          value: _rating ?? 0,
          onChanged: (v) => setState(() => _rating = v == 0 ? null : v),
        ),
        const Gap(),
        SlInfoRow('Price Range (Stitching)', '${money(_price.start.round())} – ${money(_price.end.round())}'),
        RangeSlider(
          values: _price,
          min: _priceLimit.start,
          max: _priceLimit.end,
          divisions: 40,
          onChanged: (v) => setState(() => _price = v),
        ),
        Text('Specialization', style: theme.titleSmall),
        for (final MapEntry(:key, :value) in specializationNames.entries)
          CheckboxListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(value),
            value: _specializations.contains(key),
            onChanged: (on) => setState(() => on! ? _specializations.add(key) : _specializations.remove(key)),
          ),
        const Gap(),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            TailorFilter(
              distanceKm: _distance,
              minRating: _rating,
              price: _price == _priceLimit ? null : _price,
              specializations: _specializations,
            ),
          ),
          child: const Text('Apply Filters'),
        ),
      ],
    );
  }
}
