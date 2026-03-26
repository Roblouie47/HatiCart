import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/formatters/app_formatters.dart';
import '../../../core/widgets/app_page_layout.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../../core/widgets/responsive_wrap_grid.dart';
import '../../../core/widgets/section_heading.dart';
import '../application/grocery_providers.dart';

class StoreComparisonScreen extends ConsumerWidget {
  const StoreComparisonScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final comparisons = ref.watch(groceryComparisonProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Store comparison')),
      body: AsyncValueView(
        value: comparisons,
        data: (items) {
          if (items.isEmpty) {
            return const AppPageLayout(
              topSafeArea: false,
              padding: EdgeInsets.fromLTRB(20, 12, 20, 32),
              children: [
                EmptyStateCard(
                  icon: Icons.store_outlined,
                  title: 'No store comparisons yet',
                  message:
                      'Add price entries first so HatiCart can compare stores for the same item.',
                ),
              ],
            );
          }

          return AppPageLayout(
            topSafeArea: false,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            header: const GradientHeader(
              title: 'Compare across stores',
              subtitle:
                  'Use your latest logs to see current price gaps, cheapest known stores, and item history.',
            ),
            children: [
              const SectionHeading(
                title: 'Tracked items',
                subtitle:
                    'Each chart reflects the price history you have saved locally.',
              ),
              for (final item in items)
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.label,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 14),
                        ResponsiveWrapGrid(
                          maxColumns: 3,
                          children: [
                            _Stat(
                              label: 'Latest',
                              value:
                                  '${AppFormatters.currency(item.latestPrice)}\n${item.latestStoreName}',
                            ),
                            _Stat(
                              label: 'Cheapest',
                              value:
                                  '${AppFormatters.currency(item.cheapestPrice)}\n${item.cheapestStoreName}',
                            ),
                            _Stat(
                              label: 'Average',
                              value: AppFormatters.currency(item.averagePrice),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        if (item.history.length < 2)
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              color: Theme.of(
                                context,
                              ).colorScheme.surface.withValues(alpha: 0.72),
                            ),
                            child: Text(
                              'Add another price entry for this item to unlock a trend chart.',
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                  ),
                            ),
                          )
                        else
                          SizedBox(
                            height: 150,
                            child: LineChart(
                              LineChartData(
                                minX: 0,
                                maxX: (item.history.length - 1).toDouble(),
                                titlesData: const FlTitlesData(show: false),
                                gridData: const FlGridData(show: false),
                                borderData: FlBorderData(show: false),
                                lineBarsData: [
                                  LineChartBarData(
                                    spots: [
                                      for (
                                        var i = 0;
                                        i < item.history.length;
                                        i++
                                      )
                                        FlSpot(
                                          i.toDouble(),
                                          item.history[i].price,
                                        ),
                                    ],
                                    isCurved: true,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.primary,
                                    barWidth: 3,
                                    dotData: const FlDotData(show: false),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: 0.76),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          Text(value, style: theme.textTheme.titleSmall),
        ],
      ),
    );
  }
}
