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

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final groups = ref.watch(groupSummariesProvider);

    return AppPageLayout(
      header: GradientHeader(
        title: 'Household',
        subtitle: 'Groups, expenses, and balances.',
        trailing: FilledButton.tonalIcon(
          onPressed: () => context.push('/groups/create'),
          icon: const Icon(Icons.add),
          label: const Text('Create'),
        ),
      ),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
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
          ),
        ),
        const SizedBox(height: 20),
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
                message: 'Create a group for rent, groceries, or shared bills.',
                actionLabel: 'Create group',
                onAction: () => context.push('/groups/create'),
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
                for (final group in filtered)
                  _GroupCard(
                    group: group,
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
  const _GroupCard({required this.group, required this.onDelete});

  final GroupSummary group;
  final VoidCallback onDelete;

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
                    } else if (value == 'delete') {
                      onDelete();
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem<String>(value: 'edit', child: Text('Edit')),
                    PopupMenuItem<String>(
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
                if (items.isEmpty) {
                  return Text(
                    'No expenses yet',
                    style: theme.textTheme.bodySmall,
                  );
                }

                return Column(
                  children: [
                    for (final expense in items.take(2))
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const _MiniIcon(
                          icon: Icons.receipt_long_outlined,
                        ),
                        title: Text(expense.title),
                        subtitle: Text(
                          '${expense.payerName} paid ${AppFormatters.currency(expense.totalAmount)}',
                        ),
                        onTap: () => context.push(
                          '/groups/${group.id}/expense/${expense.id}',
                        ),
                      ),
                  ],
                );
              },
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: LinearProgressIndicator(),
              ),
              error: (error, _) =>
                  Text(error.toString(), style: theme.textTheme.bodySmall),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonal(
                  onPressed: () =>
                      context.push('/groups/${group.id}/expense/new'),
                  child: const Text('Add expense'),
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
              ],
            ),
          ],
        ),
      ),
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
