import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/app_page_layout.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../../core/widgets/section_heading.dart';
import '../application/grocery_providers.dart';
import '../domain/grocery_models.dart';

class GroceryEntryFormScreen extends ConsumerStatefulWidget {
  const GroceryEntryFormScreen({super.key, this.entryId});

  final String? entryId;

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
    if (widget.entryId != null) {
      final entry = ref.watch(groceryEntryByIdProvider(widget.entryId!));
      return Scaffold(
        appBar: AppBar(title: const Text('Edit price entry')),
        body: AsyncValueView(
          value: entry,
          data: (value) {
            _prefillFromEntry(value);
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
              onPickDate: _pickDate,
              onSave: _save,
            );
          },
        ),
      );
    }

    return Scaffold(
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
        onPickDate: _pickDate,
        onSave: _save,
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
    _prefilled = true;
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
      await ref
          .read(groceryRepositoryProvider)
          .savePriceEntry(
            entryId: widget.entryId,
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
      if (mounted) {
        Navigator.of(context).pop();
      }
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
    required this.onPickDate,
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
  final Future<void> Function() onPickDate;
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
              FilledButton(
                onPressed: isSaving ? null : onSave,
                child: Text(isSaving ? 'Saving...' : 'Save price entry'),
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
