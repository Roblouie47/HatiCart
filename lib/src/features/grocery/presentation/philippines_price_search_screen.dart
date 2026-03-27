import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/formatters/app_formatters.dart';
import '../../../core/widgets/app_page_layout.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../auth/application/auth_providers.dart';
import '../../groups/application/group_providers.dart';
import '../../groups/domain/group_models.dart';
import '../application/grocery_providers.dart';
import '../data/price_search_support.dart';
import '../domain/price_search_models.dart';

class PhilippinesPriceSearchScreen extends ConsumerStatefulWidget {
  const PhilippinesPriceSearchScreen({
    super.key,
    this.initialQuery = '',
    this.selectionMode = false,
  });

  final String initialQuery;
  final bool selectionMode;

  @override
  ConsumerState<PhilippinesPriceSearchScreen> createState() =>
      _PhilippinesPriceSearchScreenState();
}

class _PhilippinesPriceSearchScreenState
    extends ConsumerState<PhilippinesPriceSearchScreen> {
  late final TextEditingController _searchController;
  Timer? _debounce;

  String _query = '';
  Set<PriceSourceType> _sourceTypes = {};
  PriceCategoryFamily? _categoryFamily;
  String? _category;
  String? _brand;
  String? _store;
  String? _region;
  String? _unitType;
  String? _utilityType;
  PriceSortOption _sort = PriceSortOption.relevance;

  @override
  void initState() {
    super.initState();
    _query = widget.initialQuery.trim();
    _searchController = TextEditingController(text: _query);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final request = _buildRequest();
    final response = ref.watch(philippinePriceSearchProvider(request));
    final authSession = ref.watch(authSessionProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.selectionMode ? 'Pick a price range' : 'PH price ranges',
        ),
        actions: [
          PopupMenuButton<PriceSortOption>(
            tooltip: 'Sort',
            onSelected: (value) => setState(() => _sort = value),
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: PriceSortOption.relevance,
                child: Text('Sort: Relevance'),
              ),
              PopupMenuItem(
                value: PriceSortOption.lowestPrice,
                child: Text('Sort: Lowest price'),
              ),
              PopupMenuItem(
                value: PriceSortOption.highestPrice,
                child: Text('Sort: Highest price'),
              ),
              PopupMenuItem(
                value: PriceSortOption.latestUpdate,
                child: Text('Sort: Latest update'),
              ),
              PopupMenuItem(
                value: PriceSortOption.sourcePriority,
                child: Text('Sort: Source priority'),
              ),
            ],
          ),
          IconButton(
            tooltip: 'Filters',
            onPressed: () => _showFilterSheet(context, response.asData?.value),
            icon: Icon(
              _hasAdvancedFilters
                  ? Icons.filter_alt
                  : Icons.filter_alt_outlined,
            ),
          ),
        ],
      ),
      body: AppPageLayout(
        topSafeArea: false,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        header: GradientHeader(
          title: 'PH products, fuel, and bills',
          subtitle: widget.selectionMode
              ? 'Pick a saved range for the next step.'
              : 'Official monitored prices where available, plus community and household ranges.',
        ),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  TextField(
                    controller: _searchController,
                    onChanged: _onQueryChanged,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText:
                          'Search rice, detergent, diesel, electricity bill...',
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _query = '');
                              },
                              icon: const Icon(Icons.close),
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _FamilyChip(
                          label: 'All',
                          selected: _categoryFamily == null,
                          onTap: () => setState(() => _categoryFamily = null),
                        ),
                        for (final family in PriceCategoryFamily.values)
                          Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: _FamilyChip(
                              label: family.label,
                              selected: _categoryFamily == family,
                              onTap: () => setState(() {
                                _categoryFamily =
                                    _categoryFamily == family ? null : family;
                                if (_categoryFamily !=
                                    PriceCategoryFamily.utilities) {
                                  _utilityType = null;
                                }
                              }),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final source in PriceSourceType.values)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              label: Text(_sourceLabel(source)),
                              selected: _sourceTypes.contains(source),
                              onSelected: (selected) => setState(() {
                                if (selected) {
                                  _sourceTypes = {..._sourceTypes, source};
                                } else {
                                  _sourceTypes = _sourceTypes
                                      .where((item) => item != source)
                                      .toSet();
                                }
                              }),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (_query.isEmpty && !_hasAdvancedFilters)
            _QuickSearchChips(
              onSelected: (value) {
                _searchController.text = value;
                setState(() => _query = value);
              },
            )
          else
            AsyncValueView(
              value: response,
              data: (searchResponse) => _SearchResultsView(
                response: searchResponse,
                authMessage: authSession.asData?.value.message,
                canUseCommunity:
                    authSession.asData?.value.isAuthenticated == true,
                selectionMode: widget.selectionMode,
                onPick: (result) =>
                    Navigator.of(context).pop(result.toSelection()),
                onAddManualFromQuery: (query) => _openAddPrice(
                  context,
                  itemName: query,
                  shareCommunity: false,
                ),
                onAddManualFromResult: (result) => _openAddPrice(
                  context,
                  itemName: result.productName,
                  brand: result.brand,
                  category: result.category,
                  unit: result.displayUnit,
                  shareCommunity: false,
                ),
                onAddCommunityFromQuery: (query) => _openAddPrice(
                  context,
                  itemName: query,
                  shareCommunity: true,
                ),
                onAddUtilityBill: _openUtilityBillFlow,
                onAddUtilityReminder: _openUtilityReminderFlow,
                onAddUtilityCommunity: _openUtilityCommunityFlow,
              ),
            ),
        ],
      ),
    );
  }

  PriceSearchRequest _buildRequest() {
    return PriceSearchRequest(
      query: _query,
      sourceTypes: _sourceTypes,
      categoryFamily: _categoryFamily,
      category: _category,
      brand: _brand,
      store: _store,
      region: _region,
      unitType: _unitType,
      utilityType: _utilityType,
      sort: _sort,
    );
  }

  bool get _hasAdvancedFilters =>
      _categoryFamily != null ||
      _category != null ||
      _brand != null ||
      _store != null ||
      _region != null ||
      _unitType != null ||
      _utilityType != null;

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 220), () {
      if (!mounted) {
        return;
      }
      setState(() => _query = value.trim());
    });
  }

  Future<void> _showFilterSheet(
    BuildContext context,
    PriceSearchResponse? response,
  ) async {
    final result = await showModalBottomSheet<_FilterSheetResult>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) {
        return _FilterSheet(
          selectedFamily: _categoryFamily,
          selectedCategory: _category,
          selectedBrand: _brand,
          selectedStore: _store,
          selectedRegion: _region,
          selectedUnitType: _unitType,
          selectedUtilityType: _utilityType,
          availableFamilies:
              response?.availableFamilies ?? PriceCategoryFamily.values,
          availableCategories:
              response?.availableCategories ??
              AppConstants.philippinePriceCategories,
          availableBrands: response?.availableBrands ?? const [],
          availableStores: response?.availableStores ?? const [],
          availableRegions: response?.availableRegions ?? const [],
          availableUnits: response?.availableUnits ?? const [],
          availableUtilityTypes:
              response?.availableUtilityTypes ??
              AppConstants.philippineUtilityTypes,
        );
      },
    );
    if (result == null) {
      return;
    }
    setState(() {
      _categoryFamily = result.family;
      _category = result.category;
      _brand = result.brand;
      _store = result.store;
      _region = result.region;
      _unitType = result.unitType;
      _utilityType = result.utilityType;
    });
  }

  void _openAddPrice(
    BuildContext context, {
    required String itemName,
    String? brand,
    String? category,
    String? unit,
    bool shareCommunity = false,
  }) {
    final params = <String, String>{
      'item': itemName,
      if ((brand ?? '').trim().isNotEmpty) 'brand': brand!.trim(),
      if ((category ?? '').trim().isNotEmpty) 'category': category!.trim(),
      if ((unit ?? '').trim().isNotEmpty) 'unit': unit!.trim(),
      if (shareCommunity) 'community': '1',
    };
    final uri = Uri(path: '/grocery/entry/new', queryParameters: params);
    context.push(uri.toString());
  }

  Future<void> _openUtilityBillFlow(PriceSearchResult result) async {
    final groupId = await _pickGroupForUtility();
    if (!mounted || groupId == null) {
      return;
    }
    final params = <String, String>{
      'title': _utilityExpenseTitle(result),
      'category': _expenseCategoryForUtilityType(result.utilityType),
      if (result.latestPrice > 0)
        'amount': result.latestPrice.toStringAsFixed(2),
    };
    final uri = Uri(
      path: '/groups/$groupId/expense/new',
      queryParameters: params,
    );
    context.push(uri.toString());
  }

  Future<void> _openUtilityReminderFlow(PriceSearchResult result) async {
    final groupId = await _pickGroupForUtility();
    if (!mounted || groupId == null) {
      return;
    }
    final params = <String, String>{
      'kind': 'recurring_bill',
      'recurrence': 'monthly',
      'title': _utilityExpenseTitle(result),
      'category': _expenseCategoryForUtilityType(result.utilityType),
      if (result.latestPrice > 0)
        'amount': result.latestPrice.toStringAsFixed(2),
    };
    final uri = Uri(
      path: '/groups/$groupId/reminders/new',
      queryParameters: params,
    );
    context.push(uri.toString());
  }

  Future<void> _openUtilityCommunityFlow(PriceSearchResult? result) async {
    final session = ref.read(authSessionProvider).asData?.value;
    if (session?.isAuthenticated != true) {
      if (mounted) {
        context.push('/auth?next=/grocery/ph-search');
      }
      return;
    }

    final saved = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _UtilityContributionSheet(
        initialUtilityType: result?.utilityTypeLabel.isNotEmpty == true
            ? result!.utilityTypeLabel
            : _guessUtilityTypeLabel(_query),
        initialProviderName: result?.providerName,
        initialAmount: result?.latestPrice,
        initialRegion:
            result != null && result.regions.isNotEmpty
            ? result.regions.first
            : null,
        onSubmit: (draft) async {
          await ref
              .read(priceSearchRepositoryProvider)
              .submitCommunityContribution(
                productName: draft.utilityType,
                category: draft.utilityType,
                categoryFamily: PriceCategoryFamily.utilities,
                utilityType: draft.utilityType.toLowerCase(),
                providerName: draft.providerName,
                billingCycle: draft.billingCycle.toLowerCase(),
                storeName: draft.providerName,
                storeType: draft.providerName.trim().isEmpty
                    ? 'Utility service'
                    : 'Service provider',
                region: draft.region.trim().isEmpty ? null : draft.region,
                price: draft.amount,
                quantityValue: 1,
                quantityUnit: draft.billingCycle.toLowerCase(),
                purchasedAt: draft.observedAt,
                notes: draft.notes.trim().isEmpty ? null : draft.notes,
              );
        },
      ),
    );
    if (saved == true && mounted) {
      ref.invalidate(philippinePriceSearchProvider(_buildRequest()));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Community utility range saved.')),
      );
    }
  }

  Future<String?> _pickGroupForUtility() async {
    final groups =
        ref.read(groupSummariesProvider).asData?.value ??
        const <GroupSummary>[];
    if (groups.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Create a group first to save a household bill.'),
          ),
        );
      }
      return null;
    }
    if (groups.length == 1) {
      return groups.first.id;
    }

    return showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => _GroupPickerSheet(groups: groups),
    );
  }

  String _utilityExpenseTitle(PriceSearchResult result) {
    final utilityLabel = result.utilityTypeLabel.isNotEmpty
        ? result.utilityTypeLabel
        : result.productName;
    if (utilityLabel.toLowerCase() == 'rent') {
      return 'Rent';
    }
    if (result.providerName?.trim().isNotEmpty == true) {
      return '${result.providerName} $utilityLabel bill';
    }
    return '$utilityLabel bill';
  }

  String _guessUtilityTypeLabel(String query) {
    final guessed = inferUtilityType(productName: query);
    return utilityTypeLabel(guessed);
  }

  String _expenseCategoryForUtilityType(String? utilityType) {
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

  String _sourceLabel(PriceSourceType sourceType) {
    switch (sourceType) {
      case PriceSourceType.official:
        return 'Official';
      case PriceSourceType.community:
        return 'Community';
      case PriceSourceType.manual:
        return 'Manual';
      case PriceSourceType.cached:
        return 'Cached';
    }
  }
}

