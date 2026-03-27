import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:rxdart/rxdart.dart';

import '../../../core/services/firebase_bootstrap_service.dart';
import '../../../core/utils/cloud_id_codec.dart';
import '../../groups/domain/group_models.dart';
import '../domain/grocery_models.dart';

class CloudSharedGroceryRepository {
  CloudSharedGroceryRepository(this._bootstrapService);

  final FirebaseBootstrapService _bootstrapService;

  FirebaseFirestore get _firestore => FirebaseFirestore.instance;
  FirebaseAuth get _auth => FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _households =>
      _firestore.collection('households');

  Stream<List<GroceryEntryView>> watchEntries() {
    return _guardedStream(const <GroceryEntryView>[], () {
      return _watchHouseholdIds().switchMap((householdIds) {
        if (householdIds.isEmpty) {
          return Stream.value(const <GroceryEntryView>[]);
        }
        return Rx.combineLatestList(
          householdIds.map(_watchEntriesForHousehold).toList(),
        ).map((groups) {
          final merged = groups.expand((items) => items).toList()
            ..sort((a, b) => b.purchasedAt.compareTo(a.purchasedAt));
          return merged;
        });
      });
    });
  }

  Stream<List<GroceryListOverview>> watchLists() {
    return _guardedStream(const <GroceryListOverview>[], () {
      return _watchHouseholdIds().switchMap((householdIds) {
        if (householdIds.isEmpty) {
          return Stream.value(const <GroceryListOverview>[]);
        }

        return Rx.combineLatestList(
          householdIds.map(_watchListsForHousehold).toList(),
        ).map((groups) {
          final merged = groups.expand((items) => items).toList()
            ..sort((a, b) {
              final first =
                  a.plannedDate ?? DateTime.fromMillisecondsSinceEpoch(0);
              final second =
                  b.plannedDate ?? DateTime.fromMillisecondsSinceEpoch(0);
              return second.compareTo(first);
            });
          return merged;
        });
      });
    });
  }

  Stream<BasketEstimate> watchBasketEstimate(String encodedListId) {
    final parts = CloudIdCodec.listParts(encodedListId);
    return _guardedStream(
      BasketEstimate(
        listId: encodedListId,
        title: 'Shared list',
        plannedTotal: 0,
        actualTotal: 0,
        variance: 0,
        lines: const [],
        isCloud: true,
      ),
      () {
        return Rx.combineLatest2(
          _households.doc(parts.householdId).snapshots(),
          _households
              .doc(parts.householdId)
              .collection('grocery_lists')
              .doc(parts.listId)
              .snapshots(),
          (
            DocumentSnapshot<Map<String, dynamic>> household,
            DocumentSnapshot<Map<String, dynamic>> list,
          ) {
            final data = list.data() ?? <String, dynamic>{};
            final title = data['title'] as String? ?? 'Shared list';
            final householdName =
                household.data()?['name'] as String? ?? 'Household';
            final lines = _linesFromListData(
              parts.householdId,
              parts.listId,
              data,
            );
            final plannedTotal = lines.fold<double>(
              0,
              (total, item) => total + item.estimatedPrice,
            );
            final actualTotal = lines.fold<double>(
              0,
              (total, item) => total + item.actualPrice,
            );
            return BasketEstimate(
              listId: encodedListId,
              title: title,
              plannedTotal: _round(plannedTotal),
              actualTotal: _round(actualTotal),
              variance: _round(actualTotal - plannedTotal),
              lines: lines,
              isCloud: true,
              householdName: householdName,
            );
          },
        );
      },
    );
  }

  Stream<BasketStoreComparison> watchBasketStoreComparison(String encodedListId) {
    final parts = CloudIdCodec.listParts(encodedListId);
    return _guardedStream(
      BasketStoreComparison(
        listId: encodedListId,
        listTitle: 'Shared list',
        stores: const [],
        bestStoreName: null,
        bestStoreTotal: null,
      ),
      () {
        return Rx.combineLatest2(
          _households
              .doc(parts.householdId)
              .collection('grocery_lists')
              .doc(parts.listId)
              .snapshots(),
          _households
              .doc(parts.householdId)
              .collection('shared_prices')
              .snapshots(),
          (
            DocumentSnapshot<Map<String, dynamic>> listSnapshot,
            QuerySnapshot<Map<String, dynamic>> priceSnapshot,
          ) {
            final listData = listSnapshot.data() ?? <String, dynamic>{};
            final listItems = List<Map<String, dynamic>>.from(
              (listData['items'] as List<dynamic>? ?? const []).map(
                (item) => Map<String, dynamic>.from(item as Map),
              ),
            );
            final priceDocs = priceSnapshot.docs.map((doc) => doc.data()).toList();
            return _basketComparisonFromPriceDocs(
              encodedListId: encodedListId,
              listTitle: listData['title'] as String? ?? 'Shared list',
              listItems: listItems,
              priceDocs: priceDocs,
            );
          },
        );
      },
    );
  }

