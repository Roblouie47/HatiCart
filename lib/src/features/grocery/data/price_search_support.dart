import '../domain/price_search_models.dart';

class NormalizedUnitPrice {
  const NormalizedUnitPrice({required this.amount, required this.unit});

  final double amount;
  final String unit;
}

String normalizeSearchText(String value) {
  final collapsed = value
      .toLowerCase()
      .replaceAll('&', ' and ')
      .replaceAll('|', ' ')
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return collapsed;
}

List<String> tokenizeSearchText(String value) {
  final tokens = normalizeSearchText(value).split(' ');
  return tokens
      .where(
        (token) =>
            token.isNotEmpty &&
            !const {
              'the',
              'and',
              'with',
              'for',
              'of',
              'a',
              'an',
              'in',
              'on',
              'ncr',
              'php',
              'per',
            }.contains(token),
      )
      .toList();
}

String normalizeUnit(String? value) {
  final unit = value?.trim().toLowerCase() ?? '';
  switch (unit) {
    case 'l':
    case 'liter':
    case 'liters':
      return 'L';
    case 'ml':
    case 'milliliter':
    case 'milliliters':
      return 'mL';
    case 'kg':
    case 'kilogram':
    case 'kilograms':
      return 'kg';
    case 'g':
    case 'gram':
    case 'grams':
      return 'g';
    case 'pc':
    case 'pcs':
    case 'piece':
    case 'pieces':
      return 'pc';
    case 'dozen':
      return 'dozen';
    case 'pack':
    case 'pkt':
      return 'pack';
    case 'box':
      return 'box';
    case 'bottle':
      return 'bottle';
    case 'month':
    case 'monthly':
      return 'month';
    case 'week':
    case 'weekly':
      return 'week';
    case 'day':
    case 'daily':
      return 'day';
    case 'year':
    case 'yearly':
    case 'annual':
      return 'year';
    case 'cycle':
    case 'billing cycle':
      return 'cycle';
    default:
      return unit.isEmpty ? '' : value!.trim();
  }
}

String normalizeRecordKey({
  required String productName,
  String? brand,
  String? category,
  String? variantLabel,
  String? utilityType,
  String? providerName,
  String? billingCycle,
  required String sellUnit,
  required double quantityValue,
  required String quantityUnit,
}) {
  return [
    normalizeSearchText(productName),
    normalizeSearchText(brand ?? ''),
    normalizeSearchText(category ?? ''),
    normalizeSearchText(variantLabel ?? ''),
    normalizeSearchText(utilityType ?? ''),
    normalizeSearchText(providerName ?? ''),
    normalizeSearchText(billingCycle ?? ''),
    normalizeUnit(sellUnit),
    _roundQuantity(quantityValue),
    normalizeUnit(quantityUnit),
  ].join('|');
}

String _roundQuantity(double value) {
  return value % 1 == 0 ? value.toStringAsFixed(0) : value.toStringAsFixed(2);
}

NormalizedUnitPrice? toNormalizedUnitPrice({
  required double price,
  required double quantityValue,
  required String quantityUnit,
}) {
  if (quantityValue <= 0) {
    return null;
  }

  final unit = normalizeUnit(quantityUnit);
  switch (unit) {
    case 'kg':
      return NormalizedUnitPrice(amount: price / quantityValue, unit: 'kg');
    case 'g':
      return NormalizedUnitPrice(
        amount: price / (quantityValue / 1000),
        unit: 'kg',
      );
    case 'L':
      return NormalizedUnitPrice(amount: price / quantityValue, unit: 'L');
    case 'mL':
      return NormalizedUnitPrice(
        amount: price / (quantityValue / 1000),
        unit: 'L',
      );
    case 'pc':
      return NormalizedUnitPrice(amount: price / quantityValue, unit: 'pc');
    case 'dozen':
      return NormalizedUnitPrice(
        amount: price / (quantityValue * 12),
        unit: 'pc',
      );
    default:
      return null;
  }
}

