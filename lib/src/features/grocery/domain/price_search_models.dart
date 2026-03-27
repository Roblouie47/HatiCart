enum PriceSourceType { official, community, manual, cached }

enum PriceCategoryFamily { grocery, householdEssentials, fuel, utilities }

extension PriceCategoryFamilyLabels on PriceCategoryFamily {
  String get label => switch (this) {
    PriceCategoryFamily.grocery => 'Grocery',
    PriceCategoryFamily.householdEssentials => 'Household Essentials',
    PriceCategoryFamily.fuel => 'Fuel',
    PriceCategoryFamily.utilities => 'Utilities',
  };
}

enum PriceSortOption {
  relevance,
  lowestPrice,
  highestPrice,
  latestUpdate,
  sourcePriority,
}

class PriceSearchRequest {
  const PriceSearchRequest({
    required this.query,
    this.sourceTypes = const {},
    this.categoryFamily,
    this.category,
    this.brand,
    this.store,
    this.region,
    this.unitType,
    this.utilityType,
    this.sort = PriceSortOption.relevance,
  });

  final String query;
  final Set<PriceSourceType> sourceTypes;
  final PriceCategoryFamily? categoryFamily;
  final String? category;
  final String? brand;
  final String? store;
  final String? region;
  final String? unitType;
  final String? utilityType;
  final PriceSortOption sort;

  bool get hasQuery => query.trim().isNotEmpty;

  String get normalizedQuery => query.trim().toLowerCase();

  PriceSearchRequest copyWith({
    String? query,
    Set<PriceSourceType>? sourceTypes,
    PriceCategoryFamily? categoryFamily,
    String? category,
    String? brand,
    String? store,
    String? region,
    String? unitType,
    String? utilityType,
    PriceSortOption? sort,
    bool clearCategoryFamily = false,
    bool clearCategory = false,
    bool clearBrand = false,
    bool clearStore = false,
    bool clearRegion = false,
    bool clearUnitType = false,
    bool clearUtilityType = false,
  }) {
    return PriceSearchRequest(
      query: query ?? this.query,
      sourceTypes: sourceTypes ?? this.sourceTypes,
      categoryFamily: clearCategoryFamily
          ? null
          : categoryFamily ?? this.categoryFamily,
      category: clearCategory ? null : category ?? this.category,
      brand: clearBrand ? null : brand ?? this.brand,
      store: clearStore ? null : store ?? this.store,
      region: clearRegion ? null : region ?? this.region,
      unitType: clearUnitType ? null : unitType ?? this.unitType,
      utilityType: clearUtilityType ? null : utilityType ?? this.utilityType,
      sort: sort ?? this.sort,
    );
  }

  String get cacheKey {
    final sourceKey = sourceTypes.map((value) => value.name).toList()..sort();
    return [
      normalizedQuery,
      categoryFamily?.name ?? '',
      category?.trim().toLowerCase() ?? '',
      brand?.trim().toLowerCase() ?? '',
      store?.trim().toLowerCase() ?? '',
      region?.trim().toLowerCase() ?? '',
      unitType?.trim().toLowerCase() ?? '',
      utilityType?.trim().toLowerCase() ?? '',
      sort.name,
      sourceKey.join(','),
    ].join('|');
  }

  @override
  int get hashCode => Object.hash(
    normalizedQuery,
    categoryFamily,
    category?.trim().toLowerCase(),
    brand?.trim().toLowerCase(),
    store?.trim().toLowerCase(),
    region?.trim().toLowerCase(),
    unitType?.trim().toLowerCase(),
    utilityType?.trim().toLowerCase(),
    sort,
    Object.hashAll(
      sourceTypes.toList()..sort((a, b) => a.name.compareTo(b.name)),
    ),
  );

