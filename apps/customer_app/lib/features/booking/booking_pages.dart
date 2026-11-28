/// Booking introductions (20, 39, 59), the flow frame, review and price (52–55, 67, 68).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../domain/customer_api.dart';
import '../../presentation/common.dart';
import '../../presentation/view_models.dart';
import 'booking_model.dart';
import 'booking_steps.dart';

/// 39 and 59.
class BookingIntroPage extends ConsumerWidget {
  const BookingIntroPage(this.orderType, {super.key});

  final String orderType;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stitching = orderType == 'stitching';
    final theme = Theme.of(context).textTheme;
    final points = stitching
        ? const [
            (Icons.palette_outlined, 'Choose your design & fabric'),
            (Icons.straighten, 'Use saved or AI measurements'),
            (Icons.person_search_outlined, 'Get matched with the best tailor'),
            (Icons.local_shipping_outlined, 'Track your order till delivery'),
          ]
        : const [
            (Icons.verified_outlined, 'Resize & perfect fit'),
            (Icons.content_cut, 'Shorten, lengthen, or adjust'),
            (Icons.build_outlined, 'Repairs & restyling'),
            (Icons.home_outlined, 'Convenient pickup & delivery'),
          ];
    return SlPage(
      titleWidget: const SlLogo(height: 24),
      bottom: SlSubmitButton(
        stitching ? 'Start New Stitching' : 'Start Alteration',
        icon: Icons.arrow_forward,
        onPressed: () {
          ref.read(bookingProvider.notifier).start(orderType);
          context.push('/book/flow');
        },
      ),
      children: [
        Text(
          stitching ? 'New Stitching' : 'Garment Alteration\nMade Easy',
          style: theme.headlineMedium?.copyWith(color: SlColors.primaryDark),
          textAlign: TextAlign.center,
        ),
        const Gap(),
        Text(
          stitching
              ? 'Get a brand-new outfit stitched exactly the way you want — with your measurements, style and fabric.'
              : 'Adjust, resize, or repair your existing outfits with expert tailors.',
          textAlign: TextAlign.center,
        ),
        const Gap(SlSpace.lg),
        CircleAvatar(
          radius: 72,
          backgroundColor: SlColors.blush,
          child: Icon(stitching ? Icons.checkroom : Icons.content_cut, size: 72, color: SlColors.primary),
        ),
        const Gap(SlSpace.lg),
        SlTiles([for (final (icon, text) in points) SlTile(title: text, icon: icon)]),
      ],
    );
  }
}

/// 20: book from a tailor's profile.
class BookServicePage extends ConsumerStatefulWidget {
  const BookServicePage({super.key, this.workshopId});

  final String? workshopId;

  @override
  ConsumerState<BookServicePage> createState() => _BookServicePageState();
}

class _BookServicePageState extends ConsumerState<BookServicePage> {
  String _type = 'stitching';
  JsonMap? _garment;

