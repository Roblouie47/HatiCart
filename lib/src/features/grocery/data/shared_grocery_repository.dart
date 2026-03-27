import 'package:collection/collection.dart';
import 'package:rxdart/rxdart.dart';

import '../../../core/utils/cloud_id_codec.dart';
import 'cloud_shared_grocery_repository.dart';
import 'grocery_repository.dart';
import '../domain/grocery_models.dart';

class SharedGroceryRepository {
  SharedGroceryRepository({
    required GroceryRepository localRepository,
    required CloudSharedGroceryRepository cloudRepository,
  }) : _local = localRepository,
       _cloud = cloudRepository;

  final GroceryRepository _local;
  final CloudSharedGroceryRepository _cloud;

  Stream<GroceryCatalogData> watchCatalog() => _local.watchCatalog();

  Stream<List<GroceryEntryView>> watchEntries() {
    final localEntries = _local
        .watchEntries()
        .startWith(const <GroceryEntryView>[])
        .onErrorReturn(const <GroceryEntryView>[]);
    final cloudEntries = _cloud
        .watchEntries()
        .startWith(const <GroceryEntryView>[])
        .onErrorReturn(const <GroceryEntryView>[]);

    return Rx.combineLatest2(
      localEntries,
      cloudEntries,
      (List<GroceryEntryView> local, List<GroceryEntryView> cloud) =>
          [...cloud, ...local]
            ..sort((a, b) => b.purchasedAt.compareTo(a.purchasedAt)),
    );
  }

  Stream<List<PriceComparisonSummary>> watchComparisons() {
    return watchEntries().map((entries) {
      final grouped = groupBy(
        entries,
        (entry) =>
            '${entry.householdId ?? 'personal'}|${entry.itemName}|${entry.brand ?? ''}',
      );
      return grouped.values.map((group) {
        final sortedByDate = [...group]
          ..sort((a, b) => b.purchasedAt.compareTo(a.purchasedAt));
        final sortedByPrice = [...group]
          ..sort((a, b) => a.price.compareTo(b.price));
        final latest = sortedByDate.first;
        final previous = sortedByDate.length > 1 ? sortedByDate[1] : latest;
        final cheapest = sortedByPrice.first;
        final average = group.map((entry) => entry.price).average;
        return PriceComparisonSummary(
          itemId: '${latest.householdId ?? 'personal'}|${latest.itemId}',
          catalogItemId: latest.catalogItemId,
          itemName: latest.itemName,
          brand: latest.brand,
          category: latest.category,
          latestPrice: latest.price,
          latestStoreName: latest.storeName,
          cheapestPrice: cheapest.price,
          cheapestStoreName: cheapest.storeName,
          averagePrice: average,
          changeVsPrevious: latest.price - previous.price,
          history: [
            for (final entry in [
              ...group,
            ]..sort((a, b) => a.purchasedAt.compareTo(b.purchasedAt)))
              PriceHistoryPoint(
                date: entry.purchasedAt,
                price: entry.price,
                storeName: entry.storeName,
              ),
          ],
          isCloud: latest.isCloud,
          householdId: latest.householdId,
          householdName: latest.householdName,
        );
      }).toList()..sort((a, b) {
        final householdCompare = (a.householdName ?? '')
            .toLowerCase()
            .compareTo((b.householdName ?? '').toLowerCase());
        if (householdCompare != 0) {
          return householdCompare;
        }
        return a.label.toLowerCase().compareTo(b.label.toLowerCase());
      });
    });
  }

  Stream<List<GroceryListOverview>> watchGroceryLists() {
    final localLists = _local
        .watchGroceryLists()
        .startWith(const <GroceryListOverview>[])
        .onErrorReturn(const <GroceryListOverview>[]);
    final cloudLists = _cloud
        .watchLists()
        .startWith(const <GroceryListOverview>[])
        .onErrorReturn(const <GroceryListOverview>[]);

    return Rx.combineLatest2(
      localLists,
      cloudLists,
      (List<GroceryListOverview> local, List<GroceryListOverview> cloud) =>
          [...cloud, ...local]..sort((a, b) {
            final first =
                a.plannedDate ?? DateTime.fromMillisecondsSinceEpoch(0);
            final second =
                b.plannedDate ?? DateTime.fromMillisecondsSinceEpoch(0);
            return second.compareTo(first);
          }),
    );
  }

  Stream<BasketEstimate> watchBasketEstimate(String listId) {
    return CloudIdCodec.isCloudList(listId)
        ? _cloud.watchBasketEstimate(listId)
        : _local.watchBasketEstimate(listId);
  }

  Stream<BasketStoreComparison> watchBasketStoreComparison(String listId) {
    return CloudIdCodec.isCloudList(listId)
        ? _cloud.watchBasketStoreComparison(listId)
        : _local.watchBasketStoreComparison(listId);
  }

