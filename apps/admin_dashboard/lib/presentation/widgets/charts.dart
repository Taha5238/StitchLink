import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';

double _number(Object? value) => double.tryParse('${value ?? 0}') ?? 0;

Duration _motion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 400);

class ChartLegend extends StatelessWidget {
  const ChartLegend(this.entries, {super.key});

  final List<(String, Color)> entries;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: SlSpace.md,
    runSpacing: SlSpace.xxs,
    children: [
      for (final (label, color) in entries)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(radius: 4, backgroundColor: color),
            const SizedBox(width: SlSpace.xxs),
            Flexible(child: Text(label, style: Theme.of(context).textTheme.bodySmall)),
          ],
        ),
    ],
  );
}

/// Area chart over time. [series] maps a legend label to the row key holding its value.
class TrendChart extends StatelessWidget {
  const TrendChart({super.key, required this.rows, required this.series, this.xKey = 'date', this.height = 220});

  final List<Map<String, dynamic>> rows;
  final Map<String, String> series;
  final String xKey;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox(height: 140, child: SlMessageState(title: 'No data for this period'));
    final keys = series.entries.toList();
    final peak = rows.fold<double>(0, (m, r) => keys.fold(m, (v, e) => max(v, _number(r[e.value]))));
    String label(int index) {
      if (index < 0 || index >= rows.length) return '';
      final raw = '${rows[index][xKey]}';
      final date = DateTime.tryParse(raw);
      return date == null ? raw : SlFormat.date(raw).substring(0, 6);
    }

    final axis = Theme.of(context).textTheme.bodySmall;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (keys.length > 1) ChartLegend([for (var i = 0; i < keys.length; i++) (keys[i].key, SlColors.series[i])]),
        const SizedBox(height: SlSpace.xs),
        SizedBox(
          height: height,
          child: LineChart(
            duration: _motion(context),
            LineChartData(
              minY: 0,
              maxY: peak == 0 ? 1 : peak * 1.15,
              gridData: FlGridData(
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) => const FlLine(color: SlColors.border, strokeWidth: 1),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 44,
                    // The padded top of the range is not a round number, so it is left unlabelled.
                    getTitlesWidget: (v, meta) =>
                        v == meta.max ? const SizedBox.shrink() : Text(meta.formattedValue, style: axis),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 26,
                    interval: max(1, (rows.length / 5).ceilToDouble()),
                    getTitlesWidget: (v, _) => Padding(
                      padding: const EdgeInsets.only(top: SlSpace.xxs),
                      child: Text(label(v.round()), style: axis),
                    ),
                  ),
                ),
              ),
              lineBarsData: [
                for (var i = 0; i < keys.length; i++)
                  LineChartBarData(
                    spots: [
                      for (var x = 0; x < rows.length; x++) FlSpot(x.toDouble(), _number(rows[x][keys[i].value])),
                    ],
                    color: SlColors.series[i],
                    barWidth: 2,
                    isCurved: false,
                    dotData: FlDotData(show: rows.length < 12),
                    belowBarData: BarAreaData(show: i == 0, color: SlColors.series[i].withValues(alpha: 0.10)),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Donut with a legend showing each share; [values] maps a key to a count.
/// Slices that carry a meaning keep the design's colour for it; the rest take the series in turn,
/// skipping the colours already spoken for.
const _meanings = {
  'completed': SlColors.success,
  'delivered': SlColors.success,
  'low': SlColors.success,
  'in_production': SlColors.warning,
  'in_progress': SlColors.warning,
  'medium': SlColors.warning,
  'cancelled': SlColors.error,
  'failed': SlColors.error,
  'high': SlColors.error,
};

List<Color> _colors(List<String> keys) {
  final taken = {for (final key in keys) ?_meanings[key]};
  final free = [
    for (final color in SlColors.series)
      if (!taken.contains(color)) color,
  ];
  var next = 0;
  return [for (final key in keys) _meanings[key] ?? free[next++ % free.length]];
}

class DonutChart extends StatelessWidget {
  const DonutChart(this.values, {super.key, this.caption = 'Total'});

  final Map<String, dynamic> values;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final entries = values.entries.where((e) => _number(e.value) > 0).toList();
    final total = entries.fold<double>(0, (sum, e) => sum + _number(e.value));
    if (total == 0) return const SizedBox(height: 140, child: SlMessageState(title: 'No data yet'));
    final colors = _colors([for (final e in entries) e.key]);
    Color color(int i) => colors[i];
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: SlSpace.lg,
      runSpacing: SlSpace.sm,
      children: [
        SizedBox.square(
          dimension: 150,
          child: Stack(
            alignment: Alignment.center,
            children: [
              PieChart(
                duration: _motion(context),
                PieChartData(
                  centerSpaceRadius: 48,
                  sectionsSpace: 2,
                  sections: [
                    for (var i = 0; i < entries.length; i++)
                      PieChartSectionData(
                        value: _number(entries[i].value),
                        color: color(i),
                        radius: 22,
                        showTitle: false,
                      ),
                  ],
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(SlFormat.number(total.round()), style: Theme.of(context).textTheme.titleLarge),
                  Text(caption, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ],
          ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < entries.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: ChartLegend([
                  (
                    '${SlFormat.title(entries[i].key)}  ${(_number(entries[i].value) * 100 / total).toStringAsFixed(1)}%',
                    color(i),
                  ),
                ]),
              ),
          ],
        ),
      ],
    );
  }
}

/// Labelled horizontal bars, used for distributions and rankings.
class ShareBars extends StatelessWidget {
  const ShareBars(this.values, {super.key, this.max$, this.suffix = ''});

  final Map<String, num> values;
  final num? max$;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    final top = max$ ?? values.values.fold<num>(0, (m, v) => v > m ? v : m);
    return Column(
      children: [
        for (final entry in values.entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: SlSpace.xxs),
            child: Row(
              children: [
                SizedBox(width: 130, child: Text(entry.key, style: Theme.of(context).textTheme.bodySmall)),
                Expanded(
                  child: LinearProgressIndicator(
                    value: top == 0 ? 0 : (entry.value / top).clamp(0, 1).toDouble(),
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(99),
                    backgroundColor: SlColors.ivory,
                  ),
                ),
                SizedBox(width: 64, child: Text('${entry.value}$suffix', textAlign: TextAlign.end)),
              ],
            ),
          ),
      ],
    );
  }
}
