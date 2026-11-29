import 'package:flutter/material.dart';

import 'brand.dart';

/// Material names and the design pack's line icon that stands for each. Filled variants (a chosen
/// star or heart, a tick in a circle) stay as they are, because the pack only has outlines.
final Map<IconData, String> _pack = {
  Icons.accessibility_new: 'mannequin',
  Icons.add: 'plus',
  Icons.account_balance_wallet_outlined: 'wallet',
  Icons.arrow_back: 'arrow-left',
  Icons.arrow_forward: 'arrow-right',
  Icons.assignment_outlined: 'clipboard',
  Icons.assignment_turned_in_outlined: 'document-check',
  Icons.business_center_outlined: 'jacket',
  Icons.calendar_month_outlined: 'calendar',
  Icons.calendar_today_outlined: 'calendar',
  Icons.call_outlined: 'phone',
  Icons.chat_bubble_outline: 'message',
  Icons.check: 'check',
  Icons.check_circle_outline: 'check-circle',
  Icons.checkroom: 'hanger',
  Icons.close: 'x',
  Icons.content_cut: 'scissors',
  Icons.dark_mode_outlined: 'moon',
  Icons.delete_outline: 'trash',
  Icons.delivery_dining_outlined: 'bike',
  Icons.description_outlined: 'file',
  Icons.design_services_outlined: 'needle',
  Icons.download: 'download',
  Icons.dry_cleaning: 'shirt',
  Icons.edit_outlined: 'edit',
  Icons.error_outline: 'alert',
  Icons.event_available_outlined: 'calendar-check',
  Icons.event_outlined: 'calendar',
  Icons.fact_check_outlined: 'document-check',
  Icons.headset_mic_outlined: 'headset',
  Icons.help_outline: 'help',
  Icons.home_outlined: 'home',
  Icons.info_outline: 'info',
  Icons.insights_outlined: 'chart',
  Icons.inventory_2_outlined: 'package',
  Icons.language: 'globe',
  Icons.light_mode_outlined: 'sun',
  Icons.local_shipping_outlined: 'truck',
  Icons.location_on_outlined: 'location-pin',
  Icons.lock_outline: 'lock',
  Icons.logout: 'logout',
  Icons.mail_outline: 'mail',
  Icons.menu: 'menu',
  Icons.my_location: 'location',
  Icons.notifications_none: 'bell',
  Icons.payments_outlined: 'cash',
  Icons.people_outline: 'users',
  Icons.person_outline: 'user',
  Icons.phone_outlined: 'phone',
  Icons.photo_camera_outlined: 'camera',
  Icons.photo_library_outlined: 'image',
  Icons.photo_outlined: 'image',
  Icons.receipt_long_outlined: 'receipt',
  Icons.refresh: 'refresh',
  Icons.remove: 'minus',
  Icons.schedule: 'clock',
  Icons.search: 'search',
  Icons.settings_outlined: 'settings',
  Icons.shield_outlined: 'shield',
  Icons.shopping_bag_outlined: 'shopping-bag',
  Icons.shopping_cart_outlined: 'shopping-bag',
  Icons.star_border: 'star',
  Icons.star_outline: 'star',
  Icons.storefront_outlined: 'store',
  Icons.straighten: 'measure',
  Icons.tune: 'sliders',
  Icons.two_wheeler: 'bike',
  Icons.verified_user_outlined: 'shield',
  Icons.warning_amber: 'alert',
  Icons.wifi_off: 'wifi-off',
  Icons.woman: 'dress',
  Icons.workspace_premium_outlined: 'award',
  Icons.favorite_border: 'heart',
};

/// An icon in the design's style: the pack's drawing where it has one, otherwise the Material icon.
class SlGlyph extends StatelessWidget {
  const SlGlyph(this.icon, {super.key, this.size, this.color, this.semanticLabel});

  final IconData? icon;
  final double? size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final name = _pack[icon];
    if (name == null) return Icon(icon, size: size, color: color, semanticLabel: semanticLabel);
    final theme = IconTheme.of(context);
    final edge = size ?? theme.size ?? 24;
    // Like a Material icon, keeps its size where a field or button forces a larger box.
    final drawing = Center(
      widthFactor: 1,
      heightFactor: 1,
      child: SizedBox.square(
        dimension: edge,
        child: SlIcon(name, size: edge, color: color ?? theme.color),
      ),
    );
    return semanticLabel == null ? drawing : Semantics(label: semanticLabel, child: drawing);
  }
}
