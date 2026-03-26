import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/navigation/app_scaffold.dart';
import '../features/dashboard/presentation/dashboard_screen.dart';
import '../features/grocery/presentation/budget_estimator_screen.dart';
import '../features/grocery/presentation/grocery_entry_form_screen.dart';
import '../features/grocery/presentation/grocery_list_builder_screen.dart';
import '../features/grocery/presentation/grocery_screen.dart';
import '../features/grocery/presentation/store_comparison_screen.dart';
import '../features/groups/presentation/add_expense_screen.dart';
import '../features/groups/presentation/balances_screen.dart';
import '../features/groups/presentation/create_group_screen.dart';
import '../features/groups/presentation/expense_details_screen.dart';
import '../features/groups/presentation/groups_screen.dart';
import '../features/groups/presentation/reminders_screen.dart';
import '../features/insights/presentation/insights_screen.dart';
import '../features/onboarding/presentation/bootstrap_gate_screen.dart';
import '../features/onboarding/presentation/onboarding_screen.dart';
import '../features/settings/presentation/privacy_policy_screen.dart';
import '../features/settings/presentation/settings_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const BootstrapGateScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) {
          return AppScaffold(location: state.uri.toString(), child: child);
        },
        routes: [
          GoRoute(
            path: '/dashboard',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: DashboardScreen()),
          ),
          GoRoute(
            path: '/grocery',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: GroceryScreen()),
          ),
          GoRoute(
            path: '/groups',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: GroupsScreen()),
          ),
          GoRoute(
            path: '/insights',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: InsightsScreen()),
          ),
          GoRoute(
            path: '/settings',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: SettingsScreen()),
          ),
        ],
      ),
      GoRoute(
        path: '/grocery/entry/new',
        builder: (context, state) => const GroceryEntryFormScreen(),
      ),
      GoRoute(
        path: '/grocery/entry/:entryId',
        builder: (context, state) =>
            GroceryEntryFormScreen(entryId: state.pathParameters['entryId']),
      ),
      GoRoute(
        path: '/grocery/compare',
        builder: (context, state) => const StoreComparisonScreen(),
      ),
      GoRoute(
        path: '/grocery/list/new',
        builder: (context, state) => const GroceryListBuilderScreen(),
      ),
      GoRoute(
        path: '/grocery/budget',
        builder: (context, state) => BudgetEstimatorScreen(
          initialListId: state.uri.queryParameters['listId'],
        ),
      ),
      GoRoute(
        path: '/groups/create',
        builder: (context, state) => const CreateGroupScreen(),
      ),
      GoRoute(
        path: '/groups/:groupId/edit',
        builder: (context, state) =>
            CreateGroupScreen(groupId: state.pathParameters['groupId']),
      ),
      GoRoute(
        path: '/groups/:groupId/expense/new',
        builder: (context, state) =>
            AddExpenseScreen(groupId: state.pathParameters['groupId']!),
      ),
      GoRoute(
        path: '/groups/:groupId/expense/:expenseId',
        builder: (context, state) => ExpenseDetailsScreen(
          groupId: state.pathParameters['groupId']!,
          expenseId: state.pathParameters['expenseId']!,
        ),
      ),
      GoRoute(
        path: '/groups/:groupId/balances',
        builder: (context, state) =>
            BalancesScreen(groupId: state.pathParameters['groupId']!),
      ),
      GoRoute(
        path: '/groups/:groupId/reminders',
        builder: (context, state) =>
            RemindersScreen(groupId: state.pathParameters['groupId']!),
      ),
      GoRoute(
        path: '/privacy',
        builder: (context, state) => const PrivacyPolicyScreen(),
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Page not found')),
      body: Center(
        child: FilledButton(
          onPressed: () => context.go('/dashboard'),
          child: const Text('Go to dashboard'),
        ),
      ),
    ),
  );
});
