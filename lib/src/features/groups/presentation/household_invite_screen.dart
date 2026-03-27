import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/widgets/app_page_layout.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../../core/widgets/section_heading.dart';
import '../../auth/domain/auth_models.dart';
import '../application/group_providers.dart';

class HouseholdInviteScreen extends ConsumerStatefulWidget {
  const HouseholdInviteScreen({super.key, required this.groupId});

  final String groupId;

  @override
  ConsumerState<HouseholdInviteScreen> createState() =>
      _HouseholdInviteScreenState();
}

class _HouseholdInviteScreenState extends ConsumerState<HouseholdInviteScreen> {
  Future<HouseholdInvite>? _inviteFuture;

  @override
  void initState() {
    super.initState();
    _inviteFuture = _createInvite();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Invite members')),
      body: FutureBuilder<HouseholdInvite>(
        future: _inviteFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const AppPageLayout(
              topSafeArea: false,
              padding: EdgeInsets.fromLTRB(20, 12, 20, 32),
              header: GradientHeader(
                title: 'Invite members',
                subtitle: 'Creating a secure household invite.',
              ),
              children: [Center(child: CircularProgressIndicator())],
            );
          }

          if (snapshot.hasError || snapshot.data == null) {
            return AppPageLayout(
              topSafeArea: false,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              header: const GradientHeader(
                title: 'Invite members',
                subtitle: 'There was a problem creating this invite.',
              ),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Text(snapshot.error.toString()),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => setState(() {
                    _inviteFuture = _createInvite();
                  }),
                  child: const Text('Try again'),
                ),
              ],
            );
          }

          final invite = snapshot.data!;
          return AppPageLayout(
            topSafeArea: false,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            header: GradientHeader(
              title: invite.householdName,
              subtitle: 'Scan the code or share it securely.',
            ),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24),
                          color: Theme.of(context).colorScheme.surface,
                        ),
                        child: QrImageView(
                          data: invite.sharePayload,
                          version: QrVersions.auto,
                          size: 220,
                          backgroundColor: Colors.white,
                          eyeStyle: const QrEyeStyle(
                            eyeShape: QrEyeShape.square,
                          ),
                          dataModuleStyle: const QrDataModuleStyle(
                            dataModuleShape: QrDataModuleShape.square,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        invite.inviteCode,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Expires ${MaterialLocalizations.of(context).formatMediumDate(invite.expiresAt)} | ${invite.maxUses - invite.currentUses} uses left',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const SectionHeading(title: 'Share options'),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      await Clipboard.setData(
                        ClipboardData(text: invite.inviteCode),
                      );
                      if (!mounted) {
                        return;
                      }
                      messenger.showSnackBar(
                        const SnackBar(content: Text('Invite code copied.')),
                      );
                    },
                    icon: const Icon(Icons.copy_all_outlined),
                    label: const Text('Copy code'),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => SharePlus.instance.share(
                      ShareParams(
                        text:
                            'Join my HatiCart household "${invite.householdName}" with this code: ${invite.inviteCode}\n${invite.sharePayload}',
                      ),
                    ),
                    icon: const Icon(Icons.share_outlined),
                    label: const Text('Share'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => setState(() {
                      _inviteFuture = _createInvite();
                    }),
                    icon: const Icon(Icons.refresh_outlined),
                    label: const Text('New invite'),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Future<HouseholdInvite> _createInvite() {
    return ref.read(expenseRepositoryProvider).createInvite(groupId: widget.groupId);
  }
}