  @override
  bool operator ==(Object other) {
    return other is PriceSearchRequest &&
        other.normalizedQuery == normalizedQuery &&
        other.categoryFamily == categoryFamily &&
        other.category?.trim().toLowerCase() ==
            category?.trim().toLowerCase() &&
        other.brand?.trim().toLowerCase() == brand?.trim().toLowerCase() &&
        other.store?.trim().toLowerCase() == store?.trim().toLowerCase() &&
        other.region?.trim().toLowerCase() == region?.trim().toLowerCase() &&
        other.unitType?.trim().toLowerCase() ==
            unitType?.trim().toLowerCase() &&
        other.utilityType?.trim().toLowerCase() ==
            utilityType?.trim().toLowerCase() &&
        other.sort == sort &&
        other.sourceTypes.length == sourceTypes.length &&
        other.sourceTypes.containsAll(sourceTypes);
  }
}

class PriceSearchSelection {
  const PriceSearchSelection({
    required this.productName,
    this.brand,
    this.category,
    this.categoryFamily,
    this.utilityType,
    this.providerName,
    this.storeName,
    required this.quantityValue,
    required this.quantityUnit,
    this.billingCycle,
    this.rangeHint,
    this.sourceLabel,
  });

  final String productName;
  final String? brand;
  final String? category;
  final PriceCategoryFamily? categoryFamily;
  final String? utilityType;
  final String? providerName;
  final String? storeName;
  final double quantityValue;
  final String quantityUnit;
  final String? billingCycle;
  final String? rangeHint;
  final String? sourceLabel;
}

class PriceSourceRecord {
  const PriceSourceRecord({
    required this.id,
    required this.sourceType,
    required this.categoryFamily,
    required this.productName,
    required this.normalizedProductName,
    this.brand,
    this.category,
    this.fuelType,
    this.utilityType,
    this.providerName,
    this.billingCycle,
    this.variantLabel,
    this.storeName,
    this.storeType,
    this.region,
    required this.sellUnit,
    required this.quantityValue,
    required this.quantityUnit,
    required this.priceLow,
    required this.priceHigh,
    this.priceReference,
    required this.sourceName,
    this.sourceUrl,
    required this.lastUpdated,
    required this.verificationStatus,
    this.createdBy,
    this.householdName,
    this.aliases = const [],
    this.isCacheFallback = false,
    this.backingSourceType,
  });

  final String id;
  final PriceSourceType sourceType;
  final PriceCategoryFamily categoryFamily;
  final String productName;
  final String normalizedProductName;
  final String? brand;
  final String? category;
  final String? fuelType;
  final String? utilityType;
  final String? providerName;
  final String? billingCycle;
  final String? variantLabel;
  final String? storeName;
  final String? storeType;
  final String? region;
  final String sellUnit;
  final double quantityValue;
  final String quantityUnit;
  final double priceLow;
  final double priceHigh;
  final double? priceReference;
  final String sourceName;
  final String? sourceUrl;
  final DateTime lastUpdated;
  final String verificationStatus;
  final String? createdBy;
  final String? householdName;
  final List<String> aliases;
  final bool isCacheFallback;
  final PriceSourceType? backingSourceType;

  String get productLabel {
    if (categoryFamily == PriceCategoryFamily.utilities) {
      return [
        productName.trim(),
        if (providerName?.trim().isNotEmpty == true) providerName!.trim(),
        if (variantLabel?.trim().isNotEmpty == true) variantLabel!.trim(),
      ].join(' | ');
    }
    final parts = <String>[
      if (brand?.trim().isNotEmpty == true) brand!.trim(),
      productName.trim(),
      if (variantLabel?.trim().isNotEmpty == true) variantLabel!.trim(),
    ];
    return parts.join(' | ');
  }

