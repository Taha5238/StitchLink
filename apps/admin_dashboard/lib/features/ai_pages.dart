/// AI monitoring and system intelligence (091–100).
library;

import 'package:flutter/material.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

import '../domain/admin_api.dart';
import '../presentation/widgets/charts.dart';
import '../presentation/widgets/common.dart';
import '../presentation/widgets/form_dialog.dart';
import '../presentation/widgets/resource_table.dart';
import 'order_pages.dart';
import 'settings_pages.dart';

const _tabs = [
  ('Overview', '/ai'),
  ('Recommendations', '/ai/recommendations'),
  ('Assignment', '/ai/assignment'),
  ('Risk Prediction', '/ai/risk'),
  ('Usage & Cost', '/ai/usage'),
  ('Responses', '/ai/responses'),
  ('Failures', '/ai/failures'),
  ('Request Logs', '/ai/requests'),
  ('Configuration', '/ai/config'),
  ('Alerts', '/ai/alerts'),
];

const _features = {
  'measurement': 'AI Measurement',
  'consultation': 'Design Consultation',
  'tryon': 'Virtual Try-On',
  'tailor_recommendation': 'Tailor Recommendation',
  'auto_assignment': 'Auto Assignment',
  'deadline_risk': 'Deadline Risk',
};

String _pct(Object? value) => value == null ? '—' : '$value%';

enum AiView { overview, usage, responses, failures }

/// 091, 095, 097 and 098 are views over the same request metrics.
class AiOverviewPage extends StatelessWidget {
  const AiOverviewPage(this.view, {super.key});

  final AiView view;

