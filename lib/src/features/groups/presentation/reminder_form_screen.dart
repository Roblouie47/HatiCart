import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/formatters/app_formatters.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/widgets/app_page_layout.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../../core/widgets/section_heading.dart';
import '../application/group_providers.dart';
import '../domain/group_models.dart';

class ReminderFormScreen extends ConsumerStatefulWidget {
  const ReminderFormScreen({
    super.key,
    required this.groupId,
    this.reminderId,
    this.initialKind,
    this.initialRecurrenceRule,
    this.initialTitle,
    this.initialCategory,
    this.initialAmount,
  });

  final String groupId;
  final String? reminderId;
  final String? initialKind;
  final String? initialRecurrenceRule;
  final String? initialTitle;
  final String? initialCategory;
  final double? initialAmount;

  bool get isEditing => reminderId != null;

  @override
  ConsumerState<ReminderFormScreen> createState() => _ReminderFormScreenState();
}

class _ReminderFormScreenState extends ConsumerState<ReminderFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  final _amountController = TextEditingController();

  bool _prefilled = false;
  bool _isSaving = false;
  String _kind = 'manual';
  String? _recurrenceRule;
  String _category = AppConstants.expenseCategories.first;
  String _splitType = AppConstants.splitTypes.first;
  String? _payerMemberId;
  DateTime _dueAt = DateTime.now().add(const Duration(days: 1));
  bool _notificationsEnabled = true;
  bool _isCompleted = false;

  @override
  void initState() {
    super.initState();
    _kind = widget.initialKind ?? 'manual';
    _recurrenceRule = widget.initialRecurrenceRule;
    _titleController.text = widget.initialTitle ?? '';
    if (AppConstants.expenseCategories.contains(widget.initialCategory)) {
      _category = widget.initialCategory!;
    }
    if (widget.initialAmount != null && widget.initialAmount! > 0) {
      _amountController.text = widget.initialAmount!.toStringAsFixed(2);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final editor = ref.watch(groupEditorProvider(widget.groupId));
    final members = ref.watch(groupMembersProvider(widget.groupId));
    final reminder = widget.reminderId == null
        ? const AsyncData<ReminderView?>(null)
        : ref.watch(reminderTemplateProvider(widget.reminderId!));

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Edit reminder' : 'New reminder'),
        actions: [
          if (widget.isEditing)
            IconButton(
              onPressed: _isSaving ? null : _deleteReminder,
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: AsyncValueView(
        value: editor,
        data: (editorState) {
          if (editorState != null && !editorState.canEditSharedExpenses) {
            return const AppPageLayout(
              topSafeArea: false,
              padding: EdgeInsets.fromLTRB(20, 12, 20, 32),
              children: [
                EmptyStateCard(
                  icon: Icons.lock_outline,
                  title: 'Only admins can manage reminders',
                  message:
                      'Reminder editing is disabled for members in this household.',
                ),
              ],
            );
          }

          return AsyncValueView(
            value: members,
            data: (memberItems) {
              return AsyncValueView(
                value: reminder,
                data: (reminderValue) {
                  if (widget.isEditing && reminderValue == null) {
                    return const AppPageLayout(
                      topSafeArea: false,
                      padding: EdgeInsets.fromLTRB(20, 12, 20, 32),
                      children: [
                        EmptyStateCard(
                          icon: Icons.notifications_off_outlined,
                          title: 'Reminder not found',
                          message:
                              'This reminder may have been removed already.',
                        ),
                      ],
                    );
                  }

                  _prefill(reminderValue, memberItems);
                  return _buildForm(context, memberItems);
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildForm(BuildContext context, List<GroupMemberOption> members) {
    final isRecurring = _kind == 'recurring_bill' || _kind == 'restock';

    return AppPageLayout(
      topSafeArea: false,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      header: GradientHeader(
        title: widget.isEditing ? 'Update reminder' : 'Create reminder',
        subtitle: 'Keep reminder details short and clear.',
      ),
      children: [
        Form(
          key: _formKey,
          child: Column(
            children: [
              const SectionHeading(
                title: 'Reminder details',
                subtitle: 'Choose the type, due date, and alert state.',
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: _kind,
                        decoration: const InputDecoration(labelText: 'Type'),
                        items: const [
                          DropdownMenuItem(
                            value: 'manual',
                            child: Text('Manual'),
                          ),
                          DropdownMenuItem(
                            value: 'balance',
                            child: Text('Balance'),
                          ),
                          DropdownMenuItem(
                            value: 'recurring_bill',
                            child: Text('Recurring bill'),
                          ),
                          DropdownMenuItem(
                            value: 'restock',
                            child: Text('Restock'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value == null) {
                            return;
                          }
                          setState(() {
                            _kind = value;
                            if (_kind == 'manual' || _kind == 'balance') {
                              _recurrenceRule = null;
                            } else {
                              _recurrenceRule ??= 'monthly';
                            }
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _titleController,
                        decoration: const InputDecoration(labelText: 'Title'),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Reminder title is required'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _bodyController,
                        maxLines: 3,
                        decoration: const InputDecoration(labelText: 'Details'),
                      ),
                      const SizedBox(height: 12),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Due date'),
                        subtitle: Text(AppFormatters.dateTime(_dueAt)),
                        trailing: IconButton(
                          onPressed: _pickDateTime,
                          icon: const Icon(Icons.calendar_today_outlined),
                        ),
                      ),
                      SwitchListTile(
                        value: _notificationsEnabled,
                        onChanged: (value) =>
                            setState(() => _notificationsEnabled = value),
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Alert me'),
                      ),
                    ],
                  ),
                ),
              ),
              if (isRecurring) ...[
                const SizedBox(height: 24),
                const SectionHeading(
                  title: 'Repeat',
                  subtitle: 'Keep the next cycle accurate.',
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SegmentedButton<String>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                              value: 'weekly',
                              label: Text('Weekly'),
                            ),
                            ButtonSegment(
                              value: 'monthly',
                              label: Text('Monthly'),
                            ),
                          ],
                          selected: {_recurrenceRule ?? 'monthly'},
                          onSelectionChanged: (selection) {
                            setState(() => _recurrenceRule = selection.first);
                          },
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Next alert: ${AppFormatters.dateTime(_dueAt)}',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (_kind == 'recurring_bill') ...[
                const SizedBox(height: 24),
                const SectionHeading(
                  title: 'Bill defaults',
                  subtitle:
                      'Useful when this reminder becomes an expense later.',
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        DropdownButtonFormField<String>(
                          initialValue: _category,
                          decoration: const InputDecoration(
                            labelText: 'Category',
                          ),
                          items: [
                            for (final value in AppConstants.expenseCategories)
                              DropdownMenuItem<String>(
                                value: value,
                                child: Text(value),
                              ),
                          ],
                          onChanged: (value) {
                            setState(() => _category = value ?? _category);
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _amountController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Amount hint',
                            prefixText: 'PHP ',
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return null;
                            }
                            final parsed = double.tryParse(value.trim());
                            if (parsed == null || parsed <= 0) {
                              return 'Enter a valid amount';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: _payerMemberId,
                          decoration: const InputDecoration(
                            labelText: 'Default payer',
                          ),
                          items: [
                            for (final member in members)
                              DropdownMenuItem<String>(
                                value: member.id,
                                child: Text(member.name),
                              ),
                          ],
                          onChanged: (value) {
                            setState(() => _payerMemberId = value);
                          },
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: _splitType,
                          decoration: const InputDecoration(
                            labelText: 'Split style',
                          ),
                          items: [
                            for (final value in AppConstants.splitTypes)
                              DropdownMenuItem<String>(
                                value: value,
                                child: Text(value),
                              ),
                          ],
                          onChanged: (value) {
                            setState(() => _splitType = value ?? _splitType);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: _isSaving ? null : _saveReminder,
                      child: Text(
                        _isSaving
                            ? 'Saving...'
                            : widget.isEditing
                            ? 'Save changes'
                            : 'Save reminder',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _prefill(ReminderView? reminder, List<GroupMemberOption> members) {
    if (_prefilled || reminder == null) {
      return;
    }

    _titleController.text = reminder.title;
    _bodyController.text = reminder.body ?? '';
    if (reminder.amountHint != null && reminder.amountHint! > 0) {
      _amountController.text = reminder.amountHint!.toStringAsFixed(2);
    }
    _kind = reminder.kind;
    _recurrenceRule = reminder.recurrenceRule;
    _category = reminder.categoryHint ?? _category;
    _splitType = reminder.splitTypeHint ?? _splitType;
    _dueAt = reminder.dueAt;
    _notificationsEnabled = reminder.notificationsEnabled;
    _isCompleted = reminder.isCompleted;
    if (reminder.payerMemberId != null &&
        members.any((member) => member.id == reminder.payerMemberId)) {
      _payerMemberId = reminder.payerMemberId;
    }
    _prefilled = true;
  }

  Future<void> _pickDateTime() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _dueAt,
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (pickedDate == null || !mounted) {
      return;
    }

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_dueAt),
    );
    if (pickedTime == null) {
      return;
    }

    setState(() {
      _dueAt = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime.hour,
        pickedTime.minute,
      );
    });
  }

  Future<void> _saveReminder() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    if (!_dueAt.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose a future date and time.')),
      );
      return;
    }
    if ((_kind == 'recurring_bill' || _kind == 'restock') &&
        _recurrenceRule == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Choose a repeat cycle.')));
      return;
    }

    setState(() => _isSaving = true);
    try {
      final repository = ref.read(expenseRepositoryProvider);
      final notificationService = ref.read(notificationServiceProvider);
      final amountHint = double.tryParse(_amountController.text.trim());
      final body = _bodyController.text.trim();
      String reminderId = widget.reminderId ?? '';

      if (widget.isEditing) {
        await repository.updateReminder(
          reminderId: widget.reminderId!,
          title: _titleController.text,
          body: body,
          kind: _kind,
          recurrenceRule: _recurrenceRule,
          categoryHint: _kind == 'recurring_bill' ? _category : null,
          amountHint: _kind == 'recurring_bill' ? amountHint : null,
          payerMemberId: _kind == 'recurring_bill' ? _payerMemberId : null,
          splitTypeHint: _kind == 'recurring_bill' ? _splitType : null,
          dueAt: _dueAt,
          notificationsEnabled: _notificationsEnabled,
          isCompleted: _isCompleted,
        );
        reminderId = widget.reminderId!;
      } else {
        reminderId = await repository.createReminder(
          groupId: widget.groupId,
          title: _titleController.text,
          body: body,
          kind: _kind,
          recurrenceRule: _recurrenceRule,
          categoryHint: _kind == 'recurring_bill' ? _category : null,
          amountHint: _kind == 'recurring_bill' ? amountHint : null,
          payerMemberId: _kind == 'recurring_bill' ? _payerMemberId : null,
          splitTypeHint: _kind == 'recurring_bill' ? _splitType : null,
          dueAt: _dueAt,
          notificationsEnabled: _notificationsEnabled,
        );
      }

      var message = widget.isEditing ? 'Reminder updated.' : 'Reminder saved.';
      if (_notificationsEnabled) {
        final scheduled = await notificationService.scheduleReminder(
          id: reminderId,
          title: _titleController.text.trim(),
          body: body.isEmpty ? _titleController.text.trim() : body,
          dueAt: _dueAt,
        );
        if (!scheduled) {
          await repository.setReminderNotifications(reminderId, false);
          message = '$message Notification not scheduled.';
        }
      } else {
        await notificationService.cancelReminder(reminderId);
      }

      ref.invalidate(groupRemindersProvider(widget.groupId));
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(message);
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save reminder: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _deleteReminder() async {
    if (widget.reminderId == null) {
      return;
    }

    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Delete reminder?'),
            content: const Text('This removes the reminder and its alert.'),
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

    setState(() => _isSaving = true);
    try {
      await ref
          .read(expenseRepositoryProvider)
          .deleteReminder(widget.reminderId!);
      await ref
          .read(notificationServiceProvider)
          .cancelReminder(widget.reminderId!);
      ref.invalidate(groupRemindersProvider(widget.groupId));
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop('Reminder deleted.');
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not delete reminder: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }
}
