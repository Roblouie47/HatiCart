import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/formatters/app_formatters.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/widgets/app_page_layout.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../../core/widgets/section_heading.dart';
import '../application/group_providers.dart';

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
            onPressed: () => _showCreateReminderDialog(context, ref),
            icon: const Icon(Icons.add_alert_outlined),
          ),
        ],
      ),
      body: AsyncValueView(
        value: reminders,
        data: (items) {
          if (items.isEmpty) {
            return AppPageLayout(
              topSafeArea: false,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              children: [
                EmptyStateCard(
                  icon: Icons.notifications_none_outlined,
                  title: 'No reminders yet',
                  message:
                      'Create a reminder for unpaid balances, rent due dates, or planned grocery runs.',
                  actionLabel: 'Create reminder',
                  onAction: () => _showCreateReminderDialog(context, ref),
                ),
              ],
            );
          }

          return AppPageLayout(
            topSafeArea: false,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
            header: GradientHeader(
              title: 'Scheduled reminders',
              subtitle:
                  'Keep balances, due dates, and shopping plans visible without spamming users.',
              trailing: FilledButton.tonalIcon(
                onPressed: () => _showCreateReminderDialog(context, ref),
                icon: const Icon(Icons.add_alert_outlined),
                label: const Text('New reminder'),
              ),
            ),
            children: [
              const SectionHeading(
                title: 'Upcoming reminders',
                subtitle:
                    'Only local reminders you create inside the app appear here.',
              ),
              for (final reminder in items)
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: CheckboxListTile(
                    value: reminder.isCompleted,
                    onChanged: (value) async {
                      final completed = value ?? false;
                      await ref
                          .read(expenseRepositoryProvider)
                          .toggleReminder(reminder.id, completed);
                      if (completed) {
                        await ref
                            .read(notificationServiceProvider)
                            .cancelReminder(reminder.id);
                      }
                    },
                    title: Text(reminder.title),
                    subtitle: Text(
                      '${AppFormatters.dateTime(reminder.dueAt)}${reminder.body == null || reminder.body!.isEmpty ? '' : '\n${reminder.body}'}${reminder.expenseTitle == null ? '' : '\nExpense: ${reminder.expenseTitle}'}',
                    ),
                    controlAffinity: ListTileControlAffinity.leading,
                    secondary: reminder.notificationsEnabled
                        ? const Icon(Icons.notifications_active_outlined)
                        : const Icon(Icons.notifications_off_outlined),
                  ),
                ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCreateReminderDialog(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Reminder'),
      ),
    );
  }

  Future<void> _showCreateReminderDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final titleController = TextEditingController();
    final bodyController = TextEditingController();
    DateTime dueAt = DateTime.now().add(const Duration(days: 1));
    var notificationsEnabled = true;

    final result = await showDialog<_ReminderDraft>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Create reminder'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: titleController,
                      decoration: const InputDecoration(labelText: 'Title'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: bodyController,
                      maxLines: 3,
                      decoration: const InputDecoration(labelText: 'Details'),
                    ),
                    const SizedBox(height: 12),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Due date'),
                      subtitle: Text(AppFormatters.dateTime(dueAt)),
                      trailing: IconButton(
                        onPressed: () async {
                          final pickedDate = await showDatePicker(
                            context: context,
                            initialDate: dueAt,
                            firstDate: DateTime.now().subtract(
                              const Duration(days: 30),
                            ),
                            lastDate: DateTime.now().add(
                              const Duration(days: 365),
                            ),
                          );
                          if (pickedDate == null || !context.mounted) {
                            return;
                          }
                          final pickedTime = await showTimePicker(
                            context: context,
                            initialTime: TimeOfDay.fromDateTime(dueAt),
                          );
                          if (pickedTime == null) {
                            return;
                          }
                          setState(() {
                            dueAt = DateTime(
                              pickedDate.year,
                              pickedDate.month,
                              pickedDate.day,
                              pickedTime.hour,
                              pickedTime.minute,
                            );
                          });
                        },
                        icon: const Icon(Icons.calendar_today_outlined),
                      ),
                    ),
                    SwitchListTile(
                      value: notificationsEnabled,
                      onChanged: (value) =>
                          setState(() => notificationsEnabled = value),
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Schedule local notification'),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    if (titleController.text.trim().isEmpty) {
                      return;
                    }
                    Navigator.of(context).pop(
                      _ReminderDraft(
                        title: titleController.text.trim(),
                        body: bodyController.text.trim(),
                        dueAt: dueAt,
                        notificationsEnabled: notificationsEnabled,
                      ),
                    );
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );

    titleController.dispose();
    bodyController.dispose();

    if (result == null) {
      return;
    }

    try {
      final reminderId = await ref
          .read(expenseRepositoryProvider)
          .createReminder(
            groupId: groupId,
            title: result.title,
            body: result.body,
            dueAt: result.dueAt,
            notificationsEnabled: result.notificationsEnabled,
          );
      if (result.notificationsEnabled) {
        await ref
            .read(notificationServiceProvider)
            .scheduleReminder(
              id: reminderId,
              title: result.title,
              body: result.body.isEmpty ? result.title : result.body,
              dueAt: result.dueAt,
            );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not create reminder: $error')),
        );
      }
    }
  }
}

class _ReminderDraft {
  const _ReminderDraft({
    required this.title,
    required this.body,
    required this.dueAt,
    required this.notificationsEnabled,
  });

  final String title;
  final String body;
  final DateTime dueAt;
  final bool notificationsEnabled;
}
