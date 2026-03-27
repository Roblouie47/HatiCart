import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../constants/app_constants.dart';

part 'app_database.g.dart';

class UserProfiles extends Table {
  TextColumn get id => text()();
  TextColumn get displayName => text().withLength(min: 1, max: 80)();
  TextColumn get currencyCode =>
      text().withDefault(const Constant(AppConstants.defaultCurrencyCode))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class HouseholdGroups extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 80)();
  TextColumn get description => text().nullable()();
  TextColumn get colorHex => text().withDefault(const Constant('#1F7A5C'))();
  RealColumn get budgetAmount => real().nullable()();
  TextColumn get budgetPeriod => text().nullable()();
  DateTimeColumn get budgetUpdatedAt => dateTime().nullable()();
  BoolColumn get membersCanEditSharedPrices =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get membersCanEditSharedLists =>
      boolean().withDefault(const Constant(true))();
  BoolColumn get membersCanEditSharedExpenses =>
      boolean().withDefault(const Constant(true))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class GroupMembers extends Table {
  TextColumn get id => text()();
  TextColumn get groupId => text().references(HouseholdGroups, #id)();
  TextColumn get displayName => text().withLength(min: 1, max: 80)();
  TextColumn get role => text().nullable()();
  BoolColumn get isCurrentUser =>
      boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Stores extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 80)();
  TextColumn get city => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class GroceryItems extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 80)();
  TextColumn get brand => text().nullable()();
  TextColumn get category => text().nullable()();
  RealColumn get defaultQuantity => real().nullable()();
  TextColumn get defaultUnit => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class GroceryPriceEntries extends Table {
  TextColumn get id => text()();
  TextColumn get itemId => text().references(GroceryItems, #id)();
  TextColumn get storeId => text().references(Stores, #id)();
  TextColumn get householdGroupId =>
      text().nullable().references(HouseholdGroups, #id)();
  RealColumn get price => real()();
  RealColumn get quantity => real()();
  TextColumn get unit => text().nullable()();
  DateTimeColumn get purchasedAt => dateTime()();
  TextColumn get notes => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class GroceryLists extends Table {
  TextColumn get id => text()();
  TextColumn get title => text().withLength(min: 1, max: 80)();
  TextColumn get plannedStoreId => text().nullable().references(Stores, #id)();
  TextColumn get householdGroupId =>
      text().nullable().references(HouseholdGroups, #id)();
  DateTimeColumn get plannedDate => dateTime().nullable()();
  TextColumn get status => text().withDefault(const Constant('draft'))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class GroceryListItems extends Table {
  TextColumn get id => text()();
  TextColumn get listId => text().references(GroceryLists, #id)();
  TextColumn get itemId => text().references(GroceryItems, #id)();
  RealColumn get desiredQuantity => real()();
  TextColumn get unit => text().nullable()();
  TextColumn get preferredStoreId =>
      text().nullable().references(Stores, #id)();
  RealColumn get plannedPrice => real().nullable()();
  RealColumn get actualPrice => real().nullable()();
  BoolColumn get isChecked => boolean().withDefault(const Constant(false))();
  TextColumn get notes => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Expenses extends Table {
  TextColumn get id => text()();
  TextColumn get groupId => text().references(HouseholdGroups, #id)();
  TextColumn get title => text().withLength(min: 1, max: 120)();
  TextColumn get category => text().withLength(min: 1, max: 40)();
  TextColumn get payerMemberId => text().references(GroupMembers, #id)();
  RealColumn get totalAmount => real()();
  TextColumn get splitType => text().withLength(min: 1, max: 20)();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get expenseDate => dateTime()();
  BoolColumn get isSettled => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class ExpenseSplits extends Table {
  TextColumn get id => text()();
  TextColumn get expenseId => text().references(Expenses, #id)();
  TextColumn get memberId => text().references(GroupMembers, #id)();
  RealColumn get amountOwed => real()();
  RealColumn get percentage => real().nullable()();
  BoolColumn get isSettled => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class PaymentRecords extends Table {
  TextColumn get id => text()();
  TextColumn get groupId => text().references(HouseholdGroups, #id)();
  TextColumn get fromMemberId => text().references(GroupMembers, #id)();
  TextColumn get toMemberId => text().references(GroupMembers, #id)();
  TextColumn get expenseId => text().nullable().references(Expenses, #id)();
  RealColumn get amount => real()();
  DateTimeColumn get paidAt => dateTime()();
  TextColumn get notes => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Reminders extends Table {
  TextColumn get id => text()();
  TextColumn get groupId => text().references(HouseholdGroups, #id)();
  TextColumn get expenseId => text().nullable().references(Expenses, #id)();
  TextColumn get title => text().withLength(min: 1, max: 120)();
  TextColumn get body => text().nullable()();
  TextColumn get kind => text().withDefault(const Constant('manual'))();
  TextColumn get recurrenceRule => text().nullable()();
  TextColumn get categoryHint => text().nullable()();
  RealColumn get amountHint => real().nullable()();
  TextColumn get payerMemberId => text().nullable()();
  TextColumn get splitTypeHint => text().nullable()();
  DateTimeColumn get dueAt => dateTime()();
  BoolColumn get notificationsEnabled =>
      boolean().withDefault(const Constant(true))();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class HouseholdActivityEvents extends Table {
  TextColumn get id => text()();
  TextColumn get groupId => text().references(HouseholdGroups, #id)();
  TextColumn get type => text().withLength(min: 1, max: 40)();
  TextColumn get actorName => text().nullable()();
  RealColumn get amount => real().nullable()();
  TextColumn get title => text().nullable()();
  DateTimeColumn get occurredAt => dateTime()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class PriceSearchCaches extends Table {
  TextColumn get id => text()();
  TextColumn get queryKey => text()();
  TextColumn get payloadJson => text()();
  DateTimeColumn get cachedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class AppSettings extends Table {
  TextColumn get id => text()();
  TextColumn get currencyCode =>
      text().withDefault(const Constant(AppConstants.defaultCurrencyCode))();
  BoolColumn get onboardingCompleted =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get notificationsEnabled =>
      boolean().withDefault(const Constant(true))();
  BoolColumn get adsEnabled => boolean().withDefault(const Constant(true))();
  BoolColumn get useDarkMode => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DriftDatabase(
  tables: [
    UserProfiles,
    HouseholdGroups,
    GroupMembers,
    Stores,
    GroceryItems,
    GroceryPriceEntries,
    GroceryLists,
    GroceryListItems,
    Expenses,
    ExpenseSplits,
    PaymentRecords,
    Reminders,
    HouseholdActivityEvents,
    PriceSearchCaches,
    AppSettings,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 6;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await _runSafeMigrationStep(
          () => m.addColumn(reminders, reminders.kind),
        );
        await _runSafeMigrationStep(
          () => m.addColumn(reminders, reminders.recurrenceRule),
        );
        await _runSafeMigrationStep(
          () => m.addColumn(reminders, reminders.categoryHint),
        );
        await _runSafeMigrationStep(
          () => m.addColumn(reminders, reminders.amountHint),
        );
        await _runSafeMigrationStep(
          () => m.addColumn(reminders, reminders.payerMemberId),
        );
        await _runSafeMigrationStep(
          () => m.addColumn(reminders, reminders.splitTypeHint),
        );
      }
      if (from < 3) {
        await _runSafeMigrationStep(
          () => m.addColumn(
            householdGroups,
            householdGroups.membersCanEditSharedPrices,
          ),
        );
        await _runSafeMigrationStep(
          () => m.addColumn(
            householdGroups,
            householdGroups.membersCanEditSharedLists,
          ),
        );
        await _runSafeMigrationStep(
          () => m.addColumn(
            householdGroups,
            householdGroups.membersCanEditSharedExpenses,
          ),
        );
        await _runSafeMigrationStep(
          () => m.addColumn(
            groceryPriceEntries,
            groceryPriceEntries.householdGroupId,
          ),
        );
        await _runSafeMigrationStep(
          () => m.addColumn(groceryLists, groceryLists.householdGroupId),
        );
        await _runSafeMigrationStep(
          () => m.createTable(householdActivityEvents),
        );
      }
      if (from < 4) {
        await _runSafeMigrationStep(
          () => m.addColumn(
            householdActivityEvents,
            householdActivityEvents.actorName,
          ),
        );
      }
      if (from < 5) {
        await _runSafeMigrationStep(
          () => m.addColumn(householdGroups, householdGroups.budgetAmount),
        );
        await _runSafeMigrationStep(
          () => m.addColumn(householdGroups, householdGroups.budgetPeriod),
        );
        await _runSafeMigrationStep(
          () => m.addColumn(householdGroups, householdGroups.budgetUpdatedAt),
        );
      }
      if (from < 6) {
        await _runSafeMigrationStep(() => m.createTable(priceSearchCaches));
      }
    },
  );

  Future<void> _runSafeMigrationStep(Future<void> Function() step) async {
    try {
      await step();
    } catch (error) {
      if (!_isIgnorableMigrationError(error)) {
        rethrow;
      }
    }
  }

  bool _isIgnorableMigrationError(Object error) {
    final message = error.toString().toLowerCase();
    return message.contains('duplicate column name') ||
        message.contains('already exists');
  }

  Stream<AppSetting?> watchDefaultSettings() {
    return (select(appSettings)
          ..where((tbl) => tbl.id.equals(AppConstants.defaultSettingsId)))
        .watchSingleOrNull();
  }

  Future<void> upsertSettings(AppSettingsCompanion companion) async {
    await into(appSettings).insertOnConflictUpdate(companion);
  }

  Future<void> initializeAppState() async {
    final now = DateTime.now();

    await transaction(() async {
      await _removeLegacyDemoData();

      final existingSettings =
          await (select(appSettings)
                ..where((tbl) => tbl.id.equals(AppConstants.defaultSettingsId)))
              .getSingleOrNull();
      if (existingSettings != null) {
        return;
      }

      await into(appSettings).insert(
        AppSettingsCompanion.insert(
          id: AppConstants.defaultSettingsId,
          useDarkMode: const Value(true),
          createdAt: now,
          updatedAt: now,
        ),
      );
    });
  }

  Future<void> _removeLegacyDemoData() async {
    const legacyPriceEntryIds = [
      'price-rice-1',
      'price-rice-2',
      'price-rice-3',
      'price-eggs-1',
      'price-eggs-2',
      'price-milk-1',
      'price-milk-2',
      'price-detergent-1',
    ];
    const legacyListItemIds = [
      'list-item-rice',
      'list-item-eggs',
      'list-item-milk',
    ];
    const legacyListIds = ['list-weekly'];
    const legacyExpenseSplitIds = [
      'split-rent-you',
      'split-rent-maya',
      'split-rent-ken',
      'split-grocery-you',
      'split-grocery-maya',
      'split-grocery-ken',
    ];
    const legacyPaymentIds = ['payment-rent-you'];
    const legacyReminderIds = ['reminder-rent'];
    const legacyExpenseIds = ['expense-rent', 'expense-groceries'];
    const legacyMemberIds = ['member-you', 'member-maya', 'member-ken'];
    const legacyGroupIds = ['group-apartment'];
    const legacyItemIds = [
      'item-rice',
      'item-eggs',
      'item-milk',
      'item-detergent',
    ];
    const legacyStoreIds = ['store-puregold', 'store-sm', 'store-dali'];

    await (delete(
      groceryPriceEntries,
    )..where((tbl) => tbl.id.isIn(legacyPriceEntryIds))).go();
    await (delete(
      groceryListItems,
    )..where((tbl) => tbl.id.isIn(legacyListItemIds))).go();
    await (delete(
      paymentRecords,
    )..where((tbl) => tbl.id.isIn(legacyPaymentIds))).go();
    await (delete(
      reminders,
    )..where((tbl) => tbl.id.isIn(legacyReminderIds))).go();
    await (delete(
      expenseSplits,
    )..where((tbl) => tbl.id.isIn(legacyExpenseSplitIds))).go();
    await (delete(
      expenses,
    )..where((tbl) => tbl.id.isIn(legacyExpenseIds))).go();
    await (delete(
      groupMembers,
    )..where((tbl) => tbl.id.isIn(legacyMemberIds))).go();
    await (delete(
      householdGroups,
    )..where((tbl) => tbl.id.isIn(legacyGroupIds))).go();
    await (delete(
      groceryLists,
    )..where((tbl) => tbl.id.isIn(legacyListIds))).go();
    await (delete(
      groceryItems,
    )..where((tbl) => tbl.id.isIn(legacyItemIds))).go();
    await (delete(stores)..where((tbl) => tbl.id.isIn(legacyStoreIds))).go();
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final directory = await getApplicationDocumentsDirectory();
    final file = File(p.join(directory.path, 'hati_cart.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
