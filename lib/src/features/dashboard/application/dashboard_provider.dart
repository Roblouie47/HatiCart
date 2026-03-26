import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../grocery/application/grocery_providers.dart';
import '../../groups/application/group_providers.dart';
import '../domain/dashboard_models.dart';

final dashboardSnapshotProvider = Provider<AsyncValue<DashboardSnapshot>>((
  ref,
) {
  final entries = ref.watch(groceryEntriesProvider);
  final lists = ref.watch(groceryListsProvider);
  final groups = ref.watch(groupSummariesProvider);
  final comparisons = ref.watch(groceryComparisonProvider);

  if (entries.isLoading ||
      lists.isLoading ||
      groups.isLoading ||
      comparisons.isLoading) {
    return const AsyncValue.loading();
  }

  if (entries.hasError) {
    return AsyncValue.error(entries.error!, entries.stackTrace!);
  }
  if (lists.hasError) {
    return AsyncValue.error(lists.error!, lists.stackTrace!);
  }
  if (groups.hasError) {
    return AsyncValue.error(groups.error!, groups.stackTrace!);
  }
  if (comparisons.hasError) {
    return AsyncValue.error(comparisons.error!, comparisons.stackTrace!);
  }

  final now = DateTime.now();
  final weekly = entries.requireValue
      .where(
        (entry) =>
            entry.purchasedAt.isAfter(now.subtract(const Duration(days: 7))),
      )
      .fold(0.0, (sum, entry) => sum + entry.price);
  final monthly = entries.requireValue
      .where(
        (entry) =>
            entry.purchasedAt.isAfter(now.subtract(const Duration(days: 30))),
      )
      .fold(0.0, (sum, entry) => sum + entry.price);
  final alerts = comparisons.requireValue
      .where((item) => item.changeVsPrevious > 0)
      .length;

  final storeCounts = <String, int>{};
  for (final comparison in comparisons.requireValue) {
    storeCounts[comparison.cheapestStoreName] =
        (storeCounts[comparison.cheapestStoreName] ?? 0) + 1;
  }
  final bestStore = storeCounts.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));

  return AsyncValue.data(
    DashboardSnapshot(
      weeklyGroceryTotal: weekly,
      monthlyGroceryTotal: monthly,
      outstandingBalances: groups.requireValue.fold(
        0.0,
        (sum, group) => sum + group.unsettledTotal,
      ),
      activeLists: lists.requireValue.length,
      priceAlerts: alerts,
      cheapestStoreLabel: bestStore.isEmpty
          ? 'No prices yet'
          : bestStore.first.key,
    ),
  );
});
