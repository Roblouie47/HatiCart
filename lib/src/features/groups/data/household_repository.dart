import 'package:rxdart/rxdart.dart';

import '../../../core/utils/cloud_id_codec.dart';
import '../../auth/domain/auth_models.dart';
import 'cloud_household_repository.dart';
import 'expense_repository.dart';
import '../domain/group_models.dart';

class HouseholdRepository {
  HouseholdRepository({
    required ExpenseRepository localRepository,
    required CloudHouseholdRepository cloudRepository,
  }) : _local = localRepository,
       _cloud = cloudRepository;

  final ExpenseRepository _local;
  final CloudHouseholdRepository _cloud;

  Stream<List<GroupSummary>> watchGroups() {
    final localGroups = _local
        .watchGroups()
        .startWith(const <GroupSummary>[])
        .onErrorReturn(const <GroupSummary>[]);
    final cloudGroups = _cloud
        .watchGroups()
        .startWith(const <GroupSummary>[])
        .onErrorReturn(const <GroupSummary>[]);

    return Rx.combineLatest2(
      localGroups,
      cloudGroups,
      (List<GroupSummary> local, List<GroupSummary> cloud) => [
        ...cloud,
        ...local,
      ],
    );
  }

  Stream<List<GroupMemberOption>> watchMembers(String groupId) {
    return CloudIdCodec.isCloudGroup(groupId)
        ? _cloud.watchMembers(groupId)
        : _local.watchMembers(groupId);
  }

  Stream<List<GroupExpenseView>> watchExpenses(String groupId) {
    return CloudIdCodec.isCloudGroup(groupId)
        ? _cloud.watchExpenses(groupId)
        : _local.watchExpenses(groupId);
  }

  Stream<List<GroupExpenseView>> watchAllExpenses() {
    final localExpenses = _local
        .watchAllExpenses()
        .startWith(const <GroupExpenseView>[])
        .onErrorReturn(const <GroupExpenseView>[]);
    final cloudExpenses = _cloud
        .watchAllExpenses()
        .startWith(const <GroupExpenseView>[])
        .onErrorReturn(const <GroupExpenseView>[]);

    return Rx.combineLatest2(
      localExpenses,
      cloudExpenses,
      (List<GroupExpenseView> local, List<GroupExpenseView> cloud) =>
          [...cloud, ...local]
            ..sort((a, b) => b.expenseDate.compareTo(a.expenseDate)),
    );
  }

  Stream<ExpenseDetailView?> watchExpenseDetail(String expenseId) {
    return CloudIdCodec.isCloudExpense(expenseId)
        ? _cloud.watchExpenseDetail(expenseId)
        : _local.watchExpenseDetail(expenseId);
  }

  Stream<List<BalanceSummary>> watchBalances(String groupId) {
    return CloudIdCodec.isCloudGroup(groupId)
        ? _cloud.watchBalances(groupId)
        : _local.watchBalances(groupId);
  }

  Stream<List<BalanceSummary>> watchAllBalances() {
    final localBalances = _local
        .watchAllBalances()
        .startWith(const <BalanceSummary>[])
        .onErrorReturn(const <BalanceSummary>[]);
    final cloudBalances = _cloud
        .watchAllBalances()
        .startWith(const <BalanceSummary>[])
        .onErrorReturn(const <BalanceSummary>[]);

    return Rx.combineLatest2(
      localBalances,
      cloudBalances,
      (List<BalanceSummary> local, List<BalanceSummary> cloud) =>
          [...cloud, ...local]..sort((a, b) => b.amount.compareTo(a.amount)),
    );
  }

  Stream<List<ReminderView>> watchReminders(String groupId) {
    return CloudIdCodec.isCloudGroup(groupId)
        ? _cloud.watchReminders(groupId)
        : _local.watchReminders(groupId);
  }

  Stream<List<PaymentHistoryView>> watchPaymentHistory(String groupId) {
    return CloudIdCodec.isCloudGroup(groupId)
        ? _cloud.watchPaymentHistory(groupId)
        : _local.watchPaymentHistory(groupId);
  }

  Stream<List<PaymentHistoryView>> watchExpensePaymentHistory(
    String expenseId,
  ) {
    return CloudIdCodec.isCloudExpense(expenseId)
        ? _cloud.watchExpensePaymentHistory(expenseId)
        : _local.watchExpensePaymentHistory(expenseId);
  }

