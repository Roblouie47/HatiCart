import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

class ReceiptSummaryLine {
  const ReceiptSummaryLine({required this.label, required this.value});

  final String label;
  final String value;
}

Future<void> showReceiptSummarySheet({
  required BuildContext context,
  required String title,
  required String subtitle,
  required String totalLabel,
  required String totalValue,
  required List<ReceiptSummaryLine> lines,
  String? helperText,
  String? shareText,
}) {
  final theme = Theme.of(context);

  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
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
                Text(title, style: theme.textTheme.titleLarge),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer.withValues(
                      alpha: 0.42,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        totalLabel,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(totalValue, style: theme.textTheme.headlineSmall),
                    ],
                  ),
                ),
                if (lines.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  for (final line in lines) ...[
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            line.label,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Text(line.value, style: theme.textTheme.titleSmall),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
                if (helperText != null && helperText.trim().isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    helperText,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    if (shareText != null && shareText.trim().isNotEmpty)
                      OutlinedButton.icon(
                        onPressed: () => SharePlus.instance.share(
                          ShareParams(text: shareText),
                        ),
                        icon: const Icon(Icons.share_outlined),
                        label: const Text('Share'),
                      ),
                    if (shareText != null && shareText.trim().isNotEmpty)
                      const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Done'),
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
}
