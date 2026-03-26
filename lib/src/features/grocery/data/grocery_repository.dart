import 'package:collection/collection.dart';
import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/id_generator.dart';
import '../domain/grocery_models.dart';

class GroceryRepository {
  GroceryRepository(this._db, this._ids);

  final AppDatabase _db;
  final IdGenerator _ids;

  Stream<GroceryCatalogData> watchCatalog() {
    return _db
        .customSelect(
          'SELECT 1 AS trigger',
          readsFrom: {_db.groceryItems, _db.stores},
        )
        .watch()
        .asyncMap((_) => _loadCatalog());
  }

  Stream<List<GroceryEntryView>> watchEntries() {
    final query = _db.select(_db.groceryPriceEntries).join([
      innerJoin(
        _db.groceryItems,
        _db.groceryItems.id.equalsExp(_db.groceryPriceEntries.itemId),
      ),
      innerJoin(
        _db.stores,
        _db.stores.id.equalsExp(_db.groceryPriceEntries.storeId),
      ),
    ])..orderBy([OrderingTerm.desc(_db.groceryPriceEntries.purchasedAt)]);

    return query.watch().map(
      (rows) => rows.map((row) {
        final entry = row.readTable(_db.groceryPriceEntries);
        final item = row.readTable(_db.groceryItems);
        final store = row.readTable(_db.stores);
        return GroceryEntryView(
          id: entry.id,
          itemId: item.id,
          itemName: item.name,
          brand: item.brand,
          category: item.category,
          storeId: store.id,
          storeName: store.name,
          price: entry.price,
          quantity: entry.quantity,
          unit: entry.unit ?? item.defaultUnit,
          purchasedAt: entry.purchasedAt,
          notes: entry.notes,
        );
      }).toList(),
    );
  }

  Stream<List<PriceComparisonSummary>> watchComparisons() {
    return watchEntries().map((entries) {
      final grouped = groupBy(entries, (entry) => entry.itemId);
      return grouped.entries.map((group) {
        final sortedByDate = [...group.value]
          ..sort((a, b) => b.purchasedAt.compareTo(a.purchasedAt));
        final sortedByPrice = [...group.value]
          ..sort((a, b) => a.price.compareTo(b.price));
        final latest = sortedByDate.first;
        final previous = sortedByDate.length > 1 ? sortedByDate[1] : latest;
        final cheapest = sortedByPrice.first;
        final average = group.value.map((entry) => entry.price).average;
        final history = [...group.value]
          ..sort((a, b) => a.purchasedAt.compareTo(b.purchasedAt));

        return PriceComparisonSummary(
          itemId: latest.itemId,
          itemName: latest.itemName,
          brand: latest.brand,
          category: latest.category,
          latestPrice: latest.price,
          latestStoreName: latest.storeName,
          cheapestPrice: cheapest.price,
          cheapestStoreName: cheapest.storeName,
          averagePrice: average,
          changeVsPrevious: latest.price - previous.price,
          history: history
              .map(
                (entry) => PriceHistoryPoint(
                  date: entry.purchasedAt,
                  price: entry.price,
                  storeName: entry.storeName,
                ),
              )
              .toList(),
        );
      }).toList()..sort((a, b) => a.itemName.compareTo(b.itemName));
    });
  }

  Stream<List<GroceryListOverview>> watchGroceryLists() {
    return _db
        .customSelect(
          'SELECT 1 AS trigger',
          readsFrom: {
            _db.groceryLists,
            _db.groceryListItems,
            _db.groceryPriceEntries,
            _db.groceryItems,
            _db.stores,
          },
        )
        .watch()
        .asyncMap((_) => _loadGroceryLists());
  }

  Stream<BasketEstimate> watchBasketEstimate(String listId) {
    return _db
        .customSelect(
          'SELECT 1 AS trigger',
          readsFrom: {
            _db.groceryLists,
            _db.groceryListItems,
            _db.groceryPriceEntries,
            _db.groceryItems,
            _db.stores,
          },
        )
        .watch()
        .asyncMap((_) => estimateBasket(listId));
  }

