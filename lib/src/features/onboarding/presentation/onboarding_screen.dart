import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/app_page_layout.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../../core/widgets/section_heading.dart';
import '../../settings/application/settings_provider.dart';

class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    return Scaffold(
      body: AppPageLayout(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 36),
        header: const GradientHeader(
          title: 'HatiCart',
          subtitle:
              'Track grocery prices, plan better shopping runs, and split shared costs with less friction.',
        ),
        children: [
          const SectionHeading(
            title: 'What you can do',
            subtitle:
                'Everything in the MVP is local-first, lightweight, and designed for real shared living.',
          ),
          const _FeatureBullet(
            title: 'Track prices across stores',
            description:
                'Capture real grocery prices and watch how essentials move over time.',
          ),
          const _FeatureBullet(
            title: 'Plan before you leave home',
            description:
                'Build a list, estimate your basket, and compare likely totals.',
          ),
          const _FeatureBullet(
            title: 'Split shared costs fairly',
            description:
                'Record who paid, who owes, and where your household balances stand.',
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Built for practical households',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Use HatiCart for families, couples, roommates, dormmates, barkada trips, or even solo budgeting.',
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
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () async {
              await ref
                  .read(settingsControllerProvider)
                  .update(onboardingCompleted: true);
              if (context.mounted) {
                context.go('/dashboard');
              }
            },
            child: const Text('Start using HatiCart'),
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
