import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/formatters/app_formatters.dart';
import '../../../core/widgets/ad_banner.dart';
import '../../../core/widgets/app_page_layout.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../../core/widgets/metric_card.dart';
import '../../../core/widgets/responsive_wrap_grid.dart';
import '../../../core/widgets/section_heading.dart';
import '../../grocery/application/grocery_providers.dart';
import '../../groups/application/group_providers.dart';

class InsightsScreen extends ConsumerWidget {
  const InsightsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(groceryEntriesProvider);
    final comparisons = ref.watch(groceryComparisonProvider);
    final expenses = ref.watch(allExpensesProvider);

    final firstError = entries.error ?? comparisons.error ?? expenses.error;

    if (entries.isLoading || comparisons.isLoading || expenses.isLoading) {
      return const AppPageLayout(
        header: GradientHeader(
          title: 'Insights',
          subtitle: 'A quick read on your trends.',
        ),
        children: [AppLoadingState(label: 'Loading insights')],
      );
    }

    if (firstError != null) {
      return AppPageLayout(
        header: const GradientHeader(
          title: 'Insights',
          subtitle: 'A quick read on your trends.',
        ),
        children: [AppErrorState(message: 'Could not load insights.')],
      );
    }

    final allEntries = entries.requireValue;
    final allComparisons = comparisons.requireValue;
    final allExpenses = expenses.requireValue;

    if (allEntries.isEmpty && allExpenses.isEmpty) {
      return const AppPageLayout(
        header: GradientHeader(
          title: 'Insights',
          subtitle: 'A quick read on your trends.',
        ),
        children: [
          EmptyStateCard(
            icon: Icons.bar_chart_outlined,
            title: 'No insights yet',
            message: 'Add prices or expenses to unlock trends.',
          ),
        ],
      );
    }

    final now = DateTime.now();
    final weeklyTotal = allEntries
        .where((entry) => entry.purchasedAt.isAfter(now.subtract(const Duration(days: 7))))
        .fold<double>(0, (sum, entry) => sum + entry.price);
    final monthlyTotal = allEntries
        .where((entry) => entry.purchasedAt.isAfter(now.subtract(const Duration(days: 30))))
        .fold<double>(0, (sum, entry) => sum + entry.price);

    final groceryByCategory = groupBy(
      allEntries.where(
        (entry) => entry.category != null && entry.category!.trim().isNotEmpty,
      ),
      (entry) => entry.category!,
    );
    final topCategory = groceryByCategory.entries
        .map(
          (entry) => MapEntry(
            entry.key,
            entry.value.fold<double>(0, (sum, row) => sum + row.price),
          ),
        )
        .sorted((a, b) => b.value.compareTo(a.value))
        .firstOrNull;

    final storeWins = allComparisons.fold<Map<String, int>>({}, (map, item) {
      map[item.cheapestStoreName] = (map[item.cheapestStoreName] ?? 0) + 1;
      return map;
    }).entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final cheapestStore = storeWins.firstOrNull;

    final biggestIncrease = allComparisons
        .where((item) => item.hasIncrease)
        .sorted((a, b) => b.changeVsPrevious.compareTo(a.changeVsPrevious))
        .firstOrNull;

    final frequentItem = groupBy(allEntries, (entry) => entry.itemId).entries
        .sorted((a, b) => b.value.length.compareTo(a.value.length))
        .firstOrNull;
    final frequentItemInsight = frequentItem == null
        ? null
        : allComparisons.firstWhereOrNull(
            (item) => item.itemId == frequentItem.key,
          );

    return AppPageLayout(
      header: const GradientHeader(
        title: 'Insights',
        subtitle: 'A quick read on your trends.',
      ),
      children: [
        ResponsiveWrapGrid(
          maxColumns: 2,
          children: [
            MetricCard(
              label: 'This week',
              value: AppFormatters.currency(weeklyTotal),
              icon: Icons.shopping_bag_outlined,
            ),
            MetricCard(
              label: 'This month',
              value: AppFormatters.currency(monthlyTotal),
              icon: Icons.calendar_month_outlined,
            ),
            MetricCard(
              label: 'Top category',
              value: topCategory?.key ?? 'None yet',
              icon: Icons.category_outlined,
              caption: topCategory == null
                  ? null
                  : AppFormatters.currency(topCategory.value),
            ),
            MetricCard(
              label: 'Store leader',
              value: cheapestStore?.key ?? 'None yet',
              icon: Icons.storefront_outlined,
              caption: cheapestStore == null
                  ? null
                  : '${cheapestStore.value} wins',
            ),
          ],
        ),
        const SizedBox(height: 20),
        const SectionHeading(title: 'Quick reads'),
        if (biggestIncrease == null &&
            frequentItemInsight == null &&
            topCategory == null)
          const EmptyStateCard(
            icon: Icons.lightbulb_outline,
            title: 'No reads yet',
            message: 'Track a few more prices to surface insights.',
          )
        else ...[
          if (biggestIncrease != null)
            _InsightCard(
              title: '${biggestIncrease.label} increased',
              subtitle:
                  'Latest jump: ${AppFormatters.currency(biggestIncrease.changeVsPrevious.abs())}',
              trailing: 'Cheapest at ${biggestIncrease.cheapestStoreName}',
            ),
          if (frequentItemInsight != null)
            _InsightCard(
              title: 'Best store for ${frequentItemInsight.label}',
              subtitle: frequentItemInsight.cheapestStoreName,
              trailing: AppFormatters.currency(
                frequentItemInsight.cheapestPrice,
              ),
            ),
          if (topCategory != null)
            _InsightCard(
              title: '${topCategory.key} leads spending',
              subtitle: 'Most spent grocery category this month',
              trailing: AppFormatters.currency(topCategory.value),
            ),
        ],
        const SizedBox(height: 20),
        const SectionHeading(title: 'Most expensive items'),
        if (allComparisons.isEmpty)
          const EmptyStateCard(
            icon: Icons.shopping_cart_outlined,
            title: 'No items yet',
            message: 'Track prices to see which items cost most.',
          )
        else
          ...allComparisons
              .sorted((a, b) => b.latestPrice.compareTo(a.latestPrice))
              .take(5)
              .map(
                (item) => Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    title: Text(item.label),
                    subtitle: Text('Cheapest at ${item.cheapestStoreName}'),
                    trailing: Text(
                      AppFormatters.currency(item.latestPrice),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                ),
              ),
        const SizedBox(height: 20),
        const SectionHeading(title: 'Top payers'),
        if (allExpenses.isEmpty)
          const EmptyStateCard(
            icon: Icons.person_outline,
            title: 'No payer history',
            message: 'Add a shared expense to see payer trends.',
          )
        else
          ...groupBy(allExpenses, (expense) => expense.payerName).entries
              .map(
                (entry) => MapEntry(
                  entry.key,
                  entry.value.fold<double>(
                    0,
                    (sum, row) => sum + row.totalAmount,
                  ),
                ),
              )
              .sorted((a, b) => b.value.compareTo(a.value))
              .take(5)
              .map(
                (item) => Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    title: Text(item.key),
                    trailing: Text(
                      AppFormatters.currency(item.value),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                ),
              ),
        const AdBanner(),
      ],
    );
  }
}

class _InsightCard extends StatelessWidget {
  const _InsightCard({
    required this.title,
    required this.subtitle,
    required this.trailing,
  });

  final String title;
  final String subtitle;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: Text(
          trailing,
          style: Theme.of(context).textTheme.labelLarge,
          textAlign: TextAlign.end,
        ),
      ),
    );
  }
}
