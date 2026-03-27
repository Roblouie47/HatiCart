import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/formatters/app_formatters.dart';
import '../../../core/widgets/app_page_layout.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../../core/widgets/receipt_summary_sheet.dart';
import '../../../core/widgets/section_heading.dart';
import '../../auth/application/auth_providers.dart';
import '../../groups/application/group_providers.dart';
import '../../groups/domain/group_models.dart';
import '../../onboarding/application/onboarding_flow_provider.dart';
import '../../onboarding/presentation/widgets/onboarding_guide.dart';
import '../application/grocery_providers.dart';
import '../domain/grocery_models.dart';
import '../domain/price_search_models.dart';
import 'philippines_price_search_screen.dart';

class GroceryEntryFormScreen extends ConsumerStatefulWidget {
  const GroceryEntryFormScreen({
    super.key,
    this.entryId,
    this.initialItemName,
    this.initialBrand,
    this.initialCategory,
    this.initialUnit,
    this.initialStoreName,
    this.initialShareCommunity = false,
  });

  final String? entryId;
  final String? initialItemName;
  final String? initialBrand;
  final String? initialCategory;
  final String? initialUnit;
  final String? initialStoreName;
  final bool initialShareCommunity;

  @override
  ConsumerState<GroceryEntryFormScreen> createState() =>
      _GroceryEntryFormScreenState();
}

