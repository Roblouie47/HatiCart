import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/bootstrap.dart';
import '../../../core/widgets/app_page_layout.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../settings/application/settings_provider.dart';

class BootstrapGateScreen extends ConsumerWidget {
  const BootstrapGateScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bootstrap = ref.watch(bootstrapProvider);
    final settings = ref.watch(appSettingsProvider);

    return Scaffold(
      body: bootstrap.when(
        data: (_) {
          return settings.when(
            data: (value) {
              final destination = value?.onboardingCompleted == true
                  ? '/dashboard'
                  : '/onboarding';
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (context.mounted) {
                  context.go(destination);
                }
              });
              return const _LoadingBody();
            },
            loading: () => const _LoadingBody(),
            error: (error, _) => _ErrorBody(message: error.toString()),
          );
        },
        loading: () => const _LoadingBody(),
        error: (error, _) => _ErrorBody(message: error.toString()),
      ),
    );
  }
}

class _LoadingBody extends StatelessWidget {
  const _LoadingBody();

  @override
  Widget build(BuildContext context) {
    return const AppPageLayout(
      header: GradientHeader(
        title: 'Loading HatiCart',
        subtitle: 'Preparing your local grocery and household workspace.',
      ),
      children: [AppLoadingState(label: 'Loading your latest snapshot')],
    );
  }
}

class _ErrorBody extends StatelessWidget {
  const _ErrorBody({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return AppPageLayout(
      header: const GradientHeader(
        title: 'Loading HatiCart',
        subtitle: 'Preparing your local grocery and household workspace.',
      ),
      children: [AppErrorState(message: message)],
    );
  }
}