  Future<GroceryEntryView?> getEntryById(String encodedEntryId) async {
    await _ensureReady();
    final parts = CloudIdCodec.priceEntryParts(encodedEntryId);
    final household = await _households.doc(parts.householdId).get();
    final entry = await _households
        .doc(parts.householdId)
        .collection('shared_prices')
        .doc(parts.entryId)
        .get();
    if (!entry.exists || entry.data() == null) {
      return null;
    }
    final access = await _accessForHousehold(parts.householdId);
    return _mapPriceEntry(
      parts.householdId,
      household.data()?['name'] as String? ?? 'Household',
      entry,
      access,
    );
  }

  Future<String> savePriceEntry({
    required String? householdId,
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
    await _ensureReady();
    String resolvedHouseholdId;
    DocumentReference<Map<String, dynamic>> docRef;
    final now = Timestamp.now();

    if (entryId != null) {
      final parts = CloudIdCodec.priceEntryParts(entryId);
      resolvedHouseholdId = parts.householdId;
      await _ensureCanEditExistingSharedPrice(resolvedHouseholdId);
      docRef = _households
          .doc(resolvedHouseholdId)
          .collection('shared_prices')
          .doc(parts.entryId);
    } else {
      if (householdId == null || householdId.trim().isEmpty) {
        throw StateError('Choose a shared household first.');
      }
      resolvedHouseholdId = householdId;
      await _ensureHouseholdMember(resolvedHouseholdId);
      docRef = _households.doc(resolvedHouseholdId).collection('shared_prices').doc();
    }

    final payload = <String, dynamic>{
      'itemName': itemName.trim(),
      'itemKey': _itemKey(itemName, brand),
      'brand': _trimOrNull(brand),
      'category': _trimOrNull(category),
      'storeName': storeName.trim(),
      'storeKey': storeName.trim().toLowerCase(),
      'price': price,
      'quantity': quantity,
      'unit': _trimOrNull(unit),
      'purchasedAt': Timestamp.fromDate(purchasedAt),
      'notes': _trimOrNull(notes),
      'createdByUid': _auth.currentUser?.uid,
      'updatedAt': now,
    };
    if (entryId == null) {
      payload['createdAt'] = now;
    }
    await docRef.set(payload, SetOptions(merge: entryId != null));

    if (entryId != null) {
      await _recordActivity(
        householdId: resolvedHouseholdId,
        type: 'shared_price_updated',
        title: itemName,
      );
      return entryId;
    }
    await _recordActivity(
      householdId: resolvedHouseholdId,
      type: 'shared_price_added',
      title: itemName,
    );
    return CloudIdCodec.priceEntry(resolvedHouseholdId, docRef.id);
  }

  Future<void> deletePriceEntry(String encodedEntryId) async {
    await _ensureReady();
    final parts = CloudIdCodec.priceEntryParts(encodedEntryId);
    await _ensureCanDeleteSharedPrice(parts.householdId);
    await _households
        .doc(parts.householdId)
        .collection('shared_prices')
        .doc(parts.entryId)
        .delete();
  }

  Future<String> saveList({
    required String householdId,
    required String title,
    DateTime? plannedDate,
    required List<GroceryListDraftItem> items,
  }) async {
    await _ensureReady();
    await _ensureCanEditSharedLists(householdId);
    final listRef = _households.doc(householdId).collection('grocery_lists').doc();
    final householdSnapshot = await _households.doc(householdId).get();
    final householdName = householdSnapshot.data()?['name'] as String? ?? 'Household';
    final payloadItems = [
      for (var index = 0; index < items.length; index++)
        {
          'id': 'item-${index + 1}-${DateTime.now().microsecondsSinceEpoch}',
          'localItemId': items[index].itemId,
          'itemKey': _itemKey(items[index].itemName ?? 'item', items[index].brand),
          'itemName': items[index].itemName ?? 'Item',
          'brand': items[index].brand,
          'category': items[index].category,
          'desiredQuantity': items[index].quantity,
          'unit': items[index].unit,
          'preferredStoreName': items[index].preferredStoreName,
          'plannedPrice': items[index].plannedPrice ?? 0,
          'actualPrice': null,
          'isChecked': false,
          'notes': items[index].notes,
        },
    ];
    final plannedTotal = payloadItems.fold<double>(
      0,
      (total, item) => total + ((item['plannedPrice'] as num?)?.toDouble() ?? 0),
    );

    await listRef.set({
      'title': title.trim(),
      'plannedDate': plannedDate == null ? null : Timestamp.fromDate(plannedDate),
      'status': 'draft',
      'createdAt': Timestamp.now(),
      'updatedAt': Timestamp.now(),
      'householdName': householdName,
      'createdByUid': _auth.currentUser?.uid,
      'itemCount': payloadItems.length,
      'plannedTotal': _round(plannedTotal),
      'actualTotal': 0,
      'items': payloadItems,
    });

    await _recordActivity(
      householdId: householdId,
      type: 'shared_list_created',
      title: title.trim(),
    );

    return CloudIdCodec.list(householdId, listRef.id);
  }

  Future<void> updateListLine({
    required String encodedListItemId,
    double? actualPrice,
    bool? isChecked,
  }) async {
    await _ensureReady();
    final parts = CloudIdCodec.listItemParts(encodedListItemId);
    await _ensureCanEditSharedLists(parts.householdId);
    final ref = _households
        .doc(parts.householdId)
        .collection('grocery_lists')
        .doc(parts.listId);
    final snapshot = await ref.get();
    final data = snapshot.data();
    if (!snapshot.exists || data == null) {
      throw StateError('Shared grocery list not found.');
    }

    final items = List<Map<String, dynamic>>.from(
      (data['items'] as List<dynamic>? ?? const []).map(
        (item) => Map<String, dynamic>.from(item as Map),
      ),
    );
    for (final item in items) {
      if (item['id'] == parts.listItemId) {
        item['actualPrice'] = actualPrice;
        if (isChecked != null) {
          item['isChecked'] = isChecked;
        }
      }
    }
    final actualTotal = items.fold<double>(
      0,
      (total, item) => total + ((item['actualPrice'] as num?)?.toDouble() ?? 0),
    );

    await ref.update({
      'items': items,
      'actualTotal': _round(actualTotal),
      'updatedAt': Timestamp.now(),
    });
  }

  Future<void> deleteList(String encodedListId) async {
    await _ensureReady();
    final parts = CloudIdCodec.listParts(encodedListId);
    await _ensureCanEditSharedLists(parts.householdId);
    await _households
        .doc(parts.householdId)
        .collection('grocery_lists')
        .doc(parts.listId)
        .delete();
  }

  Future<String> cloneList(String encodedListId, {String? title}) async {
    await _ensureReady();
    final parts = CloudIdCodec.listParts(encodedListId);
    await _ensureCanEditSharedLists(parts.householdId);
    final snapshot = await _households
        .doc(parts.householdId)
        .collection('grocery_lists')
        .doc(parts.listId)
        .get();
    final data = snapshot.data();
    if (!snapshot.exists || data == null) {
      throw StateError('Shared grocery list not found.');
    }

    final clonedItems = List<Map<String, dynamic>>.from(
      (data['items'] as List<dynamic>? ?? const []).map(
        (item) => Map<String, dynamic>.from(item as Map),
      ),
    ).map((item) {
      item['id'] = 'item-${DateTime.now().microsecondsSinceEpoch}-${item['id']}';
      item['actualPrice'] = null;
      item['isChecked'] = false;
      return item;
    }).toList();

    final listRef = _households.doc(parts.householdId).collection('grocery_lists').doc();
    await listRef.set({
      'title': title?.trim().isNotEmpty == true
          ? title!.trim()
          : '${data['title'] as String? ?? 'Shared list'} again',
      'plannedDate': Timestamp.now(),
      'status': 'draft',
      'createdAt': Timestamp.now(),
      'updatedAt': Timestamp.now(),
      'householdName': data['householdName'],
      'createdByUid': _auth.currentUser?.uid,
      'itemCount': clonedItems.length,
      'plannedTotal': data['plannedTotal'] ?? 0,
      'actualTotal': 0,
      'items': clonedItems,
    });

    await _recordActivity(
      householdId: parts.householdId,
      type: 'shared_list_created',
      title: title?.trim().isNotEmpty == true
          ? title!.trim()
          : '${data['title'] as String? ?? 'Shared list'} again',
    );

    return CloudIdCodec.list(parts.householdId, listRef.id);
  }

  Stream<List<String>> _watchHouseholdIds() {
    return _auth.authStateChanges().switchMap((user) {
      if (user == null) {
        return Stream.value(const <String>[]);
      }

      return _firestore
          .collectionGroup('members')
          .where('uid', isEqualTo: user.uid)
          .snapshots()
          .map((snapshot) {
            final ids = <String>{};
            for (final doc in snapshot.docs) {
              final householdRef = doc.reference.parent.parent;
              if (householdRef != null) {
                ids.add(householdRef.id);
              }
            }
            final sorted = ids.toList()..sort();
            return sorted;
          });
    });
  }

  Stream<List<GroceryEntryView>> _watchEntriesForHousehold(String householdId) {
    final householdRef = _households.doc(householdId);
    return Rx.combineLatest3(
      householdRef.snapshots(),
      householdRef.collection('members').doc(_auth.currentUser?.uid).snapshots(),
      householdRef
          .collection('shared_prices')
          .orderBy('purchasedAt', descending: true)
          .snapshots(),
      (
        DocumentSnapshot<Map<String, dynamic>> household,
        DocumentSnapshot<Map<String, dynamic>> member,
        QuerySnapshot<Map<String, dynamic>> prices,
      ) {
        final householdName = household.data()?['name'] as String? ?? 'Household';
        final access = _accessFromDocs(household.data(), member.data());
        return prices.docs
            .map(
              (doc) => _mapPriceEntry(householdId, householdName, doc, access),
            )
            .toList();
      },
    );
  }

  Stream<List<GroceryListOverview>> _watchListsForHousehold(String householdId) {
    final householdRef = _households.doc(householdId);
    return Rx.combineLatest3(
      householdRef.snapshots(),
      householdRef.collection('members').doc(_auth.currentUser?.uid).snapshots(),
      householdRef.collection('grocery_lists').snapshots(),
      (
        DocumentSnapshot<Map<String, dynamic>> household,
        DocumentSnapshot<Map<String, dynamic>> member,
        QuerySnapshot<Map<String, dynamic>> lists,
      ) {
        final householdName = household.data()?['name'] as String? ?? 'Household';
        final access = _accessFromDocs(household.data(), member.data());
        return lists.docs.map((doc) {
          final data = doc.data();
          return GroceryListOverview(
            id: CloudIdCodec.list(householdId, doc.id),
            title: data['title'] as String? ?? 'Shared list',
            status: data['status'] as String? ?? 'draft',
            plannedDate: _asDateTime(data['plannedDate']),
            itemCount: (data['itemCount'] as num?)?.toInt() ?? 0,
            estimatedTotal: (data['plannedTotal'] as num?)?.toDouble() ?? 0,
            actualTotal: (data['actualTotal'] as num?)?.toDouble() ?? 0,
            isCloud: true,
            householdId: CloudIdCodec.group(householdId),
            householdName: householdName,
            canEdit: access.canEditSharedLists,
            canDelete: access.canEditSharedLists,
          );
        }).toList();
      },
    );
  }

  GroceryEntryView _mapPriceEntry(
    String householdId,
    String householdName,
    DocumentSnapshot<Map<String, dynamic>> doc,
    GroupAccess access,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    return GroceryEntryView(
      id: CloudIdCodec.priceEntry(householdId, doc.id),
      itemId: data['itemKey'] as String? ?? doc.id,
      itemName: data['itemName'] as String? ?? 'Item',
      brand: data['brand'] as String?,
      category: data['category'] as String?,
      storeId: data['storeKey'] as String? ?? '',
      storeName: data['storeName'] as String? ?? 'Store',
      price: (data['price'] as num?)?.toDouble() ?? 0,
      quantity: (data['quantity'] as num?)?.toDouble() ?? 0,
      unit: data['unit'] as String?,
      purchasedAt: _asDateTime(data['purchasedAt']) ?? DateTime.now(),
      notes: data['notes'] as String?,
      isCloud: true,
      householdId: CloudIdCodec.group(householdId),
      householdName: householdName,
      canEdit: access.canEditSharedPrices,
      canDelete: access.canManageGroup,
    );
  }

  BasketStoreComparison _basketComparisonFromPriceDocs({
    required String encodedListId,
    required String listTitle,
    required List<Map<String, dynamic>> listItems,
    required List<Map<String, dynamic>> priceDocs,
  }) {
    final groupedByStore = <String, List<Map<String, dynamic>>>{};
    for (final price in priceDocs) {
      final storeName = price['storeName'] as String? ?? 'Store';
      groupedByStore.putIfAbsent(storeName, () => []).add(price);
    }

    final estimates = <StoreBasketEstimate>[];
    for (final entry in groupedByStore.entries) {
      var total = 0.0;
      var covered = 0;
      final missingItemLabels = <String>[];
      for (final item in listItems) {
        final itemKey = item['itemKey'] as String? ?? '';
        final matches = entry.value
            .where((price) => (price['itemKey'] as String? ?? '') == itemKey)
            .toList()
          ..sort((a, b) {
            final first = _asDateTime(a['purchasedAt']) ?? DateTime(1970);
            final second = _asDateTime(b['purchasedAt']) ?? DateTime(1970);
            return second.compareTo(first);
          });
        if (matches.isEmpty) {
          final itemName = item['itemName'] as String? ?? 'Item';
          final brand = item['brand'] as String?;
          missingItemLabels.add(
            brand?.trim().isNotEmpty == true ? '$itemName | $brand' : itemName,
          );
          continue;
        }
        final latest = matches.first;
        covered += 1;
        final quantity = (latest['quantity'] as num?)?.toDouble() ?? 0;
        final desiredQuantity = (item['desiredQuantity'] as num?)?.toDouble() ?? 0;
        final unit = latest['unit'] as String?;
        final desiredUnit = item['unit'] as String?;
        final totalPrice = (latest['price'] as num?)?.toDouble() ?? 0;
        if (quantity <= 0 || unit == null || desiredUnit == null || unit != desiredUnit) {
          total += totalPrice;
        } else {
          total += (totalPrice / quantity) * desiredQuantity;
        }
      }

      estimates.add(
        StoreBasketEstimate(
          storeId: entry.key.toLowerCase(),
          storeName: entry.key,
          estimatedTotal: _round(total),
          coveredItems: covered,
          totalItems: listItems.length,
          isBestValue: false,
          gapFromBest: null,
          missingItemLabels: missingItemLabels,
        ),
      );
    }

    if (estimates.isEmpty) {
      return BasketStoreComparison(
        listId: encodedListId,
        listTitle: listTitle,
        stores: const [],
        bestStoreName: null,
        bestStoreTotal: null,
      );
    }

    final fullCoverage = estimates.where((estimate) => estimate.hasFullCoverage).toList();
    final candidates = fullCoverage.isNotEmpty
        ? fullCoverage
        : [...estimates]..sort((a, b) => b.coveredItems.compareTo(a.coveredItems));
    StoreBasketEstimate? best;
    if (candidates.isNotEmpty) {
      final bestCoverage = candidates.first.coveredItems;
      final sameCoverage = candidates
          .where((item) => item.coveredItems == bestCoverage)
          .toList()
        ..sort((a, b) => a.estimatedTotal.compareTo(b.estimatedTotal));
      best = sameCoverage.first;
    }

    final finalized = estimates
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
      listId: encodedListId,
      listTitle: listTitle,
      stores: finalized,
      bestStoreName: best?.storeName,
      bestStoreTotal: best?.estimatedTotal,
    );
  }

