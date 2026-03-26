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
          subtitle: 'A quick view of your trends.',
        ),
        children: [AppLoadingState(label: 'Loading insights')],
      );
    }

    if (firstError != null) {
      return AppPageLayout(
        header: const GradientHeader(
          title: 'Insights',
          subtitle: 'A quick view of your trends.',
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
          subtitle: 'A quick view of your trends.',
        ),
        children: [
          EmptyStateCard(
            icon: Icons.bar_chart_outlined,
            title: 'No data yet',
            message: 'Add grocery prices or household expenses to see trends.',
          ),
        ],
      );
    }

    final groceryByCategory = groupBy(
      allEntries.where(
        (entry) => entry.category != null && entry.category!.trim().isNotEmpty,
      ),
      (entry) => entry.category!,
    );
    final categoryTotals =
        groceryByCategory.entries
            .map(
              (entry) => MapEntry(
                entry.key,
                entry.value.fold(0.0, (sum, row) => sum + row.price),
              ),
            )
            .toList()
          ..sort((a, b) => b.value.compareTo(a.value));

    final payerTotals =
        groupBy(allExpenses, (expense) => expense.payerName).entries
            .map(
              (entry) => MapEntry(
                entry.key,
                entry.value.fold(0.0, (sum, row) => sum + row.totalAmount),
              ),
            )
            .toList()
          ..sort((a, b) => b.value.compareTo(a.value));

    final storeWins =
        allComparisons
            .fold<Map<String, int>>({}, (map, item) {
              map[item.cheapestStoreName] =
                  (map[item.cheapestStoreName] ?? 0) + 1;
              return map;
            })
            .entries
            .toList()
          ..sort((a, b) => b.value.compareTo(a.value));

    final expensiveItems = [...allComparisons]
      ..sort((a, b) => b.latestPrice.compareTo(a.latestPrice));

    return AppPageLayout(
      header: const GradientHeader(
        title: 'Insights',
        subtitle: 'A quick view of your trends.',
      ),
      children: [
        ResponsiveWrapGrid(
          maxColumns: 2,
          children: [
            MetricCard(
              label: 'Price logs',
              value: '${allEntries.length}',
              icon: Icons.receipt_long_outlined,
            ),
            MetricCard(
              label: 'Categories',
              value: '${categoryTotals.length}',
              icon: Icons.category_outlined,
            ),
            MetricCard(
              label: 'Shared expenses',
              value: '${allExpenses.length}',
              icon: Icons.groups_outlined,
            ),
            MetricCard(
              label: 'Store leader',
              value: storeWins.isEmpty ? 'None' : storeWins.first.key,
              icon: Icons.storefront_outlined,
            ),
          ],
        ),
        const SizedBox(height: 20),
        const SectionHeading(title: 'Spending by category'),
        if (categoryTotals.isEmpty)
          const EmptyStateCard(
            icon: Icons.category_outlined,
            title: 'No categories yet',
            message: 'Add more grocery entries to see category spend.',
          )
        else
          ...categoryTotals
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
        const SizedBox(height: 20),
        const SectionHeading(title: 'Most expensive items'),
        if (expensiveItems.isEmpty)
          const EmptyStateCard(
            icon: Icons.shopping_cart_outlined,
            title: 'No items yet',
            message: 'Track prices to see the most expensive items.',
          )
        else
          ...expensiveItems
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
        if (payerTotals.isEmpty)
          const EmptyStateCard(
            icon: Icons.person_outline,
            title: 'No payer history',
            message: 'Add a shared expense to see who has paid most often.',
          )
        else
          ...payerTotals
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
        const SizedBox(height: 20),
        const SectionHeading(title: 'Cheapest store wins'),
        if (storeWins.isEmpty)
          const EmptyStateCard(
            icon: Icons.store_outlined,
            title: 'No store data',
            message: 'Track more prices to see which store wins most often.',
          )
        else
          ...storeWins
              .take(5)
              .map(
                (item) => Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    title: Text(item.key),
                    trailing: Text(
                      '${item.value}',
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
