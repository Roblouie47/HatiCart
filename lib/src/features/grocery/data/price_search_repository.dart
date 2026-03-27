import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:drift/drift.dart';
import 'package:flutter/services.dart';

import '../../../core/database/app_database.dart';
import '../../groups/data/cloud_household_repository.dart';
import '../../groups/data/expense_repository.dart';
import '../../groups/domain/group_models.dart';
import '../domain/grocery_models.dart';
import '../domain/price_search_models.dart';
import 'community_price_repository.dart';
import 'price_search_support.dart';
import 'shared_grocery_repository.dart';

abstract class PriceSourceProvider {
  Future<List<PriceSourceRecord>> load(PriceSearchRequest request);
}

class PriceSearchRepository {
  PriceSearchRepository({
    required AppDatabase database,
    required SharedGroceryRepository groceryRepository,
    required CommunityPriceRepository communityRepository,
    required ExpenseRepository localExpenseRepository,
    required CloudHouseholdRepository cloudHouseholdRepository,
  }) : _database = database,
       _communityRepository = communityRepository {
    _officialSource = _OfficialPriceSource();
    _manualSource = _ManualPriceSource(groceryRepository);
    _utilityHistorySource = _UtilityHistorySource(
      localExpenseRepository,
      cloudHouseholdRepository,
    );
    _communitySource = _CommunityPriceSource(communityRepository);
    _cachedSource = _CachedPriceSource(database);
  }

  final AppDatabase _database;
  final CommunityPriceRepository _communityRepository;

  late final _OfficialPriceSource _officialSource;
  late final _ManualPriceSource _manualSource;
  late final _UtilityHistorySource _utilityHistorySource;
  late final _CommunityPriceSource _communitySource;
  late final _CachedPriceSource _cachedSource;

  Future<PriceSearchResponse> search(PriceSearchRequest request) async {
    final queryTokens = tokenizeSearchText(request.query);
    final sourceTypes = request.sourceTypes;

    final sourceRecords = await Future.wait([
      if (sourceTypes.isEmpty || sourceTypes.contains(PriceSourceType.official))
        _officialSource.load(request)
      else
        Future.value(const <PriceSourceRecord>[]),
      if (sourceTypes.isEmpty || sourceTypes.contains(PriceSourceType.manual))
        _manualSource.load(request)
      else
        Future.value(const <PriceSourceRecord>[]),
      if (sourceTypes.isEmpty || sourceTypes.contains(PriceSourceType.manual))
        _utilityHistorySource.load(request)
      else
        Future.value(const <PriceSourceRecord>[]),
      if (sourceTypes.isEmpty ||
          sourceTypes.contains(PriceSourceType.community))
        _communitySource.load(request)
      else
        Future.value(const <PriceSourceRecord>[]),
    ]);

    final freshRecords = sourceRecords.expand((items) => items).toList();
    final matchedFreshRecords = freshRecords
        .where((record) => recordMatchesQuery(record, queryTokens))
        .toList();
    final freshResults = _buildResults(
      matchedFreshRecords,
      queryTokens: queryTokens,
      request: request,
    );

    if (freshResults.isNotEmpty) {
      await _cacheFreshResults(request.cacheKey, freshResults);
      return _buildResponse(
        request: request,
        allResults: freshResults,
        usedCacheFallback: false,
        communitySignInRequired:
            sourceTypes.isEmpty ||
            sourceTypes.contains(PriceSourceType.community),
      );
    }

    final cachedResults = await _cachedSource.loadCachedResults(
      request.cacheKey,
      request: request,
    );

    return _buildResponse(
      request: request,
      allResults: cachedResults,
      usedCacheFallback: cachedResults.isNotEmpty,
      communitySignInRequired:
          sourceTypes.isEmpty ||
          sourceTypes.contains(PriceSourceType.community),
      isFresh: false,
    );
  }

  Future<void> submitCommunityContribution({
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
  }) {
    return _communityRepository.submit(
      productName: productName,
      brand: brand,
      category: category,
      categoryFamily: categoryFamily,
      fuelType: fuelType,
      utilityType: utilityType,
      providerName: providerName,
      billingCycle: billingCycle,
      storeName: storeName,
      storeType: storeType,
      region: region,
      price: price,
      quantityValue: quantityValue,
      quantityUnit: quantityUnit,
      purchasedAt: purchasedAt,
      notes: notes,
    );
  }