  Future<BasketEstimate> estimateBasket(String listId) async {
    final list = await (_db.select(
      _db.groceryLists,
    )..where((tbl) => tbl.id.equals(listId))).getSingle();
    final rows = await (_db.select(_db.groceryListItems).join([
      innerJoin(
        _db.groceryItems,
        _db.groceryItems.id.equalsExp(_db.groceryListItems.itemId),
      ),
      leftOuterJoin(
        _db.stores,
        _db.stores.id.equalsExp(_db.groceryListItems.preferredStoreId),
      ),
    ])..where(_db.groceryListItems.listId.equals(listId))).get();

    final lines = <BasketEstimateLine>[];
    var plannedTotal = 0.0;
    var actualTotal = 0.0;

    for (final row in rows) {
      final listItem = row.readTable(_db.groceryListItems);
      final item = row.readTable(_db.groceryItems);
      final store = row.readTableOrNull(_db.stores);

      final latest = await _latestPriceForItem(
        item.id,
        preferredStoreId: listItem.preferredStoreId,
      );
      final estimatedPrice =
          listItem.plannedPrice ??
          _estimateLineTotal(
            latest,
            desiredQuantity: listItem.desiredQuantity,
            desiredUnit: listItem.unit ?? item.defaultUnit,
          );
      final actualPrice = listItem.actualPrice ?? 0;

      plannedTotal += estimatedPrice;
      actualTotal += actualPrice;
      lines.add(
        BasketEstimateLine(
          listItemId: listItem.id,
          itemName: item.brand == null
              ? item.name
              : '${item.name} | ${item.brand}',
          quantity: listItem.desiredQuantity,
          unit: listItem.unit ?? item.defaultUnit,
          storeName: store?.name ?? latest?.storeName,
          estimatedPrice: _round(estimatedPrice),
          actualPrice: _round(actualPrice),
          isChecked: listItem.isChecked,
          notes: listItem.notes,
        ),
      );
    }

    return BasketEstimate(
      listId: list.id,
      title: list.title,
      plannedTotal: _round(plannedTotal),
      actualTotal: _round(actualTotal),
      variance: _round(actualTotal - plannedTotal),
      lines: lines,
    );
  }

  Future<GroceryEntryView?> getEntryById(String id) async {
    final row = await (_db.select(_db.groceryPriceEntries).join([
      innerJoin(
        _db.groceryItems,
        _db.groceryItems.id.equalsExp(_db.groceryPriceEntries.itemId),
      ),
      innerJoin(
        _db.stores,
        _db.stores.id.equalsExp(_db.groceryPriceEntries.storeId),
      ),
    ])..where(_db.groceryPriceEntries.id.equals(id))).getSingleOrNull();

    if (row == null) {
      return null;
    }

    final entry = row.readTable(_db.groceryPriceEntries);
    final item = row.readTable(_db.groceryItems);
    final store = row.readTable(_db.stores);
    return GroceryEntryView(
      id: entry.id,
      itemId: item.id,
      itemName: item.name,
      brand: item.brand,
      category: item.category,
      storeId: store.id,
      storeName: store.name,
      price: entry.price,
      quantity: entry.quantity,
      unit: entry.unit ?? item.defaultUnit,
      purchasedAt: entry.purchasedAt,
      notes: entry.notes,
    );
  }

