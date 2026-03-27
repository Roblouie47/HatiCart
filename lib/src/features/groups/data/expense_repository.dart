import 'dart:math';

import 'package:collection/collection.dart';
import 'package:drift/drift.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/utils/id_generator.dart';
import '../../../core/utils/reminder_schedule.dart';
import '../domain/group_models.dart';

class ExpenseRepository {
  ExpenseRepository(this._db, this._ids);

  final AppDatabase _db;
  final IdGenerator _ids;

  Stream<List<GroupSummary>> watchGroups() {
    return _db
        .customSelect(
          'SELECT 1 AS trigger',
          readsFrom: {
            _db.householdGroups,
            _db.groupMembers,
            _db.expenses,
            _db.expenseSplits,
          },
        )
        .watch()
        .asyncMap((_) => _loadGroups());
  }

  Stream<List<GroupMemberOption>> watchMembers(String groupId) {
    return (_db.select(_db.groupMembers)
          ..where((tbl) => tbl.groupId.equals(groupId))
          ..orderBy([(tbl) => OrderingTerm.asc(tbl.displayName)]))
        .watch()
        .map(
          (rows) => rows
              .map(
                (member) => GroupMemberOption(
                  id: member.id,
                  name: member.displayName,
                  isCurrentUser: member.isCurrentUser,
                  role: _normalizeLocalRole(
                    member.role,
                    isCurrentUser: member.isCurrentUser,
                  ),
                ),
              )
              .toList(),
        );
  }

  Stream<List<GroupExpenseView>> watchExpenses(String groupId) {
    return _db
        .customSelect(
          'SELECT 1 AS trigger',
          readsFrom: {_db.expenses, _db.groupMembers, _db.expenseSplits},
        )
        .watch()
        .asyncMap((_) => _loadExpenses(groupId: groupId));
  }

  Stream<List<GroupExpenseView>> watchAllExpenses() {
    return _db
        .customSelect(
          'SELECT 1 AS trigger',
          readsFrom: {_db.expenses, _db.groupMembers, _db.expenseSplits},
        )
        .watch()
        .asyncMap((_) => _loadExpenses());
  }

  Stream<ExpenseDetailView?> watchExpenseDetail(String expenseId) {
    return _db
        .customSelect(
          'SELECT 1 AS trigger',
          readsFrom: {_db.expenses, _db.groupMembers, _db.expenseSplits},
        )
        .watch()
        .asyncMap((_) => _loadExpenseDetail(expenseId));
  }

  Stream<List<BalanceSummary>> watchBalances(String groupId) {
    return _db
        .customSelect(
          'SELECT 1 AS trigger',
          readsFrom: {_db.expenses, _db.expenseSplits, _db.groupMembers},
        )
        .watch()
        .asyncMap((_) => _loadBalances(groupId));
  }

  Stream<List<BalanceSummary>> watchAllBalances() {
    return _db
        .customSelect(
          'SELECT 1 AS trigger',
          readsFrom: {_db.expenses, _db.expenseSplits, _db.groupMembers},
        )
        .watch()
        .asyncMap((_) => _loadAllBalances());
  }

  Stream<List<ReminderView>> watchReminders(String groupId) {
    return _db
        .customSelect(
          'SELECT 1 AS trigger',
          readsFrom: {_db.reminders, _db.expenses, _db.groupMembers},
        )
        .watch()
        .asyncMap((_) => _loadReminders(groupId));
  }

  Stream<List<PaymentHistoryView>> watchPaymentHistory(String groupId) {
    return _db
        .customSelect(
          'SELECT 1 AS trigger',
          readsFrom: {_db.paymentRecords, _db.groupMembers, _db.expenses},
        )
        .watch()
        .asyncMap((_) => _loadPaymentHistory(groupId: groupId));
  }

  Stream<List<PaymentHistoryView>> watchExpensePaymentHistory(
    String expenseId,
  ) {
    return _db
        .customSelect(
          'SELECT 1 AS trigger',
          readsFrom: {_db.paymentRecords, _db.groupMembers, _db.expenses},
        )
        .watch()
        .asyncMap((_) => _loadPaymentHistory(expenseId: expenseId));
  }

  Stream<List<AnnualFootprintSummary>> watchAnnualFootprints(String groupId) {
    return _db
        .customSelect(
          'SELECT 1 AS trigger',
          readsFrom: {
            _db.groupMembers,
            _db.expenses,
            _db.paymentRecords,
            _db.groceryPriceEntries,
            _db.groceryLists,
            _db.householdActivityEvents,
          },
        )
        .watch()
        .asyncMap((_) => _loadAnnualFootprints(groupId));
  }

  Stream<List<HouseholdActivityView>> watchActivity(String groupId) {
    return (_db.select(_db.householdActivityEvents)
          ..where((tbl) => tbl.groupId.equals(groupId))
          ..orderBy([(tbl) => OrderingTerm.desc(tbl.occurredAt)]))
        .watch()
        .map(
          (rows) => rows
              .map(
                (row) => HouseholdActivityView(
                  id: row.id,
                  groupId: row.groupId,
                  type: row.type,
                  actorName: row.actorName ?? 'Someone',
                  title: row.title,
                  occurredAt: row.occurredAt,
                  amount: row.amount,
                ),
              )
              .toList(),
        );
  }

  Future<GroupEditorState?> getGroupEditorState(String groupId) async {
    final group =
        await (_db.select(_db.householdGroups)..where(
              (tbl) => tbl.id.equals(groupId) & tbl.isArchived.equals(false),
            ))
            .getSingleOrNull();
    if (group == null) {
      return null;
    }

    final members =
        await (_db.select(_db.groupMembers)
              ..where((tbl) => tbl.groupId.equals(groupId))
              ..orderBy([(tbl) => OrderingTerm.asc(tbl.displayName)]))
            .get();
    final currentUser = members.firstWhereOrNull(
      (member) => member.isCurrentUser,
    );
    final settings = _settingsFromGroup(group);

    return GroupEditorState(
      id: group.id,
      name: group.name,
      description: group.description,
      members: members
          .map(
            (member) => GroupMemberOption(
              id: member.id,
              name: member.displayName,
              isCurrentUser: member.isCurrentUser,
              role: _normalizeLocalRole(
                member.role,
                isCurrentUser: member.isCurrentUser,
              ),
            ),
          )
          .toList(),
      access: GroupAccess(
        role: _normalizeLocalRole(
          currentUser?.role,
          isCurrentUser: currentUser?.isCurrentUser ?? true,
        ),
        isCloud: false,
        settings: settings,
      ),
      settings: settings,
    );
  }

