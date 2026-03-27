import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/services/firebase_bootstrap_service.dart';
import '../../../core/utils/id_generator.dart';
import '../../auth/application/auth_providers.dart';
import '../data/community_price_repository.dart';
import '../data/cloud_shared_grocery_repository.dart';
import '../data/grocery_repository.dart';
import '../data/price_search_repository.dart';
import '../data/shared_grocery_repository.dart';
import '../../groups/data/cloud_household_repository.dart';
import '../../groups/data/expense_repository.dart';
import '../domain/grocery_models.dart';
import '../domain/price_search_models.dart';

final idGeneratorProvider = Provider<IdGenerator>((ref) => const IdGenerator());

final localGroceryRepositoryProvider = Provider<GroceryRepository>((ref) {
  return GroceryRepository(
    ref.watch(databaseProvider),
    ref.watch(idGeneratorProvider),
  );
});

final cloudSharedGroceryRepositoryProvider =
    Provider<CloudSharedGroceryRepository>((ref) {
      return CloudSharedGroceryRepository(
        ref.watch(firebaseBootstrapServiceProvider),
      );
    });

final communityPriceRepositoryProvider = Provider<CommunityPriceRepository>((
  ref,
) {
  return CommunityPriceRepository(ref.watch(firebaseBootstrapServiceProvider));
});

final groceryRepositoryProvider = Provider<SharedGroceryRepository>((ref) {
  return SharedGroceryRepository(
    localRepository: ref.watch(localGroceryRepositoryProvider),
    cloudRepository: ref.watch(cloudSharedGroceryRepositoryProvider),
  );
});

final priceSearchRepositoryProvider = Provider<PriceSearchRepository>((ref) {
  return PriceSearchRepository(
    database: ref.watch(databaseProvider),
    groceryRepository: ref.watch(groceryRepositoryProvider),
    communityRepository: ref.watch(communityPriceRepositoryProvider),
    localExpenseRepository: ExpenseRepository(
      ref.watch(databaseProvider),
      ref.watch(idGeneratorProvider),
    ),
    cloudHouseholdRepository: CloudHouseholdRepository(
      ref.watch(authRepositoryProvider),
      ref.watch(firebaseBootstrapServiceProvider),
    ),
  );
});

final groceryCatalogProvider = StreamProvider<GroceryCatalogData>((ref) {
  return ref.watch(groceryRepositoryProvider).watchCatalog();
});

final groceryEntriesProvider = StreamProvider<List<GroceryEntryView>>((ref) {
  return ref.watch(groceryRepositoryProvider).watchEntries();
});

final groceryComparisonProvider = StreamProvider<List<PriceComparisonSummary>>((
  ref,
) {
  return ref.watch(groceryRepositoryProvider).watchComparisons();
});

final groceryListsProvider = StreamProvider<List<GroceryListOverview>>((ref) {
  return ref.watch(groceryRepositoryProvider).watchGroceryLists();
});

final groceryBudgetEstimateProvider =
    StreamProvider.family<BasketEstimate, String>((ref, listId) {
      return ref.watch(groceryRepositoryProvider).watchBasketEstimate(listId);
    });

final groceryBasketStoreComparisonProvider =
    StreamProvider.family<BasketStoreComparison, String>((ref, listId) {
      return ref
          .watch(groceryRepositoryProvider)
          .watchBasketStoreComparison(listId);
    });

final groceryEntryByIdProvider =
    FutureProvider.family<GroceryEntryView?, String>((ref, entryId) {
      return ref.watch(groceryRepositoryProvider).getEntryById(entryId);
    });

final philippinePriceSearchProvider = FutureProvider.family
    .autoDispose<PriceSearchResponse, PriceSearchRequest>((ref, request) {
      return ref.watch(priceSearchRepositoryProvider).search(request);
    });