class _GroceryEntryFormScreenState
    extends ConsumerState<GroceryEntryFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _itemNameController = TextEditingController();
  final _brandController = TextEditingController();
  final _categoryController = TextEditingController();
  final _quantityController = TextEditingController(text: '1');
  final _unitController = TextEditingController(text: 'pc');
  final _storeController = TextEditingController();
  final _priceController = TextEditingController();
  final _notesController = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  bool _isSaving = false;
  bool _prefilled = false;
  bool _initialValuesApplied = false;
  bool _shareWithCommunity = false;
  String? _selectedHouseholdGroupId;

  @override
  void initState() {
    super.initState();
    _shareWithCommunity = widget.initialShareCommunity;
  }

  @override
  void dispose() {
    _itemNameController.dispose();
    _brandController.dispose();
    _categoryController.dispose();
    _quantityController.dispose();
    _unitController.dispose();
    _storeController.dispose();
    _priceController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _prefillFromInitialValues();
    final groups = ref.watch(groupSummariesProvider).asData?.value ?? const [];
    final onlineProfile = ref.watch(currentOnlineProfileProvider);
    if (widget.entryId != null) {
      final entry = ref.watch(groceryEntryByIdProvider(widget.entryId!));
      return OnboardingRouteFrame(
        location: '/grocery/entry/edit',
        bottomPadding: 24,
        child: Scaffold(
          appBar: AppBar(title: const Text('Edit price entry')),
          body: AsyncValueView(
            value: entry,
            data: (value) {
              _prefillFromEntry(value);
              if (value != null && !value.canEdit) {
                return const AppPageLayout(
                  topSafeArea: false,
                  padding: EdgeInsets.fromLTRB(20, 12, 20, 32),
                  children: [
                    AppErrorState(
                      message:
                          'Price editing is disabled for members in this household.',
                    ),
                  ],
                );
              }
              return _FormBody(
                formKey: _formKey,
                itemNameController: _itemNameController,
                brandController: _brandController,
                categoryController: _categoryController,
                quantityController: _quantityController,
                unitController: _unitController,
                storeController: _storeController,
                priceController: _priceController,
                notesController: _notesController,
                selectedDate: _selectedDate,
                isSaving: _isSaving,
                selectedHouseholdGroupId: _selectedHouseholdGroupId,
                availableGroups: groups,
                lockHouseholdSelection: widget.entryId != null,
                showCommunityToggle: false,
                shareWithCommunity: false,
                onPickDate: _pickDate,
                onHouseholdChanged: (value) =>
                    setState(() => _selectedHouseholdGroupId = value),
                onToggleCommunity: (_) {},
                onSearchRanges: _lookUpRange,
                onSave: _save,
              );
            },
          ),
        ),
      );
    }

    return OnboardingRouteFrame(
      location: '/grocery/entry/new',
      bottomPadding: 24,
      child: Scaffold(
        appBar: AppBar(title: const Text('Add price entry')),
        body: _FormBody(
          formKey: _formKey,
          itemNameController: _itemNameController,
          brandController: _brandController,
          categoryController: _categoryController,
          quantityController: _quantityController,
          unitController: _unitController,
          storeController: _storeController,
          priceController: _priceController,
          notesController: _notesController,
          selectedDate: _selectedDate,
          isSaving: _isSaving,
          selectedHouseholdGroupId: _selectedHouseholdGroupId,
          availableGroups: groups,
          lockHouseholdSelection: false,
          showCommunityToggle: onlineProfile != null,
          shareWithCommunity: _shareWithCommunity,
          onPickDate: _pickDate,
          onHouseholdChanged: (value) =>
              setState(() => _selectedHouseholdGroupId = value),
          onToggleCommunity: (value) =>
              setState(() => _shareWithCommunity = value),
          onSearchRanges: _lookUpRange,
          onSave: _save,
        ),
      ),
    );
  }

  void _prefillFromEntry(GroceryEntryView? entry) {
    if (_prefilled || entry == null) {
      return;
    }
    _itemNameController.text = entry.itemName;
    _brandController.text = entry.brand ?? '';
    _categoryController.text = entry.category ?? '';
    _quantityController.text = entry.quantity.toString();
    _unitController.text = entry.unit ?? '';
    _storeController.text = entry.storeName;
    _priceController.text = entry.price.toStringAsFixed(2);
    _notesController.text = entry.notes ?? '';
    _selectedDate = entry.purchasedAt;
    _selectedHouseholdGroupId = entry.householdId;
    _prefilled = true;
  }

  void _prefillFromInitialValues() {
    if (_initialValuesApplied || widget.entryId != null) {
      return;
    }
    if ((widget.initialItemName ?? '').trim().isEmpty &&
        (widget.initialBrand ?? '').trim().isEmpty &&
        (widget.initialCategory ?? '').trim().isEmpty &&
        (widget.initialUnit ?? '').trim().isEmpty &&
        (widget.initialStoreName ?? '').trim().isEmpty) {
      _initialValuesApplied = true;
      return;
    }

    if ((widget.initialItemName ?? '').trim().isNotEmpty) {
      _itemNameController.text = widget.initialItemName!.trim();
    }
    if ((widget.initialBrand ?? '').trim().isNotEmpty) {
      _brandController.text = widget.initialBrand!.trim();
    }
    if ((widget.initialCategory ?? '').trim().isNotEmpty) {
      _categoryController.text = widget.initialCategory!.trim();
    }
    if ((widget.initialUnit ?? '').trim().isNotEmpty) {
      _unitController.text = widget.initialUnit!.trim();
    }
    if ((widget.initialStoreName ?? '').trim().isNotEmpty) {
      _storeController.text = widget.initialStoreName!.trim();
    }
    _initialValuesApplied = true;
  }

  Future<void> _pickDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (selected != null) {
      setState(() => _selectedDate = selected);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    setState(() => _isSaving = true);

    try {
      final savedId = await ref
          .read(groceryRepositoryProvider)
          .savePriceEntry(
            entryId: widget.entryId,
            householdGroupId: _selectedHouseholdGroupId,
            itemName: _itemNameController.text,
            brand: _brandController.text,
            category: _categoryController.text,
            quantity: double.parse(_quantityController.text),
            unit: _unitController.text,
            storeName: _storeController.text,
            price: double.parse(_priceController.text),
            purchasedAt: _selectedDate,
            notes: _notesController.text,
          );
      String? communityError;
      if (widget.entryId == null && _shareWithCommunity) {
        try {
          await ref
              .read(priceSearchRepositoryProvider)
              .submitCommunityContribution(
                productName: _itemNameController.text,
                brand: _brandController.text,
                category: _categoryController.text,
                storeName: _storeController.text,
                price: double.parse(_priceController.text),
                quantityValue: double.parse(_quantityController.text),
                quantityUnit: _unitController.text,
                purchasedAt: _selectedDate,
                notes: _notesController.text,
              );
        } catch (error) {
          communityError = error.toString();
        }
      }
      if (!mounted) {
        return;
      }
      final total = double.parse(_priceController.text);
      final quantity = double.parse(_quantityController.text);
      await showReceiptSummarySheet(
        context: context,
        title: widget.entryId == null ? 'Price saved' : 'Price updated',
        subtitle:
            '${_itemNameController.text.trim()} at ${_storeController.text.trim()}',
        totalLabel: 'Total paid',
        totalValue: AppFormatters.currency(total),
        lines: [
          ReceiptSummaryLine(
            label: 'Quantity',
            value:
                '${quantity.toStringAsFixed(quantity % 1 == 0 ? 0 : 1)} ${_unitController.text.trim()}',
          ),
          ReceiptSummaryLine(
            label: 'Unit price',
            value: AppFormatters.currency(total / quantity),
          ),
          ReceiptSummaryLine(
            label: 'Date',
            value: AppFormatters.date(_selectedDate),
          ),
        ],
        helperText: 'This price now updates comparisons and basket estimates.',
        shareText:
            'HatiCart grocery log\n${_itemNameController.text.trim()}\nStore: ${_storeController.text.trim()}\nTotal: ${AppFormatters.currency(total)}\nQuantity: ${quantity.toStringAsFixed(quantity % 1 == 0 ? 0 : 1)} ${_unitController.text.trim()}\nDate: ${AppFormatters.date(_selectedDate)}\nEntry ID: $savedId',
      );
      String? nextLocation;
      if (widget.entryId == null) {
        nextLocation = await ref
            .read(onboardingFlowProvider.notifier)
            .advanceForAction(OnboardingActionIds.savePrice);
      }
      if (communityError != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Saved locally. Community share failed: $communityError',
            ),
          ),
        );
      }
      if (!mounted) {
        return;
      }
      if (nextLocation != null && widget.entryId == null) {
        context.go(nextLocation);
        return;
      }
      Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not save entry: $error')));
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _lookUpRange() async {
    final result = await Navigator.of(context).push<PriceSearchSelection>(
      MaterialPageRoute(
        builder: (context) => PhilippinesPriceSearchScreen(
          selectionMode: true,
          initialQuery: _itemNameController.text.trim(),
        ),
      ),
    );
    if (result == null || !mounted) {
      return;
    }

    setState(() {
      _itemNameController.text = result.productName;
      if ((result.brand ?? '').trim().isNotEmpty) {
        _brandController.text = result.brand!.trim();
      }
      if ((result.category ?? '').trim().isNotEmpty) {
        _categoryController.text = result.category!.trim();
      }
      _quantityController.text = result.quantityValue % 1 == 0
          ? result.quantityValue.toStringAsFixed(0)
          : result.quantityValue.toStringAsFixed(2);
      _unitController.text = result.quantityUnit;
      if ((result.storeName ?? '').trim().isNotEmpty &&
          _storeController.text.trim().isEmpty) {
        _storeController.text = result.storeName!.trim();
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${result.sourceLabel ?? 'Price'} range loaded. Enter the exact price you paid.',
        ),
      ),
    );
  }
}

