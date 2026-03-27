import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/formatters/app_formatters.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/utils/reminder_schedule.dart';
import '../../../core/widgets/app_page_layout.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../../core/widgets/receipt_summary_sheet.dart';
import '../../../core/widgets/section_heading.dart';
import '../application/group_providers.dart';
import '../domain/group_models.dart';
import '../../onboarding/application/onboarding_flow_provider.dart';
import '../../onboarding/presentation/widgets/onboarding_guide.dart';

class AddExpenseScreen extends ConsumerStatefulWidget {
  const AddExpenseScreen({
    super.key,
    required this.groupId,
    this.templateReminderId,
    this.initialTitle,
    this.initialCategory,
    this.initialAmount,
    this.initialNotes,
    this.initialRepeatExpense = false,
    this.initialRecurrenceRule,
  });

  final String groupId;
  final String? templateReminderId;
  final String? initialTitle;
  final String? initialCategory;
  final double? initialAmount;
  final String? initialNotes;
  final bool initialRepeatExpense;
  final String? initialRecurrenceRule;

  @override
  ConsumerState<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends ConsumerState<AddExpenseScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _totalController = TextEditingController();
  final _notesController = TextEditingController();
  final Map<String, TextEditingController> _splitControllers = {};

  String _category = AppConstants.expenseCategories.first;
  String _splitType = AppConstants.splitTypes.first;
  String? _payerMemberId;
  DateTime _expenseDate = DateTime.now();
  bool _isSaving = false;
  bool _repeatExpense = false;
  bool _templateApplied = false;
  String _recurrenceRule = 'monthly';

