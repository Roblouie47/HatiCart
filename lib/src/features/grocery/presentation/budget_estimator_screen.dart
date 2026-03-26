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
import '../application/grocery_providers.dart';
import '../domain/grocery_models.dart';

class BudgetEstimatorScreen extends ConsumerStatefulWidget {
  const BudgetEstimatorScreen({super.key, this.initialListId});

  final String? initialListId;

  @override
  ConsumerState<BudgetEstimatorScreen> createState() =>
      _BudgetEstimatorScreenState();
}

class _BudgetEstimatorScreenState extends ConsumerState<BudgetEstimatorScreen> {
  String? _selectedListId;

  @override
  void initState() {
    super.initState();
    _selectedListId = widget.initialListId;
  }

  @override
  Widget build(BuildContext context) {
    final lists = ref.watch(groceryListsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Budget estimator'),
        actions: [
          if (_selectedListId != null)
            IconButton(
              tooltip: 'Delete list',
              onPressed: () => _confirmDeleteList(context, _selectedListId!),
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: AsyncValueView(
        value: lists,
        data: (items) {
          if (items.isEmpty) {
            return const AppPageLayout(
              topSafeArea: false,
              padding: EdgeInsets.fromLTRB(20, 12, 20, 32),
              children: [
                EmptyStateCard(
                  icon: Icons.calculate_outlined,
                  title: 'No lists to estimate',
                  message:
                      'Create a grocery list first so HatiCart can estimate the total using recent prices.',
                ),
              ],
            );
          }

          final hasSelection =
              _selectedListId != null &&
              items.any((list) => list.id == _selectedListId);
          if (!hasSelection) {
            _selectedListId =
                widget.initialListId != null &&
                    items.any((list) => list.id == widget.initialListId)
                ? widget.initialListId
                : items.first.id;
          }

          final estimate = ref.watch(
            groceryBudgetEstimateProvider(_selectedListId!),
          );

          return AppPageLayout(
            topSafeArea: false,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            header: const GradientHeader(
              title: 'Planned vs actual',
              subtitle:
                  'Estimate your next basket using saved prices, then compare it with what you really spent.',
            ),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedListId,
                    decoration: const InputDecoration(
                      labelText: 'Select list',
                      helperText:
                          'Choose which saved grocery list to estimate.',
                    ),
                    items: [
                      for (final list in items)
                        DropdownMenuItem<String>(
                          value: list.id,
                          child: Text(list.title),
                        ),
                    ],
                    onChanged: (value) =>
                        setState(() => _selectedListId = value),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              AsyncValueView(
                value: estimate,
                data: (basket) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ResponsiveWrapGrid(
                        children: [
                          MetricCard(
                            label: 'Planned total',
                            value: AppFormatters.currency(basket.plannedTotal),
                            icon: Icons.shopping_cart_checkout_outlined,
                          ),
                          MetricCard(
                            label: 'Actual total',
                            value: AppFormatters.currency(basket.actualTotal),
                            icon: Icons.receipt_long_outlined,
                          ),
                          MetricCard(
                            label: 'Variance',
                            value: AppFormatters.currency(basket.variance),
                            icon: Icons.compare_arrows_outlined,
                            caption: basket.variance > 0
                                ? 'Actual is higher than planned'
                                : 'Actual is on budget or lower',
                          ),
                          MetricCard(
                            label: 'Completed lines',
                            value:
                                '${basket.lines.where((line) => line.isChecked).length}',
                            icon: Icons.check_circle_outline,
                            caption: '${basket.lines.length} total line items',
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      const SectionHeading(
                        title: 'Line items',
                        subtitle:
                            'Tap a line to mark it as purchased, capture the actual total, or clear it.',
                      ),
                      for (final line in basket.lines)
                        Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: InkWell(
                            onTap: () => _showLineEditor(context, line),
                            borderRadius: BorderRadius.circular(28),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Checkbox(
                                    value: line.isChecked,
                                    onChanged: (value) async {
                                      await ref
                                          .read(groceryRepositoryProvider)
                                          .updateGroceryListLine(
                                            listItemId: line.listItemId,
                                            isChecked: value ?? false,
                                            actualPrice: value == false
                                                ? null
                                                : line.actualPrice,
                                          );
                                    },
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          line.itemName,
                                          style: Theme.of(
                                            context,
                                          ).textTheme.titleMedium,
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${line.quantity.toStringAsFixed(line.quantity % 1 == 0 ? 0 : 1)} ${line.unit ?? ''}${line.storeName == null ? '' : ' | ${line.storeName}'}',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                color: Theme.of(
                                                  context,
                                                ).colorScheme.onSurfaceVariant,
                                              ),
                                        ),
                                        if ((line.notes ?? '')
                                            .trim()
                                            .isNotEmpty) ...[
                                          const SizedBox(height: 6),
                                          Text(
                                            line.notes!,
                                            style: Theme.of(
                                              context,
                                            ).textTheme.bodySmall,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        AppFormatters.currency(
                                          line.estimatedPrice,
                                        ),
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleMedium,
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        line.actualPrice > 0
                                            ? 'Actual ${AppFormatters.currency(line.actualPrice)}'
                                            : 'Set actual',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: line.actualPrice > 0
                                                  ? Theme.of(
                                                      context,
                                                    ).colorScheme.primary
                                                  : Theme.of(context)
                                                        .colorScheme
                                                        .onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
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

  Future<void> _showLineEditor(
    BuildContext context,
    BasketEstimateLine line,
  ) async {
    final controller = TextEditingController(
      text: line.actualPrice > 0 ? line.actualPrice.toStringAsFixed(2) : '',
    );
    var isChecked = line.isChecked;

    final result = await showDialog<(double?, bool)>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Text(line.itemName),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: controller,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Actual line total',
                      hintText: AppFormatters.currency(line.estimatedPrice),
                      prefixText: 'PHP ',
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: isChecked,
                    onChanged: (value) => setState(() => isChecked = value),
                    title: const Text('Mark as purchased'),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop((null, false)),
                  child: const Text('Clear'),
                ),
                FilledButton(
                  onPressed: () {
                    final actualPrice = double.tryParse(controller.text.trim());
                    Navigator.of(context).pop((actualPrice, isChecked));
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );

    controller.dispose();

    if (result == null) {
      return;
    }

    await ref
        .read(groceryRepositoryProvider)
        .updateGroceryListLine(
          listItemId: line.listItemId,
          actualPrice: result.$1,
          isChecked: result.$2,
        );
  }

  Future<void> _confirmDeleteList(BuildContext context, String listId) async {
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Delete grocery list?'),
            content: const Text(
              'This removes the list and all of its line items from local storage.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirmed) {
      return;
    }

    await ref.read(groceryRepositoryProvider).deleteGroceryList(listId);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      this.context,
    ).showSnackBar(const SnackBar(content: Text('Grocery list deleted.')));
  }
}