  Stream<List<AnnualFootprintSummary>> watchAnnualFootprints(String groupId) {
    return CloudIdCodec.isCloudGroup(groupId)
        ? _cloud.watchAnnualFootprints(groupId)
        : _local.watchAnnualFootprints(groupId);
  }

  Stream<List<HouseholdActivityView>> watchActivity(String groupId) {
    return CloudIdCodec.isCloudGroup(groupId)
        ? _cloud.watchActivity(groupId)
        : _local.watchActivity(groupId);
  }

  Future<GroupEditorState?> getGroupEditorState(String groupId) {
    return CloudIdCodec.isCloudGroup(groupId)
        ? _cloud.getGroupEditorState(groupId)
        : _local.getGroupEditorState(groupId);
  }

  Future<String> createGroup({
    required String name,
    String? description,
    required List<String> memberNames,
    bool createOnline = false,
    HouseholdPermissionSettings settings = const HouseholdPermissionSettings(),
  }) {
    if (createOnline) {
      return _cloud.createGroup(
        name: name,
        description: description,
        settings: settings,
      );
    }
    return _local.createGroup(
      name: name,
      description: description,
      memberNames: memberNames,
      settings: settings,
    );
  }

  Future<void> updateGroup({
    required String groupId,
    required String name,
    String? description,
    required List<String> newMemberNames,
  }) {
    if (CloudIdCodec.isCloudGroup(groupId)) {
      return _cloud.updateGroup(
        groupId: groupId,
        name: name,
        description: description,
      );
    }
    return _local.updateGroup(
      groupId: groupId,
      name: name,
      description: description,
      newMemberNames: newMemberNames,
    );
  }

  Future<void> archiveGroup(String groupId) {
    return CloudIdCodec.isCloudGroup(groupId)
        ? _cloud.archiveGroup(groupId)
        : _local.archiveGroup(groupId);
  }

  Future<void> updateMemberRole({
    required String groupId,
    required String memberId,
    required String role,
  }) {
    return CloudIdCodec.isCloudGroup(groupId)
        ? _cloud.updateMemberRole(
            groupId: groupId,
            memberId: memberId,
            role: role,
          )
        : _local.updateMemberRole(
            groupId: groupId,
            memberId: memberId,
            role: role,
          );
  }

  Future<void> updateHouseholdSettings({
    required String groupId,
    required HouseholdPermissionSettings settings,
  }) {
    return CloudIdCodec.isCloudGroup(groupId)
        ? _cloud.updateHouseholdSettings(groupId: groupId, settings: settings)
        : _local.updateHouseholdSettings(groupId: groupId, settings: settings);
  }

  Future<void> saveGroupBudget({
    required String groupId,
    required double amount,
    required String period,
  }) {
    return CloudIdCodec.isCloudGroup(groupId)
        ? _cloud.saveGroupBudget(
            groupId: groupId,
            amount: amount,
            period: period,
          )
        : _local.saveGroupBudget(
            groupId: groupId,
            amount: amount,
            period: period,
          );
  }

