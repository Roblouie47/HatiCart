import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/formatters/app_formatters.dart';
import '../../../core/widgets/ad_banner.dart';
import '../../../core/widgets/app_page_layout.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../../core/widgets/section_heading.dart';
import '../../auth/application/auth_providers.dart';
import '../../onboarding/application/onboarding_flow_provider.dart';
import '../../onboarding/presentation/widgets/onboarding_guide.dart';
import '../application/group_providers.dart';
import '../domain/group_models.dart';

class GroupsScreen extends ConsumerStatefulWidget {
  const GroupsScreen({super.key});

  @override
  ConsumerState<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends ConsumerState<GroupsScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  String? _selectedCategory;
  String? _handledCreatedGroupId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final groups = ref.watch(groupSummariesProvider);
    final authSession = ref.watch(authSessionProvider);
    final routerState = GoRouterState.of(context);
    final createdGroupId = routerState.uri.queryParameters['created'];
    final createdGroupName = routerState.uri.queryParameters['name'];
    final inviteAfterCreate = routerState.uri.queryParameters['invite'] == '1';

    _handleCreatedGroupNotice(
      context: context,
      createdGroupId: createdGroupId,
      createdGroupName: createdGroupName,
      inviteAfterCreate: inviteAfterCreate,
    );

    Future<void> openCreateGroup() async {
      final nextLocation = await ref
          .read(onboardingFlowProvider.notifier)
          .advanceForAction(OnboardingActionIds.tapCreateGroup);
      if (!context.mounted) {
        return;
      }
      if (nextLocation != null) {
        context.go(nextLocation);
      } else {
        context.push('/groups/create');
      }
    }

