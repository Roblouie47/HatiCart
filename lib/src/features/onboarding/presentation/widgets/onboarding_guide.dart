import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../application/onboarding_flow_provider.dart';

class OnboardingTarget extends ConsumerWidget {
  const OnboardingTarget({
    super.key,
    required this.targetId,
    required this.child,
    this.borderRadius = 24,
  });

  final String targetId;
  final Widget child;
  final double borderRadius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(onboardingFlowProvider);
    final step = state.currentStep;
    final isHighlighted = step?.targetId == targetId;
    final theme = Theme.of(context);

    if (isHighlighted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref
            .read(onboardingFlowProvider.notifier)
            .registerVisibleTarget(targetId);
      });
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isHighlighted
            ? theme.colorScheme.primary.withValues(alpha: 0.08)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: isHighlighted
              ? theme.colorScheme.primary.withValues(alpha: 0.82)
              : Colors.transparent,
        ),
        boxShadow: isHighlighted
            ? [
                BoxShadow(
                  color: theme.colorScheme.primary.withValues(alpha: 0.22),
                  blurRadius: 28,
                  spreadRadius: 1,
                ),
              ]
            : const [],
      ),
      child: child,
    );
  }
}

class OnboardingRouteFrame extends ConsumerStatefulWidget {
  const OnboardingRouteFrame({
    super.key,
    required this.location,
    required this.child,
    this.bottomPadding = 24,
  });

  final String location;
  final Widget child;
  final double bottomPadding;

  @override
  ConsumerState<OnboardingRouteFrame> createState() =>
      _OnboardingRouteFrameState();
}

class _OnboardingRouteFrameState extends ConsumerState<OnboardingRouteFrame> {
  bool _handlingMismatch = false;
  String? _lastMismatchKey;

  @override
  Widget build(BuildContext context) {
    final onboarding = ref.watch(onboardingFlowProvider);
    final expectedLocation = resolveOnboardingLocation(onboarding);

    if (onboarding.isActive &&
        onboarding.currentStep != null &&
        !_matchesLocation(widget.location, expectedLocation)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _handleUnexpectedNavigation(expectedLocation);
      });
    } else {
      _lastMismatchKey = null;
    }

    return PopScope(
      canPop: !onboarding.isActive,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || !onboarding.isActive) {
          return;
        }
        _handleUnexpectedNavigation(expectedLocation);
      },
      child: Stack(
        children: [
          widget.child,
          OnboardingGuideOverlay(
            location: widget.location,
            bottomPadding: widget.bottomPadding,
          ),
        ],
      ),
    );
  }

  Future<void> _handleUnexpectedNavigation(String expectedLocation) async {
    if (!mounted || _handlingMismatch) {
      return;
    }

    final mismatchKey =
        '${Uri.parse(widget.location).path}|${Uri.parse(expectedLocation).path}';
    if (_lastMismatchKey == mismatchKey) {
      return;
    }
    _lastMismatchKey = mismatchKey;
    _handlingMismatch = true;

    final shouldExit = await _showOnboardingExitDialog(context);
    if (!mounted) {
      return;
    }

    if (shouldExit) {
      await ref.read(onboardingFlowProvider.notifier).exitGuide();
    } else if (context.mounted) {
      context.go(expectedLocation);
    }

    _handlingMismatch = false;
  }
}

class OnboardingGuideOverlay extends ConsumerWidget {
  const OnboardingGuideOverlay({
    super.key,
    required this.location,
    this.bottomPadding = 108,
  });

  final String location;
  final double bottomPadding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(onboardingFlowProvider);
    final step = state.currentStep;
    final expectedLocation = resolveOnboardingLocation(state);

    if (!state.isActive ||
        step == null ||
        !_matchesLocation(location, expectedLocation)) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);

    Future<void> handleBack() async {
      final nextLocation = ref.read(onboardingFlowProvider.notifier).back();
      if (nextLocation != null &&
          context.mounted &&
          !_matchesLocation(location, nextLocation)) {
        context.go(nextLocation);
      }
    }

    Future<void> handleNext() async {
      final nextLocation = await ref
          .read(onboardingFlowProvider.notifier)
          .next();
      if (!context.mounted) {
        return;
      }
      if (nextLocation != null && !_matchesLocation(location, nextLocation)) {
        context.go(nextLocation);
      }
    }

    Future<void> handleSkip() async {
      await ref.read(onboardingFlowProvider.notifier).exitGuide();
      if (context.mounted && !_matchesLocation(location, '/dashboard')) {
        context.go('/dashboard');
      }
    }

    return Positioned.fill(
      child: Stack(
        children: [
          IgnorePointer(
            ignoring: true,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.04),
                    Colors.black.withValues(alpha: 0.12),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 20, 16, bottomPadding),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Material(
                    color: theme.colorScheme.surfaceContainerHigh,
                    elevation: 12,
                    shadowColor: Colors.black.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(28),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                height: 40,
                                width: 40,
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Icon(
                                  step.icon,
                                  size: 20,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Step ${state.currentIndex + 1} of ${state.totalSteps}',
                                      style: theme.textTheme.labelLarge
                                          ?.copyWith(
                                            color: theme.colorScheme.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      step.title,
                                      style: theme.textTheme.titleMedium,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          LinearProgressIndicator(
                            value: (state.currentIndex + 1) / state.totalSteps,
                            minHeight: 6,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            step.instruction,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              height: 1.4,
                            ),
                          ),
                          if (step.actionCue?.trim().isNotEmpty == true ||
                              !state.isCurrentTargetVisible) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: theme.colorScheme.outlineVariant,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    state.isCurrentTargetVisible
                                        ? Icons.touch_app_outlined
                                        : Icons.arrow_forward_outlined,
                                    size: 18,
                                    color: theme.colorScheme.primary,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      state.isCurrentTargetVisible
                                          ? step.actionCue ??
                                                'Use the highlighted action'
                                          : 'If the highlight is not visible, use Next.',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onSurfaceVariant,
                                            height: 1.35,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              if (state.currentIndex > 0)
                                TextButton(
                                  onPressed: handleBack,
                                  child: const Text('Back'),
                                ),
                              if (state.currentIndex > 0)
                                const SizedBox(width: 8),
                              TextButton(
                                onPressed: handleSkip,
                                child: const Text('Skip'),
                              ),
                              const Spacer(),
                              FilledButton(
                                onPressed: handleNext,
                                child: Text(
                                  state.isLastStep ? 'Finish' : 'Next',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

bool _matchesLocation(String currentLocation, String expectedLocation) {
  final currentPath = Uri.parse(currentLocation).path;
  final expectedPath = Uri.parse(expectedLocation).path;
  return currentPath == expectedPath;
}

Future<bool> confirmOnboardingExitIfNeeded({
  required BuildContext context,
  required WidgetRef ref,
  required String destinationLocation,
}) async {
  final state = ref.read(onboardingFlowProvider);
  if (!state.isActive || state.currentStep == null) {
    return true;
  }

  final expectedLocation = resolveOnboardingLocation(state);
  if (_matchesLocation(destinationLocation, expectedLocation)) {
    return true;
  }

  final shouldExit = await _showOnboardingExitDialog(context);
  if (!shouldExit) {
    return false;
  }

  await ref.read(onboardingFlowProvider.notifier).exitGuide();
  return true;
}

Future<bool> _showOnboardingExitDialog(BuildContext context) async {
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Exit guide?'),
          content: const Text('Would you like to exit the guide steps?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Stay'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Exit'),
            ),
          ],
        ),
      ) ??
      false;
}