  String get sourceLabel => switch (sourceType) {
    PriceSourceType.official => 'Official',
    PriceSourceType.community => 'Community',
    PriceSourceType.manual => 'Manual',
    PriceSourceType.cached => 'Cached',
  };

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'sourceType': sourceType.name,
      'categoryFamily': categoryFamily.name,
      'productName': productName,
      'normalizedProductName': normalizedProductName,
      'brand': brand,
      'category': category,
      'fuelType': fuelType,
      'utilityType': utilityType,
      'providerName': providerName,
      'billingCycle': billingCycle,
      'variantLabel': variantLabel,
      'storeName': storeName,
      'storeType': storeType,
      'region': region,
      'sellUnit': sellUnit,
      'quantityValue': quantityValue,
      'quantityUnit': quantityUnit,
      'priceLow': priceLow,
      'priceHigh': priceHigh,
      'priceReference': priceReference,
      'sourceName': sourceName,
      'sourceUrl': sourceUrl,
      'lastUpdated': lastUpdated.toIso8601String(),
      'verificationStatus': verificationStatus,
      'createdBy': createdBy,
      'householdName': householdName,
      'aliases': aliases,
      'isCacheFallback': isCacheFallback,
      'backingSourceType': backingSourceType?.name,
    };
  }

  factory PriceSourceRecord.fromJson(Map<String, dynamic> json) {
    final parsedSourceType = _parseSourceType(
      json['sourceType'] as String? ?? 'manual',
    );
    final parsedBackingType = json['backingSourceType'] == null
        ? null
        : _parseSourceType(json['backingSourceType'] as String);
    final parsedFamily = json['categoryFamily'] == null
        ? inferPriceCategoryFamily(
            category: json['category'] as String?,
            fuelType: json['fuelType'] as String?,
            utilityType: json['utilityType'] as String?,
            productName: json['productName'] as String?,
          )
        : parsePriceCategoryFamily(json['categoryFamily'] as String);
    return PriceSourceRecord(
      id: json['id'] as String,
      sourceType: parsedSourceType,
      categoryFamily: parsedFamily,
      productName: json['productName'] as String,
      normalizedProductName: json['normalizedProductName'] as String,
      brand: json['brand'] as String?,
      category: json['category'] as String?,
      fuelType: json['fuelType'] as String?,
      utilityType: json['utilityType'] as String?,
      providerName: json['providerName'] as String?,
      billingCycle: json['billingCycle'] as String?,
      variantLabel: json['variantLabel'] as String?,
      storeName: json['storeName'] as String?,
      storeType: json['storeType'] as String?,
      region: json['region'] as String?,
      sellUnit: json['sellUnit'] as String,
      quantityValue: (json['quantityValue'] as num).toDouble(),
      quantityUnit: json['quantityUnit'] as String,
      priceLow: (json['priceLow'] as num).toDouble(),
      priceHigh: (json['priceHigh'] as num).toDouble(),
      priceReference: (json['priceReference'] as num?)?.toDouble(),
      sourceName: json['sourceName'] as String,
      sourceUrl: json['sourceUrl'] as String?,
      lastUpdated: DateTime.parse(json['lastUpdated'] as String),
      verificationStatus: json['verificationStatus'] as String? ?? 'manual',
      createdBy: json['createdBy'] as String?,
      householdName: json['householdName'] as String?,
      aliases: List<String>.from(json['aliases'] as List<dynamic>? ?? const []),
      isCacheFallback: json['isCacheFallback'] == true,
      backingSourceType: parsedBackingType,
    );
  }
}

class PriceSearchResult {
  const PriceSearchResult({
    required this.id,
    required this.sourceType,
    required this.categoryFamily,
    this.backingSourceType,
    required this.productName,
    required this.normalizedProductName,
    this.brand,
    this.category,
    this.fuelType,
    this.utilityType,
    this.providerName,
    this.billingCycle,
    this.variantLabel,
    required this.displayUnit,
    required this.quantityValue,
    required this.quantityUnit,
    required this.rangeMin,
    required this.rangeMax,
    required this.latestPrice,
    required this.averagePrice,
    this.normalizedUnit,
    this.normalizedRangeMin,
    this.normalizedRangeMax,
    required this.storeNames,
    required this.storeTypes,
    required this.regions,
    required this.lastUpdated,
    required this.sourceName,
    this.sourceUrl,
    required this.verificationStatus,
    required this.observationCount,
    this.householdName,
    this.matchScore = 0,
  });

