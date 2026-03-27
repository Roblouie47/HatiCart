import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/formatters/app_formatters.dart';
import '../../../core/widgets/app_page_layout.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../../core/widgets/metric_card.dart';
import '../../../core/widgets/responsive_wrap_grid.dart';
import '../../../core/widgets/section_heading.dart';
import '../application/group_providers.dart';
import '../domain/group_models.dart';

class AnnualFootprintScreen extends ConsumerWidget {
  const AnnualFootprintScreen({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(groupSummariesProvider);
    final footprint = ref.watch(annualFootprintProvider(groupId));
    final activity = ref.watch(householdActivityProvider(groupId));
    final groupName =
        (groups.asData?.value ?? const <GroupSummary>[])
            .firstWhereOrNull((group) => group.id == groupId)
            ?.name ??
        'Household';

    return Scaffold(
      appBar: AppBar(title: const Text('Yearly footprint')),
      body: AsyncValueView(
        value: footprint,
        data: (years) {
          final recentActivity = activity.asData?.value ?? const <HouseholdActivityView>[];
          if (years.isEmpty && recentActivity.isEmpty) {
            return AppPageLayout(
              topSafeArea: false,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              header: GradientHeader(
                title: groupName,
                subtitle: 'A clean yearly view of shared activity.',
              ),
              children: const [
                EmptyStateCard(
                  icon: Icons.calendar_today_outlined,
                  title: 'No yearly history yet',
                  message: 'Shared prices, lists, expenses, and settlements will show here.',
                ),
              ],
            );
          }

          final currentYear = years.firstOrNull;
          final pastYears = currentYear == null ? const <AnnualFootprintSummary>[] : years.skip(1).toList();

          return AppPageLayout(
            topSafeArea: false,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            header: GradientHeader(
              title: groupName,
              subtitle: 'Yearly activity resets naturally every January.',
            ),
            children: [
              if (currentYear != null) ...[
                SectionHeading(title: '${currentYear.year} snapshot'),
                ResponsiveWrapGrid(
                  maxColumns: 2,
                  children: [
                    MetricCard(
                      label: 'Tracked spend',
                      value: AppFormatters.currency(currentYear.totalHouseholdSpending),
                      icon: Icons.payments_outlined,
                    ),
                    MetricCard(
                      label: 'Shared expenses',
                      value: '${currentYear.sharedExpensesAdded}',
                      icon: Icons.receipt_long_outlined,
                    ),
                    MetricCard(
                      label: 'Price updates',
                      value:
                          '${currentYear.groceryEntriesAdded + currentYear.sharedPriceUpdates}',
                      icon: Icons.local_offer_outlined,
                      caption:
                          '${currentYear.sharedPriceUpdates} edits this year',
                    ),
                    MetricCard(
                      label: 'Settlements',
                      value: '${currentYear.settlementsCompleted}',
                      icon: Icons.check_circle_outline,
                      caption: '${currentYear.activeMonthCount} active months',
                    ),
                    MetricCard(
                      label: 'Top category',
                      value: currentYear.topExpenseCategory ?? 'No leader yet',
                      icon: Icons.pie_chart_outline,
                      caption: currentYear.topExpenseCategory == null
                          ? 'Track more shared expenses'
                          : AppFormatters.currency(
                              currentYear.topExpenseCategorySpend,
                            ),
                    ),
                    MetricCard(
                      label: 'Peak month',
                      value: currentYear.peakSpendMonth == null
                          ? 'No peak yet'
                          : _monthLabel(currentYear.peakSpendMonth!),
                      icon: Icons.calendar_month_outlined,
                      caption: currentYear.peakSpendMonth == null
                          ? 'Waiting for more activity'
                          : AppFormatters.currency(currentYear.peakSpendMonthTotal),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _InfoChip(label: '${currentYear.membersJoined} members joined'),
                    _InfoChip(label: '${currentYear.listsCreated} lists created'),
                    _InfoChip(label: '${currentYear.groceryEntriesAdded} grocery entries'),
                    if (currentYear.topExpenseCategory?.trim().isNotEmpty == true)
                      _InfoChip(
                        label:
                            '${currentYear.topExpenseCategory} leads this year',
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                const SectionHeading(title: 'By month'),
                for (final month in currentYear.months.where((month) => month.hasActivity))
                  Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      title: Text(_monthLabel(month.month)),
                      subtitle: Text(
                        '${month.sharedExpensesAdded} expenses | ${month.groceryEntriesAdded + month.sharedPriceUpdates} price actions | ${month.settlementsCompleted} settlements',
                      ),
                      trailing: Text(
                        AppFormatters.currency(month.totalHouseholdSpending),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 20),
              const SectionHeading(title: 'Recent activity'),
              AsyncValueView(
                value: activity,
                data: (items) {
                  if (items.isEmpty) {
                    return const EmptyStateCard(
                      icon: Icons.history_outlined,
                      title: 'No recent activity',
                      message: 'New shared actions will appear here.',
                    );
                  }

                  return Column(
                    children: [
                      for (final event in items.take(10))
                        Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            leading: _ActivityIcon(type: event.type),
                            title: Text(event.message),
                            subtitle: Text(
                              [
                                AppFormatters.dateTime(event.occurredAt),
                                if ((event.amount ?? 0) > 0)
                                  AppFormatters.currency(event.amount!),
                              ].join(' | '),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              if (pastYears.isNotEmpty) ...[
                const SizedBox(height: 20),
                const SectionHeading(title: 'Past years'),
                for (final year in pastYears)
                  Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      title: Text('${year.year}'),
                      subtitle: Text(
                        '${year.sharedExpensesAdded} expenses | ${year.groceryEntriesAdded + year.sharedPriceUpdates} price actions | ${year.topExpenseCategory ?? 'No top category'}',
                      ),
                      trailing: Text(
                        AppFormatters.currency(year.totalHouseholdSpending),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }

  String _monthLabel(int month) {
    const names = [
      '',
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return names[month];
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Text(label, style: theme.textTheme.labelMedium),
    );
  }
}

class _ActivityIcon extends StatelessWidget {
  const _ActivityIcon({required this.type});

  final String type;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final icon = switch (type) {
      'household_created' => Icons.home_work_outlined,
      'member_joined' => Icons.person_add_alt_1_outlined,
      'shared_price_added' => Icons.add_circle_outline,
      'shared_price_updated' => Icons.edit_outlined,
      'shared_list_created' => Icons.playlist_add_check_circle_outlined,
      'expense_added' => Icons.receipt_long_outlined,
      'payment_settled' => Icons.check_circle_outline,
      'member_role_changed' => Icons.admin_panel_settings_outlined,
      _ => Icons.history_outlined,
    };

    return Container(
      height: 36,
      width: 36,
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, size: 18, color: theme.colorScheme.primary),
    );
  }
}
