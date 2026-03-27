import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../settings/application/settings_provider.dart';

final onboardingFlowProvider =
    NotifierProvider<OnboardingFlowController, OnboardingFlowState>(
      OnboardingFlowController.new,
    );

class OnboardingFlowController extends Notifier<OnboardingFlowState> {
  SettingsController get _settingsController =>
      ref.read(settingsControllerProvider);

  @override
  OnboardingFlowState build() => const OnboardingFlowState();

  String start() {
    state = const OnboardingFlowState(isActive: true, currentIndex: 0);
    return resolveOnboardingLocation(state);
  }

  Future<String?> next() async {
    if (!state.isActive) {
      return null;
    }
    if (state.isLastStep) {
      await complete();
      return null;
    }
    state = state.copyWith(
      currentIndex: state.currentIndex + 1,
      visibleTargetId: null,
    );
    return resolveOnboardingLocation(state);
  }

  String? back() {
    if (!state.isActive || state.currentIndex == 0) {
      return null;
    }
    state = state.copyWith(
      currentIndex: state.currentIndex - 1,
      visibleTargetId: null,
    );
    return resolveOnboardingLocation(state);
  }

  Future<void> skip() async {
    await complete();
  }

  Future<void> exitGuide() async {
    await complete();
  }

  Future<void> complete() async {
    state = const OnboardingFlowState();
    await _settingsController.update(onboardingCompleted: true);
  }

  void registerVisibleTarget(String targetId) {
    if (!state.isActive || state.currentStep?.targetId != targetId) {
      return;
    }
    if (state.visibleTargetId == targetId) {
      return;
    }
    state = state.copyWith(visibleTargetId: targetId);
  }

  Future<void> recordAction(String actionId, {String? createdGroupId}) async {
    await advanceForAction(actionId, createdGroupId: createdGroupId);
  }

  Future<String?> advanceForAction(
    String actionId, {
    String? createdGroupId,
  }) async {
    if (!state.isActive) {
      return null;
    }

    if (createdGroupId != null && createdGroupId.trim().isNotEmpty) {
      state = state.copyWith(createdGroupId: createdGroupId);
    }

    if (state.currentStep?.completionAction != actionId) {
      return null;
    }

    return next();
  }
}

@immutable
class OnboardingFlowState {
  const OnboardingFlowState({
    this.isActive = false,
    this.currentIndex = 0,
    this.createdGroupId,
    this.visibleTargetId,
  });

  final bool isActive;
  final int currentIndex;
  final String? createdGroupId;
  final String? visibleTargetId;

  OnboardingStep? get currentStep =>
      isActive ? onboardingSteps[currentIndex] : null;
  bool get isLastStep => currentIndex >= onboardingSteps.length - 1;
  int get totalSteps => onboardingSteps.length;
  bool get isCurrentTargetVisible =>
      currentStep != null && currentStep!.targetId == visibleTargetId;

  OnboardingFlowState copyWith({
    bool? isActive,
    int? currentIndex,
    String? createdGroupId,
    String? visibleTargetId,
    bool clearCreatedGroupId = false,
    bool clearVisibleTargetId = false,
  }) {
    return OnboardingFlowState(
      isActive: isActive ?? this.isActive,
      currentIndex: currentIndex ?? this.currentIndex,
      createdGroupId: clearCreatedGroupId
          ? null
          : createdGroupId ?? this.createdGroupId,
      visibleTargetId: clearVisibleTargetId
          ? null
          : visibleTargetId ?? this.visibleTargetId,
    );
  }
}

class OnboardingStepIds {
  const OnboardingStepIds._();

  static const dashboardOverview = 'dashboard-overview';
  static const dashboardAddPrice = 'dashboard-add-price';
  static const groceryEntrySave = 'grocery-entry-save';
  static const groupsCreate = 'groups-create';
  static const groupsCreateSave = 'groups-create-save';
  static const groupExpenseSave = 'group-expense-save';
  static const balancesSummary = 'balances-summary';
  static const dashboardSummary = 'dashboard-summary';
}

class OnboardingActionIds {
  const OnboardingActionIds._();

  static const tapAddPrice = 'tap-add-price';
  static const savePrice = 'save-price';
  static const tapCreateGroup = 'tap-create-group';
  static const saveGroup = 'save-group';
  static const saveExpense = 'save-expense';
}