    return AppPageLayout(
      header: OnboardingTarget(
        targetId: OnboardingStepIds.groupsCreate,
        child: GradientHeader(
          title: 'Household',
          subtitle: 'Groups, expenses, and balances.',
          trailing: FilledButton.tonalIcon(
            onPressed: openCreateGroup,
            icon: const Icon(Icons.add),
            label: const Text('Create'),
          ),
        ),
      ),
      children: [
        authSession.when(
          data: (session) {
            if (!session.canUseOnlineSync) {
              return const SizedBox.shrink();
            }
            if (!session.isAuthenticated || session.profile == null) {
              return Card(
                margin: const EdgeInsets.only(bottom: 16),
                child: ListTile(
                  leading: const Icon(Icons.cloud_outlined),
                  title: const Text('Enable shared households'),
                  subtitle: const Text(
                    'Sign in to create online households and join with QR invites.',
                  ),
                  trailing: FilledButton.tonal(
                    onPressed: () => context.push('/auth?next=/groups'),
                    child: const Text('Sign in'),
                  ),
                ),
              );
            }

            return Card(
              margin: const EdgeInsets.only(bottom: 16),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const _MiniIcon(icon: Icons.cloud_done_outlined),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Online sharing is ready',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            session.profile!.email,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () => context.push('/groups/join'),
                      child: const Text('Join'),
                    ),
                  ],
                ),
              ),
            );
          },
          loading: () => const SizedBox.shrink(),
          error: (_, _) => const SizedBox.shrink(),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: (value) =>
                      setState(() => _query = value.trim().toLowerCase()),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: 'Search groups',
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.close),
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        label: const Text('All expenses'),
                        selected: _selectedCategory == null,
                        onSelected: (_) =>
                            setState(() => _selectedCategory = null),
                      ),
                      const SizedBox(width: 8),
                      for (final category in [
                        'Rent',
                        'Groceries',
                        'Utilities',
                        'Travel',
                        'Gas',
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: Text(category),
                            selected: _selectedCategory == category,
                            onSelected: (_) => setState(() {
                              _selectedCategory = _selectedCategory == category
                                  ? null
                                  : category;
                            }),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        if (_selectedCategory != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              'Showing $_selectedCategory expenses first.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        const SectionHeading(title: 'Your groups'),
        AsyncValueView(
          value: groups,
          data: (items) {
            final filtered = _query.isEmpty
                ? items
                : items
                      .where(
                        (group) =>
                            group.name.toLowerCase().contains(_query) ||
                            (group.description ?? '').toLowerCase().contains(
                              _query,
                            ),
                      )
                      .toList();

            if (items.isEmpty) {
              return EmptyStateCard(
                icon: Icons.groups_outlined,
                title: 'No groups yet',
                message:
                    'Create a group first. Then you can add expenses, reminders, and balances here.',
                actionLabel: 'Create group',
                onAction: openCreateGroup,
              );
            }

            if (filtered.isEmpty) {
              return const EmptyStateCard(
                icon: Icons.search_off_outlined,
                title: 'No matches',
                message: 'Try a different search.',
              );
            }

            return Column(
              children: [
                if (createdGroupId != null &&
                    createdGroupName?.trim().isNotEmpty == true &&
                    items.every((group) => group.id != createdGroupId))
                  _PendingGroupCard(name: createdGroupName!.trim()),
                for (final group in filtered)
                  _GroupCard(
                    group: group,
                    selectedCategory: _selectedCategory,
                    onDelete: () => _confirmDeleteGroup(group),
                  ),
              ],
            );
          },
        ),
        const AdBanner(),
      ],
    );
  }

  void _handleCreatedGroupNotice({
    required BuildContext context,
    required String? createdGroupId,
    required String? createdGroupName,
    required bool inviteAfterCreate,
  }) {
    if (createdGroupId == null || _handledCreatedGroupId == createdGroupId) {
      return;
    }
    _handledCreatedGroupId = createdGroupId;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final messenger = ScaffoldMessenger.of(context);
      messenger
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(
              createdGroupName?.trim().isNotEmpty == true
                  ? '$createdGroupName created.'
                  : 'Group created.',
            ),
            action: inviteAfterCreate
                ? SnackBarAction(
                    label: 'Invite',
                    onPressed: () =>
                        context.push('/groups/$createdGroupId/invite'),
                  )
                : null,
          ),
        );
    });
  }

  Future<void> _confirmDeleteGroup(GroupSummary group) async {
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text('Delete ${group.name}?'),
            content: const Text(
              'The group will be hidden, but local records stay saved.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirmed) {
      return;
    }

    await ref.read(expenseRepositoryProvider).archiveGroup(group.id);
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('${group.name} deleted.')));
  }
}

class _GroupCard extends ConsumerWidget {
  const _GroupCard({
    required this.group,
    required this.onDelete,
    required this.selectedCategory,
  });