  Future<void> saveCatalogItem({
    String? itemId,
    required String name,
    String? brand,
    String? category,
    double? defaultQuantity,
    String? defaultUnit,
  }) async {
    final normalizedName = name.trim();
    final normalizedBrand = _trimOrNull(brand);
    final normalizedCategory = _trimOrNull(category);
    final normalizedUnit = _trimOrNull(defaultUnit);
    final existing = await _db.select(_db.groceryItems).get();
    final duplicate = existing.firstWhereOrNull(
      (item) =>
          item.id != itemId &&
          item.name.trim().toLowerCase() == normalizedName.toLowerCase() &&
          (item.brand ?? '').trim().toLowerCase() ==
              (normalizedBrand ?? '').toLowerCase(),
    );

    if (itemId == null) {
      if (duplicate != null) {
        itemId = duplicate.id;
      }
    } else if (duplicate != null) {
      throw StateError(
        'A grocery item with the same name and brand already exists.',
      );
    }

    final companion = GroceryItemsCompanion(
      id: Value(itemId ?? _ids.next()),
      name: Value(normalizedName),
      brand: Value(normalizedBrand),
      category: Value(normalizedCategory),
      defaultQuantity: Value(defaultQuantity),
      defaultUnit: Value(normalizedUnit),
      createdAt: Value(DateTime.now()),
    );

    if (itemId == null) {
      await _db.into(_db.groceryItems).insert(companion);
    } else {
      final resolvedItemId = itemId;
      final current = await (_db.select(
        _db.groceryItems,
      )..where((tbl) => tbl.id.equals(resolvedItemId))).getSingle();
      await (_db.update(_db.groceryItems)
            ..where((tbl) => tbl.id.equals(resolvedItemId)))
          .write(companion.copyWith(createdAt: Value(current.createdAt)));
    }
  }

  Future<void> deleteCatalogItem(String itemId) async {
    await _db.transaction(() async {
      await (_db.delete(
        _db.groceryListItems,
      )..where((tbl) => tbl.itemId.equals(itemId))).go();
      await (_db.delete(
        _db.groceryPriceEntries,
      )..where((tbl) => tbl.itemId.equals(itemId))).go();
      await (_db.delete(
        _db.groceryItems,
      )..where((tbl) => tbl.id.equals(itemId))).go();
    });
  }

  Future<void> saveStore({
    String? storeId,
    required String name,
    String? city,
  }) async {
    final normalizedName = name.trim();
    final normalizedCity = _trimOrNull(city);
    final stores = await _db.select(_db.stores).get();
    final duplicate = stores.firstWhereOrNull(
      (store) =>
          store.id != storeId &&
          store.name.trim().toLowerCase() == normalizedName.toLowerCase(),
    );

    if (storeId == null) {
      if (duplicate != null) {
        await (_db.update(
          _db.stores,
        )..where((tbl) => tbl.id.equals(duplicate.id))).write(
          StoresCompanion(
            id: Value(duplicate.id),
            name: Value(duplicate.name),
            city: Value(normalizedCity ?? duplicate.city),
            createdAt: Value(duplicate.createdAt),
          ),
        );
        return;
      }
    } else if (duplicate != null) {
      throw StateError('A store with the same name already exists.');
    }

    final companion = StoresCompanion(
      id: Value(storeId ?? _ids.next()),
      name: Value(normalizedName),
      city: Value(normalizedCity),
      createdAt: Value(DateTime.now()),
    );

    if (storeId == null) {
      await _db.into(_db.stores).insert(companion);
    } else {
      final resolvedStoreId = storeId;
      final current = await (_db.select(
        _db.stores,
      )..where((tbl) => tbl.id.equals(resolvedStoreId))).getSingle();
      await (_db.update(_db.stores)
            ..where((tbl) => tbl.id.equals(resolvedStoreId)))
          .write(companion.copyWith(createdAt: Value(current.createdAt)));
    }
  }

  Future<void> savePriceEntry({
    String? entryId,
    required String itemName,
    String? brand,
    String? category,
    required double quantity,
    String? unit,
    required String storeName,
    required double price,
    required DateTime purchasedAt,
    String? notes,
  }) async {
    final itemId = await _findOrCreateItem(
      name: itemName,
      brand: brand,
      category: category,
      defaultQuantity: quantity,
      defaultUnit: unit,
    );
    final storeId = await _findOrCreateStore(name: storeName);

    final companion = GroceryPriceEntriesCompanion(
      id: Value(entryId ?? _ids.next()),
      itemId: Value(itemId),
      storeId: Value(storeId),
      price: Value(price),
      quantity: Value(quantity),
      unit: Value(_trimOrNull(unit)),
      purchasedAt: Value(purchasedAt),
      notes: Value(_trimOrNull(notes)),
    );

    if (entryId == null) {
      await _db.into(_db.groceryPriceEntries).insert(companion);
    } else {
      await (_db.update(
        _db.groceryPriceEntries,
      )..where((tbl) => tbl.id.equals(entryId))).write(companion);
    }
  }

