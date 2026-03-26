import 'package:flutter/material.dart';

import '../../../core/widgets/app_page_layout.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../../core/widgets/section_heading.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Privacy and disclosures')),
      body: AppPageLayout(
        topSafeArea: false,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        header: const GradientHeader(
          title: 'Privacy and disclosures',
          subtitle:
              'HatiCart is designed to stay local-first, transparent, and lightweight for solo developers and small households.',
        ),
        children: [
          const SectionHeading(
            title: 'Privacy summary',
            subtitle:
                'These are the main privacy and policy principles behind the MVP.',
          ),
          const _PolicyBlock(
            title: 'Local-first by default',
            body:
                'Your grocery logs, groups, balances, and reminders stay on-device unless you later add your own sync layer.',
          ),
          const _PolicyBlock(
            title: 'Minimal data collection',
            body:
                'The MVP does not require account signup, contact uploads, location tracking, or receipt image collection.',
          ),
          const _PolicyBlock(
            title: 'Ads and monetization',
            body:
                'Ads are separated from key actions, disabled on high-stakes forms, and the app remains usable if ads fail or are turned off.',
          ),
          const _PolicyBlock(
            title: 'Notifications',
            body:
                'Reminder notifications are optional and only used for the reminders you create inside the app.',
          ),
          const _PolicyBlock(
            title: 'Store and brand disclaimer',
            body:
                'Store names and brands are logged by users for comparison purposes only. HatiCart is not affiliated with any supermarket or brand.',
          ),
          const SizedBox(height: 24),
          Text(
            'Suggested Play Store disclosure',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'HatiCart helps users track grocery prices and split shared household expenses. The app stores your records locally on your device, optionally shows AdMob ads, and can send local reminder notifications if you enable them.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _PolicyBlock extends StatelessWidget {
  const _PolicyBlock({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              body,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