  Future<void> _cacheFreshResults(
    String queryKey,
    List<PriceSearchResult> results,
  ) async {
    await (_database.delete(
      _database.priceSearchCaches,
    )..where((tbl) => tbl.queryKey.equals(queryKey))).go();

    for (final result in results) {
      await _database
          .into(_database.priceSearchCaches)
          .insert(
            PriceSearchCachesCompanion.insert(
              id: '$queryKey|${result.id}',
              queryKey: queryKey,
              payloadJson: jsonEncode(result.toJson()),
              cachedAt: DateTime.now(),
            ),
          );
    }
  }

  PriceSearchResponse _buildResponse({
    required PriceSearchRequest request,
    required List<PriceSearchResult> allResults,
    required bool usedCacheFallback,
    required bool communitySignInRequired,
    bool isFresh = true,
  }) {
    final availableFamilies = _sortedDistinctFamilies(
      allResults.map((result) => result.categoryFamily),
    );
    final availableCategories = _sortedDistinct(
      allResults.map((result) => result.category),
    );
    final availableBrands = _sortedDistinct(
      allResults.map((result) => result.brand),
    );
    final availableStores = _sortedDistinct(
      allResults.expand((result) => result.storeNames),
    );
    final availableRegions = _sortedDistinct(
      allResults.expand((result) => result.regions),
    );
    final availableUnits = _sortedDistinct(
      allResults.map((result) => result.displayUnit),
    );
    final availableUtilityTypes = _sortedDistinct(
      allResults.map((result) => result.utilityTypeLabel),
    );
    final hasOfficialMatches = allResults.any(
      (result) =>
          result.sourceType == PriceSourceType.official ||
          result.backingSourceType == PriceSourceType.official,
    );

    return PriceSearchResponse(
      request: request,
      results: allResults,
      availableFamilies: availableFamilies,
      availableCategories: availableCategories,
      availableBrands: availableBrands,
      availableStores: availableStores,
      availableRegions: availableRegions,
      availableUnits: availableUnits,
      availableUtilityTypes: availableUtilityTypes,
      usedCacheFallback: usedCacheFallback,
      hasOfficialMatches: hasOfficialMatches,
      hasFreshMatches: isFresh && allResults.isNotEmpty,
      coverageMessage: _coverageMessage(
        request: request,
        results: allResults,
        usedCacheFallback: usedCacheFallback,
        isFresh: isFresh,
        hasOfficialMatches: hasOfficialMatches,
      ),
      communitySignInRequired: communitySignInRequired,
    );
  }

  List<PriceSearchResult> _buildResults(
    List<PriceSourceRecord> matchedRecords, {
    required List<String> queryTokens,
    required PriceSearchRequest request,
  }) {
    if (matchedRecords.isEmpty) {
      return const [];
    }

    final grouped = groupBy(
      matchedRecords,
      (record) =>
          '${record.categoryFamily.name}|${record.sourceType.name}|${normalizeRecordKey(productName: record.productName, brand: record.brand, category: record.category, variantLabel: record.variantLabel, utilityType: record.utilityType, providerName: record.providerName, billingCycle: record.billingCycle, sellUnit: record.sellUnit, quantityValue: record.quantityValue, quantityUnit: record.quantityUnit)}',
    );

    final built = grouped.entries
        .map((entry) => _aggregateResult(entry.value, queryTokens: queryTokens))
        .whereType<PriceSearchResult>()
        .toList();

    final filtered = built.where((result) {
      if (request.categoryFamily != null &&
          result.categoryFamily != request.categoryFamily) {
        return false;
      }
      if (request.category?.trim().isNotEmpty == true &&
          result.category?.toLowerCase() !=
              request.category!.trim().toLowerCase()) {
        return false;
      }
      if (request.utilityType?.trim().isNotEmpty == true &&
          result.utilityTypeLabel.toLowerCase() !=
              request.utilityType!.trim().toLowerCase()) {
        return false;
      }
      if (request.brand?.trim().isNotEmpty == true &&
          result.brand?.toLowerCase() != request.brand!.trim().toLowerCase()) {
        return false;
      }
      if (request.store?.trim().isNotEmpty == true &&
          !result.storeNames.any(
            (store) =>
                store.toLowerCase() == request.store!.trim().toLowerCase(),
          ) &&
          (result.providerName?.toLowerCase() !=
              request.store!.trim().toLowerCase())) {
        return false;
      }
      if (request.region?.trim().isNotEmpty == true &&
          !result.regions.any(
            (region) =>
                region.toLowerCase() == request.region!.trim().toLowerCase(),
          )) {
        return false;
      }
      if (request.unitType?.trim().isNotEmpty == true &&
          result.displayUnit.toLowerCase() !=
              request.unitType!.trim().toLowerCase()) {
        return false;
      }
      return true;
    }).toList();

    filtered.sort((first, second) {
      final familyCompare = first.categoryFamily.index.compareTo(
        second.categoryFamily.index,
      );
      if (familyCompare != 0) {
        return familyCompare;
      }
      return _compareResults(first, second, request.sort);
    });
    return filtered;
  }