  Future<void> clearGroupBudget(String groupId) {
    return CloudIdCodec.isCloudGroup(groupId)
        ? _cloud.clearGroupBudget(groupId)
        : _local.clearGroupBudget(groupId);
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
  }) {
    return CloudIdCodec.isCloudGroup(groupId)
        ? _cloud.addExpense(
            groupId: groupId,
            title: title,
            category: category,
            payerMemberId: payerMemberId,
            totalAmount: totalAmount,
            splitType: splitType,
            expenseDate: expenseDate,
            notes: notes,
            memberShares: memberShares,
            percentages: percentages,
          )
        : _local.addExpense(
            groupId: groupId,
            title: title,
            category: category,
            payerMemberId: payerMemberId,
            totalAmount: totalAmount,
            splitType: splitType,
            expenseDate: expenseDate,
            notes: notes,
            memberShares: memberShares,
            percentages: percentages,
          );
  }

  Future<void> settleSplit({
    required String groupId,
    required String expenseId,
    required String splitId,
    required String fromMemberId,
    required String toMemberId,
    required double amount,
  }) {
    return CloudIdCodec.isCloudGroup(groupId)
        ? _cloud.settleSplit(
            groupId: groupId,
            expenseId: expenseId,
            splitId: splitId,
            fromMemberId: fromMemberId,
            toMemberId: toMemberId,
            amount: amount,
          )
        : _local.settleSplit(
            groupId: groupId,
            expenseId: expenseId,
            splitId: splitId,
            fromMemberId: fromMemberId,
            toMemberId: toMemberId,
            amount: amount,
          );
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
  }) {
    return CloudIdCodec.isCloudGroup(groupId)
        ? _cloud.createReminder(
            groupId: groupId,
            expenseId: expenseId,
            title: title,
            body: body,
            kind: kind,
            recurrenceRule: recurrenceRule,
            categoryHint: categoryHint,
            amountHint: amountHint,
            payerMemberId: payerMemberId,
            splitTypeHint: splitTypeHint,
            dueAt: dueAt,
            notificationsEnabled: notificationsEnabled,
          )
        : _local.createReminder(
            groupId: groupId,
            expenseId: expenseId,
            title: title,
            body: body,
            kind: kind,
            recurrenceRule: recurrenceRule,
            categoryHint: categoryHint,
            amountHint: amountHint,
            payerMemberId: payerMemberId,
            splitTypeHint: splitTypeHint,
            dueAt: dueAt,
            notificationsEnabled: notificationsEnabled,
          );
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
  }) {
    return CloudIdCodec.isCloudReminder(reminderId)
        ? _cloud.updateReminder(
            reminderId: reminderId,
            title: title,
            body: body,
            kind: kind,
            recurrenceRule: recurrenceRule,
            categoryHint: categoryHint,
            amountHint: amountHint,
            payerMemberId: payerMemberId,
            splitTypeHint: splitTypeHint,
            dueAt: dueAt,
            notificationsEnabled: notificationsEnabled,
            isCompleted: isCompleted,
          )
        : _local.updateReminder(
            reminderId: reminderId,
            title: title,
            body: body,
            kind: kind,
            recurrenceRule: recurrenceRule,
            categoryHint: categoryHint,
            amountHint: amountHint,
            payerMemberId: payerMemberId,
            splitTypeHint: splitTypeHint,
            dueAt: dueAt,
            notificationsEnabled: notificationsEnabled,
            isCompleted: isCompleted,
          );
  }

  Future<void> deleteReminder(String reminderId) {
    return CloudIdCodec.isCloudReminder(reminderId)
        ? _cloud.deleteReminder(reminderId)
        : _local.deleteReminder(reminderId);
  }

  Future<void> setReminderNotifications(String reminderId, bool enabled) {
    return CloudIdCodec.isCloudReminder(reminderId)
        ? _cloud.setReminderNotifications(reminderId, enabled)
        : _local.setReminderNotifications(reminderId, enabled);
  }

  Future<void> toggleReminder(String reminderId, bool completed) {
    return CloudIdCodec.isCloudReminder(reminderId)
        ? _cloud.toggleReminder(reminderId, completed)
        : _local.toggleReminder(reminderId, completed);
  }

  Future<ReminderView?> advanceRecurringReminder(String reminderId) {
    return CloudIdCodec.isCloudReminder(reminderId)
        ? _cloud.advanceRecurringReminder(reminderId)
        : _local.advanceRecurringReminder(reminderId);
  }

  Future<ReminderView?> getReminderById(String reminderId) {
    return CloudIdCodec.isCloudReminder(reminderId)
        ? _cloud.getReminderById(reminderId)
        : _local.getReminderById(reminderId);
  }

  Future<List<ReminderView>> getAllReminders() async {
    final results = await Future.wait([
      _local.getAllReminders(),
      _cloud.getAllReminders(),
    ]);
    return [...results[1], ...results[0]]
      ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
  }

  Future<HouseholdInvite> createInvite({
    required String groupId,
    Duration expiresIn = const Duration(days: 7),
    int maxUses = 10,
  }) {
    return _cloud.createInvite(
      groupId: groupId,
      expiresIn: expiresIn,
      maxUses: maxUses,
    );
  }

  Future<HouseholdJoinPreview> previewInvite(String input) {
    return _cloud.previewInvite(input);
  }

  Future<String> joinHousehold(String input) {
    return _cloud.joinHousehold(input);
  }

  String? extractInviteCode(String input) => _cloud.extractInviteCode(input);
}
