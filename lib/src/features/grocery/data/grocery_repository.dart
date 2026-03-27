import 'package:collection/collection.dart';
import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/id_generator.dart';
import '../../groups/domain/group_models.dart';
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
    return _db
        .customSelect(
          'SELECT 1 AS trigger',
          readsFrom: {
            _db.groceryPriceEntries,
            _db.groceryItems,
            _db.stores,
            _db.householdGroups,
            _db.groupMembers,
          },
        )
        .watch()
        .asyncMap((_) => _loadEntries());
  }

  Stream<List<PriceComparisonSummary>> watchComparisons() {
    return watchEntries().map((entries) {
      final grouped = groupBy(
        entries,
        (entry) => '${entry.householdId ?? 'personal'}|${entry.itemId}',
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
        final history = [...group]
          ..sort((a, b) => a.purchasedAt.compareTo(b.purchasedAt));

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
          history: history
              .map(
                (entry) => PriceHistoryPoint(
                  date: entry.purchasedAt,
                  price: entry.price,
                  storeName: entry.storeName,
                ),
              )
              .toList(),
          isCloud: false,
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
    return _db
        .customSelect(
          'SELECT 1 AS trigger',
          readsFrom: {
            _db.groceryLists,
            _db.groceryListItems,
            _db.groceryPriceEntries,
            _db.groceryItems,
            _db.stores,
            _db.householdGroups,
            _db.groupMembers,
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
            _db.householdGroups,
          },
        )
        .watch()
        .asyncMap((_) => estimateBasket(listId));
  }

  Stream<BasketStoreComparison> watchBasketStoreComparison(String listId) {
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
        .asyncMap((_) => estimateBasketAcrossStores(listId));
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

    final householdName = list.householdGroupId == null
        ? null
        : (await (_db.select(_db.householdGroups)
                    ..where((tbl) => tbl.id.equals(list.householdGroupId!)))
                  .getSingleOrNull())
              ?.name;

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
        householdGroupId: list.householdGroupId,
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
      householdName: householdName,
    );
  }

  Future<GroceryEntryView?> getEntryById(String id) async {
    final entries = await _loadEntries();
    return entries.firstWhereOrNull((entry) => entry.id == id);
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

  Future<String> ensureCatalogItem({
    required String name,
    String? brand,
    String? category,
    double? defaultQuantity,
    String? defaultUnit,
  }) {
    return _findOrCreateItem(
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

  Future<String> ensureStore({required String name, String? city}) async {
    final resolvedName = name.trim();
    final stores = await _db.select(_db.stores).get();
    final existing = stores.firstWhereOrNull(
      (store) => store.name.trim().toLowerCase() == resolvedName.toLowerCase(),
    );
    if (existing != null) {
      if ((city ?? '').trim().isNotEmpty && existing.city != city?.trim()) {
        await (_db.update(_db.stores)
              ..where((tbl) => tbl.id.equals(existing.id)))
            .write(StoresCompanion(city: Value(city?.trim())));
      }
      return existing.id;
    }

    final id = _ids.next();
    await _db
        .into(_db.stores)
        .insert(
          StoresCompanion.insert(
            id: id,
            name: resolvedName,
            city: Value(_trimOrNull(city)),
            createdAt: DateTime.now(),
          ),
        );
    return id;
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
  }) async {
    GroceryPriceEntry? existingEntry;
    if (entryId != null) {
      existingEntry = await (_db.select(
        _db.groceryPriceEntries,
      )..where((tbl) => tbl.id.equals(entryId))).getSingleOrNull();
      if (existingEntry == null) {
        throw StateError('Price entry not found.');
      }
      householdGroupId = existingEntry.householdGroupId;
      if (householdGroupId != null) {
        await _ensureCanEditSharedPrices(householdGroupId);
      }
    }

    final itemId = await _findOrCreateItem(
      name: itemName,
      brand: brand,
      category: category,
      defaultQuantity: quantity,
      defaultUnit: unit,
    );
    final storeId = await _findOrCreateStore(name: storeName);
    final resolvedEntryId = entryId ?? _ids.next();

    final companion = GroceryPriceEntriesCompanion(
      id: Value(resolvedEntryId),
      itemId: Value(itemId),
      storeId: Value(storeId),
      householdGroupId: Value(householdGroupId),
      price: Value(price),
      quantity: Value(quantity),
      unit: Value(_trimOrNull(unit)),
      purchasedAt: Value(purchasedAt),
      notes: Value(_trimOrNull(notes)),
    );

    if (entryId == null) {
      await _db.into(_db.groceryPriceEntries).insert(companion);
      if (householdGroupId != null) {
        await _recordActivity(
          groupId: householdGroupId,
          type: 'shared_price_added',
          title: itemName,
        );
      }
    } else {
      await (_db.update(
        _db.groceryPriceEntries,
      )..where((tbl) => tbl.id.equals(entryId))).write(companion);
      if (householdGroupId != null) {
        await _recordActivity(
          groupId: householdGroupId,
          type: 'shared_price_updated',
          title: itemName,
        );
      }
    }
    return resolvedEntryId;
  }

  Future<void> deletePriceEntry(String entryId) async {
    final entry = await (_db.select(
      _db.groceryPriceEntries,
    )..where((tbl) => tbl.id.equals(entryId))).getSingleOrNull();
    if (entry == null) {
      return;
    }
    if (entry.householdGroupId != null) {
      await _ensureCanDeleteSharedPrices(entry.householdGroupId!);
    }
    await (_db.delete(
      _db.groceryPriceEntries,
    )..where((tbl) => tbl.id.equals(entryId))).go();
  }

  Future<String> saveGroceryList({
    required String title,
    DateTime? plannedDate,
    String? plannedStoreId,
    String? householdGroupId,
    required List<GroceryListDraftItem> items,
  }) async {
    if (householdGroupId != null) {
      await _ensureCanEditSharedLists(householdGroupId);
    }
    final listId = _ids.next();

    await _db.transaction(() async {
      await _db
          .into(_db.groceryLists)
          .insert(
            GroceryListsCompanion.insert(
              id: listId,
              title: title.trim(),
              plannedStoreId: Value(plannedStoreId),
              householdGroupId: Value(householdGroupId),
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
                plannedPrice: Value(item.plannedPrice),
                notes: Value(_trimOrNull(item.notes)),
              ),
            );
      }

      if (householdGroupId != null) {
        await _recordActivity(
          groupId: householdGroupId,
          type: 'shared_list_created',
          title: title.trim(),
        );
      }
    });
    return listId;
  }

  Future<void> updateGroceryListLine({
    required String listItemId,
    double? actualPrice,
    bool? isChecked,
  }) async {
    final listItem = await (_db.select(
      _db.groceryListItems,
    )..where((tbl) => tbl.id.equals(listItemId))).getSingleOrNull();
    if (listItem == null) {
      throw StateError('Grocery list line not found.');
    }
    final list = await (_db.select(
      _db.groceryLists,
    )..where((tbl) => tbl.id.equals(listItem.listId))).getSingleOrNull();
    if (list?.householdGroupId != null) {
      await _ensureCanEditSharedLists(list!.householdGroupId!);
    }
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
    final list = await (_db.select(
      _db.groceryLists,
    )..where((tbl) => tbl.id.equals(listId))).getSingleOrNull();
    if (list == null) {
      return;
    }
    if (list.householdGroupId != null) {
      await _ensureCanEditSharedLists(list.householdGroupId!);
    }
    await _db.transaction(() async {
      await (_db.delete(
        _db.groceryListItems,
      )..where((tbl) => tbl.listId.equals(listId))).go();
      await (_db.delete(
        _db.groceryLists,
      )..where((tbl) => tbl.id.equals(listId))).go();
    });
  }

  Future<String> cloneGroceryList(String sourceListId, {String? title}) async {
    final source = await (_db.select(
      _db.groceryLists,
    )..where((tbl) => tbl.id.equals(sourceListId))).getSingle();
    if (source.householdGroupId != null) {
      await _ensureCanEditSharedLists(source.householdGroupId!);
    }
    final sourceItems = await (_db.select(
      _db.groceryListItems,
    )..where((tbl) => tbl.listId.equals(sourceListId))).get();
    final newListId = _ids.next();
    final now = DateTime.now();

    await _db.transaction(() async {
      await _db
          .into(_db.groceryLists)
          .insert(
            GroceryListsCompanion.insert(
              id: newListId,
              title: title?.trim().isNotEmpty == true
                  ? title!.trim()
                  : '${source.title} again',
              plannedStoreId: Value(source.plannedStoreId),
              householdGroupId: Value(source.householdGroupId),
              plannedDate: Value(now),
              status: const Value('draft'),
              createdAt: now,
            ),
          );

      for (final item in sourceItems) {
        await _db
            .into(_db.groceryListItems)
            .insert(
              GroceryListItemsCompanion.insert(
                id: _ids.next(),
                listId: newListId,
                itemId: item.itemId,
                desiredQuantity: item.desiredQuantity,
                unit: Value(item.unit),
                preferredStoreId: Value(item.preferredStoreId),
                plannedPrice: Value(item.plannedPrice),
                actualPrice: const Value(null),
                isChecked: const Value(false),
                notes: Value(item.notes),
              ),
            );
      }

      if (source.householdGroupId != null) {
        final clonedTitle = title?.trim().isNotEmpty == true
            ? title!.trim()
            : '${source.title} again';
        await _recordActivity(
          groupId: source.householdGroupId!,
          type: 'shared_list_created',
          title: clonedTitle,
        );
      }
    });

    return newListId;
  }

  Future<BasketStoreComparison> estimateBasketAcrossStores(
    String listId,
  ) async {
    final list = await (_db.select(
      _db.groceryLists,
    )..where((tbl) => tbl.id.equals(listId))).getSingle();
    final listItems = await (_db.select(
      _db.groceryListItems,
    )..where((tbl) => tbl.listId.equals(listId))).get();
    final stores = await _db.select(_db.stores).get();
    final allEntries =
        await (_db.select(_db.groceryPriceEntries)..where((tbl) {
              if (list.householdGroupId == null) {
                return tbl.householdGroupId.isNull();
              }
              return tbl.householdGroupId.equals(list.householdGroupId!);
            }))
            .get();

    if (listItems.isEmpty || stores.isEmpty) {
      return BasketStoreComparison(
        listId: list.id,
        listTitle: list.title,
        stores: const [],
        bestStoreName: null,
        bestStoreTotal: null,
      );
    }

    final groceryItems =
        await (_db.select(_db.groceryItems)..where(
              (tbl) =>
                  tbl.id.isIn(listItems.map((item) => item.itemId).toSet()),
            ))
            .get();
    final itemById = {for (final item in groceryItems) item.id: item};
    final estimates = <StoreBasketEstimate>[];
    for (final store in stores) {
      var total = 0.0;
      var covered = 0;
      final missingItemLabels = <String>[];

      for (final item in listItems) {
        final entriesForStore =
            allEntries
                .where(
                  (entry) =>
                      entry.itemId == item.itemId && entry.storeId == store.id,
                )
                .toList()
              ..sort((a, b) => b.purchasedAt.compareTo(a.purchasedAt));
        if (entriesForStore.isEmpty) {
          final catalogItem = itemById[item.itemId];
          missingItemLabels.add(
            catalogItem?.brand == null || catalogItem?.brand?.isEmpty == true
                ? (catalogItem?.name ?? 'Item')
                : '${catalogItem!.name} | ${catalogItem.brand}',
          );
          continue;
        }

        final latest = entriesForStore.first;
        covered += 1;
        if (latest.quantity <= 0 || latest.unit != item.unit) {
          total += latest.price;
          continue;
        }
        total += (latest.price / latest.quantity) * item.desiredQuantity;
      }

      estimates.add(
        StoreBasketEstimate(
          storeId: store.id,
          storeName: store.name,
          estimatedTotal: _round(total),
          coveredItems: covered,
          totalItems: listItems.length,
          isBestValue: false,
          gapFromBest: null,
          missingItemLabels: missingItemLabels,
        ),
      );
    }

    final fullCoverage = estimates
        .where((estimate) => estimate.hasFullCoverage)
        .toList();
    final candidates = fullCoverage.isNotEmpty ? fullCoverage : [...estimates]
      ..sort((a, b) => b.coveredItems.compareTo(a.coveredItems));
    StoreBasketEstimate? best;
    if (candidates.isNotEmpty) {
      final bestCoverage = candidates.first.coveredItems;
      final sameCoverage =
          candidates.where((item) => item.coveredItems == bestCoverage).toList()
            ..sort((a, b) => a.estimatedTotal.compareTo(b.estimatedTotal));
      best = sameCoverage.first;
    }

    final finalized =
        estimates
            .map(
              (estimate) => StoreBasketEstimate(
                storeId: estimate.storeId,
                storeName: estimate.storeName,
                estimatedTotal: estimate.estimatedTotal,
                coveredItems: estimate.coveredItems,
                totalItems: estimate.totalItems,
                isBestValue: best?.storeId == estimate.storeId,
                gapFromBest: best == null
                    ? null
                    : estimate.storeId == best.storeId
                    ? 0
                    : estimate.coveredItems == best.coveredItems
                    ? _round(estimate.estimatedTotal - best.estimatedTotal)
                    : null,
                missingItemLabels: estimate.missingItemLabels,
              ),
            )
            .toList()
          ..sort((a, b) {
            if (a.coveredItems != b.coveredItems) {
              return b.coveredItems.compareTo(a.coveredItems);
            }
            return a.estimatedTotal.compareTo(b.estimatedTotal);
          });

    return BasketStoreComparison(
      listId: list.id,
      listTitle: list.title,
      stores: finalized,
      bestStoreName: best?.storeName,
      bestStoreTotal: best?.estimatedTotal,
    );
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

  Future<List<GroceryEntryView>> _loadEntries() async {
    final rows = await (_db.select(_db.groceryPriceEntries).join(
      [
        innerJoin(
          _db.groceryItems,
          _db.groceryItems.id.equalsExp(_db.groceryPriceEntries.itemId),
        ),
        innerJoin(
          _db.stores,
          _db.stores.id.equalsExp(_db.groceryPriceEntries.storeId),
        ),
        leftOuterJoin(
          _db.householdGroups,
          _db.householdGroups.id.equalsExp(
            _db.groceryPriceEntries.householdGroupId,
          ),
        ),
      ],
    )..orderBy([OrderingTerm.desc(_db.groceryPriceEntries.purchasedAt)])).get();

    final currentMembers = await (_db.select(
      _db.groupMembers,
    )..where((tbl) => tbl.isCurrentUser.equals(true))).get();
    final currentMemberByGroup = {
      for (final member in currentMembers) member.groupId: member,
    };

    return rows.map((row) {
      final entry = row.readTable(_db.groceryPriceEntries);
      final item = row.readTable(_db.groceryItems);
      final store = row.readTable(_db.stores);
      final group = row.readTableOrNull(_db.householdGroups);
      final access = _localAccess(group, currentMemberByGroup[group?.id]);
      return GroceryEntryView(
        id: entry.id,
        itemId: item.id,
        catalogItemId: item.id,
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
        householdId: entry.householdGroupId,
        householdName: group?.name,
        canEdit: entry.householdGroupId == null || access.canEditSharedPrices,
        canDelete: entry.householdGroupId == null || access.canManageGroup,
      );
    }).toList();
  }

  Future<List<GroceryListOverview>> _loadGroceryLists() async {
    final lists = await (_db.select(
      _db.groceryLists,
    )..orderBy([(tbl) => OrderingTerm.desc(tbl.createdAt)])).get();
    final items = await _db.select(_db.groceryListItems).get();
    final groups = await _db.select(_db.householdGroups).get();
    final currentMembers = await (_db.select(
      _db.groupMembers,
    )..where((tbl) => tbl.isCurrentUser.equals(true))).get();
    final currentMemberByGroup = {
      for (final member in currentMembers) member.groupId: member,
    };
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
          householdId: list.householdGroupId,
          householdName: groups
              .firstWhereOrNull((group) => group.id == list.householdGroupId)
              ?.name,
          canEdit:
              list.householdGroupId == null ||
              _localAccess(
                groups.firstWhereOrNull(
                  (group) => group.id == list.householdGroupId,
                ),
                currentMemberByGroup[list.householdGroupId],
              ).canEditSharedLists,
          canDelete:
              list.householdGroupId == null ||
              _localAccess(
                groups.firstWhereOrNull(
                  (group) => group.id == list.householdGroupId,
                ),
                currentMemberByGroup[list.householdGroupId],
              ).canEditSharedLists,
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
    String? householdGroupId,
  }) async {
    final entries =
        await (_db.select(_db.groceryPriceEntries)
              ..where((tbl) {
                var expression = tbl.itemId.equals(itemId);
                if (householdGroupId == null) {
                  expression = expression & tbl.householdGroupId.isNull();
                } else {
                  expression =
                      expression &
                      tbl.householdGroupId.equals(householdGroupId);
                }
                return expression;
              })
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

  GroupAccess _localAccess(HouseholdGroup? group, GroupMember? member) {
    return GroupAccess(
      role: _normalizeRole(member?.role, member?.isCurrentUser ?? true),
      isCloud: false,
      settings: HouseholdPermissionSettings(
        membersCanEditSharedPrices: group?.membersCanEditSharedPrices ?? false,
        membersCanEditSharedLists: group?.membersCanEditSharedLists ?? true,
        membersCanEditSharedExpenses:
            group?.membersCanEditSharedExpenses ?? true,
      ),
    );
  }

  Future<void> _ensureCanEditSharedPrices(String groupId) async {
    final access = await _groupAccess(groupId);
    if (!access.canEditSharedPrices) {
      throw StateError('Price editing is disabled for members.');
    }
  }

  Future<void> _ensureCanDeleteSharedPrices(String groupId) async {
    final access = await _groupAccess(groupId);
    if (!access.canManageGroup) {
      throw StateError('Only admins can delete this shared price.');
    }
  }

  Future<void> _ensureCanEditSharedLists(String groupId) async {
    final access = await _groupAccess(groupId);
    if (!access.canEditSharedLists) {
      throw StateError('Only admins can edit this shared list right now.');
    }
  }

  Future<GroupAccess> _groupAccess(String groupId) async {
    final group = await (_db.select(
      _db.householdGroups,
    )..where((tbl) => tbl.id.equals(groupId))).getSingleOrNull();
    final member =
        await (_db.select(_db.groupMembers)..where(
              (tbl) =>
                  tbl.groupId.equals(groupId) & tbl.isCurrentUser.equals(true),
            ))
            .getSingleOrNull();
    return _localAccess(group, member);
  }

  Future<void> _recordActivity({
    required String groupId,
    required String type,
    String? title,
  }) async {
    await _db
        .into(_db.householdActivityEvents)
        .insert(
          HouseholdActivityEventsCompanion.insert(
            id: _ids.next(),
            groupId: groupId,
            type: type,
            actorName: Value(await _currentActorName(groupId)),
            occurredAt: DateTime.now(),
            createdAt: DateTime.now(),
            title: Value(
              title?.trim().isNotEmpty == true ? title!.trim() : null,
            ),
          ),
        );
  }

  Future<String> _currentActorName(String groupId) async {
    final currentUser =
        await (_db.select(_db.groupMembers)..where(
              (tbl) =>
                  tbl.groupId.equals(groupId) & tbl.isCurrentUser.equals(true),
            ))
            .getSingleOrNull();
    if (currentUser != null) {
      return currentUser.displayName;
    }

    final firstMember =
        await (_db.select(_db.groupMembers)
              ..where((tbl) => tbl.groupId.equals(groupId))
              ..orderBy([(tbl) => OrderingTerm.asc(tbl.displayName)])
              ..limit(1))
            .getSingleOrNull();
    return firstMember?.displayName ?? 'Someone';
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

  String _normalizeRole(String? role, bool isCurrentUser) {
    final normalized = role?.trim().toLowerCase();
    if (normalized == 'admin' || normalized == 'member') {
      return normalized!;
    }
    return isCurrentUser ? 'admin' : 'member';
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
