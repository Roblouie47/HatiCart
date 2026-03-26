import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/app_page_layout.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../../core/widgets/section_heading.dart';
import '../application/group_providers.dart';
import '../domain/group_models.dart';

class CreateGroupScreen extends ConsumerStatefulWidget {
  const CreateGroupScreen({super.key, this.groupId});

  final String? groupId;

  bool get isEditing => groupId != null;

  @override
  ConsumerState<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends ConsumerState<CreateGroupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  late final List<TextEditingController> _newMemberControllers;

  bool _isSaving = false;
  bool _prefilled = false;

  @override
  void initState() {
    super.initState();
    _newMemberControllers = widget.isEditing
        ? [TextEditingController()]
        : [TextEditingController(text: 'You'), TextEditingController()];
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    for (final controller in _newMemberControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isEditing
        ? 'Edit household group'
        : 'Create household group';

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: widget.groupId == null
          ? _buildBody(const [])
          : AsyncValueView(
              value: ref.watch(groupEditorProvider(widget.groupId!)),
              data: (value) {
                if (value == null) {
                  return const AppPageLayout(
                    topSafeArea: false,
                    padding: EdgeInsets.fromLTRB(20, 12, 20, 32),
                    children: [
                      EmptyStateCard(
                        icon: Icons.groups_outlined,
                        title: 'Group not found',
                        message:
                            'This household may have been deleted or archived.',
                      ),
                    ],
                  );
                }

                _prefill(value);
                return _buildBody(value.members);
              },
            ),
    );
  }

  Widget _buildBody(List<GroupMemberOption> existingMembers) {
    return AppPageLayout(
      topSafeArea: false,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      header: GradientHeader(
        title: widget.isEditing
            ? 'Keep your household organized'
            : 'Create a shared household',
        subtitle: widget.isEditing
            ? 'Update the group name, description, and add more members without breaking existing expense history.'
            : 'Set up a group for rent, groceries, utilities, trips, or any shared costs you need to track fairly.',
      ),
      children: [
        Form(
          key: _formKey,
          child: Column(
            children: [
              const SectionHeading(
                title: 'Group details',
                subtitle: 'Start with a clear name and optional description.',
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Group name',
                          hintText: 'Apartment 3B',
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Group name is required'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _descriptionController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Description',
                          hintText:
                              'Optional purpose or context for this household.',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              if (widget.isEditing) ...[
                const SectionHeading(
                  title: 'Current members',
                  subtitle:
                      'Existing members stay intact so historical expenses and balances remain accurate.',
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final member in existingMembers)
                          Chip(
                            avatar: Icon(
                              member.isCurrentUser
                                  ? Icons.person
                                  : Icons.person_outline,
                              size: 16,
                            ),
                            label: Text(member.name),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
              SectionHeading(
                title: widget.isEditing ? 'Add members' : 'Members',
                subtitle: widget.isEditing
                    ? 'Add any new people who should appear in future splits and balances.'
                    : 'Add everyone who should appear in splits and balances.',
                actionLabel: 'Add member',
                onAction: () => setState(() {
                  _newMemberControllers.add(TextEditingController());
                }),
              ),
              for (
                var index = 0;
                index < _newMemberControllers.length;
                index++
              ) ...[
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: TextFormField(
                      controller: _newMemberControllers[index],
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: widget.isEditing
                            ? 'New member ${index + 1}'
                            : index == 0
                            ? 'Member ${index + 1} (recommended: You)'
                            : 'Member ${index + 1}',
                        suffixIcon: _newMemberControllers.length > 1
                            ? IconButton(
                                onPressed: () => setState(() {
                                  final controller = _newMemberControllers
                                      .removeAt(index);
                                  controller.dispose();
                                }),
                                icon: const Icon(Icons.close),
                              )
                            : null,
                      ),
                      validator: (value) {
                        if (widget.isEditing &&
                            (value == null || value.trim().isEmpty)) {
                          return null;
                        }
                        return value == null || value.trim().isEmpty
                            ? 'Member name is required'
                            : null;
                      },
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _isSaving ? null : () => _save(existingMembers),
                child: Text(
                  _isSaving
                      ? (widget.isEditing ? 'Saving...' : 'Creating...')
                      : (widget.isEditing ? 'Save changes' : 'Create group'),
                ),
              ),
              if (widget.isEditing) ...[
                const SizedBox(height: 16),
                TextButton.icon(
                  onPressed: _isSaving ? null : _confirmArchiveGroup,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete group'),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  void _prefill(GroupEditorState data) {
    if (_prefilled) {
      return;
    }

    _nameController.text = data.name;
    _descriptionController.text = data.description ?? '';
    _prefilled = true;
  }

  Future<void> _save(List<GroupMemberOption> existingMembers) async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final newMemberNames = _newMemberControllers
        .map((controller) => controller.text.trim())
        .where((name) => name.isNotEmpty)
        .toList();
    final normalizedNames = newMemberNames
        .map((name) => name.toLowerCase())
        .toList();
    final hasDuplicates =
        normalizedNames.toSet().length != normalizedNames.length;

    if (!widget.isEditing && newMemberNames.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Add at least one member.')));
      return;
    }

    if (hasDuplicates) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Member names must be unique.')),
      );
      return;
    }

    if (widget.isEditing) {
      final existingNames = existingMembers
          .map((member) => member.name.toLowerCase())
          .toSet();
      final duplicate = newMemberNames.any(
        (name) => existingNames.contains(name.toLowerCase()),
      );
      if (duplicate) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('New members must have unique names.')),
        );
        return;
      }
    }

    setState(() => _isSaving = true);
    try {
      if (widget.groupId == null) {
        await ref
            .read(expenseRepositoryProvider)
            .createGroup(
              name: _nameController.text,
              description: _descriptionController.text,
              memberNames: newMemberNames,
            );
      } else {
        await ref
            .read(expenseRepositoryProvider)
            .updateGroup(
              groupId: widget.groupId!,
              name: _nameController.text,
              description: _descriptionController.text,
              newMemberNames: newMemberNames,
            );
      }

      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not save group: $error')));
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _confirmArchiveGroup() async {
    if (widget.groupId == null) {
      return;
    }

    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Delete group?'),
            content: const Text(
              'This hides the group from the app while keeping existing records in local storage.',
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

    await ref.read(expenseRepositoryProvider).archiveGroup(widget.groupId!);
    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Group deleted.')));
    }
  }
}