  @override
  Widget build(BuildContext context) {
    final title = switch (view) {
      AiView.overview => 'AI Monitoring Dashboard',
      AiView.usage => 'AI Model Usage & API Consumption',
      AiView.responses => 'AI Response Monitoring',
      AiView.failures => 'AI Failure & Error Logs',
    };
    return PeriodPage(
      title: title,
      tabs: const ModuleTabs(_tabs),
      build: (context, days) => [
        QueryView(
          Queries.aiOverview(days),
          builder: (context, data) {
            final d = asMap(data);
            final cards = SlGrid(
              children: [
                SlStatCard(label: 'AI Requests', value: value$(d, 'total'), icon: Icons.bolt),
                SlStatCard(
                  label: 'Success rate',
                  value: _pct(d['success_percent']),
                  icon: Icons.verified_outlined,
                  color: SlColors.success,
                ),
                SlStatCard(
                  label: 'Avg. response',
                  value: d['average_latency_ms'] == null ? '—' : '${d['average_latency_ms']} ms',
                  icon: Icons.timer_outlined,
                ),
                SlStatCard(
                  label: 'Failures',
                  value: value$(d, 'failed'),
                  icon: Icons.error_outline,
                  color: SlColors.error,
                ),
                if (view == AiView.usage) ...[
                  SlStatCard(
                    label: 'Tokens',
                    value: SlFormat.number((d['input_tokens'] as int) + (d['output_tokens'] as int)),
                    icon: Icons.data_usage,
                  ),
                  SlStatCard(label: 'Estimated cost', value: SlFormat.money(d['cost']), icon: Icons.payments_outlined),
                ],
              ],
            );
            final trend = asRows(d['trend']);
            final byFeature = {for (final e in asMap(d['by_feature']).entries) _features[e.key] ?? e.key: e.value};
            final body = switch (view) {
              AiView.overview => SlGrid(
                minWidth: 380,
                children: [
                  SlSection(
                    title: 'AI Requests Trend',
                    child: TrendChart(rows: trend, series: const {'Requests': 'requests', 'Succeeded': 'succeeded'}),
                  ),
                  SlSection(
                    title: 'Requests by Feature',
                    child: DonutChart(byFeature, caption: 'Requests'),
                  ),
                ],
              ),
              AiView.responses => SlSection(
                title: 'Response Time Trend (ms)',
                child: TrendChart(rows: trend, series: const {'Average latency': 'average_latency_ms'}),
              ),
              AiView.usage => SlSection(
                title: 'API Usage by Model',
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('Provider')),
                      DataColumn(label: Text('Model')),
                      DataColumn(label: Text('Requests')),
                      DataColumn(label: Text('Tokens')),
                      DataColumn(label: Text('Avg. latency')),
                      DataColumn(label: Text('Cost')),
                    ],
                    rows: [
                      for (final m in d.rows('by_model'))
                        DataRow(
                          cells: [
                            DataCell(Text(m.text('provider'))),
                            DataCell(Text(m.text('model'))),
                            DataCell(Text(m.text('requests'))),
                            DataCell(Text(SlFormat.number(m['tokens']))),
                            DataCell(Text('${m['average_latency_ms']} ms')),
                            DataCell(Text(SlFormat.money(m['cost']))),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
              AiView.failures => SlSection(
                title: 'Errors by type',
                child: d.rows('errors').isEmpty
                    ? const SlMessageState(title: 'No failures in this period', icon: Icons.task_alt)
                    : Column(
                        children: [
                          for (final e in d.rows('errors'))
                            SlInfoRow(
                              SlFormat.title(e['error_type']),
                              '${e['count']} (${e['percent']}%) · last ${SlFormat.dateTime(e['last_at'])}',
                            ),
                        ],
                      ),
              ),
            };
            return Column(
              children: [
                cards,
                const SizedBox(height: SlSpace.md),
                body,
              ],
            );
          },
        ),
        if (view == AiView.failures) const _RequestTable(id: 'ai-failures', params: {'success': 'false'}),
      ],
    );
  }
}

/// 092 and 093.
class RecommendationAnalyticsPage extends StatelessWidget {
  const RecommendationAnalyticsPage({super.key, required this.assignment});

  final bool assignment;

  @override
  Widget build(BuildContext context) {
    return PeriodPage(
      title: assignment ? 'AI Assignment Performance' : 'AI Tailor Recommendation Analytics',
      subtitle: 'The assignment engine is rule based; these figures compare it with real decisions',
      tabs: const ModuleTabs(_tabs),
      build: (context, days) => [
        QueryView(
          Queries.aiRecommendations(days),
          builder: (context, data) {
            final d = asMap(data);
            return Column(
              children: [
                SlGrid(
                  children: assignment
                      ? [
                          SlStatCard(label: 'Assignments', value: value$(d, 'assignments'), icon: Icons.assignment),
                          SlStatCard(
                            label: 'Automatic',
                            value: value$(d, 'auto_assignments'),
                            icon: Icons.auto_awesome,
                            color: SlColors.success,
                          ),
                          SlStatCard(
                            label: 'Auto acceptance',
                            value: _pct(d['auto_acceptance_percent']),
                            icon: Icons.thumb_up_outlined,
                          ),
                          SlStatCard(
                            label: 'Manual override',
                            value: _pct(d['manual_override_percent']),
                            icon: Icons.pan_tool_outlined,
                            color: SlColors.warning,
                          ),
                        ]
                      : [
                          SlStatCard(
                            label: 'Recommendations run',
                            value: value$(d, 'recommendations'),
                            icon: Icons.lightbulb_outline,
                          ),
                          SlStatCard(
                            label: 'Avg. match score',
                            value: _pct(d['average_match_score']),
                            icon: Icons.percent,
                          ),
                          SlStatCard(
                            label: 'Auto acceptance',
                            value: _pct(d['auto_acceptance_percent']),
                            icon: Icons.thumb_up_outlined,
                          ),
                        ],
                ),
                const SizedBox(height: SlSpace.md),
                if (assignment)
                  SlSection(
                    title: 'Assignment Outcome',
                    child: DonutChart(asMap(d['outcomes']), caption: 'Offers'),
                  )
                else
                  SlGrid(
                    minWidth: 360,
                    children: [
                      SlSection(
                        title: 'Factor weights',
                        child: ShareBars(
                          {for (final f in d.rows('factors')) SlFormat.title(f['factor']): f['weight_percent'] as num},
                          max$: 100,
                          suffix: '%',
                        ),
                      ),
                      SlSection(
                        title: 'Average factor score of chosen tailors',
                        child: ShareBars(
                          {
                            for (final f in d.rows('factors'))
                              SlFormat.title(f['factor']): ((f['average_score'] as num) * 100).round(),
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
        ),
      ],
    );
  }
}

/// 094.
class RiskAnalyticsPage extends StatelessWidget {
  const RiskAnalyticsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PeriodPage(
      title: 'Deadline Risk Prediction Analytics',
      subtitle: 'Rule based risk score compared with actual completion',
      tabs: const ModuleTabs(_tabs),
      build: (context, days) => [
        QueryView(
          Queries.aiRisk(days),
          builder: (context, data) {
            final d = asMap(data);
            return Column(
              children: [
                SlGrid(
                  children: [
                    SlStatCard(
                      label: 'Active orders analysed',
                      value: value$(d, 'current.analyzed'),
                      icon: Icons.analytics_outlined,
                    ),
                    SlStatCard(
                      label: 'Flagged at risk',
                      value: value$(d, 'flagged'),
                      icon: Icons.warning_amber,
                      color: SlColors.warning,
                    ),
                    SlStatCard(
                      label: 'Flagged and late',
                      value: value$(d, 'late'),
                      icon: Icons.error_outline,
                      color: SlColors.error,
                    ),
                    SlStatCard(
                      label: 'Flagged but on time',
                      value: value$(d, 'prevented'),
                      icon: Icons.task_alt,
                      color: SlColors.success,
                    ),
                    SlStatCard(label: 'Precision', value: _pct(d['precision_percent']), icon: Icons.percent),
                  ],
                ),
                const SizedBox(height: SlSpace.md),
                SlSection(
                  title: 'Risk Prediction Trend',
                  child: TrendChart(
                    rows: asRows(d['trend']),
                    series: const {'High': 'high', 'Medium': 'medium', 'Low': 'low'},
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

class _RequestTable extends StatelessWidget {
  const _RequestTable({required this.id, this.params = const {}});

  final String id;
  final Map<String, String> params;

  @override
  Widget build(BuildContext context) {
    return ResourceTable(
      id: id,
      query: Queries.aiRequests().copyWith(params: params),
      searchHint: 'Search by model or error…',
      filters: const [FilterOption('feature', 'Feature', _features)],
      emptyTitle: 'No AI requests yet',
      columns: [
        Col('Request', (r) => Text('${r['id']}'.substring(0, 8))),
        Col('Feature', (r) => Text(_features[r['feature']] ?? '${r['feature']}')),
        Col.text('Model', 'model'),
        Col('Status', (r) => SlStatusBadge(r['success'] == true ? 'success' : 'failed')),
        Col('Response', (r) => Text('${r['latency_ms']} ms'), sort: 'latency_ms'),
        Col.text('Error', 'error_type'),
        Col.time('Created At', 'created_at', sort: 'created_at'),
      ],
      onTap: (context, row) => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('AI request'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: SelectionArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [for (final e in row.entries) SlInfoRow(SlFormat.title(e.key), '${e.value ?? '—'}')],
                ),
              ),
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
        ),
      ),
    );
  }
}

/// 096.
class AiRequestsPage extends StatelessWidget {
  const AiRequestsPage({super.key});

  @override
  Widget build(BuildContext context) => const PageBody(
    title: 'AI Request Logs',
    subtitle: 'Detailed log of AI requests',
    tabs: ModuleTabs(_tabs),
    children: [_RequestTable(id: 'ai-requests')],
  );
}

/// 099.
class AiConfigPage extends StatelessWidget {
  const AiConfigPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PageBody(
      title: 'AI Configuration & Model Settings',
      tabs: const ModuleTabs(_tabs),
      children: [
        QueryView(
          Queries.aiConfig(),
          builder: (context, data) {
            final settings = asMap(asMap(data)['settings']);
            final providers = asMap(asMap(data)['providers']);
            final features = asMap(settings['features']);
            Future<void> edit(
              String title,
              List<Field> fields, [
              Map<String, dynamic> Function(Map<String, dynamic>)? map,
            ]) => showFormDialog(
              context,
              title: title,
              fields: fields,
              submit: (b) => Commands.saveAiConfig(map == null ? b : map(b)),
            );
            Field field(String key, String label, [FieldType type = FieldType.text, bool required = true]) =>
                Field(key, label, type: type, initial: settings[key], required: required);
            return SlGrid(
              minWidth: 360,
              children: [
                SlSection(
                  title: 'Providers (set on the server)',
                  child: Column(
                    children: [
                      SlInfoRow('Language model', '${providers['llm']}'),
                      SlInfoRow('Virtual try-on', '${providers['tryon']}'),
                      SlInfoRow('Pose estimation', '${providers['pose']}'),
                      SlInfoRow('Pose model installed', providers['pose_model_installed'] == true ? 'Yes' : 'No'),
                      if (providers['llm'] == 'mock' || providers['tryon'] == 'mock')
                        const Text(
                          'Mock providers produce demo output and are refused in production.',
                          style: TextStyle(color: SlColors.warning),
                        ),
                    ],
                  ),
                ),
                SlSection(
                  title: 'Features',
                  child: Column(
                    children: [
                      for (final e in features.entries)
                        SettingSwitch(
                          label: SlFormat.title(e.key),
                          value: e.value == true,
                          command: (on) => Commands.saveAiConfig({
                            'features': {...features, e.key: on},
                          }),
                        ),
                    ],
                  ),
                ),
                SlSection(
                  title: 'Model Configuration',
                  trailing: TextButton(
                    child: const Text('Edit'),
                    onPressed: () => edit(
                      'Model Configuration',
                      [
                        field('primary_model', 'Primary model (blank = provider default)', FieldType.text, false),
                        field('backup_model', 'Backup model', FieldType.text, false),
                        field('max_tokens', 'Max tokens', FieldType.integer),
                        field('temperature', 'Temperature (0–1)', FieldType.decimal),
                        field('top_p', 'Top P (0–1)', FieldType.decimal),
                      ],
                      (b) => {
                        'primary_model': b['primary_model'] ?? '',
                        'backup_model': b['backup_model'] ?? '',
                        'max_tokens': b['max_tokens'],
                        'temperature': double.parse('${b['temperature']}'),
                        'top_p': double.parse('${b['top_p']}'),
                      },
                    ),
                  ),
                  child: Column(
                    children: [
                      SlInfoRow('Primary model', settings.text('primary_model', 'Provider default')),
                      SlInfoRow('Backup model', settings.text('backup_model', 'None')),
                      SlInfoRow('Max tokens', settings.text('max_tokens')),
                      SlInfoRow('Temperature', settings.text('temperature')),
                      SlInfoRow('Top P', settings.text('top_p')),
                      Text(
                        'Sampling settings are ignored by providers that do not accept them.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                SlSection(
                  title: 'Limits & Cost',
                  trailing: TextButton(
                    child: const Text('Edit'),
                    onPressed: () => edit('Limits & Cost', [
                      field('daily_consultation_limit', 'Consultations per customer per day', FieldType.integer),
                      field('daily_tryon_limit', 'Try-ons per customer per day', FieldType.integer),
                      field(
                        'measurement_min_confidence',
                        'Measurement confidence warning below (%)',
                        FieldType.integer,
                      ),
                      field('monthly_cost_limit', 'Monthly cost limit (0 = none)', FieldType.decimal),
                      field('cost_per_1k_input', 'Cost per 1k input tokens', FieldType.decimal),
                      field('cost_per_1k_output', 'Cost per 1k output tokens', FieldType.decimal),
                      field('tryon_cost_per_job', 'Cost per try-on', FieldType.decimal),
                    ]),
                  ),
                  child: Column(
                    children: [
                      for (final key in [
                        'daily_consultation_limit',
                        'daily_tryon_limit',
                        'measurement_min_confidence',
                        'monthly_cost_limit',
                        'cost_per_1k_input',
                        'cost_per_1k_output',
                        'tryon_cost_per_job',
                      ])
                        SlInfoRow(SlFormat.title(key), settings.text(key)),
                    ],
                  ),
                ),
                SlSection(
                  title: 'Prompt',
                  trailing: TextButton(
                    child: const Text('Edit'),
                    onPressed: () =>
                        edit('Stylist prompt', [field('consultation_prompt', 'System prompt', FieldType.multiline)]),
                  ),
                  child: Text(settings.text('consultation_prompt')),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// 100.
class AiAlertsPage extends StatelessWidget {
  const AiAlertsPage({super.key});

  static const _types = {
    'failure_rate': 'High Failure Rate (%)',
    'latency': 'High Response Time (ms)',
    'error_spike': 'Model Error Spike (count)',
    'usage': 'API Usage Limit (% of monthly budget)',
  };

  @override
  Widget build(BuildContext context) {
    return PageBody(
      title: 'AI Monitoring Alerts & Notifications',
      tabs: const ModuleTabs(_tabs),
      children: [
        CrudSection(
          id: 'ai-rules',
          path: '/admin/ai/alert-rules',
          noun: 'Alert Rule',
          searchable: false,
          columns: [
            Col('Alert Type', (r) => Text(_types[r['alert_type']] ?? '${r['alert_type']}')),
            Col.text('Threshold', 'threshold'),
            Col('Window', (r) => Text('${r['window_minutes']} min')),
            Col('Channels', (r) => Text((r['channels'] as List).map(SlFormat.title).join(', '))),
            Col('Status', (r) => SlStatusBadge(r['enabled'] == true ? 'active' : 'inactive')),
            Col.time('Last triggered', 'last_triggered_at'),
          ],
          fields: (row) => [
            Field('alert_type', 'Alert type', type: FieldType.select, options: _types, initial: row?['alert_type']),
            Field('threshold', 'Threshold', type: FieldType.decimal, initial: row?['threshold']),
            Field('window_minutes', 'Window (minutes)', type: FieldType.integer, initial: row?['window_minutes'] ?? 30),
            Field(
              'channels',
              'Channels',
              type: FieldType.multi,
              options: const {'in_app': 'In-App', 'email': 'Email', 'sms': 'SMS', 'push': 'Push'},
              initial: row?['channels'] ?? const ['in_app', 'email'],
            ),
            Field('enabled', 'Enabled', type: FieldType.toggle, initial: row?['enabled'] ?? true),
          ],
        ),
      ],
    );
  }
}
