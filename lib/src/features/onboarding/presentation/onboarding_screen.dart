import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/app_page_layout.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../../core/widgets/section_heading.dart';
import '../application/onboarding_flow_provider.dart';

class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key, this.isReplay = false});

  final bool isReplay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final title = isReplay ? 'Replay the guide' : 'HatiCart';
    final subtitle = isReplay
        ? 'Take the quick tour again whenever you want a refresher.'
        : 'Track grocery prices, plan better shopping runs, and split shared costs with less friction.';

    return Scaffold(
      body: AppPageLayout(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 36),
        header: GradientHeader(title: title, subtitle: subtitle),
        children: [
          const SectionHeading(
            title: 'Quick tour',
            subtitle: 'A short walkthrough will point you to the main actions.',
          ),
          const _FeatureBullet(
            title: 'Add a grocery price',
            description: 'Save one real item price to start comparisons.',
          ),
          const _FeatureBullet(
            title: 'Build a grocery list',
            description: 'Plan a basket before you head to the store.',
          ),
          const _FeatureBullet(
            title: 'Track shared expenses',
            description: 'Create a group, add expenses, and check balances.',
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('What to expect', style: theme.textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Text(
                    'You will start with a clean app. No demo entries, no fake totals, and no sample groups.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            AppConstants.appTagline,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () async {
              final location = ref
                  .read(onboardingFlowProvider.notifier)
                  .start();
              if (context.mounted) {
                context.go(location);
              }
            },
            child: const Text('Start using HatiCart'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => context.push('/auth?next=/dashboard'),
            child: const Text('Sign in to sync'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () async {
              await ref.read(onboardingFlowProvider.notifier).complete();
              if (context.mounted) {
                context.go('/dashboard');
              }
            },
            child: Text(isReplay ? 'Back to app' : 'Skip for now'),
          ),
        ],
      ),
    );
  }
}

class _FeatureBullet extends StatelessWidget {
  const _FeatureBullet({required this.title, required this.description});

  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 2),
              height: 44,
              width: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: LinearGradient(
                  colors: [
                    theme.colorScheme.primary.withValues(alpha: 0.22),
                    theme.colorScheme.tertiary.withValues(alpha: 0.16),
                  ],
                ),
              ),
              child: Icon(
                Icons.check_rounded,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 6),
                  Text(
                    description,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
