import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../utils/quantity_utils.dart';
import 'checkout_screen.dart';

class ManualBillingItemModel {
  final TextEditingController nameController = TextEditingController();
  final TextEditingController rateController = TextEditingController();
  final TextEditingController qtyController = TextEditingController(text: '1');
  final FocusNode nameFocusNode = FocusNode();
  final FocusNode rateFocusNode = FocusNode();
  final FocusNode qtyFocusNode = FocusNode();
  String unit = 'Piece';

  double get rate => double.tryParse(rateController.text) ?? 0;
  int get quantity => int.tryParse(qtyController.text) ?? 0;

  /// Small measure units (ML, Gram) are billed by pack price rather than
  /// multiplying e.g. 500 ML × ₹20.
  bool get isPackMeasureUnit => unit == 'ML' || unit == 'Gram';

  double get total => isPackMeasureUnit ? rate : rate * quantity;
  int get apiQuantity => isPackMeasureUnit ? 1 : quantity;

  String formattedProductName() {
    final name = nameController.text.trim();
    if (isPackMeasureUnit) {
      return name.isEmpty ? '$quantity $unit' : '$name ($quantity $unit)';
    }
    if (unit == 'Piece') return name;
    if (name.isEmpty) return unit;
    return '$name ($unit)';
  }

  void dispose() {
    nameController.dispose();
    rateController.dispose();
    qtyController.dispose();
    nameFocusNode.dispose();
    rateFocusNode.dispose();
    qtyFocusNode.dispose();
  }
}

/// Direct-entry billing with product name, rate, quantity, and unit selection.
class ManualBillingView extends StatefulWidget {
  const ManualBillingView({super.key});

  @override
  State<ManualBillingView> createState() => _ManualBillingViewState();
}

class _ManualBillingViewState extends State<ManualBillingView> {
  final List<ManualBillingItemModel> _items = [ManualBillingItemModel()];
  bool _isOpeningCheckout = false;

