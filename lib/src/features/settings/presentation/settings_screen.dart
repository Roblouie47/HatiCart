import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/services/ad_service.dart';
import '../../../core/widgets/app_page_layout.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../../core/widgets/section_heading.dart';
import '../application/settings_provider.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);

    return AppPageLayout(
      header: const GradientHeader(
        title: 'Settings',
        subtitle: 'Privacy, reminders, and app controls.',
      ),
      children: [
        AsyncValueView(
          value: settings,
          data: (value) {
            if (value == null) {
              return const AppLoadingState(label: 'Loading settings');
            }

            return Column(
              children: [
                const SectionHeading(title: 'Preferences'),
                Card(
                  child: Column(
                    children: [
                      SwitchListTile(
                        value: value.notificationsEnabled,
                        onChanged: (enabled) {
                          ref
                              .read(settingsControllerProvider)
                              .update(notificationsEnabled: enabled);
                        },
                        title: const Text('Reminders'),
                      ),
                      const Divider(height: 1),
                      SwitchListTile(
                        value: value.adsEnabled,
                        onChanged: (enabled) {
                          ref
                              .read(settingsControllerProvider)
                              .update(adsEnabled: enabled);
                        },
                        title: const Text('Ads'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const SectionHeading(title: 'App'),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.shield_outlined),
                        title: const Text('Privacy'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/privacy'),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.restart_alt_outlined),
                        title: const Text('Show onboarding again'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          ref
                              .read(settingsControllerProvider)
                              .update(onboardingCompleted: false);
                          context.go('/');
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton.tonalIcon(
                  onPressed: () {
                    ref
                        .read(adServiceProvider)
                        .showRewardedAd(
                          context: context,
                          onEarned: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Thanks for supporting HatiCart.',
                                ),
                              ),
                            );
                          },
                        );
                  },
                  icon: const Icon(Icons.favorite_border),
                  label: const Text('Support app'),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
