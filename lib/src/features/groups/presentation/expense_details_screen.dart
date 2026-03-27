import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/formatters/app_formatters.dart';
import '../../../core/widgets/app_page_layout.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../../core/widgets/section_heading.dart';
import '../application/group_providers.dart';
import '../domain/group_models.dart';

class ExpenseDetailsScreen extends ConsumerStatefulWidget {
  const ExpenseDetailsScreen({
    super.key,
    required this.groupId,
    required this.expenseId,
  });

  final String groupId;
  final String expenseId;

  @override
  ConsumerState<ExpenseDetailsScreen> createState() =>
      _ExpenseDetailsScreenState();
}

class _ExpenseDetailsScreenState extends ConsumerState<ExpenseDetailsScreen> {
  final Set<String> _settlingSplitIds = <String>{};

  @override
  Widget build(BuildContext context) {
    final details = ref.watch(expenseDetailProvider(widget.expenseId));
    final payments = ref.watch(expensePaymentHistoryProvider(widget.expenseId));
    final editor = ref.watch(groupEditorProvider(widget.groupId));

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
                  message: 'This expense is no longer available.',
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
                                'Open ${AppFormatters.currency(data.expense.outstandingAmount)}',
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
                subtitle: 'Settle a share once someone has paid their part.',
              ),
              for (final split in data.splits)
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(16),
                    title: Text(split.memberName),
                    subtitle: Text(
                      split.memberId == data.expense.payerMemberId
                          ? 'Payer'
                          : split.percentage == null
                          ? 'Owes ${AppFormatters.currency(split.amountOwed)}'
                          : 'Owes ${AppFormatters.currency(split.amountOwed)} | ${AppFormatters.percent(split.percentage!)}',
                    ),
                    trailing: _buildTrailingAction(
                      context: context,
                      editorState: editor.asData?.value?.access,
                      expense: data.expense,
                      split: split,
                    ),
                  ),
                ),
              const SizedBox(height: 24),
              const SectionHeading(title: 'Settlement history'),
              AsyncValueView(
                value: payments,
                data: (history) {
                  if (history.isEmpty) {
                    return const EmptyStateCard(
                      icon: Icons.history_outlined,
                      title: 'No settlements yet',
                      message: 'Settled payments will appear here.',
                    );
                  }

                  return Column(
                    children: [
                      for (final payment in history)
                        Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            contentPadding: const EdgeInsets.all(16),
                            leading: const Icon(Icons.history_outlined),
                            title: Text(
                              '${payment.fromMemberName} paid ${payment.toMemberName}',
                            ),
                            subtitle: Text(
                              AppFormatters.dateTime(payment.paidAt),
                            ),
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
    );
  }

  Widget _buildTrailingAction({
    required BuildContext context,
    required GroupAccess? editorState,
    required GroupExpenseView expense,
    required ExpenseSplitView split,
  }) {
    final canEditSharedExpenses = editorState?.canEditSharedExpenses != false;
    final isSettling = _settlingSplitIds.contains(split.id);

    if (split.isSettled || split.memberId == expense.payerMemberId) {
      return const Chip(label: Text('Settled'));
    }

    return FilledButton.tonal(
      onPressed: !canEditSharedExpenses || isSettling
          ? null
          : () =>
                _settleSplit(context: context, expense: expense, split: split),
      child: Text(
        !canEditSharedExpenses
            ? 'Admins only'
            : isSettling
            ? 'Settling...'
            : 'Settle',
      ),
    );
  }

  Future<void> _settleSplit({
    required BuildContext context,
    required GroupExpenseView expense,
    required ExpenseSplitView split,
  }) async {
    final messenger = ScaffoldMessenger.of(context);

    if (split.isSettled) {
      messenger.showSnackBar(
        const SnackBar(content: Text('This split is already settled.')),
      );
      return;
    }
    if (split.amountOwed <= 0) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('This split has no amount left to settle.'),
        ),
      );
      return;
    }
    if (split.memberId.trim().isEmpty || expense.payerMemberId.trim().isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Missing settlement details.')),
      );
      return;
    }

    setState(() => _settlingSplitIds.add(split.id));
    try {
      await ref
          .read(expenseRepositoryProvider)
          .settleSplit(
            groupId: widget.groupId,
            expenseId: widget.expenseId,
            splitId: split.id,
            fromMemberId: split.memberId,
            toMemberId: expense.payerMemberId,
            amount: split.amountOwed,
          );
      ref.invalidate(expenseDetailProvider(widget.expenseId));
      ref.invalidate(expensePaymentHistoryProvider(widget.expenseId));
      ref.invalidate(groupBalancesProvider(widget.groupId));
      ref.invalidate(groupPaymentHistoryProvider(widget.groupId));
      ref.invalidate(groupExpensesProvider(widget.groupId));
      ref.invalidate(groupSummariesProvider);
      ref.invalidate(householdActivityProvider(widget.groupId));

      if (!mounted) {
        return;
      }
      messenger.showSnackBar(
        const SnackBar(content: Text('Settlement saved.')),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      messenger.showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) {
        setState(() => _settlingSplitIds.remove(split.id));
      }
    }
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
