import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/utils/id_generator.dart';
import '../data/grocery_repository.dart';
import '../domain/grocery_models.dart';

final idGeneratorProvider = Provider<IdGenerator>((ref) => const IdGenerator());

final groceryRepositoryProvider = Provider<GroceryRepository>((ref) {
  return GroceryRepository(
    ref.watch(databaseProvider),
    ref.watch(idGeneratorProvider),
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

final groceryEntryByIdProvider =
    FutureProvider.family<GroceryEntryView?, String>((ref, entryId) {
      return ref.watch(groceryRepositoryProvider).getEntryById(entryId);
    });
