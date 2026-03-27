class AppConstants {
  const AppConstants._();

  static const appName = 'HatiCart';
  static const appTagline =
      'Track grocery prices, plan shopping trips, and split household expenses fairly.';
  static const defaultCurrencyCode = 'PHP';
  static const defaultSettingsId = 'default';
  static const defaultUserId = 'local-user';
  static const supportEmail = 'support@example.com';

  static const groceryCategories = [
    'Staples',
    'Protein',
    'Dairy',
    'Beverages',
    'Produce',
    'Cleaning',
    'Household',
    'Snacks',
    'Personal Care',
  ];

  static const philippinePriceCategories = [
    'Grocery',
    'Household Essentials',
    'Fuel',
    'Rice',
    'Eggs',
    'Poultry',
    'Fish/Seafood',
    'Canned goods',
    'Dairy',
    'Beverages',
    'Snacks',
    'Toiletries',
    'Cleaning products',
    'Utilities',
    'Electricity',
    'Water',
    'Internet',
    'Rent',
  ];

  static const philippinePriceFamilies = [
    'Grocery',
    'Household Essentials',
    'Fuel',
    'Utilities',
  ];

  static const philippineUtilityTypes = [
    'Electricity',
    'Water',
    'Internet',
    'Gas',
    'Rent',
    'Utilities',
  ];

  static const philippinePriceQuickSearches = [
    'Rice',
    'Eggs',
    'Chicken breast',
    'Detergent',
    'Sardines',
    'Gasoline',
    'Diesel',
    'Electricity bill',
    'Water bill',
    'Internet bill',
    'Bear Brand',
    'Purefoods',
  ];

  static const expenseCategories = [
    'Rent',
    'Groceries',
    'Gas',
    'Travel',
    'Utilities',
    'Household',
    'Internet',
    'Emergency',
    'Other',
  ];

  static const splitTypes = ['equal', 'custom', 'percentage'];
  static const reminderKinds = [
    'manual',
    'balance',
    'recurring_bill',
    'restock',
  ];
  static const recurringFrequencies = ['weekly', 'monthly'];
  static const notificationIconName = 'ic_stat_haticart';
  static const memberRoles = ['admin', 'member'];
  static const budgetPeriods = ['day', 'week', 'month', 'year'];
  static const householdActivityTypes = [
    'grocery_entry_added',
    'shared_price_updated',
    'shared_expense_added',
    'settlement_completed',
    'member_joined',
    'list_created',
  ];
  static const groceryUnits = [
    'kg',
    'g',
    'L',
    'ml',
    'pc',
    'dozen',
    'pack',
    'box',
    'bottle',
  ];
}
