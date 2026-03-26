class DashboardSnapshot {
  const DashboardSnapshot({
    required this.weeklyGroceryTotal,
    required this.monthlyGroceryTotal,
    required this.outstandingBalances,
    required this.activeLists,
    required this.priceAlerts,
    required this.cheapestStoreLabel,
  });

  final double weeklyGroceryTotal;
  final double monthlyGroceryTotal;
  final double outstandingBalances;
  final int activeLists;
  final int priceAlerts;
  final String cheapestStoreLabel;
}