  List<BasketEstimateLine> _linesFromListData(
    String householdId,
    String listId,
    Map<String, dynamic> data,
  ) {
    final items = List<Map<String, dynamic>>.from(
      (data['items'] as List<dynamic>? ?? const []).map(
        (item) => Map<String, dynamic>.from(item as Map),
      ),
    );
    return items
        .map(
          (item) => BasketEstimateLine(
            listItemId: CloudIdCodec.listItem(
              householdId,
              listId,
              item['id'] as String? ?? '',
            ),
            itemName: [
              item['itemName'] as String? ?? 'Item',
              if ((item['brand'] as String?)?.trim().isNotEmpty == true)
                item['brand'] as String,
            ].join(' | '),
            quantity: (item['desiredQuantity'] as num?)?.toDouble() ?? 0,
            unit: item['unit'] as String?,
            storeName: item['preferredStoreName'] as String?,
            estimatedPrice: (item['plannedPrice'] as num?)?.toDouble() ?? 0,
            actualPrice: (item['actualPrice'] as num?)?.toDouble() ?? 0,
            isChecked: item['isChecked'] == true,
            notes: item['notes'] as String?,
          ),
        )
        .toList();
  }

  GroupAccess _accessFromDocs(
    Map<String, dynamic>? householdData,
    Map<String, dynamic>? memberData,
  ) {
    return GroupAccess(
      role: (memberData?['role'] as String? ?? 'member').trim().toLowerCase(),
      isCloud: true,
      settings: HouseholdPermissionSettings(
        membersCanEditSharedPrices:
            householdData?['membersCanEditSharedPrices'] == true,
        membersCanEditSharedLists:
            householdData?['membersCanEditSharedLists'] != false,
        membersCanEditSharedExpenses:
            householdData?['membersCanEditSharedExpenses'] != false,
      ),
    );
  }

