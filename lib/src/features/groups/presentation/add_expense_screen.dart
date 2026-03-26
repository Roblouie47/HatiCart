import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/formatters/app_formatters.dart';
import '../../../core/widgets/app_page_layout.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../../core/widgets/section_heading.dart';
import '../application/group_providers.dart';
import '../domain/group_models.dart';

class AddExpenseScreen extends ConsumerStatefulWidget {
  const AddExpenseScreen({super.key, required this.groupId});

  final String groupId;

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

    return Scaffold(
      appBar: AppBar(title: const Text('Add shared expense')),
      body: AsyncValueView(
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
                      'Add household members before recording shared expenses.',
                ),
              ],
            );
          }
          _ensureControllers(items);
          _payerMemberId ??= items.first.id;
          return _buildForm(context, items);
        },
      ),
    );
  }

  Widget _buildForm(BuildContext context, List<GroupMemberOption> members) {
    final totalAmount = double.tryParse(_totalController.text) ?? 0;
    final equalShare = members.isEmpty ? 0.0 : totalAmount / members.length;

    return AppPageLayout(
      topSafeArea: false,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      header: const GradientHeader(
        title: 'Capture a shared expense',
        subtitle:
            'Record the payer, split logic, and amount so balances update clearly for the whole group.',
      ),
      children: [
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
                    'Add any useful context like a bill reference or explanation.',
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
              FilledButton(
                onPressed: _isSaving ? null : () => _save(members),
                child: Text(_isSaving ? 'Saving...' : 'Save expense'),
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
    if (!_formKey.currentState!.validate()) {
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
      await ref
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
      if (mounted) {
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
}