  final GroupSummary group;
  final VoidCallback onDelete;
  final String? selectedCategory;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expenses = ref.watch(groupExpensesProvider(group.id));
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (group.isCloud)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Wrap(
                  spacing: 8,
                  children: [
                    _StatChip(label: 'Shared online'),
                    _StatChip(label: group.roleLabel),
                  ],
                ),
              ),
            Row(
              children: [
                const _MiniIcon(icon: Icons.groups_outlined),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(group.name, style: theme.textTheme.titleMedium),
                      if (group.description?.trim().isNotEmpty == true) ...[
                        const SizedBox(height: 4),
                        Text(
                          group.description!,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'edit') {
                      context.push('/groups/${group.id}/edit');
                    } else if (value == 'invite') {
                      context.push('/groups/${group.id}/invite');
                    } else if (value == 'year') {
                      context.push('/groups/${group.id}/footprint');
                    } else if (value == 'delete') {
                      onDelete();
                    }
                  },
                  itemBuilder: (context) => [
                    if (group.canManageGroup)
                      const PopupMenuItem<String>(
                        value: 'edit',
                        child: Text('Edit'),
                      ),
                    if (group.canManageInvites)
                      const PopupMenuItem<String>(
                        value: 'invite',
                        child: Text('Invite'),
                      ),
                    const PopupMenuItem<String>(
                      value: 'year',
                      child: Text('Yearly history'),
                    ),
                    if (group.canManageGroup)
                      const PopupMenuItem<String>(
                        value: 'delete',
                        child: Text('Delete'),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _StatChip(label: '${group.memberCount} members'),
                _StatChip(label: AppFormatters.currency(group.unsettledTotal)),
                _StatChip(label: '${group.recentExpenseCount} recent'),
              ],
            ),
            const SizedBox(height: 14),
            expenses.when(
              data: (items) {
                final budgetStatus = group.budget == null
                    ? null
                    : GroupBudgetStatus.fromExpenses(group.budget!, items);
                final visibleExpenses = selectedCategory == null
                    ? items
                    : items
                          .where(
                            (expense) => expense.category == selectedCategory,
                          )
                          .toList();

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (budgetStatus != null) ...[
                      _BudgetSummaryBox(status: budgetStatus),
                      const SizedBox(height: 12),
                    ],
                    if (visibleExpenses.isEmpty)
                      Text(
                        selectedCategory == null
                            ? 'No expenses yet'
                            : 'No ${selectedCategory!.toLowerCase()} expenses yet',
                        style: theme.textTheme.bodySmall,
                      )
                    else ...[
                      for (final expense in visibleExpenses.take(2))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const _MiniIcon(
                            icon: Icons.receipt_long_outlined,
                          ),
                          title: Text(expense.title),
                          subtitle: Text(
                            '${expense.category} | ${expense.payerName} paid ${AppFormatters.currency(expense.totalAmount)}',
                          ),
                          onTap: () => context.push(
                            '/groups/${group.id}/expense/${expense.id}',
                          ),
                        ),
                    ],
                  ],
                );
              },
              loading: () => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (group.hasBudget) ...[
                    _BudgetSummaryBox.loading(label: group.budget!.periodLabel),
                    const SizedBox(height: 12),
                  ],
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: LinearProgressIndicator(),
                  ),
                ],
              ),
              error: (error, _) =>
                  Text(error.toString(), style: theme.textTheme.bodySmall),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (group.canManageGroup)
                  OutlinedButton.icon(
                    onPressed: () => _showBudgetSheet(context, ref, group),
                    icon: const Icon(Icons.savings_outlined),
                    label: Text(group.hasBudget ? 'Edit budget' : 'Add budget'),
                  ),
                FilledButton.tonal(
                  onPressed: group.canEditSharedExpenses
                      ? () => context.push('/groups/${group.id}/expense/new')
                      : null,
                  child: Text(
                    group.canEditSharedExpenses ? 'Add expense' : 'Admins only',
                  ),
                ),
                OutlinedButton(
                  onPressed: () => context.push('/groups/${group.id}/balances'),
                  child: const Text('Balances'),
                ),
                OutlinedButton(
                  onPressed: () =>
                      context.push('/groups/${group.id}/reminders'),
                  child: const Text('Reminders'),
                ),
                OutlinedButton(
                  onPressed: () =>
                      context.push('/groups/${group.id}/footprint'),
                  child: const Text('Year'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showBudgetSheet(
    BuildContext context,
    WidgetRef ref,
    GroupSummary group,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _BudgetSheet(group: group),
    );
  }
}

class _MiniIcon extends StatelessWidget {
  const _MiniIcon({required this.icon});

  final IconData icon;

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
      child: Icon(icon, size: 18, color: theme.colorScheme.primary),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.label});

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

class _PendingGroupCard extends StatelessWidget {
  const _PendingGroupCard({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: const SizedBox(
          height: 22,
          width: 22,
          child: CircularProgressIndicator(strokeWidth: 2.2),
        ),
        title: Text(name),
        subtitle: const Text('Finishing setup...'),
      ),
    );
  }
}