class _QuickSearchChips extends StatelessWidget {
  const _QuickSearchChips({required this.onSelected});

  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Try a search',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in AppConstants.philippinePriceQuickSearches)
                  ActionChip(
                    label: Text(item),
                    onPressed: () => onSelected(item),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchResultsView extends StatelessWidget {
  const _SearchResultsView({
    required this.response,
    required this.selectionMode,
    required this.onPick,
    required this.onAddManualFromQuery,
    required this.onAddManualFromResult,
    required this.onAddCommunityFromQuery,
    required this.onAddUtilityBill,
    required this.onAddUtilityReminder,
    required this.onAddUtilityCommunity,
    this.canUseCommunity = false,
    this.authMessage,
  });

  final PriceSearchResponse response;
  final bool selectionMode;
  final bool canUseCommunity;
  final String? authMessage;
  final ValueChanged<PriceSearchResult> onPick;
  final ValueChanged<String> onAddManualFromQuery;
  final ValueChanged<PriceSearchResult> onAddManualFromResult;
  final ValueChanged<String> onAddCommunityFromQuery;
  final ValueChanged<PriceSearchResult> onAddUtilityBill;
  final ValueChanged<PriceSearchResult> onAddUtilityReminder;
  final ValueChanged<PriceSearchResult?> onAddUtilityCommunity;

  @override
  Widget build(BuildContext context) {
    if (response.request.query.trim().isEmpty &&
        response.request.categoryFamily == null &&
        response.request.category == null &&
        response.request.brand == null &&
        response.request.store == null &&
        response.request.region == null &&
        response.request.unitType == null &&
        response.request.utilityType == null) {
      return const SizedBox.shrink();
    }

    final results = selectionMode
        ? response.results.where((result) => !result.isUtility).toList()
        : response.results;
    final isUtilityQuery =
        response.request.categoryFamily == PriceCategoryFamily.utilities ||
        response.request.utilityType != null ||
        inferUtilityType(
              productName: response.request.query,
              category: response.request.category,
            ) !=
            null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (response.coverageMessage?.trim().isNotEmpty == true)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              leading: const Icon(Icons.info_outline),
              title: Text(response.coverageMessage!),
              subtitle: response.usedCacheFallback
                  ? const Text(
                      'Last updated labels show when each range was last saved.',
                    )
                  : null,
            ),
          ),
        if (results.isEmpty) ...[
          EmptyStateCard(
            icon: isUtilityQuery
                ? Icons.receipt_long_outlined
                : Icons.search_off_outlined,
            title: 'No ranges yet',
            message: isUtilityQuery
                ? 'No saved utility range matches this search yet.'
                : response.hasOfficialMatches
                ? 'Try a shorter search or another brand.'
                : 'No official source or saved price matches this search yet.',
          ),
          if (!selectionMode) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (isUtilityQuery)
                  FilledButton.tonalIcon(
                    onPressed: () => onAddUtilityBill(
                      PriceSearchResult(
                        id: 'utility-draft',
                        sourceType: PriceSourceType.manual,
                        categoryFamily: PriceCategoryFamily.utilities,
                        productName: utilityTypeLabel(
                          inferUtilityType(productName: response.request.query),
                        ),
                        normalizedProductName: response.request.query,
                        category: utilityTypeLabel(
                          inferUtilityType(productName: response.request.query),
                        ),
                        utilityType:
                            inferUtilityType(productName: response.request.query) ??
                            'utilities',
                        providerName: null,
                        billingCycle: 'month',
                        displayUnit: 'month',
                        quantityValue: 1,
                        quantityUnit: 'month',
                        rangeMin: 0,
                        rangeMax: 0,
                        latestPrice: 0,
                        averagePrice: 0,
                        storeNames: const [],
                        storeTypes: const [],
                        regions: const [],
                        lastUpdated: DateTime.now(),
                        sourceName: 'Draft utility entry',
                        verificationStatus: 'draft',
                        observationCount: 0,
                      ),
                    ),
                    icon: const Icon(Icons.add_card_outlined),
                    label: const Text('Add bill'),
                  )
                else
                  FilledButton.tonalIcon(
                    onPressed: () => onAddManualFromQuery(response.request.query),
                    icon: const Icon(Icons.add_circle_outline),
                    label: const Text('Add manual price'),
                  ),
                FilledButton.tonalIcon(
                  onPressed: canUseCommunity
                      ? () => isUtilityQuery
                            ? onAddUtilityCommunity(null)
                            : onAddCommunityFromQuery(response.request.query)
                      : null,
                  icon: const Icon(Icons.public_outlined),
                  label: Text(
                    canUseCommunity
                        ? isUtilityQuery
                              ? 'Add community range'
                              : 'Add community price'
                        : 'Sign in for community',
                  ),
                ),
              ],
            ),
          ],
          if (!canUseCommunity && (authMessage ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              authMessage!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ] else ...[
          for (final family in PriceCategoryFamily.values)
            if (results.any((result) => result.categoryFamily == family))
              _FamilySection(
                family: family,
                results: results
                    .where((result) => result.categoryFamily == family)
                    .toList(),
                selectionMode: selectionMode,
                onPick: onPick,
                onAddManualFromResult: onAddManualFromResult,
                onAddUtilityBill: onAddUtilityBill,
                onAddUtilityReminder: onAddUtilityReminder,
                onAddUtilityCommunity: onAddUtilityCommunity,
                canUseCommunity: canUseCommunity,
              ),
        ],
      ],
    );
  }
}

