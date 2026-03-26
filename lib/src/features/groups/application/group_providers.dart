import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../../grocery/application/grocery_providers.dart';
import '../data/expense_repository.dart';
import '../domain/group_models.dart';

final expenseRepositoryProvider = Provider<ExpenseRepository>((ref) {
  return ExpenseRepository(
    ref.watch(databaseProvider),
    ref.watch(idGeneratorProvider),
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

final groupRemindersProvider =
    StreamProvider.family<List<ReminderView>, String>((ref, groupId) {
      return ref.watch(expenseRepositoryProvider).watchReminders(groupId);
    });
