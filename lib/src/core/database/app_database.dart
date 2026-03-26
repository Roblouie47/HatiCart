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
  DateTimeColumn get dueAt => dateTime()();
  BoolColumn get notificationsEnabled =>
      boolean().withDefault(const Constant(true))();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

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
    AppSettings,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 1;

  Stream<AppSetting?> watchDefaultSettings() {
    return (select(appSettings)
          ..where((tbl) => tbl.id.equals(AppConstants.defaultSettingsId)))
        .watchSingleOrNull();
  }

  Future<void> upsertSettings(AppSettingsCompanion companion) async {
    await into(appSettings).insertOnConflictUpdate(companion);
  }

  Future<void> seedDemoData() async {
    final existingSettings =
        await (select(appSettings)
              ..where((tbl) => tbl.id.equals(AppConstants.defaultSettingsId)))
            .getSingleOrNull();
    final existingEntries = await select(groceryPriceEntries).get();
    if (existingSettings != null && existingEntries.isNotEmpty) {
      return;
    }

    final now = DateTime.now();

    await transaction(() async {
      if (existingSettings == null) {
        await into(appSettings).insert(
          AppSettingsCompanion.insert(
            id: AppConstants.defaultSettingsId,
            createdAt: now,
            updatedAt: now,
          ),
        );
      }

      await into(userProfiles).insertOnConflictUpdate(
        UserProfilesCompanion.insert(
          id: AppConstants.defaultUserId,
          displayName: 'You',
          createdAt: now,
        ),
      );

      if (existingEntries.isNotEmpty) {
        return;
      }

      const puregold = 'store-puregold';
      const sm = 'store-sm';
      const dali = 'store-dali';
      const rice = 'item-rice';
      const eggs = 'item-eggs';
      const milk = 'item-milk';
      const detergent = 'item-detergent';
      const group = 'group-apartment';
      const memberYou = 'member-you';
      const memberMaya = 'member-maya';
      const memberKen = 'member-ken';
      const listWeekly = 'list-weekly';
      const expenseRent = 'expense-rent';
      const expenseGroceries = 'expense-groceries';
      const reminderRent = 'reminder-rent';

      await batch((batch) {
        batch.insertAll(stores, [
          StoresCompanion.insert(
            id: puregold,
            name: 'Puregold Cubao',
            city: const Value('Quezon City'),
            createdAt: now,
          ),
          StoresCompanion.insert(
            id: sm,
            name: 'SM Hypermarket North EDSA',
            city: const Value('Quezon City'),
            createdAt: now,
          ),
          StoresCompanion.insert(
            id: dali,
            name: 'DALI West Avenue',
            city: const Value('Quezon City'),
            createdAt: now,
          ),
        ]);

        batch.insertAll(groceryItems, [
          GroceryItemsCompanion.insert(
            id: rice,
            name: 'Jasmine Rice',
            brand: const Value('Golden Grain'),
            category: const Value('Staples'),
            defaultQuantity: const Value(5),
            defaultUnit: const Value('kg'),
            createdAt: now,
          ),
          GroceryItemsCompanion.insert(
            id: eggs,
            name: 'Eggs',
            brand: const Value('Farm Fresh'),
            category: const Value('Protein'),
            defaultQuantity: const Value(12),
            defaultUnit: const Value('pc'),
            createdAt: now,
          ),
          GroceryItemsCompanion.insert(
            id: milk,
            name: 'Fresh Milk',
            brand: const Value('Cowhead'),
            category: const Value('Dairy'),
            defaultQuantity: const Value(1),
            defaultUnit: const Value('L'),
            createdAt: now,
          ),
          GroceryItemsCompanion.insert(
            id: detergent,
            name: 'Laundry Detergent',
            brand: const Value('Breeze'),
            category: const Value('Cleaning'),
            defaultQuantity: const Value(1),
            defaultUnit: const Value('pack'),
            createdAt: now,
          ),
        ]);

        batch.insertAll(groceryPriceEntries, [
          GroceryPriceEntriesCompanion.insert(
            id: 'price-rice-1',
            itemId: rice,
            storeId: puregold,
            price: 275,
            quantity: 5,
            unit: const Value('kg'),
            purchasedAt: now.subtract(const Duration(days: 14)),
            notes: const Value('Promo aisle'),
          ),
          GroceryPriceEntriesCompanion.insert(
            id: 'price-rice-2',
            itemId: rice,
            storeId: sm,
            price: 292,
            quantity: 5,
            unit: const Value('kg'),
            purchasedAt: now.subtract(const Duration(days: 7)),
            notes: const Value('Regular shelf price'),
          ),
          GroceryPriceEntriesCompanion.insert(
            id: 'price-rice-3',
            itemId: rice,
            storeId: puregold,
            price: 284,
            quantity: 5,
            unit: const Value('kg'),
            purchasedAt: now.subtract(const Duration(days: 2)),
          ),
          GroceryPriceEntriesCompanion.insert(
            id: 'price-eggs-1',
            itemId: eggs,
            storeId: dali,
            price: 109,
            quantity: 12,
            unit: const Value('pc'),
            purchasedAt: now.subtract(const Duration(days: 9)),
          ),
          GroceryPriceEntriesCompanion.insert(
            id: 'price-eggs-2',
            itemId: eggs,
            storeId: puregold,
            price: 118,
            quantity: 12,
            unit: const Value('pc'),
            purchasedAt: now.subtract(const Duration(days: 3)),
          ),
          GroceryPriceEntriesCompanion.insert(
            id: 'price-milk-1',
            itemId: milk,
            storeId: sm,
            price: 96,
            quantity: 1,
            unit: const Value('L'),
            purchasedAt: now.subtract(const Duration(days: 6)),
          ),
          GroceryPriceEntriesCompanion.insert(
            id: 'price-milk-2',
            itemId: milk,
            storeId: dali,
            price: 91,
            quantity: 1,
            unit: const Value('L'),
            purchasedAt: now.subtract(const Duration(days: 1)),
          ),
          GroceryPriceEntriesCompanion.insert(
            id: 'price-detergent-1',
            itemId: detergent,
            storeId: sm,
            price: 87,
            quantity: 1,
            unit: const Value('pack'),
            purchasedAt: now.subtract(const Duration(days: 5)),
          ),
        ]);

        batch.insertAll(groceryLists, [
          GroceryListsCompanion.insert(
            id: listWeekly,
            title: 'Weekend essentials',
            plannedStoreId: const Value(puregold),
            plannedDate: Value(now.add(const Duration(days: 2))),
            createdAt: now.subtract(const Duration(days: 1)),
          ),
        ]);

        batch.insertAll(groceryListItems, [
          GroceryListItemsCompanion.insert(
            id: 'list-item-rice',
            listId: listWeekly,
            itemId: rice,
            desiredQuantity: 5,
            unit: const Value('kg'),
            preferredStoreId: const Value(puregold),
          ),
          GroceryListItemsCompanion.insert(
            id: 'list-item-eggs',
            listId: listWeekly,
            itemId: eggs,
            desiredQuantity: 12,
            unit: const Value('pc'),
            preferredStoreId: const Value(dali),
          ),
          GroceryListItemsCompanion.insert(
            id: 'list-item-milk',
            listId: listWeekly,
            itemId: milk,
            desiredQuantity: 2,
            unit: const Value('L'),
            preferredStoreId: const Value(dali),
          ),
        ]);

        batch.insertAll(householdGroups, [
          HouseholdGroupsCompanion.insert(
            id: group,
            name: 'Apartment 3B',
            description: const Value(
              'Roommates sharing rent, groceries, and commute costs.',
            ),
            createdAt: now.subtract(const Duration(days: 40)),
          ),
        ]);

        batch.insertAll(groupMembers, [
          GroupMembersCompanion.insert(
            id: memberYou,
            groupId: group,
            displayName: 'You',
            role: const Value('Planner'),
            isCurrentUser: const Value(true),
            createdAt: now.subtract(const Duration(days: 40)),
          ),
          GroupMembersCompanion.insert(
            id: memberMaya,
            groupId: group,
            displayName: 'Maya',
            role: const Value('Cook'),
            createdAt: now.subtract(const Duration(days: 40)),
          ),
          GroupMembersCompanion.insert(
            id: memberKen,
            groupId: group,
            displayName: 'Ken',
            role: const Value('Driver'),
            createdAt: now.subtract(const Duration(days: 40)),
          ),
        ]);

        batch.insertAll(expenses, [
          ExpensesCompanion.insert(
            id: expenseRent,
            groupId: group,
            title: 'March rent',
            category: 'Rent',
            payerMemberId: memberYou,
            totalAmount: 15000,
            splitType: 'equal',
            expenseDate: now.subtract(const Duration(days: 10)),
            createdAt: now.subtract(const Duration(days: 10)),
            notes: const Value('Landlord paid via bank transfer.'),
          ),
          ExpensesCompanion.insert(
            id: expenseGroceries,
            groupId: group,
            title: 'Weekly grocery run',
            category: 'Groceries',
            payerMemberId: memberMaya,
            totalAmount: 1250,
            splitType: 'custom',
            expenseDate: now.subtract(const Duration(days: 3)),
            createdAt: now.subtract(const Duration(days: 3)),
            notes: const Value('Household essentials and snacks.'),
          ),
        ]);

        batch.insertAll(expenseSplits, [
          ExpenseSplitsCompanion.insert(
            id: 'split-rent-you',
            expenseId: expenseRent,
            memberId: memberYou,
            amountOwed: 5000,
            isSettled: const Value(true),
          ),
          ExpenseSplitsCompanion.insert(
            id: 'split-rent-maya',
            expenseId: expenseRent,
            memberId: memberMaya,
            amountOwed: 5000,
          ),
          ExpenseSplitsCompanion.insert(
            id: 'split-rent-ken',
            expenseId: expenseRent,
            memberId: memberKen,
            amountOwed: 5000,
          ),
          ExpenseSplitsCompanion.insert(
            id: 'split-grocery-you',
            expenseId: expenseGroceries,
            memberId: memberYou,
            amountOwed: 450,
          ),
          ExpenseSplitsCompanion.insert(
            id: 'split-grocery-maya',
            expenseId: expenseGroceries,
            memberId: memberMaya,
            amountOwed: 350,
            isSettled: const Value(true),
          ),
          ExpenseSplitsCompanion.insert(
            id: 'split-grocery-ken',
            expenseId: expenseGroceries,
            memberId: memberKen,
            amountOwed: 450,
          ),
        ]);

        batch.insertAll(paymentRecords, [
          PaymentRecordsCompanion.insert(
            id: 'payment-rent-you',
            groupId: group,
            fromMemberId: memberYou,
            toMemberId: memberYou,
            expenseId: const Value(expenseRent),
            amount: 5000,
            paidAt: now.subtract(const Duration(days: 10)),
            notes: const Value('Local payer share recorded.'),
          ),
        ]);

        batch.insertAll(reminders, [
          RemindersCompanion.insert(
            id: reminderRent,
            groupId: group,
            expenseId: const Value(expenseRent),
            title: 'Follow up on rent shares',
            body: const Value('Maya and Ken still owe their March rent split.'),
            dueAt: now.add(const Duration(days: 1)),
            createdAt: now,
          ),
        ]);
      });
    });
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final directory = await getApplicationDocumentsDirectory();
    final file = File(p.join(directory.path, 'hati_cart.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
