/// Tailor profile (19), also shown as the tailor of an order (58, 88).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../domain/customer_api.dart';
import '../../presentation/common.dart';
import '../../presentation/view_models.dart';
import '../chat/chat_pages.dart';

const _weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

class TailorPage extends ConsumerStatefulWidget {
  const TailorPage(this.workshopId, {super.key, this.orderId});

  final String workshopId;

  /// Set when opened from an order: chat goes to that order's conversation.
  final String? orderId;

  @override
  ConsumerState<TailorPage> createState() => _TailorPageState();
}

class _TailorPageState extends ConsumerState<TailorPage> {
  int _tab = 0;

  Future<void> _chat() async {
    var orderId = widget.orderId;
    if (orderId == null) {
      final result = await ref.read(actionProvider.notifier).read(Queries.orders('active'));
      if (!mounted) return;
      if (result case ActionSuccess(:final data)) {
        orderId = asRows(data).where((o) => o['workshop_id'] == widget.workshopId).firstOrNull?['id'] as String?;
      }
    }
    if (!mounted) return;
    if (orderId == null) {
      return showMessage(context, 'Chat opens once you have an order with this tailor.', error: true);
    }
    await openOrderChat(context, ref, orderId, role: 'tailor');
  }

  @override
  Widget build(BuildContext context) {
    final at = ref.watch(locationProvider);
    final query = Queries.workshop(widget.workshopId, at);
    final value = ref.watch(queryProvider(query));
    final shop = value.hasValue ? asMap(value.value) : null;
    final fromOrder = widget.orderId != null;
    return SlPage(
      title: fromOrder ? 'Tailor Information' : (shop?.text('name') ?? 'Tailor'),
      actions: [
        if (shop != null)
          IconButton(
            tooltip: 'Share tailor',
            onPressed: () => useDevice(
              context,
              () => ref
                  .read(deviceProvider)
                  .shareText('${shop.text('name')} on StitchLink — ${shop.text('area')}, ${shop.text('city')}'),
            ),
            icon: const SlGlyph(Icons.share_outlined),
          ),
      ],
      bottom: shop == null
          ? null
          : Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _chat,
                    icon: const SlGlyph(Icons.chat_bubble_outline),
                    label: const Text('Chat'),
                  ),
                ),
                const Gap(),
                Expanded(
                  child: FilledButton(
                    onPressed: shop.flag('accepting_orders')
                        ? () => context.push('/book/service?workshop=${widget.workshopId}')
                        : null,
                    child: Text(shop.flag('accepting_orders') ? 'Book Service' : 'Not Accepting'),
                  ),
                ),
              ],
            ),
      children: [
        if (shop == null)
          value.hasError ? errorState(value.error!, () => ref.invalidate(queryProvider(query))) : const SlSkeleton()
        else ...[
          StoredImage(
            shop['cover_file_id'] as String?,
            width: double.infinity,
            height: 160,
            radius: SlRadius.large,
            placeholder: Icons.storefront,
          ),
          const Gap(),
          _Header(shop),
          const Gap(),
          if (fromOrder) _Contact(shop, onChat: _chat),
          SlChoices<int>(
            row: true,
            options: const {0: 'Overview', 1: 'Portfolio', 2: 'Reviews', 3: 'Info'},
            value: _tab,
            onChanged: (v) => setState(() => _tab = v),
          ),
          const Gap(),
          switch (_tab) {
            0 => _Overview(shop),
            1 => _Portfolio(shop.rows('portfolio')),
            2 => _Reviews(widget.workshopId),
            _ => _Info(shop),
          },
        ],
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.shop);

  final JsonMap shop;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StoredImage(shop['logo_file_id'] as String?, height: 64, radius: 32, placeholder: Icons.content_cut),
        const Gap(),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(child: Text(shop.text('name'), style: theme.titleLarge)),
                  if (shop.flag('verified')) ...[
                    const Gap(SlSpace.xxs),
                    const SlGlyph(Icons.verified, color: SlColors.primary, semanticLabel: 'Verified'),
                  ],
                ],
              ),
              Rating(shop['rating_avg'], shop['rating_count']),
              Text(
                [
                  if (shop['distance_km'] != null) '${shop['distance_km']} km',
                  shop.text('area'),
                  shop.text('city'),
                ].join(' • '),
                style: theme.bodySmall,
              ),
              const Gap(SlSpace.xxs),
              Wrap(
                spacing: SlSpace.xxs,
                runSpacing: SlSpace.xxs,
                children: [
                  for (final s in shop.strings('specializations')) Tag(specializationNames[s] ?? SlFormat.title(s)),
                ],
              ),
            ],
          ),
        ),
        FavoriteButton('${shop['id']}', initial: shop.flag('is_favorite')),
      ],
    );
  }
}

class _Contact extends ConsumerWidget {
  const _Contact(this.shop, {required this.onChat});