enum OnboardingRouteKey {
  dashboard,
  groceryEntryNew,
  groups,
  groupCreate,
  groupExpenseNew,
  groupBalances,
}

@immutable
class OnboardingStep {
  const OnboardingStep({
    required this.routeKey,
    required this.targetId,
    required this.title,
    required this.instruction,
    required this.icon,
    this.completionAction,
    this.actionCue,
  });

  final OnboardingRouteKey routeKey;
  final String targetId;
  final String title;
  final String instruction;
  final IconData icon;
  final String? completionAction;
  final String? actionCue;
}

String resolveOnboardingLocation(OnboardingFlowState state) {
  final step = state.currentStep;
  if (step == null) {
    return '/dashboard';
  }

  switch (step.routeKey) {
    case OnboardingRouteKey.dashboard:
      return '/dashboard';
    case OnboardingRouteKey.groceryEntryNew:
      return '/grocery/entry/new';
    case OnboardingRouteKey.groups:
      return '/groups';
    case OnboardingRouteKey.groupCreate:
      return '/groups/create';
    case OnboardingRouteKey.groupExpenseNew:
      final groupId = state.createdGroupId;
      return groupId == null ? '/groups' : '/groups/$groupId/expense/new';
    case OnboardingRouteKey.groupBalances:
      final groupId = state.createdGroupId;
      return groupId == null ? '/groups' : '/groups/$groupId/balances';
  }
}

const onboardingSteps = [
  OnboardingStep(
    routeKey: OnboardingRouteKey.dashboard,
    targetId: OnboardingStepIds.dashboardOverview,
    title: 'Welcome',
    instruction: 'This is your home dashboard.',
    icon: Icons.home_outlined,
  ),
  OnboardingStep(
    routeKey: OnboardingRouteKey.dashboard,
    targetId: OnboardingStepIds.dashboardAddPrice,
    title: 'Tap Add Price',
    instruction: 'Open the price form.',
    icon: Icons.add_circle_outline,
    completionAction: OnboardingActionIds.tapAddPrice,
    actionCue: 'Tap the highlighted button',
  ),
  OnboardingStep(
    routeKey: OnboardingRouteKey.groceryEntryNew,
    targetId: OnboardingStepIds.groceryEntrySave,
    title: 'Save a price',
    instruction: 'Enter one product and tap Save.',
    icon: Icons.receipt_long_outlined,
    completionAction: OnboardingActionIds.savePrice,
    actionCue: 'Save your first grocery price',
  ),
  OnboardingStep(
    routeKey: OnboardingRouteKey.groups,
    targetId: OnboardingStepIds.groupsCreate,
    title: 'Create a household',
    instruction: 'Start your first shared group.',
    icon: Icons.groups_outlined,
    completionAction: OnboardingActionIds.tapCreateGroup,
    actionCue: 'Tap the highlighted button',
  ),
  OnboardingStep(
    routeKey: OnboardingRouteKey.groupCreate,
    targetId: OnboardingStepIds.groupsCreateSave,
    title: 'Save household',
    instruction: 'Name it, then save.',
    icon: Icons.save_outlined,
    completionAction: OnboardingActionIds.saveGroup,
    actionCue: 'Create the household',
  ),
  OnboardingStep(
    routeKey: OnboardingRouteKey.groupExpenseNew,
    targetId: OnboardingStepIds.groupExpenseSave,
    title: 'Add expense',
    instruction: 'Save one shared expense.',
    icon: Icons.account_balance_wallet_outlined,
    completionAction: OnboardingActionIds.saveExpense,
    actionCue: 'Use any amount you want',
  ),
  OnboardingStep(
    routeKey: OnboardingRouteKey.groupBalances,
    targetId: OnboardingStepIds.balancesSummary,
    title: 'Check balances',
    instruction: 'This is where debts appear.',
    icon: Icons.balance_outlined,
  ),
  OnboardingStep(
    routeKey: OnboardingRouteKey.dashboard,
    targetId: OnboardingStepIds.dashboardSummary,
    title: 'Back home',
    instruction: 'Your dashboard keeps everything updated.',
    icon: Icons.dashboard_outlined,
  ),
];