  Future<GroupAccess> _accessForHousehold(String householdId) async {
    final household = await _households.doc(householdId).get();
    final member = await _households
        .doc(householdId)
        .collection('members')
        .doc(_auth.currentUser?.uid)
        .get();
    return _accessFromDocs(household.data(), member.data());
  }

  Future<void> _ensureHouseholdMember(String householdId) async {
    final member = await _households
        .doc(householdId)
        .collection('members')
        .doc(_auth.currentUser?.uid)
        .get();
    if (!member.exists) {
      throw StateError('Join this household first.');
    }
  }

  Future<void> _ensureCanEditExistingSharedPrice(String householdId) async {
    final access = await _accessForHousehold(householdId);
    if (!access.canEditSharedPrices) {
      throw StateError('Price editing is disabled for members.');
    }
  }

  Future<void> _ensureCanDeleteSharedPrice(String householdId) async {
    final access = await _accessForHousehold(householdId);
    if (!access.canManageGroup) {
      throw StateError('Only admins can delete this shared price.');
    }
  }

  Future<void> _ensureCanEditSharedLists(String householdId) async {
    final access = await _accessForHousehold(householdId);
    if (!access.canEditSharedLists) {
      throw StateError('Only admins can edit this shared list right now.');
    }
  }

  Future<void> _recordActivity({
    required String householdId,
    required String type,
    String? title,
    double? amount,
  }) async {
    await _households.doc(householdId).collection('activity_events').add({
      'type': type,
      'actorUid': _auth.currentUser?.uid,
      'actorName': await _currentActorName(householdId),
      'title': _trimOrNull(title),
      'amount': amount,
      'occurredAt': Timestamp.now(),
      'createdAt': Timestamp.now(),
    });
  }