  Future<BasketEstimate> estimateBasket(String listId) {
    return CloudIdCodec.isCloudList(listId)
        ? _cloud.watchBasketEstimate(listId).first
        : _local.estimateBasket(listId);
  }

  Future<GroceryEntryView?> getEntryById(String id) =>
      CloudIdCodec.isCloudPriceEntry(id)
      ? _cloud.getEntryById(id)
      : _local.getEntryById(id);

  Future<void> saveCatalogItem({
    String? itemId,
    required String name,
    String? brand,
    String? category,
    double? defaultQuantity,
    String? defaultUnit,
  }) {
    return _local.saveCatalogItem(
      itemId: itemId,
      name: name,
      brand: brand,
      category: category,
      defaultQuantity: defaultQuantity,
      defaultUnit: defaultUnit,
    );
  }

  Future<void> deleteCatalogItem(String itemId) =>
      _local.deleteCatalogItem(itemId);

  Future<String> ensureCatalogItem({
    required String name,
    String? brand,
    String? category,
    double? defaultQuantity,
    String? defaultUnit,
  }) {
    return _local.ensureCatalogItem(
      name: name,
      brand: brand,
      category: category,
      defaultQuantity: defaultQuantity,
      defaultUnit: defaultUnit,
    );
  }

  Future<void> saveStore({
    String? storeId,
    required String name,
    String? city,
  }) {
    return _local.saveStore(storeId: storeId, name: name, city: city);
  }

  Future<String> ensureStore({required String name, String? city}) {
    return _local.ensureStore(name: name, city: city);
  }

  Future<String> savePriceEntry({
    String? entryId,
    String? householdGroupId,
    required String itemName,
    String? brand,
    String? category,
    required double quantity,
    String? unit,
    required String storeName,
    required double price,
    required DateTime purchasedAt,
    String? notes,
  }) {
    if (householdGroupId != null &&
        CloudIdCodec.isCloudGroup(householdGroupId)) {
      return _cloud.savePriceEntry(
        householdId: CloudIdCodec.groupDocId(householdGroupId),
        entryId: entryId,
        itemName: itemName,
        brand: brand,
        category: category,
        quantity: quantity,
        unit: unit,
        storeName: storeName,
        price: price,
        purchasedAt: purchasedAt,
        notes: notes,
      );
    }
    if (entryId != null && CloudIdCodec.isCloudPriceEntry(entryId)) {
      return _cloud.savePriceEntry(
        householdId: null,
        entryId: entryId,
        itemName: itemName,
        brand: brand,
        category: category,
        quantity: quantity,
        unit: unit,
        storeName: storeName,
        price: price,
        purchasedAt: purchasedAt,
        notes: notes,
      );
    }

    return _local.savePriceEntry(
      entryId: entryId,
      householdGroupId: householdGroupId,
      itemName: itemName,
      brand: brand,
      category: category,
      quantity: quantity,
      unit: unit,
      storeName: storeName,
      price: price,
      purchasedAt: purchasedAt,
      notes: notes,
    );
  }

  Future<void> deletePriceEntry(String entryId) =>
      CloudIdCodec.isCloudPriceEntry(entryId)
      ? _cloud.deletePriceEntry(entryId)
      : _local.deletePriceEntry(entryId);

  Future<String> saveGroceryList({
    required String title,
    DateTime? plannedDate,
    String? plannedStoreId,
    String? householdGroupId,
    required List<GroceryListDraftItem> items,
  }) {
    if (householdGroupId != null &&
        CloudIdCodec.isCloudGroup(householdGroupId)) {
      return _cloud.saveList(
        householdId: CloudIdCodec.groupDocId(householdGroupId),
        title: title,
        plannedDate: plannedDate,
        items: items,
      );
    }

    return _local.saveGroceryList(
      title: title,
      plannedDate: plannedDate,
      plannedStoreId: plannedStoreId,
      householdGroupId: householdGroupId,
      items: items,
    );
  }

  Future<void> updateGroceryListLine({
    required String listItemId,
    double? actualPrice,
    bool? isChecked,
  }) {
    return CloudIdCodec.isCloudListItem(listItemId)
        ? _cloud.updateListLine(
            encodedListItemId: listItemId,
            actualPrice: actualPrice,
            isChecked: isChecked,
          )
        : _local.updateGroceryListLine(
            listItemId: listItemId,
            actualPrice: actualPrice,
            isChecked: isChecked,
          );
  }

  Future<void> deleteGroceryList(String listId) {
    return CloudIdCodec.isCloudList(listId)
        ? _cloud.deleteList(listId)
        : _local.deleteGroceryList(listId);
  }

  Future<String> cloneGroceryList(String sourceListId, {String? title}) {
    return CloudIdCodec.isCloudList(sourceListId)
        ? _cloud.cloneList(sourceListId, title: title)
        : _local.cloneGroceryList(sourceListId, title: title);
  }
}