  Future<void> deletePriceEntry(String entryId) async {
    await (_db.delete(
      _db.groceryPriceEntries,
    )..where((tbl) => tbl.id.equals(entryId))).go();
  }

  Future<void> saveGroceryList({
    required String title,
    DateTime? plannedDate,
    String? plannedStoreId,
    required List<GroceryListDraftItem> items,
  }) async {
    final listId = _ids.next();

    await _db.transaction(() async {
      await _db
          .into(_db.groceryLists)
          .insert(
            GroceryListsCompanion.insert(
              id: listId,
              title: title.trim(),
              plannedStoreId: Value(plannedStoreId),
              plannedDate: Value(plannedDate),
              createdAt: DateTime.now(),
            ),
          );

      for (final item in items) {
        await _db
            .into(_db.groceryListItems)
            .insert(
              GroceryListItemsCompanion.insert(
                id: _ids.next(),
                listId: listId,
                itemId: item.itemId,
                desiredQuantity: item.quantity,
                unit: Value(item.unit),
                preferredStoreId: Value(item.preferredStoreId),
                plannedPrice: const Value(null),
                notes: Value(_trimOrNull(item.notes)),
              ),
            );
      }
    });
  }

  Future<void> updateGroceryListLine({
    required String listItemId,
    double? actualPrice,
    bool? isChecked,
  }) async {
    await (_db.update(
      _db.groceryListItems,
    )..where((tbl) => tbl.id.equals(listItemId))).write(
      GroceryListItemsCompanion(
        actualPrice: Value(actualPrice),
        isChecked: isChecked == null ? const Value.absent() : Value(isChecked),
      ),
    );
  }

  Future<void> deleteGroceryList(String listId) async {
    await _db.transaction(() async {
      await (_db.delete(
        _db.groceryListItems,
      )..where((tbl) => tbl.listId.equals(listId))).go();
      await (_db.delete(
        _db.groceryLists,
      )..where((tbl) => tbl.id.equals(listId))).go();
    });
  }

  Future<GroceryCatalogData> _loadCatalog() async {
    final items = await (_db.select(
      _db.groceryItems,
    )..orderBy([(tbl) => OrderingTerm.asc(tbl.name)])).get();
    final stores = await (_db.select(
      _db.stores,
    )..orderBy([(tbl) => OrderingTerm.asc(tbl.name)])).get();

    return GroceryCatalogData(
      items: items
          .map(
            (item) => GroceryCatalogItem(
              id: item.id,
              name: item.name,
              brand: item.brand,
              category: item.category,
              defaultQuantity: item.defaultQuantity,
              defaultUnit: item.defaultUnit,
            ),
          )
          .toList(),
      stores: stores
          .map(
            (store) =>
                StoreOption(id: store.id, name: store.name, city: store.city),
          )
          .toList(),
    );
  }

