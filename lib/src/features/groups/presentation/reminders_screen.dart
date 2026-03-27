import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/formatters/app_formatters.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/widgets/app_page_layout.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../../core/widgets/section_heading.dart';
import '../application/group_providers.dart';
import '../domain/group_models.dart';

class RemindersScreen extends ConsumerWidget {
  const RemindersScreen({super.key, required this.groupId});

  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminders = ref.watch(groupRemindersProvider(groupId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reminders'),
        actions: [
          IconButton(
            onPressed: () => _openReminderForm(context, ref),
            icon: const Icon(Icons.add_alert_outlined),
          ),
        ],
      ),
      body: AsyncValueView(
        value: reminders,
        data: (items) {
          final visibleItems =
              items
                  .where(
                    (reminder) =>
                        !reminder.isCompleted ||
                        reminder.recurrenceRule != null,
                  )
                  .toList()
                ..sort((a, b) => a.dueAt.compareTo(b.dueAt));

          return AppPageLayout(
            topSafeArea: false,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
            header: GradientHeader(
              title: 'Scheduled reminders',
              subtitle: 'Keep due items and recurring cycles easy to track.',
              trailing: FilledButton.tonalIcon(
                onPressed: () => _openReminderForm(context, ref),
                icon: const Icon(Icons.add_alert_outlined),
                label: const Text('New reminder'),
              ),
            ),
            children: [
              const SectionHeading(
                title: 'Quick presets',
                subtitle: 'Use the most helpful reminder shortcuts.',
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.account_balance_wallet_outlined),
                    label: const Text('Unpaid balance'),
                    onPressed: () => _createBalanceReminder(context, ref),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.autorenew_outlined),
                    label: const Text('Monthly bill'),
                    onPressed: () => _openReminderForm(
                      context,
                      ref,
                      initialKind: 'recurring_bill',
                      initialRecurrenceRule: 'monthly',
                    ),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.shopping_basket_outlined),
                    label: const Text('Restock'),
                    onPressed: () => _openReminderForm(
                      context,
                      ref,
                      initialKind: 'restock',
                      initialRecurrenceRule: 'weekly',
                      initialTitle: 'Restock essentials',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const SectionHeading(title: 'Upcoming reminders'),
              if (visibleItems.isEmpty)
                EmptyStateCard(
                  icon: Icons.notifications_none_outlined,
                  title: 'No reminders yet',
                  message: 'Create one reminder to get started.',
                  actionLabel: 'Create reminder',
                  onAction: () => _openReminderForm(context, ref),
                )
              else
                ...visibleItems.map(
                  (reminder) => _ReminderCard(
                    reminder: reminder,
                    onTap: () => _openReminderForm(
                      context,
                      ref,
                      reminderId: reminder.id,
                    ),
                    onToggleNotifications: () =>
                        _toggleNotifications(context, ref, reminder),
                    onComplete: () => _completeReminder(context, ref, reminder),
                    onCreateFromTemplate: reminder.isRecurringBill
                        ? () => context.push(
                            '/groups/$groupId/expense/new?template=${reminder.id}',
                          )
                        : null,
                  ),
                ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openReminderForm(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Reminder'),
      ),
    );
  }

  Future<void> _openReminderForm(
    BuildContext context,
    WidgetRef ref, {
    String? reminderId,
    String? initialKind,
    String? initialRecurrenceRule,
    String? initialTitle,
  }) async {
    final path = reminderId == null
        ? '/groups/$groupId/reminders/new'
        : '/groups/$groupId/reminders/$reminderId';
    final query = <String, String>{
      ...?initialKind == null ? null : {'kind': initialKind},
      ...?initialRecurrenceRule == null
          ? null
          : {'recurrence': initialRecurrenceRule},
      ...?initialTitle == null || initialTitle.trim().isEmpty
          ? null
          : {'title': initialTitle},
    };
    final location = query.isEmpty
        ? path
        : Uri(path: path, queryParameters: query).toString();

    final result = await context.push<String>(location);
    ref.invalidate(groupRemindersProvider(groupId));
    if (result != null && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(result)));
    }
  }

  Future<void> _completeReminder(
    BuildContext context,
    WidgetRef ref,
    ReminderView reminder,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (reminder.recurrenceRule != null) {
        final advanced = await ref
            .read(expenseRepositoryProvider)
            .advanceRecurringReminder(reminder.id);
        if (advanced == null) {
          messenger.showSnackBar(
            const SnackBar(content: Text('Could not move to the next cycle.')),
          );
          return;
        }

        if (advanced.notificationsEnabled) {
          final scheduled = await ref
              .read(notificationServiceProvider)
              .scheduleReminder(
                id: advanced.id,
                title: advanced.title,
                body: advanced.body?.trim().isNotEmpty == true
                    ? advanced.body!.trim()
                    : advanced.title,
                dueAt: advanced.dueAt,
              );
          if (!scheduled) {
            await ref
                .read(expenseRepositoryProvider)
                .setReminderNotifications(advanced.id, false);
          }
        } else {
          await ref
              .read(notificationServiceProvider)
              .cancelReminder(advanced.id);
        }

        ref.invalidate(groupRemindersProvider(groupId));
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Next cycle set for ${AppFormatters.dateTime(advanced.dueAt)}.',
            ),
          ),
        );
        return;
      }

      await ref
          .read(expenseRepositoryProvider)
          .toggleReminder(reminder.id, true);
      await ref.read(notificationServiceProvider).cancelReminder(reminder.id);
      ref.invalidate(groupRemindersProvider(groupId));
      messenger.showSnackBar(
        const SnackBar(content: Text('Reminder marked done.')),
      );
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not update reminder: $error')),
      );
    }
  }

  Future<void> _toggleNotifications(
    BuildContext context,
    WidgetRef ref,
    ReminderView reminder,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (reminder.notificationsEnabled) {
        await ref
            .read(expenseRepositoryProvider)
            .setReminderNotifications(reminder.id, false);
        await ref.read(notificationServiceProvider).cancelReminder(reminder.id);
        ref.invalidate(groupRemindersProvider(groupId));
        messenger.showSnackBar(
          const SnackBar(content: Text('Reminder alerts turned off.')),
        );
        return;
      }

      if (!reminder.dueAt.isAfter(DateTime.now())) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Move the reminder to a future time first.'),
          ),
        );
        return;
      }

      final scheduled = await ref
          .read(notificationServiceProvider)
          .scheduleReminder(
            id: reminder.id,
            title: reminder.title,
            body: reminder.body?.trim().isNotEmpty == true
                ? reminder.body!.trim()
                : reminder.title,
            dueAt: reminder.dueAt,
          );
      if (!scheduled) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Notification permission is not available.'),
          ),
        );
        return;
      }

      await ref
          .read(expenseRepositoryProvider)
          .setReminderNotifications(reminder.id, true);
      ref.invalidate(groupRemindersProvider(groupId));
      messenger.showSnackBar(
        const SnackBar(content: Text('Reminder alerts turned on.')),
      );
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not update alerts: $error')),
      );
    }
  }

  Future<void> _createBalanceReminder(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final balances = await ref.read(groupBalancesProvider(groupId).future);
      if (balances.isEmpty) {
        messenger.showSnackBar(
          const SnackBar(content: Text('No unpaid balances to remind yet.')),
        );
        return;
      }

      final topBalance = balances.first;
      final dueAt = DateTime.now().add(const Duration(days: 2));
      final title = 'Follow up: ${topBalance.plainLanguageLabel}';
      final body = 'Amount: ${AppFormatters.currency(topBalance.amount)}';

      final reminderId = await ref
          .read(expenseRepositoryProvider)
          .createReminder(
            groupId: groupId,
            title: title,
            body: body,
            kind: 'balance',
            dueAt: dueAt,
            notificationsEnabled: true,
          );
      final scheduled = await ref
          .read(notificationServiceProvider)
          .scheduleReminder(
            id: reminderId,
            title: title,
            body: body,
            dueAt: dueAt,
          );
      if (!scheduled) {
        await ref
            .read(expenseRepositoryProvider)
            .setReminderNotifications(reminderId, false);
      }

      ref.invalidate(groupRemindersProvider(groupId));
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            scheduled
                ? 'Balance reminder saved.'
                : 'Reminder saved without notification.',
          ),
        ),
      );
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not create reminder: $error')),
      );
    }
  }
}

