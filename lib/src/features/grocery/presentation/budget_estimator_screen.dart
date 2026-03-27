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
import '../../../core/widgets/receipt_summary_sheet.dart';
import '../../../core/widgets/responsive_wrap_grid.dart';
import '../../../core/widgets/section_heading.dart';
import '../../groups/application/group_providers.dart';
import '../../groups/domain/group_models.dart';
import '../application/grocery_providers.dart';
import '../domain/grocery_models.dart';
import 'widgets/grocery_session_split_sheet.dart';

class BudgetEstimatorScreen extends ConsumerStatefulWidget {
  const BudgetEstimatorScreen({super.key, this.initialListId});

  final String? initialListId;

  @override
  ConsumerState<BudgetEstimatorScreen> createState() =>
      _BudgetEstimatorScreenState();
}

class _BudgetEstimatorScreenState extends ConsumerState<BudgetEstimatorScreen> {
  String? _selectedListId;
  bool _isSplitting = false;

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
              tooltip: 'Buy again',
              onPressed: () => _buyAgain(_selectedListId!),
              icon: const Icon(Icons.refresh_outlined),
            ),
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
                  title: 'No lists yet',
                  message: 'Create a list first to estimate totals.',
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

          final selectedList = items.firstWhere(
            (list) => list.id == _selectedListId,
          );
          final estimate = ref.watch(
            groceryBudgetEstimateProvider(_selectedListId!),
          );
          final storeComparison = ref.watch(
            groceryBasketStoreComparisonProvider(_selectedListId!),
          );
          final memberOptions = selectedList.householdId == null
              ? null
              : ref.watch(groupMembersProvider(selectedList.householdId!));
          final fairnessSuggestion = selectedList.householdId == null
              ? null
              : ref.watch(
                  groupFairnessSuggestionProvider(selectedList.householdId!),
                );

          return AppPageLayout(
            topSafeArea: false,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            header: const GradientHeader(
              title: 'Planned vs actual',
              subtitle:
                  'Estimate your basket, compare store totals, and split the final grocery run when it is done.',
            ),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedListId,
                    decoration: InputDecoration(
                      labelText: 'Select list',
                      helperText:
                          selectedList.householdName?.trim().isNotEmpty == true
                          ? 'Shared in ${selectedList.householdName}'
                          : 'Pick a saved basket to estimate and compare.',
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
                  final comparison = storeComparison.asData?.value;
                  final runnerUp = comparison?.stores.firstWhereOrNull(
                    (store) => !store.isBestValue && store.gapFromBest != null,
                  );

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ResponsiveWrapGrid(
                        children: [
                          MetricCard(
                            label: 'Planned',
                            value: AppFormatters.currency(basket.plannedTotal),
                            icon: Icons.shopping_cart_checkout_outlined,
                          ),
                          MetricCard(
                            label: 'Actual',
                            value: AppFormatters.currency(basket.actualTotal),
                            icon: Icons.receipt_long_outlined,
                            caption: basket.actualLineCount == 0
                                ? 'No actual lines yet'
                                : '${basket.actualLineCount} lines updated',
                          ),
                          MetricCard(
                            label: 'Variance',
                            value: AppFormatters.currency(basket.variance),
                            icon: Icons.compare_arrows_outlined,
                            caption: basket.variance > 0.009
                                ? 'Actual is higher'
                                : 'On budget or lower',
                          ),
                          MetricCard(
                            label: 'Best basket',
                            value: comparison?.bestStoreName ?? 'No winner yet',
                            icon: Icons.storefront_outlined,
                            caption: comparison?.bestStoreTotal == null
                                ? 'Track more store prices'
                                : runnerUp?.gapFromBest != null
                                ? 'Save ${AppFormatters.currency(runnerUp!.gapFromBest!)}'
                                : AppFormatters.currency(
                                    comparison!.bestStoreTotal!,
                                  ),
                          ),
                        ],
                      ),
                      if (selectedList.householdId != null) ...[
                        const SizedBox(height: 24),
                        const SectionHeading(
                          title: 'Shared grocery session',
                          subtitle:
                              'Turn the final grocery run into one fair household split.',
                        ),
                        _SharedSessionCard(
                          basket: basket,
                          membersValue: memberOptions,
                          suggestionValue: fairnessSuggestion,
                          isSaving: _isSplitting,
                          onSplit: (members, suggestion) =>
                              _splitSharedGroceryRun(
                                list: selectedList,
                                basket: basket,
                                members: members,
                                suggestion: suggestion,
                              ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      const SectionHeading(
                        title: 'Compare this basket',
                        subtitle:
                            'See which store covers the full trip, where prices are missing, and how much you can save.',
                      ),
                      AsyncValueView(
                        value: storeComparison,
                        data: (comparison) {
                          if (comparison.stores.isEmpty) {
                            return Column(
                              children: [
                                const EmptyStateCard(
                                  icon: Icons.store_outlined,
                                  title: 'No basket totals yet',
                                  message:
                                      'Track more prices across stores to compare this full basket.',
                                ),
                                const SizedBox(height: 12),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: OutlinedButton.icon(
                                    onPressed: () =>
                                        context.push('/grocery/ph-search'),
                                    icon: const Icon(
                                      Icons.travel_explore_outlined,
                                    ),
                                    label: const Text('Search PH ranges'),
                                  ),
                                ),
                              ],
                            );
                          }

                          final bestStore = comparison.stores.firstWhereOrNull(
                            (store) => store.isBestValue,
                          );

                          return Column(
                            children: [
                              if (bestStore != null)
                                Card(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  child: ListTile(
                                    contentPadding: const EdgeInsets.all(18),
                                    leading: Icon(
                                      Icons.emoji_events_outlined,
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.primary,
                                    ),
                                    title: Text(
                                      '${bestStore.storeName} is cheapest',
                                    ),
                                    subtitle: Text(
                                      runnerUp?.gapFromBest != null
                                          ? 'Saves ${AppFormatters.currency(runnerUp!.gapFromBest!)} versus the next comparable store.'
                                          : bestStore.hasFullCoverage
                                          ? 'Covers all ${bestStore.totalItems} items in this basket.'
                                          : 'Best coverage so far: ${bestStore.coveredItems}/${bestStore.totalItems} items priced.',
                                    ),
                                    trailing: Text(
                                      AppFormatters.currency(
                                        bestStore.estimatedTotal,
                                      ),
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleMedium,
                                    ),
                                  ),
                                ),
                              for (final store in comparison.stores)
                                _StoreEstimateCard(store: store),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 24),
                      const SectionHeading(
                        title: 'Line items',
                        subtitle:
                            'Tap a line to mark it purchased or record the final amount from the receipt.',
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

  Future<void> _splitSharedGroceryRun({
    required GroceryListOverview list,
    required BasketEstimate basket,
    required List<GroupMemberOption> members,
    required PaymentFairnessSuggestion? suggestion,
  }) async {
    if (basket.actualTotal <= 0.009) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add actual grocery prices first before splitting.'),
        ),
      );
      return;
    }
    if (list.householdId == null || members.isEmpty) {
      return;
    }

    final draft = await showGrocerySessionSplitSheet(
      context: context,
      listTitle: basket.title,
      householdName: list.householdName ?? 'Household',
      actualTotal: basket.actualTotal,
      members: members,
      suggestion: suggestion,
    );
    if (draft == null) {
      return;
    }

    setState(() => _isSplitting = true);
    try {
      final payer = members.firstWhere(
        (member) => member.id == draft.payerMemberId,
      );
      final shares = {for (final member in members) member.id: 1.0};

      await ref
          .read(expenseRepositoryProvider)
          .addExpense(
            groupId: list.householdId!,
            title: '${basket.title} grocery run',
            category: 'Groceries',
            payerMemberId: draft.payerMemberId,
            totalAmount: basket.actualTotal,
            splitType: 'equal',
            expenseDate: draft.expenseDate,
            notes: draft.notes ?? 'Final grocery session from ${basket.title}.',
            memberShares: shares,
          );

      if (!mounted) {
        return;
      }

      final equalShares = _normalizeEqualShares(
        memberIds: members.map((member) => member.id).toList(),
        totalAmount: basket.actualTotal,
      );

      await showReceiptSummarySheet(
        context: context,
        title: 'Grocery split saved',
        subtitle: basket.title,
        totalLabel: 'Final grocery total',
        totalValue: AppFormatters.currency(basket.actualTotal),
        lines: [
          ReceiptSummaryLine(label: 'Paid by', value: payer.name),
          ReceiptSummaryLine(
            label: 'Household',
            value: list.householdName ?? 'Shared household',
          ),
          ReceiptSummaryLine(
            label: 'Split',
            value: 'Equal across ${members.length}',
          ),
          for (final member in members)
            if (member.id != draft.payerMemberId)
              ReceiptSummaryLine(
                label: '${member.name} owes',
                value: AppFormatters.currency(equalShares[member.id] ?? 0),
              ),
        ],
        helperText:
            suggestion != null &&
                suggestion.recommendedMemberId == draft.payerMemberId
            ? 'Used the fair pay-next suggestion.'
            : 'Balances updated for this household.',
        shareText: _buildShareText(
          basket: basket,
          householdName: list.householdName ?? 'Household',
          payerName: payer.name,
          payerMemberId: draft.payerMemberId,
          members: members,
          shares: equalShares,
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not split this grocery run: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSplitting = false);
      }
    }
  }

  Map<String, double> _normalizeEqualShares({
    required List<String> memberIds,
    required double totalAmount,
  }) {
    if (memberIds.isEmpty) {
      return const {};
    }

    final shares = <String, double>{};
    final baseAmount = _round(totalAmount / memberIds.length);
    var running = 0.0;

    for (var index = 0; index < memberIds.length; index++) {
      final memberId = memberIds[index];
      if (index == memberIds.length - 1) {
        shares[memberId] = _round(totalAmount - running);
      } else {
        shares[memberId] = baseAmount;
        running += baseAmount;
      }
    }

    return shares;
  }

  String _buildShareText({
    required BasketEstimate basket,
    required String householdName,
    required String payerName,
    required String payerMemberId,
    required List<GroupMemberOption> members,
    required Map<String, double> shares,
  }) {
    final lines = [
      'HatiCart grocery split',
      basket.title,
      householdName,
      'Final total: ${AppFormatters.currency(basket.actualTotal)}',
      'Paid by: $payerName',
      'Equal split across ${members.length}',
      for (final member in members)
        if (member.id != payerMemberId)
          '${member.name} owes ${AppFormatters.currency(shares[member.id] ?? 0)}',
    ];
    return lines.join('\n');
  }

  Future<void> _buyAgain(String listId) async {
    final newListId = await ref
        .read(groceryRepositoryProvider)
        .cloneGroceryList(listId);
    if (!mounted) {
      return;
    }

    setState(() => _selectedListId = newListId);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Copied into a new grocery list.')),
    );
  }

  Future<void> _confirmDeleteList(BuildContext context, String listId) async {
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Delete grocery list?'),
            content: const Text(
              'This removes the list and all of its line items.',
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

  double _round(double value) => (value * 100).round() / 100;
}

class _SharedSessionCard extends StatelessWidget {
  const _SharedSessionCard({
    required this.basket,
    required this.membersValue,
    required this.suggestionValue,
    required this.isSaving,
    required this.onSplit,
  });

  final BasketEstimate basket;
  final AsyncValue<List<GroupMemberOption>>? membersValue;
  final AsyncValue<PaymentFairnessSuggestion?>? suggestionValue;
  final bool isSaving;
  final Future<void> Function(
    List<GroupMemberOption> members,
    PaymentFairnessSuggestion? suggestion,
  )
  onSplit;

  @override
  Widget build(BuildContext context) {
    final resolvedMembersValue = membersValue;
    final resolvedSuggestionValue = suggestionValue;

    if (resolvedMembersValue == null || resolvedSuggestionValue == null) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);

    if (resolvedMembersValue.isLoading || resolvedSuggestionValue.isLoading) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Checking household members...',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
            ],
          ),
        ),
      );
    }

    if (resolvedMembersValue.hasError) {
      return EmptyStateCard(
        icon: Icons.group_off_outlined,
        title: 'Could not load household members',
        message: resolvedMembersValue.error.toString(),
      );
    }
    if (resolvedSuggestionValue.hasError) {
      return EmptyStateCard(
        icon: Icons.balance_outlined,
        title: 'Could not load fair pay suggestion',
        message: resolvedSuggestionValue.error.toString(),
      );
    }

    final members = resolvedMembersValue.requireValue;
    final suggestion = resolvedSuggestionValue.requireValue;
    if (members.isEmpty) {
      return const EmptyStateCard(
        icon: Icons.group_outlined,
        title: 'No members found',
        message: 'Add household members before splitting this grocery run.',
      );
    }

    final equalShare = basket.actualTotal <= 0.009
        ? 0.0
        : basket.actualTotal / members.length;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        suggestion?.headline ?? 'Split this final grocery run',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        suggestion?.reason ??
                            'Use the actual receipt total to create one clean shared expense.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton(
                  onPressed: basket.hasActualTotals && !isSaving
                      ? () => onSplit(members, suggestion)
                      : null,
                  child: Text(isSaving ? 'Saving...' : 'Split final total'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _InfoPill(
                  label: 'Final ${AppFormatters.currency(basket.actualTotal)}',
                ),
                _InfoPill(label: 'Equal ${AppFormatters.currency(equalShare)}'),
                _InfoPill(
                  label:
                      '${basket.actualLineCount}/${basket.lines.length} lines updated',
                ),
              ],
            ),
            if (!basket.hasActualTotals) ...[
              const SizedBox(height: 12),
              Text(
                'Add actual prices to at least one line first. HatiCart uses those final values for the shared split.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StoreEstimateCard extends StatelessWidget {
  const _StoreEstimateCard({required this.store});

  final StoreBasketEstimate store;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  store.isBestValue
                      ? Icons.emoji_events_outlined
                      : Icons.storefront_outlined,
                  color: store.isBestValue
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    store.storeName,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                Text(
                  AppFormatters.currency(store.estimatedTotal),
                  style: theme.textTheme.titleMedium,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              store.hasFullCoverage
                  ? 'Covers all ${store.totalItems} items'
                  : '${store.coveredItems}/${store.totalItems} items priced',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (store.hasComparableGap) ...[
              const SizedBox(height: 6),
              Text(
                'Higher by ${AppFormatters.currency(store.gapFromBest!)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (store.missingItemLabels.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final label in store.missingItemLabels.take(4))
                    ActionChip(
                      label: Text(label),
                      onPressed: () => context.push(
                        '/grocery/ph-search?q=${Uri.encodeQueryComponent(label)}',
                      ),
                    ),
                  if (store.missingItemLabels.length > 4)
                    _InfoPill(
                      label: '+${store.missingItemLabels.length - 4} more',
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.label});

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