  PriceSearchResult? _aggregateResult(
    List<PriceSourceRecord> records, {
    required List<String> queryTokens,
  }) {
    if (records.isEmpty) {
      return null;
    }

    final sorted = [...records]
      ..sort((a, b) => b.lastUpdated.compareTo(a.lastUpdated));
    final latest = sorted.first;
    final representativePrices = records
        .map(
          (record) =>
              record.priceReference ??
              ((record.priceLow + record.priceHigh) / 2),
        )
        .toList();
    final averagePrice = representativePrices.average;

    String? normalizedUnit;
    double? normalizedLow;
    double? normalizedHigh;
    if (latest.categoryFamily != PriceCategoryFamily.utilities) {
      final normalizedSamples = records
          .map(
            (record) => (
              low: toNormalizedUnitPrice(
                price: record.priceLow,
                quantityValue: record.quantityValue,
                quantityUnit: record.quantityUnit,
              ),
              high: toNormalizedUnitPrice(
                price: record.priceHigh,
                quantityValue: record.quantityValue,
                quantityUnit: record.quantityUnit,
              ),
            ),
          )
          .where((sample) => sample.low != null && sample.high != null)
          .toList();
      if (normalizedSamples.isNotEmpty &&
          normalizedSamples.every(
            (sample) => sample.low!.unit == normalizedSamples.first.low!.unit,
          )) {
        normalizedUnit = normalizedSamples.first.low!.unit;
        normalizedLow = normalizedSamples
            .map((sample) => sample.low!.amount)
            .reduce((a, b) => a < b ? a : b);
        normalizedHigh = normalizedSamples
            .map((sample) => sample.high!.amount)
            .reduce((a, b) => a > b ? a : b);
      }
    }

    final rangeMin = records
        .map((record) => record.priceLow)
        .reduce((a, b) => a < b ? a : b);
    final rangeMax = records
        .map((record) => record.priceHigh)
        .reduce((a, b) => a > b ? a : b);
    final score = records
        .map((record) => matchScoreForRecord(record, queryTokens))
        .fold<int>(0, (best, score) => score > best ? score : best);

    return PriceSearchResult(
      id: '${latest.categoryFamily.name}|${latest.sourceType.name}|${normalizeRecordKey(productName: latest.productName, brand: latest.brand, category: latest.category, variantLabel: latest.variantLabel, utilityType: latest.utilityType, providerName: latest.providerName, billingCycle: latest.billingCycle, sellUnit: latest.sellUnit, quantityValue: latest.quantityValue, quantityUnit: latest.quantityUnit)}',
      sourceType: latest.sourceType,
      categoryFamily: latest.categoryFamily,
      backingSourceType: latest.backingSourceType,
      productName: latest.productName,
      normalizedProductName: latest.normalizedProductName,
      brand: latest.brand,
      category: latest.category,
      fuelType: latest.fuelType,
      utilityType: latest.utilityType,
      providerName: latest.providerName,
      billingCycle: latest.billingCycle,
      variantLabel: latest.variantLabel,
      displayUnit: latest.sellUnit,
      quantityValue: latest.quantityValue,
      quantityUnit: latest.quantityUnit,
      rangeMin: _round(rangeMin),
      rangeMax: _round(rangeMax),
      latestPrice: _round(latest.priceReference ?? latest.priceHigh),
      averagePrice: _round(averagePrice),
      normalizedUnit: normalizedUnit,
      normalizedRangeMin: normalizedLow == null ? null : _round(normalizedLow),
      normalizedRangeMax: normalizedHigh == null
          ? null
          : _round(normalizedHigh),
      storeNames: _sortedDistinct(records.map((record) => record.storeName)),
      storeTypes: _sortedDistinct(records.map((record) => record.storeType)),
      regions: _sortedDistinct(records.map((record) => record.region)),
      lastUpdated: latest.lastUpdated,
      sourceName: latest.sourceName,
      sourceUrl: latest.sourceUrl,
      verificationStatus: latest.verificationStatus,
      observationCount: records.length,
      householdName: latest.householdName,
      matchScore: score,
    );
  }

