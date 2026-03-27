import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/formatters/app_formatters.dart';
import '../../../core/widgets/ad_banner.dart';
import '../../../core/widgets/app_page_layout.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../../core/widgets/responsive_wrap_grid.dart';
import '../../../core/widgets/section_heading.dart';
import '../application/grocery_providers.dart';
import '../domain/grocery_models.dart';

class GroceryScreen extends ConsumerStatefulWidget {
  const GroceryScreen({super.key});

  @override
  ConsumerState<GroceryScreen> createState() => _GroceryScreenState();
}

class _GroceryScreenState extends ConsumerState<GroceryScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  String? _selectedCategory;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entries = ref.watch(groceryEntriesProvider);
    final comparisons = ref.watch(groceryComparisonProvider);
    final lists = ref.watch(groceryListsProvider);
    final catalog = ref.watch(groceryCatalogProvider);

    return AppPageLayout(
      header: GradientHeader(
        title: 'Grocery',
        subtitle: 'Prices, lists, and estimates.',
        trailing: FilledButton.tonalIcon(
          onPressed: () => context.push('/grocery/entry/new'),
          icon: const Icon(Icons.add),
          label: const Text('Add'),
        ),
      ),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: (value) =>
                      setState(() => _query = value.trim().toLowerCase()),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: 'Search groceries',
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
                const SizedBox(height: 14),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        label: const Text('All categories'),
                        selected: _selectedCategory == null,
                        onSelected: (_) =>
                            setState(() => _selectedCategory = null),
                      ),
                      const SizedBox(width: 8),
                      for (final category in AppConstants.groceryCategories)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: Text(category),
                            selected: _selectedCategory == category,
                            onSelected: (_) => setState(() {
                              _selectedCategory = _selectedCategory == category
                                  ? null
                                  : category;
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
        const SizedBox(height: 20),
        ResponsiveWrapGrid(
          maxColumns: 3,
          children: [
            _ActionPanel(
              label: 'PH ranges',
              icon: Icons.travel_explore_outlined,
              onTap: () => context.push('/grocery/ph-search'),
            ),
            _ActionPanel(
              label: 'Compare stores',
              icon: Icons.compare_arrows_outlined,
              onTap: () => context.push('/grocery/compare'),
            ),
            _ActionPanel(
              label: 'New list',
              icon: Icons.playlist_add_check_circle_outlined,
              onTap: () => context.push('/grocery/list/new'),
            ),
            _ActionPanel(
              label: 'Basket compare',
              icon: Icons.calculate_outlined,
              onTap: () => context.push('/grocery/budget'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        SectionHeading(
          title: 'Items',
          actionLabel: 'Add item',
          onAction: () => _showItemDialog(context),
        ),
        AsyncValueView(
          value: catalog,
          data: (catalogData) {
            final filteredItems = catalogData.items
                .where(_matchesItem)
                .toList();
            final filteredStores = catalogData.stores
                .where(_matchesStore)
                .toList();
            final comparisonMap = {
              for (final comparison
                  in comparisons.asData?.value ?? <PriceComparisonSummary>[])
                comparison.itemId: comparison,
            };

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (filteredItems.isEmpty)
                  const EmptyStateCard(
                    icon: Icons.inventory_2_outlined,
                    title: 'No items found',
                    message: 'Try another search or add an item.',
                  )
                else
                  ...filteredItems
                      .take(6)
                      .map(
                        (item) => Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: ListTile(
                            contentPadding: const EdgeInsets.all(16),
                            title: Text(item.label),
                            subtitle: Text(
                              [
                                if ((item.category ?? '').trim().isNotEmpty)
                                  item.category!,
                                if (item.defaultQuantity != null)
                                  '${item.defaultQuantity!.toStringAsFixed(item.defaultQuantity! % 1 == 0 ? 0 : 1)} ${item.defaultUnit ?? ''}',
                                if (comparisonMap[item.id] != null)
                                  'Latest ${AppFormatters.currency(comparisonMap[item.id]!.latestPrice)}',
                              ].join(' | '),
                            ),
                            trailing: PopupMenuButton<String>(
                              onSelected: (value) {
                                switch (value) {
                                  case 'edit':
                                    _showItemDialog(context, item: item);
                                    break;
                                  case 'delete':
                                    _confirmDeleteItem(context, item);
                                    break;
                                }
                              },
                              itemBuilder: (context) => const [
                                PopupMenuItem<String>(
                                  value: 'edit',
                                  child: Text('Edit item'),
                                ),
                                PopupMenuItem<String>(
                                  value: 'delete',
                                  child: Text('Delete item'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                const SizedBox(height: 12),
                SectionHeading(
                  title: 'Stores',
                  actionLabel: 'Add store',
                  onAction: () => _showStoreDialog(context),
                ),
                if (filteredStores.isEmpty)
                  const EmptyStateCard(
                    icon: Icons.store_outlined,
                    title: 'No stores found',
                    message: 'Try another search or add a store.',
                  )
                else
                  ...filteredStores.map(
                    (store) => Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(16),
                        title: Text(store.name),
                        subtitle: Text(store.city ?? 'Saved store'),
                        trailing: IconButton(
                          onPressed: () =>
                              _showStoreDialog(context, store: store),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 24),
        const SectionHeading(title: 'Price watch'),
        AsyncValueView(
          value: comparisons,
          data: (items) {
            final filtered = items.where(_matchesComparison).toList();
            if (filtered.isEmpty) {
              return EmptyStateCard(
                icon: Icons.receipt_long_outlined,
                title: 'No prices yet',
                message: 'Add a price to start comparing stores.',
                actionLabel: 'Add price',
                onAction: () => context.push('/grocery/entry/new'),
              );
            }

            return Column(
              children: [
                for (final item in filtered.take(5))
                  Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(16),
                      title: Text(item.label),
                      subtitle: Text(
                        [
                          if (item.householdName?.trim().isNotEmpty == true)
                            'Shared in ${item.householdName}',
                          'Latest ${AppFormatters.currency(item.latestPrice)} at ${item.latestStoreName}',
                          'Cheapest ${AppFormatters.currency(item.cheapestPrice)} at ${item.cheapestStoreName}',
                          'Average ${AppFormatters.currency(item.averagePrice)}',
                        ].join('\n'),
                      ),
                      trailing: Text(
                        item.changeVsPrevious == 0
                            ? 'No change'
                            : '${item.changeVsPrevious > 0 ? '+' : '-'}${AppFormatters.currency(item.changeVsPrevious.abs())}',
                        style: TextStyle(
                          color: item.changeVsPrevious > 0
                              ? Theme.of(context).colorScheme.error
                              : Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        const SectionHeading(title: 'Recent entries'),
        AsyncValueView(
          value: entries,
          data: (items) {
            final filtered = items.where(_matchesEntry).toList();
            if (filtered.isEmpty) {
              return const EmptyStateCard(
                icon: Icons.inventory_2_outlined,
                title: 'No entries found',
                message: 'Your saved price entries will show here.',
              );
            }

            return Column(
              children: [
                for (final entry in filtered.take(8))
                  Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(16),
                      title: Text(entry.label),
                      subtitle: Text(
                        [
                          '${entry.storeName} | ${entry.quantity.toStringAsFixed(entry.quantity % 1 == 0 ? 0 : 1)} ${entry.unit ?? ''}',
                          if (entry.householdName?.trim().isNotEmpty == true)
                            'Shared in ${entry.householdName}',
                          AppFormatters.date(entry.purchasedAt),
                        ].join('\n'),
                      ),
                      trailing: (entry.canEdit || entry.canDelete)
                          ? PopupMenuButton<String>(
                              onSelected: (value) {
                                switch (value) {
                                  case 'edit':
                                    context.push('/grocery/entry/${entry.id}');
                                    break;
                                  case 'delete':
                                    _confirmDeleteEntry(context, entry);
                                    break;
                                }
                              },
                              itemBuilder: (context) => [
                                if (entry.canEdit)
                                  const PopupMenuItem<String>(
                                    value: 'edit',
                                    child: Text('Edit entry'),
                                  ),
                                if (entry.canDelete)
                                  const PopupMenuItem<String>(
                                    value: 'delete',
                                    child: Text('Delete entry'),
                                  ),
                              ],
                              child: _PriceSummary(
                                primary: AppFormatters.currency(entry.price),
                                secondary: 'Manage',
                              ),
                            )
                          : _PriceSummary(
                              primary: AppFormatters.currency(entry.price),
                              secondary:
                                  entry.householdName?.trim().isNotEmpty == true
                                  ? 'Shared view'
                                  : 'Saved',
                            ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        const SectionHeading(title: 'Lists'),
        AsyncValueView(
          value: lists,
          data: (items) {
            final filtered = items
                .where(
                  (list) =>
                      _query.isEmpty ||
                      list.title.toLowerCase().contains(_query),
                )
                .toList();

            if (filtered.isEmpty) {
              return EmptyStateCard(
                icon: Icons.playlist_add_check_outlined,
                title: 'No lists yet',
                message: 'Create a list to estimate your next trip.',
                actionLabel: 'New list',
                onAction: () => context.push('/grocery/list/new'),
              );
            }

            return Column(
              children: [
                for (final list in filtered)
                  Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(16),
                      title: Text(list.title),
                      subtitle: Text(
                        [
                          '${list.itemCount} items',
                          if (list.plannedDate != null)
                            AppFormatters.date(list.plannedDate!)
                          else
                            'No date',
                          if (list.householdName?.trim().isNotEmpty == true)
                            'Shared in ${list.householdName}',
                        ].join(' | '),
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (value) {
                          switch (value) {
                            case 'open':
                              context.push('/grocery/budget?listId=${list.id}');
                              break;
                            case 'buy_again':
                              _buyAgain(list);
                              break;
                            case 'delete':
                              _confirmDeleteList(context, list);
                              break;
                          }
                        },
                        itemBuilder: (context) => [
                          const PopupMenuItem<String>(
                            value: 'open',
                            child: Text('Open budget'),
                          ),
                          if (list.canEdit)
                            const PopupMenuItem<String>(
                              value: 'buy_again',
                              child: Text('Buy again'),
                            ),
                          if (list.canDelete)
                            const PopupMenuItem<String>(
                              value: 'delete',
                              child: Text('Delete list'),
                            ),
                        ],
                        child: _PriceSummary(
                          primary: AppFormatters.currency(list.estimatedTotal),
                          secondary: list.isCloud
                              ? 'Shared list'
                              : list.actualTotal > 0
                              ? 'Actual ${AppFormatters.currency(list.actualTotal)}'
                              : 'Open budget',
                        ),
                      ),
                      onTap: () =>
                          context.push('/grocery/budget?listId=${list.id}'),
                    ),
                  ),
              ],
            );
          },
        ),
        const AdBanner(),
      ],
    );
  }

  bool _matchesItem(GroceryCatalogItem item) {
    final matchesQuery =
        _query.isEmpty ||
        item.label.toLowerCase().contains(_query) ||
        (item.category ?? '').toLowerCase().contains(_query);
    final matchesCategory =
        _selectedCategory == null || item.category == _selectedCategory;
    return matchesQuery && matchesCategory;
  }

  bool _matchesStore(StoreOption store) {
    return _query.isEmpty ||
        store.name.toLowerCase().contains(_query) ||
        (store.city ?? '').toLowerCase().contains(_query);
  }

  bool _matchesComparison(PriceComparisonSummary item) {
    final matchesQuery =
        _query.isEmpty ||
        item.label.toLowerCase().contains(_query) ||
        item.latestStoreName.toLowerCase().contains(_query) ||
        item.cheapestStoreName.toLowerCase().contains(_query);
    final matchesCategory =
        _selectedCategory == null || item.category == _selectedCategory;
    return matchesQuery && matchesCategory;
  }

  bool _matchesEntry(GroceryEntryView entry) {
    final matchesQuery =
        _query.isEmpty ||
        entry.label.toLowerCase().contains(_query) ||
        entry.storeName.toLowerCase().contains(_query) ||
        (entry.notes ?? '').toLowerCase().contains(_query);
    final matchesCategory =
        _selectedCategory == null || entry.category == _selectedCategory;
    return matchesQuery && matchesCategory;
  }

  Future<void> _showItemDialog(
    BuildContext context, {
    GroceryCatalogItem? item,
  }) async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(text: item?.name ?? '');
    final brandController = TextEditingController(text: item?.brand ?? '');
    final categoryController = TextEditingController(
      text: item?.category ?? '',
    );
    final quantityController = TextEditingController(
      text: item?.defaultQuantity?.toString() ?? '',
    );
    String unit = item?.defaultUnit ?? AppConstants.groceryUnits.first;

    final saved =
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) {
            return StatefulBuilder(
              builder: (context, setState) {
                return AlertDialog(
                  title: Text(
                    item == null ? 'Add grocery item' : 'Edit grocery item',
                  ),
                  content: SingleChildScrollView(
                    child: Form(
                      key: formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextFormField(
                            controller: nameController,
                            decoration: const InputDecoration(
                              labelText: 'Item name',
                            ),
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                ? 'Required'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: brandController,
                            decoration: const InputDecoration(
                              labelText: 'Brand',
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: categoryController,
                            decoration: const InputDecoration(
                              labelText: 'Category',
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: quantityController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Default quantity',
                            ),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            initialValue: unit,
                            decoration: const InputDecoration(
                              labelText: 'Unit',
                            ),
                            items: [
                              for (final option in AppConstants.groceryUnits)
                                DropdownMenuItem<String>(
                                  value: option,
                                  child: Text(option),
                                ),
                            ],
                            onChanged: (value) =>
                                setState(() => unit = value ?? unit),
                          ),
                        ],
                      ),
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () async {
                        if (!formKey.currentState!.validate()) {
                          return;
                        }
                        await ref
                            .read(groceryRepositoryProvider)
                            .saveCatalogItem(
                              itemId: item?.id,
                              name: nameController.text,
                              brand: brandController.text,
                              category: categoryController.text,
                              defaultQuantity: double.tryParse(
                                quantityController.text.trim(),
                              ),
                              defaultUnit: unit,
                            );
                        if (dialogContext.mounted) {
                          Navigator.of(dialogContext).pop(true);
                        }
                      },
                      child: const Text('Save'),
                    ),
                  ],
                );
              },
            );
          },
        ) ??
        false;

    nameController.dispose();
    brandController.dispose();
    categoryController.dispose();
    quantityController.dispose();

    if (!mounted || !saved) {
      return;
    }

    ScaffoldMessenger.of(this.context).showSnackBar(
      SnackBar(
        content: Text(
          item == null ? 'Grocery item added.' : 'Grocery item updated.',
        ),
      ),
    );
  }

  Future<void> _showStoreDialog(
    BuildContext context, {
    StoreOption? store,
  }) async {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(text: store?.name ?? '');
    final cityController = TextEditingController(text: store?.city ?? '');

    final saved =
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(store == null ? 'Add store' : 'Edit store'),
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameController,
                    decoration: const InputDecoration(labelText: 'Store name'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Required'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: cityController,
                    decoration: const InputDecoration(labelText: 'City'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () async {
                  if (!formKey.currentState!.validate()) {
                    return;
                  }
                  await ref
                      .read(groceryRepositoryProvider)
                      .saveStore(
                        storeId: store?.id,
                        name: nameController.text,
                        city: cityController.text,
                      );
                  if (dialogContext.mounted) {
                    Navigator.of(dialogContext).pop(true);
                  }
                },
                child: const Text('Save'),
              ),
            ],
          ),
        ) ??
        false;

    nameController.dispose();
    cityController.dispose();

    if (!mounted || !saved) {
      return;
    }

    ScaffoldMessenger.of(this.context).showSnackBar(
      SnackBar(
        content: Text(store == null ? 'Store added.' : 'Store updated.'),
      ),
    );
  }

  Future<void> _confirmDeleteItem(
    BuildContext context,
    GroceryCatalogItem item,
  ) async {
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('Delete ${item.label}?'),
            content: const Text(
              'This removes the item and any linked price entries or list rows from local storage.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirmed) {
      return;
    }

    await ref.read(groceryRepositoryProvider).deleteCatalogItem(item.id);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      this.context,
    ).showSnackBar(SnackBar(content: Text('${item.label} deleted.')));
  }

  Future<void> _confirmDeleteEntry(
    BuildContext context,
    GroceryEntryView entry,
  ) async {
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('Delete ${entry.label}?'),
            content: const Text(
              'This removes the saved price entry from local storage.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirmed) {
      return;
    }

    await ref.read(groceryRepositoryProvider).deletePriceEntry(entry.id);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      this.context,
    ).showSnackBar(SnackBar(content: Text('${entry.label} deleted.')));
  }

  Future<void> _confirmDeleteList(
    BuildContext context,
    GroceryListOverview list,
  ) async {
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('Delete ${list.title}?'),
            content: const Text(
              'This removes the grocery list and all its line items.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ??
        false;

    if (!confirmed) {
      return;
    }

    await ref.read(groceryRepositoryProvider).deleteGroceryList(list.id);
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('${list.title} deleted.')));
  }

  Future<void> _buyAgain(GroceryListOverview list) async {
    final newListId = await ref
        .read(groceryRepositoryProvider)
        .cloneGroceryList(list.id);
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${list.title} copied for a new trip.'),
        action: SnackBarAction(
          label: 'Open',
          onPressed: () => context.push('/grocery/budget?listId=$newListId'),
        ),
      ),
    );
  }
}

class _ActionPanel extends StatelessWidget {
  const _ActionPanel({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                height: 34,
                width: 34,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: theme.colorScheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(label, style: theme.textTheme.titleSmall)),
              const Icon(Icons.chevron_right, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

class _PriceSummary extends StatelessWidget {
  const _PriceSummary({required this.primary, required this.secondary});

  final String primary;
  final String secondary;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(primary, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 2),
          Text(
            secondary,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
