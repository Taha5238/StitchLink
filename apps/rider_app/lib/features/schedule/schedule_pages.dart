/// Availability, schedule, breaks and the rider's profile (51–56, 60).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_features/stitchlink_features.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../app/gate.dart';
import '../../domain/rider_api.dart';
import '../home/home_pages.dart';

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String onlineTime(num seconds) => '${seconds ~/ 3600}h ${(seconds % 3600) ~/ 60}m';

String _time(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:00';

TimeOfDay _parse(Object? value, int fallback) {
  final parts = '$value'.split(':');
  final hour = int.tryParse(parts.first);
  if (hour == null) return TimeOfDay(hour: fallback, minute: 0);
  return TimeOfDay(hour: hour, minute: int.tryParse(parts.elementAtOrNull(1) ?? '') ?? 0);
}

bool _after(TimeOfDay end, TimeOfDay start) => end.hour * 60 + end.minute > start.hour * 60 + start.minute;

/// A week as stored, with the defaults for days the server has not seen.
List<JsonMap> week(JsonMap rider) {
  final saved = {for (final d in rider.rows('schedule')) d.number('weekday').toInt(): d};
  return [
    for (var day = 0; day < 7; day++)
      {
        'weekday': day,
        'enabled': saved[day]?.flag('enabled') ?? false,
        'starts': '${saved[day]?['starts'] ?? '09:00:00'}',
        'ends': '${saved[day]?['ends'] ?? '18:00:00'}',
      },
  ];
}

/// 51.
class SchedulePage extends ConsumerWidget {
  const SchedulePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SlPage(
    title: 'Availability Dashboard',
    actions: notificationActions(context, ref),
    onRefresh: () async => ref.read(dataVersionProvider.notifier).bump(),
    children: [
      const OnlineCard(),
      const Gap(),
      QueryView(
        Queries.availability(),
        skeletonRows: 1,
        builder: (context, data) {
          final a = asMap(data);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SlGrid(
                minWidth: 90,
                spacing: SlSpace.xs,
                children: [
                  Metric(
                    'Online Today',
                    onlineTime(a.number('online_seconds_today')),
                    icon: Icons.schedule,
                    stacked: true,
                  ),
                  Metric('Orders', '${a['completed_today']}', icon: Icons.inventory_2_outlined, stacked: true),
                  Metric('Earnings', money(a['earnings_today']), icon: Icons.payments_outlined, stacked: true),
                ],
              ),
              if (a.flag('on_break')) const SlTile(title: 'You are on a break', icon: Icons.coffee_outlined),
            ],
          );
        },
      ),
      const Gap(),
      SlTiles([
        for (final (title, icon, route) in const [
          ('Online / Offline', Icons.power_settings_new, '/schedule/online'),
          ('Weekly Working Schedule', Icons.calendar_month_outlined, '/schedule/week'),
          ('Working Hours', Icons.schedule, '/schedule/hours'),
          ('Break Time', Icons.coffee_outlined, '/schedule/break'),
        ])
          SlTile(title: title, icon: icon, onTap: () => context.push(route)),
      ]),
    ],
  );
}

/// Loads the rider record before building a form from it.
class _WithRider extends ConsumerWidget {
  const _WithRider({required this.title, required this.builder});

  final String title;
  final Widget Function(JsonMap rider) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rider = ref.watch(riderProvider).value;
    return rider == null ? SlPage(title: title, children: const [SlSkeleton()]) : builder(rider);
  }
}

/// 52.
class OnlinePage extends StatelessWidget {
  const OnlinePage({super.key});

  @override
  Widget build(BuildContext context) =>
      _WithRider(title: 'Online / Offline Schedule', builder: (rider) => _OnlineForm(rider));
}

class _OnlineForm extends ConsumerStatefulWidget {
  const _OnlineForm(this.rider);

  final JsonMap rider;

  @override
  ConsumerState<_OnlineForm> createState() => _OnlineFormState();
}

class _OnlineFormState extends ConsumerState<_OnlineForm> {
  late bool _auto = widget.rider.flag('auto_schedule');

