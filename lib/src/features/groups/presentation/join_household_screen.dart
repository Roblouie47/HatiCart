import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/widgets/app_page_layout.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/domain/auth_models.dart';
import '../application/group_providers.dart';

class JoinHouseholdScreen extends ConsumerStatefulWidget {
  const JoinHouseholdScreen({super.key, this.initialCode});

  final String? initialCode;

  @override
  ConsumerState<JoinHouseholdScreen> createState() => _JoinHouseholdScreenState();
}

class _JoinHouseholdScreenState extends ConsumerState<JoinHouseholdScreen> {
  final _codeController = TextEditingController();
  HouseholdJoinPreview? _preview;
  bool _isLoading = false;
  bool _isJoining = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialCode?.trim().isNotEmpty == true) {
      _codeController.text = widget.initialCode!.trim();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _previewInvite();
      });
    }
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authSessionProvider);
    final account = session.asData?.value;

    return Scaffold(
      appBar: AppBar(title: const Text('Join household')),
      body: AppPageLayout(
        topSafeArea: false,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        header: const GradientHeader(
          title: 'Join a shared household',
          subtitle: 'Scan a HatiCart invite or enter the code manually.',
        ),
        children: [
          if (account == null || !account.isAuthenticated) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Sign in first'),
                    const SizedBox(height: 8),
                    Text(
                      'Online household invites need an account so member access stays secure.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => context.push(
                        '/auth?next=${Uri.encodeComponent('/groups/join${_codeController.text.trim().isEmpty ? '' : '?code=${Uri.encodeComponent(_codeController.text.trim())}'}')}',
                      ),
                      child: const Text('Sign in'),
                    ),
                  ],
                ),
              ),
            ),
          ] else ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    TextField(
                      controller: _codeController,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'Invite code',
                        hintText: 'ABCD1234',
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: _isLoading ? null : _previewInvite,
                            child: Text(_isLoading ? 'Checking...' : 'Check invite'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton.icon(
                          onPressed: _isLoading ? null : _scanCode,
                          icon: const Icon(Icons.qr_code_scanner_outlined),
                          label: const Text('Scan'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_preview != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _preview!.householdName,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'From ${_preview!.createdByName}\nExpires ${MaterialLocalizations.of(context).formatMediumDate(_preview!.expiresAt)}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _preview!.message,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: (!_preview!.isValid || _preview!.isAlreadyMember || _isJoining)
                            ? null
                            : _joinHousehold,
                        child: Text(
                          _preview!.isAlreadyMember
                              ? 'Already joined'
                              : _isJoining
                              ? 'Joining...'
                              : 'Join household',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Future<void> _previewInvite() async {
    final raw = _codeController.text.trim();
    if (raw.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter or scan an invite code first.')),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final preview = await ref.read(expenseRepositoryProvider).previewInvite(raw);
      if (!mounted) {
        return;
      }
      setState(() => _preview = preview);
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _joinHousehold() async {
    setState(() => _isJoining = true);
    try {
      final groupId = await ref
          .read(expenseRepositoryProvider)
          .joinHousehold(_codeController.text.trim());
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Household joined.')));
      context.go('/groups/$groupId/balances');
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) {
        setState(() => _isJoining = false);
      }
    }
  }

  Future<void> _scanCode() async {
    final scanned = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final controller = MobileScannerController(
          detectionSpeed: DetectionSpeed.noDuplicates,
        );
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
          child: Material(
            borderRadius: BorderRadius.circular(28),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              height: 420,
              child: Stack(
                children: [
                  MobileScanner(
                    controller: controller,
                    onDetect: (capture) {
                      final code = capture.barcodes
                          .map((barcode) => barcode.rawValue)
                          .firstWhereOrNull((value) => value?.trim().isNotEmpty == true);
                      if (code != null) {
                        Navigator.of(context).pop(code);
                      }
                    },
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 16,
                    child: FilledButton.tonal(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (scanned == null || scanned.trim().isEmpty) {
      return;
    }
    _codeController.text = scanned.trim();
    await _previewInvite();
  }
}