  Future<String> createGroup({
    required String name,
    String? description,
    required List<String> memberNames,
    HouseholdPermissionSettings settings = const HouseholdPermissionSettings(),
  }) async {
    final groupId = _ids.next();
    final now = DateTime.now();
    final normalizedMembers = memberNames
        .map((name) => name.trim())
        .where((name) => name.isNotEmpty)
        .toList();
    final currentUserIndex = normalizedMembers.indexWhere(
      (member) => member.toLowerCase() == 'you',
    );
    final resolvedCurrentUserIndex = currentUserIndex == -1
        ? 0
        : currentUserIndex;

    await _db.transaction(() async {
      await _db
          .into(_db.householdGroups)
          .insert(
            HouseholdGroupsCompanion.insert(
              id: groupId,
              name: name.trim(),
              description: Value(_trimOrNull(description)),
              budgetAmount: const Value.absent(),
              budgetPeriod: const Value.absent(),
              budgetUpdatedAt: const Value.absent(),
              membersCanEditSharedPrices: Value(
                settings.membersCanEditSharedPrices,
              ),
              membersCanEditSharedLists: Value(
                settings.membersCanEditSharedLists,
              ),
              membersCanEditSharedExpenses: Value(
                settings.membersCanEditSharedExpenses,
              ),
              createdAt: now,
            ),
          );

      for (var index = 0; index < normalizedMembers.length; index++) {
        final isCurrentUser = index == resolvedCurrentUserIndex;
        await _db
            .into(_db.groupMembers)
            .insert(
              GroupMembersCompanion.insert(
                id: _ids.next(),
                groupId: groupId,
                displayName: normalizedMembers[index],
                role: Value(isCurrentUser ? 'admin' : 'member'),
                createdAt: now,
                isCurrentUser: Value(isCurrentUser),
              ),
            );
      }

      await _recordActivity(
        groupId: groupId,
        type: 'household_created',
        actorName:
            normalizedMembers.elementAtOrNull(resolvedCurrentUserIndex) ??
            'You',
        title: name.trim(),
        occurredAt: now,
      );
    });
    return groupId;
  }

  Future<ReminderView?> getReminderById(String reminderId) async {
    final reminders = await _loadReminders();
    return reminders.firstWhereOrNull((reminder) => reminder.id == reminderId);
  }

  Future<List<ReminderView>> getAllReminders() => _loadReminders();

  Future<void> updateGroup({
    required String groupId,
    required String name,
    String? description,
    required List<String> newMemberNames,
  }) async {
    await _ensureCanManageGroup(groupId);
    final group = await (_db.select(
      _db.householdGroups,
    )..where((tbl) => tbl.id.equals(groupId))).getSingle();
    final existingMembers = await (_db.select(
      _db.groupMembers,
    )..where((tbl) => tbl.groupId.equals(groupId))).get();
    final existingNames = {
      for (final member in existingMembers)
        member.displayName.trim().toLowerCase(),
    };

    await _db.transaction(() async {
      await (_db.update(
        _db.householdGroups,
      )..where((tbl) => tbl.id.equals(groupId))).write(
        HouseholdGroupsCompanion(
          name: Value(name.trim()),
          description: Value(_trimOrNull(description)),
          colorHex: Value(group.colorHex),
          budgetAmount: Value(group.budgetAmount),
          budgetPeriod: Value(group.budgetPeriod),
          budgetUpdatedAt: Value(group.budgetUpdatedAt),
          membersCanEditSharedPrices: Value(group.membersCanEditSharedPrices),
          membersCanEditSharedLists: Value(group.membersCanEditSharedLists),
          membersCanEditSharedExpenses: Value(
            group.membersCanEditSharedExpenses,
          ),
          isArchived: Value(group.isArchived),
          createdAt: Value(group.createdAt),
        ),
      );

      for (final rawName in newMemberNames) {
        final memberName = rawName.trim();
        if (memberName.isEmpty ||
            existingNames.contains(memberName.toLowerCase())) {
          continue;
        }
        existingNames.add(memberName.toLowerCase());
        await _db
            .into(_db.groupMembers)
            .insert(
              GroupMembersCompanion.insert(
                id: _ids.next(),
                groupId: groupId,
                displayName: memberName,
                role: const Value('member'),
                createdAt: DateTime.now(),
                isCurrentUser: const Value(false),
              ),
            );
        await _recordActivity(
          groupId: groupId,
          type: 'member_joined',
          actorName: memberName,
          title: memberName,
          occurredAt: DateTime.now(),
        );
      }
    });
  }

  Future<void> updateMemberRole({
    required String groupId,
    required String memberId,
    required String role,
  }) async {
    await _ensureCanManageGroup(groupId);
    final normalizedRole = role.trim().toLowerCase();
    if (!const {'admin', 'member'}.contains(normalizedRole)) {
      throw StateError('That role is not supported.');
    }

    final member = await (_db.select(
      _db.groupMembers,
    )..where((tbl) => tbl.id.equals(memberId))).getSingleOrNull();
    if (member == null || member.groupId != groupId) {
      throw StateError('Member not found.');
    }

    await _ensureCanReassignRole(
      groupId: groupId,
      memberId: memberId,
      currentRole: _normalizeLocalRole(
        member.role,
        isCurrentUser: member.isCurrentUser,
      ),
      nextRole: normalizedRole,
    );

    await (_db.update(_db.groupMembers)
          ..where((tbl) => tbl.id.equals(memberId)))
        .write(GroupMembersCompanion(role: Value(normalizedRole)));

    await _recordActivity(
      groupId: groupId,
      type: 'member_role_changed',
      actorName: await _currentActorName(groupId),
      title:
          '${member.displayName} to ${normalizedRole == 'admin' ? 'Admin' : 'Member'}',
      occurredAt: DateTime.now(),
    );
  }

