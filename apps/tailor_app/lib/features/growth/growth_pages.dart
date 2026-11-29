/// Ratings, reviews and business growth (71–78, 80).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:stitchlink_design_system/stitchlink_design_system.dart';
import 'package:stitchlink_features/stitchlink_features.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../domain/tailor_api.dart';
import '../home/home_pages.dart';

const _aspects = [
  ('quality', 'Quality of Stitching', Icons.thumb_up_outlined),
  ('fitting', 'Fitting & Measurements', Icons.straighten),
  ('timeliness', 'On-Time Delivery', Icons.local_shipping_outlined),
  ('communication', 'Communication', Icons.chat_bubble_outline),
];

String _rating(Object? value) => double.tryParse('$value')?.toStringAsFixed(1) ?? '—';

/// 71.
class RatingsPage extends StatelessWidget {
  const RatingsPage({super.key});

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Ratings Dashboard',
    bottom: FilledButton(onPressed: () => context.push('/ratings/reviews'), child: const Text('View Reviews')),
    children: [
      const WelcomeHeader(),
      const Gap(),
      QueryView(
        Queries.performance(0),
        builder: (context, data) {
          final p = asMap(data);
          final count = p.number('rating_count');
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SlSection(
                child: Column(
                  children: [
                    Text(
                      count == 0 ? '—' : '${_rating(p['rating'])} ★',
                      style: Theme.of(context).textTheme.displaySmall,
                    ),
                    Text('Workshop Rating ($count Reviews)'),
                  ],
                ),
              ),
              const Gap(),
              SlGrid(
                minWidth: 140,
                spacing: SlSpace.xs,
                children: [
                  Metric('Total Reviews', '$count'),
                  Metric('5 Star Reviews', '${p.at('rating_distribution.5') ?? 0}'),
                  Metric('Avg. Rating', count == 0 ? '—' : _rating(p['rating'])),
                  Metric('Customer Satisfaction', '${p['satisfaction_percent']}%'),
                ],
              ),
              const Gap(),
              SlTiles([
                SlTile(
                  title: 'Customer Feedback',
                  icon: Icons.forum_outlined,
                  onTap: () => context.push('/ratings/feedback'),
                ),
                SlTile(
                  title: 'Workshop Performance',
                  icon: Icons.insights_outlined,
                  onTap: () => context.push('/analytics'),
                ),
              ]),
            ],
          );
        },
      ),
    ],
  );
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile(this.review);

  final JsonMap review;

  @override
  Widget build(BuildContext context) => SlTile(
    leading: PersonAvatar(review.text('author_name')),
    title: '${review.text('author_name')}  ★ ${review['rating']}',
    subtitle: '${review.text('comment', 'No comment')}\n${SlFormat.date(review['created_at'])}',
    onTap: () => context.push('/ratings/reviews/${review['id']}'),
  );
}

/// 72.
class ReviewsPage extends StatefulWidget {
  const ReviewsPage({super.key});

  @override
  State<ReviewsPage> createState() => _ReviewsPageState();
}

class _ReviewsPageState extends State<ReviewsPage> {
  int _rating = 0;

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Customer Reviews',
    children: [
      SlChoices<int>(
        row: true,
        options: const {0: 'All', 5: '5 ★', 4: '4 ★', 3: '3 ★', 2: '2 ★', 1: '1 ★'},
        value: _rating,
        onChanged: (v) => setState(() => _rating = v),
      ),
      const Gap(),
      PagedView(
        Queries.reviews(_rating == 0 ? null : _rating),
        empty: const SlMessageState(title: 'No reviews yet', icon: Icons.star_border),
        itemBuilder: (context, r) => _ReviewTile(r),
      ),
    ],
  );
}

/// 73.
class ReviewPage extends StatelessWidget {
  const ReviewPage(this.reviewId, {super.key});