  int _compareResults(
    PriceSearchResult first,
    PriceSearchResult second,
    PriceSortOption sort,
  ) {
    switch (sort) {
      case PriceSortOption.lowestPrice:
        return first.rangeMin.compareTo(second.rangeMin);
      case PriceSortOption.highestPrice:
        return second.rangeMax.compareTo(first.rangeMax);
      case PriceSortOption.latestUpdate:
        return second.lastUpdated.compareTo(first.lastUpdated);
      case PriceSortOption.sourcePriority:
        final sourceCompare = sourcePriority(
          first.sourceType,
        ).compareTo(sourcePriority(second.sourceType));
        if (sourceCompare != 0) {
          return sourceCompare;
        }
        return first.rangeMin.compareTo(second.rangeMin);
      case PriceSortOption.relevance:
        final scoreCompare = second.matchScore.compareTo(first.matchScore);
        if (scoreCompare != 0) {
          return scoreCompare;
        }
        final sourceCompare = sourcePriority(
          first.sourceType,
        ).compareTo(sourcePriority(second.sourceType));
        if (sourceCompare != 0) {
          return sourceCompare;
        }
        final updatedCompare = second.lastUpdated.compareTo(first.lastUpdated);
        if (updatedCompare != 0) {
          return updatedCompare;
        }
        return first.rangeMin.compareTo(second.rangeMin);
    }
  }

  String? _coverageMessage({
    required PriceSearchRequest request,
    required List<PriceSearchResult> results,
    required bool usedCacheFallback,
    required bool isFresh,
    required bool hasOfficialMatches,
  }) {
    final targetFamily =
        request.categoryFamily ??
        (results.isEmpty ? null : results.first.categoryFamily);
    final officialResults = results
        .where(
          (result) =>
              result.sourceType == PriceSourceType.official ||
              result.backingSourceType == PriceSourceType.official,
        )
        .toList();
    final latestOfficialDate = officialResults
        .map((result) => result.lastUpdated)
        .sorted((first, second) => second.compareTo(first))
        .firstOrNull;
    final hasFreshOfficialResults = officialResults.any(
      (result) => !result.isStale,
    );

    if (results.isEmpty) {
      if (targetFamily == PriceCategoryFamily.utilities) {
        return request.hasQuery
            ? 'No saved utility range yet. Utilities use household history and community ranges, not one official national feed.'
            : 'Search electricity, water, internet, rent, or gas bills.';
      }
      return request.hasQuery
          ? 'No official range or saved price found yet.'
          : 'Start with rice, eggs, chicken, detergent, gasoline, or electricity.';
    }

    if (targetFamily == PriceCategoryFamily.utilities && !hasOfficialMatches) {
      return usedCacheFallback
          ? 'Showing cached utility ranges from an earlier lookup.'
          : 'Utilities use household history and community ranges. No official national bill feed is connected.';
    }
    if (officialResults.isNotEmpty &&
        !hasFreshOfficialResults &&
        latestOfficialDate != null) {
      final latestDateLabel = latestOfficialDate
          .toIso8601String()
          .split('T')
          .first;
      return 'Latest official public snapshot here is from $latestDateLabel. Use community or manual ranges for newer local prices.';
    }
    if (!hasOfficialMatches && isFresh) {
      return 'No official monitored range for this search yet. Showing community or manual data.';
    }
    if (usedCacheFallback) {
      return 'Showing cached results from an earlier lookup.';
    }
    if (hasOfficialMatches &&
        results.any(
          (result) => result.sourceType != PriceSourceType.official,
        )) {
      return 'Official monitored data is shown where available. Other cards use community or manual prices.';
    }
    return null;
  }