class _BudgetSummaryBox extends StatelessWidget {
  const _BudgetSummaryBox({required this.status})
    : isLoading = false,
      loadingLabel = null;

  const _BudgetSummaryBox.loading({required String label})
    : status = null,
      isLoading = true,
      loadingLabel = label;

  final GroupBudgetStatus? status;
  final bool isLoading;
  final String? loadingLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final resolvedStatus = status;
    final progress = resolvedStatus?.progress ?? 0;
    final overBudget = resolvedStatus?.isOverBudget ?? false;
    final summaryLine = isLoading || resolvedStatus == null
        ? 'Checking current spend'
        : '${AppFormatters.currency(resolvedStatus.usedAmount)} / ${AppFormatters.currency(resolvedStatus.totalAmount)}';
    final detailLine = isLoading || resolvedStatus == null
        ? null
        : overBudget
        ? 'Over by ${AppFormatters.currency(resolvedStatus.usedAmount - resolvedStatus.totalAmount)}'
        : '${AppFormatters.currency(resolvedStatus.remainingAmount)} left this ${resolvedStatus.shortPeriodLabel.toLowerCase()}';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isLoading
                      ? (loadingLabel ?? 'Budget')
                      : resolvedStatus?.periodLabel ?? 'Budget',
                  style: theme.textTheme.titleSmall,
                ),
              ),
              Text(
                isLoading
                    ? 'Loading...'
                    : AppFormatters.percent(progress * 100),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: overBudget
                      ? theme.colorScheme.error
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(summaryLine, style: theme.textTheme.titleMedium),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: isLoading ? null : progress,
              minHeight: 8,
              color: overBudget
                  ? theme.colorScheme.error
                  : theme.colorScheme.primary,
              backgroundColor: theme.colorScheme.primaryContainer.withValues(
                alpha: 0.42,
              ),
            ),
          ),
          if (detailLine != null) ...[
            const SizedBox(height: 8),
            Text(
              detailLine,
              style: theme.textTheme.bodySmall?.copyWith(
                color: overBudget
                    ? theme.colorScheme.error
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BudgetSheet extends ConsumerStatefulWidget {
  const _BudgetSheet({required this.group});

  final GroupSummary group;

  @override
  ConsumerState<_BudgetSheet> createState() => _BudgetSheetState();
}

class _BudgetSheetState extends ConsumerState<_BudgetSheet> {
  late final TextEditingController _amountController;
  late String _period;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
      text: widget.group.budget?.amount.toStringAsFixed(2) ?? '',
    );
    _period = widget.group.budget?.period ?? 'month';
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 8, 20, viewInsets + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.group.hasBudget ? 'Edit budget' : 'Add budget',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(
            widget.group.name,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _amountController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Budget amount',
              prefixText: 'PHP ',
            ),
          ),
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'day', label: Text('Day')),
                ButtonSegment(value: 'week', label: Text('Week')),
                ButtonSegment(value: 'month', label: Text('Month')),
                ButtonSegment(value: 'year', label: Text('Year')),
              ],
              selected: {_period},
              onSelectionChanged: (selection) {
                setState(() => _period = selection.first);
              },
            ),
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                onPressed: _isSaving ? null : _save,
                child: Text(_isSaving ? 'Saving...' : 'Save budget'),
              ),
              if (widget.group.hasBudget)
                OutlinedButton(
                  onPressed: _isSaving ? null : _remove,
                  child: const Text('Remove'),
                ),
              TextButton(
                onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid budget amount.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      await ref
          .read(expenseRepositoryProvider)
          .saveGroupBudget(
            groupId: widget.group.id,
            amount: amount,
            period: _period,
          );
      ref.invalidate(groupSummariesProvider);
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Budget saved.')));
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _remove() async {
    setState(() => _isSaving = true);
    try {
      await ref
          .read(expenseRepositoryProvider)
          .clearGroupBudget(widget.group.id);
      ref.invalidate(groupSummariesProvider);
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Budget removed.')));
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }
}
