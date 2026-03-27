import 'package:flutter/material.dart';

import '../../domain/group_models.dart';

class NextPayerCard extends StatelessWidget {
  const NextPayerCard({
    super.key,
    required this.suggestion,
    this.groupName,
    this.actionLabel,
    this.onAction,
  });

  final PaymentFairnessSuggestion suggestion;
  final String? groupName;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  height: 36,
                  width: 36,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.balance_outlined,
                    size: 18,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        groupName?.trim().isNotEmpty == true
                            ? groupName!
                            : 'Fair pay next',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        suggestion.headline,
                        style: theme.textTheme.titleMedium,
                      ),
                    ],
                  ),
                ),
                if (actionLabel != null && onAction != null)
                  FilledButton.tonal(
                    onPressed: onAction,
                    child: Text(actionLabel!),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              suggestion.reason,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _Pill(
                  label: '${suggestion.recommendedRecentPayerCount} recent pays',
                ),
                _Pill(
                  label: '${suggestion.recentExpenseCount} expenses checked',
                ),
                if (suggestion.lastPayerStreak >= 2 &&
                    suggestion.lastPayerName != null)
                  _Pill(
                    label:
                        '${suggestion.lastPayerName} paid ${suggestion.lastPayerStreak} in a row',
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Text(label, style: theme.textTheme.labelMedium),
    );
  }
}
