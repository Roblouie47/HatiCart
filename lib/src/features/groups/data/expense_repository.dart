import 'dart:math';

import 'package:collection/collection.dart';
import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/id_generator.dart';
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

  Stream<List<ReminderView>> watchReminders(String groupId) {
    final query =
        _db.select(_db.reminders).join([
            leftOuterJoin(
              _db.expenses,
              _db.expenses.id.equalsExp(_db.reminders.expenseId),
            ),
          ])
          ..where(_db.reminders.groupId.equals(groupId))
          ..orderBy([OrderingTerm.asc(_db.reminders.dueAt)]);

    return query.watch().map(
      (rows) => rows
          .map(
            (row) => ReminderView(
              id: row.readTable(_db.reminders).id,
              title: row.readTable(_db.reminders).title,
              body: row.readTable(_db.reminders).body,
              dueAt: row.readTable(_db.reminders).dueAt,
              notificationsEnabled: row
                  .readTable(_db.reminders)
                  .notificationsEnabled,
              isCompleted: row.readTable(_db.reminders).isCompleted,
              expenseTitle: row.readTableOrNull(_db.expenses)?.title,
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
            ),
          )
          .toList(),
    );
  }

  Future<void> createGroup({
    required String name,
    String? description,
    required List<String> memberNames,
  }) async {
    final groupId = _ids.next();
    final now = DateTime.now();

    await _db.transaction(() async {
      await _db
          .into(_db.householdGroups)
          .insert(
            HouseholdGroupsCompanion.insert(
              id: groupId,
              name: name.trim(),
              description: Value(_trimOrNull(description)),
              createdAt: now,
            ),
          );

      for (final memberName in memberNames.where(
        (item) => item.trim().isNotEmpty,
      )) {
        await _db
            .into(_db.groupMembers)
            .insert(
              GroupMembersCompanion.insert(
                id: _ids.next(),
                groupId: groupId,
                displayName: memberName.trim(),
                createdAt: now,
                isCurrentUser: Value(memberName.trim().toLowerCase() == 'you'),
              ),
            );
      }
    });
  }

  Future<void> updateGroup({
    required String groupId,
    required String name,
    String? description,
    required List<String> newMemberNames,
  }) async {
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
                createdAt: DateTime.now(),
                isCurrentUser: Value(memberName.toLowerCase() == 'you'),
              ),
            );
      }
    });
  }

  Future<void> archiveGroup(String groupId) async {
    await (_db.update(_db.householdGroups)
          ..where((tbl) => tbl.id.equals(groupId)))
        .write(const HouseholdGroupsCompanion(isArchived: Value(true)));
  }

  Future<void> addExpense({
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
              title: title.trim(),
              category: category,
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
    });
  }

  Future<void> settleSplit({
    required String groupId,
    required String expenseId,
    required String splitId,
    required String fromMemberId,
    required String toMemberId,
    required double amount,
  }) async {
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
              amount: amount,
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
    });
  }

  Future<String> createReminder({
    required String groupId,
    String? expenseId,
    required String title,
    String? body,
    required DateTime dueAt,
    required bool notificationsEnabled,
  }) async {
    final reminderId = _ids.next();
    await _db
        .into(_db.reminders)
        .insert(
          RemindersCompanion.insert(
            id: reminderId,
            groupId: groupId,
            expenseId: Value(expenseId),
            title: title.trim(),
            body: Value(_trimOrNull(body)),
            dueAt: dueAt,
            notificationsEnabled: Value(notificationsEnabled),
            createdAt: DateTime.now(),
          ),
        );
    return reminderId;
  }

  Future<void> toggleReminder(String reminderId, bool completed) async {
    await (_db.update(_db.reminders)..where((tbl) => tbl.id.equals(reminderId)))
        .write(RemindersCompanion(isCompleted: Value(completed)));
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
          creditorMemberId: creditor.id,
          creditorName: creditor.displayName,
          amount: _round(entry.value.abs()),
        ),
      );
    }

    balances.sort((a, b) => b.amount.compareTo(a.amount));
    return balances;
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

  String? _trimOrNull(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  double _round(double value) => (value * 100).round() / 100;
}
