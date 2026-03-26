import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/formatters/app_formatters.dart';
import '../../../core/widgets/app_page_layout.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../../core/widgets/section_heading.dart';
import '../application/group_providers.dart';

class ExpenseDetailsScreen extends ConsumerWidget {
  const ExpenseDetailsScreen({
    super.key,
    required this.groupId,
    required this.expenseId,
  });

  final String groupId;
  final String expenseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final details = ref.watch(expenseDetailProvider(expenseId));

    return Scaffold(
      appBar: AppBar(title: const Text('Expense details')),
      body: AsyncValueView(
        value: details,
        data: (data) {
          if (data == null) {
            return const AppPageLayout(
              topSafeArea: false,
              padding: EdgeInsets.fromLTRB(20, 12, 20, 32),
              children: [
                EmptyStateCard(
                  icon: Icons.receipt_long_outlined,
                  title: 'Expense not found',
                  message:
                      'This expense may have been deleted or is unavailable.',
                ),
              ],
            );
          }

          return AppPageLayout(
            topSafeArea: false,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            header: GradientHeader(
              title: data.expense.title,
              subtitle:
                  '${data.expense.category} | ${AppFormatters.date(data.expense.expenseDate)}',
            ),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          _InfoChip(label: 'Paid by ${data.expense.payerName}'),
                          _InfoChip(
                            label:
                                'Total ${AppFormatters.currency(data.expense.totalAmount)}',
                          ),
                          _InfoChip(
                            label:
                                'Outstanding ${AppFormatters.currency(data.expense.outstandingAmount)}',
                          ),
                        ],
                      ),
                      if ((data.expense.notes ?? '').trim().isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Text(
                          data.expense.notes!,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                                height: 1.45,
                              ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const SectionHeading(
                title: 'Split breakdown',
                subtitle:
                    'Mark balances as paid once a member settles their share.',
              ),
              for (final split in data.splits)
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(16),
                    title: Text(split.memberName),
                    subtitle: Text(
                      split.percentage == null
                          ? 'Share ${AppFormatters.currency(split.amountOwed)}'
                          : 'Share ${AppFormatters.currency(split.amountOwed)} | ${AppFormatters.percent(split.percentage!)}',
                    ),
                    trailing:
                        split.isSettled ||
                            split.memberId == data.expense.payerMemberId
                        ? const Chip(label: Text('Settled'))
                        : FilledButton.tonal(
                            onPressed: () async {
                              await ref
                                  .read(expenseRepositoryProvider)
                                  .settleSplit(
                                    groupId: groupId,
                                    expenseId: expenseId,
                                    splitId: split.id,
                                    fromMemberId: split.memberId,
                                    toMemberId: data.expense.payerMemberId,
                                    amount: split.amountOwed,
                                  );
                            },
                            child: const Text('Mark paid'),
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

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Text(label, style: theme.textTheme.labelLarge),
    );
  }
}
