/// Platform settings and catalogue configuration (101–110).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

import '../domain/admin_api.dart';
import '../domain/entities.dart';
import '../presentation/widgets/charts.dart';
import '../presentation/widgets/common.dart';
import '../presentation/widgets/form_dialog.dart';
import '../presentation/widgets/resource_table.dart';

const settingsTabs = [
  ('Overview', '/settings'),
  ('Business', '/settings/business'),
  ('Categories', '/settings/categories'),
  ('Services', '/settings/services'),
  ('Catalogue Options', '/settings/options'),
  ('Pricing & Fees', '/settings/pricing'),
  ('Commission', '/settings/commission'),
  ('Tax & Payments', '/settings/payments'),
  ('Locations', '/settings/locations'),
  ('Hours & Holidays', '/settings/hours'),
  ('App & Maintenance', '/settings/app'),
];

/// A switch that saves immediately.
class SettingSwitch extends ConsumerWidget {
  const SettingSwitch({super.key, required this.label, required this.value, required this.command, this.subtitle});

  final String label;
  final String? subtitle;
  final bool value;
  final Command Function(bool on) command;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    subtitle: subtitle == null ? null : Text(subtitle!),
    value: value,
    onChanged: (on) => perform(context, ref, command(on), success: 'Saved.'),
  );
}

/// List with add, edit and delete for a configuration collection.
class CrudSection extends StatelessWidget {
  const CrudSection({
    super.key,
    required this.id,
    required this.path,
    required this.noun,
    required this.columns,
    required this.fields,
    this.params = const {},
    this.searchable = true,
    this.filters = const [],
    this.transform,
    this.rowTitle = 'name',
    this.canDelete = true,
  });

  final String id;
  final String path;
  final String noun;
  final List<Col> columns;
  final List<Field> Function(Row$? row) fields;
  final Map<String, dynamic> params;
  final bool searchable;
  final List<FilterOption> filters;
  final bool canDelete;
  final String rowTitle;

  /// Adjusts the form values before they are sent; receives the edited row.
  final Map<String, dynamic> Function(Map<String, dynamic> body, Row$? row)? transform;

  Future<void> _edit(BuildContext context, Row$? row) => showFormDialog(
    context,
    title: '${row == null ? 'Add' : 'Edit'} $noun',
    fields: fields(row),
    submit: (body) {
      final data = transform?.call(body, row) ?? body;
      return row == null ? Commands.create(path, data) : Commands.replace(path, '${row['id']}', data);
    },
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: () => _edit(context, null),
            icon: const SlGlyph(Icons.add),
            label: Text('Add $noun'),
          ),
        ),
        const SizedBox(height: SlSpace.sm),
        ResourceTable(
          id: id,
          query: Query(path, params),
          searchHint: searchable ? 'Search…' : null,
          filters: filters,
          columns: columns,
          actions: [
            RowAction('Edit', Icons.edit_outlined, (context, ref, row) => _edit(context, row)),
            if (canDelete)
              RowAction('Delete', Icons.delete_outline, (context, ref, row) async {
                final ok = await confirm(
                  context,
                  title: 'Delete $noun?',
                  message: 'This cannot be undone.',
                  action: 'Delete',
                  destructive: true,
                );
                if (ok && context.mounted) {
                  await perform(context, ref, Commands.remove(path, '${row['id']}'), success: 'Deleted.');
                }
              }),
          ],
        ),
      ],
    );
  }
}

/// A settings section rendered as labelled values with an edit form.
class SettingsCard extends StatelessWidget {
  const SettingsCard({super.key, required this.section, required this.title, required this.fields});

  final String section;
  final String title;

  /// (key, label, type)
  final List<(String, String, FieldType)> fields;

  @override
  Widget build(BuildContext context) {
    return QueryView(
      Queries.settings(section),
      skeletonRows: 2,
      builder: (context, data) {
        final values = asMap(data);
        return SlSection(
          title: title,
          trailing: TextButton.icon(
            icon: const SlGlyph(Icons.edit_outlined),
            label: const Text('Edit'),
            onPressed: () => showFormDialog(
              context,
              title: title,
              fields: [for (final (key, label, type) in fields) Field(key, label, type: type, initial: values[key])],
              submit: (body) => Commands.saveSettings(section, body),
            ),
          ),
          child: Column(
            children: [
              for (final (key, label, type) in fields)
                SlInfoRow(label, type == FieldType.toggle ? (values[key] == true ? 'On' : 'Off') : values.text(key)),
            ],
          ),
        );
      },
    );
  }
}