List<String> buildSearchTerms({
  required String productName,
  String? brand,
  String? category,
  String? fuelType,
  String? utilityType,
  String? providerName,
  String? storeName,
  String? region,
  String? variantLabel,
  PriceCategoryFamily? categoryFamily,
  List<String> aliases = const [],
}) {
  final inputs = <String>[
    productName,
    if (brand?.trim().isNotEmpty == true) brand!,
    if (category?.trim().isNotEmpty == true) category!,
    if (fuelType?.trim().isNotEmpty == true) fuelType!,
    if (utilityType?.trim().isNotEmpty == true) utilityType!,
    if (providerName?.trim().isNotEmpty == true) providerName!,
    if (storeName?.trim().isNotEmpty == true) storeName!,
    if (region?.trim().isNotEmpty == true) region!,
    if (variantLabel?.trim().isNotEmpty == true) variantLabel!,
    if (categoryFamily != null) categoryFamily.label,
    ...aliases.where((alias) => alias.trim().isNotEmpty),
  ];
  return {for (final input in inputs) ...tokenizeSearchText(input)}.toList();
}

int matchScoreForRecord(PriceSourceRecord record, List<String> queryTokens) {
  if (queryTokens.isEmpty) {
    return 0;
  }

  final searchable = buildSearchTerms(
    productName: record.productName,
    brand: record.brand,
    category: record.category,
    fuelType: record.fuelType,
    utilityType: record.utilityType,
    providerName: record.providerName,
    storeName: record.storeName,
    region: record.region,
    variantLabel: record.variantLabel,
    categoryFamily: record.categoryFamily,
    aliases: record.aliases,
  );
  final normalizedFull = normalizeSearchText(
    [
      record.brand,
      record.productName,
      record.variantLabel,
      record.category,
      record.fuelType,
      record.utilityType,
      record.providerName,
      record.categoryFamily.label,
    ].whereType<String>().join(' '),
  );
  final queryPhrase = queryTokens.join(' ');

  var score = 0;
  if (normalizedFull.contains(queryPhrase)) {
    score += 60;
  }
  for (final token in queryTokens) {
    final matched = searchable.any(
      (candidate) => candidate == token || candidate.startsWith(token),
    );
    if (matched) {
      score += 15;
    }
  }
  if (record.brand != null &&
      queryTokens.any(
        (token) => tokenizeSearchText(record.brand!).contains(token),
      )) {
    score += 15;
  }
  if (record.category != null &&
      queryTokens.any(
        (token) => tokenizeSearchText(record.category!).contains(token),
      )) {
    score += 10;
  }
  if (record.fuelType != null &&
      queryTokens.any(
        (token) => tokenizeSearchText(record.fuelType!).contains(token),
      )) {
    score += 10;
  }
  if (record.utilityType != null &&
      queryTokens.any(
        (token) => tokenizeSearchText(record.utilityType!).contains(token),
      )) {
    score += 12;
  }
  if (record.providerName != null &&
      queryTokens.any(
        (token) => tokenizeSearchText(record.providerName!).contains(token),
      )) {
    score += 12;
  }
  if (queryTokens.any(
    (token) => tokenizeSearchText(record.categoryFamily.label).contains(token),
  )) {
    score += 8;
  }
  return score;
}

bool recordMatchesQuery(PriceSourceRecord record, List<String> queryTokens) {
  if (queryTokens.isEmpty) {
    return true;
  }

  final searchable = buildSearchTerms(
    productName: record.productName,
    brand: record.brand,
    category: record.category,
    fuelType: record.fuelType,
    utilityType: record.utilityType,
    providerName: record.providerName,
    storeName: record.storeName,
    region: record.region,
    variantLabel: record.variantLabel,
    categoryFamily: record.categoryFamily,
    aliases: record.aliases,
  );

  return queryTokens.every(
    (token) => searchable.any(
      (candidate) => candidate == token || candidate.startsWith(token),
    ),
  );
}

int sourcePriority(PriceSourceType sourceType) {
  switch (sourceType) {
    case PriceSourceType.official:
      return 0;
    case PriceSourceType.community:
      return 1;
    case PriceSourceType.manual:
      return 2;
    case PriceSourceType.cached:
      return 3;
  }
}