  Future<void> _save() async {
    final (ok, _) = await perform(
      context,
      ref,
      Commands.saveSchedule(week(widget.rider), auto: _auto),
      success: 'Saved',
    );
    if (ok && mounted) context.leave('/schedule');
  }

  @override
  Widget build(BuildContext context) {
    final online = ref.watch(riderProvider).value?['is_online'] == true;
    return SlPage(
      title: 'Online / Offline Schedule',
      bottom: SlSubmitButton('Save Changes', busy: ref.watch(actionProvider), onPressed: _save),
      children: [
        SlTiles([
          SlTile(
            title: 'Online',
            subtitle: 'Accept orders',
            icon: Icons.check_circle_outline,
            selected: online,
            onTap: online ? null : () => setOnline(context, ref, true),
          ),
          SlTile(
            title: 'Offline',
            subtitle: 'Stop receiving orders',
            icon: Icons.pause_circle_outline,
            selected: !online,
            onTap: online ? () => setOnline(context, ref, false) : null,
          ),
        ]),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Auto Schedule'),
          subtitle: const Text('Go online and offline automatically as per your working schedule.'),
          value: _auto,
          onChanged: (v) => setState(() => _auto = v),
        ),
        SlTile(
          title: 'Working Schedule',
          icon: Icons.calendar_month_outlined,
          onTap: () => context.push('/schedule/week'),
        ),
      ],
    );
  }
}

/// 53.
class WeekPage extends StatelessWidget {
  const WeekPage({super.key});

  @override
  Widget build(BuildContext context) =>
      _WithRider(title: 'Weekly Working Schedule', builder: (rider) => _WeekForm(rider));
}

class _WeekForm extends ConsumerStatefulWidget {
  const _WeekForm(this.rider);

  final JsonMap rider;

  @override
  ConsumerState<_WeekForm> createState() => _WeekFormState();
}

class _WeekFormState extends ConsumerState<_WeekForm> {
  late final List<JsonMap> _week = week(widget.rider);

  Future<void> _save() async {
    final (ok, _) = await perform(context, ref, Commands.saveSchedule(_week), success: 'Schedule saved');
    if (ok && mounted) context.leave('/schedule');
  }

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Weekly Working Schedule',
    bottom: SlSubmitButton('Save Schedule', busy: ref.watch(actionProvider), onPressed: _save),
    children: [
      for (var i = 0; i < 7; i++)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(_days[i]),
          subtitle: Text(_week[i].flag('enabled') ? slotText(_week[i]['starts'], _week[i]['ends']) : 'Off'),
          value: _week[i].flag('enabled'),
          onChanged: (v) => setState(() => _week[i] = {..._week[i], 'enabled': v}),
        ),
      OutlinedButton.icon(
        onPressed: () => context.push('/schedule/hours'),
        icon: const SlGlyph(Icons.edit_outlined),
        label: const Text('Edit Hours'),
      ),
    ],
  );
}

class _TimeTile extends StatelessWidget {
  const _TimeTile({required this.label, required this.value, required this.onPicked});

  final String label;
  final TimeOfDay value;
  final ValueChanged<TimeOfDay> onPicked;

  @override
  Widget build(BuildContext context) => SlTile(
    title: label,
    subtitle: value.format(context),
    icon: Icons.schedule,
    onTap: () async {
      final picked = await showTimePicker(context: context, initialTime: value);
      if (picked != null) onPicked(picked);
    },
  );
}

/// 54.
class HoursPage extends StatelessWidget {
  const HoursPage({super.key});

  @override
  Widget build(BuildContext context) => _WithRider(title: 'Set Working Hours', builder: (r) => _HoursForm(r));
}

class _HoursForm extends ConsumerStatefulWidget {
  const _HoursForm(this.rider);

  final JsonMap rider;

  @override
  ConsumerState<_HoursForm> createState() => _HoursFormState();
}

class _HoursFormState extends ConsumerState<_HoursForm> {
  late final JsonMap? _first = week(widget.rider).where((d) => d.flag('enabled')).firstOrNull;
  late TimeOfDay _start = _parse(_first?['starts'], 9);
  late TimeOfDay _end = _parse(_first?['ends'], 18);
  String _apply = 'working';

