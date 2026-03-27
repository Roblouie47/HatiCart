import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
import '../../grocery/domain/grocery_models.dart';
import '../../groups/application/group_providers.dart';
import '../../groups/domain/group_models.dart';
import '../../groups/presentation/widgets/next_payer_card.dart';
import '../../onboarding/application/onboarding_flow_provider.dart';
import '../../onboarding/presentation/widgets/onboarding_guide.dart';
import '../application/dashboard_provider.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(dashboardSnapshotProvider);
    final comparisons = ref.watch(groceryComparisonProvider);
    final groups = ref.watch(groupSummariesProvider);
    final entries = ref.watch(groceryEntriesProvider);
    final expenses = ref.watch(allExpensesProvider);

    final groupItems = groups.asData?.value ?? const <GroupSummary>[];
    final comparisonItems =
        comparisons.asData?.value ?? const <PriceComparisonSummary>[];
    final expenseItems = expenses.asData?.value ?? const <GroupExpenseView>[];
    final primaryGroupId = groupItems.length == 1 ? groupItems.first.id : null;
    final unsettledExpense = expenseItems.firstWhereOrNull(
      (expense) => !expense.isSettled,
    );
    final activeGroup = groupItems.sorted((first, second) {
      final recentCompare = second.recentExpenseCount.compareTo(
        first.recentExpenseCount,
      );
      if (recentCompare != 0) {
        return recentCompare;
      }
      return second.unsettledTotal.compareTo(first.unsettledTotal);
    }).firstOrNull;
    final fairnessSuggestion = activeGroup == null
        ? null
        : ref.watch(groupFairnessSuggestionProvider(activeGroup.id));
    final suggestionGroup = activeGroup;

    Future<void> openRoute(String route, {bool replace = false}) async {
      final allowed = await confirmOnboardingExitIfNeeded(
        context: context,
        ref: ref,
        destinationLocation: route,
      );
      if (!allowed || !context.mounted) {
        return;
      }
      if (replace) {
        context.go(route);
      } else {
        context.push(route);
      }
    }

    Future<void> openAddPrice() async {
      final nextLocation = await ref
          .read(onboardingFlowProvider.notifier)
          .advanceForAction(OnboardingActionIds.tapAddPrice);
      if (!context.mounted) {
        return;
      }
      if (nextLocation != null) {
        context.go(nextLocation);
      } else {
        context.push('/grocery/entry/new');
      }
    }

    return AppPageLayout(
      header: OnboardingTarget(
        targetId: OnboardingStepIds.dashboardOverview,
        child: GradientHeader(
          title: 'Home',
          subtitle: 'Your prices, lists, and shared costs in one place.',
          trailing: OnboardingTarget(
            targetId: OnboardingStepIds.dashboardAddPrice,
            borderRadius: 20,
            child: FilledButton.tonalIcon(
              onPressed: openAddPrice,
              icon: const Icon(Icons.add),
              label: const Text('Add price'),
            ),
          ),
        ),
      ),
      children: [
        AsyncValueView(
          value: snapshot,
          loadingLabel: 'Loading home',
          data: (data) {
            return Column(
              children: [
                OnboardingTarget(
                  targetId: OnboardingStepIds.dashboardSummary,
                  child: ResponsiveWrapGrid(
                    maxColumns: 2,
                    children: [
                      MetricCard(
                        label: 'Today',
                        value: AppFormatters.currency(data.todayGroceryTotal),
                        icon: Icons.today_outlined,
                      ),
                      MetricCard(
                        label: 'This week',
                        value: AppFormatters.currency(data.weeklyGroceryTotal),
                        icon: Icons.shopping_bag_outlined,
                      ),
                      MetricCard(
                        label: 'You owe',
                        value: AppFormatters.currency(data.youOweTotal),
                        icon: Icons.arrow_upward_outlined,
                      ),
                      MetricCard(
                        label: 'You are owed',
                        value: AppFormatters.currency(data.owedToYouTotal),
                        icon: Icons.arrow_downward_outlined,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: ListTile(
                    leading: const _MiniIcon(icon: Icons.storefront_outlined),
                    title: Text(
                      data.cheapestStoreLabel == 'No prices yet'
                          ? 'No store leader yet'
                          : data.cheapestStoreLabel,
                    ),
                    subtitle: Text(
                      data.cheapestStoreWinCount == 0
                          ? 'Track more prices to surface a winner.'
                          : 'Cheapest for ${data.cheapestStoreWinCount} tracked items',
                    ),
                    trailing: TextButton(
                      onPressed: () => openRoute('/grocery/compare'),
                      child: const Text('Compare'),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        const SectionHeading(title: 'Quick actions'),
        ResponsiveWrapGrid(
          maxColumns: 2,
          children: [
            _ActionTile(
              icon: Icons.receipt_long_outlined,
              label: 'Add price',
              onTap: openAddPrice,
            ),
            _ActionTile(
              icon: Icons.playlist_add_outlined,
              label: 'New list',
              onTap: () => openRoute('/grocery/list/new'),
            ),
            _ActionTile(
              icon: Icons.group_add_outlined,
              label: 'Add expense',
              onTap: () async {
                if (groups.isLoading || groups.hasError) {
                  await openRoute('/groups', replace: true);
                  return;
                }
                if (groupItems.isEmpty) {
                  await openRoute('/groups/create');
                  return;
                }
                if (primaryGroupId != null) {
                  await openRoute('/groups/$primaryGroupId/expense/new');
                  return;
                }
                await openRoute('/groups', replace: true);
              },
            ),
            _ActionTile(
              icon: Icons.payments_outlined,
              label: 'Settle',
              onTap: () async {
                if (unsettledExpense != null) {
                  await openRoute(
                    '/groups/${unsettledExpense.groupId}/expense/${unsettledExpense.id}',
                  );
                  return;
                }
                if (groups.isLoading || groups.hasError) {
                  await openRoute('/groups', replace: true);
                  return;
                }
                if (primaryGroupId != null) {
                  await openRoute('/groups/$primaryGroupId/balances');
                  return;
                }
                await openRoute('/groups', replace: true);
              },
            ),
          ],
        ),
        const SizedBox(height: 20),
        if (fairnessSuggestion?.asData?.value != null &&
            suggestionGroup != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: NextPayerCard(
              suggestion: fairnessSuggestion!.asData!.value!,
              groupName: suggestionGroup.name,
              actionLabel: suggestionGroup.canEditSharedExpenses
                  ? 'Add expense'
                  : null,
              onAction: suggestionGroup.canEditSharedExpenses
                  ? () => openRoute('/groups/${suggestionGroup.id}/expense/new')
                  : null,
            ),
          ),
        const SectionHeading(title: 'Latest activity'),
        _RecentActivitySection(entries: entries, expenses: expenses),
        const SizedBox(height: 20),
        SectionHeading(
          title: 'Price watch',
          actionLabel: 'See all',
          onAction: () => openRoute('/grocery/compare'),
        ),
        if (comparisons.isLoading && comparisonItems.isEmpty)
          const AppLoadingState(label: 'Loading price watch')
        else if (comparisonItems.isEmpty)
          EmptyStateCard(
            icon: Icons.bar_chart_outlined,
            title: comparisons.hasError
                ? 'Price watch unavailable'
                : 'No price watch yet',
            message: comparisons.hasError
                ? 'Open Grocery to refresh your latest price comparisons.'
                : 'Add one price to start comparing stores.',
            actionLabel: 'Add price',
            onAction: openAddPrice,
          )
        else
          Column(
            children: [
              for (final item in [
                ...comparisonItems.where((entry) => entry.hasIncrease),
                ...comparisonItems.where((entry) => !entry.hasIncrease),
              ].take(3))
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: const _MiniIcon(
                      icon: Icons.shopping_cart_outlined,
                    ),
                    title: Text(item.label),
                    subtitle: Text(
                      item.hasIncrease
                          ? 'Up by ${AppFormatters.currency(item.changeVsPrevious.abs())} | Cheapest at ${item.cheapestStoreName}'
                          : 'Cheapest at ${item.cheapestStoreName} | Average ${AppFormatters.currency(item.averagePrice)}',
                    ),
                    trailing: Text(
                      AppFormatters.currency(item.latestPrice),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                ),
            ],
          ),
        const SizedBox(height: 20),
        SectionHeading(
          title: 'Households',
          actionLabel: 'Open',
          onAction: () => openRoute('/groups', replace: true),
        ),
        if (groups.isLoading && groupItems.isEmpty)
          const AppLoadingState(label: 'Loading households')
        else if (groupItems.isEmpty)
          EmptyStateCard(
            icon: Icons.groups_outlined,
            title: groups.hasError ? 'Households unavailable' : 'No group yet',
            message: groups.hasError
                ? 'Open Household to refresh your shared data.'
                : 'Create one to start splitting shared expenses.',
            actionLabel: groups.hasError ? 'Open household' : 'Create group',
            onAction: () => groups.hasError
                ? openRoute('/groups', replace: true)
                : openRoute('/groups/create'),
          )
        else
          Column(
            children: [
              for (final group in groupItems.take(2))
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: const _MiniIcon(icon: Icons.groups_outlined),
                    title: Text(group.name),
                    subtitle: Text(
                      '${group.memberCount} members | ${group.recentExpenseCount} recent expenses',
                    ),
                    trailing: Text(
                      AppFormatters.currency(group.unsettledTotal),
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    onTap: () => openRoute('/groups/${group.id}/balances'),
                  ),
                ),
            ],
          ),
        const AdBanner(),
      ],
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              _MiniIcon(icon: icon),
              const SizedBox(width: 12),
              Expanded(child: Text(label, style: theme.textTheme.titleSmall)),
              const Icon(Icons.chevron_right, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentActivitySection extends StatelessWidget {
  const _RecentActivitySection({required this.entries, required this.expenses});

  final AsyncValue<List<GroceryEntryView>> entries;
  final AsyncValue<List<GroupExpenseView>> expenses;

  @override
  Widget build(BuildContext context) {
    final entryItems = entries.asData?.value ?? const <GroceryEntryView>[];
    final expenseItems = expenses.asData?.value ?? const <GroupExpenseView>[];

    if (entryItems.isEmpty &&
        expenseItems.isEmpty &&
        (entries.isLoading || expenses.isLoading)) {
      return const AppLoadingState(label: 'Loading latest activity');
    }
    if (entryItems.isEmpty && expenseItems.isEmpty) {
      if (entries.hasError && expenses.hasError) {
        return const EmptyStateCard(
          icon: Icons.schedule_outlined,
          title: 'Latest activity unavailable',
          message: 'Open Grocery or Household to refresh your recent actions.',
        );
      }
      return const EmptyStateCard(
        icon: Icons.schedule_outlined,
        title: 'Nothing yet',
        message: 'Your latest grocery and household actions show here.',
      );
    }

    final activity = <_DashboardActivity>[
      for (final entry in entryItems.take(4))
        _DashboardActivity(
          title: entry.label,
          subtitle:
              '${entry.storeName} | ${AppFormatters.currency(entry.price)}',
          timestamp: entry.purchasedAt,
          icon: Icons.shopping_bag_outlined,
          onTap: () => context.push('/grocery/entry/${entry.id}'),
        ),
      for (final expense in expenseItems.take(4))
        _DashboardActivity(
          title: expense.title,
          subtitle:
              '${expense.payerName} paid ${AppFormatters.currency(expense.totalAmount)}',
          timestamp: expense.expenseDate,
          icon: Icons.receipt_long_outlined,
          onTap: () =>
              context.push('/groups/${expense.groupId}/expense/${expense.id}'),
        ),
    ]..sort((a, b) => b.timestamp.compareTo(a.timestamp));

    return Column(
      children: [
        for (final item in activity.take(5))
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              leading: _MiniIcon(icon: item.icon),
              title: Text(item.title),
              subtitle: Text(
                '${item.subtitle}\n${AppFormatters.dateTime(item.timestamp)}',
              ),
              isThreeLine: true,
              onTap: item.onTap,
            ),
          ),
      ],
    );
  }
}

class _MiniIcon extends StatelessWidget {
  const _MiniIcon({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      height: 36,
      width: 36,
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 18, color: theme.colorScheme.primary),
    );
  }
}

class _DashboardActivity {
  const _DashboardActivity({
    required this.title,
    required this.subtitle,
    required this.timestamp,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final DateTime timestamp;
  final IconData icon;
  final VoidCallback onTap;
}