class _FamilySection extends StatelessWidget {
  const _FamilySection({
    required this.family,
    required this.results,
    required this.selectionMode,
    required this.onPick,
    required this.onAddManualFromResult,
    required this.onAddUtilityBill,
    required this.onAddUtilityReminder,
    required this.onAddUtilityCommunity,
    required this.canUseCommunity,
  });

  final PriceCategoryFamily family;
  final List<PriceSearchResult> results;
  final bool selectionMode;
  final ValueChanged<PriceSearchResult> onPick;
  final ValueChanged<PriceSearchResult> onAddManualFromResult;
  final ValueChanged<PriceSearchResult> onAddUtilityBill;
  final ValueChanged<PriceSearchResult> onAddUtilityReminder;
  final ValueChanged<PriceSearchResult?> onAddUtilityCommunity;
  final bool canUseCommunity;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(family.label, style: Theme.of(context).textTheme.titleSmall),
        ),
        for (final result in results)
          _ResultCard(
            result: result,
            selectionMode: selectionMode,
            canUseCommunity: canUseCommunity,
            onPick: onPick,
            onAddManualFromResult: onAddManualFromResult,
            onAddUtilityBill: onAddUtilityBill,
            onAddUtilityReminder: onAddUtilityReminder,
            onAddUtilityCommunity: onAddUtilityCommunity,
          ),
        const SizedBox(height: 12),
      ],
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.result,
    required this.selectionMode,
    required this.canUseCommunity,
    required this.onPick,
    required this.onAddManualFromResult,
    required this.onAddUtilityBill,
    required this.onAddUtilityReminder,
    required this.onAddUtilityCommunity,
  });

  final PriceSearchResult result;
  final bool selectionMode;
  final bool canUseCommunity;
  final ValueChanged<PriceSearchResult> onPick;
  final ValueChanged<PriceSearchResult> onAddManualFromResult;
  final ValueChanged<PriceSearchResult> onAddUtilityBill;
  final ValueChanged<PriceSearchResult> onAddUtilityReminder;
  final ValueChanged<PriceSearchResult?> onAddUtilityCommunity;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rangeLine =
        '${AppFormatters.currencyRange(result.rangeMin, result.rangeMax)} / ${result.displayUnit}';
    final normalizedRange =
        result.normalizedUnit != null &&
        result.normalizedRangeMin != null &&
        result.normalizedRangeMax != null &&
        result.normalizedUnit != result.displayUnit;
    final unitLine = _unitDetail(result);
    final contextParts = <String>[
      if (result.providerName?.trim().isNotEmpty == true) result.providerName!,
      if (result.regions.isNotEmpty) result.regions.take(2).join(', '),
      if (result.storeTypes.isNotEmpty) result.storeTypes.first,
      if (result.storeNames.isNotEmpty && !result.isUtility)
        result.storeNames.take(2).join(', '),
      if (result.householdName?.trim().isNotEmpty == true)
        result.householdName!,
    ];

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(result.title, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _MetaChip(label: result.sourceLabel),
                          _MetaChip(label: result.categoryFamily.label),
                          if (result.category?.trim().isNotEmpty == true)
                            _MetaChip(label: result.category!),
                          if (result.isUtility &&
                              (result.billingCycle ?? '').trim().isNotEmpty)
                            _MetaChip(label: result.billingCycle!),
                          if (result.isStale)
                            _MetaChip(
                              label: 'Stale',
                              tone: theme.colorScheme.errorContainer,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (selectionMode && !result.isUtility)
                  FilledButton.tonal(
                    onPressed: () => onPick(result),
                    child: const Text('Use'),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text(rangeLine, style: theme.textTheme.titleLarge),
            if (result.isUtility) ...[
              if (result.providerName?.trim().isNotEmpty == true) ...[
                const SizedBox(height: 4),
                Text(
                  result.providerName!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ] else ...[
              if (unitLine != null) ...[
                const SizedBox(height: 4),
                Text(
                  unitLine,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (normalizedRange) ...[
                const SizedBox(height: 6),
                Text(
                  '${AppFormatters.currencyRange(result.normalizedRangeMin!, result.normalizedRangeMax!)} / ${result.normalizedUnit}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
            if (contextParts.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                contextParts.join(' | '),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 6),
            Text(
              'Updated ${AppFormatters.date(result.lastUpdated)} | ${result.sourceName}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (!selectionMode) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: result.isUtility
                    ? [
                        OutlinedButton.icon(
                          onPressed: () => onAddUtilityBill(result),
                          icon: const Icon(Icons.add_card_outlined),
                          label: const Text('Add bill'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => onAddUtilityReminder(result),
                          icon: const Icon(Icons.alarm_add_outlined),
                          label: const Text('Reminder'),
                        ),
                        if (canUseCommunity)
                          OutlinedButton.icon(
                            onPressed: () => onAddUtilityCommunity(result),
                            icon: const Icon(Icons.public_outlined),
                            label: const Text('Add range'),
                          ),
                      ]
                    : [
                        OutlinedButton.icon(
                          onPressed: () => onAddManualFromResult(result),
                          icon: const Icon(Icons.add_circle_outline),
                          label: const Text('Add price'),
                        ),
                      ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  String? _unitDetail(PriceSearchResult result) {
    final quantityText = result.quantityValue % 1 == 0
        ? result.quantityValue.toStringAsFixed(0)
        : result.quantityValue.toStringAsFixed(2);
    final normalizedDisplayUnit = result.displayUnit.toLowerCase();

    if (result.quantityValue == 1 &&
        (normalizedDisplayUnit == result.quantityUnit.toLowerCase() ||
            normalizedDisplayUnit == 'pc' ||
            normalizedDisplayUnit == 'kg' ||
            normalizedDisplayUnit == 'l')) {
      return null;
    }

    if (normalizedDisplayUnit == 'pack' ||
        normalizedDisplayUnit == 'box' ||
        normalizedDisplayUnit == 'bottle') {
      return '$quantityText ${result.quantityUnit} per ${result.displayUnit}';
    }

    return '$quantityText ${result.quantityUnit} reference size';
  }
}

class _FamilyChip extends StatelessWidget {
  const _FamilyChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.label, this.tone});

  final String label;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: tone ?? theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Text(label, style: theme.textTheme.labelMedium),
    );
  }
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({
    required this.selectedFamily,
    required this.selectedCategory,
    required this.selectedBrand,
    required this.selectedStore,
    required this.selectedRegion,
    required this.selectedUnitType,
    required this.selectedUtilityType,
    required this.availableFamilies,
    required this.availableCategories,
    required this.availableBrands,
    required this.availableStores,
    required this.availableRegions,
    required this.availableUnits,
    required this.availableUtilityTypes,
  });

  final PriceCategoryFamily? selectedFamily;
  final String? selectedCategory;
  final String? selectedBrand;
  final String? selectedStore;
  final String? selectedRegion;
  final String? selectedUnitType;
  final String? selectedUtilityType;
  final Iterable<PriceCategoryFamily> availableFamilies;
  final List<String> availableCategories;
  final List<String> availableBrands;
  final List<String> availableStores;
  final List<String> availableRegions;
  final List<String> availableUnits;
  final List<String> availableUtilityTypes;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late PriceCategoryFamily? _family;
  late String? _category;
  late String? _brand;
  late String? _store;
  late String? _region;
  late String? _unitType;
  late String? _utilityType;

  @override
  void initState() {
    super.initState();
    _family = widget.selectedFamily;
    _category = widget.selectedCategory;
    _brand = widget.selectedBrand;
    _store = widget.selectedStore;
    _region = widget.selectedRegion;
    _unitType = widget.selectedUnitType;
    _utilityType = widget.selectedUtilityType;
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, viewInsets + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Filters', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          DropdownButtonFormField<PriceCategoryFamily?>(
            initialValue: _family,
            decoration: const InputDecoration(labelText: 'Family'),
            items: [
              const DropdownMenuItem<PriceCategoryFamily?>(
                value: null,
                child: Text('Any'),
              ),
              for (final family in widget.availableFamilies)
                DropdownMenuItem<PriceCategoryFamily?>(
                  value: family,
                  child: Text(family.label),
                ),
            ],
            onChanged: (value) => setState(() => _family = value),
          ),
          const SizedBox(height: 12),
          _FilterDropdown(
            label: 'Category',
            value: _category,
            values: widget.availableCategories,
            onChanged: (value) => setState(() => _category = value),
          ),
          _FilterDropdown(
            label: 'Utility',
            value: _utilityType,
            values: widget.availableUtilityTypes,
            onChanged: (value) => setState(() => _utilityType = value),
          ),
          _FilterDropdown(
            label: 'Brand',
            value: _brand,
            values: widget.availableBrands,
            onChanged: (value) => setState(() => _brand = value),
          ),
          _FilterDropdown(
            label: 'Store / provider',
            value: _store,
            values: widget.availableStores,
            onChanged: (value) => setState(() => _store = value),
          ),
          _FilterDropdown(
            label: 'Region',
            value: _region,
            values: widget.availableRegions,
            onChanged: (value) => setState(() => _region = value),
          ),
          _FilterDropdown(
            label: 'Unit / cycle',
            value: _unitType,
            values: widget.availableUnits,
            onChanged: (value) => setState(() => _unitType = value),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                onPressed: () => Navigator.of(context).pop(
                  _FilterSheetResult(
                    family: _family,
                    category: _category,
                    brand: _brand,
                    store: _store,
                    region: _region,
                    unitType: _unitType,
                    utilityType: _utilityType,
                  ),
                ),
                child: const Text('Apply'),
              ),
              OutlinedButton(
                onPressed: () =>
                    Navigator.of(context).pop(const _FilterSheetResult()),
                child: const Text('Clear'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FilterDropdown extends StatelessWidget {
  const _FilterDropdown({
    required this.label,
    required this.value,
    required this.values,
    required this.onChanged,
  });

  final String label;
  final String? value;
  final List<String> values;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final distinctValues = values.toSet().toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<String>(
        initialValue: distinctValues.contains(value) ? value : null,
        decoration: InputDecoration(labelText: label),
        items: [
          const DropdownMenuItem<String>(value: '', child: Text('Any')),
          for (final option in distinctValues)
            DropdownMenuItem<String>(value: option, child: Text(option)),
        ],
        onChanged: (selected) =>
            onChanged(selected == null || selected.isEmpty ? null : selected),
      ),
    );
  }
}

class _FilterSheetResult {
  const _FilterSheetResult({
    this.family,
    this.category,
    this.brand,
    this.store,
    this.region,
    this.unitType,
    this.utilityType,
  });

  final PriceCategoryFamily? family;
  final String? category;
  final String? brand;
  final String? store;
  final String? region;
  final String? unitType;
  final String? utilityType;
}

class _GroupPickerSheet extends StatelessWidget {
  const _GroupPickerSheet({required this.groups});

  final List<GroupSummary> groups;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Choose a group', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          for (final group in groups)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(group.name),
                subtitle: Text(group.isCloud ? 'Online household' : 'Local group'),
                onTap: () => Navigator.of(context).pop(group.id),
              ),
            ),
        ],
      ),
    );
  }
}

class _UtilityContributionSheet extends StatefulWidget {
  const _UtilityContributionSheet({
    required this.onSubmit,
    this.initialUtilityType,
    this.initialProviderName,
    this.initialAmount,
    this.initialRegion,
  });

  final Future<void> Function(_UtilityContributionDraft draft) onSubmit;
  final String? initialUtilityType;
  final String? initialProviderName;
  final double? initialAmount;
  final String? initialRegion;

  @override
  State<_UtilityContributionSheet> createState() =>
      _UtilityContributionSheetState();
}

class _UtilityContributionSheetState extends State<_UtilityContributionSheet> {
  final _formKey = GlobalKey<FormState>();
  final _providerController = TextEditingController();
  final _amountController = TextEditingController();
  final _regionController = TextEditingController();
  final _notesController = TextEditingController();

  late String _utilityType;
  String _billingCycle = 'Month';
  DateTime _observedAt = DateTime.now();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _utilityType = widget.initialUtilityType != null &&
            AppConstants.philippineUtilityTypes.contains(
              widget.initialUtilityType,
            )
        ? widget.initialUtilityType!
        : 'Electricity';
    _providerController.text = widget.initialProviderName ?? '';
    if (widget.initialAmount != null && widget.initialAmount! > 0) {
      _amountController.text = widget.initialAmount!.toStringAsFixed(2);
    }
    _regionController.text = widget.initialRegion ?? '';
  }

  @override
  void dispose() {
    _providerController.dispose();
    _amountController.dispose();
    _regionController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, viewInsets + 24),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Add utility range',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _utilityType,
              decoration: const InputDecoration(labelText: 'Utility'),
              items: [
                for (final utility in AppConstants.philippineUtilityTypes)
                  DropdownMenuItem<String>(
                    value: utility,
                    child: Text(utility),
                  ),
              ],
              onChanged: (value) =>
                  setState(() => _utilityType = value ?? _utilityType),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _providerController,
              decoration: const InputDecoration(
                labelText: 'Provider',
                hintText: 'Meralco, Maynilad, PLDT...',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Amount',
                prefixText: 'PHP ',
              ),
              validator: (value) {
                final parsed = double.tryParse((value ?? '').trim());
                if (parsed == null || parsed <= 0) {
                  return 'Enter a valid amount';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _billingCycle,
              decoration: const InputDecoration(labelText: 'Cycle'),
              items: const [
                DropdownMenuItem<String>(value: 'Month', child: Text('Month')),
                DropdownMenuItem<String>(value: 'Cycle', child: Text('Cycle')),
              ],
              onChanged: (value) =>
                  setState(() => _billingCycle = value ?? _billingCycle),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _regionController,
              decoration: const InputDecoration(
                labelText: 'Region',
                hintText: 'NCR, Cebu, Davao...',
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Last bill date'),
              subtitle: Text(AppFormatters.date(_observedAt)),
              trailing: IconButton(
                onPressed: _pickObservedAt,
                icon: const Icon(Icons.calendar_today_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notesController,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Notes'),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: _isSaving ? null : _save,
                    child: Text(_isSaving ? 'Saving...' : 'Save range'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickObservedAt() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _observedAt,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (selected != null) {
      setState(() => _observedAt = selected);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    setState(() => _isSaving = true);
    try {
      await widget.onSubmit(
        _UtilityContributionDraft(
          utilityType: _utilityType,
          providerName: _providerController.text.trim(),
          amount: double.parse(_amountController.text.trim()),
          billingCycle: _billingCycle,
          region: _regionController.text.trim(),
          notes: _notesController.text.trim(),
          observedAt: _observedAt,
        ),
      );
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not save range: $error')));
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }
}

class _UtilityContributionDraft {
  const _UtilityContributionDraft({
    required this.utilityType,
    required this.providerName,
    required this.amount,
    required this.billingCycle,
    required this.region,
    required this.notes,
    required this.observedAt,
  });

  final String utilityType;
  final String providerName;
  final double amount;
  final String billingCycle;
  final String region;
  final String notes;
  final DateTime observedAt;
}