  Future<void> _save() async {
    if (!_after(_end, _start)) return showMessage(context, 'The end time must be after the start.', error: true);
    final days = [
      for (final d in week(widget.rider))
        if (_apply == 'all' || d.flag('enabled') || _first == null)
          {
            ...d,
            'starts': _time(_start),
            'ends': _time(_end),
            'enabled': _apply == 'all' || _first == null ? d.number('weekday') < 6 || _apply == 'all' : true,
          }
        else
          d,
    ];
    final (ok, _) = await perform(context, ref, Commands.saveSchedule(days), success: 'Hours saved');
    if (ok && mounted) context.leave('/schedule');
  }

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Set Working Hours',
    bottom: SlSubmitButton('Save Hours', busy: ref.watch(actionProvider), onPressed: _save),
    children: [
      const SlGlyph(Icons.schedule, size: 72, color: SlColors.primary),
      const Text('Set your daily working hours', textAlign: TextAlign.center),
      const Gap(),
      SlTiles([
        _TimeTile(label: 'Start Time', value: _start, onPicked: (t) => setState(() => _start = t)),
        _TimeTile(label: 'End Time', value: _end, onPicked: (t) => setState(() => _end = t)),
      ]),
      const SectionTitle('Apply To'),
      SlChoices<String>(
        options: const {'working': 'All Working Days', 'all': 'Every Day'},
        value: _apply,
        onChanged: (v) => setState(() => _apply = v),
      ),
    ],
  );
}

/// 55.
class BreakPage extends StatelessWidget {
  const BreakPage({super.key});

  @override
  Widget build(BuildContext context) => _WithRider(title: 'Break Time', builder: (r) => _BreakForm(r));
}

class _BreakForm extends ConsumerStatefulWidget {
  const _BreakForm(this.rider);

  final JsonMap rider;

  @override
  ConsumerState<_BreakForm> createState() => _BreakFormState();
}

class _BreakFormState extends ConsumerState<_BreakForm> {
  late bool _enabled = widget.rider.flag('break_enabled');
  late TimeOfDay _start = _parse(widget.rider['break_start'], 13);
  late TimeOfDay _end = _parse(widget.rider['break_end'], 14);
  late final Set<int> _repeat = _savedDays();

  /// Monday to Friday until the rider has chosen.
  Set<int> _savedDays() {
    final saved = {for (final d in widget.rider['break_weekdays'] as List? ?? const []) (d as num).toInt()};
    return saved.isEmpty ? {0, 1, 2, 3, 4} : saved;
  }

  Future<void> _save() async {
    if (_enabled && !_after(_end, _start)) {
      return showMessage(context, 'The break must end after it starts.', error: true);
    }
    if (_enabled && _repeat.isEmpty) return showMessage(context, 'Choose at least one day.', error: true);
    final (ok, _) = await perform(
      context,
      ref,
      Commands.saveBreak({
        'enabled': _enabled,
        'start': _time(_start),
        'end': _time(_end),
        'weekdays': _repeat.toList()..sort(),
      }),
      success: 'Break time saved',
    );
    if (ok && mounted) context.leave('/schedule');
  }

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Break Time Management',
    bottom: SlSubmitButton('Save Break Time', busy: ref.watch(actionProvider), onPressed: _save),
    children: [
      const SlGlyph(Icons.coffee_outlined, size: 72, color: SlColors.primary),
      const Text('Add break time to avoid receiving orders temporarily.', textAlign: TextAlign.center),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Enable Break Time'),
        value: _enabled,
        onChanged: (v) => setState(() => _enabled = v),
      ),
      if (_enabled) ...[
        SlTiles([
          _TimeTile(label: 'Break Start', value: _start, onPicked: (t) => setState(() => _start = t)),
          _TimeTile(label: 'Break End', value: _end, onPicked: (t) => setState(() => _end = t)),
        ]),
        const SectionTitle('Repeat'),
        Wrap(
          spacing: SlSpace.xs,
          children: [
            for (var i = 0; i < 7; i++)
              FilterChip(
                label: Text(_days[i]),
                selected: _repeat.contains(i),
                onSelected: (on) => setState(() => on ? _repeat.add(i) : _repeat.remove(i)),
              ),
          ],
        ),
      ],
    ],
  );
}

