import 'package:flutter/material.dart';

import '../../../../core/formatters/app_formatters.dart';
import '../../../groups/domain/group_models.dart';

class GrocerySessionSplitDraft {
  const GrocerySessionSplitDraft({
    required this.payerMemberId,
    required this.expenseDate,
    this.notes,
  });

  final String payerMemberId;
  final DateTime expenseDate;
  final String? notes;
}

Future<GrocerySessionSplitDraft?> showGrocerySessionSplitSheet({
  required BuildContext context,
  required String listTitle,
  required String householdName,
  required double actualTotal,
  required List<GroupMemberOption> members,
  PaymentFairnessSuggestion? suggestion,
}) async {
  final notesController = TextEditingController();
  var selectedPayerId =
      suggestion?.recommendedMemberId ??
      (members.isNotEmpty ? members.first.id : '');
  var expenseDate = DateTime.now();

  final result = await showModalBottomSheet<GrocerySessionSplitDraft>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) {
      final theme = Theme.of(context);
      final mediaQuery = MediaQuery.of(context);

      return StatefulBuilder(
        builder: (context, setState) {
          return Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              16 + mediaQuery.viewInsets.bottom,
            ),
            child: Material(
              color: theme.colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(28),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.outlineVariant,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text('Split grocery run', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 6),
                    Text(
                      '$householdName • ${AppFormatters.currency(actualTotal)}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer.withValues(
                          alpha: 0.34,
                        ),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            listTitle,
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'HatiCart will split the final total equally across ${members.length} members.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (suggestion != null) ...[
                      const SizedBox(height: 14),
                      Text(
                        suggestion.headline,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        suggestion.reason,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    DropdownButtonFormField<String>(
                      initialValue: selectedPayerId,
                      decoration: const InputDecoration(
                        labelText: 'Who paid?',
                      ),
                      items: [
                        for (final member in members)
                          DropdownMenuItem<String>(
                            value: member.id,
                            child: Text(member.name),
                          ),
                      ],
                      onChanged: (value) {
                        if (value == null) {
                          return;
                        }
                        setState(() => selectedPayerId = value);
                      },
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: expenseDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now().add(
                            const Duration(days: 365),
                          ),
                        );
                        if (picked != null) {
                          setState(() => expenseDate = picked);
                        }
                      },
                      borderRadius: BorderRadius.circular(18),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Trip date',
                        ),
                        child: Text(
                          MaterialLocalizations.of(
                            context,
                          ).formatMediumDate(expenseDate),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: notesController,
                      minLines: 1,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Notes',
                        hintText: 'Optional receipt or shopping note.',
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            onPressed: selectedPayerId.isEmpty
                                ? null
                                : () {
                                    Navigator.of(context).pop(
                                      GrocerySessionSplitDraft(
                                        payerMemberId: selectedPayerId,
                                        expenseDate: expenseDate,
                                        notes: notesController.text.trim().isEmpty
                                            ? null
                                            : notesController.text.trim(),
                                      ),
                                    );
                                  },
                            child: const Text('Split'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );

  notesController.dispose();
  return result;
}
