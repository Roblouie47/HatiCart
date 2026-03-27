class HouseholdPermissionSettings {
  const HouseholdPermissionSettings({
    this.membersCanEditSharedPrices = false,
    this.membersCanEditSharedLists = true,
    this.membersCanEditSharedExpenses = true,
  });

  final bool membersCanEditSharedPrices;
  final bool membersCanEditSharedLists;
  final bool membersCanEditSharedExpenses;

  HouseholdPermissionSettings copyWith({
    bool? membersCanEditSharedPrices,
    bool? membersCanEditSharedLists,
    bool? membersCanEditSharedExpenses,
  }) {
    return HouseholdPermissionSettings(
      membersCanEditSharedPrices:
          membersCanEditSharedPrices ?? this.membersCanEditSharedPrices,
      membersCanEditSharedLists:
          membersCanEditSharedLists ?? this.membersCanEditSharedLists,
      membersCanEditSharedExpenses:
          membersCanEditSharedExpenses ?? this.membersCanEditSharedExpenses,
    );
  }
}

class GroupBudgetConfig {
  const GroupBudgetConfig({
    required this.amount,
    required this.period,
    this.updatedAt,
  });

  final double amount;
  final String period;
  final DateTime? updatedAt;

  bool get isValid =>
      amount > 0 && const {'day', 'week', 'month', 'year'}.contains(period);

  String get periodLabel => switch (period) {
    'day' => 'Daily budget',
    'week' => 'Weekly budget',
    'month' => 'Monthly budget',
    'year' => 'Yearly budget',
    _ => 'Budget',
  };

  String get shortPeriodLabel => switch (period) {
    'day' => 'Day',
    'week' => 'Week',
    'month' => 'Month',
    'year' => 'Year',
    _ => 'Budget',
  };