class _FormBody extends StatelessWidget {
  const _FormBody({
    required this.formKey,
    required this.itemNameController,
    required this.brandController,
    required this.categoryController,
    required this.quantityController,
    required this.unitController,
    required this.storeController,
    required this.priceController,
    required this.notesController,
    required this.selectedDate,
    required this.isSaving,
    required this.selectedHouseholdGroupId,
    required this.availableGroups,
    required this.lockHouseholdSelection,
    required this.showCommunityToggle,
    required this.shareWithCommunity,
    required this.onPickDate,
    required this.onHouseholdChanged,
    required this.onToggleCommunity,
    required this.onSearchRanges,
    required this.onSave,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController itemNameController;
  final TextEditingController brandController;
  final TextEditingController categoryController;
  final TextEditingController quantityController;
  final TextEditingController unitController;
  final TextEditingController storeController;
  final TextEditingController priceController;
  final TextEditingController notesController;
  final DateTime selectedDate;
  final bool isSaving;
  final String? selectedHouseholdGroupId;
  final List<GroupSummary> availableGroups;
  final bool lockHouseholdSelection;
  final bool showCommunityToggle;
  final bool shareWithCommunity;
  final Future<void> Function() onPickDate;
  final ValueChanged<String?> onHouseholdChanged;
  final ValueChanged<bool> onToggleCommunity;
  final Future<void> Function() onSearchRanges;
  final Future<void> Function() onSave;

  @override
  Widget build(BuildContext context) {
    return AppPageLayout(
      topSafeArea: false,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      header: const GradientHeader(
        title: 'Track what you actually paid',
        subtitle:
            'Capture real prices so HatiCart can compare stores, estimate future baskets, and surface price changes.',
      ),
      children: [
        Form(
          key: formKey,
          child: Column(
            children: [
              const SectionHeading(
                title: 'Item details',
                subtitle:
                    'Keep names clean and consistent for better comparisons later.',
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                          onPressed: onSearchRanges,
                          icon: const Icon(Icons.travel_explore_outlined),
                          label: const Text('Look up PH range'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: itemNameController,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Item name',
                          hintText: 'Jasmine Rice',
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Item name is required'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      if (availableGroups.isNotEmpty)
                        DropdownButtonFormField<String>(
                          initialValue: selectedHouseholdGroupId ?? '',
                          decoration: const InputDecoration(
                            labelText: 'Save to household',
                            helperText:
                                'Optional. Leave this on personal if the price is not shared.',
                          ),
                          items: [
                            const DropdownMenuItem<String>(
                              value: '',
                              child: Text('Personal only'),
                            ),
                            for (final group in availableGroups)
                              DropdownMenuItem<String>(
                                value: group.id,
                                child: Text(
                                  group.isCloud
                                      ? '${group.name} | Online'
                                      : group.name,
                                ),
                              ),
                          ],
                          onChanged: lockHouseholdSelection
                              ? null
                              : (value) => onHouseholdChanged(
                                  value == null || value.isEmpty ? null : value,
                                ),
                        ),
                      if (availableGroups.isNotEmpty)
                        const SizedBox(height: 12),
                      if (showCommunityToggle) ...[
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          value: shareWithCommunity,
                          onChanged: onToggleCommunity,
                          title: const Text('Share to community'),
                          subtitle: const Text(
                            'Adds this new price to the PH community source.',
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      TextFormField(
                        controller: brandController,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Brand',
                          hintText: 'Optional',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: categoryController,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Category',
                          hintText: 'Staples, Protein, Cleaning...',
                        ),
                      ),
                      const SizedBox(height: 14),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final category
                                in AppConstants.groceryCategories.take(6))
                              ActionChip(
                                label: Text(category),
                                onPressed: () =>
                                    categoryController.text = category,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const SectionHeading(
                title: 'Purchase details',
                subtitle:
                    'This is what powers store comparison and basket estimation.',
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final compact = constraints.maxWidth < 520;
                          if (compact) {
                            return Column(
                              children: [
                                _QuantityField(controller: quantityController),
                                const SizedBox(height: 12),
                                _UnitField(controller: unitController),
                              ],
                            );
                          }

                          return Row(
                            children: [
                              Expanded(
                                child: _QuantityField(
                                  controller: quantityController,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _UnitField(controller: unitController),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: storeController,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Store name',
                          hintText: 'Puregold Cubao',
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Store name is required'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: priceController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Price',
                          prefixText: 'PHP ',
                        ),
                        validator: (value) {
                          final parsed = double.tryParse(value ?? '');
                          if (parsed == null || parsed <= 0) {
                            return 'Enter a valid price';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: onPickDate,
                        borderRadius: BorderRadius.circular(18),
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Date purchased',
                          ),
                          child: Text(
                            MaterialLocalizations.of(
                              context,
                            ).formatMediumDate(selectedDate),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const SectionHeading(
                title: 'Notes',
                subtitle:
                    'Optional context helps you remember promos, bundles, or branch-specific prices.',
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: TextFormField(
                    controller: notesController,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Notes',
                      hintText:
                          'Promo, bulk pack, branch-specific pricing, etc.',
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              OnboardingTarget(
                targetId: OnboardingStepIds.groceryEntrySave,
                borderRadius: 20,
                child: FilledButton(
                  onPressed: isSaving ? null : onSave,
                  child: Text(isSaving ? 'Saving...' : 'Save price entry'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QuantityField extends StatelessWidget {
  const _QuantityField({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: const InputDecoration(labelText: 'Quantity'),
      validator: (value) {
        final parsed = double.tryParse(value ?? '');
        if (parsed == null || parsed <= 0) {
          return 'Enter a valid quantity';
        }
        return null;
      },
    );
  }
}

class _UnitField extends StatelessWidget {
  const _UnitField({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      decoration: const InputDecoration(labelText: 'Unit'),
      validator: (value) =>
          value == null || value.trim().isEmpty ? 'Unit is required' : null,
    );
  }
}
