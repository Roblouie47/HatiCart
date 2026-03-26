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

class BalancesScreen extends ConsumerWidget {
  const BalancesScreen({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balances = ref.watch(groupBalancesProvider(groupId));

    return Scaffold(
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
                  message: 'There are no open balances right now.',
                  actionLabel: 'Add expense',
                  onAction: () => context.push('/groups/$groupId/expense/new'),
                ),
              ],
            );
          }

          final totalUnsettled = items.fold<double>(
            0,
            (sum, balance) => sum + balance.amount,
          );

          return AppPageLayout(
            topSafeArea: false,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            header: GradientHeader(
              title: 'Balances',
              subtitle: 'See who owes whom.',
              trailing: FilledButton.tonal(
                onPressed: () => context.push('/groups/$groupId/reminders'),
                child: const Text('Reminders'),
              ),
            ),
            children: [
              ResponsiveWrapGrid(
                maxColumns: 2,
                children: [
                  MetricCard(
                    label: 'Open',
                    value: '${items.length}',
                    icon: Icons.sync_alt_outlined,
                  ),
                  MetricCard(
                    label: 'Total',
                    value: AppFormatters.currency(totalUnsettled),
                    icon: Icons.account_balance_wallet_outlined,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const SectionHeading(title: 'Who owes whom'),
              for (final balance in items)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: const _MiniIcon(),
                    title: Text(
                      '${balance.debtorName} owes ${balance.creditorName}',
                    ),
                    trailing: Text(
                      AppFormatters.currency(balance.amount),
                      style: Theme.of(context).textTheme.titleSmall,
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
