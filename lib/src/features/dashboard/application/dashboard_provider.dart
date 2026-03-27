import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../grocery/application/grocery_providers.dart';
import '../../groups/application/group_providers.dart';
import '../domain/dashboard_models.dart';

final dashboardSnapshotProvider = Provider<AsyncValue<DashboardSnapshot>>((
  ref,
) {
  final entries = ref.watch(groceryEntriesProvider);
  final lists = ref.watch(groceryListsProvider);
  final comparisons = ref.watch(groceryComparisonProvider);
  final balances = ref.watch(allBalanceSummariesProvider);

  final hasAnyData =
      entries.asData != null ||
      lists.asData != null ||
      comparisons.asData != null ||
      balances.asData != null;

  if (!hasAnyData &&
      (entries.isLoading ||
          lists.isLoading ||
          comparisons.isLoading ||
          balances.isLoading)) {
    return const AsyncValue.loading();
  }

  if (!hasAnyData && entries.hasError) {
    return AsyncValue.error(entries.error!, entries.stackTrace!);
  }
  if (!hasAnyData && lists.hasError) {
    return AsyncValue.error(lists.error!, lists.stackTrace!);
  }
  if (!hasAnyData && comparisons.hasError) {
    return AsyncValue.error(comparisons.error!, comparisons.stackTrace!);
  }
  if (!hasAnyData && balances.hasError) {
    return AsyncValue.error(balances.error!, balances.stackTrace!);
  }

  final entryItems = entries.asData?.value ?? const [];
  final listItems = lists.asData?.value ?? const [];
  final comparisonItems = comparisons.asData?.value ?? const [];
  final balanceItems = balances.asData?.value ?? const [];

  final now = DateTime.now();
  final startOfToday = DateTime(now.year, now.month, now.day);
  final today = entryItems
      .where((entry) => !entry.purchasedAt.isBefore(startOfToday))
      .fold(0.0, (sum, entry) => sum + entry.price);
  final weekly = entryItems
      .where(
        (entry) =>
            entry.purchasedAt.isAfter(now.subtract(const Duration(days: 7))),
      )
      .fold(0.0, (sum, entry) => sum + entry.price);
  final monthly = entryItems
      .where(
        (entry) =>
            entry.purchasedAt.isAfter(now.subtract(const Duration(days: 30))),
      )
      .fold(0.0, (sum, entry) => sum + entry.price);
  final alerts = comparisonItems
      .where((item) => item.changeVsPrevious > 0)
      .length;

  final storeCounts = <String, int>{};
  for (final comparison in comparisonItems) {
    storeCounts[comparison.cheapestStoreName] =
        (storeCounts[comparison.cheapestStoreName] ?? 0) + 1;
  }
  final bestStore = storeCounts.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));

  final youOwe = balanceItems
      .where((balance) => balance.debtorIsCurrentUser)
      .fold(0.0, (sum, balance) => sum + balance.amount);
  final owedToYou = balanceItems
      .where((balance) => balance.creditorIsCurrentUser)
      .fold(0.0, (sum, balance) => sum + balance.amount);

  return AsyncValue.data(
    DashboardSnapshot(
      todayGroceryTotal: today,
      weeklyGroceryTotal: weekly,
      monthlyGroceryTotal: monthly,
      youOweTotal: youOwe,
      owedToYouTotal: owedToYou,
      activeLists: listItems.length,
      priceAlerts: alerts,
      cheapestStoreLabel: bestStore.isEmpty
          ? 'No prices yet'
          : bestStore.first.key,
      cheapestStoreWinCount: bestStore.isEmpty ? 0 : bestStore.first.value,
    ),
  );
});
