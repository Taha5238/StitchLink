/// Customer (011–020), tailor (021–030) and rider (031–040) management.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

import '../domain/admin_api.dart';
import '../presentation/widgets/charts.dart';
import '../presentation/widgets/common.dart';
import '../presentation/widgets/form_dialog.dart';
import '../presentation/widgets/resource_table.dart';

enum People {
  customers('Customers', 'Customer', 'Manage and search customers'),
  tailors('Tailors', 'Tailor', 'Manage tailors, capacity and performance'),
  riders('Riders', 'Rider', 'Manage delivery riders and their performance');

  const People(this.plural, this.singular, this.subtitle);

  final String plural;
  final String singular;
  final String subtitle;

  List<(String, String)> get tabs => [
    ('Overview', '/$name'),
    ('All $plural', '/$name/list'),
    if (this != People.customers) ('Registration Requests', '/$name/requests'),
  ];
}

const specializationLabels = {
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

const _accountStatuses = {
  'active': 'Active',
  'pending': 'Pending',
  'suspended': 'Suspended',
  'deactivated': 'Deactivated',
};

List<Field> _accountFields([Row$? row]) => [
  Field('full_name', 'Full Name', initial: row?['full_name']),
  Field('phone', 'Phone Number', initial: row?['phone'], required: row == null),
  Field('email', 'Email Address', type: FieldType.email, initial: row?['email'], required: false),
];

Future<void> addAccount(BuildContext context, People kind) => showFormDialog(
  context,
  title: 'Add ${kind.singular}',
  message: 'The account owner sets a password with "Forgot password" using this phone number.',
  fields: _accountFields(),
  action: 'Create',
  submit: (body) => Commands.createAccount(kind.name, body),
);

Future<void> editAccount(BuildContext context, People kind, Row$ row) => showFormDialog(
  context,
  title: 'Edit ${kind.singular}',
  fields: _accountFields(row),
  submit: (body) => Commands.editAccount(kind.name, '${row['id']}', body),
);

/// Block / suspend / reactivate (screens 020, 030, 040).
Future<void> changeAccountStatus(BuildContext context, WidgetRef ref, People kind, Row$ row) async {
  if (row['status'] != 'active') {
    final ok = await confirm(
      context,
      title: 'Reactivate ${kind.singular}?',
      message: '${row['full_name']} will be able to use StitchLink again.',
      action: 'Reactivate',
    );
    if (ok && context.mounted) {
      await perform(
        context,
        ref,
        Commands.accountStatus(kind.name, '${row['id']}', {'status': 'active'}),
        success: 'Account reactivated.',
      );
    }
    return;
  }
  await showFormDialog(
    context,
    title: 'Block / Suspend ${kind.singular}?',
    message: '${row['full_name']} will be signed out and cannot access the account.',
    fields: const [
      Field(
        'status',
        'Action',
        type: FieldType.select,
        initial: 'suspended',
        options: {'suspended': 'Suspend temporarily', 'deactivated': 'Deactivate permanently'},
      ),
      Field(
        'days',
        'Suspension length in days',
        type: FieldType.integer,
        required: false,
        help: 'Leave empty to suspend until reactivated.',
      ),
      Field('reason', 'Reason', type: FieldType.multiline),
    ],
    action: 'Confirm',
    submit: (body) => Commands.accountStatus(kind.name, '${row['id']}', body),
  );
}

// ---------------------------------------------------------------- dashboards

class PeopleDashboardPage extends ConsumerWidget {
  const PeopleDashboardPage(this.kind, {super.key});

  final People kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PageBody(
      title: '${kind.singular} Management',
      subtitle: 'Overview of your ${kind.plural.toLowerCase()}',
      tabs: ModuleTabs(kind.tabs),
      children: [
        QueryView(
          Queries.peopleStats(kind.name, 30),
          builder: (context, data) {
            final s = asMap(data);
            final verification = asMap(s['verification']);
            return Column(
              children: [
                SlGrid(
                  children: [
                    SlStatCard(label: 'Total ${kind.plural}', value: SlFormat.number(s['total']), icon: Icons.groups),
                    SlStatCard(
                      label: 'Active',
                      value: SlFormat.number(s['active']),
                      icon: Icons.check_circle_outline,
                      color: SlColors.success,
                    ),
                    if (kind == People.customers) ...[
                      SlStatCard(
                        label: 'Blocked',
                        value: SlFormat.number(s['suspended']),
                        icon: Icons.block,
                        color: SlColors.error,
                      ),
                      SlStatCard(
                        label: '${s['review_count'] ?? 0} reviews',
                        value: s['average_rating'] == null ? '—' : '${s['average_rating']} ★',
                        icon: Icons.star_outline,
                        color: SlColors.warning,
                      ),
                    ] else ...[
                      SlStatCard(
                        label: 'Pending verification',
                        value: SlFormat.number(verification['submitted']),
                        icon: Icons.hourglass_bottom,
                        color: SlColors.warning,
                      ),
                      SlStatCard(
                        label: 'Suspended',
                        value: SlFormat.number(s['suspended']),
                        icon: Icons.block,
                        color: SlColors.error,
                      ),
                    ],
                    if (kind == People.riders)
                      SlStatCard(label: 'Online now', value: SlFormat.number(s['online']), icon: Icons.wifi),
                  ],
                ),
                const SizedBox(height: SlSpace.md),
                SlGrid(
                  minWidth: 360,
                  children: [
                    SlSection(
                      title: 'New ${kind.plural} (last 30 days)',
                      child: TrendChart(rows: asRows(s['trend']), series: {'New ${kind.plural}': 'count'}),
                    ),
                    SlSection(
                      title: kind == People.tailors ? 'Tailors by Specialization' : '${kind.singular} Status',
                      child: DonutChart(
                        kind == People.tailors
                            ? {
                                for (final e in asMap(s['by_specialization']).entries)
                                  specializationLabels[e.key] ?? e.key: e.value,
                              }
                            : {'active': s['active'], 'inactive': s['inactive'], 'suspended': s['suspended']},
                        caption: kind.plural,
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

// ---------------------------------------------------------------- listings

class PeopleListPage extends ConsumerWidget {
  const PeopleListPage(this.kind, {super.key});

  final People kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final columns = [
      Col.text('ID', 'code', sort: 'code'),
      Col.person(kind.singular, 'full_name', sort: 'name'),
      Col.text('Phone', 'phone'),
      ...switch (kind) {
        People.customers => [Col.text('Total Orders', 'total_orders'), Col.money('Total Spent', 'total_spent')],
        People.tailors => [
          Col.text('Shop', 'workshop_name'),
          Col.text('Area', 'area'),
          Col.text('Orders', 'orders'),
          Col('Capacity', (r) => Text('${r.text('active_orders', '0')} / ${r.text('weekly_capacity')}')),
          Col('Rating', (r) => Text('★ ${r.text('rating')}')),
        ],
        People.riders => [
          Col.text('Vehicle', 'vehicle_number'),
          Col.badge('Current Task', 'current_task'),
          Col.text('Completed', 'completed_tasks'),
          Col('Rating', (r) => Text('★ ${r.text('rating')}')),
          Col(
            'Online',
            (r) => SlStatusBadge(
              r['is_online'] == true ? 'online' : 'inactive',
              label: r['is_online'] == true ? 'Online' : 'Offline',
            ),
          ),
        ],
      },
      Col.badge('Status', 'status'),
      Col.date('Joined On', 'joined_at', sort: 'joined_at'),
    ];
    return PageBody(
      title: kind.plural,
      subtitle: kind.subtitle,
      tabs: ModuleTabs(kind.tabs),
      actions: [
        FilledButton.icon(
          onPressed: () => addAccount(context, kind),
          icon: const SlGlyph(Icons.add),
          label: Text('Add ${kind.singular}'),
        ),
      ],
      children: [
        ResourceTable(
          id: '${kind.name}-list',
          query: Queries.people(kind.name),
          searchHint: 'Search by name, phone, email or ID…',
          filters: [
            const FilterOption('status', 'Status', _accountStatuses),
            if (kind != People.customers)
              const FilterOption('verification_status', 'Verification', {
                'draft': 'Draft',
                'submitted': 'Pending',
                'approved': 'Approved',
                'rejected': 'Rejected',
              }),
            if (kind == People.tailors) const FilterOption('specialization', 'Specialization', specializationLabels),
          ],
          columns: columns,
          onTap: (context, row) => context.push('/${kind.name}/${row['id']}'),
          actions: [
            RowAction(
              'View profile',
              Icons.visibility_outlined,
              (context, ref, row) async => context.push('/${kind.name}/${row['id']}'),
            ),
            RowAction('Edit', Icons.edit_outlined, (context, ref, row) => editAccount(context, kind, row)),
            RowAction(
              'Block / Suspend',
              Icons.block,
              (context, ref, row) => changeAccountStatus(context, ref, kind, row),
              visible: (r) => r['status'] == 'active',
            ),
            RowAction(
              'Reactivate',
              Icons.lock_open,
              (context, ref, row) => changeAccountStatus(context, ref, kind, row),
              visible: (r) => r['status'] != 'active',
            ),
          ],
        ),
      ],
    );
  }
}

/// Screens 024 and 034.
class RegistrationRequestsPage extends StatelessWidget {
  const RegistrationRequestsPage(this.kind, {super.key});

  final People kind;

  @override
  Widget build(BuildContext context) {
    return PageBody(
      title: '${kind.singular} Registration Requests',
      subtitle: 'New ${kind.singular.toLowerCase()} applications pending verification',
      tabs: ModuleTabs(kind.tabs),
      children: [
        ResourceTable(
          id: '${kind.name}-requests',
          query: Queries.registrationRequests(kind.name),
          searchHint: 'Search applicants…',
          emptyTitle: 'No pending applications',
          columns: [
            Col.text('ID', 'code'),
            Col.person('Applicant', 'full_name'),
            Col.text('Phone', 'phone'),
            if (kind == People.tailors) Col.text('Shop', 'workshop_name') else Col.text('Vehicle', 'vehicle'),
            Col.time('Applied On', 'submitted_at'),
            Col.badge('Status', 'verification_status'),
          ],
          onTap: (context, row) => context.push('/${kind.name}/${row['id']}?tab=documents'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- profiles

class PersonProfilePage extends ConsumerStatefulWidget {
  const PersonProfilePage(this.kind, this.id, {super.key, this.initialTab});

  final People kind;
  final String id;
  final String? initialTab;

  @override
  ConsumerState<PersonProfilePage> createState() => _PersonProfilePageState();
}

class _PersonProfilePageState extends ConsumerState<PersonProfilePage> {
  late String _tab = widget.initialTab ?? 'overview';

  static const _tabs = {
    People.customers: ['overview', 'orders', 'measurements', 'activity', 'reviews', 'support'],
    People.tailors: ['overview', 'documents', 'services', 'portfolio', 'orders', 'performance', 'earnings'],
    People.riders: ['overview', 'documents', 'deliveries', 'performance', 'earnings'],
  };

  @override
  Widget build(BuildContext context) {
    final kind = widget.kind;
    return QueryView(
      Queries.person(kind.name, widget.id),
      builder: (context, data) {
        final body = asMap(data);
        // Customers nest the summary row; tailors and riders return the full record.
        final account = kind == People.customers ? asMap(body['customer']) : asMap(body['user']);
        final summary = {
          'id': widget.id,
          'user_id': kind == People.customers ? account['user_id'] : account['id'],
          'full_name': account['full_name'],
          'phone': account['phone'],
          'email': account['email'],
          'status': account['status'],
        };
        return PageBody(
          back: true,
          title: '${account['full_name']}',
          subtitle: '${kind.singular} profile · ${kind == People.customers ? account['code'] : body['code']}',
          actions: [
            OutlinedButton.icon(
              onPressed: () => editAccount(context, kind, summary),
              icon: const SlGlyph(Icons.edit_outlined),
              label: const Text('Edit'),
            ),
            FilledButton.tonalIcon(
              onPressed: () => changeAccountStatus(context, ref, kind, summary),
              icon: SlGlyph(summary['status'] == 'active' ? Icons.block : Icons.lock_open),
              label: Text(summary['status'] == 'active' ? 'Block / Suspend' : 'Reactivate'),
            ),
          ],
          children: [
            _Header(kind: kind, account: account, body: body),
            Wrap(
              spacing: SlSpace.xs,
              runSpacing: SlSpace.xs,
              children: [
                for (final tab in _tabs[kind]!)
                  ChoiceChip(
                    label: Text(SlFormat.title(tab)),
                    selected: _tab == tab,
                    onSelected: (_) => setState(() => _tab = tab),
                  ),
              ],
            ),
            _content(context, body, '${summary['user_id']}'),
          ],
        );
      },
    );
  }

  Widget _content(BuildContext context, Row$ body, String userId) {
    final kind = widget.kind;
    final id = widget.id;
    switch (_tab) {
      case 'orders':
        final workshop = asMap(body['workshop'])['id'];
        if (kind == People.tailors && workshop == null) {
          return const SlMessageState(title: 'No workshop yet');
        }
        return ResourceTable(
          id: 'profile-orders-$id',
          query: Queries.orders(kind == People.customers ? {'customer_id': id} : {'workshop_id': workshop}),
          emptyTitle: 'No orders yet',
          columns: [
            Col.text('Order', 'code'),
            Col.text('Outfit', 'title'),
            if (kind == People.customers)
              Col.text('Tailor', 'workshop_name')
            else
              Col.text('Customer', 'customer_name'),
            Col.money('Amount', 'total'),
            Col.badge('Status', 'status'),
            Col.date('Date', 'created_at'),
          ],
          onTap: (context, row) => context.push('/orders/${row['id']}'),
        );
      case 'measurements':
        return QueryView(
          Queries.customerMeasurements(id),
          builder: (context, data) {
            final profiles = asRows(data);
            if (profiles.isEmpty) return const SlMessageState(title: 'No measurement profiles');
            return SlGrid(
              minWidth: 300,
              children: [
                for (final p in profiles)
                  SlSection(
                    title: '${p['name']}',
                    trailing: p['is_default'] == true ? const SlStatusBadge('active', label: 'Default') : null,
                    child: Column(
                      children: [
                        SlInfoRow('Garment', '${p['garment_name']}'),
                        if (p['current'] == null) const Text('No approved measurements'),
                        for (final v in asMap(p['current']).rows('values'))
                          SlInfoRow('${v['label']}', '${v['value']} ${p['unit']}', emphasise: true),
                      ],
                    ),
                  ),
              ],
            );
          },
        );
      case 'activity':
        return QueryView(
          Queries.customerActivity(id),
          builder: (context, data) => SlSection(
            title: 'Activity Timeline',
            child: Column(
              children: [
                for (final e in asRows(data))
                  ListTile(
                    dense: true,
                    leading: const SlIcon('clock'),
                    title: Text(
                      [SlFormat.title(e['event']), if (e['order_code'] != null) '· #${e['order_code']}'].join(' '),
                    ),
                    subtitle: Text([SlFormat.dateTime(e['at']), ?e['note']].join(' · ')),
                    onTap: e['order_id'] == null ? null : () => context.push('/orders/${e['order_id']}'),
                  ),
              ],
            ),
          ),
        );
      case 'reviews':
        return ResourceTable(
          id: 'profile-reviews-$id',
          query: Queries.reviews({'author_id': userId}),
          emptyTitle: 'No reviews yet',
          columns: [
            Col.text('Order', 'order_code'),
            Col.titled('About', 'target'),
            Col('Rating', (r) => Text('★ ${r['rating']}')),
            Col.text('Comment', 'comment'),
            Col.badge('Visibility', 'is_hidden'),
            Col.date('Date', 'created_at'),
          ],
          actions: [
            RowAction('Hide / restore', Icons.visibility_off_outlined, (context, ref, row) async {
              final hide = row['is_hidden'] != true;
              await showFormDialog(
                context,
                title: hide ? 'Hide review?' : 'Restore review?',
                fields: const [Field('reason', 'Reason')],
                submit: (b) => Commands.moderateReview('${row['id']}', hide, '${b['reason']}'),
              );
            }),
          ],
        );
      case 'support':
        return ResourceTable(
          id: 'profile-tickets-$id',
          query: Queries.tickets().copyWith(params: {'user_id': userId}),
          emptyTitle: 'No support requests',
          columns: [
            Col.text('Ticket', 'code'),
            Col.text('Subject', 'subject'),
            Col.text('Order', 'order_code'),
            Col.badge('Status', 'status'),
            Col.date('Created', 'created_at'),
          ],
          onTap: (context, row) => context.push('/support/${row['id']}'),
        );
      case 'documents':
        return _Documents(kind: kind, id: id, body: body);
      case 'services':
        return _TailorServices(id: id, body: body);
      case 'portfolio':
        return _Portfolio(tailorId: id, hasWorkshop: body['workshop'] != null);
      case 'deliveries':
        return ResourceTable(
          id: 'rider-tasks-$id',
          query: Queries.tasks().copyWith(params: {'rider_id': id}),
          emptyTitle: 'No trips yet',
          columns: [
            Col.text('Task', 'code'),
            Col.text('Order', 'order_code'),
            Col.titled('Type', 'kind'),
            Col.badge('Status', 'status'),
            Col.money('Earning', 'earning'),
            Col.date('Date', 'scheduled_date'),
          ],
          onTap: (context, row) => context.push('/operations/tasks/${row['id']}'),
        );
      case 'performance':
        if (kind == People.tailors && body['workshop'] == null) {
          return const SlMessageState(title: 'No workshop yet');
        }
        return _Performance(kind: kind, id: id);
      case 'earnings':
        return _Earnings(userId: userId);
      default:
        return _Overview(kind: kind, body: body);
    }
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.kind, required this.account, required this.body});

  final People kind;
  final Row$ account;
  final Row$ body;

  @override
  Widget build(BuildContext context) {
    final workshop = asMap(body['workshop']);
    return SlSection(
      child: Wrap(
        spacing: SlSpace.xl,
        runSpacing: SlSpace.md,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          PersonAvatar('${account['full_name']}', radius: 34),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${account['full_name']}', style: Theme.of(context).textTheme.titleLarge),
              Text(account.text('phone')),
              Text(account.text('email')),
              const SizedBox(height: SlSpace.xxs),
              Wrap(
                spacing: SlSpace.xs,
                children: [
                  SlStatusBadge(account['status']),
                  if (kind != People.customers) SlStatusBadge(body['verification_status']),
                ],
              ),
            ],
          ),
          if (kind == People.customers) ...[
            _Metric('Total Orders', account.text('total_orders', '0')),
            _Metric('Total Spent', SlFormat.money(account['total_spent'])),
            _Metric('Avg. Rating given', body.text('average_rating')),
          ],
          if (kind == People.tailors && workshop.isNotEmpty) ...[
            _Metric('Workshop', workshop.text('name')),
            _Metric('Rating', '★ ${workshop.text('rating_avg')} (${workshop.text('rating_count')})'),
            _Metric('Experience', '${body['experience_years']} years'),
          ],
          if (kind == People.riders) ...[
            _Metric('Rating', '★ ${body.text('rating_avg')} (${body.text('rating_count')})'),
            _Metric('Vehicle', body.text('vehicle.registration_number')),
            _Metric('City', body.text('city')),
          ],
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(value, style: Theme.of(context).textTheme.titleMedium),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}

class _Overview extends ConsumerWidget {
  const _Overview({required this.kind, required this.body});

  final People kind;
  final Row$ body;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (kind == People.customers) {
      final addresses = asRows(body['addresses']);
      return SlGrid(
        minWidth: 320,
        children: [
          SlSection(
            title: 'Profile',
            child: Column(
              children: [
                SlInfoRow('Preferred fit', SlFormat.title(body['preferred_fit'])),
                SlInfoRow('Joined', SlFormat.date(body.at('customer.joined_at'))),
                if (body['suspended_reason'] != null) SlInfoRow('Block reason', '${body['suspended_reason']}'),
              ],
            ),
          ),
          SlSection(
            title: 'Addresses',
            child: Column(
              children: [
                if (addresses.isEmpty) const Text('No saved addresses'),
                for (final a in addresses) SlInfoRow('${a['title']}', '${a['line1']}, ${a['area']}, ${a['city']}'),
              ],
            ),
          ),
        ],
      );
    }
    final workshop = asMap(body['workshop']);
    final missing = (body['missing'] as List? ?? const []).join(', ');
    final submitted = body['verification_status'] == 'submitted';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (submitted)
          SlSection(
            title: 'Application waiting for review',
            child: _ReviewButtons(kind: kind, id: '${body['id']}', name: '${asMap(body['user'])['full_name']}'),
          ),
        if (missing.isNotEmpty) SlSection(title: 'Incomplete registration', child: Text(missing)),
        const SizedBox(height: SlSpace.sm),
        SlGrid(
          minWidth: 320,
          children: [
            if (kind == People.tailors && workshop.isNotEmpty)
              SlSection(
                title: 'Workshop',
                child: Column(
                  children: [
                    SlInfoRow('Business type', workshop.text('business_type')),
                    SlInfoRow('Address', '${workshop.text('address')}, ${workshop.text('area')}'),
                    SlInfoRow('City', workshop.text('city')),
                    SlInfoRow('Accepting orders', workshop['accepting_orders'] == true ? 'Yes' : 'No'),
                    SlInfoRow('Weekly capacity', workshop.text('weekly_capacity')),
                    SlInfoRow('Minimum order', SlFormat.money(workshop['min_order_value'])),
                  ],
                ),
              ),
            if (kind == People.riders)
              SlSection(
                title: 'Rider details',
                child: Column(
                  children: [
                    SlInfoRow('CNIC', body.text('cnic_masked')),
                    SlInfoRow('CNIC expiry', SlFormat.date(body['cnic_expiry'])),
                    SlInfoRow('Address', body.text('address')),
                    SlInfoRow('Emergency contact', body.text('emergency_name')),
                    SlInfoRow('Relation', body.text('emergency_relation')),
                    SlInfoRow('Emergency phone', body.text('emergency_phone')),
                  ],
                ),
              ),
            if (kind == People.riders && body['vehicle'] != null)
              SlSection(
                title: 'Vehicle',
                child: Column(
                  children: [
                    SlInfoRow('Type', SlFormat.title(body.at('vehicle.vehicle_type'))),
                    SlInfoRow('Make & model', '${body.text('vehicle.brand')} ${body.text('vehicle.model')}'),
                    SlInfoRow('Year', body.text('vehicle.year')),
                    SlInfoRow('Colour', body.text('vehicle.color')),
                    SlInfoRow('Registration', body.text('vehicle.registration_number')),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Screens 026 and 036.
class _ReviewButtons extends ConsumerWidget {
  const _ReviewButtons({required this.kind, required this.id, required this.name});

  final People kind;
  final String id;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Wrap(
      spacing: SlSpace.sm,
      children: [
        OutlinedButton(
          onPressed: () => showFormDialog(
            context,
            title: 'Reject ${kind.singular} Application',
            fields: const [Field('reason', 'Reason', type: FieldType.multiline)],
            action: 'Reject',
            submit: (b) => Commands.reviewApplication(kind.name, id, false, '${b['reason']}'),
          ),
          child: const Text('Reject'),
        ),
        FilledButton(
          onPressed: () async {
            final ok = await confirm(
              context,
              title: 'Approve ${kind.singular} Application?',
              message: 'Approve $name as a registered ${kind.singular.toLowerCase()}?',
              action: 'Approve',
            );
            if (ok && context.mounted) {
              await perform(
                context,
                ref,
                Commands.reviewApplication(kind.name, id, true, null),
                success: '${kind.singular} approved.',
              );
            }
          },
          child: const Text('Approve'),
        ),
      ],
    );
  }
}

/// Screens 025 and 035.
class _Documents extends ConsumerWidget {
  const _Documents({required this.kind, required this.id, required this.body});

  final People kind;
  final String id;
  final Row$ body;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final documents = asRows(body['documents']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (body['verification_status'] == 'submitted')
          Align(
            alignment: Alignment.centerRight,
            child: _ReviewButtons(kind: kind, id: id, name: '${asMap(body['user'])['full_name']}'),
          ),
        if (kind == People.riders)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const SlGlyph(Icons.badge_outlined),
              label: const Text('Reveal full CNIC (recorded in the audit log)'),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('CNIC'),
                  content: SizedBox(
                    width: 320,
                    height: 80,
                    child: QueryView(
                      Queries.riderIdentity(id),
                      skeletonRows: 1,
                      builder: (_, data) => SelectableText(asMap(data).text('cnic')),
                    ),
                  ),
                  actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
                ),
              ),
            ),
          ),
        const SizedBox(height: SlSpace.sm),
        if (documents.isEmpty) const SlMessageState(title: 'No documents uploaded'),
        SlGrid(
          minWidth: 250,
          children: [
            for (final doc in documents)
              SlSection(
                title: SlFormat.title(doc['doc_type']),
                trailing: SlStatusBadge(doc['status']),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    StoredImage('${doc['file_id']}', width: double.infinity, height: 140),
                    if (doc['expiry_date'] != null) SlInfoRow('Expires', SlFormat.date(doc['expiry_date'])),
                    if (doc['review_note'] != null) Text('${doc['review_note']}'),
                    const SizedBox(height: SlSpace.xs),
                    Wrap(
                      spacing: SlSpace.xs,
                      children: [
                        if (doc['status'] != 'verified')
                          FilledButton(
                            onPressed: () => perform(
                              context,
                              ref,
                              Commands.reviewDocument(kind.name, '${doc['id']}', true, null),
                              success: 'Document verified.',
                            ),
                            child: const Text('Verify'),
                          ),
                        if (doc['status'] != 'rejected')
                          OutlinedButton(
                            onPressed: () => showFormDialog(
                              context,
                              title: 'Reject document',
                              fields: const [Field('note', 'What is wrong?')],
                              submit: (b) => Commands.reviewDocument(kind.name, '${doc['id']}', false, '${b['note']}'),
                            ),
                            child: const Text('Reject'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Screen 027.
class _TailorServices extends ConsumerWidget {
  const _TailorServices({required this.id, required this.body});

  final String id;
  final Row$ body;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workshop = asMap(body['workshop']);
    if (workshop.isEmpty) return const SlMessageState(title: 'No workshop yet');
    final services = workshop.rows('services');
    final held = (workshop['specializations'] as List? ?? const []).cast<String>();

    List<Row$> payload() => [
      for (final s in services)
        {
          for (final k in ['service_id', 'price', 'min_days', 'max_days', 'is_active']) k: s[k],
        },
    ];

    return Column(
      children: [
        SlSection(
          title: 'Specializations',
          trailing: TextButton.icon(
            icon: const SlGlyph(Icons.edit_outlined),
            label: const Text('Edit'),
            onPressed: () => showFormDialog(
              context,
              title: 'Specializations',
              fields: [
                Field(
                  'values',
                  'Select applicable',
                  type: FieldType.multi,
                  options: specializationLabels,
                  initial: held,
                ),
              ],
              submit: (b) => Commands.tailorSpecializations(id, (b['values'] as List).cast<String>()),
            ),
          ),
          child: Wrap(
            spacing: SlSpace.xs,
            runSpacing: SlSpace.xs,
            children: [for (final s in held) Chip(label: Text(specializationLabels[s] ?? s))],
          ),
        ),
        const SizedBox(height: SlSpace.md),
        SlSection(
          title: 'Services & Pricing',
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Service')),
                DataColumn(label: Text('Price')),
                DataColumn(label: Text('Est. Time')),
                DataColumn(label: Text('Status')),
                DataColumn(label: Text('Action')),
              ],
              rows: [
                for (var i = 0; i < services.length; i++)
                  DataRow(
                    cells: [
                      DataCell(Text('${services[i]['service_name']}')),
                      DataCell(Text(SlFormat.money(services[i]['price']))),
                      DataCell(Text('${services[i]['min_days']}–${services[i]['max_days']} days')),
                      DataCell(SlStatusBadge(services[i]['is_active'] == true ? 'active' : 'inactive')),
                      DataCell(
                        IconButton(
                          tooltip: 'Edit service',
                          icon: const SlGlyph(Icons.edit_outlined),
                          onPressed: () => showFormDialog(
                            context,
                            title: '${services[i]['service_name']}',
                            fields: [
                              Field('price', 'Price', type: FieldType.decimal, initial: services[i]['price']),
                              Field(
                                'min_days',
                                'Minimum days',
                                type: FieldType.integer,
                                initial: services[i]['min_days'],
                              ),
                              Field(
                                'max_days',
                                'Maximum days',
                                type: FieldType.integer,
                                initial: services[i]['max_days'],
                              ),
                              Field('is_active', 'Offered', type: FieldType.toggle, initial: services[i]['is_active']),
                            ],
                            submit: (b) {
                              final all = payload();
                              all[i] = {...all[i], ...b};
                              return Commands.tailorServices(id, all);
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Screen 028.
class _Portfolio extends ConsumerWidget {
  const _Portfolio({required this.tailorId, required this.hasWorkshop});

  final String tailorId;
  final bool hasWorkshop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!hasWorkshop) return const SlMessageState(title: 'No workshop yet');
    return QueryView(
      Queries.tailorPortfolio(tailorId),
      builder: (context, data) {
        final items = asRows(data);
        if (items.isEmpty) return const SlMessageState(title: 'No portfolio photos');
        return SlGrid(
          minWidth: 200,
          children: [
            for (final item in items)
              Card(
                child: Column(
                  children: [
                    StoredImage('${item['file_id']}', width: double.infinity, height: 200),
                    ListTile(
                      dense: true,
                      title: Text(item.text('title', 'Untitled')),
                      subtitle: Text(specializationLabels[item['category']] ?? ''),
                      trailing: IconButton(
                        tooltip: 'Remove photo',
                        icon: const SlGlyph(Icons.delete_outline, color: SlColors.error),
                        onPressed: () async {
                          final ok = await confirm(
                            context,
                            title: 'Remove photo?',
                            message: 'It will no longer be visible to customers.',
                            action: 'Remove',
                            destructive: true,
                          );
                          if (ok && context.mounted) {
                            await perform(
                              context,
                              ref,
                              Commands.removePortfolio(tailorId, '${item['id']}'),
                              success: 'Photo removed.',
                            );
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Screens 029 and 038.
class _Performance extends StatelessWidget {
  const _Performance({required this.kind, required this.id});

  final People kind;
  final String id;

  @override
  Widget build(BuildContext context) {
    return QueryView(
      Queries.performance(kind.name, id),
      builder: (context, data) {
        final p = asMap(data);
        final rider = kind == People.riders;
        final distribution = asMap(rider ? p.at('reviews.distribution') : p['rating_distribution']);
        return Column(
          children: [
            SlGrid(
              children: [
                SlStatCard(label: '${p['rating_count']} reviews', value: '${p['rating']} ★', icon: Icons.star_outline),
                SlStatCard(label: 'On-time', value: '${p['on_time_percent']}%', icon: Icons.schedule),
                SlStatCard(
                  label: rider ? 'Total trips' : 'Total orders',
                  value: '${p[rider ? 'total_tasks' : 'total_orders']}',
                  icon: Icons.inventory_2_outlined,
                ),
                SlStatCard(label: 'Completion', value: '${p['completion_percent']}%', icon: Icons.task_alt),
              ],
            ),
            const SizedBox(height: SlSpace.md),
            SlGrid(
              minWidth: 320,
              children: [
                SlSection(
                  title: 'Rating Breakdown',
                  child: ShareBars({for (var s = 5; s >= 1; s--) '$s ★': (distribution['$s'] as num?) ?? 0}),
                ),
                SlSection(
                  title: 'Performance Metrics',
                  child: ShareBars(
                    rider
                        ? {'On-time': p['on_time_percent'] as num, 'Completion': p['completion_percent'] as num}
                        : {
                            'On-time': p['on_time_percent'] as num,
                            'Completion': p['completion_percent'] as num,
                            'Satisfaction': p['satisfaction_percent'] as num,
                            'Acceptance': p['acceptance_percent'] as num,
                            'Rework': p['rework_percent'] as num,
                          },
                    max$: 100,
                    suffix: '%',
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// Screen 039 (also used for tailors).
class _Earnings extends StatelessWidget {
  const _Earnings({required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        QueryView(
          Queries.wallet(userId),
          skeletonRows: 1,
          builder: (context, data) {
            final w = asMap(data);
            String money(String key) => SlFormat.money(w[key], '${w['currency']}');
            return SlGrid(
              children: [
                SlStatCard(label: 'This month', value: money('this_month'), icon: Icons.calendar_month),
                SlStatCard(label: 'All time', value: money('all_time'), icon: Icons.account_balance_wallet_outlined),
                SlStatCard(label: 'Paid out', value: money('total_withdrawn'), icon: Icons.north_east),
                SlStatCard(label: 'Available', value: money('available'), icon: Icons.savings_outlined),
              ],
            );
          },
        ),
        const SizedBox(height: SlSpace.md),
        ResourceTable(
          id: 'wallet-$userId',
          title: 'Transactions',
          query: Queries.walletTransactions(userId),
          emptyTitle: 'No transactions yet',
          columns: [
            Col.time('Date', 'created_at'),
            Col.titled('Type', 'entry_type'),
            Col.text('Description', 'description'),
            Col.money('Amount', 'amount'),
          ],
        ),
      ],
    );
  }
}