/// 56.
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rider = ref.watch(riderProvider).value ?? const <String, dynamic>{};
    final avatar = rider.at('user.avatar_file_id') as String?;
    return SlPage(
      title: 'Rider Profile',
      onRefresh: () async => ref.read(dataVersionProvider.notifier).bump(),
      children: [
        Center(
          child: InkWell(
            onTap: () => context.push('/profile/edit/photo'),
            child: avatar != null
                ? StoredImage(avatar, height: 96, radius: 48, placeholder: Icons.person)
                : PersonAvatar(rider.text('user.full_name', ''), radius: 48),
          ),
        ),
        const Gap(SlSpace.xs),
        Text(rider.text('user.full_name'), style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
        if (rider['verification_status'] == 'approved')
          const Center(child: SlStatusBadge('verified', label: 'Verified')),
        const Gap(),
        QueryView(
          Queries.performance(),
          skeletonRows: 1,
          builder: (context, data) {
            final p = asMap(data);
            return SlGrid(
              minWidth: 90,
              spacing: SlSpace.xs,
              children: [
                Metric('Rating', p.number('rating_count') == 0 ? '—' : '${p['rating']}', stacked: true),
                Metric('Orders', '${p['completed_tasks']}', stacked: true),
                Metric('On-Time', '${p['on_time_percent']}%', stacked: true),
              ],
            );
          },
        ),
        const Gap(),
        SlTiles([
          for (final (title, icon, route) in const [
            ('Personal Information', Icons.person_outline, '/profile/edit/personal'),
            ('Vehicle Information', Icons.two_wheeler, '/profile/edit/vehicle'),
            ('Documents & Verification', Icons.description_outlined, '/profile/edit/documents'),
            ('Emergency Contact', Icons.contact_phone_outlined, '/profile/edit/emergency'),
            ('Account Details', Icons.badge_outlined, '/profile/account'),
            ('Performance & Ratings', Icons.star_outline, '/performance'),
            ('Messages', Icons.chat_bubble_outline, '/chats'),
            ('Help & Support', Icons.help_outline, '/help'),
            ('Settings', Icons.settings_outlined, '/settings'),
          ])
            SlTile(title: title, icon: icon, onTap: () => context.push(route)),
        ]),
      ],
    );
  }
}

/// 60.
class AccountPage extends ConsumerWidget {
  const AccountPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rider = ref.watch(riderProvider).value;
    return SlPage(
      title: 'Rider Account Details',
      children: rider == null
          ? const [SlSkeleton()]
          : [
              SlSection(
                child: Column(
                  children: [
                    SlInfoRow(
                      'Rider ID',
                      rider.text('code'),
                      trailing: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Flexible(child: Text(rider.text('code'), overflow: TextOverflow.ellipsis)),
                          IconButton(
                            tooltip: 'Copy rider ID',
                            onPressed: () async {
                              await Clipboard.setData(ClipboardData(text: rider.text('code')));
                              if (context.mounted) showMessage(context, 'Rider ID copied');
                            },
                            icon: const SlGlyph(Icons.copy, size: 16),
                          ),
                        ],
                      ),
                    ),
                    SlInfoRow('Account Status', SlFormat.title(rider.at('user.status'))),
                    SlInfoRow('Verification', SlFormat.title(rider['verification_status'])),
                    SlInfoRow('Joined On', SlFormat.date(rider['created_at'])),
                    const SlInfoRow('Account Type', 'Rider Partner'),
                  ],
                ),
              ),
              const Gap(),
              SlTiles([
                SlTile(
                  title: 'Change Password',
                  icon: Icons.lock_outline,
                  onTap: () => context.push('/settings/password'),
                ),
                SlTile(
                  title: 'Privacy & Security',
                  icon: Icons.shield_outlined,
                  onTap: () => context.push('/settings/security'),
                ),
              ]),
            ],
    );
  }
}
