import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class AppScaffold extends StatelessWidget {
  const AppScaffold({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  static const _destinations = <(String label, IconData icon, String path)>[
    ('Home', Icons.home_outlined, '/dashboard'),
    ('Grocery', Icons.shopping_bag_outlined, '/grocery'),
    ('Household', Icons.groups_outlined, '/groups'),
    ('Insights', Icons.bar_chart_outlined, '/insights'),
    ('Settings', Icons.settings_outlined, '/settings'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selectedIndex = _indexForLocation(location);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: KeyedSubtree(key: ValueKey(location), child: child),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          border: Border(
            top: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
        ),
        child: SafeArea(
          top: false,
          child: NavigationBar(
            selectedIndex: selectedIndex,
            onDestinationSelected: (index) {
              final destination = _destinations[index].$3;
              if (destination != location) {
                context.go(destination);
              }
            },
            destinations: [
              for (final item in _destinations)
                NavigationDestination(
                  icon: Icon(item.$2),
                  selectedIcon: Icon(item.$2),
                  label: item.$1,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

int _indexForLocation(String currentLocation) {
  if (currentLocation.startsWith('/grocery')) {
    return 1;
  }
  if (currentLocation.startsWith('/groups')) {
    return 2;
  }
  if (currentLocation.startsWith('/insights')) {
    return 3;
  }
  if (currentLocation.startsWith('/settings')) {
    return 4;
  }
  return 0;
}