  List<String> _sortedDistinct(Iterable<String?> values) {
    final items =
        values
            .whereType<String>()
            .map((value) => value.trim())
            .where((value) => value.isNotEmpty)
            .toSet()
            .toList()
          ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return items;
  }

  List<PriceCategoryFamily> _sortedDistinctFamilies(
    Iterable<PriceCategoryFamily> values,
  ) {
    final items = values.toSet().toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    return items;
  }

  double _round(double value) => (value * 100).round() / 100;
}

class _OfficialPriceSource implements PriceSourceProvider {
  static const _assetPath = 'assets/ph_price_data/official_price_records.json';

  List<PriceSourceRecord>? _cache;

  @override
  Future<List<PriceSourceRecord>> load(PriceSearchRequest request) async {
    if (_cache != null) {
      return _cache!;
    }

    final raw = await rootBundle.loadString(_assetPath);
    final decoded = jsonDecode(raw) as List<dynamic>;
    _cache = decoded
        .map(
          (item) => _mapOfficialRecord(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
    return _cache!;
  }

  PriceSourceRecord _mapOfficialRecord(Map<String, dynamic> json) {
    final productName = json['productName'] as String;
    final category = json['category'] as String?;
    final fuelType = json['fuelType'] as String?;
    final utilityType = json['utilityType'] as String?;
    return PriceSourceRecord(
      id: json['id'] as String,
      sourceType: PriceSourceType.official,
      categoryFamily: inferCategoryFamilyForSearch(
        productName: productName,
        category: category,
        fuelType: fuelType,
        utilityType: utilityType,
      ),
      productName: productName,
      normalizedProductName: normalizeSearchText(productName),
      brand: json['brand'] as String?,
      category: category,
      fuelType: fuelType,
      utilityType: utilityType,
      providerName: json['providerName'] as String?,
      billingCycle: json['billingCycle'] as String?,
      variantLabel: json['variantLabel'] as String?,
      storeName: json['storeName'] as String?,
      storeType: json['storeType'] as String?,
      region: json['region'] as String?,
      sellUnit: normalizeUnit(json['sellUnit'] as String?),
      quantityValue: (json['quantityValue'] as num).toDouble(),
      quantityUnit: normalizeUnit(json['quantityUnit'] as String?),
      priceLow: (json['priceLow'] as num).toDouble(),
      priceHigh: (json['priceHigh'] as num).toDouble(),
      priceReference: (json['priceReference'] as num?)?.toDouble(),
      sourceName: json['sourceName'] as String,
      sourceUrl: json['sourceUrl'] as String?,
      lastUpdated: DateTime.parse(json['lastUpdated'] as String),
      verificationStatus:
          json['verificationStatus'] as String? ?? 'official_snapshot',
      aliases: List<String>.from(json['aliases'] as List<dynamic>? ?? const []),
    );
  }
}

class _ManualPriceSource implements PriceSourceProvider {
  const _ManualPriceSource(this._repository);

  final SharedGroceryRepository _repository;

  @override
  Future<List<PriceSourceRecord>> load(PriceSearchRequest request) async {
    final entries = await _repository.watchEntries().first;
    return entries.map(_mapEntry).toList();
  }

  PriceSourceRecord _mapEntry(GroceryEntryView entry) {
    final normalizedUnit = normalizeUnit(entry.unit);
    final fuelType = inferFuelType(entry.itemName, entry.category);
    return PriceSourceRecord(
      id: 'manual|${entry.id}',
      sourceType: PriceSourceType.manual,
      categoryFamily: inferCategoryFamilyForSearch(
        productName: entry.itemName,
        category: entry.category,
        fuelType: fuelType,
      ),
      productName: entry.itemName,
      normalizedProductName: normalizeSearchText(entry.itemName),
      brand: entry.brand,
      category: entry.category,
      fuelType: fuelType,
      storeName: entry.storeName,
      storeType: entry.householdName == null
          ? 'Saved price'
          : 'Household price',
      region: null,
      sellUnit: normalizedUnit.isEmpty ? 'pc' : normalizedUnit,
      quantityValue: entry.quantity,
      quantityUnit: normalizedUnit.isEmpty ? 'pc' : normalizedUnit,
      priceLow: entry.price,
      priceHigh: entry.price,
      priceReference: entry.unitPrice,
      sourceName: entry.householdName?.trim().isNotEmpty == true
          ? 'Shared household prices'
          : 'Your saved prices',
      lastUpdated: entry.purchasedAt,
      verificationStatus: 'manual',
      householdName: entry.householdName,
      aliases: [
        if (entry.householdName?.trim().isNotEmpty == true)
          entry.householdName!,
      ],
    );
  }
}

class _UtilityHistorySource implements PriceSourceProvider {
  const _UtilityHistorySource(this._localRepository, this._cloudRepository);

  final ExpenseRepository _localRepository;
  final CloudHouseholdRepository _cloudRepository;

  @override
  Future<List<PriceSourceRecord>> load(PriceSearchRequest request) async {
    final localExpenses = await _localRepository.watchAllExpenses().first;
    final cloudExpenses = await _cloudRepository.watchAllExpenses().first;
    return [
      ...localExpenses.map(_mapExpense).whereType<PriceSourceRecord>(),
      ...cloudExpenses.map(_mapExpense).whereType<PriceSourceRecord>(),
    ];
  }

  PriceSourceRecord? _mapExpense(GroupExpenseView expense) {
    final utilityType = inferUtilityType(
      category: expense.category,
      productName: expense.title,
    );
    if (utilityType == null) {
      return null;
    }
    final providerName = extractUtilityProvider(
      expense.title,
      utilityType: utilityType,
    );
    final utilityLabel = utilityTypeLabel(utilityType);
    final normalizedTitle = normalizeSearchText(expense.title);
    final normalizedLabel = normalizeSearchText(utilityLabel);
    final variantLabel = normalizedTitle == normalizedLabel
        ? null
        : expense.title.trim();

    return PriceSourceRecord(
      id: 'utility|${expense.id}',
      sourceType: PriceSourceType.manual,
      categoryFamily: PriceCategoryFamily.utilities,
      productName: utilityLabel,
      normalizedProductName: normalizeSearchText(
        '$utilityLabel ${providerName ?? ''}',
      ),
      category: utilityLabel,
      utilityType: utilityType,
      providerName: providerName,
      billingCycle: 'month',
      variantLabel: variantLabel,
      storeName: providerName,
      storeType: expense.isCloud ? 'Shared household' : 'Household history',
      region: null,
      sellUnit: 'month',
      quantityValue: 1,
      quantityUnit: 'month',
      priceLow: expense.totalAmount,
      priceHigh: expense.totalAmount,
      priceReference: expense.totalAmount,
      sourceName: expense.isCloud
          ? 'Shared household history'
          : 'Your household history',
      lastUpdated: expense.expenseDate,
      verificationStatus: 'household_history',
      aliases: [
        expense.title,
        expense.category,
        // ignore: use_null_aware_elements
        if (providerName != null) providerName,
        utilityType,
      ],
    );
  }
}

class _CommunityPriceSource implements PriceSourceProvider {
  const _CommunityPriceSource(this._repository);

  final CommunityPriceRepository _repository;

  @override
  Future<List<PriceSourceRecord>> load(PriceSearchRequest request) {
    return _repository.search(queryTokens: tokenizeSearchText(request.query));
  }
}

class _CachedPriceSource {
  const _CachedPriceSource(this._database);

  final AppDatabase _database;

  Future<List<PriceSearchResult>> loadCachedResults(
    String queryKey, {
    required PriceSearchRequest request,
  }) async {
    final rows =
        await (_database.select(_database.priceSearchCaches)
              ..where((tbl) => tbl.queryKey.equals(queryKey))
              ..orderBy([(tbl) => OrderingTerm.desc(tbl.cachedAt)]))
            .get();
    final results = rows.map((row) {
      final parsed = PriceSearchResult.fromJson(
        Map<String, dynamic>.from(jsonDecode(row.payloadJson) as Map),
      );
      return parsed.copyWith(
        sourceType: PriceSourceType.cached,
        backingSourceType: parsed.backingSourceType ?? parsed.sourceType,
      );
    }).toList();
    results.sort((a, b) => b.lastUpdated.compareTo(a.lastUpdated));
    return results;
  }
}