  final String id;
  final PriceSourceType sourceType;
  final PriceCategoryFamily categoryFamily;
  final PriceSourceType? backingSourceType;
  final String productName;
  final String normalizedProductName;
  final String? brand;
  final String? category;
  final String? fuelType;
  final String? utilityType;
  final String? providerName;
  final String? billingCycle;
  final String? variantLabel;
  final String displayUnit;
  final double quantityValue;
  final String quantityUnit;
  final double rangeMin;
  final double rangeMax;
  final double latestPrice;
  final double averagePrice;
  final String? normalizedUnit;
  final double? normalizedRangeMin;
  final double? normalizedRangeMax;
  final List<String> storeNames;
  final List<String> storeTypes;
  final List<String> regions;
  final DateTime lastUpdated;
  final String sourceName;
  final String? sourceUrl;
  final String verificationStatus;
  final int observationCount;
  final String? householdName;
  final int matchScore;

  String get sourceLabel => switch (sourceType) {
    PriceSourceType.official => 'Official',
    PriceSourceType.community => 'Community',
    PriceSourceType.manual => 'Manual',
    PriceSourceType.cached => 'Cached',
  };

  String get backingSourceLabel => switch (backingSourceType ?? sourceType) {
    PriceSourceType.official => 'Official',
    PriceSourceType.community => 'Community',
    PriceSourceType.manual => 'Manual',
    PriceSourceType.cached => 'Cached',
  };
  String get utilityTypeLabel => switch ((utilityType ?? '').trim().toLowerCase()) {
    'electricity' => 'Electricity',
    'water' => 'Water',
    'internet' => 'Internet',
    'gas' => 'Gas',
    'rent' => 'Rent',
    'utilities' => 'Utilities',
    _ => '',
  };

  bool get isExactPrice => (rangeMax - rangeMin).abs() < 0.009;
  bool get isUtility => categoryFamily == PriceCategoryFamily.utilities;
  bool get isFuel => categoryFamily == PriceCategoryFamily.fuel;
  bool get isProduct =>
      categoryFamily == PriceCategoryFamily.grocery ||
      categoryFamily == PriceCategoryFamily.householdEssentials;

  bool get isStale {
    final age = DateTime.now().difference(lastUpdated);
    if (isUtility) {
      return age.inDays > 120;
    }
    switch (sourceType) {
      case PriceSourceType.official:
        return fuelType != null ? age.inDays > 14 : age.inDays > 45;
      case PriceSourceType.community:
      case PriceSourceType.manual:
        return age.inDays > 60;
      case PriceSourceType.cached:
        return age.inDays > 90;
    }
  }

  String get title {
    if (isUtility) {
      return [
        productName.trim(),
        if (providerName?.trim().isNotEmpty == true) providerName!.trim(),
        if (variantLabel?.trim().isNotEmpty == true) variantLabel!.trim(),
      ].join(' | ');
    }
    final parts = <String>[
      if (brand?.trim().isNotEmpty == true) brand!.trim(),
      productName.trim(),
      if (variantLabel?.trim().isNotEmpty == true) variantLabel!.trim(),
    ];
    return parts.join(' | ');
  }

  PriceSearchSelection toSelection() {
    return PriceSearchSelection(
      productName: productName,
      brand: brand,
      category: category,
      categoryFamily: categoryFamily,
      utilityType: utilityType,
      providerName: providerName,
      storeName:
          sourceType == PriceSourceType.manual ||
              sourceType == PriceSourceType.community
          ? (storeNames.length == 1 ? storeNames.first : null)
          : null,
      quantityValue: quantityValue,
      quantityUnit: quantityUnit,
      billingCycle: billingCycle,
      rangeHint: isExactPrice
          ? 'Known ${sourceLabel.toLowerCase()} price'
          : 'Known ${sourceLabel.toLowerCase()} range',
      sourceLabel: sourceLabel,
    );
  }