  Future<List<GroceryListOverview>> _loadGroceryLists() async {
    final lists = await (_db.select(
      _db.groceryLists,
    )..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)])).get();
    final items = await _db.select(_db.groceryListItems).get();
    final estimates = await Future.wait(
      lists.map((list) => estimateBasket(list.id)),
    );

    return [
      for (final list in lists)
        GroceryListOverview(
          id: list.id,
          title: list.title,
          status: list.status,
          plannedDate: list.plannedDate,
          itemCount: items.where((item) => item.listId == list.id).length,
          estimatedTotal: estimates
              .firstWhere((estimate) => estimate.listId == list.id)
              .plannedTotal,
          actualTotal: estimates
              .firstWhere((estimate) => estimate.listId == list.id)
              .actualTotal,
        ),
    ];
  }

  Future<String> _findOrCreateItem({
    required String name,
    String? brand,
    String? category,
    double? defaultQuantity,
    String? defaultUnit,
  }) async {
    final allItems = await _db.select(_db.groceryItems).get();
    final existing = allItems.firstWhereOrNull(
      (item) =>
          item.name.trim().toLowerCase() == name.trim().toLowerCase() &&
          (item.brand ?? '').trim().toLowerCase() ==
              (brand ?? '').trim().toLowerCase(),
    );
    if (existing != null) {
      await (_db.update(
        _db.groceryItems,
      )..where((tbl) => tbl.id.equals(existing.id))).write(
        GroceryItemsCompanion(
          name: Value(existing.name),
          brand: Value(_trimOrNull(brand) ?? existing.brand),
          category: Value(_trimOrNull(category) ?? existing.category),
          defaultQuantity: Value(defaultQuantity ?? existing.defaultQuantity),
          defaultUnit: Value(_trimOrNull(defaultUnit) ?? existing.defaultUnit),
        ),
      );
      return existing.id;
    }

    final id = _ids.next();
    await _db
        .into(_db.groceryItems)
        .insert(
          GroceryItemsCompanion.insert(
            id: id,
            name: name.trim(),
            brand: Value(_trimOrNull(brand)),
            category: Value(_trimOrNull(category)),
            defaultQuantity: Value(defaultQuantity),
            defaultUnit: Value(_trimOrNull(defaultUnit)),
            createdAt: DateTime.now(),
          ),
        );
    return id;
  }

  Future<String> _findOrCreateStore({required String name}) async {
    final stores = await _db.select(_db.stores).get();
    final existing = stores.firstWhereOrNull(
      (store) => store.name.trim().toLowerCase() == name.trim().toLowerCase(),
    );
    if (existing != null) {
      return existing.id;
    }

    final id = _ids.next();
    await _db
        .into(_db.stores)
        .insert(
          StoresCompanion.insert(
            id: id,
            name: name.trim(),
            createdAt: DateTime.now(),
          ),
        );
    return id;
  }

  Future<_LatestPrice?> _latestPriceForItem(
    String itemId, {
    String? preferredStoreId,
  }) async {
    final entries =
        await (_db.select(_db.groceryPriceEntries)
              ..where((tbl) => tbl.itemId.equals(itemId))
              ..orderBy([(tbl) => OrderingTerm.desc(tbl.purchasedAt)]))
            .get();

    if (entries.isEmpty) {
      return null;
    }

    final selected = preferredStoreId == null
        ? entries.first
        : entries.firstWhereOrNull(
                (entry) => entry.storeId == preferredStoreId,
              ) ??
              entries.first;
    final store = await (_db.select(
      _db.stores,
    )..where((tbl) => tbl.id.equals(selected.storeId))).getSingle();

    final unitPrice = selected.quantity == 0
        ? selected.price
        : selected.price / selected.quantity;
    return _LatestPrice(
      totalPrice: selected.price,
      unitPrice: unitPrice,
      quantity: selected.quantity,
      unit: selected.unit,
      storeName: store.name,
    );
  }

  double _estimateLineTotal(
    _LatestPrice? latest, {
    required double desiredQuantity,
    required String? desiredUnit,
  }) {
    if (latest == null) {
      return 0;
    }
    if (latest.quantity <= 0) {
      return _round(latest.totalPrice);
    }

    final normalizedDesiredUnit = desiredUnit?.trim().toLowerCase();
    final normalizedLatestUnit = latest.unit?.trim().toLowerCase();
    final sameUnit =
        normalizedDesiredUnit == null ||
        normalizedLatestUnit == null ||
        normalizedDesiredUnit == normalizedLatestUnit;

    if (!sameUnit) {
      return _round(latest.totalPrice);
    }

    return _round(latest.unitPrice * desiredQuantity);
  }

  String? _trimOrNull(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  double _round(double value) => (value * 100).round() / 100;
}

class _LatestPrice {
  const _LatestPrice({
    required this.totalPrice,
    required this.unitPrice,
    required this.quantity,
    required this.unit,
    required this.storeName,
  });

  final double totalPrice;
  final double unitPrice;
  final double quantity;
  final String? unit;
  final String storeName;
}
