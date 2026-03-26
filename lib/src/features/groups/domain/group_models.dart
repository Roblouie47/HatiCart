class GroupSummary {
  const GroupSummary({
    required this.id,
    required this.name,
    required this.description,
    required this.memberCount,
    required this.unsettledTotal,
    required this.recentExpenseCount,
  });

  final String id;
  final String name;
  final String? description;
  final int memberCount;
  final double unsettledTotal;
  final int recentExpenseCount;
}

class GroupMemberOption {
  const GroupMemberOption({
    required this.id,
    required this.name,
    required this.isCurrentUser,
  });

  final String id;
  final String name;
  final bool isCurrentUser;
}

class GroupEditorState {
  const GroupEditorState({
    required this.id,
    required this.name,
    required this.description,
    required this.members,
  });

  final String id;
  final String name;
  final String? description;
  final List<GroupMemberOption> members;
}

class GroupExpenseView {
  const GroupExpenseView({
    required this.id,
    required this.groupId,
    required this.title,
    required this.category,
    required this.payerName,
    required this.payerMemberId,
    required this.totalAmount,
    required this.splitType,
    required this.notes,
    required this.expenseDate,
    required this.isSettled,
    required this.outstandingAmount,
  });

  final String id;
  final String groupId;
  final String title;
  final String category;
  final String payerName;
  final String payerMemberId;
  final double totalAmount;
  final String splitType;
  final String? notes;
  final DateTime expenseDate;
  final bool isSettled;
  final double outstandingAmount;
}

class ExpenseSplitView {
  const ExpenseSplitView({
    required this.id,
    required this.memberId,
    required this.memberName,
    required this.amountOwed,
    required this.percentage,
    required this.isSettled,
  });

  final String id;
  final String memberId;
  final String memberName;
  final double amountOwed;
  final double? percentage;
  final bool isSettled;
}

class ExpenseDetailView {
  const ExpenseDetailView({required this.expense, required this.splits});

  final GroupExpenseView expense;
  final List<ExpenseSplitView> splits;
}

class BalanceSummary {
  const BalanceSummary({
    required this.debtorMemberId,
    required this.debtorName,
    required this.creditorMemberId,
    required this.creditorName,
    required this.amount,
  });

  final String debtorMemberId;
  final String debtorName;
  final String creditorMemberId;
  final String creditorName;
  final double amount;
}

class ReminderView {
  const ReminderView({
    required this.id,
    required this.title,
    required this.body,
    required this.dueAt,
    required this.notificationsEnabled,
    required this.isCompleted,
    required this.expenseTitle,
  });

  final String id;
  final String title;
  final String? body;
  final DateTime dueAt;
  final bool notificationsEnabled;
  final bool isCompleted;
  final String? expenseTitle;
}
