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

    return AppPageLayout(
      header: GradientHeader(
        title: 'Home',
        subtitle: 'Track prices and shared costs in one place.',
        trailing: FilledButton.tonalIcon(
          onPressed: () => context.push('/grocery/entry/new'),
          icon: const Icon(Icons.add),
          label: const Text('Add price'),
        ),
      ),
      children: [
        AsyncValueView(
          value: snapshot,
          data: (data) {
            final activeGroups = groups.asData?.value.length ?? 0;
            return Column(
              children: [
                ResponsiveWrapGrid(
                  maxColumns: 2,
                  children: [
                    MetricCard(
                      label: 'This week',
                      value: AppFormatters.currency(data.weeklyGroceryTotal),
                      icon: Icons.shopping_bag_outlined,
                    ),
                    MetricCard(
                      label: 'This month',
                      value: AppFormatters.currency(data.monthlyGroceryTotal),
                      icon: Icons.calendar_month_outlined,
                    ),
                    MetricCard(
                      label: 'Unsettled',
                      value: AppFormatters.currency(data.outstandingBalances),
                      icon: Icons.account_balance_wallet_outlined,
                    ),
                    MetricCard(
                      label: 'Lists',
                      value: '${data.activeLists}',
                      icon: Icons.checklist_outlined,
                      caption: '$activeGroups groups',
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Card(
                  child: ListTile(
                    leading: const _MiniIcon(icon: Icons.storefront_outlined),
                    title: Text(
                      data.cheapestStoreLabel == 'No prices yet'
                          ? 'No price leader yet'
                          : data.cheapestStoreLabel,
                    ),
                    subtitle: Text(
                      data.priceAlerts == 0
                          ? 'No recent price increases'
                          : '${data.priceAlerts} recent price alerts',
                    ),
                    trailing: TextButton(
                      onPressed: () => context.push('/grocery/compare'),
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
              onTap: () => context.push('/grocery/entry/new'),
            ),
            _ActionTile(
              icon: Icons.playlist_add_outlined,
              label: 'New list',
              onTap: () => context.push('/grocery/list/new'),
            ),
            _ActionTile(
              icon: Icons.calculate_outlined,
              label: 'Budget',
              onTap: () => context.push('/grocery/budget'),
            ),
            _ActionTile(
              icon: Icons.group_add_outlined,
              label: 'New group',
              onTap: () => context.push('/groups/create'),
            ),
          ],
        ),
        const SizedBox(height: 20),
        const SectionHeading(title: 'Recent'),
        _RecentActivitySection(entries: entries, expenses: expenses),
        const SizedBox(height: 20),
        SectionHeading(
          title: 'Price watch',
          actionLabel: 'See all',
          onAction: () => context.push('/grocery/compare'),
        ),
        AsyncValueView(
          value: comparisons,
          data: (items) {
            if (items.isEmpty) {
              return EmptyStateCard(
                icon: Icons.bar_chart_outlined,
                title: 'No price data yet',
                message: 'Add a grocery price to start comparing stores.',
                actionLabel: 'Add price',
                onAction: () => context.push('/grocery/entry/new'),
              );
            }

            return Column(
              children: [
                for (final item in items.take(3))
                  Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: const _MiniIcon(
                        icon: Icons.shopping_cart_outlined,
                      ),
                      title: Text(item.label),
                      subtitle: Text(
                        'Latest ${AppFormatters.currency(item.latestPrice)} · Cheapest ${AppFormatters.currency(item.cheapestPrice)}',
                      ),
                      trailing: Text(
                        item.changeVsPrevious == 0
                            ? 'Flat'
                            : '${item.changeVsPrevious > 0 ? '+' : '-'}${AppFormatters.currency(item.changeVsPrevious.abs())}',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: item.changeVsPrevious > 0
                              ? Theme.of(context).colorScheme.error
                              : Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        SectionHeading(
          title: 'Households',
          actionLabel: 'Create',
          onAction: () => context.push('/groups/create'),
        ),
        AsyncValueView(
          value: groups,
          data: (items) {
            if (items.isEmpty) {
              return EmptyStateCard(
                icon: Icons.groups_outlined,
                title: 'No groups yet',
                message:
                    'Create a group to split rent, groceries, or utilities.',
                actionLabel: 'Create group',
                onAction: () => context.push('/groups/create'),
              );
            }

            return Column(
              children: [
                for (final group in items.take(3))
                  Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: const _MiniIcon(icon: Icons.groups_outlined),
                      title: Text(group.name),
                      subtitle: Text(
                        '${group.memberCount} members · ${group.recentExpenseCount} recent',
                      ),
                      trailing: Text(
                        AppFormatters.currency(group.unsettledTotal),
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      onTap: () => context.push('/groups/${group.id}/balances'),
                    ),
                  ),
              ],
            );
          },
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
    if (entries.isLoading || expenses.isLoading) {
      return const AppLoadingState(label: 'Loading recent activity');
    }
    if (entries.hasError) {
      return AppErrorState(message: entries.error.toString());
    }
    if (expenses.hasError) {
      return AppErrorState(message: expenses.error.toString());
    }

    final activity = <_DashboardActivity>[
      for (final entry in entries.requireValue.take(4))
        _DashboardActivity(
          title: entry.label,
          subtitle:
              '${entry.storeName} · ${AppFormatters.currency(entry.price)}',
          timestamp: entry.purchasedAt,
          icon: Icons.shopping_bag_outlined,
          onTap: () => context.push('/grocery/entry/${entry.id}'),
        ),
      for (final expense in expenses.requireValue.take(4))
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

    if (activity.isEmpty) {
      return const EmptyStateCard(
        icon: Icons.schedule_outlined,
        title: 'Nothing yet',
        message: 'Your latest grocery and household activity will show here.',
      );
    }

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