  Future<String> _currentActorName(String householdId) async {
    final currentUid = _auth.currentUser?.uid;
    if (currentUid == null) {
      return 'Someone';
    }

    final memberSnapshot = await _households
        .doc(householdId)
        .collection('members')
        .doc(currentUid)
        .get();
    return memberSnapshot.data()?['displayName'] as String? ??
        _auth.currentUser?.displayName ??
        _auth.currentUser?.email?.split('@').first ??
        'Someone';
  }

  String _itemKey(String itemName, String? brand) {
    final normalizedBrand = brand?.trim().toLowerCase();
    return '${itemName.trim().toLowerCase()}|${normalizedBrand ?? ''}';
  }

  String? _trimOrNull(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  DateTime? _asDateTime(Object? value) {
    if (value is Timestamp) {
      return value.toDate();
    }
    if (value is DateTime) {
      return value;
    }
    return null;
  }

  double _round(double value) => (value * 100).round() / 100;

  Stream<T> _guardedStream<T>(T emptyValue, Stream<T> Function() builder) {
    return Stream.fromFuture(_bootstrapService.initialize()).switchMap((state) {
      if (!state.isReady) {
        return Stream.value(emptyValue);
      }
      return builder();
    });
  }

  Future<void> _ensureReady() async {
    final state = await _bootstrapService.initialize();
    if (!state.isReady) {
      throw StateError(state.message);
    }
  }
}