  final String reviewId;

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Review Details',
    children: [
      QueryView(
        Queries.review(reviewId),
        builder: (context, data) {
          final r = asMap(data);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SlTile(
                leading: PersonAvatar(r.text('author_name')),
                title: r.text('author_name'),
                subtitle: 'Order #${r['order_code']}',
                onTap: () => context.push('/orders/${r['order_id']}'),
              ),
              const Gap(),
              Center(child: Stars(r.number('rating'), size: 32)),
              const Gap(),
              SlSection(child: Text(r.text('comment', 'The customer did not leave a comment.'))),
              const SectionTitle('Review Summary'),
              SlSection(
                child: Column(
                  children: [
                    for (final (key, label, _) in _aspects)
                      if (r[key] != null) SlInfoRow(label, '${r[key]}.0'),
                    SlInfoRow('Overall', '${r['rating']}.0', emphasise: true),
                  ],
                ),
              ),
              const Gap(),
              if (r['response'] != null) ...[
                SlSection(title: 'Your Response', child: Text(r.text('response'))),
                const Gap(),
              ],
              FilledButton.icon(
                onPressed: () => context.push('/ratings/reviews/$reviewId/respond'),
                icon: const SlGlyph(Icons.reply),
                label: Text(r['response'] == null ? 'Respond' : 'Edit Response'),
              ),
            ],
          );
        },
      ),
    ],
  );
}

/// 74.
class FeedbackPage extends StatelessWidget {
  const FeedbackPage({super.key});

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Customer Feedback',
    children: [
      const SlGlyph(Icons.forum_outlined, size: 72, color: SlColors.primary),
      const Text('What customers say about your stitching, quality and service.', textAlign: TextAlign.center),
      const Gap(),
      QueryView(
        Queries.performance(0),
        builder: (context, data) {
          final aspects = asMap(data).child('aspects_percent');
          return SlTiles([
            for (final (key, label, icon) in _aspects)
              SlTile(title: label, icon: icon, trailing: Text(aspects[key] == null ? '—' : '${aspects[key]}%')),
          ]);
        },
      ),
      const SectionTitle('Recent Comments'),
      PagedView(
        Queries.reviews(),
        empty: const Text('No comments yet.'),
        where: (r) => r['comment'] != null,
        itemBuilder: (context, r) => _ReviewTile(r),
      ),
    ],
  );
}

/// 75.
class RespondPage extends ConsumerStatefulWidget {
  const RespondPage(this.reviewId, {super.key});

  final String reviewId;

  @override
  ConsumerState<RespondPage> createState() => _RespondPageState();
}

class _RespondPageState extends ConsumerState<RespondPage> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _post() async {
    if (_text.text.trim().length < 2) return showMessage(context, 'Write your response.', error: true);
    final (ok, _) = await perform(
      context,
      ref,
      Commands.respondToReview(widget.reviewId, _text.text.trim()),
      success: 'Response posted',
    );
    if (ok && mounted) context.leave('/ratings/reviews/${widget.reviewId}');
  }

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Respond to Review',
    bottom: SlSubmitButton('Post Response', icon: Icons.send, busy: ref.watch(actionProvider), onPressed: _post),
    children: [
      QueryView(Queries.review(widget.reviewId), skeletonRows: 1, builder: (context, data) => _ReviewTile(asMap(data))),
      const Gap(),
      TextField(
        controller: _text,
        minLines: 4,
        maxLines: 6,
        maxLength: 300,
        decoration: const InputDecoration(labelText: 'Your Response'),
      ),
    ],
  );
}

/// 76.
class AnalyticsPage extends StatefulWidget {
  const AnalyticsPage({super.key});

  @override
  State<AnalyticsPage> createState() => _AnalyticsPageState();
}