class _SettingsPage extends StatelessWidget {
  const _SettingsPage({required this.title, required this.children, this.subtitle});

  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      PageBody(title: title, subtitle: subtitle, tabs: const ModuleTabs(settingsTabs), children: children);
}

/// 101.
class SettingsDashboardPage extends StatelessWidget {
  const SettingsDashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return _SettingsPage(
      title: 'Platform Settings',
      subtitle: 'Manage all platform configuration from one place',
      children: [
        QueryView(
          Queries.settingsOverview(),
          builder: (context, data) {
            final d = asMap(data);
            final checks = asMap(d['checks']);
            return Column(
              children: [
                SlGrid(
                  children: [
                    SlStatCard(label: 'Setting modules', value: '${d['modules']}', icon: Icons.tune),
                    SlStatCard(
                      label: 'Configuration complete',
                      value: '${d['percent']}%',
                      icon: Icons.check_circle_outline,
                      color: SlColors.success,
                    ),
                    SlStatCard(
                      label: 'Requires review',
                      value: '${d['pending']}',
                      icon: Icons.warning_amber,
                      color: SlColors.warning,
                    ),
                  ],
                ),
                const SizedBox(height: SlSpace.md),
                SlGrid(
                  minWidth: 360,
                  children: [
                    SlSection(
                      title: 'Configuration Overview',
                      child: Column(
                        children: [
                          for (final e in checks.entries)
                            SlInfoRow(
                              e.key,
                              '',
                              trailing: Align(
                                alignment: Alignment.centerRight,
                                child: SlStatusBadge(e.value == true ? 'completed' : 'pending'),
                              ),
                            ),
                        ],
                      ),
                    ),
                    SlSection(
                      title: 'Quick Actions',
                      child: Column(
                        children: [
                          for (final (label, route) in const [
                            ('Business settings', '/settings/business'),
                            ('Service configuration', '/settings/services'),
                            ('Pricing & commission', '/settings/pricing'),
                            ('App configuration', '/settings/app'),
                            ('Users & roles', '/users'),
                            ('Security & system', '/security'),
                          ])
                            ListTile(
                              dense: true,
                              title: Text(label),
                              trailing: const SlGlyph(Icons.chevron_right),
                              onTap: () => context.go(route),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// 102.
class BusinessSettingsPage extends StatelessWidget {
  const BusinessSettingsPage({super.key});

  @override
  Widget build(BuildContext context) => const _SettingsPage(
    title: 'General Business Settings',
    subtitle: 'Configure platform, brand and business information',
    children: [
      SettingsCard(
        section: 'business',
        title: 'Business',
        fields: [
          ('platform_name', 'Platform Name', FieldType.text),
          ('business_name', 'Business Name', FieldType.text),
          ('support_email', 'Support Email', FieldType.text),
          ('support_phone', 'Support Phone', FieldType.text),
          ('whatsapp', 'WhatsApp', FieldType.text),
          ('support_hours', 'Support Hours', FieldType.text),
          ('currency', 'Currency', FieldType.text),
          ('description', 'Platform Description', FieldType.multiline),
        ],
      ),
    ],
  );
}

/// 103.
class CategoriesPage extends StatelessWidget {
  const CategoriesPage({super.key});

  @override
  Widget build(BuildContext context) => _SettingsPage(
    title: 'Service Categories Management',
    children: [
      CrudSection(
        id: 'categories',
        path: '/admin/catalog/categories',
        noun: 'Category',
        columns: [
          Col('Icon', (r) => SlIcon('${r['icon']}')),
          Col.text('Category', 'name'),
          Col.text('Description', 'description'),
          Col('Status', (r) => SlStatusBadge(r['is_active'] == true ? 'active' : 'inactive')),
        ],
        fields: (row) => [
          Field('name', 'Name', initial: row?['name']),
          Field('slug', 'Slug (lowercase-with-dashes)', initial: row?['slug']),
          Field('icon', 'Icon name', initial: row?['icon'] ?? 'scissors'),
          Field('description', 'Description', initial: row?['description'], required: false),
          Field('sort_order', 'Sort order', type: FieldType.integer, initial: row?['sort_order'] ?? 0),
          Field('is_active', 'Active', type: FieldType.toggle, initial: row?['is_active'] ?? true),
        ],
        transform: (body, _) => {...body, 'description': body['description'] ?? ''},
      ),
    ],
  );
}

/// 104 and 105 (base pricing).
class ServicesPage extends StatelessWidget {
  const ServicesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return _SettingsPage(
      title: 'Stitching & Alteration Service Configuration',
      subtitle: 'Services, base prices, price ranges and turnaround',
      children: [
        QueryView(
          Queries.publicCategories(),
          builder: (context, categoryData) => QueryView(
            Queries.garments(),
            builder: (context, garmentData) {
              final categories = {for (final c in asRows(categoryData)) '${c['id']}': '${c['name']}'};
              // The garment list is paginated, so read() returns its rows directly.
              final garments = {for (final g in asRows(garmentData)) '${g['id']}': '${g['name']}'};
              return CrudSection(
                id: 'services',
                path: '/admin/catalog/services',
                noun: 'Service',
                filters: const [
                  FilterOption('order_type', 'Type', {'stitching': 'Stitching', 'alteration': 'Alteration'}),
                ],
                columns: [
                  Col.text('Service Name', 'name', sort: 'name'),
                  Col.titled('Type', 'order_type'),
                  Col('Time', (r) => Text('${r['min_days']}–${r['max_days']} days')),
                  Col.money('Base Price', 'base_price', sort: 'price'),
                  Col.money('Min', 'min_price'),
                  Col.money('Max', 'max_price'),
                  Col('Status', (r) => SlStatusBadge(r['is_active'] == true ? 'active' : 'inactive')),
                ],
                fields: (row) => [
                  Field('name', 'Service name', initial: row?['name']),
                  Field(
                    'order_type',
                    'Type',
                    type: FieldType.select,
                    initial: row?['order_type'],
                    options: const {'stitching': 'Stitching', 'alteration': 'Alteration'},
                  ),
                  Field(
                    'category_id',
                    'Category',
                    type: FieldType.select,
                    options: categories,
                    initial: row?['category_id'],
                  ),
                  Field(
                    'garment_type_id',
                    'Garment',
                    type: FieldType.select,
                    options: garments,
                    initial: row?['garment_type_id'],
                  ),
                  Field('base_price', 'Base price', type: FieldType.decimal, initial: row?['base_price']),
                  Field(
                    'min_price',
                    'Minimum price',
                    type: FieldType.decimal,
                    initial: row?['min_price'],
                    required: false,
                  ),
                  Field(
                    'max_price',
                    'Maximum price',
                    type: FieldType.decimal,
                    initial: row?['max_price'],
                    required: false,
                  ),
                  Field('min_days', 'Minimum days', type: FieldType.integer, initial: row?['min_days']),
                  Field('max_days', 'Maximum days', type: FieldType.integer, initial: row?['max_days']),
                  Field(
                    'workload_hours',
                    'Workload (hours)',
                    type: FieldType.integer,
                    initial: row?['workload_hours'] ?? 6,
                  ),
                  Field('description', 'Description', initial: row?['description'], required: false),
                  Field('is_active', 'Active', type: FieldType.toggle, initial: row?['is_active'] ?? true),
                ],
                transform: (body, _) => {...body, 'description': body['description'] ?? ''},
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Design options, fabrics, urgency charges and coupons ("additional charges").
class CatalogOptionsPage extends StatefulWidget {
  const CatalogOptionsPage({super.key});

  @override
  State<CatalogOptionsPage> createState() => _CatalogOptionsPageState();
}

class _CatalogOptionsPageState extends State<CatalogOptionsPage> {
  String _tab = 'options';

  static const _types = {'stitching': 'Stitching', 'alteration': 'Alteration'};

  @override
  Widget build(BuildContext context) {
    Col active(Row$ Function()? _) =>
        Col('Status', (r) => SlStatusBadge(r['is_active'] == true ? 'active' : 'inactive'));
    return _SettingsPage(
      title: 'Options & Additional Charges',
      children: [
        Wrap(
          spacing: SlSpace.xs,
          children: [
            for (final (key, label) in const [
              ('options', 'Design Options'),
              ('fabrics', 'Fabrics'),
              ('urgency', 'Urgency Charges'),
              ('coupons', 'Coupons'),
            ])
              ChoiceChip(label: Text(label), selected: _tab == key, onSelected: (_) => setState(() => _tab = key)),
          ],
        ),
        switch (_tab) {
          'fabrics' => CrudSection(
            id: 'fabrics',
            path: '/admin/catalog/fabrics',
            noun: 'Fabric',
            columns: [Col.text('Fabric', 'name'), Col.money('Price per metre', 'price_per_meter'), active(null)],
            fields: (row) => [
              Field('name', 'Name', initial: row?['name']),
              Field('price_per_meter', 'Price per metre', type: FieldType.decimal, initial: row?['price_per_meter']),
              Field('is_active', 'Active', type: FieldType.toggle, initial: row?['is_active'] ?? true),
            ],
          ),
          'urgency' => CrudSection(
            id: 'urgency',
            path: '/admin/catalog/urgency',
            noun: 'Urgency Level',
            searchable: false,
            columns: [
              Col.titled('Type', 'order_type'),
              Col.titled('Level', 'code'),
              Col('Days', (r) => Text('${r['min_days']}–${r['max_days']}')),
              Col.money('Extra charge', 'extra_charge'),
            ],
            fields: (row) => [
              Field('order_type', 'Order type', type: FieldType.select, options: _types, initial: row?['order_type']),
              Field(
                'code',
                'Level',
                type: FieldType.select,
                initial: row?['code'],
                options: const {'normal': 'Normal', 'fast': 'Fast', 'express': 'Express'},
              ),
              Field('min_days', 'Minimum days', type: FieldType.integer, initial: row?['min_days']),
              Field('max_days', 'Maximum days', type: FieldType.integer, initial: row?['max_days']),
              Field('extra_charge', 'Extra charge', type: FieldType.decimal, initial: row?['extra_charge'] ?? '0'),
            ],
          ),
          'coupons' => CrudSection(
            id: 'coupons',
            path: '/admin/catalog/coupons',
            noun: 'Coupon',
            columns: [
              Col.text('Code', 'code'),
              Col.titled('Type', 'kind'),
              Col.text('Value', 'value'),
              Col.text('Used', 'used_count'),
              Col.date('Valid to', 'valid_to'),
              active(null),
            ],
            fields: (row) => [
              Field('code', 'Code (CAPITALS)', initial: row?['code']),
              Field(
                'kind',
                'Type',
                type: FieldType.select,
                initial: row?['kind'],
                options: const {'percent': 'Percent', 'fixed': 'Fixed amount'},
              ),
              Field('value', 'Value', type: FieldType.decimal, initial: row?['value']),
              Field(
                'min_order_value',
                'Minimum order',
                type: FieldType.decimal,
                initial: row?['min_order_value'] ?? '0',
              ),
              Field(
                'max_discount',
                'Maximum discount',
                type: FieldType.decimal,
                initial: row?['max_discount'],
                required: false,
              ),
              Field(
                'valid_from',
                'Valid from (YYYY-MM-DD)',
                type: FieldType.date,
                initial: row?['valid_from'],
                required: false,
              ),
              Field(
                'valid_to',
                'Valid to (YYYY-MM-DD)',
                type: FieldType.date,
                initial: row?['valid_to'],
                required: false,
              ),
              Field('max_uses', 'Total uses', type: FieldType.integer, initial: row?['max_uses'], required: false),
              Field(
                'per_customer_limit',
                'Uses per customer',
                type: FieldType.integer,
                initial: row?['per_customer_limit'] ?? 1,
              ),
              Field('is_active', 'Active', type: FieldType.toggle, initial: row?['is_active'] ?? true),
            ],
          ),
          _ => CrudSection(
            id: 'options',
            path: '/admin/catalog/options',
            noun: 'Option',
            columns: [
              Col.titled('Type', 'order_type'),
              Col.titled('Group', 'group_code'),
              Col.text('Option', 'name'),
              Col.money('Extra price', 'extra_price'),
              active(null),
            ],
            fields: (row) => [
              Field('order_type', 'Order type', type: FieldType.select, options: _types, initial: row?['order_type']),
              Field('group_code', 'Group (neck, sleeves, extras…)', initial: row?['group_code']),
              Field('name', 'Name', initial: row?['name']),
              Field('extra_price', 'Extra price', type: FieldType.decimal, initial: row?['extra_price'] ?? '0'),
              Field('is_active', 'Active', type: FieldType.toggle, initial: row?['is_active'] ?? true),
            ],
            // Keep the garment link and artwork of an edited option.
            transform: (body, row) => {
              ...body,
              'garment_type_id': row?['garment_type_id'],
              'image_file_id': row?['image_file_id'],
              'description': row?['description'] ?? '',
              'sort_order': row?['sort_order'] ?? 0,
            },
          ),
        },
      ],
    );
  }
}

/// 105.
class PricingSettingsPage extends StatelessWidget {
  const PricingSettingsPage({super.key});

  @override
  Widget build(BuildContext context) => const _SettingsPage(
    title: 'Pricing & Service Fee Configuration',
    children: [
      SettingsCard(
        section: 'pricing',
        title: 'Service fees & price rules',
        fields: [
          ('pickup_fee', 'Pickup fee', FieldType.decimal),
          ('delivery_fee', 'Delivery fee', FieldType.decimal),
          ('allow_custom_tailor_pricing', 'Allow custom pricing by tailor', FieldType.toggle),
          ('enforce_min_max_price', 'Enforce min–max price range', FieldType.toggle),
          ('surge_pricing_for_urgent', 'Surge pricing for urgent orders', FieldType.toggle),
          ('surge_percent', 'Surge percent', FieldType.decimal),
        ],
      ),
      SettingsCard(
        section: 'rider_pay',
        title: 'Rider pay',
        fields: [
          ('pickup_base', 'Pickup base fee', FieldType.decimal),
          ('delivery_base', 'Delivery base fee', FieldType.decimal),
          ('included_km', 'Kilometres included', FieldType.decimal),
          ('per_extra_km', 'Per extra kilometre', FieldType.decimal),
          ('max_active_tasks', 'Maximum active tasks', FieldType.integer),
          ('large_order_items', 'Items needing car or van', FieldType.integer),
          ('offer_minutes', 'Minutes to respond', FieldType.integer),
          ('location_max_age_minutes', 'Location freshness (minutes)', FieldType.integer),
        ],
      ),
      SettingsCard(
        section: 'orders',
        title: 'Order rules',
        fields: [
          ('auto_complete_hours', 'Auto complete after delivery (hours)', FieldType.integer),
          ('max_items', 'Items per order', FieldType.integer),
          ('max_reference_images', 'Reference images per order', FieldType.integer),
        ],
      ),
    ],
  );
}

/// 106.
class CommissionSettingsPage extends StatelessWidget {
  const CommissionSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return _SettingsPage(
      title: 'Platform Commission Settings',
      children: [
        QueryView(
          Queries.settings('commission'),
          builder: (context, data) {
            final c = asMap(data);
            final tiers = c.rows('tiers');
            Future<void> editTier(int index) => showFormDialog(
              context,
              title: 'Commission tier',
              fields: [
                if (tiers[index]['up_to'] != null)
                  Field('up_to', 'Order value up to', type: FieldType.decimal, initial: tiers[index]['up_to']),
                Field('rate', 'Rate (%)', type: FieldType.decimal, initial: tiers[index]['rate']),
              ],
              submit: (b) => Commands.saveSettings('commission', {
                'tiers': [
                  for (var i = 0; i < tiers.length; i++)
                    i == index ? {'up_to': b['up_to'], 'rate': b['rate']} : tiers[i],
                ],
              }),
            );
            return SlGrid(
              minWidth: 360,
              children: [
                SlSection(
                  title: 'Commission Model',
                  child: Column(
                    children: [
                      RadioGroup<String>(
                        groupValue: '${c['model']}',
                        onChanged: (v) => showFormDialog(
                          context,
                          title: 'Change commission model?',
                          message: 'New completed orders will use the "${SlFormat.title(v)}" model.',
                          fields: const [],
                          action: 'Change',
                          submit: (_) => Commands.saveSettings('commission', {'model': v}),
                        ),
                        child: const Column(
                          children: [
                            RadioListTile(value: 'percentage', title: Text('Percentage of order value')),
                            RadioListTile(value: 'fixed', title: Text('Fixed amount per order')),
                            RadioListTile(value: 'tiered', title: Text('Tiered commission (by value)')),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                SlSection(
                  title: 'Commission Rate',
                  trailing: TextButton(
                    child: const Text('Edit'),
                    onPressed: () => showFormDialog(
                      context,
                      title: 'Commission rate',
                      fields: [
                        Field('percentage', 'Percentage (%)', type: FieldType.decimal, initial: c['percentage']),
                        Field('fixed_amount', 'Fixed amount', type: FieldType.decimal, initial: c['fixed_amount']),
                      ],
                      submit: (b) => Commands.saveSettings('commission', b),
                    ),
                  ),
                  child: Column(
                    children: [
                      SlInfoRow('Percentage', '${c['percentage']}%'),
                      SlInfoRow('Fixed amount', SlFormat.money(c['fixed_amount'])),
                    ],
                  ),
                ),
                SlSection(
                  title: 'Tiers',
                  child: Column(
                    children: [
                      for (var i = 0; i < tiers.length; i++)
                        ListTile(
                          dense: true,
                          title: Text(
                            tiers[i]['up_to'] == null
                                ? 'Above the previous tier'
                                : 'Up to ${SlFormat.money(tiers[i]['up_to'])}',
                          ),
                          subtitle: Text('${tiers[i]['rate']}%'),
                          trailing: IconButton(
                            tooltip: 'Edit tier',
                            icon: const SlGlyph(Icons.edit_outlined),
                            onPressed: () => editTier(i),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// 107.
class TaxPaymentSettingsPage extends StatelessWidget {
  const TaxPaymentSettingsPage({super.key});

  static const _methods = {
    'card': 'Online Payment (Cards)',
    'jazzcash': 'JazzCash',
    'easypaisa': 'Easypaisa',
    'bank_transfer': 'Bank Transfer',
    'cash_on_delivery': 'Cash on Delivery (COD)',
  };

  @override
  Widget build(BuildContext context) => _SettingsPage(
    title: 'Tax & Payment Configuration',
    children: [
      const SettingsCard(
        section: 'tax',
        title: 'Tax settings',
        fields: [
          ('enabled', 'Enable tax', FieldType.toggle),
          ('type', 'Tax type', FieldType.text),
          ('rate', 'Tax rate (%)', FieldType.decimal),
          ('show_on_invoice', 'Show tax separately on invoice', FieldType.toggle),
        ],
      ),
      QueryView(
        Queries.settings('payment_methods'),
        builder: (context, data) {
          final values = asMap(data);
          return SlSection(
            title: 'Payment Methods',
            child: Column(
              children: [
                for (final e in _methods.entries)
                  SettingSwitch(
                    label: e.value,
                    value: values[e.key] == true,
                    command: (on) => Commands.saveSettings('payment_methods', {e.key: on}),
                  ),
              ],
            ),
          );
        },
      ),
      const SettingsCard(
        section: 'payouts',
        title: 'Payout settings',
        fields: [
          ('min_withdrawal', 'Minimum withdrawal', FieldType.decimal),
          ('processing_note', 'Processing note', FieldType.text),
        ],
      ),
    ],
  );
}

/// 108.
class LocationsPage extends StatelessWidget {
  const LocationsPage({super.key});

  @override
  Widget build(BuildContext context) => _SettingsPage(
    title: 'Service Locations & Coverage Areas',
    children: [
      CrudSection(
        id: 'areas',
        path: '/admin/service-areas',
        noun: 'Location',
        columns: [
          Col.text('City', 'city'),
          Col.text('Area', 'area'),
          Col('Status', (r) => SlStatusBadge(r['is_active'] == true ? 'active' : 'inactive')),
        ],
        fields: (row) => [
          Field('city', 'City', initial: row?['city']),
          Field('area', 'Area', initial: row?['area']),
          Field('is_active', 'Active', type: FieldType.toggle, initial: row?['is_active'] ?? true),
        ],
      ),
    ],
  );
}

/// 109.
class HoursSettingsPage extends StatelessWidget {
  const HoursSettingsPage({super.key});

  static const _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

  @override
  Widget build(BuildContext context) {
    return _SettingsPage(
      title: 'Working Hours & Holiday Configuration',
      children: [
        QueryView(
          Queries.settings('working_hours'),
          builder: (context, data) {
            final c = asMap(data);
            final days = c.rows('days');
            Command save(int index, Map<String, dynamic> day) => Commands.saveSettings('working_hours', {
              'days': [for (var i = 0; i < days.length; i++) i == index ? day : days[i]],
            });
            return SlGrid(
              minWidth: 360,
              children: [
                SlSection(
                  title: 'Working Hours',
                  child: Column(
                    children: [
                      for (var i = 0; i < days.length; i++)
                        Consumer(
                          builder: (context, ref, _) => ListTile(
                            dense: true,
                            title: Text(_days[days[i]['weekday'] as int]),
                            subtitle: Text(
                              days[i]['is_open'] == true ? '${days[i]['opens']} – ${days[i]['closes']}' : 'Closed',
                            ),
                            onTap: () => showFormDialog(
                              context,
                              title: _days[days[i]['weekday'] as int],
                              fields: [
                                Field('opens', 'Opens (HH:MM)', initial: days[i]['opens']),
                                Field('closes', 'Closes (HH:MM)', initial: days[i]['closes']),
                              ],
                              submit: (b) => save(i, {...days[i], ...b}),
                            ),
                            trailing: Switch(
                              value: days[i]['is_open'] == true,
                              onChanged: (on) =>
                                  perform(context, ref, save(i, {...days[i], 'is_open': on}), success: 'Saved.'),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                SlSection(
                  title: 'Service Availability',
                  child: Column(
                    children: [
                      for (final (key, label) in const [
                        ('always_open', '24/7 Service'),
                        ('same_day_service', 'Same-Day Service'),
                        ('urgent_orders', 'Urgent Orders'),
                      ])
                        SettingSwitch(
                          label: label,
                          value: c[key] == true,
                          command: (on) => Commands.saveSettings('working_hours', {key: on}),
                        ),
                      Text(
                        'These hours are published to the apps; each workshop sets its own schedule.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
        CrudSection(
          id: 'holidays',
          path: '/admin/holidays',
          noun: 'Holiday',
          columns: [Col.date('Date', 'day'), Col.text('Holiday', 'title')],
          fields: (row) => [
            Field('day', 'Date (YYYY-MM-DD)', type: FieldType.date, initial: row?['day']),
            Field('title', 'Title', initial: row?['title']),
          ],
        ),
      ],
    );
  }
}

/// 110.
class AppSettingsPage extends StatelessWidget {
  const AppSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return _SettingsPage(
      title: 'System Maintenance & App Configuration',
      children: [
        QueryView(
          Queries.settings('app_config'),
          builder: (context, data) {
            final c = asMap(data);
            Widget toggle(String key, String label, [String? subtitle]) => SettingSwitch(
              label: label,
              subtitle: subtitle,
              value: c[key] == true,
              command: (on) => Commands.saveSettings('app_config', {key: on}),
            );
            return SlGrid(
              minWidth: 360,
              children: [
                SlSection(
                  title: 'App Configuration',
                  child: Column(
                    children: [
                      toggle('customer_app_enabled', 'Customer App'),
                      toggle('tailor_app_enabled', 'Tailor App'),
                      toggle('rider_app_enabled', 'Rider App'),
                      toggle('in_app_notifications', 'In-App Notifications'),
                      toggle('force_update', 'Force App Update'),
                    ],
                  ),
                ),
                SlSection(
                  title: 'Maintenance Mode',
                  child: Column(
                    children: [
                      toggle(
                        'maintenance_mode',
                        'Maintenance Mode',
                        'Temporarily disables the mobile apps. The admin dashboard stays available.',
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
        const SettingsCard(
          section: 'app_config',
          title: 'Versions & messages',
          fields: [
            ('min_version', 'Minimum app version', FieldType.text),
            ('maintenance_message', 'Maintenance message', FieldType.multiline),
          ],
        ),
        const SettingsCard(
          section: 'backups',
          title: 'Automatic backups',
          fields: [
            ('auto_enabled', 'Nightly backup', FieldType.toggle),
            ('hour_utc', 'Backup hour (UTC, 0–23)', FieldType.integer),
            ('keep', 'Backups to keep', FieldType.integer),
          ],
        ),
        QueryView(
          Queries.settingsOverview(),
          skeletonRows: 1,
          builder: (context, data) => SlSection(
            title: 'Configuration health',
            child: ShareBars({'Complete': asMap(data)['percent'] as num}, max$: 100, suffix: '%'),
          ),
        ),
      ],
    );
  }
}