  @override
  void initState() {
    super.initState();
    if ((widget.initialTitle ?? '').trim().isNotEmpty) {
      _titleController.text = widget.initialTitle!.trim();
    }
    if ((widget.initialNotes ?? '').trim().isNotEmpty) {
      _notesController.text = widget.initialNotes!.trim();
    }
    if (widget.initialAmount != null && widget.initialAmount! > 0) {
      _totalController.text = widget.initialAmount!.toStringAsFixed(2);
    }
    if (AppConstants.expenseCategories.contains(widget.initialCategory)) {
      _category = widget.initialCategory!;
    }
    _repeatExpense = widget.initialRepeatExpense;
    if (widget.initialRecurrenceRule != null &&
        AppConstants.recurringFrequencies.contains(
          widget.initialRecurrenceRule,
        )) {
      _recurrenceRule = widget.initialRecurrenceRule!;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _totalController.dispose();
    _notesController.dispose();
    for (final controller in _splitControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final members = ref.watch(groupMembersProvider(widget.groupId));
    final editor = ref.watch(groupEditorProvider(widget.groupId));
    final template = widget.templateReminderId == null
        ? const AsyncData<ReminderView?>(null)
        : ref.watch(reminderTemplateProvider(widget.templateReminderId!));

    return OnboardingRouteFrame(
      location: '/groups/${widget.groupId}/expense/new',
      bottomPadding: 24,
      child: Scaffold(
        appBar: AppBar(title: const Text('Add shared expense')),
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
                    title: 'Only admins can add expenses',
                    message:
                        'Expense editing is disabled for members in this household.',
                  ),
                ],
              );
            }

            return AsyncValueView(
              value: members,
              data: (items) {
                if (items.isEmpty) {
                  return const AppPageLayout(
                    topSafeArea: false,
                    padding: EdgeInsets.fromLTRB(20, 12, 20, 32),
                    children: [
                      EmptyStateCard(
                        icon: Icons.people_alt_outlined,
                        title: 'No members in this group',
                        message:
                            'Add members before recording shared expenses.',
                      ),
                    ],
                  );
                }

                _ensureControllers(items);
                return AsyncValueView(
                  value: template,
                  data: (value) {
                    _applyTemplate(value, items);
                    _payerMemberId ??= items.first.id;
                    return _buildForm(context, items, value);
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildForm(
    BuildContext context,
    List<GroupMemberOption> members,
    ReminderView? template,
  ) {
    final totalAmount = double.tryParse(_totalController.text) ?? 0;
    final equalShare = members.isEmpty ? 0.0 : totalAmount / members.length;

    return AppPageLayout(
      topSafeArea: false,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      header: GradientHeader(
        title: template == null
            ? 'Capture a shared expense'
            : 'Add a recurring expense',
        subtitle: template == null
            ? 'Record the payer, split logic, and amount so balances stay clear.'
            : 'This reminder has already filled the basics. Review and save the next cycle.',
      ),
      children: [
        if (template != null) ...[
          Card(
            child: ListTile(
              leading: const Icon(Icons.autorenew_outlined),
              title: Text(template.title),
              subtitle: Text(
                template.recurrenceRule == null
                    ? 'Recurring template'
                    : 'Repeats ${template.recurrenceRule}',
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
        Form(
          key: _formKey,
          child: Column(
            children: [
              const SectionHeading(
                title: 'Expense details',
                subtitle:
                    'Start with what the expense was for and who paid it.',
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _titleController,
                        decoration: const InputDecoration(
                          labelText: 'Expense title',
                          hintText: 'March rent, Grocery run, Gas top-up...',
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Expense title is required'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _category,
                        decoration: const InputDecoration(
                          labelText: 'Category',
                        ),
                        items: [
                          for (final category in AppConstants.expenseCategories)
                            DropdownMenuItem<String>(
                              value: category,
                              child: Text(category),
                            ),
                        ],
                        onChanged: (value) =>
                            setState(() => _category = value ?? _category),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _totalController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Total amount',
                          prefixText: 'PHP ',
                        ),
                        validator: (value) {
                          final parsed = double.tryParse(value ?? '');
                          if (parsed == null || parsed <= 0) {
                            return 'Enter a valid total amount';
                          }
                          return null;
                        },
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _payerMemberId,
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
                        onChanged: (value) =>
                            setState(() => _payerMemberId = value),
                      ),
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: _pickDate,
                        borderRadius: BorderRadius.circular(18),
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Expense date',
                          ),
                          child: Text(
                            MaterialLocalizations.of(
                              context,
                            ).formatMediumDate(_expenseDate),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const SectionHeading(
                title: 'Split setup',
                subtitle: 'Choose how each member should share the total.',
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: SegmentedButton<String>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(value: 'equal', label: Text('Equal')),
                            ButtonSegment(
                              value: 'custom',
                              label: Text('Custom'),
                            ),
                            ButtonSegment(
                              value: 'percentage',
                              label: Text('Percent'),
                            ),
                          ],
                          selected: {_splitType},
                          onSelectionChanged: (selection) {
                            setState(() => _splitType = selection.first);
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _splitType == 'equal'
                            ? 'Each member owes ${AppFormatters.currency(equalShare)}'
                            : _splitType == 'custom'
                            ? 'Enter the exact amount per member.'
                            : 'Enter the percentage share per member.',
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              for (final member in members) ...[
                if (_splitType == 'equal')
                  Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(16),
                      title: Text(member.name),
                      trailing: Text(AppFormatters.currency(equalShare)),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: TextFormField(
                          controller: _splitControllers[member.id],
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: _splitType == 'percentage'
                                ? '${member.name} percentage'
                                : '${member.name} share',
                            suffixText: _splitType == 'percentage' ? '%' : null,
                            prefixText: _splitType == 'custom' ? 'PHP ' : null,
                          ),
                          validator: _splitType == 'equal'
                              ? null
                              : (value) {
                                  final trimmed = value?.trim() ?? '';
                                  if (trimmed.isEmpty) {
                                    return 'Required';
                                  }
                                  final parsed = double.tryParse(trimmed);
                                  if (parsed == null || parsed < 0) {
                                    return _splitType == 'percentage'
                                        ? 'Enter a valid percentage'
                                        : 'Enter a valid amount';
                                  }
                                  if (_splitType == 'percentage' &&
                                      parsed > 100) {
                                    return 'Cannot exceed 100%';
                                  }
                                  return null;
                                },
                        ),
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 24),
              const SectionHeading(
                title: 'Notes',
                subtitle:
                    'Keep any bill reference or context short and useful.',
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: TextFormField(
                    controller: _notesController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Notes',
                      hintText: 'Optional details, bill reference, or context.',
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const SectionHeading(
                title: 'Repeat this expense',
                subtitle:
                    'Optional for rent, utilities, internet, and other regular shared bills.',
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      SwitchListTile(
                        value: _repeatExpense,
                        onChanged: (value) =>
                            setState(() => _repeatExpense = value),
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Save as recurring bill reminder'),
                      ),
                      if (_repeatExpense) ...[
                        const SizedBox(height: 12),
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
                          selected: {_recurrenceRule},
                          onSelectionChanged: (selection) {
                            setState(() => _recurrenceRule = selection.first);
                          },
                        ),
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Next reminder: ${AppFormatters.date(_shiftDueAt(_expenseDate, _recurrenceRule))}',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              OnboardingTarget(
                targetId: OnboardingStepIds.groupExpenseSave,
                borderRadius: 20,
                child: FilledButton(
                  onPressed: _isSaving ? null : () => _save(members),
                  child: Text(_isSaving ? 'Saving...' : 'Save expense'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _ensureControllers(List<GroupMemberOption> members) {
    for (final member in members) {
      _splitControllers.putIfAbsent(member.id, () => TextEditingController());
    }
  }

  void _applyTemplate(ReminderView? template, List<GroupMemberOption> members) {
    if (_templateApplied || template == null) {
      return;
    }

    _titleController.text = template.title;
    _notesController.text = template.body ?? '';
    if (template.categoryHint?.trim().isNotEmpty == true) {
      _category = template.categoryHint!;
    }
    if (template.amountHint != null && template.amountHint! > 0) {
      _totalController.text = template.amountHint!.toStringAsFixed(2);
    }
    if (template.payerMemberId != null &&
        members.any((member) => member.id == template.payerMemberId)) {
      _payerMemberId = template.payerMemberId;
    }
    if (template.splitTypeHint != null &&
        AppConstants.splitTypes.contains(template.splitTypeHint)) {
      _splitType = template.splitTypeHint!;
    }
    if (template.recurrenceRule != null &&
        AppConstants.recurringFrequencies.contains(template.recurrenceRule)) {
      _recurrenceRule = template.recurrenceRule!;
      _repeatExpense = true;
    }
    _templateApplied = true;
  }

  Future<void> _pickDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _expenseDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (selected != null) {
      setState(() => _expenseDate = selected);
    }
  }

  Future<void> _save(List<GroupMemberOption> members) async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Check the highlighted fields first.')),
      );
      return;
    }
    if (_payerMemberId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select the payer for this expense.')),
      );
      return;
    }

    final totalAmount = double.tryParse(_totalController.text);
    if (totalAmount == null || totalAmount <= 0) {
      return;
    }

    Map<String, double> shares;
    Map<String, double>? percentages;

    if (_splitType == 'equal') {
      shares = {for (final member in members) member.id: 1};
    } else if (_splitType == 'custom') {
      shares = {
        for (final member in members)
          member.id:
              double.tryParse(_splitControllers[member.id]!.text.trim()) ?? 0,
      };
      final hasNegative = shares.values.any((value) => value < 0);
      final sum = shares.values.fold(0.0, (a, b) => a + b);
      if (hasNegative || sum <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Custom shares must be non-negative and greater than zero.',
            ),
          ),
        );
        return;
      }
      if ((sum - totalAmount).abs() > 0.05) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Custom shares must add up to the total amount.'),
          ),
        );
        return;
      }
    } else {
      percentages = {
        for (final member in members)
          member.id:
              double.tryParse(_splitControllers[member.id]!.text.trim()) ?? 0,
      };
      final hasNegative = percentages.values.any(
        (value) => value < 0 || value > 100,
      );
      final sum = percentages.values.fold(0.0, (a, b) => a + b);
      if (hasNegative || sum <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Percentage shares must stay between 0 and 100.'),
          ),
        );
        return;
      }
      if ((sum - 100).abs() > 0.5) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Percentage shares must total 100%.')),
        );
        return;
      }
      shares = percentages;
    }

    setState(() => _isSaving = true);
    try {
      final expenseId = await ref
          .read(expenseRepositoryProvider)
          .addExpense(
            groupId: widget.groupId,
            title: _titleController.text,
            category: _category,
            payerMemberId: _payerMemberId!,
            totalAmount: totalAmount,
            splitType: _splitType,
            expenseDate: _expenseDate,
            notes: _notesController.text,
            memberShares: shares,
            percentages: percentages,
          );

      String? helperText;
      if (_repeatExpense && widget.templateReminderId == null) {
        final reminderId = await ref
            .read(expenseRepositoryProvider)
            .createReminder(
              groupId: widget.groupId,
              expenseId: expenseId,
              title: _titleController.text,
              body: _notesController.text,
              kind: 'recurring_bill',
              recurrenceRule: _recurrenceRule,
              categoryHint: _category,
              amountHint: totalAmount,
              payerMemberId: _payerMemberId,
              splitTypeHint: _splitType,
              dueAt: _shiftDueAt(_expenseDate, _recurrenceRule),
              notificationsEnabled: true,
            );
        final scheduled = await ref
            .read(notificationServiceProvider)
            .scheduleReminder(
              id: reminderId,
              title: _titleController.text.trim(),
              body: 'Recurring $_category reminder',
              dueAt: _shiftDueAt(_expenseDate, _recurrenceRule),
            );
        if (!scheduled) {
          await ref
              .read(expenseRepositoryProvider)
              .setReminderNotifications(reminderId, false);
        }
        helperText =
            'Recurring ${_recurrenceRule.replaceAll('_', ' ')} reminder saved.';
      } else if (widget.templateReminderId != null) {
        final advanced = await ref
            .read(expenseRepositoryProvider)
            .advanceRecurringReminder(widget.templateReminderId!);
        if (advanced != null && advanced.notificationsEnabled) {
          await ref
              .read(notificationServiceProvider)
              .scheduleReminder(
                id: advanced.id,
                title: advanced.title,
                body: advanced.body?.isNotEmpty == true
                    ? advanced.body!
                    : advanced.title,
                dueAt: advanced.dueAt,
              );
        }
        helperText = 'Template advanced to the next cycle.';
      }

      _invalidateGroupData();

      if (!mounted) {
        return;
      }

      final normalizedShares = _normalizeShares(shares, totalAmount);
      final summaryLines = <ReceiptSummaryLine>[
        ReceiptSummaryLine(
          label: 'Paid by',
          value: members
              .firstWhere((member) => member.id == _payerMemberId)
              .name,
        ),
        ReceiptSummaryLine(label: 'Split', value: _splitType),
        for (final member in members)
          if (member.id != _payerMemberId)
            ReceiptSummaryLine(
              label: '${member.name} owes',
              value: AppFormatters.currency(normalizedShares[member.id] ?? 0),
            ),
      ];

      try {
        await showReceiptSummarySheet(
          context: context,
          title: 'Expense saved',
          subtitle: _titleController.text.trim(),
          totalLabel: 'Total amount',
          totalValue: AppFormatters.currency(totalAmount),
          lines: summaryLines,
          helperText: helperText,
          shareText: _buildShareText(members, normalizedShares, totalAmount),
        );
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Expense saved.')));
        }
      }
      final nextLocation = await ref
          .read(onboardingFlowProvider.notifier)
          .advanceForAction(OnboardingActionIds.saveExpense);

      if (mounted) {
        if (nextLocation != null) {
          context.go(nextLocation);
          return;
        }
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save expense: $error')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Map<String, double> _normalizeShares(
    Map<String, double> shares,
    double totalAmount,
  ) {
    final sum = shares.values.fold(0.0, (total, value) => total + value);
    if (sum == 0) {
      return shares;
    }

    final normalized = <String, double>{};
    final entries = shares.entries.toList();
    var running = 0.0;

    for (var index = 0; index < entries.length; index++) {
      final entry = entries[index];
      if (index == entries.length - 1) {
        normalized[entry.key] = _round(totalAmount - running);
      } else {
        final value = _round(entry.value / sum * totalAmount);
        normalized[entry.key] = value;
        running += value;
      }
    }
    return normalized;
  }

  String _buildShareText(
    List<GroupMemberOption> members,
    Map<String, double> normalizedShares,
    double totalAmount,
  ) {
    final payerName = members
        .firstWhere((member) => member.id == _payerMemberId)
        .name;

    final lines = [
      'HatiCart expense summary',
      _titleController.text.trim(),
      'Total: ${AppFormatters.currency(totalAmount)}',
      'Paid by: $payerName',
      'Split: $_splitType',
      for (final member in members)
        if (member.id != _payerMemberId)
          '${member.name} owes ${AppFormatters.currency(normalizedShares[member.id] ?? 0)}',
    ];
    return lines.join('\n');
  }

  DateTime _shiftDueAt(DateTime dueAt, String rule) {
    return advanceReminderCycle(dueAt, rule);
  }

  void _invalidateGroupData() {
    ref.invalidate(groupSummariesProvider);
    ref.invalidate(groupEditorProvider(widget.groupId));
    ref.invalidate(groupMembersProvider(widget.groupId));
    ref.invalidate(groupExpensesProvider(widget.groupId));
    ref.invalidate(allExpensesProvider);
    ref.invalidate(groupBalancesProvider(widget.groupId));
    ref.invalidate(allBalanceSummariesProvider);
    ref.invalidate(groupPaymentHistoryProvider(widget.groupId));
    ref.invalidate(householdActivityProvider(widget.groupId));
    ref.invalidate(annualFootprintProvider(widget.groupId));
    ref.invalidate(groupRemindersProvider(widget.groupId));
    if (widget.templateReminderId != null) {
      ref.invalidate(reminderTemplateProvider(widget.templateReminderId!));
    }
  }

  double _round(double value) => (value * 100).round() / 100;
}
