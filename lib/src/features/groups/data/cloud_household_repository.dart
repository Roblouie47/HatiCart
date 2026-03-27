import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:collection/collection.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:rxdart/rxdart.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/services/firebase_bootstrap_service.dart';
import '../../../core/utils/cloud_id_codec.dart';
import '../../../core/utils/reminder_schedule.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/domain/auth_models.dart';
import '../domain/group_models.dart';

class CloudHouseholdRepository {
  CloudHouseholdRepository(this._authRepository, this._bootstrapService);

  final AuthRepository _authRepository;
  final FirebaseBootstrapService _bootstrapService;

  FirebaseFirestore get _firestore => FirebaseFirestore.instance;
  FirebaseAuth get _auth => FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _households =>
      _firestore.collection('households');
  CollectionReference<Map<String, dynamic>> get _invites =>
      _firestore.collection('household_invites');

  Stream<List<GroupSummary>> watchGroups() {
    return _guardedStream(const <GroupSummary>[], () {
      return _watchHouseholdIds().switchMap((householdIds) {
        if (householdIds.isEmpty) {
          return Stream.value(const <GroupSummary>[]);
        }

        return Rx.combineLatestList(
          householdIds.map(_watchGroupSummary).toList(),
        ).map((groups) {
          final visible = groups.where((group) => !group.isArchived).toList()
            ..sort(
              (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
            );
          return visible;
        });
      });
    });
  }

  Stream<List<GroupMemberOption>> watchMembers(String encodedGroupId) {
    final householdId = CloudIdCodec.groupDocId(encodedGroupId);
    return _guardedStream(const <GroupMemberOption>[], () {
      return _watchCurrentUserProfile().switchMap((profile) {
        if (profile == null) {
          return Stream.value(const <GroupMemberOption>[]);
        }

        return _households
            .doc(householdId)
            .collection('members')
            .orderBy('displayName')
            .snapshots()
            .map(
              (snapshot) => snapshot.docs
                  .map(
                    (doc) => GroupMemberOption(
                      id: CloudIdCodec.member(householdId, doc.id),
                      name: doc.data()['displayName'] as String? ?? 'Member',
                      isCurrentUser: doc.id == profile.uid,
                      email: doc.data()['email'] as String?,
                      role: (doc.data()['role'] as String? ?? 'member')
                          .trim()
                          .toLowerCase(),
                      isOwner: (doc.data()['role'] as String?) == 'owner',
                    ),
                  )
                  .toList(),
            );
      });
    });
  }

  Stream<List<GroupExpenseView>> watchExpenses(String encodedGroupId) {
    final householdId = CloudIdCodec.groupDocId(encodedGroupId);
    return _guardedStream(const <GroupExpenseView>[], () {
      return _watchRawExpensesForHousehold(householdId).map(
        (docs) => docs.map((doc) => _mapExpenseDoc(householdId, doc)).toList(),
      );
    });
  }

  Stream<List<GroupExpenseView>> watchAllExpenses() {
    return _guardedStream(const <GroupExpenseView>[], () {
      return watchGroups().switchMap((groups) {
        final householdIds = groups
            .map((group) => CloudIdCodec.groupDocId(group.id))
            .toList();
        if (householdIds.isEmpty) {
          return Stream.value(const <GroupExpenseView>[]);
        }

        return Rx.combineLatestList(
          householdIds.map(_watchRawExpensesForHousehold).toList(),
        ).map((groups) {
          final merged = <GroupExpenseView>[];
          for (var index = 0; index < householdIds.length; index++) {
            merged.addAll(
              groups[index].map(
                (doc) => _mapExpenseDoc(householdIds[index], doc),
              ),
            );
          }
          merged.sort((a, b) => b.expenseDate.compareTo(a.expenseDate));
          return merged;
        });
      });
    });
  }

  Stream<ExpenseDetailView?> watchExpenseDetail(String encodedExpenseId) {
    final parts = CloudIdCodec.expenseParts(encodedExpenseId);
    return _guardedStream<ExpenseDetailView?>(null, () {
      return _households
          .doc(parts.householdId)
          .collection('expenses')
          .doc(parts.expenseId)
          .snapshots()
          .map((snapshot) {
            if (!snapshot.exists || snapshot.data() == null) {
              return null;
            }
            final expense = _mapExpenseDoc(parts.householdId, snapshot);
            final splits = _splitsFromExpenseData(
              parts.householdId,
              snapshot.data()!,
            );
            return ExpenseDetailView(expense: expense, splits: splits);
          });
    });
  }

  Stream<List<BalanceSummary>> watchBalances(String encodedGroupId) {
    final householdId = CloudIdCodec.groupDocId(encodedGroupId);
    return _guardedStream(const <BalanceSummary>[], () {
      return _watchCurrentUid().switchMap((uid) {
        return _watchRawExpensesForHousehold(
          householdId,
        ).map((docs) => _balancesFromExpenseDocs(householdId, uid, docs));
      });
    });
  }

  Stream<List<BalanceSummary>> watchAllBalances() {
    return _guardedStream(const <BalanceSummary>[], () {
      return _watchCurrentUid().switchMap((uid) {
        return watchGroups().switchMap((groups) {
          final householdIds = groups
              .map((group) => CloudIdCodec.groupDocId(group.id))
              .toList();
          if (householdIds.isEmpty) {
            return Stream.value(const <BalanceSummary>[]);
          }

          return Rx.combineLatestList(
            householdIds.map(_watchRawExpensesForHousehold).toList(),
          ).map((groups) {
            final merged = <BalanceSummary>[];
            for (var index = 0; index < householdIds.length; index++) {
              merged.addAll(
                _balancesFromExpenseDocs(
                  householdIds[index],
                  uid,
                  groups[index],
                ),
              );
            }
            merged.sort((a, b) => b.amount.compareTo(a.amount));
            return merged;
          });
        });
      });
    });
  }

  Stream<List<ReminderView>> watchReminders(String encodedGroupId) {
    final householdId = CloudIdCodec.groupDocId(encodedGroupId);
    return _guardedStream(const <ReminderView>[], () {
      return _households
          .doc(householdId)
          .collection('reminders')
          .orderBy('dueAt')
          .snapshots()
          .map(
            (snapshot) => snapshot.docs
                .map((doc) => _mapReminder(householdId, doc))
                .toList(),
          );
    });
  }

  Stream<List<PaymentHistoryView>> watchPaymentHistory(String encodedGroupId) {
    final householdId = CloudIdCodec.groupDocId(encodedGroupId);
    return _guardedStream(const <PaymentHistoryView>[], () {
      return _households
          .doc(householdId)
          .collection('payment_records')
          .orderBy('paidAt', descending: true)
          .snapshots()
          .map(
            (snapshot) => snapshot.docs
                .map((doc) => _mapPayment(householdId, doc))
                .toList(),
          );
    });
  }

  Stream<List<PaymentHistoryView>> watchExpensePaymentHistory(
    String encodedExpenseId,
  ) {
    final parts = CloudIdCodec.expenseParts(encodedExpenseId);
    return _guardedStream(const <PaymentHistoryView>[], () {
      return _households
          .doc(parts.householdId)
          .collection('payment_records')
          .where('expenseId', isEqualTo: parts.expenseId)
          .orderBy('paidAt', descending: true)
          .snapshots()
          .map(
            (snapshot) => snapshot.docs
                .map((doc) => _mapPayment(parts.householdId, doc))
                .toList(),
          );
    });
  }

  Stream<List<HouseholdActivityView>> watchActivity(String encodedGroupId) {
    final householdId = CloudIdCodec.groupDocId(encodedGroupId);
    return _guardedStream(const <HouseholdActivityView>[], () {
      return _households
          .doc(householdId)
          .collection('activity_events')
          .orderBy('occurredAt', descending: true)
          .limit(24)
          .snapshots()
          .map(
            (snapshot) => snapshot.docs
                .map((doc) => _mapActivity(householdId, doc))
                .toList(),
          );
    });
  }

  Stream<List<AnnualFootprintSummary>> watchAnnualFootprints(
    String encodedGroupId,
  ) {
    final householdId = CloudIdCodec.groupDocId(encodedGroupId);
    return _guardedStream(const <AnnualFootprintSummary>[], () {
      return Rx.combineLatest6(
        _households.doc(householdId).collection('members').snapshots(),
        _watchRawExpensesForHousehold(householdId),
        _households.doc(householdId).collection('payment_records').snapshots(),
        _households.doc(householdId).collection('grocery_lists').snapshots(),
        _households.doc(householdId).collection('shared_prices').snapshots(),
        _households.doc(householdId).collection('activity_events').snapshots(),
        (
          QuerySnapshot<Map<String, dynamic>> members,
          List<QueryDocumentSnapshot<Map<String, dynamic>>> expenses,
          QuerySnapshot<Map<String, dynamic>> payments,
          QuerySnapshot<Map<String, dynamic>> lists,
          QuerySnapshot<Map<String, dynamic>> prices,
          QuerySnapshot<Map<String, dynamic>> activity,
        ) {
          return _buildAnnualFootprints(
            members: members.docs,
            expenses: expenses,
            payments: payments.docs,
            lists: lists.docs,
            prices: prices.docs,
            activity: activity.docs,
          );
        },
      );
    });
  }

  Future<GroupEditorState?> getGroupEditorState(String encodedGroupId) async {
    await _ensureReady();
    final householdId = CloudIdCodec.groupDocId(encodedGroupId);
    final profile = await _requireProfile();
    final householdSnapshot = await _households.doc(householdId).get();
    if (!householdSnapshot.exists || householdSnapshot.data() == null) {
      return null;
    }

    final members = await _households
        .doc(householdId)
        .collection('members')
        .orderBy('displayName')
        .get();
    final myMember = members.docs.firstWhereOrNull(
      (doc) => doc.id == profile.uid,
    );
    return GroupEditorState(
      id: CloudIdCodec.group(householdId),
      name: householdSnapshot.data()!['name'] as String? ?? 'Household',
      description: householdSnapshot.data()!['description'] as String?,
      members: members.docs
          .map(
            (doc) => GroupMemberOption(
              id: CloudIdCodec.member(householdId, doc.id),
              name: doc.data()['displayName'] as String? ?? 'Member',
              isCurrentUser: doc.id == profile.uid,
              email: doc.data()['email'] as String?,
              role: (doc.data()['role'] as String? ?? 'member')
                  .trim()
                  .toLowerCase(),
              isOwner: (doc.data()['role'] as String?) == 'owner',
            ),
          )
          .toList(),
      isCloud: true,
      canInvite: _accessFromDocs(
        householdSnapshot.data(),
        myMember?.data(),
      ).canManageInvites,
      access: _accessFromDocs(householdSnapshot.data(), myMember?.data()),
      settings: _settingsFromHousehold(householdSnapshot.data()),
    );
  }

  Stream<T> _guardedStream<T>(T emptyValue, Stream<T> Function() builder) {
    return Stream.fromFuture(_bootstrapService.initialize()).switchMap((state) {
      if (!state.isReady) {
        return Stream.value(emptyValue);
      }
      return builder();
    });
  }

  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>>
  _watchRawExpensesForHousehold(String householdId) {
    return _households
        .doc(householdId)
        .collection('expenses')
        .orderBy('expenseDate', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs);
  }

  Stream<List<String>> _watchHouseholdIds() {
    return _watchCurrentUid().switchMap((uid) {
      if (uid == null) {
        return Stream.value(const <String>[]);
      }

      return _firestore
          .collectionGroup('members')
          .where('uid', isEqualTo: uid)
          .snapshots()
          .map((snapshot) {
            final ids = <String>{};
            for (final doc in snapshot.docs) {
              final householdRef = doc.reference.parent.parent;
              if (householdRef != null) {
                ids.add(householdRef.id);
              }
            }
            final sorted = ids.toList()..sort();
            return sorted;
          });
    });
  }

  Future<List<String>> _fetchHouseholdIds() async {
    final profile = await _requireProfile();
    final snapshot = await _firestore
        .collectionGroup('members')
        .where('uid', isEqualTo: profile.uid)
        .get();
    final ids = <String>{};
    for (final doc in snapshot.docs) {
      final householdRef = doc.reference.parent.parent;
      if (householdRef != null) {
        ids.add(householdRef.id);
      }
    }
    final sorted = ids.toList()..sort();
    return sorted;
  }

  Stream<String?> _watchCurrentUid() {
    return _auth.authStateChanges().map((user) => user?.uid).distinct();
  }

  Stream<OnlineUserProfile?> _watchCurrentUserProfile() {
    return _authRepository.watchSession().map((session) => session.profile);
  }

  Future<String> createGroup({
    required String name,
    String? description,
    HouseholdPermissionSettings settings = const HouseholdPermissionSettings(),
  }) async {
    await _ensureReady();
    final profile = await _requireProfile();
    final householdDoc = _households.doc();
    final now = Timestamp.now();

    await householdDoc.set({
      'name': name.trim(),
      'description': _trimOrNull(description),
      'ownerUid': profile.uid,
      'membersCanEditSharedPrices': settings.membersCanEditSharedPrices,
      'membersCanEditSharedLists': settings.membersCanEditSharedLists,
      'membersCanEditSharedExpenses': settings.membersCanEditSharedExpenses,
      'createdAt': now,
      'updatedAt': now,
      'isArchived': false,
    });

    await householdDoc.collection('members').doc(profile.uid).set({
      'uid': profile.uid,
      'displayName': profile.displayName,
      'email': profile.email,
      'role': 'owner',
      'createdAt': now,
      'updatedAt': now,
    });

    await householdDoc.collection('activity_events').add({
      'type': 'household_created',
      'actorUid': profile.uid,
      'actorName': profile.displayName,
      'title': name.trim(),
      'occurredAt': now,
      'createdAt': now,
    });

    return CloudIdCodec.group(householdDoc.id);
  }

  Future<void> updateGroup({
    required String groupId,
    required String name,
    String? description,
  }) async {
    final householdId = CloudIdCodec.groupDocId(groupId);
    await _ensureManager(householdId);
    await _households.doc(householdId).update({
      'name': name.trim(),
      'description': _trimOrNull(description),
      'updatedAt': Timestamp.now(),
    });
  }

  Future<void> archiveGroup(String groupId) async {
    final householdId = CloudIdCodec.groupDocId(groupId);
    await _ensureManager(householdId);
    await _households.doc(householdId).update({
      'isArchived': true,
      'updatedAt': Timestamp.now(),
    });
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
    await _ensureReady();
    final householdId = CloudIdCodec.groupDocId(groupId);
    await _ensureCanEditSharedExpenses(householdId);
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

    final profile = await _requireProfile();
    final members = await _households
        .doc(householdId)
        .collection('members')
        .get();
    if (members.docs.isEmpty) {
      throw StateError('Add members before saving this expense.');
    }
    final memberNames = {
      for (final doc in members.docs)
        doc.id: doc.data()['displayName'] as String? ?? 'Member',
    };
    final payer = CloudIdCodec.memberParts(payerMemberId);
    if (!memberNames.containsKey(payer.memberId)) {
      throw StateError('The selected payer is no longer in this household.');
    }
    if (!memberShares.containsKey(payerMemberId)) {
      throw StateError('The payer must be included in the split.');
    }
    for (final memberId in memberShares.keys) {
      final memberParts = CloudIdCodec.memberParts(memberId);
      if (memberParts.householdId != householdId ||
          !memberNames.containsKey(memberParts.memberId)) {
        throw StateError(
          'One of the split members is no longer in this household.',
        );
      }
    }
    if (percentages != null) {
      for (final memberId in percentages.keys) {
        final memberParts = CloudIdCodec.memberParts(memberId);
        if (memberParts.householdId != householdId ||
            !memberNames.containsKey(memberParts.memberId)) {
          throw StateError(
            'One of the percentage split members is no longer in this household.',
          );
        }
      }
    }

    final normalized = _normalizeShares(memberShares, totalAmount);
    final expenseDoc = _households
        .doc(householdId)
        .collection('expenses')
        .doc();
    final now = Timestamp.now();

    await expenseDoc.set({
      'title': resolvedTitle,
      'category': resolvedCategory,
      'payerMemberId': payer.memberId,
      'payerName': memberNames[payer.memberId] ?? profile.displayName,
      'totalAmount': totalAmount,
      'splitType': splitType,
      'notes': _trimOrNull(notes),
      'expenseDate': Timestamp.fromDate(expenseDate),
      'isSettled': normalized.entries.every(
        (entry) =>
            CloudIdCodec.memberParts(entry.key).memberId == payer.memberId,
      ),
      'createdAt': now,
      'updatedAt': now,
      'createdByUid': profile.uid,
      'splits': [
        for (final entry in normalized.entries)
          {
            'id': CloudIdCodec.memberParts(entry.key).memberId,
            'memberId': CloudIdCodec.memberParts(entry.key).memberId,
            'memberName':
                memberNames[CloudIdCodec.memberParts(entry.key).memberId] ??
                'Member',
            'amountOwed': _round(entry.value),
            'percentage': percentages == null ? null : percentages[entry.key],
            'isSettled':
                CloudIdCodec.memberParts(entry.key).memberId == payer.memberId,
          },
      ],
    });

    await _logActivity(
      householdId: householdId,
      type: 'expense_added',
      actorUid: profile.uid,
      actorName: profile.displayName,
      title: resolvedTitle,
      amount: totalAmount,
      occurredAt: expenseDate,
    );

    return CloudIdCodec.expense(householdId, expenseDoc.id);
  }

  Future<void> settleSplit({
    required String groupId,
    required String expenseId,
    required String splitId,
    required String fromMemberId,
    required String toMemberId,
    required double amount,
  }) async {
    await _ensureReady();
    final householdId = CloudIdCodec.groupDocId(groupId);
    await _ensureCanEditSharedExpenses(householdId);
    if (amount <= 0) {
      throw StateError('Enter a valid settlement amount.');
    }
    if (fromMemberId.trim().isEmpty || toMemberId.trim().isEmpty) {
      throw StateError('Missing member details for this settlement.');
    }

    final expenseParts = CloudIdCodec.expenseParts(expenseId);
    final expenseRef = _households
        .doc(householdId)
        .collection('expenses')
        .doc(expenseParts.expenseId);
    final fromParts = CloudIdCodec.memberParts(fromMemberId);
    final toParts = CloudIdCodec.memberParts(toMemberId);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(expenseRef);
      final data = snapshot.data();
      if (!snapshot.exists || data == null) {
        throw StateError('Expense not found.');
      }

      final payerMemberId = data['payerMemberId'] as String? ?? '';
      if (payerMemberId != toParts.memberId) {
        throw StateError('The payee for this settlement is missing.');
      }

      final splits = List<Map<String, dynamic>>.from(
        (data['splits'] as List<dynamic>? ?? const []).map(
          (item) => Map<String, dynamic>.from(item as Map),
        ),
      );
      final splitIndex = splits.indexWhere(
        (split) =>
            (split['id'] as String? ?? '') == splitId ||
            (split['memberId'] as String? ?? '') == fromParts.memberId,
      );
      if (splitIndex == -1) {
        throw StateError('This split is no longer available.');
      }

      final split = splits[splitIndex];
      if ((split['memberId'] as String? ?? '') != fromParts.memberId) {
        throw StateError(
          'This settlement no longer matches the selected member.',
        );
      }
      if (split['isSettled'] == true) {
        throw StateError('This split has already been settled.');
      }
      if (fromParts.memberId == payerMemberId) {
        throw StateError('The payer share does not need settling.');
      }

      final settledAmount = _round(
        (split['amountOwed'] as num?)?.toDouble() ?? amount,
      );
      split['isSettled'] = true;
      final isSettled = splits.every((item) => item['isSettled'] == true);

      transaction.update(expenseRef, {
        'splits': splits,
        'isSettled': isSettled,
        'updatedAt': Timestamp.now(),
      });
      final paymentRef = _households
          .doc(householdId)
          .collection('payment_records')
          .doc();
      transaction.set(paymentRef, {
        'fromMemberId': fromParts.memberId,
        'fromMemberName': _memberNameFromSplits(data, fromParts.memberId),
        'toMemberId': toParts.memberId,
        'toMemberName': _memberNameFromSplits(data, toParts.memberId),
        'expenseId': expenseParts.expenseId,
        'expenseTitle': data['title'] as String?,
        'amount': settledAmount,
        'paidAt': Timestamp.now(),
        'notes': null,
      });
      final activityRef = _households
          .doc(householdId)
          .collection('activity_events')
          .doc();
      transaction.set(activityRef, {
        'type': 'payment_settled',
        'actorUid': _auth.currentUser?.uid,
        'actorName': _memberNameFromSplits(data, fromParts.memberId),
        'title': data['title'] as String? ?? 'shared expense',
        'amount': settledAmount,
        'occurredAt': Timestamp.now(),
        'createdAt': Timestamp.now(),
      });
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
    await _ensureReady();
    final householdId = CloudIdCodec.groupDocId(groupId);
    await _ensureCanEditSharedExpenses(householdId);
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
    final reminderRef = _households
        .doc(householdId)
        .collection('reminders')
        .doc();

    await reminderRef.set({
      'title': resolvedTitle,
      'body': _trimOrNull(body),
      'kind': kind,
      'recurrenceRule': _trimOrNull(recurrenceRule),
      'categoryHint': _trimOrNull(categoryHint),
      'amountHint': amountHint,
      'payerMemberId': payerMemberId == null
          ? null
          : CloudIdCodec.memberParts(payerMemberId).memberId,
      'splitTypeHint': _trimOrNull(splitTypeHint),
      'expenseId': expenseId == null
          ? null
          : CloudIdCodec.expenseParts(expenseId).expenseId,
      'dueAt': Timestamp.fromDate(dueAt),
      'notificationsEnabled': notificationsEnabled,
      'isCompleted': false,
      'createdAt': Timestamp.now(),
      'updatedAt': Timestamp.now(),
    });

    return CloudIdCodec.reminder(householdId, reminderRef.id);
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
    await _ensureReady();
    final parts = CloudIdCodec.reminderParts(reminderId);
    await _ensureCanEditSharedExpenses(parts.householdId);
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

    await _households
        .doc(parts.householdId)
        .collection('reminders')
        .doc(parts.reminderId)
        .update({
          'title': resolvedTitle,
          'body': _trimOrNull(body),
          'kind': kind,
          'recurrenceRule': _trimOrNull(recurrenceRule),
          'categoryHint': _trimOrNull(categoryHint),
          'amountHint': amountHint,
          'payerMemberId': payerMemberId == null
              ? null
              : CloudIdCodec.memberParts(payerMemberId).memberId,
          'splitTypeHint': _trimOrNull(splitTypeHint),
          'dueAt': Timestamp.fromDate(dueAt),
          'notificationsEnabled': notificationsEnabled,
          'isCompleted': isCompleted,
          'updatedAt': Timestamp.now(),
        });
  }

  Future<void> deleteReminder(String encodedReminderId) async {
    await _ensureReady();
    final parts = CloudIdCodec.reminderParts(encodedReminderId);
    await _ensureCanEditSharedExpenses(parts.householdId);
    await _households
        .doc(parts.householdId)
        .collection('reminders')
        .doc(parts.reminderId)
        .delete();
  }

  Future<void> setReminderNotifications(
    String encodedReminderId,
    bool enabled,
  ) async {
    await _ensureReady();
    final parts = CloudIdCodec.reminderParts(encodedReminderId);
    await _ensureCanEditSharedExpenses(parts.householdId);
    await _households
        .doc(parts.householdId)
        .collection('reminders')
        .doc(parts.reminderId)
        .update({
          'notificationsEnabled': enabled,
          'updatedAt': Timestamp.now(),
        });
  }

  Future<void> toggleReminder(String encodedReminderId, bool completed) async {
    await _ensureReady();
    final parts = CloudIdCodec.reminderParts(encodedReminderId);
    await _ensureCanEditSharedExpenses(parts.householdId);
    await _households
        .doc(parts.householdId)
        .collection('reminders')
        .doc(parts.reminderId)
        .update({'isCompleted': completed, 'updatedAt': Timestamp.now()});
  }

  Future<ReminderView?> advanceRecurringReminder(
    String encodedReminderId,
  ) async {
    await _ensureReady();
    final parts = CloudIdCodec.reminderParts(encodedReminderId);
    await _ensureCanEditSharedExpenses(parts.householdId);
    final ref = _households
        .doc(parts.householdId)
        .collection('reminders')
        .doc(parts.reminderId);
    final snapshot = await ref.get();
    final data = snapshot.data();
    if (!snapshot.exists || data == null) {
      return null;
    }

    final recurrenceRule = data['recurrenceRule'] as String?;
    if (recurrenceRule == null) {
      return null;
    }

    final dueAt = _asDateTime(data['dueAt']) ?? DateTime.now();
    final nextDueAt = nextReminderDueAt(
      dueAt,
      recurrenceRule,
      after: DateTime.now(),
    );
    await ref.update({
      'dueAt': Timestamp.fromDate(nextDueAt),
      'isCompleted': false,
      'updatedAt': Timestamp.now(),
    });

    final updated = await ref.get();
    if (!updated.exists || updated.data() == null) {
      return null;
    }
    return _mapReminder(parts.householdId, updated);
  }

  Future<ReminderView?> getReminderById(String encodedReminderId) async {
    await _ensureReady();
    final parts = CloudIdCodec.reminderParts(encodedReminderId);
    final snapshot = await _households
        .doc(parts.householdId)
        .collection('reminders')
        .doc(parts.reminderId)
        .get();
    if (!snapshot.exists || snapshot.data() == null) {
      return null;
    }
    return _mapReminder(parts.householdId, snapshot);
  }

  Future<List<ReminderView>> getAllReminders() async {
    final state = await _bootstrapService.initialize();
    if (!state.isReady) {
      return const <ReminderView>[];
    }

    final householdIds = await _fetchHouseholdIds();
    final reminders = <ReminderView>[];
    for (final householdId in householdIds) {
      final snapshot = await _households
          .doc(householdId)
          .collection('reminders')
          .orderBy('dueAt')
          .get();
      reminders.addAll(
        snapshot.docs.map((doc) => _mapReminder(householdId, doc)),
      );
    }

    reminders.sort((a, b) => a.dueAt.compareTo(b.dueAt));
    return reminders;
  }

  Future<void> updateMemberRole({
    required String groupId,
    required String memberId,
    required String role,
  }) async {
    final householdId = CloudIdCodec.groupDocId(groupId);
    await _ensureManager(householdId);
    final normalizedRole = role.trim().toLowerCase();
    if (normalizedRole != 'admin' && normalizedRole != 'member') {
      throw StateError('That role is not supported.');
    }
    final memberParts = CloudIdCodec.memberParts(memberId);
    final memberRef = _households
        .doc(householdId)
        .collection('members')
        .doc(memberParts.memberId);
    final memberSnapshot = await memberRef.get();
    final currentRole = memberSnapshot.data()?['role'] as String?;
    if (currentRole == 'owner') {
      throw StateError('The owner role cannot be changed.');
    }
    final profile = await _requireProfile();
    await memberRef.update({
      'role': normalizedRole,
      'updatedAt': Timestamp.now(),
    });
    await _logActivity(
      householdId: householdId,
      type: 'member_role_changed',
      actorUid: profile.uid,
      actorName: profile.displayName,
      title:
          '${memberSnapshot.data()?['displayName'] as String? ?? 'Member'} to ${normalizedRole == 'admin' ? 'Admin' : 'Member'}',
    );
  }

  Future<void> updateHouseholdSettings({
    required String groupId,
    required HouseholdPermissionSettings settings,
  }) async {
    final householdId = CloudIdCodec.groupDocId(groupId);
    await _ensureManager(householdId);
    final profile = await _requireProfile();
    await _households.doc(householdId).update({
      'membersCanEditSharedPrices': settings.membersCanEditSharedPrices,
      'membersCanEditSharedLists': settings.membersCanEditSharedLists,
      'membersCanEditSharedExpenses': settings.membersCanEditSharedExpenses,
      'updatedAt': Timestamp.now(),
    });
    await _logActivity(
      householdId: householdId,
      type: 'household_settings_updated',
      actorUid: profile.uid,
      actorName: profile.displayName,
    );
  }

  Future<void> saveGroupBudget({
    required String groupId,
    required double amount,
    required String period,
  }) async {
    final householdId = CloudIdCodec.groupDocId(groupId);
    await _ensureManager(householdId);
    if (amount <= 0) {
      throw StateError('Enter a budget amount greater than zero.');
    }

    final normalizedPeriod = period.trim().toLowerCase();
    if (!AppConstants.budgetPeriods.contains(normalizedPeriod)) {
      throw StateError('That budget period is not supported.');
    }

    await _households.doc(householdId).update({
      'budgetAmount': _round(amount),
      'budgetPeriod': normalizedPeriod,
      'budgetUpdatedAt': Timestamp.now(),
      'updatedAt': Timestamp.now(),
    });
  }

  Future<void> clearGroupBudget(String groupId) async {
    final householdId = CloudIdCodec.groupDocId(groupId);
    await _ensureManager(householdId);
    await _households.doc(householdId).update({
      'budgetAmount': FieldValue.delete(),
      'budgetPeriod': FieldValue.delete(),
      'budgetUpdatedAt': FieldValue.delete(),
      'updatedAt': Timestamp.now(),
    });
  }

  Future<HouseholdInvite> createInvite({
    required String groupId,
    Duration expiresIn = const Duration(days: 7),
    int maxUses = 10,
  }) async {
    final profile = await _requireProfile();
    final householdId = CloudIdCodec.groupDocId(groupId);
    await _ensureManager(householdId);

    final household = await _households.doc(householdId).get();
    final householdData = household.data();
    if (!household.exists || householdData == null) {
      throw StateError('Household not found.');
    }

    final inviteCode = _generateInviteCode();
    final createdAt = DateTime.now();
    final expiresAt = createdAt.add(expiresIn);

    await _invites.doc(inviteCode).set({
      'inviteCode': inviteCode,
      'householdId': householdId,
      'householdName': householdData['name'] as String? ?? 'Household',
      'createdBy': profile.uid,
      'createdByName': profile.displayName,
      'createdAt': Timestamp.fromDate(createdAt),
      'expiresAt': Timestamp.fromDate(expiresAt),
      'maxUses': maxUses,
      'currentUses': 0,
      'active': true,
    });

    return HouseholdInvite(
      inviteCode: inviteCode,
      householdId: householdId,
      householdName: householdData['name'] as String? ?? 'Household',
      createdBy: profile.displayName,
      createdAt: createdAt,
      expiresAt: expiresAt,
      maxUses: maxUses,
      currentUses: 0,
      active: true,
      sharePayload: 'haticart://join?code=$inviteCode',
    );
  }

  Future<HouseholdJoinPreview> previewInvite(String rawInput) async {
    final profile = await _requireProfile();
    final inviteCode = extractInviteCode(rawInput);
    if (inviteCode == null) {
      throw StateError('That QR or code is not a valid HatiCart invite.');
    }

    final inviteSnapshot = await _invites.doc(inviteCode).get();
    if (!inviteSnapshot.exists || inviteSnapshot.data() == null) {
      return HouseholdJoinPreview(
        inviteCode: inviteCode,
        householdId: '',
        householdName: 'Invite not found',
        createdByName: '',
        expiresAt: DateTime.now(),
        currentUses: 0,
        maxUses: 0,
        isAlreadyMember: false,
        isValid: false,
        message: 'This invite does not exist anymore.',
      );
    }

    final invite = inviteSnapshot.data()!;
    final householdId = invite['householdId'] as String? ?? '';
    final householdSnapshot = await _households.doc(householdId).get();
    final memberSnapshot = await _households
        .doc(householdId)
        .collection('members')
        .doc(profile.uid)
        .get();

    final expiresAt = _asDateTime(invite['expiresAt']) ?? DateTime.now();
    final currentUses = (invite['currentUses'] as num?)?.toInt() ?? 0;
    final maxUses = (invite['maxUses'] as num?)?.toInt() ?? 0;
    final active = invite['active'] == true;
    final isExpired = DateTime.now().isAfter(expiresAt);
    final exhausted = currentUses >= maxUses;
    final isAlreadyMember = memberSnapshot.exists;

    return HouseholdJoinPreview(
      inviteCode: inviteCode,
      householdId: householdId,
      householdName:
          householdSnapshot.data()?['name'] as String? ??
          invite['householdName'] as String? ??
          'Household',
      createdByName: invite['createdByName'] as String? ?? 'Owner',
      expiresAt: expiresAt,
      currentUses: currentUses,
      maxUses: maxUses,
      isAlreadyMember: isAlreadyMember,
      isValid: active && !isExpired && !exhausted && householdSnapshot.exists,
      message: isAlreadyMember
          ? 'You are already a member of this household.'
          : !active
          ? 'This invite has been turned off.'
          : isExpired
          ? 'This invite has expired.'
          : exhausted
          ? 'This invite has reached its use limit.'
          : 'Ready to join.',
    );
  }

  Future<String> joinHousehold(String rawInput) async {
    final profile = await _requireProfile();
    final preview = await previewInvite(rawInput);

    if (preview.isAlreadyMember) {
      return CloudIdCodec.group(preview.householdId);
    }
    if (!preview.isValid) {
      throw StateError(preview.message);
    }

    final inviteRef = _invites.doc(preview.inviteCode);
    final memberRef = _households
        .doc(preview.householdId)
        .collection('members')
        .doc(profile.uid);

    await _firestore.runTransaction((transaction) async {
      final inviteSnapshot = await transaction.get(inviteRef);
      final memberSnapshot = await transaction.get(memberRef);
      if (memberSnapshot.exists) {
        return;
      }
      final inviteData = inviteSnapshot.data();
      if (!inviteSnapshot.exists || inviteData == null) {
        throw StateError('Invite not found.');
      }

      final expiresAt = _asDateTime(inviteData['expiresAt']) ?? DateTime.now();
      final currentUses = (inviteData['currentUses'] as num?)?.toInt() ?? 0;
      final maxUses = (inviteData['maxUses'] as num?)?.toInt() ?? 0;
      final active = inviteData['active'] == true;
      if (!active ||
          currentUses >= maxUses ||
          DateTime.now().isAfter(expiresAt)) {
        throw StateError('This invite is no longer valid.');
      }

      final now = Timestamp.now();
      transaction.set(memberRef, {
        'uid': profile.uid,
        'displayName': profile.displayName,
        'email': profile.email,
        'role': 'member',
        'joinInviteCode': preview.inviteCode,
        'createdAt': now,
        'updatedAt': now,
      });
      transaction.update(inviteRef, {'currentUses': currentUses + 1});
      final activityRef = _households
          .doc(preview.householdId)
          .collection('activity_events')
          .doc();
      transaction.set(activityRef, {
        'type': 'member_joined',
        'actorUid': profile.uid,
        'actorName': profile.displayName,
        'title': profile.displayName,
        'occurredAt': now,
        'createdAt': now,
      });
    });

    return CloudIdCodec.group(preview.householdId);
  }

  String? extractInviteCode(String rawInput) {
    final value = rawInput.trim();
    if (value.isEmpty) {
      return null;
    }

    final uri = Uri.tryParse(value);
    if (uri != null && uri.scheme == 'haticart') {
      final code = uri.queryParameters['code']?.trim();
      if (code != null && code.isNotEmpty) {
        return code.toUpperCase();
      }
    }

    return RegExp(r'^[A-Z0-9]{6,12}$').hasMatch(value.toUpperCase())
        ? value.toUpperCase()
        : null;
  }

  GroupSummary _mapGroupSummary(
    String householdId,
    String? currentUid,
    DocumentSnapshot<Map<String, dynamic>> household,
    QuerySnapshot<Map<String, dynamic>> members,
    QuerySnapshot<Map<String, dynamic>> expenses,
  ) {
    final householdData = household.data() ?? <String, dynamic>{};
    final recentThreshold = DateTime.now().subtract(const Duration(days: 30));
    final recentExpenseCount = expenses.docs.where((doc) {
      final expenseDate =
          _asDateTime(doc.data()['expenseDate']) ?? DateTime.now();
      return expenseDate.isAfter(recentThreshold);
    }).length;
    final unsettledTotal = expenses.docs.fold<double>(0, (runningTotal, doc) {
      final splits = _splitsFromExpenseData(householdId, doc.data());
      return runningTotal +
          splits
              .where((split) => !split.isSettled)
              .fold<double>(0, (total, split) => total + split.amountOwed);
    });
    return GroupSummary(
      id: CloudIdCodec.group(householdId),
      name: householdData['name'] as String? ?? 'Household',
      description: householdData['description'] as String?,
      memberCount: members.docs.length,
      unsettledTotal: _round(unsettledTotal),
      recentExpenseCount: recentExpenseCount,
      budget: _budgetFromHousehold(householdData),
      isCloud: true,
      access: _accessFromDocs(
        householdData,
        members.docs.firstWhereOrNull((doc) => doc.id == currentUid)?.data(),
      ),
      isArchived: householdData['isArchived'] == true,
    );
  }

  Stream<GroupSummary> _watchGroupSummary(String householdId) {
    final householdRef = _households.doc(householdId);
    return _watchCurrentUid().switchMap((uid) {
      return Rx.combineLatest3(
        householdRef.snapshots(),
        householdRef.collection('members').snapshots(),
        householdRef.collection('expenses').snapshots(),
        (
          DocumentSnapshot<Map<String, dynamic>> household,
          QuerySnapshot<Map<String, dynamic>> members,
          QuerySnapshot<Map<String, dynamic>> expenses,
        ) {
          return _mapGroupSummary(
            householdId,
            uid,
            household,
            members,
            expenses,
          );
        },
      );
    });
  }

  GroupExpenseView _mapExpenseDoc(
    String householdId,
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    final splits = _splitsFromExpenseData(householdId, data);
    final outstanding = splits
        .where((split) => !split.isSettled)
        .fold<double>(0, (total, split) => total + split.amountOwed);

    return GroupExpenseView(
      id: CloudIdCodec.expense(householdId, doc.id),
      groupId: CloudIdCodec.group(householdId),
      title: data['title'] as String? ?? 'Expense',
      category: data['category'] as String? ?? 'Other',
      payerName: data['payerName'] as String? ?? 'Member',
      payerMemberId: CloudIdCodec.member(
        householdId,
        data['payerMemberId'] as String? ?? '',
      ),
      totalAmount: (data['totalAmount'] as num?)?.toDouble() ?? 0,
      splitType: data['splitType'] as String? ?? 'equal',
      notes: data['notes'] as String?,
      expenseDate: _asDateTime(data['expenseDate']) ?? DateTime.now(),
      isSettled: data['isSettled'] == true,
      outstandingAmount: _round(outstanding),
      isCloud: true,
    );
  }

  List<ExpenseSplitView> _splitsFromExpenseData(
    String householdId,
    Map<String, dynamic> data,
  ) {
    final rawSplits = List<Map<String, dynamic>>.from(
      (data['splits'] as List<dynamic>? ?? const []).map(
        (item) => Map<String, dynamic>.from(item as Map),
      ),
    );
    rawSplits.sort((a, b) {
      final first = a['memberName'] as String? ?? '';
      final second = b['memberName'] as String? ?? '';
      return first.toLowerCase().compareTo(second.toLowerCase());
    });

    return rawSplits
        .map(
          (split) => ExpenseSplitView(
            id: split['id'] as String? ?? '',
            memberId: CloudIdCodec.member(
              householdId,
              split['memberId'] as String? ?? '',
            ),
            memberName: split['memberName'] as String? ?? 'Member',
            amountOwed: (split['amountOwed'] as num?)?.toDouble() ?? 0,
            percentage: (split['percentage'] as num?)?.toDouble(),
            isSettled: split['isSettled'] == true,
          ),
        )
        .toList();
  }

  List<BalanceSummary> _balancesFromExpenseDocs(
    String householdId,
    String? currentUid,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final pairBalances = <String, _BalanceAccumulator>{};

    for (final doc in docs) {
      final data = doc.data();
      final payerMemberId = data['payerMemberId'] as String? ?? '';
      final payerName = data['payerName'] as String? ?? 'Member';
      final splits = _splitsFromExpenseData(householdId, data);

      for (final split in splits.where((item) => !item.isSettled)) {
        final debtorParts = CloudIdCodec.memberParts(split.memberId);
        if (debtorParts.memberId == payerMemberId) {
          continue;
        }

        final ordered = [debtorParts.memberId, payerMemberId]..sort();
        final key = '${ordered.first}|${ordered.last}';
        final sign = debtorParts.memberId == ordered.first ? 1 : -1;
        final previous = pairBalances[key];
        final currentAmount =
            (previous?.amount ?? 0) + (split.amountOwed * sign);
        pairBalances[key] = _BalanceAccumulator(
          debtorId: debtorParts.memberId,
          debtorName: split.memberName,
          debtorIsCurrentUser: debtorParts.memberId == currentUid,
          creditorId: payerMemberId,
          creditorName: payerName,
          creditorIsCurrentUser: payerMemberId == currentUid,
          amount: currentAmount,
        );
      }
    }

    final balances = <BalanceSummary>[];
    for (final entry in pairBalances.values) {
      if (entry.amount.abs() < 0.01) {
        continue;
      }

      final debtorName = entry.amount > 0
          ? entry.debtorName
          : entry.creditorName;
      final creditorName = entry.amount > 0
          ? entry.creditorName
          : entry.debtorName;
      final debtorId = entry.amount > 0 ? entry.debtorId : entry.creditorId;
      final creditorId = entry.amount > 0 ? entry.creditorId : entry.debtorId;
      final debtorIsCurrentUser = entry.amount > 0
          ? entry.debtorIsCurrentUser
          : entry.creditorIsCurrentUser;
      final creditorIsCurrentUser = entry.amount > 0
          ? entry.creditorIsCurrentUser
          : entry.debtorIsCurrentUser;

      balances.add(
        BalanceSummary(
          debtorMemberId: CloudIdCodec.member(householdId, debtorId),
          debtorName: debtorName,
          debtorIsCurrentUser: debtorIsCurrentUser,
          creditorMemberId: CloudIdCodec.member(householdId, creditorId),
          creditorName: creditorName,
          creditorIsCurrentUser: creditorIsCurrentUser,
          amount: _round(entry.amount.abs()),
        ),
      );
    }
    balances.sort((a, b) => b.amount.compareTo(a.amount));
    return balances;
  }

  ReminderView _mapReminder(
    String householdId,
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    final payerMemberId = data['payerMemberId'] as String?;
    final expenseId = data['expenseId'] as String?;

    return ReminderView(
      id: CloudIdCodec.reminder(householdId, doc.id),
      groupId: CloudIdCodec.group(householdId),
      title: data['title'] as String? ?? 'Reminder',
      body: data['body'] as String?,
      kind: data['kind'] as String? ?? 'manual',
      recurrenceRule: data['recurrenceRule'] as String?,
      categoryHint: data['categoryHint'] as String?,
      amountHint: (data['amountHint'] as num?)?.toDouble(),
      payerMemberId: payerMemberId == null
          ? null
          : CloudIdCodec.member(householdId, payerMemberId),
      payerName: null,
      splitTypeHint: data['splitTypeHint'] as String?,
      dueAt: _asDateTime(data['dueAt']) ?? DateTime.now(),
      notificationsEnabled: data['notificationsEnabled'] != false,
      isCompleted: data['isCompleted'] == true,
      expenseTitle: expenseId == null ? null : data['expenseTitle'] as String?,
    );
  }

  PaymentHistoryView _mapPayment(
    String householdId,
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    final expenseId = data['expenseId'] as String?;

    return PaymentHistoryView(
      id: CloudIdCodec.payment(householdId, doc.id),
      groupId: CloudIdCodec.group(householdId),
      expenseId: expenseId == null
          ? null
          : CloudIdCodec.expense(householdId, expenseId),
      fromMemberName: data['fromMemberName'] as String? ?? 'Member',
      toMemberName: data['toMemberName'] as String? ?? 'Member',
      amount: (data['amount'] as num?)?.toDouble() ?? 0,
      paidAt: _asDateTime(data['paidAt']) ?? DateTime.now(),
      notes: data['notes'] as String?,
      expenseTitle: data['expenseTitle'] as String?,
      isCloud: true,
    );
  }

  HouseholdActivityView _mapActivity(
    String householdId,
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return HouseholdActivityView(
      id: doc.id,
      groupId: CloudIdCodec.group(householdId),
      type: data['type'] as String? ?? 'activity',
      actorName: data['actorName'] as String? ?? 'Someone',
      title: data['title'] as String?,
      occurredAt: _asDateTime(data['occurredAt']) ?? DateTime.now(),
      amount: (data['amount'] as num?)?.toDouble(),
      isCloud: true,
    );
  }

  Future<void> _logActivity({
    required String householdId,
    required String type,
    String? actorUid,
    String? actorName,
    String? title,
    double? amount,
    DateTime? occurredAt,
  }) async {
    await _households.doc(householdId).collection('activity_events').add({
      'type': type,
      'actorUid': actorUid ?? _auth.currentUser?.uid,
      'actorName': actorName ?? 'Someone',
      'title': _trimOrNull(title),
      'amount': amount == null ? null : _round(amount),
      'occurredAt': Timestamp.fromDate(occurredAt ?? DateTime.now()),
      'createdAt': Timestamp.now(),
    });
  }

  Future<OnlineUserProfile> _requireProfile() async {
    final profile = await _authRepository.currentProfile();
    if (profile == null) {
      throw StateError('Sign in first to use online household sharing.');
    }
    return profile;
  }

  Future<void> _ensureReady() async {
    final state = await _bootstrapService.initialize();
    if (!state.isReady) {
      throw StateError(state.message);
    }
  }

  Future<void> _ensureManager(String householdId) async {
    final profile = await _requireProfile();
    final snapshot = await _households
        .doc(householdId)
        .collection('members')
        .doc(profile.uid)
        .get();
    final role = snapshot.data()?['role'] as String?;
    if (role != 'owner' && role != 'admin') {
      throw StateError('Only the household owner or admin can do that.');
    }
  }

  Future<void> _ensureCanEditSharedExpenses(String householdId) async {
    final access = await _accessForHousehold(householdId);
    if (!access.canEditSharedExpenses) {
      throw StateError('Only admins can edit shared expenses right now.');
    }
  }

  String _generateInviteCode() {
    const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final random = Random.secure();
    return List.generate(
      8,
      (_) => alphabet[random.nextInt(alphabet.length)],
    ).join();
  }

  String _memberNameFromSplits(Map<String, dynamic> expense, String memberId) {
    final splits = List<Map<String, dynamic>>.from(
      (expense['splits'] as List<dynamic>? ?? const []).map(
        (item) => Map<String, dynamic>.from(item as Map),
      ),
    );
    for (final split in splits) {
      if (split['memberId'] == memberId) {
        return split['memberName'] as String? ?? 'Member';
      }
    }
    if (expense['payerMemberId'] == memberId) {
      return expense['payerName'] as String? ?? 'Member';
    }
    return 'Member';
  }

  HouseholdPermissionSettings _settingsFromHousehold(
    Map<String, dynamic>? householdData,
  ) {
    return HouseholdPermissionSettings(
      membersCanEditSharedPrices:
          householdData?['membersCanEditSharedPrices'] == true,
      membersCanEditSharedLists:
          householdData?['membersCanEditSharedLists'] != false,
      membersCanEditSharedExpenses:
          householdData?['membersCanEditSharedExpenses'] != false,
    );
  }

  GroupBudgetConfig? _budgetFromHousehold(Map<String, dynamic>? householdData) {
    final amount = (householdData?['budgetAmount'] as num?)?.toDouble();
    final period = (householdData?['budgetPeriod'] as String?)
        ?.trim()
        .toLowerCase();
    if (amount == null ||
        amount <= 0 ||
        period == null ||
        !AppConstants.budgetPeriods.contains(period)) {
      return null;
    }

    return GroupBudgetConfig(
      amount: _round(amount),
      period: period,
      updatedAt: _asDateTime(householdData?['budgetUpdatedAt']),
    );
  }

  GroupAccess _accessFromDocs(
    Map<String, dynamic>? householdData,
    Map<String, dynamic>? memberData,
  ) {
    return GroupAccess(
      role: (memberData?['role'] as String? ?? 'member').trim().toLowerCase(),
      isCloud: true,
      settings: _settingsFromHousehold(householdData),
    );
  }

  Future<GroupAccess> _accessForHousehold(String householdId) async {
    final profile = await _requireProfile();
    final household = await _households.doc(householdId).get();
    final member = await _households
        .doc(householdId)
        .collection('members')
        .doc(profile.uid)
        .get();
    return _accessFromDocs(household.data(), member.data());
  }

  List<AnnualFootprintSummary> _buildAnnualFootprints({
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> members,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> expenses,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> payments,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> lists,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> prices,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> activity,
  }) {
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
      final createdAt = _asDateTime(member.data()['createdAt']);
      if (createdAt != null) {
        apply(at: createdAt, update: (item) => item.membersJoined += 1);
      }
    }
    for (final expense in expenses) {
      final expenseDate = _asDateTime(expense.data()['expenseDate']);
      if (expenseDate != null) {
        final category = expense.data()['category'] as String? ?? 'Other';
        final yearlyCategoryTotals = categoryTotals.putIfAbsent(
          expenseDate.year,
          () => <String, double>{},
        );
        yearlyCategoryTotals[category] =
            (yearlyCategoryTotals[category] ?? 0) +
            ((expense.data()['totalAmount'] as num?)?.toDouble() ?? 0);
        apply(
          at: expenseDate,
          update: (item) {
            item.sharedExpensesAdded += 1;
            item.totalHouseholdSpending +=
                (expense.data()['totalAmount'] as num?)?.toDouble() ?? 0;
          },
        );
      }
    }
    for (final payment in payments) {
      final paidAt = _asDateTime(payment.data()['paidAt']);
      if (paidAt != null) {
        apply(at: paidAt, update: (item) => item.settlementsCompleted += 1);
      }
    }
    for (final list in lists) {
      final createdAt = _asDateTime(list.data()['createdAt']);
      if (createdAt != null) {
        apply(at: createdAt, update: (item) => item.listsCreated += 1);
      }
    }
    for (final price in prices) {
      final purchasedAt = _asDateTime(price.data()['purchasedAt']);
      if (purchasedAt != null) {
        apply(
          at: purchasedAt,
          update: (item) {
            item.groceryEntriesAdded += 1;
            item.totalHouseholdSpending +=
                (price.data()['price'] as num?)?.toDouble() ?? 0;
          },
        );
      }
    }
    for (final event in activity.where(
      (doc) => doc.data()['type'] == 'shared_price_updated',
    )) {
      final occurredAt = _asDateTime(event.data()['occurredAt']);
      if (occurredAt != null) {
        apply(at: occurredAt, update: (item) => item.sharedPriceUpdates += 1);
      }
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
    final sum = shares.values.fold<double>(0, (total, value) => total + value);
    if (sum <= 0) {
      return shares;
    }

    final entries = shares.entries.toList();
    final normalized = <String, double>{};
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

  DateTime? _asDateTime(Object? value) {
    if (value is Timestamp) {
      return value.toDate();
    }
    if (value is DateTime) {
      return value;
    }
    return null;
  }

  double _round(double value) => (value * 100).round() / 100;
}

class _BalanceAccumulator {
  const _BalanceAccumulator({
    required this.debtorId,
    required this.debtorName,
    required this.debtorIsCurrentUser,
    required this.creditorId,
    required this.creditorName,
    required this.creditorIsCurrentUser,
    required this.amount,
  });

  final String debtorId;
  final String debtorName;
  final bool debtorIsCurrentUser;
  final String creditorId;
  final String creditorName;
  final bool creditorIsCurrentUser;
  final double amount;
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
