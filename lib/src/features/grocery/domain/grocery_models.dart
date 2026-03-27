class GroceryEntryView {
  const GroceryEntryView({
    required this.id,
    required this.itemId,
    this.catalogItemId,
    required this.itemName,
    required this.brand,
    required this.category,
    required this.storeId,
    required this.storeName,
    required this.price,
    required this.quantity,
    required this.unit,
    required this.purchasedAt,
    required this.notes,
    this.isCloud = false,
    this.householdId,
    this.householdName,
    this.canEdit = true,
    this.canDelete = true,
  });

  final String id;
  final String itemId;
  final String? catalogItemId;
  final String itemName;
  final String? brand;
  final String? category;
  final String storeId;
  final String storeName;
  final double price;
  final double quantity;
  final String? unit;
  final DateTime purchasedAt;
  final String? notes;
  final bool isCloud;
  final String? householdId;
  final String? householdName;
  final bool canEdit;
  final bool canDelete;

  String get label =>
      brand == null || brand!.isEmpty ? itemName : '$itemName | $brand';
  double get unitPrice => quantity == 0 ? price : price / quantity;
}

class GroceryCatalogItem {
  const GroceryCatalogItem({
    required this.id,
    required this.name,
    this.brand,
    this.category,
    this.defaultQuantity,
    this.defaultUnit,
  });

  final String id;
  final String name;
  final String? brand;
  final String? category;
  final double? defaultQuantity;
  final String? defaultUnit;

  String get label => brand == null || brand!.isEmpty ? name : '$name | $brand';
}

class StoreOption {
  const StoreOption({required this.id, required this.name, this.city});

  final String id;
  final String name;
  final String? city;
}

class GroceryCatalogData {
  const GroceryCatalogData({required this.items, required this.stores});

  final List<GroceryCatalogItem> items;
  final List<StoreOption> stores;
}

class PriceHistoryPoint {
  const PriceHistoryPoint({
    required this.date,
    required this.price,
    required this.storeName,
  });

  final DateTime date;
  final double price;
  final String storeName;
}

class PriceComparisonSummary {
  const PriceComparisonSummary({
    required this.itemId,
    this.catalogItemId,
    required this.itemName,
    required this.brand,
    required this.category,
    required this.latestPrice,
    required this.latestStoreName,
    required this.cheapestPrice,
    required this.cheapestStoreName,
    required this.averagePrice,
    required this.changeVsPrevious,
    required this.history,
    this.isCloud = false,
    this.householdId,
    this.householdName,
  });

  final String itemId;
  final String? catalogItemId;
  final String itemName;
  final String? brand;
  final String? category;
  final double latestPrice;
  final String latestStoreName;
  final double cheapestPrice;
  final String cheapestStoreName;
  final double averagePrice;
  final double changeVsPrevious;
  final List<PriceHistoryPoint> history;
  final bool isCloud;
  final String? householdId;
  final String? householdName;

  String get label =>
      brand == null || brand!.isEmpty ? itemName : '$itemName | $brand';
  bool get hasIncrease => changeVsPrevious > 0.01;
  bool get hasDecrease => changeVsPrevious < -0.01;
}

class GroceryListDraftItem {
  const GroceryListDraftItem({
    required this.itemId,
    required this.quantity,
    this.unit,
    this.preferredStoreId,
    this.preferredStoreName,
    this.itemName,
    this.brand,
    this.category,
    this.plannedPrice,
    this.notes,
  });

  final String itemId;
  final double quantity;
  final String? unit;
  final String? preferredStoreId;
  final String? preferredStoreName;
  final String? itemName;
  final String? brand;
  final String? category;
  final double? plannedPrice;
  final String? notes;
}

class GroceryListOverview {
  const GroceryListOverview({
    required this.id,
    required this.title,
    required this.status,
    required this.plannedDate,
    required this.itemCount,
    required this.estimatedTotal,
    required this.actualTotal,
    this.isCloud = false,
    this.householdId,
    this.householdName,
    this.canEdit = true,
    this.canDelete = true,
  });

  final String id;
  final String title;
  final String status;
  final DateTime? plannedDate;
  final int itemCount;
  final double estimatedTotal;
  final double actualTotal;
  final bool isCloud;
  final String? householdId;
  final String? householdName;
  final bool canEdit;
  final bool canDelete;
}

class BasketEstimateLine {
  const BasketEstimateLine({
    required this.listItemId,
    required this.itemName,
    required this.quantity,
    required this.unit,
    required this.storeName,
    required this.estimatedPrice,
    required this.actualPrice,
    required this.isChecked,
    required this.notes,
  });

  final String listItemId;
  final String itemName;
  final double quantity;
  final String? unit;
  final String? storeName;
  final double estimatedPrice;
  final double actualPrice;
  final bool isChecked;
  final String? notes;

  bool get hasActualPrice => actualPrice > 0.009;
}

class BasketEstimate {
  const BasketEstimate({
    required this.listId,
    required this.title,
    required this.plannedTotal,
    required this.actualTotal,
    required this.variance,
    required this.lines,
    this.isCloud = false,
    this.householdName,
  });

  final String listId;
  final String title;
  final double plannedTotal;
  final double actualTotal;
  final double variance;
  final List<BasketEstimateLine> lines;
  final bool isCloud;
  final String? householdName;

  int get actualLineCount => lines.where((line) => line.hasActualPrice).length;
  int get checkedLineCount => lines.where((line) => line.isChecked).length;
  bool get hasActualTotals => actualTotal > 0.009 && actualLineCount > 0;
}

class StoreBasketEstimate {
  const StoreBasketEstimate({
    required this.storeId,
    required this.storeName,
    required this.estimatedTotal,
    required this.coveredItems,
    required this.totalItems,
    required this.isBestValue,
    this.gapFromBest,
    this.missingItemLabels = const [],
  });

  final String storeId;
  final String storeName;
  final double estimatedTotal;
  final int coveredItems;
  final int totalItems;
  final bool isBestValue;
  final double? gapFromBest;
  final List<String> missingItemLabels;

  bool get hasFullCoverage => coveredItems == totalItems && totalItems > 0;
  int get missingItems => totalItems - coveredItems;
  bool get hasComparableGap => gapFromBest != null && gapFromBest! > 0.009;
}

class BasketStoreComparison {
  const BasketStoreComparison({
    required this.listId,
    required this.listTitle,
    required this.stores,
    required this.bestStoreName,
    required this.bestStoreTotal,
  });

  final String listId;
  final String listTitle;
  final List<StoreBasketEstimate> stores;
  final String? bestStoreName;
  final double? bestStoreTotal;
}
