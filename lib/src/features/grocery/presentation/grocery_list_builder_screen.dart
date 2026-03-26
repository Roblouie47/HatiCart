import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/app_page_layout.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../../core/widgets/section_heading.dart';
import '../application/grocery_providers.dart';
import '../domain/grocery_models.dart';

class GroceryListBuilderScreen extends ConsumerStatefulWidget {
  const GroceryListBuilderScreen({super.key});

  @override
  ConsumerState<GroceryListBuilderScreen> createState() =>
      _GroceryListBuilderScreenState();
}

class _GroceryListBuilderScreenState
    extends ConsumerState<GroceryListBuilderScreen> {
  final _titleController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  late final List<_DraftRow> _rows;

  int _rowSeed = 0;
  DateTime? _plannedDate;
  String? _plannedStoreId;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _rows = [_newDraftRow()];
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(groceryCatalogProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Build grocery list')),
      body: AsyncValueView(
        value: catalog,
        data: (data) {
          if (data.items.isEmpty) {
            return const AppPageLayout(
              topSafeArea: false,
              padding: EdgeInsets.fromLTRB(20, 12, 20, 32),
              children: [
                EmptyStateCard(
                  icon: Icons.inventory_2_outlined,
                  title: 'No tracked items yet',
                  message:
                      'Log a few grocery prices first so you can build estimated shopping lists.',
                ),
              ],
            );
          }

          return AppPageLayout(
            topSafeArea: false,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            header: const GradientHeader(
              title: 'Build a smarter grocery list',
              subtitle:
                  'Plan items, preferred stores, and quantities so HatiCart can estimate your total before you shop.',
            ),
            children: [
              Form(
                key: _formKey,
                child: Column(
                  children: [
                    const SectionHeading(
                      title: 'List details',
                      subtitle:
                          'Start with the basket name, date, and preferred store.',
                    ),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            TextFormField(
                              controller: _titleController,
                              decoration: const InputDecoration(
                                labelText: 'List title',
                                hintText: 'Weekend essentials',
                              ),
                              validator: (value) =>
                                  value == null || value.trim().isEmpty
                                  ? 'Title is required'
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<String>(
                              initialValue: _plannedStoreId,
                              decoration: const InputDecoration(
                                labelText: 'Preferred store',
                                helperText:
                                    'Optional default store for this list.',
                              ),
                              items: [
                                for (final store in data.stores)
                                  DropdownMenuItem<String>(
                                    value: store.id,
                                    child: Text(store.name),
                                  ),
                              ],
                              onChanged: (value) =>
                                  setState(() => _plannedStoreId = value),
                            ),
                            const SizedBox(height: 12),
                            InkWell(
                              onTap: _pickDate,
                              borderRadius: BorderRadius.circular(18),
                              child: InputDecorator(
                                decoration: const InputDecoration(
                                  labelText: 'Planned shopping date',
                                ),
                                child: Text(
                                  _plannedDate == null
                                      ? 'No date selected'
                                      : MaterialLocalizations.of(
                                          context,
                                        ).formatMediumDate(_plannedDate!),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    SectionHeading(
                      title: 'Items',
                      subtitle: 'Add each line you want in the basket.',
                      actionLabel: 'Add row',
                      onAction: () => setState(() => _rows.add(_newDraftRow())),
                    ),
                    for (var index = 0; index < _rows.length; index++) ...[
                      _DraftRowEditor(
                        key: ValueKey(_rows[index].rowId),
                        row: _rows[index],
                        items: data.items,
                        stores: data.stores,
                        onChanged: (row) => _rows[index] = row,
                        onDelete: _rows.length == 1
                            ? null
                            : () => setState(() => _rows.removeAt(index)),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            setState(() => _rows.add(_newDraftRow())),
                        icon: const Icon(Icons.add),
                        label: const Text('Add another item'),
                      ),
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _isSaving ? null : _save,
                      child: Text(
                        _isSaving ? 'Saving...' : 'Save grocery list',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _pickDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _plannedDate ?? DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (selected != null) {
      setState(() => _plannedDate = selected);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    if (_rows.any(
      (row) =>
          row.itemId == null ||
          row.quantity == null ||
          row.quantity! <= 0 ||
          (row.unit ?? '').trim().isEmpty,
    )) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Each row needs an item, valid quantity, and unit.'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      await ref
          .read(groceryRepositoryProvider)
          .saveGroceryList(
            title: _titleController.text,
            plannedDate: _plannedDate,
            plannedStoreId: _plannedStoreId,
            items: [
              for (final row in _rows)
                GroceryListDraftItem(
                  itemId: row.itemId!,
                  quantity: row.quantity!,
                  unit: row.unit,
                  preferredStoreId: row.preferredStoreId,
                  notes: row.notes,
                ),
            ],
          );
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not save list: $error')));
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  _DraftRow _newDraftRow() {
    final rowId = 'draft-row-${_rowSeed++}';
    return _DraftRow(rowId: rowId, quantity: 1, unit: 'pc');
  }
}

class _DraftRowEditor extends StatefulWidget {
  const _DraftRowEditor({
    super.key,
    required this.row,
    required this.items,
    required this.stores,
    required this.onChanged,
    this.onDelete,
  });

  final _DraftRow row;
  final List<GroceryCatalogItem> items;
  final List<StoreOption> stores;
  final ValueChanged<_DraftRow> onChanged;
  final VoidCallback? onDelete;

  @override
  State<_DraftRowEditor> createState() => _DraftRowEditorState();
}

class _DraftRowEditorState extends State<_DraftRowEditor> {
  late final TextEditingController _quantityController;
  late final TextEditingController _unitController;
  late final TextEditingController _notesController;

  @override
  void initState() {
    super.initState();
    _quantityController = TextEditingController(
      text: widget.row.quantity?.toString() ?? '1',
    );
    _unitController = TextEditingController(text: widget.row.unit ?? 'pc');
    _notesController = TextEditingController(text: widget.row.notes ?? '');
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _unitController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            DropdownButtonFormField<String>(
              initialValue: widget.row.itemId,
              decoration: const InputDecoration(labelText: 'Item'),
              items: [
                for (final item in widget.items)
                  DropdownMenuItem<String>(
                    value: item.id,
                    child: Text(
                      item.brand == null
                          ? item.name
                          : '${item.name} | ${item.brand}',
                    ),
                  ),
              ],
              onChanged: (value) =>
                  widget.onChanged(widget.row.copyWith(itemId: value)),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 520;
                if (compact) {
                  return Column(
                    children: [
                      TextFormField(
                        controller: _quantityController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Quantity',
                        ),
                        onChanged: (value) => widget.onChanged(
                          widget.row.copyWith(quantity: double.tryParse(value)),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _unitController,
                        decoration: const InputDecoration(labelText: 'Unit'),
                        onChanged: (value) =>
                            widget.onChanged(widget.row.copyWith(unit: value)),
                      ),
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _quantityController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Quantity',
                        ),
                        onChanged: (value) => widget.onChanged(
                          widget.row.copyWith(quantity: double.tryParse(value)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _unitController,
                        decoration: const InputDecoration(labelText: 'Unit'),
                        onChanged: (value) =>
                            widget.onChanged(widget.row.copyWith(unit: value)),
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: widget.row.preferredStoreId,
              decoration: const InputDecoration(labelText: 'Preferred store'),
              items: [
                for (final store in widget.stores)
                  DropdownMenuItem<String>(
                    value: store.id,
                    child: Text(store.name),
                  ),
              ],
              onChanged: (value) => widget.onChanged(
                widget.row.copyWith(preferredStoreId: value),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notesController,
              decoration: const InputDecoration(labelText: 'Notes'),
              onChanged: (value) =>
                  widget.onChanged(widget.row.copyWith(notes: value)),
            ),
            if (widget.onDelete != null) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: widget.onDelete,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Remove'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DraftRow {
  const _DraftRow({
    required this.rowId,
    this.itemId,
    this.quantity,
    this.unit,
    this.preferredStoreId,
    this.notes,
  });

  final String rowId;
  final String? itemId;
  final double? quantity;
  final String? unit;
  final String? preferredStoreId;
  final String? notes;

  _DraftRow copyWith({
    String? itemId,
    double? quantity,
    String? unit,
    String? preferredStoreId,
    String? notes,
  }) {
    return _DraftRow(
      rowId: rowId,
      itemId: itemId ?? this.itemId,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      preferredStoreId: preferredStoreId ?? this.preferredStoreId,
      notes: notes ?? this.notes,
    );
  }
}
