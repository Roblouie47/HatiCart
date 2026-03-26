class GroceryEntryView {
  const GroceryEntryView({
    required this.id,
    required this.itemId,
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
  });

  final String id;
  final String itemId;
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
  });

  final String itemId;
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

  String get label =>
      brand == null || brand!.isEmpty ? itemName : '$itemName | $brand';
}

class GroceryListDraftItem {
  const GroceryListDraftItem({
    required this.itemId,
    required this.quantity,
    this.unit,
    this.preferredStoreId,
    this.notes,
  });

  final String itemId;
  final double quantity;
  final String? unit;
  final String? preferredStoreId;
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
  });

  final String id;
  final String title;
  final String status;
  final DateTime? plannedDate;
  final int itemCount;
  final double estimatedTotal;
  final double actualTotal;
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
}

class BasketEstimate {
  const BasketEstimate({
    required this.listId,
    required this.title,
    required this.plannedTotal,
    required this.actualTotal,
    required this.variance,
    required this.lines,
  });

  final String listId;
  final String title;
  final double plannedTotal;
  final double actualTotal;
  final double variance;
  final List<BasketEstimateLine> lines;
}