class _AnalyticsPageState extends State<AnalyticsPage> {
  int _days = 30;

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Workshop Performance',
    children: [
      SlChoices<int>(
        row: true,
        options: const {30: 'Last 30 Days', 90: 'Last 3 Months', 0: 'All Time'},
        value: _days,
        onChanged: (v) => setState(() => _days = v),
      ),
      const Gap(),
      QueryView(
        Queries.performance(_days),
        builder: (context, data) {
          final p = asMap(data);
          final trend = p.rows('trend');
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SlGrid(
                minWidth: 140,
                spacing: SlSpace.xs,
                children: [
                  Metric('Avg. Rating', p.number('rating_count') == 0 ? '—' : _rating(p['rating'])),
                  Metric('Satisfaction', '${p['satisfaction_percent']}%'),
                  Metric('Orders Completed', '${p['completed_orders']}'),
                  Metric('Return / Rework', '${p['rework_percent']}%'),
                  Metric('On Time', '${p['on_time_percent']}%'),
                  Metric('Acceptance', '${p['acceptance_percent']}%'),
                ],
              ),
              const SectionTitle('Performance Trend (weekly rating)'),
              Bars([for (var i = 0; i < trend.length; i++) ('Week ${i + 1}', trend[i].number('rating'))]),
            ],
          );
        },
      ),
      const Gap(),
      SlTiles([
        SlTile(
          title: 'Order Completion Statistics',
          icon: Icons.task_alt,
          onTap: () => context.push('/analytics/completion'),
        ),
        SlTile(
          title: 'Customer Retention',
          icon: Icons.people_outline,
          onTap: () => context.push('/analytics/retention'),
        ),
        SlTile(
          title: 'Business Growth Insights',
          icon: Icons.trending_up,
          onTap: () => context.push('/analytics/insights'),
        ),
      ]),
    ],
  );
}

/// 77.
class CompletionPage extends StatefulWidget {
  const CompletionPage({super.key});

  @override
  State<CompletionPage> createState() => _CompletionPageState();
}

class _CompletionPageState extends State<CompletionPage> {
  int _days = 30;

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Order Completion Statistics',
    children: [
      SlChoices<int>(
        row: true,
        options: const {30: 'This Month', 90: 'Last 3 Months', 0: 'All Time'},
        value: _days,
        onChanged: (v) => setState(() => _days = v),
      ),
      const Gap(),
      QueryView(
        Queries.performance(_days),
        builder: (context, data) {
          final p = asMap(data);
          final rate = p.number('completion_percent');
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: SizedBox.square(
                  dimension: 160,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: (rate / 100).clamp(0, 1).toDouble(),
                        strokeWidth: 14,
                        backgroundColor: SlColors.blush,
                        semanticsLabel: 'Completion rate',
                      ),
                      Center(child: Text('$rate%\nCompletion', textAlign: TextAlign.center)),
                    ],
                  ),
                ),
              ),
              const Gap(),
              SlSection(
                child: Column(
                  children: [
                    SlInfoRow('Total Orders', '${p['total_orders']}'),
                    SlInfoRow('Completed', '${p['completed_orders']}'),
                    SlInfoRow('In Progress', '${p['in_progress_orders']}'),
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

/// 78.
class RetentionPage extends StatelessWidget {
  const RetentionPage({super.key});

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Customer Retention',
    children: [
      QueryView(
        Queries.retention(),
        builder: (context, data) {
          final r = asMap(data);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SlGrid(
                minWidth: 140,
                spacing: SlSpace.xs,
                children: [
                  Metric('Total Customers', '${r['total_customers']}'),
                  Metric('Repeat Customers', '${r['repeat_percent']}%'),
                ],
              ),
              const SectionTitle('Repeat Order Rate'),
              Bars([for (final m in r.rows('series')) ('${m['month']}'.substring(5), m.number('repeat_percent'))]),
              const Gap(),
              SlTile(
                title: '${r['repeat_percent']}% of your customers have placed more than one order.',
                icon: Icons.repeat,
              ),
            ],
          );
        },
      ),
    ],
  );
}

/// 80.
class InsightsPage extends StatelessWidget {
  const InsightsPage({super.key});

  static const _routes = {
    'portfolio': '/portfolio',
    'services': '/workshop/edit/services',
    'on_time': '/workshop/capacity',
    'acceptance': '/workshop/acceptance',
    'keep_going': '/workshop/calendar',
    'quality': '/measurements',
  };

  @override
  Widget build(BuildContext context) => SlPage(
    title: 'Business Growth Insights',
    children: [
      const SlGlyph(Icons.trending_up, size: 72, color: SlColors.primary),
      Text('Growth Insights', style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
      const Text('Recommendations from your own numbers.', textAlign: TextAlign.center),
      const Gap(),
      QueryView(
        Queries.insights(),
        builder: (context, data) => SlTiles([
          for (final tip in asRows(data))
            SlTile(
              title: tip.text('message'),
              icon: Icons.lightbulb_outline,
              onTap: _routes[tip['code']] == null ? null : () => context.push(_routes[tip['code']]!),
            ),
        ]),
      ),
    ],
  );
}