  @override
  void dispose() {
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  void _addItem() {
    final item = ManualBillingItemModel();
    setState(() => _items.add(item));
    // Wait until Flutter has inserted the new row before moving the keyboard
    // focus, otherwise typing can continue in the previous item by mistake.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) item.nameFocusNode.requestFocus();
    });
  }

  void _removeItem(int index) {
    if (_items.length <= 1) return;
    setState(() {
      _items[index].dispose();
      _items.removeAt(index);
    });
  }

  double get _grandTotal => _items.fold(0, (total, item) => total + item.total);

  Future<void> _beginCheckout() async {
    if (_isOpeningCheckout) return;
    final validItems = [
      for (final item in _items)
        if (item.rate > 0 && item.quantity > 0)
          {
            'productName': item.formattedProductName(),
            'rate': item.rate,
            'quantity': item.apiQuantity,
            'displayQuantity': item.quantity,
            'lineTotal': item.total,
            'unit': item.unit,
          },
    ];

    if (validItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Add at least one item with a valid rate and quantity.',
          ),
        ),
      );
      return;
    }

    setState(() => _isOpeningCheckout = true);
    final completed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CheckoutScreen(
          isManual: true,
          manualItems: validItems,
          manualTotal: _grandTotal,
        ),
      ),
    );
    if (!mounted) return;
    if (completed == true) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _isOpeningCheckout = false);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final compact = screenWidth < 680;
    final horizontalPadding = screenWidth < 360 ? 14.0 : 18.0;

    return Scaffold(
      appBar: AppBar(title: const Text('Manual bill')),
      body: Column(
        children: [
          if (!compact) ...[
            Container(
              color: scheme.surface,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: Row(
                children: [
                  const SizedBox(width: 32, child: Text('#')),
                  const SizedBox(width: 10),
                  const Expanded(flex: 4, child: Text('Product name')),
                  const SizedBox(width: 10),
                  const Expanded(flex: 2, child: Text('Rate (₹)')),
                  const SizedBox(width: 10),
                  const Expanded(flex: 2, child: Text('Qty')),
                  const SizedBox(width: 10),
                  const Expanded(flex: 2, child: Text('Unit')),
                  const SizedBox(width: 10),
                  const Expanded(
                    flex: 2,
                    child: Text('Total', textAlign: TextAlign.right),
                  ),
                  const SizedBox(width: 34),
                ],
              ),
            ),
            Divider(color: scheme.outlineVariant, height: 1),
          ],
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                compact ? 12 : 0,
                compact ? 12 : 0,
                compact ? 12 : 0,
                16,
              ),
              children: [
                for (var index = 0; index < _items.length; index++) ...[
                  _ManualBillLine(
                    index: index,
                    item: _items[index],
                    compact: compact,
                    canDelete: _items.length > 1,
                    onChanged: () => setState(() {}),
                    onDelete: () => _removeItem(index),
                  ),
                  if (!compact)
                    Divider(color: scheme.outlineVariant, height: 1)
                  else
                    const SizedBox(height: 10),
                ],
                const SizedBox(height: 4),
                Center(
                  child: OutlinedButton.icon(
                    onPressed: _addItem,
                    icon: Icon(Icons.add_rounded, color: scheme.primary),
                    label: Text(
                      'Add item',
                      style: TextStyle(color: scheme.primary),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            12,
            horizontalPadding,
            14,
          ),
          decoration: BoxDecoration(
            color: scheme.surface,
            border: Border(top: BorderSide(color: scheme.outlineVariant)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Grand total',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '₹${_grandTotal.toStringAsFixed(2)}',
                        maxLines: 1,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: screenWidth < 360 ? 132 : 160,
                height: 48,
                child: FilledButton(
                  onPressed: _isOpeningCheckout ? null : _beginCheckout,
                  child: _isOpeningCheckout
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: scheme.onPrimary,
                          ),
                        )
                      : const Text('Checkout'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ManualBillLine extends StatelessWidget {
  const _ManualBillLine({
    required this.index,
    required this.item,
    required this.compact,
    required this.canDelete,
    required this.onChanged,
    required this.onDelete,
  });

  final int index;
  final ManualBillingItemModel item;
  final bool compact;
  final bool canDelete;
  final VoidCallback onChanged;
  final VoidCallback onDelete;

  Widget _buildUnitDropdown(BuildContext context, {bool isDense = false}) {
    return DropdownButtonFormField<String>(
      initialValue: item.unit,
      isExpanded: true,
      isDense: isDense,
      decoration: InputDecoration(
        labelText: compact ? 'Unit' : null,
        isDense: isDense,
        contentPadding: EdgeInsets.symmetric(
          horizontal: isDense ? 10 : 12,
          vertical: isDense ? 10 : 12,
        ),
      ),
      items: productUnits
          .map(
            (unit) => DropdownMenuItem<String>(
              value: unit,
              child: Text(
                unit,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: compact ? 13 : 14),
              ),
            ),
          )
          .toList(growable: false),
      onChanged: (value) {
        if (value == null) return;
        item.unit = value;
        onChanged();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (compact) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    '${index + 1}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: scheme.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: item.nameController,
                    focusNode: item.nameFocusNode,
                    textInputAction: TextInputAction.next,
                    onEditingComplete: () => item.rateFocusNode.requestFocus(),
                    style: const TextStyle(fontSize: 14),
                    decoration: const InputDecoration(
                      hintText: 'Product name',
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.secondary,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    '₹${item.total.toStringAsFixed(2)}',
                    style: TextStyle(
                      color: scheme.onSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (canDelete) ...[
                  const SizedBox(width: 2),
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 30,
                      height: 30,
                    ),
                    onPressed: onDelete,
                    icon: Icon(
                      Icons.close_rounded,
                      size: 19,
                      color: scheme.error,
                    ),
                    tooltip: 'Remove item',
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  flex: 4,
                  child: TextField(
                    controller: item.rateController,
                    focusNode: item.rateFocusNode,
                    onChanged: (_) => onChanged(),
                    textInputAction: TextInputAction.next,
                    onEditingComplete: () => item.qtyFocusNode.requestFocus(),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    style: const TextStyle(fontSize: 14),
                    decoration: InputDecoration(
                      labelText: item.isPackMeasureUnit
                          ? 'Price (₹)'
                          : 'Rate (₹)',
                      hintText: '0.00',
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: item.qtyController,
                    focusNode: item.qtyFocusNode,
                    onChanged: (_) => onChanged(),
                    textInputAction: TextInputAction.done,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 14),
                    decoration: const InputDecoration(
                      labelText: 'Qty',
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 4,
                  child: _buildUnitDropdown(context, isDense: true),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Container(
      color: scheme.surface,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        children: [
          SizedBox(
            width: 32,
            child: Text(
              '${index + 1}.',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 4,
            child: TextField(
              controller: item.nameController,
              focusNode: item.nameFocusNode,
              textInputAction: TextInputAction.next,
              onEditingComplete: () => item.rateFocusNode.requestFocus(),
              decoration: const InputDecoration(
                hintText: 'Product name',
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: TextField(
              controller: item.rateController,
              focusNode: item.rateFocusNode,
              onChanged: (_) => onChanged(),
              textInputAction: TextInputAction.next,
              onEditingComplete: () => item.qtyFocusNode.requestFocus(),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                hintText: '0.00',
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: TextField(
              controller: item.qtyController,
              focusNode: item.qtyFocusNode,
              onChanged: (_) => onChanged(),
              textInputAction: TextInputAction.done,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              textAlign: TextAlign.center,
              decoration: const InputDecoration(isDense: true),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: _buildUnitDropdown(context, isDense: true),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                '₹${item.total.toStringAsFixed(2)}',
                textAlign: TextAlign.right,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: scheme.secondary,
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 28,
            child: canDelete
                ? IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 28,
                      height: 28,
                    ),
                    onPressed: onDelete,
                    icon: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: scheme.error,
                    ),
                    tooltip: 'Remove item',
                  )
                : null,
          ),
        ],
      ),
    );
  }
}
