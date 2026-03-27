import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rxdart/rxdart.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/services/firebase_bootstrap_service.dart';
import '../../auth/application/auth_providers.dart';
import '../data/cloud_household_repository.dart';
import '../../grocery/application/grocery_providers.dart';
import '../data/expense_repository.dart';
import '../data/household_repository.dart';
import '../domain/group_models.dart';

final localExpenseRepositoryProvider = Provider<ExpenseRepository>((ref) {
  return ExpenseRepository(
    ref.watch(databaseProvider),
    ref.watch(idGeneratorProvider),
  );
});

final cloudHouseholdRepositoryProvider = Provider<CloudHouseholdRepository>((
  ref,
) {
  return CloudHouseholdRepository(
    ref.watch(authRepositoryProvider),
    ref.watch(firebaseBootstrapServiceProvider),
  );
});

final expenseRepositoryProvider = Provider<HouseholdRepository>((ref) {
  return HouseholdRepository(
    localRepository: ref.watch(localExpenseRepositoryProvider),
    cloudRepository: ref.watch(cloudHouseholdRepositoryProvider),
  );
});

final groupSummariesProvider = StreamProvider<List<GroupSummary>>((ref) {
  return ref.watch(expenseRepositoryProvider).watchGroups();
});

final groupMembersProvider =
    StreamProvider.family<List<GroupMemberOption>, String>((ref, groupId) {
      return ref.watch(expenseRepositoryProvider).watchMembers(groupId);
    });

final groupEditorProvider = FutureProvider.family<GroupEditorState?, String>((
  ref,
  groupId,
) {
  return ref.watch(expenseRepositoryProvider).getGroupEditorState(groupId);
});

final groupExpensesProvider =
    StreamProvider.family<List<GroupExpenseView>, String>((ref, groupId) {
      return ref.watch(expenseRepositoryProvider).watchExpenses(groupId);
    });

final allExpensesProvider = StreamProvider<List<GroupExpenseView>>((ref) {
  return ref.watch(expenseRepositoryProvider).watchAllExpenses();
});

final expenseDetailProvider = StreamProvider.family<ExpenseDetailView?, String>(
  (ref, expenseId) {
    return ref.watch(expenseRepositoryProvider).watchExpenseDetail(expenseId);
  },
);

final groupBalancesProvider =
    StreamProvider.family<List<BalanceSummary>, String>((ref, groupId) {
      return ref.watch(expenseRepositoryProvider).watchBalances(groupId);
    });

final allBalanceSummariesProvider = StreamProvider<List<BalanceSummary>>((ref) {
  return ref.watch(expenseRepositoryProvider).watchAllBalances();
});

final groupRemindersProvider =
    StreamProvider.family<List<ReminderView>, String>((ref, groupId) {
      return ref.watch(expenseRepositoryProvider).watchReminders(groupId);
    });

final groupPaymentHistoryProvider =
    StreamProvider.family<List<PaymentHistoryView>, String>((ref, groupId) {
      return ref.watch(expenseRepositoryProvider).watchPaymentHistory(groupId);
    });

final expensePaymentHistoryProvider =
    StreamProvider.family<List<PaymentHistoryView>, String>((ref, expenseId) {
      return ref
          .watch(expenseRepositoryProvider)
          .watchExpensePaymentHistory(expenseId);
    });

final reminderTemplateProvider =
    FutureProvider.family<ReminderView?, String>((ref, reminderId) {
      return ref.watch(expenseRepositoryProvider).getReminderById(reminderId);
    });

final annualFootprintProvider =
    StreamProvider.family<List<AnnualFootprintSummary>, String>((ref, groupId) {
      return ref.watch(expenseRepositoryProvider).watchAnnualFootprints(groupId);
    });

final householdActivityProvider =
    StreamProvider.family<List<HouseholdActivityView>, String>((ref, groupId) {
      return ref.watch(expenseRepositoryProvider).watchActivity(groupId);
    });

final groupFairnessSuggestionProvider =
    StreamProvider.family<PaymentFairnessSuggestion?, String>((ref, groupId) {
      final repository = ref.watch(expenseRepositoryProvider);
      return Rx.combineLatest2(
        repository.watchExpenses(groupId),
        repository.watchMembers(groupId),
        (List<GroupExpenseView> expenses, List<GroupMemberOption> members) =>
            _buildFairnessSuggestion(
              groupId: groupId,
              expenses: expenses,
              members: members,
            ),
      );
    });

PaymentFairnessSuggestion? _buildFairnessSuggestion({
  required String groupId,
  required List<GroupExpenseView> expenses,
  required List<GroupMemberOption> members,
}) {
  if (members.length < 2 || expenses.isEmpty) {
    return null;
  }

  final recentExpenses = [...expenses]
    ..sort((a, b) => b.expenseDate.compareTo(a.expenseDate));
  final recentWindow = recentExpenses.take(6).toList();
  if (recentWindow.isEmpty) {
    return null;
  }

  final recentCounts = {for (final member in members) member.id: 0};
  final lastPaidAt = <String, DateTime?>{for (final member in members) member.id: null};

  for (final expense in recentWindow) {
    if (!recentCounts.containsKey(expense.payerMemberId)) {
      continue;
    }
    recentCounts[expense.payerMemberId] = recentCounts[expense.payerMemberId]! + 1;
    lastPaidAt[expense.payerMemberId] = expense.expenseDate;
  }

  final rankedMembers = [...members]
    ..sort((a, b) {
      final payerCountCompare =
          (recentCounts[a.id] ?? 0).compareTo(recentCounts[b.id] ?? 0);
      if (payerCountCompare != 0) {
        return payerCountCompare;
      }

      final aLastPaid = lastPaidAt[a.id];
      final bLastPaid = lastPaidAt[b.id];
      if (aLastPaid == null && bLastPaid != null) {
        return -1;
      }
      if (aLastPaid != null && bLastPaid == null) {
        return 1;
      }
      if (aLastPaid != null && bLastPaid != null) {
        final dateCompare = aLastPaid.compareTo(bLastPaid);
        if (dateCompare != 0) {
          return dateCompare;
        }
      }
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

  final recommended = rankedMembers.first;
  final latestPayerId = recentWindow.first.payerMemberId;
  final latestPayerName = recentWindow.first.payerName;
  var latestPayerStreak = 0;
  for (final expense in recentWindow) {
    if (expense.payerMemberId != latestPayerId) {
      break;
    }
    latestPayerStreak += 1;
  }

  final highestRecentPayerCount = recentCounts.values.fold<int>(
    0,
    (current, value) => value > current ? value : current,
  );
  final recommendedRecentPayerCount = recentCounts[recommended.id] ?? 0;

  final reason = latestPayerId != recommended.id && latestPayerStreak >= 2
      ? '$latestPayerName paid the last $latestPayerStreak shared expenses.'
      : recommendedRecentPayerCount == 0
      ? '${recommended.name} has not paid in the last ${recentWindow.length} expenses.'
      : highestRecentPayerCount - recommendedRecentPayerCount >= 1
      ? '${recommended.name} has paid least in the last ${recentWindow.length}.'
      : '${recommended.name} has gone longest without paying.';

  return PaymentFairnessSuggestion(
    groupId: groupId,
    recommendedMemberId: recommended.id,
    recommendedMemberName: recommended.name,
    reason: reason,
    recentExpenseCount: recentWindow.length,
    highestRecentPayerCount: highestRecentPayerCount,
    recommendedRecentPayerCount: recommendedRecentPayerCount,
    lastPayerName: latestPayerName,
    lastPayerStreak: latestPayerStreak,
  );
}