  PriceSearchResult copyWith({
    PriceSourceType? sourceType,
    PriceSourceType? backingSourceType,
    int? matchScore,
  }) {
    return PriceSearchResult(
      id: id,
      sourceType: sourceType ?? this.sourceType,
      categoryFamily: categoryFamily,
      backingSourceType: backingSourceType ?? this.backingSourceType,
      productName: productName,
      normalizedProductName: normalizedProductName,
      brand: brand,
      category: category,
      fuelType: fuelType,
      utilityType: utilityType,
      providerName: providerName,
      billingCycle: billingCycle,
      variantLabel: variantLabel,
      displayUnit: displayUnit,
      quantityValue: quantityValue,
      quantityUnit: quantityUnit,
      rangeMin: rangeMin,
      rangeMax: rangeMax,
      latestPrice: latestPrice,
      averagePrice: averagePrice,
      normalizedUnit: normalizedUnit,
      normalizedRangeMin: normalizedRangeMin,
      normalizedRangeMax: normalizedRangeMax,
      storeNames: storeNames,
      storeTypes: storeTypes,
      regions: regions,
      lastUpdated: lastUpdated,
      sourceName: sourceName,
      sourceUrl: sourceUrl,
      verificationStatus: verificationStatus,
      observationCount: observationCount,
      householdName: householdName,
      matchScore: matchScore ?? this.matchScore,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'sourceType': sourceType.name,
      'categoryFamily': categoryFamily.name,
      'backingSourceType': backingSourceType?.name,
      'productName': productName,
      'normalizedProductName': normalizedProductName,
      'brand': brand,
      'category': category,
      'fuelType': fuelType,
      'utilityType': utilityType,
      'providerName': providerName,
      'billingCycle': billingCycle,
      'variantLabel': variantLabel,
      'displayUnit': displayUnit,
      'quantityValue': quantityValue,
      'quantityUnit': quantityUnit,
      'rangeMin': rangeMin,
      'rangeMax': rangeMax,
      'latestPrice': latestPrice,
      'averagePrice': averagePrice,
      'normalizedUnit': normalizedUnit,
      'normalizedRangeMin': normalizedRangeMin,
      'normalizedRangeMax': normalizedRangeMax,
      'storeNames': storeNames,
      'storeTypes': storeTypes,
      'regions': regions,
      'lastUpdated': lastUpdated.toIso8601String(),
      'sourceName': sourceName,
      'sourceUrl': sourceUrl,
      'verificationStatus': verificationStatus,
      'observationCount': observationCount,
      'householdName': householdName,
      'matchScore': matchScore,
    };
  }

  factory PriceSearchResult.fromJson(Map<String, dynamic> json) {
    final parsedFamily = json['categoryFamily'] == null
        ? inferPriceCategoryFamily(
            category: json['category'] as String?,
            fuelType: json['fuelType'] as String?,
            utilityType: json['utilityType'] as String?,
            productName: json['productName'] as String?,
          )
        : parsePriceCategoryFamily(json['categoryFamily'] as String);
    return PriceSearchResult(
      id: json['id'] as String,
      sourceType: _parseSourceType(json['sourceType'] as String? ?? 'manual'),
      categoryFamily: parsedFamily,
      backingSourceType: json['backingSourceType'] == null
          ? null
          : _parseSourceType(json['backingSourceType'] as String),
      productName: json['productName'] as String,
      normalizedProductName: json['normalizedProductName'] as String,
      brand: json['brand'] as String?,
      category: json['category'] as String?,
      fuelType: json['fuelType'] as String?,
      utilityType: json['utilityType'] as String?,
      providerName: json['providerName'] as String?,
      billingCycle: json['billingCycle'] as String?,
      variantLabel: json['variantLabel'] as String?,
      displayUnit: json['displayUnit'] as String,
      quantityValue: (json['quantityValue'] as num).toDouble(),
      quantityUnit: json['quantityUnit'] as String,
      rangeMin: (json['rangeMin'] as num).toDouble(),
      rangeMax: (json['rangeMax'] as num).toDouble(),
      latestPrice: (json['latestPrice'] as num).toDouble(),
      averagePrice: (json['averagePrice'] as num).toDouble(),
      normalizedUnit: json['normalizedUnit'] as String?,
      normalizedRangeMin: (json['normalizedRangeMin'] as num?)?.toDouble(),
      normalizedRangeMax: (json['normalizedRangeMax'] as num?)?.toDouble(),
      storeNames: List<String>.from(
        json['storeNames'] as List<dynamic>? ?? const [],
      ),
      storeTypes: List<String>.from(
        json['storeTypes'] as List<dynamic>? ?? const [],
      ),
      regions: List<String>.from(json['regions'] as List<dynamic>? ?? const []),
      lastUpdated: DateTime.parse(json['lastUpdated'] as String),
      sourceName: json['sourceName'] as String,
      sourceUrl: json['sourceUrl'] as String?,
      verificationStatus: json['verificationStatus'] as String? ?? 'manual',
      observationCount: (json['observationCount'] as num?)?.toInt() ?? 1,
      householdName: json['householdName'] as String?,
      matchScore: (json['matchScore'] as num?)?.toInt() ?? 0,
    );
  }
}