  @override
  Widget build(BuildContext context) {
    final id = widget.workshopId;
    final shopValue = id == null ? null : ref.watch(queryProvider(Queries.workshop(id)));
    final shop = shopValue != null && shopValue.hasValue ? asMap(shopValue.value) : null;
    final ready = _garment != null && (id == null || shop != null);
    return SlPage(
      title: 'Book a Service',
      bottom: SlSubmitButton(
        'Continue',
        onPressed: ready
            ? () {
                ref.read(bookingProvider.notifier).start(_type, workshop: shop, garment: _garment);
                context.push('/book/flow');
              }
            : null,
      ),
      children: [
        const SlSteps(['Service', 'Details', 'Confirm'], current: 0),
        SlChoices<String>(
          options: const {'stitching': 'New Stitching', 'alteration': 'Alteration'},
          value: _type,
          onChanged: (v) => setState(() {
            _type = v;
            _garment = null;
          }),
        ),
        const SectionTitle('Select Garment Type'),
        QueryView(
          Queries.garments(_type),
          builder: (context, data) {
            // Only garments this tailor actually offers.
            final offered = shop
                ?.rows('services')
                .where((s) => s['order_type'] == _type && s.flag('is_active'))
                .map((s) => s['garment_type_id'])
                .toSet();
            final garments = asRows(data).where((g) => offered == null || offered.contains(g['id'])).toList();
            if (garments.isEmpty) {
              return const SlMessageState(title: 'This tailor does not offer this service');
            }
            return SlGrid(
              minWidth: 100,
              spacing: SlSpace.xs,
              children: [
                for (final g in garments)
                  PickTile(
                    label: g.text('name'),
                    imageId: g['image_file_id'] as String?,
                    icon: garmentIcon(g.text('slug')),
                    selected: _garment?['id'] == g['id'],
                    onTap: () => setState(() => _garment = g),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class BookingFlowPage extends ConsumerWidget {
  const BookingFlowPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(bookingProvider);
    final booking = ref.read(bookingProvider.notifier);
    final (title, subtitle) = stepHeading(draft);
    final review = draft.step == BookingStep.review;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !booking.back()) context.leave();
      },
      child: SlPage(
        onBack: () {
          if (!booking.back()) context.leave();
        },
        bottom: review
            ? _ConfirmButton(draft)
            : SlSubmitButton(
                draft.step == BookingStep.preview ? 'Use This Design' : 'Continue',
                onPressed: () {
                  final problem = booking.next();
                  if (problem != null) showMessage(context, problem, error: true);
                },
              ),
        children: [
          Text(title, style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
          const Gap(SlSpace.xxs),
          Text(subtitle, style: Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.center),
          const Gap(SlSpace.md),
          review ? const _Review() : const BookingStepBody(),
        ],
      ),
    );
  }
}

/// 52 and 67.
class _Review extends ConsumerStatefulWidget {
  const _Review();

  @override
  ConsumerState<_Review> createState() => _ReviewState();
}

class _ReviewState extends ConsumerState<_Review> {
  late final _coupon = TextEditingController(text: ref.read(bookingProvider).coupon);

  @override
  void dispose() {
    _coupon.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(bookingProvider);
    final booking = ref.read(bookingProvider.notifier);
    final quote = ref.watch(quoteProvider);
    final platform = ref.watch(platformProvider);
    final methods = platform.hasValue ? platform.value!.strings('payment_methods') : [d.paymentMethod];

    Widget row(String label, String value, IconData icon, BookingStep step) => SlTile(
      title: label,
      subtitle: value,
      icon: icon,
      trailing: IconButton(
        tooltip: 'Edit $label',
        onPressed: () => booking.edit(step),
        icon: const Icon(Icons.edit_outlined),
      ),
    );

    final pickup = switch (d.pickupMethod) {
      'self' => 'Self drop-off',
      'not_required' => 'Not required',
      _ =>
        'Doorstep Pickup • ${d.pickupDate == null ? '' : SlFormat.date(isoDate(d.pickupDate!))} '
            '${slotText(d.slotStart, d.slotEnd)}',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SlTiles([
          row(
            '${d.garment?['name'] ?? ''}',
            d.stitching ? 'Custom Stitching' : 'Alteration',
            garmentIcon('${d.garment?['slug']}'),
            BookingStep.category,
          ),
          if (d.stitching) ...[
            row('Fabric & Design', designSummary(d), Icons.palette_outlined, BookingStep.design),
            row('Measurements', '${d.profile?['name'] ?? '—'}', Icons.straighten, BookingStep.measurements),
            row(
              'Instructions',
              d.instructions.isEmpty ? 'None' : d.instructions,
              Icons.notes,
              BookingStep.instructions,
            ),
          ] else ...[
            row(
              'Alteration Type',
              d.options.values.map((o) => o['name']).join(', '),
              Icons.content_cut,
              BookingStep.alterationType,
            ),
            row('Instructions', d.designNotes, Icons.notes, BookingStep.describe),
          ],
          row('Tailor', '${d.workshop?['name'] ?? 'Auto assign'}', Icons.storefront_outlined, BookingStep.tailor),
          row('Pickup', pickup, Icons.local_shipping_outlined, BookingStep.pickup),
          row(
            'Deadline',
            d.dueDate == null ? 'Earliest available' : SlFormat.date(isoDate(d.dueDate!)),
            Icons.event_outlined,
            BookingStep.deadline,
          ),
        ]),
        const SectionTitle('Delivery'),
        SlChoices<String>(
          options: const {'doorstep': 'Doorstep Delivery', 'self': 'Collect from Tailor'},
          value: d.deliveryMethod,
          onChanged: (v) => booking.update((x) => x.copyWith(deliveryMethod: v)),
        ),
        if (d.deliveryMethod == 'doorstep') ...[
          const Gap(SlSpace.xs),
          QueryView(
            Queries.addresses(),
            skeletonRows: 1,
            builder: (context, data) {
              final rows = asRows(data);
              final preferred = rows.where((a) => a.flag('is_default')).firstOrNull ?? rows.firstOrNull;
              if (d.pickupAddress == null && preferred != null) {
                WidgetsBinding.instance.addPostFrameCallback(
                  (_) => booking.update((x) => x.copyWith(pickupAddress: preferred)),
                );
              }
              return DropdownButtonFormField<String>(
                key: ValueKey(d.pickupAddress?['id']),
                initialValue: d.pickupAddress?['id'] as String?,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Delivery address'),
                items: [
                  for (final a in rows)
                    DropdownMenuItem(
                      value: '${a['id']}',
                      child: Text('${a['title']} — ${addressText(a)}', overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (id) =>
                    booking.update((x) => x.copyWith(pickupAddress: rows.firstWhere((a) => a['id'] == id))),
              );
            },
          ),
        ],
        const SectionTitle('Payment Method'),
        SlChoices<String>(
          options: {for (final m in methods) m: paymentName(m)},
          value: d.paymentMethod,
          onChanged: (v) => booking.update((x) => x.copyWith(paymentMethod: v)),
        ),
        const Gap(),
        TextField(
          controller: _coupon,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            labelText: 'Coupon code (optional)',
            suffixIcon: TextButton(
              onPressed: () => booking.update((x) => x.copyWith(coupon: _coupon.text.trim())),
              child: const Text('Apply'),
            ),
          ),
        ),
        const Gap(),
        if (quote.hasError)
          errorState(quote.error!, () => ref.invalidate(quoteProvider))
        else
          SlTile(
            title: 'Estimated Price',
            subtitle: 'View price details',
            icon: Icons.receipt_long_outlined,
            trailing: Text(
              quote.hasValue ? money(quote.value!['total']) : '…',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            onTap: () => context.push('/book/price'),
          ),
      ],
    );
  }
}

String paymentName(String method) => switch (method) {
  'cash_on_delivery' => 'Cash on Delivery',
  'jazzcash' => 'JazzCash',
  'easypaisa' => 'Easypaisa',
  'bank_transfer' => 'Bank Transfer',
  _ => SlFormat.title(method),
};

/// 54: confirm, create the order, then start an online payment if one was chosen.
class _ConfirmButton extends ConsumerWidget {
  const _ConfirmButton(this.draft);

  final BookingDraft draft;

  Future<void> _confirm(BuildContext context, WidgetRef ref, JsonMap quote) async {
    final yes = await showSlSheet<bool>(
      context,
      (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(Icons.assignment_turned_in_outlined, size: 56, color: SlColors.primary),
          const Gap(),
          Text('Confirm Order?', style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
          const Gap(SlSpace.xs),
          Text('Are you sure you want to place this ${draft.orderType} order?', textAlign: TextAlign.center),
          const Gap(),
          SlInfoRow('Garment', '${draft.garment?['name']}'),
          SlInfoRow('Tailor', '${draft.workshop?['name'] ?? 'Auto assign'}'),
          SlInfoRow(
            'Deadline',
            SlFormat.date(draft.dueDate == null ? quote['estimated_due_date'] : isoDate(draft.dueDate!)),
          ),
          SlInfoRow('Total Amount', money(quote['total']), emphasise: true),
          SlInfoRow('Payment', paymentName(draft.paymentMethod)),
          const Gap(),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Confirm & Place Order')),
          const Gap(SlSpace.xs),
          OutlinedButton(onPressed: () => Navigator.pop(context, false), child: const Text('Edit Order')),
        ],
      ),
    );
    if (yes != true || !context.mounted) return;
    final (ok, data) = await perform(context, ref, Commands.createOrder(draft.orderBody, draft.submitKey));
    if (!ok || !context.mounted) return;
    final orderId = '${asMap(data)['id']}';
    // The order exists now; paying online can be retried from its details.
    if (draft.paymentMethod != 'cash_on_delivery') {
      await startPayment(context, ref, orderId, draft.paymentMethod);
    }
    if (context.mounted) context.go('/orders/$orderId/placed');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quote = ref.watch(quoteProvider);
    return SlSubmitButton(
      'Confirm Order',
      icon: Icons.arrow_forward,
      busy: ref.watch(actionProvider),
      onPressed: quote.hasValue && !quote.hasError ? () => _confirm(context, ref, quote.value!) : null,
    );
  }
}

/// Opens the payment provider's checkout for an order.
Future<void> startPayment(BuildContext context, WidgetRef ref, String orderId, String method) async {
  final (ok, data) = await perform(context, ref, Commands.pay(orderId, method, 'pay-$orderId-$method'));
  if (!ok || !context.mounted) return;
  final url = asMap(data)['checkout_url'] as String?;
  if (url != null) await useDevice(context, () => ref.read(deviceProvider).open(url));
}

/// 53.
class PriceDetailsPage extends ConsumerWidget {
  const PriceDetailsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(bookingProvider);
    final quote = ref.watch(quoteProvider);
    return SlPage(
      title: 'Price Details',
      bottom: SlSubmitButton('Back to Review', onPressed: () => context.leave()),
      children: [
        if (quote.hasError)
          errorState(quote.error!, () => ref.invalidate(quoteProvider))
        else if (!quote.hasValue)
          const SlSkeleton()
        else ...[
          SlTile(title: '${draft.garment?['name']}', subtitle: designSummary(draft), icon: Icons.checkroom),
          const SectionTitle('Price Breakdown'),
          PriceRows(quote.value!),
          const Gap(),
          const SlTile(title: 'Final price may vary if design or measurements are updated.', icon: Icons.info_outline),
        ],
      ],
    );
  }
}

/// The server's price lines, shared by quotes, order details and receipts.
class PriceRows extends StatelessWidget {
  const PriceRows(this.price, {super.key});

  final JsonMap price;

  @override
  Widget build(BuildContext context) => SlSection(
    child: Column(
      children: [
        SlInfoRow('Charges', money(price['subtotal'])),
        if (price.number('design_customization') > 0)
          SlInfoRow('Includes design customization', money(price['design_customization'])),
        if (price.number('urgency_fee') > 0) SlInfoRow('Urgency', money(price['urgency_fee'])),
        if (price.number('pickup_fee') > 0) SlInfoRow('Pickup Service', money(price['pickup_fee'])),
        if (price.number('delivery_fee') > 0) SlInfoRow('Delivery', money(price['delivery_fee'])),
        if (price.number('tax') > 0) SlInfoRow('Tax', money(price['tax'])),
        if (price.number('discount') > 0) SlInfoRow('Discount', '- ${money(price['discount'])}'),
        const Divider(),
        SlInfoRow('Total Amount', money(price['total']), emphasise: true),
      ],
    ),
  );
}

/// 55 and 68.
class OrderPlacedPage extends ConsumerWidget {
  const OrderPlacedPage(this.orderId, {super.key});

  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(queryProvider(Queries.order(orderId)));
    final order = value.hasValue ? asMap(value.value) : null;
    final alteration = order?['order_type'] == 'alteration';
    return SlPage(
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            onPressed: () {
              context.go('/orders');
              unawaited(context.push('/orders/$orderId'));
            },
            child: const Text('View My Order'),
          ),
          const Gap(SlSpace.xs),
          OutlinedButton(onPressed: () => context.go('/home'), child: const Text('Back to Home')),
        ],
      ),
      children: [
        SlResult(
          title: alteration ? 'Alteration Order Placed Successfully!' : 'Order Placed Successfully!',
          message: 'Your request has been submitted and is being processed.',
        ),
        if (order == null)
          value.hasError
              ? errorState(value.error!, () => ref.invalidate(queryProvider(Queries.order(orderId))))
              : const SlSkeleton(rows: 2)
        else ...[
          SlTile(
            title: 'Order ID',
            subtitle: order.text('code'),
            icon: Icons.tag,
            trailing: IconButton(
              tooltip: 'Copy order ID',
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: order.text('code')));
                if (context.mounted) showMessage(context, 'Order ID copied');
              },
              icon: const Icon(Icons.copy),
            ),
          ),
          const Gap(),
          if (order['workshop_id'] == null)
            SlTile(
              title: "We'll notify you once a tailor is assigned.",
              icon: Icons.hourglass_empty,
              onTap: () => context.push('/orders/$orderId/assignment'),
            ),
          if (order['pickup_date'] != null)
            SlInfoRow(
              'Pickup',
              '${SlFormat.date(order['pickup_date'])} ${slotText(order['pickup_slot_start'], order['pickup_slot_end'])}',
            ),
          SlInfoRow('Estimated Delivery', SlFormat.date(order['due_date'])),
          if (order['workshop_name'] != null) SlInfoRow('Tailor', order.text('workshop_name')),
          SlInfoRow('Total', money(order['total']), emphasise: true),
        ],
      ],
    );
  }
}
