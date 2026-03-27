import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
  final Map<String, String> _memberRoles = {};

  bool _isSaving = false;
  bool _prefilled = false;
  bool _createOnline = false;
  bool _cloudModeLocked = false;
  HouseholdPermissionSettings _settings = const HouseholdPermissionSettings();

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

    return OnboardingRouteFrame(
      location: widget.isEditing ? '/groups/edit' : '/groups/create',
      bottomPadding: 24,
      child: Scaffold(
        appBar: AppBar(title: Text(title)),
        body: widget.groupId == null
            ? _buildBody(null)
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
                  return _buildBody(value);
                },
              ),
      ),
    );
  }

  Widget _buildBody(GroupEditorState? editorState) {
    final authSession = ref.watch(authSessionProvider).asData?.value;
    final canCreateOnline = authSession?.canUseOnlineSync == true;
    final isSignedIn = authSession?.isAuthenticated == true;
    final isEditing = widget.isEditing;
    final canManageGroup = editorState?.canManageGroup ?? true;
    final canManageMembers = editorState?.canManageMembers ?? true;
    final canShowPermissionControls = !isEditing || editorState != null;

    return AppPageLayout(
      topSafeArea: false,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      header: GradientHeader(
        title: isEditing
            ? 'Keep your household organized'
            : 'Create a shared household',
        subtitle: isEditing
            ? 'Update the household details, roles, and shared rules.'
            : 'Set up a household for shared prices, lists, and expenses.',
      ),
      children: [
        if (isEditing && !canManageGroup)
          Card(
            margin: const EdgeInsets.only(bottom: 16),
            child: ListTile(
              leading: const Icon(Icons.lock_outline),
              title: const Text('Only admins can edit this household'),
              subtitle: const Text(
                'You can still view the members and current rules here.',
              ),
            ),
          ),
        Form(
          key: _formKey,
          child: Column(
            children: [
              const SectionHeading(
                title: 'Group details',
                subtitle: 'Start with a clear name and optional description.',
              ),
              if (!isEditing && canCreateOnline) ...[
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: SwitchListTile(
                    value: _createOnline,
                    onChanged: _cloudModeLocked
                        ? null
                        : (value) => setState(() => _createOnline = value),
                    title: const Text('Create as shared online household'),
                    subtitle: Text(
                      isSignedIn
                          ? 'Members join later with a secure QR invite.'
                          : 'Sign in first if you want this household to sync online.',
                    ),
                  ),
                ),
              ],
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _nameController,
                        readOnly: !canManageGroup,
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
                        readOnly: !canManageGroup,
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
              if (isEditing && editorState != null) ...[
                SectionHeading(
                  title: 'Members',
                  subtitle: canManageMembers
                      ? 'Update roles or add members where supported.'
                      : 'Current roles in this household.',
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        for (final member in editorState.members) ...[
                          _MemberRoleRow(
                            member: member,
                            value: _memberRoles[member.id] ?? member.role,
                            enabled: canManageMembers && !member.isOwner,
                            onChanged: (value) {
                              if (value == null) {
                                return;
                              }
                              setState(() => _memberRoles[member.id] = value);
                            },
                          ),
                          if (member != editorState.members.last)
                            const Divider(height: 20),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
              if (!_createOnline) ...[
                SectionHeading(
                  title: isEditing ? 'Add members' : 'Members',
                  subtitle: isEditing
                      ? 'Add anyone new who should appear in future shared records.'
                      : 'Add everyone who should appear in splits and balances.',
                  actionLabel: canManageMembers ? 'Add member' : null,
                  onAction: canManageMembers
                      ? () => setState(() {
                          _newMemberControllers.add(TextEditingController());
                        })
                      : null,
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
                        readOnly: !canManageMembers,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText: isEditing
                              ? 'New member ${index + 1}'
                              : index == 0
                              ? 'Member ${index + 1} (recommended: You)'
                              : 'Member ${index + 1}',
                          suffixIcon:
                              canManageMembers &&
                                  _newMemberControllers.length > 1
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
                          if (isEditing &&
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
              ],
              if (_createOnline)
                Card(
                  margin: const EdgeInsets.only(bottom: 24),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(Icons.qr_code_2_outlined),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            isEditing
                                ? 'New members join this online household with a secure QR invite.'
                                : 'Save first, then invite members with a secure QR code.',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (canShowPermissionControls) ...[
                const SectionHeading(
                  title: 'Shared rules',
                  subtitle: 'Keep the permission model simple and clear.',
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      children: [
                        SwitchListTile(
                          value: _settings.membersCanEditSharedPrices,
                          onChanged: canManageGroup
                              ? (value) => setState(() {
                                  _settings = _settings.copyWith(
                                    membersCanEditSharedPrices: value,
                                  );
                                })
                              : null,
                          title: const Text('Members can edit shared prices'),
                          subtitle: const Text(
                            'When off, only admins can update existing shared prices.',
                          ),
                        ),
                        SwitchListTile(
                          value: _settings.membersCanEditSharedLists,
                          onChanged: canManageGroup
                              ? (value) => setState(() {
                                  _settings = _settings.copyWith(
                                    membersCanEditSharedLists: value,
                                  );
                                })
                              : null,
                          title: const Text('Members can edit shared lists'),
                          subtitle: const Text(
                            'Controls shared grocery list changes and list check-offs.',
                          ),
                        ),
                        SwitchListTile(
                          value: _settings.membersCanEditSharedExpenses,
                          onChanged: canManageGroup
                              ? (value) => setState(() {
                                  _settings = _settings.copyWith(
                                    membersCanEditSharedExpenses: value,
                                  );
                                })
                              : null,
                          title: const Text('Members can edit shared expenses'),
                          subtitle: const Text(
                            'Controls adding expenses, settlements, and recurring bill updates.',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
              OnboardingTarget(
                targetId: OnboardingStepIds.groupsCreateSave,
                borderRadius: 20,
                child: FilledButton(
                  onPressed: _isSaving || !canManageGroup
                      ? null
                      : () => _save(editorState),
                  child: Text(
                    _isSaving
                        ? (isEditing ? 'Saving...' : 'Creating...')
                        : (isEditing ? 'Save changes' : 'Create group'),
                  ),
                ),
              ),
              if (isEditing && canManageGroup) ...[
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
    _createOnline = data.isCloud;
    _cloudModeLocked = data.isCloud;
    _settings = data.settings;
    for (final member in data.members) {
      _memberRoles[member.id] = member.role == 'owner' ? 'admin' : member.role;
    }
    _prefilled = true;
  }

  Future<void> _save(GroupEditorState? editorState) async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final newMemberNames = _createOnline && !widget.isEditing
        ? const <String>[]
        : _newMemberControllers
              .map((controller) => controller.text.trim())
              .where((name) => name.isNotEmpty)
              .toList();
    final normalizedNames = newMemberNames
        .map((name) => name.toLowerCase())
        .toList();
    final hasDuplicates =
        normalizedNames.toSet().length != normalizedNames.length;

    if (!_createOnline && !widget.isEditing && newMemberNames.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Add at least one member.')));
      return;
    }

    if (_createOnline) {
      final session = ref.read(authSessionProvider).asData?.value;
      if (session == null || !session.isAuthenticated) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sign in first to create an online household.'),
          ),
        );
        return;
      }
    }

    if (hasDuplicates) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Member names must be unique.')),
      );
      return;
    }

    if (widget.isEditing && editorState != null) {
      final existingNames = editorState.members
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
      String? groupId;
      if (widget.groupId == null) {
        groupId = await ref
            .read(expenseRepositoryProvider)
            .createGroup(
              name: _nameController.text,
              description: _descriptionController.text,
              memberNames: newMemberNames,
              createOnline: _createOnline,
              settings: _settings,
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
        await ref
            .read(expenseRepositoryProvider)
            .updateHouseholdSettings(
              groupId: widget.groupId!,
              settings: _settings,
            );
        if (editorState != null) {
          for (final member in editorState.members) {
            final nextRole = _memberRoles[member.id] ?? member.role;
            final normalizedCurrent = member.role == 'owner'
                ? 'admin'
                : member.role;
            if (nextRole == normalizedCurrent) {
              continue;
            }
            await ref
                .read(expenseRepositoryProvider)
                .updateMemberRole(
                  groupId: widget.groupId!,
                  memberId: member.id,
                  role: nextRole,
                );
          }
        }
      }

      if (!mounted) {
        return;
      }
      final createdId = groupId;
      ref.invalidate(groupSummariesProvider);
      String? nextLocation;
      if (!widget.isEditing) {
        nextLocation = await ref
            .read(onboardingFlowProvider.notifier)
            .advanceForAction(
              OnboardingActionIds.saveGroup,
              createdGroupId: createdId,
            );
      }
      if (!mounted) {
        return;
      }
      if (nextLocation != null && !widget.isEditing) {
        context.go(nextLocation);
        return;
      }
      if (_createOnline && groupId != null) {
        context.go(
          '/groups?created=${Uri.encodeComponent(groupId)}&name=${Uri.encodeComponent(_nameController.text.trim())}&invite=1',
        );
      } else if (!widget.isEditing && createdId != null) {
        context.go(
          '/groups?created=${Uri.encodeComponent(createdId)}&name=${Uri.encodeComponent(_nameController.text.trim())}',
        );
      } else {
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

class _MemberRoleRow extends StatelessWidget {
  const _MemberRoleRow({
    required this.member,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final GroupMemberOption member;
  final String value;
  final bool enabled;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(member.name, style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 4),
              Text(
                member.isOwner
                    ? 'Owner'
                    : member.isCurrentUser
                    ? 'Current user'
                    : 'Household member',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 120,
          child: member.isOwner
              ? Align(
                  alignment: Alignment.centerRight,
                  child: Chip(label: Text(member.roleLabel)),
                )
              : DropdownButtonFormField<String>(
                  initialValue: value,
                  decoration: const InputDecoration(labelText: 'Role'),
                  items: const [
                    DropdownMenuItem(value: 'admin', child: Text('Admin')),
                    DropdownMenuItem(value: 'member', child: Text('Member')),
                  ],
                  onChanged: enabled ? onChanged : null,
                ),
        ),
      ],
    );
  }
}