class _ReminderCard extends StatelessWidget {
  const _ReminderCard({
    required this.reminder,
    required this.onTap,
    required this.onToggleNotifications,
    required this.onComplete,
    required this.onCreateFromTemplate,
  });

  final ReminderView reminder;
  final VoidCallback onTap;
  final VoidCallback onToggleNotifications;
  final VoidCallback onComplete;
  final VoidCallback? onCreateFromTemplate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isPastDue = reminder.dueAt.isBefore(DateTime.now());

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    reminder.isRecurringBill
                        ? Icons.autorenew_outlined
                        : reminder.isRestockReminder
                        ? Icons.shopping_basket_outlined
                        : reminder.isBalanceReminder
                        ? Icons.account_balance_wallet_outlined
                        : Icons.notifications_none_outlined,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      reminder.title,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    onPressed: onToggleNotifications,
                    icon: Icon(
                      reminder.notificationsEnabled
                          ? Icons.notifications_active_outlined
                          : Icons.notifications_off_outlined,
                    ),
                    tooltip: reminder.notificationsEnabled
                        ? 'Turn alerts off'
                        : 'Turn alerts on',
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${AppFormatters.dateTime(reminder.dueAt)}${reminder.recurrenceRule == null ? '' : ' | ${reminder.recurrenceRule}'}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: isPastDue
                      ? theme.colorScheme.error
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
              if ((reminder.body ?? '').trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  reminder.body!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (reminder.amountHint != null ||
                  reminder.expenseTitle != null) ...[
                const SizedBox(height: 8),
                Text(
                  [
                    if (reminder.amountHint != null)
                      AppFormatters.currency(reminder.amountHint!),
                    if (reminder.expenseTitle != null) reminder.expenseTitle!,
                  ].join(' | '),
                  style: theme.textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonal(
                    onPressed: onComplete,
                    child: Text(
                      reminder.recurrenceRule == null ? 'Done' : 'Next cycle',
                    ),
                  ),
                  if (onCreateFromTemplate != null)
                    OutlinedButton(
                      onPressed: onCreateFromTemplate,
                      child: const Text('Use template'),
                    ),
                  OutlinedButton(onPressed: onTap, child: const Text('Edit')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
