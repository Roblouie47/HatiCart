class DashboardSnapshot {
  const DashboardSnapshot({
    required this.todayGroceryTotal,
    required this.weeklyGroceryTotal,
    required this.monthlyGroceryTotal,
    required this.youOweTotal,
    required this.owedToYouTotal,
    required this.activeLists,
    required this.priceAlerts,
    required this.cheapestStoreLabel,
    required this.cheapestStoreWinCount,
  });

  final double todayGroceryTotal;
  final double weeklyGroceryTotal;
  final double monthlyGroceryTotal;
  final double youOweTotal;
  final double owedToYouTotal;
  final int activeLists;
  final int priceAlerts;
  final String cheapestStoreLabel;
  final int cheapestStoreWinCount;
}
