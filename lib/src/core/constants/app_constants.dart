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
  static const groceryUnits = [
    'kg',
    'g',
    'L',
    'ml',
    'pc',
    'pack',
    'box',
    'bottle',
  ];
}