class PriceSearchResponse {
  const PriceSearchResponse({
    required this.request,
    required this.results,
    required this.availableFamilies,
    required this.availableCategories,
    required this.availableBrands,
    required this.availableStores,
    required this.availableRegions,
    required this.availableUnits,
    required this.availableUtilityTypes,
    this.usedCacheFallback = false,
    this.hasOfficialMatches = false,
    this.hasFreshMatches = false,
    this.coverageMessage,
    this.communitySignInRequired = false,
  });

  final PriceSearchRequest request;
  final List<PriceSearchResult> results;
  final List<PriceCategoryFamily> availableFamilies;
  final List<String> availableCategories;
  final List<String> availableBrands;
  final List<String> availableStores;
  final List<String> availableRegions;
  final List<String> availableUnits;
  final List<String> availableUtilityTypes;
  final bool usedCacheFallback;
  final bool hasOfficialMatches;
  final bool hasFreshMatches;
  final String? coverageMessage;
  final bool communitySignInRequired;

  bool get isEmpty => results.isEmpty;

  List<PriceSearchResult> bySource(PriceSourceType sourceType) {
    return results.where((result) => result.sourceType == sourceType).toList();
  }

  List<PriceSearchResult> byFamily(PriceCategoryFamily family) {
    return results
        .where((result) => result.categoryFamily == family)
        .toList();
  }
}

PriceSourceType parsePriceSourceType(String value) {
  return _parseSourceType(value);
}

PriceCategoryFamily parsePriceCategoryFamily(String value) {
  return PriceCategoryFamily.values.firstWhere(
    (item) => item.name == value,
    orElse: () => PriceCategoryFamily.grocery,
  );
}

PriceCategoryFamily inferPriceCategoryFamily({
  String? category,
  String? fuelType,
  String? utilityType,
  String? productName,
}) {
  if ((fuelType ?? '').trim().isNotEmpty) {
    return PriceCategoryFamily.fuel;
  }
  if ((utilityType ?? '').trim().isNotEmpty) {
    return PriceCategoryFamily.utilities;
  }

  final haystack = [
    category,
    productName,
  ].whereType<String>().join(' ').toLowerCase();
  if (_containsAny(haystack, {
    'electric',
    'electricity',
    'power',
    'water',
    'internet',
    'wifi',
    'fiber',
    'broadband',
    'rent',
    'lpg',
    'utility',
    'bill',
  })) {
    return PriceCategoryFamily.utilities;
  }
  if (_containsAny(haystack, {
    'fuel',
    'gasoline',
    'diesel',
    'kerosene',
  })) {
    return PriceCategoryFamily.fuel;
  }
  if (_containsAny(haystack, {
    'toiletries',
    'household',
    'cleaning',
    'cleaner',
    'detergent',
    'dishwashing',
    'soap',
    'shampoo',
    'tissue',
    'toothpaste',
    'bleach',
    'trash bag',
    'trash bags',
    'personal care',
  })) {
    return PriceCategoryFamily.householdEssentials;
  }
  return PriceCategoryFamily.grocery;
}

bool _containsAny(String haystack, Set<String> needles) {
  for (final needle in needles) {
    if (haystack.contains(needle)) {
      return true;
    }
  }
  return false;
}

PriceSourceType _parseSourceType(String value) {
  return PriceSourceType.values.firstWhere(
    (item) => item.name == value,
    orElse: () => PriceSourceType.manual,
  );
}