PriceCategoryFamily inferCategoryFamilyForSearch({
  String? productName,
  String? category,
  String? fuelType,
  String? utilityType,
}) {
  return inferPriceCategoryFamily(
    category: category,
    fuelType: fuelType,
    utilityType: utilityType,
    productName: productName,
  );
}

String? inferFuelType(String productName, String? category) {
  final normalized = normalizeSearchText('$productName ${category ?? ''}');
  if (normalized.contains('diesel')) {
    return 'diesel';
  }
  if (normalized.contains('kerosene')) {
    return 'kerosene';
  }
  if (normalized.contains('gasoline') ||
      normalized.contains('petrol') ||
      normalized.contains('ron')) {
    return 'gasoline';
  }
  return null;
}

String? inferUtilityType({
  String? category,
  String? productName,
  String? providerName,
}) {
  final normalized = normalizeSearchText(
    [
      category,
      productName,
      providerName,
    ].whereType<String>().join(' '),
  );
  if (normalized.isEmpty) {
    return null;
  }
  if (_containsAny(normalized, {
    'electric',
    'electricity',
    'power',
    'meralco',
  })) {
    return 'electricity';
  }
  if (_containsAny(normalized, {'water', 'maynilad', 'manila water'})) {
    return 'water';
  }
  if (_containsAny(normalized, {
    'internet',
    'wifi',
    'fiber',
    'broadband',
    'pldt',
    'globe',
    'converge',
    'sky',
    'dito',
  })) {
    return 'internet';
  }
  if (_containsAny(normalized, {'rent', 'apartment', 'lease'})) {
    return 'rent';
  }
  if (_containsAny(normalized, {
    'lpg',
    'gas bill',
    'cooking gas',
    'house gas',
  })) {
    return 'gas';
  }
  if (normalizeSearchText(category ?? '') == 'utilities') {
    return 'utilities';
  }
  return null;
}

String utilityTypeLabel(String? utilityType) {
  switch ((utilityType ?? '').trim().toLowerCase()) {
    case 'electricity':
      return 'Electricity';
    case 'water':
      return 'Water';
    case 'internet':
      return 'Internet';
    case 'gas':
      return 'Gas';
    case 'rent':
      return 'Rent';
    default:
      return 'Utilities';
  }
}

String expenseCategoryForUtilityType(String? utilityType) {
  switch ((utilityType ?? '').trim().toLowerCase()) {
    case 'internet':
      return 'Internet';
    case 'gas':
      return 'Gas';
    case 'rent':
      return 'Rent';
    default:
      return 'Utilities';
  }
}

String defaultBillingCycleForFamily(PriceCategoryFamily family) {
  return family == PriceCategoryFamily.utilities ? 'month' : '';
}

String? extractUtilityProvider(String title, {String? utilityType}) {
  final normalized = normalizeSearchText(title);
  if (normalized.contains('meralco')) {
    return 'Meralco';
  }
  if (normalized.contains('maynilad')) {
    return 'Maynilad';
  }
  if (normalized.contains('manila water')) {
    return 'Manila Water';
  }
  if (normalized.contains('pldt')) {
    return 'PLDT';
  }
  if (normalized.contains('globe')) {
    return 'Globe';
  }
  if (normalized.contains('converge')) {
    return 'Converge';
  }
  if (normalized.contains('sky')) {
    return 'SKY';
  }
  if (normalized.contains('dito')) {
    return 'DITO';
  }
  if (normalized.contains('primewater')) {
    return 'PrimeWater';
  }

  final label = utilityTypeLabel(utilityType);
  final cleaned = title.trim();
  if (cleaned.isEmpty) {
    return null;
  }
  if (normalizeSearchText(cleaned) == normalizeSearchText(label)) {
    return null;
  }
  return null;
}

bool _containsAny(String haystack, Set<String> needles) {
  for (final needle in needles) {
    if (haystack.contains(needle)) {
      return true;
    }
  }
  return false;
}