  GroupBudgetConfig copyWith({
    double? amount,
    String? period,
    DateTime? updatedAt,
  }) {
    return GroupBudgetConfig(
      amount: amount ?? this.amount,
      period: period ?? this.period,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class GroupAccess {
  const GroupAccess({
    required this.role,
    required this.isCloud,
    this.settings = const HouseholdPermissionSettings(),
  });

  final String role;
  final bool isCloud;
  final HouseholdPermissionSettings settings;

  bool get isAdmin => role == 'owner' || role == 'admin';
  String get roleLabel => isAdmin ? 'Admin' : 'Member';
  bool get canManageGroup => isAdmin;
  bool get canManageMembers => isAdmin;
  bool get canManageInvites => isCloud && isAdmin;
  bool get canEditSharedPrices =>
      isAdmin || settings.membersCanEditSharedPrices;
  bool get canEditSharedLists => isAdmin || settings.membersCanEditSharedLists;
  bool get canEditSharedExpenses =>
      isAdmin || settings.membersCanEditSharedExpenses;
}

class GroupSummary {
  const GroupSummary({
    required this.id,
    required this.name,
    required this.description,
    required this.memberCount,
    required this.unsettledTotal,
    required this.recentExpenseCount,
    this.budget,
    this.isCloud = false,
    this.access = const GroupAccess(role: 'admin', isCloud: false),
    this.isArchived = false,
  });

  final String id;
  final String name;
  final String? description;
  final int memberCount;
  final double unsettledTotal;
  final int recentExpenseCount;
  final GroupBudgetConfig? budget;
  final bool isCloud;
  final GroupAccess access;
  final bool isArchived;

  String get roleLabel => access.roleLabel;
  String get role => access.role;
  HouseholdPermissionSettings get settings => access.settings;
  bool get canManageGroup => access.canManageGroup;
  bool get canManageMembers => access.canManageMembers;
  bool get canManageInvites => access.canManageInvites;
  bool get canEditSharedPrices => access.canEditSharedPrices;
  bool get canEditSharedLists => access.canEditSharedLists;
  bool get canEditSharedExpenses => access.canEditSharedExpenses;
  bool get hasBudget => budget?.isValid == true;
}

class GroupMemberOption {
  const GroupMemberOption({
    required this.id,
    required this.name,
    required this.isCurrentUser,
    this.email,
    this.role = 'member',
    this.isOwner = false,
  });

  final String id;
  final String name;
  final bool isCurrentUser;
  final String? email;
  final String role;
  final bool isOwner;

  bool get isAdmin => role == 'owner' || role == 'admin';
  String get roleLabel => isAdmin ? 'Admin' : 'Member';
}

class GroupEditorState {
  const GroupEditorState({
    required this.id,
    required this.name,
    required this.description,
    required this.members,
    this.isCloud = false,
    this.canInvite = false,
    this.access = const GroupAccess(role: 'admin', isCloud: false),
    this.settings = const HouseholdPermissionSettings(),
  });

  final String id;
  final String name;
  final String? description;
  final List<GroupMemberOption> members;
  final bool isCloud;
  final bool canInvite;
  final GroupAccess access;
  final HouseholdPermissionSettings settings;

  bool get canManageMembers => access.canManageMembers;
  bool get canManageGroup => access.canManageGroup;
  bool get canEditSharedPrices => access.canEditSharedPrices;
  bool get canEditSharedLists => access.canEditSharedLists;
  bool get canEditSharedExpenses => access.canEditSharedExpenses;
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
    this.isCloud = false,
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
  final bool isCloud;
}

class GroupBudgetStatus {
  const GroupBudgetStatus({
    required this.config,
    required this.usedAmount,
    required this.periodStart,
    required this.periodEnd,
  });

  final GroupBudgetConfig config;
  final double usedAmount;
  final DateTime periodStart;
  final DateTime periodEnd;

  double get totalAmount => config.amount;
  String get period => config.period;
  String get periodLabel => config.periodLabel;
  String get shortPeriodLabel => config.shortPeriodLabel;
  double get remainingAmount => usedAmount >= totalAmount
      ? 0
      : ((totalAmount - usedAmount) * 100).round() / 100;
  double get progress =>
      totalAmount <= 0 ? 0 : (usedAmount / totalAmount).clamp(0.0, 1.0);
  bool get isOverBudget => usedAmount > totalAmount + 0.01;

  static GroupBudgetStatus fromExpenses(
    GroupBudgetConfig config,
    List<GroupExpenseView> expenses, {
    DateTime? now,
  }) {
    final reference = now ?? DateTime.now();
    final window = _BudgetWindow.from(reference, config.period);
    final used = expenses
        .where(
          (expense) =>
              !expense.expenseDate.isBefore(window.start) &&
              expense.expenseDate.isBefore(window.end),
        )
        .fold<double>(0, (sum, expense) => sum + expense.totalAmount);

    return GroupBudgetStatus(
      config: config,
      usedAmount: ((used * 100).round() / 100),
      periodStart: window.start,
      periodEnd: window.end,
    );
  }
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
    required this.debtorIsCurrentUser,
    required this.creditorMemberId,
    required this.creditorName,
    required this.creditorIsCurrentUser,
    required this.amount,
  });

  final String debtorMemberId;
  final String debtorName;
  final bool debtorIsCurrentUser;
  final String creditorMemberId;
  final String creditorName;
  final bool creditorIsCurrentUser;
  final double amount;

  bool get involvesCurrentUser => debtorIsCurrentUser || creditorIsCurrentUser;

  String get plainLanguageLabel {
    final debtor = debtorIsCurrentUser ? 'You' : debtorName;
    final creditor = creditorIsCurrentUser ? 'you' : creditorName;
    return '$debtor owes $creditor';
  }
}

class ReminderView {
  const ReminderView({
    required this.id,
    required this.groupId,
    required this.title,
    required this.body,
    required this.kind,
    required this.recurrenceRule,
    required this.categoryHint,
    required this.amountHint,
    required this.payerMemberId,
    required this.payerName,
    required this.splitTypeHint,
    required this.dueAt,
    required this.notificationsEnabled,
    required this.isCompleted,
    required this.expenseTitle,
  });

  final String id;
  final String groupId;
  final String title;
  final String? body;
  final String kind;
  final String? recurrenceRule;
  final String? categoryHint;
  final double? amountHint;
  final String? payerMemberId;
  final String? payerName;
  final String? splitTypeHint;
  final DateTime dueAt;
  final bool notificationsEnabled;
  final bool isCompleted;
  final String? expenseTitle;

  bool get isRecurringBill => kind == 'recurring_bill';
  bool get isBalanceReminder => kind == 'balance';
  bool get isRestockReminder => kind == 'restock';
}

class PaymentHistoryView {
  const PaymentHistoryView({
    required this.id,
    required this.groupId,
    required this.expenseId,
    required this.fromMemberName,
    required this.toMemberName,
    required this.amount,
    required this.paidAt,
    required this.notes,
    required this.expenseTitle,
    this.isCloud = false,
  });

  final String id;
  final String groupId;
  final String? expenseId;
  final String fromMemberName;
  final String toMemberName;
  final double amount;
  final DateTime paidAt;
  final String? notes;
  final String? expenseTitle;
  final bool isCloud;
}

class PaymentFairnessSuggestion {
  const PaymentFairnessSuggestion({
    required this.groupId,
    required this.recommendedMemberId,
    required this.recommendedMemberName,
    required this.reason,
    required this.recentExpenseCount,
    required this.highestRecentPayerCount,
    required this.recommendedRecentPayerCount,
    required this.lastPayerName,
    required this.lastPayerStreak,
  });

