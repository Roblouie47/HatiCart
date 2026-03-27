import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/services/firebase_bootstrap_service.dart';
import '../domain/price_search_models.dart';
import 'price_search_support.dart';

class CommunityPriceRepository {
  CommunityPriceRepository(this._bootstrapService);

  final FirebaseBootstrapService _bootstrapService;

  FirebaseFirestore get _firestore => FirebaseFirestore.instance;
  FirebaseAuth get _auth => FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection('community_price_entries');

  Future<List<PriceSourceRecord>> search({
    required List<String> queryTokens,
  }) async {
    final state = await _bootstrapService.initialize();
    if (!state.isReady || _auth.currentUser == null) {
      return const [];
    }

    Query<Map<String, dynamic>> query = _collection.limit(120);
    if (queryTokens.isNotEmpty) {
      query = query.where(
        'searchTokens',
        arrayContainsAny: queryTokens.take(10).toList(),
      );
    }

    final snapshot = await query.get();
    return snapshot.docs.map(_mapDoc).toList();
  }

  Future<void> submit({
    required String productName,
    String? brand,
    String? category,
    PriceCategoryFamily? categoryFamily,
    String? fuelType,
    String? utilityType,
    String? providerName,
    String? billingCycle,
    String? storeName,
    String? storeType,
    String? region,
    required double price,
    required double quantityValue,
    required String quantityUnit,
    required DateTime purchasedAt,
    String? notes,
  }) async {
    final state = await _bootstrapService.initialize();
    if (!state.isReady) {
      throw StateError(state.message);
    }
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in first to share a community price.');
    }

    final now = Timestamp.now();
    final normalizedProductName = normalizeSearchText(productName);
    final resolvedBrand = _trimOrNull(brand);
    final resolvedCategory = _trimOrNull(category);
    final resolvedCategoryFamily =
        categoryFamily ??
        inferCategoryFamilyForSearch(
          productName: productName,
          category: resolvedCategory,
          fuelType: fuelType,
          utilityType: utilityType,
        );
    final resolvedFuelType = _trimOrNull(fuelType);
    final resolvedUtilityType =
        _trimOrNull(utilityType) ??
        inferUtilityType(
          category: resolvedCategory,
          productName: productName,
          providerName: providerName,
        );
    final resolvedProviderName = _trimOrNull(providerName);
    final resolvedBillingCycle = resolvedCategoryFamily ==
            PriceCategoryFamily.utilities
        ? (_trimOrNull(billingCycle) ?? 'month')
        : _trimOrNull(billingCycle);
    final resolvedStoreName = _trimOrNull(storeName);
    final resolvedStoreType = _trimOrNull(storeType);
    final resolvedRegion = _trimOrNull(region);
    final normalizedUnit = normalizeUnit(
      resolvedCategoryFamily == PriceCategoryFamily.utilities
          ? (resolvedBillingCycle ?? quantityUnit)
          : quantityUnit,
    );
    final searchTokens = buildSearchTerms(
      productName: productName,
      brand: resolvedBrand,
      category: resolvedCategory,
      fuelType: resolvedFuelType,
      utilityType: resolvedUtilityType,
      providerName: resolvedProviderName,
      storeName: resolvedStoreName,
      region: resolvedRegion,
      categoryFamily: resolvedCategoryFamily,
    );
    final actorName = user.displayName?.trim().isNotEmpty == true
        ? user.displayName!.trim()
        : user.email?.split('@').first ?? 'HatiCart user';

    await _collection.add({
      'productName': productName.trim(),
      'normalizedProductName': normalizedProductName,
      'categoryFamily': resolvedCategoryFamily.name,
      'brand': resolvedBrand,
      'category': resolvedCategory,
      'fuelType': resolvedFuelType,
      'utilityType': resolvedUtilityType,
      'providerName': resolvedProviderName,
      'billingCycle': resolvedBillingCycle,
      'storeName': resolvedStoreName,
      'storeType': resolvedStoreType,
      'region': resolvedRegion,
      'sellUnit': normalizedUnit,
      'quantityValue': quantityValue,
      'quantityUnit': normalizedUnit,
      'priceLow': price,
      'priceHigh': price,
      'priceReference': price,
      'verificationStatus': 'community_unverified',
      'createdByUid': user.uid,
      'createdByName': actorName,
      'searchTokens': searchTokens,
      'notes': _trimOrNull(notes),
      'sourceName': 'HatiCart community entries',
      'sourceUrl': null,
      'createdAt': now,
      'updatedAt': now,
      'lastUpdated': Timestamp.fromDate(purchasedAt),
    });
  }

  PriceSourceRecord _mapDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final lastUpdated =
        _asDateTime(data['lastUpdated']) ??
        _asDateTime(data['updatedAt']) ??
        DateTime.now();
    return PriceSourceRecord(
      id: doc.id,
      sourceType: PriceSourceType.community,
      categoryFamily: data['categoryFamily'] == null
          ? inferCategoryFamilyForSearch(
              productName: data['productName'] as String?,
              category: data['category'] as String?,
              fuelType: data['fuelType'] as String?,
              utilityType: data['utilityType'] as String?,
            )
          : parsePriceCategoryFamily(data['categoryFamily'] as String),
      productName: data['productName'] as String? ?? 'Item',
      normalizedProductName:
          data['normalizedProductName'] as String? ??
          normalizeSearchText(data['productName'] as String? ?? 'item'),
      brand: data['brand'] as String?,
      category: data['category'] as String?,
      fuelType: data['fuelType'] as String?,
      utilityType: data['utilityType'] as String?,
      providerName: data['providerName'] as String?,
      billingCycle: data['billingCycle'] as String?,
      variantLabel: data['variantLabel'] as String?,
      storeName: data['storeName'] as String?,
      storeType: data['storeType'] as String?,
      region: data['region'] as String?,
      sellUnit: normalizeUnit(
        data['sellUnit'] as String? ?? data['quantityUnit'] as String?,
      ),
      quantityValue: (data['quantityValue'] as num?)?.toDouble() ?? 1,
      quantityUnit: normalizeUnit(data['quantityUnit'] as String?),
      priceLow: (data['priceLow'] as num?)?.toDouble() ?? 0,
      priceHigh: (data['priceHigh'] as num?)?.toDouble() ?? 0,
      priceReference: (data['priceReference'] as num?)?.toDouble(),
      sourceName: data['sourceName'] as String? ?? 'HatiCart community entries',
      sourceUrl: data['sourceUrl'] as String?,
      lastUpdated: lastUpdated,
      verificationStatus:
          data['verificationStatus'] as String? ?? 'community_unverified',
      createdBy:
          data['createdByName'] as String? ?? data['createdByUid'] as String?,
      aliases: List<String>.from(data['aliases'] as List<dynamic>? ?? const []),
    );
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

  String? _trimOrNull(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}
