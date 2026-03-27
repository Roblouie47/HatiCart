import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
import '../../onboarding/application/onboarding_flow_provider.dart';
import '../../onboarding/presentation/widgets/onboarding_guide.dart';
import 'widgets/next_payer_card.dart';

class BalancesScreen extends ConsumerWidget {
  const BalancesScreen({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balances = ref.watch(groupBalancesProvider(groupId));
    final payments = ref.watch(groupPaymentHistoryProvider(groupId));
    final fairness = ref.watch(groupFairnessSuggestionProvider(groupId));
    final groups = ref.watch(groupSummariesProvider);
    final group = (groups.asData?.value ?? const <GroupSummary>[]).firstWhereOrNull(
      (item) => item.id == groupId,
    );

    return OnboardingRouteFrame(
      location: '/groups/$groupId/balances',
      bottomPadding: 24,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Balances'),
          actions: [
            IconButton(
              onPressed: () => context.push('/groups/$groupId/reminders'),
              icon: const Icon(Icons.notifications_outlined),
            ),
          ],
        ),
        body: AsyncValueView(
          value: balances,
          data: (items) {
            if (items.isEmpty) {
              return AppPageLayout(
                topSafeArea: false,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                children: [
                  EmptyStateCard(
                    icon: Icons.check_circle_outline,
                    title: 'All settled',
                    message: 'No balances need attention right now.',
                    actionLabel: 'Add expense',
                    onAction: () => context.push('/groups/$groupId/expense/new'),
                  ),
                ],
              );
            }

            final youOwe = items
                .where((balance) => balance.debtorIsCurrentUser)
                .fold<double>(0, (sum, balance) => sum + balance.amount);
            final owedToYou = items
                .where((balance) => balance.creditorIsCurrentUser)
                .fold<double>(0, (sum, balance) => sum + balance.amount);

            return AppPageLayout(
              topSafeArea: false,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              header: GradientHeader(
                title: 'Balances',
                subtitle: '${items.length} balances need settling.',
                trailing: FilledButton.tonal(
                  onPressed: () => context.push('/groups/$groupId/reminders'),
                  child: const Text('Reminders'),
                ),
              ),
              children: [
                OnboardingTarget(
                  targetId: OnboardingStepIds.balancesSummary,
                  child: ResponsiveWrapGrid(
                    maxColumns: 2,
                    children: [
                      MetricCard(
                        label: 'You owe',
                        value: AppFormatters.currency(youOwe),
                        icon: Icons.arrow_upward_outlined,
                      ),
                      MetricCard(
                        label: 'You are owed',
                        value: AppFormatters.currency(owedToYou),
                        icon: Icons.arrow_downward_outlined,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                AsyncValueView(
                  value: fairness,
                  data: (suggestion) {
                    if (suggestion == null) {
                      return const SizedBox.shrink();
                    }
                    return NextPayerCard(
                      suggestion: suggestion,
                      groupName: group?.name,
                      actionLabel: group?.canEditSharedExpenses == true
                          ? 'Add expense'
                          : null,
                      onAction: group?.canEditSharedExpenses == true
                          ? () => context.push('/groups/$groupId/expense/new')
                          : null,
                    );
                  },
                ),
                const SizedBox(height: 20),
                const SectionHeading(title: 'Who owes whom'),
                for (final balance in items)
                  Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: const _MiniIcon(),
                      title: Text(balance.plainLanguageLabel),
                      subtitle: Text(
                        balance.involvesCurrentUser
                            ? balance.debtorIsCurrentUser
                                  ? 'You need to settle this one.'
                                  : 'You should receive this payment.'
                            : 'Open household balance',
                      ),
                      trailing: Text(
                        AppFormatters.currency(balance.amount),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                  ),
                const SizedBox(height: 20),
                const SectionHeading(title: 'Settlement history'),
                AsyncValueView(
                  value: payments,
                  data: (history) {
                    if (history.isEmpty) {
                      return const EmptyStateCard(
                        icon: Icons.history_outlined,
                        title: 'No payment history yet',
                        message: 'Settled payments will appear here.',
                      );
                    }

                    return Column(
                      children: [
                        for (final payment in history.take(6))
                          Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              leading: const _HistoryIcon(),
                              title: Text(
                                '${payment.fromMemberName} paid ${payment.toMemberName}',
                              ),
                              subtitle: Text(
                                '${AppFormatters.dateTime(payment.paidAt)}${payment.expenseTitle == null ? '' : '\n${payment.expenseTitle}'}',
                              ),
                              isThreeLine: payment.expenseTitle != null,
                              trailing: Text(
                                AppFormatters.currency(payment.amount),
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MiniIcon extends StatelessWidget {
  const _MiniIcon();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      height: 34,
      width: 34,
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        Icons.sync_alt_outlined,
        size: 18,
        color: theme.colorScheme.primary,
      ),
    );
  }
}

class _HistoryIcon extends StatelessWidget {
  const _HistoryIcon();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      height: 34,
      width: 34,
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        Icons.check_circle_outline,
        size: 18,
        color: theme.colorScheme.secondary,
      ),
    );
  }
}