  final JsonMap shop;
  final VoidCallback onChat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = shop['phone'] as String?;
    final lat = shop['latitude'];
    final lng = shop['longitude'];
    Widget button(IconData icon, String label, VoidCallback? onTap) => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: SlSpace.xxs),
        child: OutlinedButton(
          onPressed: onTap,
          child: Column(mainAxisSize: MainAxisSize.min, children: [SlGlyph(icon, size: 20), Text(label)]),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: SlSpace.sm),
      child: Row(
        children: [
          button(Icons.chat_bubble_outline, 'Chat', onChat),
          button(
            Icons.call_outlined,
            'Call',
            phone == null ? null : () => useDevice(context, () => ref.read(deviceProvider).call(phone)),
          ),
          button(
            Icons.location_on_outlined,
            'Navigate',
            lat == null
                ? null
                : () => useDevice(
                    context,
                    () => ref.read(deviceProvider).open('https://www.google.com/maps/search/?api=1&query=$lat,$lng'),
                  ),
          ),
        ],
      ),
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview(this.shop);

  final JsonMap shop;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SectionTitle('About'),
      Text(shop.text('description', 'This tailor has not written a description yet.')),
      const Gap(),
      Wrap(
        spacing: SlSpace.md,
        runSpacing: SlSpace.xs,
        children: [
          _Fact(Icons.workspace_premium_outlined, '${shop.number('experience_years')}+ Years Experience'),
          _Fact(Icons.shopping_bag_outlined, '${shop.number('completed_orders')} Orders'),
          if (shop['starting_price'] != null)
            _Fact(
              Icons.payments_outlined,
              'Price Range: ${money(shop['starting_price'])} – ${money(shop['max_price'])}',
            ),
          if (shop['min_days'] != null)
            _Fact(Icons.schedule, 'Turnaround: ${shop['min_days']} – ${shop['max_days']} Days'),
          _Fact(Icons.home_outlined, shop.flag('home_fitting') ? 'Home fitting available' : 'Fitting at the shop'),
        ],
      ),
      const SectionTitle('Services & Pricing'),
      for (final s in shop.rows('services').where((s) => s.flag('is_active')))
        SlInfoRow(s.text('service_name'), money(s['price'])),
    ],
  );
}

class _Fact extends StatelessWidget {
  const _Fact(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      SlGlyph(icon, size: 20, color: Theme.of(context).colorScheme.primary),
      const Gap(SlSpace.xs),
      Flexible(child: Text(text, style: Theme.of(context).textTheme.bodySmall)),
    ],
  );
}

class _Portfolio extends StatelessWidget {
  const _Portfolio(this.items);

  final List<JsonMap> items;

  @override
  Widget build(BuildContext context) => items.isEmpty
      ? const SlMessageState(title: 'No portfolio yet', icon: Icons.photo_library_outlined)
      : Wrap(
          spacing: SlSpace.xs,
          runSpacing: SlSpace.xs,
          children: [
            for (final item in items) StoredImage(item['file_id'] as String?, width: 108, height: 108, openOnTap: true),
          ],
        );
}

class _Reviews extends StatelessWidget {
  const _Reviews(this.workshopId);

  final String workshopId;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      QueryView(
        Queries.workshopSummary(workshopId),
        skeletonRows: 1,
        builder: (context, data) {
          final summary = asMap(data);
          return SlSection(
            child: Row(
              children: [
                Text('${summary['average']}', style: Theme.of(context).textTheme.displaySmall),
                const Gap(),
                Expanded(child: Text('${summary['count']} reviews')),
              ],
            ),
          );
        },
      ),
      const Gap(),
      PagedView(
        Queries.workshopReviews(workshopId),
        empty: const SlMessageState(title: 'No reviews yet', icon: Icons.star_border),
        itemBuilder: (context, r) => SlSection(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(r.text('author_name', 'Customer'))),
                  Stars(r.number('rating').toInt(), size: 16),
                ],
              ),
              if (r['comment'] != null) Text('${r['comment']}'),
              Text(SlFormat.date(r['created_at']), style: Theme.of(context).textTheme.bodySmall),
              if (r['response'] != null) ...[
                const Gap(SlSpace.xs),
                Text('Reply: ${r['response']}', style: Theme.of(context).textTheme.bodySmall),
              ],
            ],
          ),
        ),
      ),
    ],
  );
}

class _Info extends StatelessWidget {
  const _Info(this.shop);

  final JsonMap shop;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SlInfoRow('Address', shop.text('address')),
      SlInfoRow('Business type', SlFormat.title(shop['business_type'])),
      const SectionTitle('Working Hours'),
      for (final h in shop.rows('hours'))
        SlInfoRow(
          _weekdays[h.number('weekday').toInt() % 7],
          h.flag('is_open') ? slotText(h['opens'], h['closes']) : 'Closed',
        ),
      if (shop.rows('upcoming_closures').isNotEmpty) const SectionTitle('Upcoming Closures'),
      for (final c in shop.rows('upcoming_closures'))
        SlInfoRow(c.text('title'), '${SlFormat.date(c['start_date'])} – ${SlFormat.date(c['end_date'])}'),
    ],
  );
}