  Future<void> updateHouseholdSettings({
    required String groupId,
    required HouseholdPermissionSettings settings,
  }) async {
    await _ensureCanManageGroup(groupId);
    await (_db.update(
      _db.householdGroups,
    )..where((tbl) => tbl.id.equals(groupId))).write(
      HouseholdGroupsCompanion(
        membersCanEditSharedPrices: Value(settings.membersCanEditSharedPrices),
        membersCanEditSharedLists: Value(settings.membersCanEditSharedLists),
        membersCanEditSharedExpenses: Value(
          settings.membersCanEditSharedExpenses,
        ),
      ),
    );

    await _recordActivity(
      groupId: groupId,
      type: 'household_settings_updated',
      actorName: await _currentActorName(groupId),
      occurredAt: DateTime.now(),
    );
  }

  Future<void> saveGroupBudget({
    required String groupId,
    required double amount,
    required String period,
  }) async {
    await _ensureCanManageGroup(groupId);
    final normalizedPeriod = period.trim().toLowerCase();
    if (amount <= 0) {
      throw StateError('Enter a budget amount greater than zero.');
    }
    if (!AppConstants.budgetPeriods.contains(normalizedPeriod)) {
      throw StateError('That budget period is not supported.');
    }

    await (_db.update(
      _db.householdGroups,
    )..where((tbl) => tbl.id.equals(groupId))).write(
      HouseholdGroupsCompanion(
        budgetAmount: Value(_round(amount)),
        budgetPeriod: Value(normalizedPeriod),
        budgetUpdatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> clearGroupBudget(String groupId) async {
    await _ensureCanManageGroup(groupId);
    await (_db.update(
      _db.householdGroups,
    )..where((tbl) => tbl.id.equals(groupId))).write(
      const HouseholdGroupsCompanion(
        budgetAmount: Value(null),
        budgetPeriod: Value(null),
        budgetUpdatedAt: Value(null),
      ),
    );
  }

  Future<void> archiveGroup(String groupId) async {
    await _ensureCanManageGroup(groupId);
    await (_db.update(_db.householdGroups)
          ..where((tbl) => tbl.id.equals(groupId)))
        .write(const HouseholdGroupsCompanion(isArchived: Value(true)));
  }

  Future<String> addExpense({
    required String groupId,
    required String title,
    required String category,
    required String payerMemberId,
    required double totalAmount,
    required String splitType,
    required DateTime expenseDate,
    String? notes,
    required Map<String, double> memberShares,
    Map<String, double>? percentages,
  }) async {
    await _ensureCanEditSharedExpenses(groupId);
    final resolvedTitle = title.trim();
    final resolvedCategory = category.trim();
    if (resolvedTitle.isEmpty) {
      throw StateError('Expense title is required.');
    }
    if (resolvedCategory.isEmpty) {
      throw StateError('Expense category is required.');
    }
    if (totalAmount <= 0) {
      throw StateError('Enter a valid total amount.');
    }
    if (memberShares.isEmpty) {
      throw StateError('Add at least one member share first.');
    }

    final members = await (_db.select(
      _db.groupMembers,
    )..where((tbl) => tbl.groupId.equals(groupId))).get();
    if (members.isEmpty) {
      throw StateError('Add members before saving this expense.');
    }

    final memberMap = {for (final member in members) member.id: member};
    if (!memberMap.containsKey(payerMemberId)) {
      throw StateError('The selected payer is no longer in this group.');
    }
    if (!memberShares.containsKey(payerMemberId)) {
      throw StateError('The payer must be included in the split.');
    }
    for (final memberId in memberShares.keys) {
      if (!memberMap.containsKey(memberId)) {
        throw StateError(
          'One of the split members is no longer in this group.',
        );
      }
    }
    if (percentages != null) {
      for (final memberId in percentages.keys) {
        if (!memberMap.containsKey(memberId)) {
          throw StateError(
            'One of the percentage split members is no longer in this group.',
          );
        }
      }
    }

    final expenseId = _ids.next();
    final now = DateTime.now();
    final normalizedShares = _normalizeShares(memberShares, totalAmount);

    await _db.transaction(() async {
      await _db
          .into(_db.expenses)
          .insert(
            ExpensesCompanion.insert(
              id: expenseId,
              groupId: groupId,
              title: resolvedTitle,
              category: resolvedCategory,
              payerMemberId: payerMemberId,
              totalAmount: totalAmount,
              splitType: splitType,
              expenseDate: expenseDate,
              createdAt: now,
              notes: Value(_trimOrNull(notes)),
            ),
          );

      for (final entry in normalizedShares.entries) {
        await _db
            .into(_db.expenseSplits)
            .insert(
              ExpenseSplitsCompanion.insert(
                id: _ids.next(),
                expenseId: expenseId,
                memberId: entry.key,
                amountOwed: entry.value,
                percentage: Value(percentages?[entry.key]),
                isSettled: Value(entry.key == payerMemberId),
              ),
            );
      }

      final allSettled = normalizedShares.entries.every(
        (entry) => entry.key == payerMemberId,
      );
      if (allSettled) {
        await (_db.update(_db.expenses)
              ..where((tbl) => tbl.id.equals(expenseId)))
            .write(const ExpensesCompanion(isSettled: Value(true)));
      }

      final payerName = await _memberDisplayName(payerMemberId) ?? 'Someone';
      await _recordActivity(
        groupId: groupId,
        type: 'expense_added',
        actorName: payerName,
        title: resolvedTitle,
        amount: totalAmount,
        occurredAt: now,
      );
    });
    return expenseId;
  }

  Future<void> settleSplit({
    required String groupId,
    required String expenseId,
    required String splitId,
    required String fromMemberId,
    required String toMemberId,
    required double amount,
  }) async {
    await _ensureCanEditSharedExpenses(groupId);
    if (amount <= 0) {
      throw StateError('Enter a valid settlement amount.');
    }
    if (fromMemberId.trim().isEmpty || toMemberId.trim().isEmpty) {
      throw StateError('Missing member details for this settlement.');
    }

    final expense = await (_db.select(
      _db.expenses,
    )..where((tbl) => tbl.id.equals(expenseId))).getSingleOrNull();
    if (expense == null || expense.groupId != groupId) {
      throw StateError('Expense not found.');
    }

    final split = await (_db.select(
      _db.expenseSplits,
    )..where((tbl) => tbl.id.equals(splitId))).getSingleOrNull();
    if (split == null || split.expenseId != expenseId) {
      throw StateError('This split is no longer available.');
    }
    if (split.isSettled) {
      throw StateError('This split has already been settled.');
    }
    if (split.memberId != fromMemberId) {
      throw StateError(
        'This settlement no longer matches the selected member.',
      );
    }
    if (expense.payerMemberId != toMemberId) {
      throw StateError('The payee for this settlement is missing.');
    }
    if (split.memberId == expense.payerMemberId) {
      throw StateError('The payer share does not need settling.');
    }

    final settledAmount = _round(split.amountOwed);
    await _db.transaction(() async {
      await (_db.update(_db.expenseSplits)
            ..where((tbl) => tbl.id.equals(splitId)))
          .write(const ExpenseSplitsCompanion(isSettled: Value(true)));

      await _db
          .into(_db.paymentRecords)
          .insert(
            PaymentRecordsCompanion.insert(
              id: _ids.next(),
              groupId: groupId,
              fromMemberId: fromMemberId,
              toMemberId: toMemberId,
              expenseId: Value(expenseId),
              amount: settledAmount,
              paidAt: DateTime.now(),
            ),
          );

      final remaining =
          await (_db.select(_db.expenseSplits)..where(
                (tbl) =>
                    tbl.expenseId.equals(expenseId) &
                    tbl.isSettled.equals(false),
              ))
              .get();

      await (_db.update(_db.expenses)..where((tbl) => tbl.id.equals(expenseId)))
          .write(ExpensesCompanion(isSettled: Value(remaining.isEmpty)));

      await _recordActivity(
        groupId: groupId,
        type: 'payment_settled',
        actorName: await _memberDisplayName(fromMemberId) ?? 'Someone',
        title: expense.title,
        amount: settledAmount,
        occurredAt: DateTime.now(),
      );
    });
  }

  Future<String> createReminder({
    required String groupId,
    String? expenseId,
    required String title,
    String? body,
    String kind = 'manual',
    String? recurrenceRule,
    String? categoryHint,
    double? amountHint,
    String? payerMemberId,
    String? splitTypeHint,
    required DateTime dueAt,
    required bool notificationsEnabled,
  }) async {
    await _ensureCanEditSharedExpenses(groupId);
    final resolvedTitle = title.trim();
    if (resolvedTitle.isEmpty) {
      throw StateError('Reminder title is required.');
    }
    if (!AppConstants.reminderKinds.contains(kind)) {
      throw StateError('That reminder type is not supported.');
    }
    if (recurrenceRule != null &&
        !AppConstants.recurringFrequencies.contains(recurrenceRule)) {
      throw StateError('That reminder frequency is not supported.');
    }
    final reminderId = _ids.next();
    await _db
        .into(_db.reminders)
        .insert(
          RemindersCompanion.insert(
            id: reminderId,
            groupId: groupId,
            expenseId: Value(expenseId),
            title: resolvedTitle,
            body: Value(_trimOrNull(body)),
            kind: Value(kind),
            recurrenceRule: Value(_trimOrNull(recurrenceRule)),
            categoryHint: Value(_trimOrNull(categoryHint)),
            amountHint: Value(amountHint),
            payerMemberId: Value(_trimOrNull(payerMemberId)),
            splitTypeHint: Value(_trimOrNull(splitTypeHint)),
            dueAt: dueAt,
            notificationsEnabled: Value(notificationsEnabled),
            createdAt: DateTime.now(),
          ),
        );
    return reminderId;
  }

  Future<void> updateReminder({
    required String reminderId,
    required String title,
    String? body,
    required String kind,
    String? recurrenceRule,
    String? categoryHint,
    double? amountHint,
    String? payerMemberId,
    String? splitTypeHint,
    required DateTime dueAt,
    required bool notificationsEnabled,
    required bool isCompleted,
  }) async {
    final reminder = await (_db.select(
      _db.reminders,
    )..where((tbl) => tbl.id.equals(reminderId))).getSingleOrNull();
    if (reminder == null) {
      throw StateError('Reminder not found.');
    }

    await _ensureCanEditSharedExpenses(reminder.groupId);
    final resolvedTitle = title.trim();
    if (resolvedTitle.isEmpty) {
      throw StateError('Reminder title is required.');
    }
    if (!AppConstants.reminderKinds.contains(kind)) {
      throw StateError('That reminder type is not supported.');
    }
    if (recurrenceRule != null &&
        !AppConstants.recurringFrequencies.contains(recurrenceRule)) {
      throw StateError('That reminder frequency is not supported.');
    }

    await (_db.update(
      _db.reminders,
    )..where((tbl) => tbl.id.equals(reminderId))).write(
      RemindersCompanion(
        title: Value(resolvedTitle),
        body: Value(_trimOrNull(body)),
        kind: Value(kind),
        recurrenceRule: Value(_trimOrNull(recurrenceRule)),
        categoryHint: Value(_trimOrNull(categoryHint)),
        amountHint: Value(amountHint),
        payerMemberId: Value(_trimOrNull(payerMemberId)),
        splitTypeHint: Value(_trimOrNull(splitTypeHint)),
        dueAt: Value(dueAt),
        notificationsEnabled: Value(notificationsEnabled),
        isCompleted: Value(isCompleted),
      ),
    );
  }

  Future<void> deleteReminder(String reminderId) async {
    final reminder = await (_db.select(
      _db.reminders,
    )..where((tbl) => tbl.id.equals(reminderId))).getSingleOrNull();
    if (reminder == null) {
      return;
    }

    await _ensureCanEditSharedExpenses(reminder.groupId);
    await (_db.delete(
      _db.reminders,
    )..where((tbl) => tbl.id.equals(reminderId))).go();
  }

  Future<void> setReminderNotifications(String reminderId, bool enabled) async {
    final reminder = await (_db.select(
      _db.reminders,
    )..where((tbl) => tbl.id.equals(reminderId))).getSingleOrNull();
    if (reminder == null) {
      return;
    }

    await _ensureCanEditSharedExpenses(reminder.groupId);
    await (_db.update(_db.reminders)..where((tbl) => tbl.id.equals(reminderId)))
        .write(RemindersCompanion(notificationsEnabled: Value(enabled)));
  }

  Future<void> toggleReminder(String reminderId, bool completed) async {
    final reminder = await (_db.select(
      _db.reminders,
    )..where((tbl) => tbl.id.equals(reminderId))).getSingleOrNull();
    if (reminder == null) {
      return;
    }
    await _ensureCanEditSharedExpenses(reminder.groupId);
    await (_db.update(_db.reminders)..where((tbl) => tbl.id.equals(reminderId)))
        .write(RemindersCompanion(isCompleted: Value(completed)));
  }

  Future<ReminderView?> advanceRecurringReminder(String reminderId) async {
    final reminder = await (_db.select(
      _db.reminders,
    )..where((tbl) => tbl.id.equals(reminderId))).getSingleOrNull();
    if (reminder == null || reminder.recurrenceRule == null) {
      return null;
    }

    await _ensureCanEditSharedExpenses(reminder.groupId);
    final nextDueAt = nextReminderDueAt(
      reminder.dueAt,
      reminder.recurrenceRule!,
      after: DateTime.now(),
    );
    await (_db.update(
      _db.reminders,
    )..where((tbl) => tbl.id.equals(reminderId))).write(
      RemindersCompanion(
        dueAt: Value(nextDueAt),
        isCompleted: const Value(false),
      ),
    );

    return getReminderById(reminderId);
  }

  Future<List<GroupSummary>> _loadGroups() async {
    final groups =
        await (_db.select(_db.householdGroups)
              ..where((tbl) => tbl.isArchived.equals(false))
              ..orderBy([(tbl) => OrderingTerm.asc(tbl.name)]))
            .get();
    final members = await _db.select(_db.groupMembers).get();
    final expenses = await _db.select(_db.expenses).get();
    final splits = await _db.select(_db.expenseSplits).get();
    final recentThreshold = DateTime.now().subtract(const Duration(days: 30));

    return [
      for (final group in groups)
        GroupSummary(
          id: group.id,
          name: group.name,
          description: group.description,
          memberCount: members
              .where((member) => member.groupId == group.id)
              .length,
          unsettledTotal: _round(
            splits
                .where((split) {
                  final expense = expenses.firstWhereOrNull(
                    (item) => item.id == split.expenseId,
                  );
                  return expense?.groupId == group.id && !split.isSettled;
                })
                .fold(0.0, (sum, split) => sum + split.amountOwed),
          ),
          recentExpenseCount: expenses
              .where(
                (expense) =>
                    expense.groupId == group.id &&
                    expense.expenseDate.isAfter(recentThreshold),
              )
              .length,
          budget: _budgetFromGroup(group),
          access: GroupAccess(
            role: _normalizeLocalRole(
              members
                  .firstWhereOrNull(
                    (member) =>
                        member.groupId == group.id && member.isCurrentUser,
                  )
                  ?.role,
              isCurrentUser: true,
            ),
            isCloud: false,
            settings: _settingsFromGroup(group),
          ),
        ),
    ];
  }

  Future<List<GroupExpenseView>> _loadExpenses({String? groupId}) async {
    final query = _db.select(_db.expenses).join([
      innerJoin(
        _db.groupMembers,
        _db.groupMembers.id.equalsExp(_db.expenses.payerMemberId),
      ),
    ])..orderBy([OrderingTerm.desc(_db.expenses.expenseDate)]);

    if (groupId != null) {
      query.where(_db.expenses.groupId.equals(groupId));
    }

    final rows = await query.get();
    final splits = await _db.select(_db.expenseSplits).get();

    return rows.map((row) {
      final expense = row.readTable(_db.expenses);
      final payer = row.readTable(_db.groupMembers);
      final outstanding = splits
          .where((split) => split.expenseId == expense.id && !split.isSettled)
          .fold(0.0, (sum, split) => sum + split.amountOwed);
      return GroupExpenseView(
        id: expense.id,
        groupId: expense.groupId,
        title: expense.title,
        category: expense.category,
        payerName: payer.displayName,
        payerMemberId: payer.id,
        totalAmount: expense.totalAmount,
        splitType: expense.splitType,
        notes: expense.notes,
        expenseDate: expense.expenseDate,
        isSettled: expense.isSettled,
        outstandingAmount: _round(outstanding),
      );
    }).toList();
  }

  Future<ExpenseDetailView?> _loadExpenseDetail(String expenseId) async {
    final row = await (_db.select(_db.expenses).join([
      innerJoin(
        _db.groupMembers,
        _db.groupMembers.id.equalsExp(_db.expenses.payerMemberId),
      ),
    ])..where(_db.expenses.id.equals(expenseId))).getSingleOrNull();

    if (row == null) {
      return null;
    }

    final expense = row.readTable(_db.expenses);
    final payer = row.readTable(_db.groupMembers);
    final splitRows = await (_db.select(_db.expenseSplits).join([
      innerJoin(
        _db.groupMembers,
        _db.groupMembers.id.equalsExp(_db.expenseSplits.memberId),
      ),
    ])..where(_db.expenseSplits.expenseId.equals(expenseId))).get();

    final splits = splitRows.map((splitRow) {
      final split = splitRow.readTable(_db.expenseSplits);
      final member = splitRow.readTable(_db.groupMembers);
      return ExpenseSplitView(
        id: split.id,
        memberId: member.id,
        memberName: member.displayName,
        amountOwed: split.amountOwed,
        percentage: split.percentage,
        isSettled: split.isSettled,
      );
    }).toList()..sort((a, b) => a.memberName.compareTo(b.memberName));

    final outstanding = splits
        .where((split) => !split.isSettled)
        .fold(0.0, (sum, split) => sum + split.amountOwed);

    return ExpenseDetailView(
      expense: GroupExpenseView(
        id: expense.id,
        groupId: expense.groupId,
        title: expense.title,
        category: expense.category,
        payerName: payer.displayName,
        payerMemberId: payer.id,
        totalAmount: expense.totalAmount,
        splitType: expense.splitType,
        notes: expense.notes,
        expenseDate: expense.expenseDate,
        isSettled: expense.isSettled,
        outstandingAmount: _round(outstanding),
      ),
      splits: splits,
    );
  }

  Future<List<BalanceSummary>> _loadBalances(String groupId) async {
    final expenses = await _loadExpenses(groupId: groupId);
    final splits = await _db.select(_db.expenseSplits).get();
    final members = await (_db.select(
      _db.groupMembers,
    )..where((tbl) => tbl.groupId.equals(groupId))).get();
    final memberMap = {for (final member in members) member.id: member};
    final pairBalances = <String, double>{};

    for (final expense in expenses) {
      for (final split in splits.where(
        (item) => item.expenseId == expense.id && !item.isSettled,
      )) {
        if (split.memberId == expense.payerMemberId) {
          continue;
        }

        final debtorId = split.memberId;
        final creditorId = expense.payerMemberId;
        final ordered = [debtorId, creditorId]..sort();
        final pairKey = '${ordered.first}|${ordered.last}';
        final sign = debtorId == ordered.first ? 1 : -1;
        pairBalances[pairKey] =
            (pairBalances[pairKey] ?? 0) + (split.amountOwed * sign);
      }
    }

    final balances = <BalanceSummary>[];
    for (final entry in pairBalances.entries) {
      if (entry.value.abs() < 0.01) {
        continue;
      }

      final parts = entry.key.split('|');
      final firstMember = memberMap[parts[0]];
      final secondMember = memberMap[parts[1]];
      if (firstMember == null || secondMember == null) {
        continue;
      }

      final debtor = entry.value > 0 ? firstMember : secondMember;
      final creditor = entry.value > 0 ? secondMember : firstMember;
      balances.add(
        BalanceSummary(
          debtorMemberId: debtor.id,
          debtorName: debtor.displayName,
          debtorIsCurrentUser: debtor.isCurrentUser,
          creditorMemberId: creditor.id,
          creditorName: creditor.displayName,
          creditorIsCurrentUser: creditor.isCurrentUser,
          amount: _round(entry.value.abs()),
        ),
      );
    }

    balances.sort((a, b) => b.amount.compareTo(a.amount));
    return balances;
  }

  Future<List<BalanceSummary>> _loadAllBalances() async {
    final groups = await (_db.select(
      _db.householdGroups,
    )..where((tbl) => tbl.isArchived.equals(false))).get();
    final balances = <BalanceSummary>[];
    for (final group in groups) {
      balances.addAll(await _loadBalances(group.id));
    }
    return balances;
  }

  Future<List<ReminderView>> _loadReminders([String? groupId]) async {
    final query = _db.select(_db.reminders).join([
      leftOuterJoin(
        _db.expenses,
        _db.expenses.id.equalsExp(_db.reminders.expenseId),
      ),
      leftOuterJoin(
        _db.groupMembers,
        _db.groupMembers.id.equalsExp(_db.reminders.payerMemberId),
      ),
    ])..orderBy([OrderingTerm.asc(_db.reminders.dueAt)]);

    if (groupId != null) {
      query.where(_db.reminders.groupId.equals(groupId));
    }

    final rows = await query.get();
    return rows
        .map(
          (row) => ReminderView(
            id: row.readTable(_db.reminders).id,
            groupId: row.readTable(_db.reminders).groupId,
            title: row.readTable(_db.reminders).title,
            body: row.readTable(_db.reminders).body,
            kind: row.readTable(_db.reminders).kind,
            recurrenceRule: row.readTable(_db.reminders).recurrenceRule,
            categoryHint: row.readTable(_db.reminders).categoryHint,
            amountHint: row.readTable(_db.reminders).amountHint,
            payerMemberId: row.readTable(_db.reminders).payerMemberId,
            payerName: row.readTableOrNull(_db.groupMembers)?.displayName,
            splitTypeHint: row.readTable(_db.reminders).splitTypeHint,
            dueAt: row.readTable(_db.reminders).dueAt,
            notificationsEnabled: row
                .readTable(_db.reminders)
                .notificationsEnabled,
            isCompleted: row.readTable(_db.reminders).isCompleted,
            expenseTitle: row.readTableOrNull(_db.expenses)?.title,
          ),
        )
        .toList();
  }

  Future<List<PaymentHistoryView>> _loadPaymentHistory({
    String? groupId,
    String? expenseId,
  }) async {
    final fromMembers = _db.groupMembers.createAlias('from_members');
    final toMembers = _db.groupMembers.createAlias('to_members');
    final query = _db.select(_db.paymentRecords).join([
      innerJoin(
        fromMembers,
        fromMembers.id.equalsExp(_db.paymentRecords.fromMemberId),
      ),
      innerJoin(
        toMembers,
        toMembers.id.equalsExp(_db.paymentRecords.toMemberId),
      ),
      leftOuterJoin(
        _db.expenses,
        _db.expenses.id.equalsExp(_db.paymentRecords.expenseId),
      ),
    ])..orderBy([OrderingTerm.desc(_db.paymentRecords.paidAt)]);

    if (groupId != null) {
      query.where(_db.paymentRecords.groupId.equals(groupId));
    }
    if (expenseId != null) {
      query.where(_db.paymentRecords.expenseId.equals(expenseId));
    }

    final rows = await query.get();
    return rows
        .map(
          (row) => PaymentHistoryView(
            id: row.readTable(_db.paymentRecords).id,
            groupId: row.readTable(_db.paymentRecords).groupId,
            expenseId: row.readTable(_db.paymentRecords).expenseId,
            fromMemberName: row.readTable(fromMembers).displayName,
            toMemberName: row.readTable(toMembers).displayName,
            amount: row.readTable(_db.paymentRecords).amount,
            paidAt: row.readTable(_db.paymentRecords).paidAt,
            notes: row.readTable(_db.paymentRecords).notes,
            expenseTitle: row.readTableOrNull(_db.expenses)?.title,
          ),
        )
        .toList();
  }

  Future<List<AnnualFootprintSummary>> _loadAnnualFootprints(
    String groupId,
  ) async {
    final group = await (_db.select(
      _db.householdGroups,
    )..where((tbl) => tbl.id.equals(groupId))).getSingleOrNull();
    if (group == null) {
      return const [];
    }

    final members = await (_db.select(
      _db.groupMembers,
    )..where((tbl) => tbl.groupId.equals(groupId))).get();
    final expenses = await (_db.select(
      _db.expenses,
    )..where((tbl) => tbl.groupId.equals(groupId))).get();
    final payments = await (_db.select(
      _db.paymentRecords,
    )..where((tbl) => tbl.groupId.equals(groupId))).get();
    final priceEntries = await (_db.select(
      _db.groceryPriceEntries,
    )..where((tbl) => tbl.householdGroupId.equals(groupId))).get();
    final lists = await (_db.select(
      _db.groceryLists,
    )..where((tbl) => tbl.householdGroupId.equals(groupId))).get();
    final priceUpdates =
        await (_db.select(_db.householdActivityEvents)..where(
              (tbl) =>
                  tbl.groupId.equals(groupId) &
                  tbl.type.equals('shared_price_updated'),
            ))
            .get();

    final bucket = <int, Map<int, _FootprintBucket>>{};
    final categoryTotals = <int, Map<String, double>>{};

    void apply({
      required DateTime at,
      required void Function(_FootprintBucket item) update,
    }) {
      final yearly = bucket.putIfAbsent(
        at.year,
        () => <int, _FootprintBucket>{},
      );
      final month = yearly.putIfAbsent(
        at.month,
        () => _FootprintBucket(at.month),
      );
      update(month);
    }

    for (final member in members) {
      apply(at: member.createdAt, update: (item) => item.membersJoined += 1);
    }
    for (final expense in expenses) {
      final yearlyCategoryTotals = categoryTotals.putIfAbsent(
        expense.expenseDate.year,
        () => <String, double>{},
      );
      yearlyCategoryTotals[expense.category] =
          (yearlyCategoryTotals[expense.category] ?? 0) + expense.totalAmount;
      apply(
        at: expense.expenseDate,
        update: (item) {
          item.sharedExpensesAdded += 1;
          item.totalHouseholdSpending += expense.totalAmount;
        },
      );
    }
    for (final payment in payments) {
      apply(
        at: payment.paidAt,
        update: (item) => item.settlementsCompleted += 1,
      );
    }
    for (final entry in priceEntries) {
      apply(
        at: entry.purchasedAt,
        update: (item) {
          item.groceryEntriesAdded += 1;
          item.totalHouseholdSpending += entry.price;
        },
      );
    }
    for (final list in lists) {
      apply(at: list.createdAt, update: (item) => item.listsCreated += 1);
    }
    for (final event in priceUpdates) {
      apply(
        at: event.occurredAt,
        update: (item) => item.sharedPriceUpdates += 1,
      );
    }

    final summaries = bucket.entries.map((entry) {
      final months = [
        for (final month
            in entry.value.values.toList()
              ..sort((a, b) => a.month.compareTo(b.month)))
          month.toSummary(),
      ];
      final yearCategoryEntries =
          categoryTotals[entry.key]?.entries.toList() ??
          <MapEntry<String, double>>[];
      yearCategoryEntries.sort((a, b) => b.value.compareTo(a.value));
      final topCategoryEntry = yearCategoryEntries.firstOrNull;
      final peakMonth = months.isEmpty
          ? null
          : ([...months]..sort(
                  (a, b) => b.totalHouseholdSpending.compareTo(
                    a.totalHouseholdSpending,
                  ),
                ))
                .first;
      return AnnualFootprintSummary(
        year: entry.key,
        months: months,
        groceryEntriesAdded: months.fold(
          0,
          (total, month) => total + month.groceryEntriesAdded,
        ),
        sharedPriceUpdates: months.fold(
          0,
          (total, month) => total + month.sharedPriceUpdates,
        ),
        sharedExpensesAdded: months.fold(
          0,
          (total, month) => total + month.sharedExpensesAdded,
        ),
        settlementsCompleted: months.fold(
          0,
          (total, month) => total + month.settlementsCompleted,
        ),
        membersJoined: months.fold(
          0,
          (total, month) => total + month.membersJoined,
        ),
        listsCreated: months.fold(
          0,
          (total, month) => total + month.listsCreated,
        ),
        totalHouseholdSpending: _round(
          months.fold(
            0,
            (total, month) => total + month.totalHouseholdSpending,
          ),
        ),
        topExpenseCategory: topCategoryEntry?.key,
        topExpenseCategorySpend: _round(topCategoryEntry?.value ?? 0),
        peakSpendMonth: peakMonth?.month,
        peakSpendMonthTotal: _round(peakMonth?.totalHouseholdSpending ?? 0),
      );
    }).toList()..sort((a, b) => b.year.compareTo(a.year));

    return summaries;
  }

  Map<String, double> _normalizeShares(
    Map<String, double> shares,
    double totalAmount,
  ) {
    final sum = shares.values.fold(0.0, (total, value) => total + value);
    if (sum == 0) {
      return shares;
    }

    final normalized = <String, double>{};
    final entries = shares.entries.toList();
    var running = 0.0;

    for (var index = 0; index < entries.length; index++) {
      final entry = entries[index];
      if (index == entries.length - 1) {
        normalized[entry.key] = _round(max(0, totalAmount - running));
      } else {
        final value = _round(entry.value / sum * totalAmount);
        normalized[entry.key] = value;
        running += value;
      }
    }
    return normalized;
  }

  Future<String> _currentActorName(String groupId) async {
    final currentUser =
        await (_db.select(_db.groupMembers)..where(
              (tbl) =>
                  tbl.groupId.equals(groupId) & tbl.isCurrentUser.equals(true),
            ))
            .getSingleOrNull();
    if (currentUser != null) {
      return currentUser.displayName;
    }

    final firstMember =
        await (_db.select(_db.groupMembers)
              ..where((tbl) => tbl.groupId.equals(groupId))
              ..orderBy([(tbl) => OrderingTerm.asc(tbl.displayName)])
              ..limit(1))
            .getSingleOrNull();
    return firstMember?.displayName ?? 'Someone';
  }

  Future<String?> _memberDisplayName(String memberId) async {
    final member = await (_db.select(
      _db.groupMembers,
    )..where((tbl) => tbl.id.equals(memberId))).getSingleOrNull();
    return member?.displayName;
  }

  Future<void> _recordActivity({
    required String groupId,
    required String type,
    String? actorName,
    String? title,
    double? amount,
    DateTime? occurredAt,
  }) async {
    await _db
        .into(_db.householdActivityEvents)
        .insert(
          HouseholdActivityEventsCompanion.insert(
            id: _ids.next(),
            groupId: groupId,
            type: type,
            actorName: Value(_trimOrNull(actorName)),
            amount: Value(amount == null ? null : _round(amount)),
            title: Value(_trimOrNull(title)),
            occurredAt: occurredAt ?? DateTime.now(),
            createdAt: DateTime.now(),
          ),
        );
  }

  HouseholdPermissionSettings _settingsFromGroup(HouseholdGroup group) {
    return HouseholdPermissionSettings(
      membersCanEditSharedPrices: group.membersCanEditSharedPrices,
      membersCanEditSharedLists: group.membersCanEditSharedLists,
      membersCanEditSharedExpenses: group.membersCanEditSharedExpenses,
    );
  }

  GroupBudgetConfig? _budgetFromGroup(HouseholdGroup group) {
    final amount = group.budgetAmount;
    final period = group.budgetPeriod?.trim().toLowerCase();
    if (amount == null ||
        amount <= 0 ||
        period == null ||
        !AppConstants.budgetPeriods.contains(period)) {
      return null;
    }

    return GroupBudgetConfig(
      amount: _round(amount),
      period: period,
      updatedAt: group.budgetUpdatedAt,
    );
  }

  Future<GroupAccess> _accessForGroup(String groupId) async {
    final group = await (_db.select(
      _db.householdGroups,
    )..where((tbl) => tbl.id.equals(groupId))).getSingleOrNull();
    final currentUser =
        await (_db.select(_db.groupMembers)..where(
              (tbl) =>
                  tbl.groupId.equals(groupId) & tbl.isCurrentUser.equals(true),
            ))
            .getSingleOrNull();
    return GroupAccess(
      role: _normalizeLocalRole(
        currentUser?.role,
        isCurrentUser: currentUser?.isCurrentUser ?? true,
      ),
      isCloud: false,
      settings: group == null
          ? const HouseholdPermissionSettings()
          : _settingsFromGroup(group),
    );
  }

  Future<void> _ensureCanManageGroup(String groupId) async {
    final access = await _accessForGroup(groupId);
    if (!access.canManageGroup) {
      throw StateError('Only admins can edit this household.');
    }
  }

  Future<void> _ensureCanEditSharedExpenses(String groupId) async {
    final access = await _accessForGroup(groupId);
    if (!access.canEditSharedExpenses) {
      throw StateError('Only admins can edit shared expenses right now.');
    }
  }

  Future<void> _ensureCanReassignRole({
    required String groupId,
    required String memberId,
    required String currentRole,
    required String nextRole,
  }) async {
    if (currentRole == nextRole) {
      return;
    }
    final members = await (_db.select(
      _db.groupMembers,
    )..where((tbl) => tbl.groupId.equals(groupId))).get();
    final adminCount = members
        .where(
          (member) =>
              _normalizeLocalRole(
                member.role,
                isCurrentUser: member.isCurrentUser,
              ) ==
              'admin',
        )
        .length;
    final target = members.firstWhereOrNull((member) => member.id == memberId);
    if (target == null) {
      throw StateError('Member not found.');
    }
    final targetRole = _normalizeLocalRole(
      target.role,
      isCurrentUser: target.isCurrentUser,
    );
    if (targetRole == 'admin' && nextRole == 'member' && adminCount <= 1) {
      throw StateError('Keep at least one admin in this household.');
    }
  }

  String _normalizeLocalRole(String? role, {required bool isCurrentUser}) {
    final normalized = role?.trim().toLowerCase();
    if (normalized == 'admin' || normalized == 'member') {
      return normalized!;
    }
    return isCurrentUser ? 'admin' : 'member';
  }

  String? _trimOrNull(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  double _round(double value) => (value * 100).round() / 100;
}

class _FootprintBucket {
  _FootprintBucket(this.month);

  final int month;
  int groceryEntriesAdded = 0;
  int sharedPriceUpdates = 0;
  int sharedExpensesAdded = 0;
  int settlementsCompleted = 0;
  int membersJoined = 0;
  int listsCreated = 0;
  double totalHouseholdSpending = 0;

  AnnualFootprintMonth toSummary() {
    return AnnualFootprintMonth(
      month: month,
      groceryEntriesAdded: groceryEntriesAdded,
      sharedPriceUpdates: sharedPriceUpdates,
      sharedExpensesAdded: sharedExpensesAdded,
      settlementsCompleted: settlementsCompleted,
      membersJoined: membersJoined,
      listsCreated: listsCreated,
      totalHouseholdSpending:
          (totalHouseholdSpending * 100).roundToDouble() / 100,
    );
  }
}