  final String groupId;
  final String recommendedMemberId;
  final String recommendedMemberName;
  final String reason;
  final int recentExpenseCount;
  final int highestRecentPayerCount;
  final int recommendedRecentPayerCount;
  final String? lastPayerName;
  final int lastPayerStreak;

  String get headline => '$recommendedMemberName should pay next';
}

class HouseholdActivityView {
  const HouseholdActivityView({
    required this.id,
    required this.groupId,
    required this.type,
    required this.actorName,
    required this.title,
    required this.occurredAt,
    this.amount,
    this.isCloud = false,
  });

  final String id;
  final String groupId;
  final String type;
  final String actorName;
  final String? title;
  final DateTime occurredAt;
  final double? amount;
  final bool isCloud;

  String get message {
    final actor = actorName.trim().isEmpty ? 'Someone' : actorName.trim();
    final label = title?.trim();
    switch (type) {
      case 'household_created':
        return '$actor created the household';
      case 'member_joined':
        return '$actor joined the household';
      case 'shared_price_added':
        return '$actor added ${label ?? 'a shared price'}';
      case 'shared_price_updated':
        return '$actor changed ${label ?? 'a shared price'}';
      case 'shared_list_created':
        return '$actor created ${label ?? 'a shared list'}';
      case 'expense_added':
        return '$actor added ${label ?? 'a shared expense'}';
      case 'payment_settled':
        return '$actor settled ${label ?? 'a payment'}';
      case 'member_role_changed':
        return '$actor changed ${label ?? 'a member role'}';
      case 'household_settings_updated':
        return '$actor updated household permissions';
      default:
        return label?.isNotEmpty == true
            ? label!
            : '$actor updated the household';
    }
  }
}

class AnnualFootprintMonth {
  const AnnualFootprintMonth({
    required this.month,
    required this.groceryEntriesAdded,
    required this.sharedPriceUpdates,
    required this.sharedExpensesAdded,
    required this.settlementsCompleted,
    required this.membersJoined,
    required this.listsCreated,
    required this.totalHouseholdSpending,
  });

  final int month;
  final int groceryEntriesAdded;
  final int sharedPriceUpdates;
  final int sharedExpensesAdded;
  final int settlementsCompleted;
  final int membersJoined;
  final int listsCreated;
  final double totalHouseholdSpending;

  int get totalActivityCount =>
      groceryEntriesAdded +
      sharedPriceUpdates +
      sharedExpensesAdded +
      settlementsCompleted +
      membersJoined +
      listsCreated;

  bool get hasActivity =>
      totalActivityCount > 0 || totalHouseholdSpending > 0.01;
}

class AnnualFootprintSummary {
  const AnnualFootprintSummary({
    required this.year,
    required this.months,
    required this.groceryEntriesAdded,
    required this.sharedPriceUpdates,
    required this.sharedExpensesAdded,
    required this.settlementsCompleted,
    required this.membersJoined,
    required this.listsCreated,
    required this.totalHouseholdSpending,
    this.topExpenseCategory,
    this.topExpenseCategorySpend = 0,
    this.peakSpendMonth,
    this.peakSpendMonthTotal = 0,
  });

  final int year;
  final List<AnnualFootprintMonth> months;
  final int groceryEntriesAdded;
  final int sharedPriceUpdates;
  final int sharedExpensesAdded;
  final int settlementsCompleted;
  final int membersJoined;
  final int listsCreated;
  final double totalHouseholdSpending;
  final String? topExpenseCategory;
  final double topExpenseCategorySpend;
  final int? peakSpendMonth;
  final double peakSpendMonthTotal;

  int get activeMonthCount => months.where((month) => month.hasActivity).length;
}

class _BudgetWindow {
  const _BudgetWindow({required this.start, required this.end});

  final DateTime start;
  final DateTime end;

  factory _BudgetWindow.from(DateTime reference, String period) {
    final normalized = DateTime(reference.year, reference.month, reference.day);
    switch (period) {
      case 'day':
        return _BudgetWindow(
          start: normalized,
          end: normalized.add(const Duration(days: 1)),
        );
      case 'week':
        final weekdayOffset = normalized.weekday - DateTime.monday;
        final start = normalized.subtract(Duration(days: weekdayOffset));
        return _BudgetWindow(
          start: start,
          end: start.add(const Duration(days: 7)),
        );
      case 'year':
        final start = DateTime(reference.year);
        return _BudgetWindow(start: start, end: DateTime(reference.year + 1));
      case 'month':
      default:
        final start = DateTime(reference.year, reference.month);
        return _BudgetWindow(
          start: start,
          end: DateTime(reference.year, reference.month + 1),
        );
    }
  }
}
