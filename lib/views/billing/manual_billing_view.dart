import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'checkout_screen.dart';

class ManualBillingItemModel {
  final TextEditingController nameController = TextEditingController();
  final TextEditingController rateController = TextEditingController();
  final TextEditingController qtyController = TextEditingController(text: '1');
  final FocusNode nameFocusNode = FocusNode();
  final FocusNode rateFocusNode = FocusNode();
  final FocusNode qtyFocusNode = FocusNode();

  double get rate => double.tryParse(rateController.text) ?? 0;
  int get quantity => int.tryParse(qtyController.text) ?? 0;
  double get total => rate * quantity;

  void dispose() {
    nameController.dispose();
    rateController.dispose();
    qtyController.dispose();
    nameFocusNode.dispose();
    rateFocusNode.dispose();
    qtyFocusNode.dispose();
  }
}

/// Direct-entry billing, deliberately kept close to a familiar invoice grid.
/// Payment and checkout remain on the existing flow.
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
      if (mounted) item.rateFocusNode.requestFocus();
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
            'productName': item.nameController.text.trim(),
            'rate': item.rate,
            'quantity': item.quantity,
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
    final compact = screenWidth < 600;
    final horizontalPadding = screenWidth < 360 ? 16.0 : 20.0;
    return Scaffold(
      appBar: AppBar(centerTitle: true, title: const Text('Normal bill')),
      body: Column(
        children: [
          if (compact) ...[
            const _ManualBillCompactHeader(),
            Divider(color: scheme.outlineVariant, height: 1),
          ],
          if (!compact) ...[
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 14),
              child: Row(
                children: [
                  SizedBox(width: 36, child: Text('#')),
                  SizedBox(width: 12),
                  Expanded(flex: 5, child: Text('Product name')),
                  SizedBox(width: 12),
                  Expanded(flex: 4, child: Text('Rate (₹)')),
                  SizedBox(width: 12),
                  Expanded(flex: 3, child: Text('Qty')),
                  SizedBox(width: 12),
                  Expanded(flex: 3, child: Text('Total')),
                ],
              ),
            ),
            Divider(color: scheme.outlineVariant, height: 1),
          ],
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 8),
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
                  Divider(color: scheme.outlineVariant, height: 1),
                ],
                TextButton.icon(
                  onPressed: _addItem,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add item'),
                  style: TextButton.styleFrom(
                    foregroundColor: scheme.secondary,
                    padding: EdgeInsets.symmetric(vertical: compact ? 10 : 18),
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
            14,
            horizontalPadding,
            16,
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
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '₹${_grandTotal.toStringAsFixed(2)}',
                        maxLines: 1,
                        style:
                            Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  fontSize: screenWidth < 360 ? 20 : null,
                                ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: screenWidth < 360
                    ? 128
                    : screenWidth < 600
                        ? 148
                        : 168,
                height: 52,
                child: FilledButton(
                  onPressed: _isOpeningCheckout ? null : _beginCheckout,
                  child: _isOpeningCheckout
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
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

class _ManualBillCompactHeader extends StatelessWidget {
  const _ManualBillCompactHeader();

  @override
  Widget build(BuildContext context) {
    final labelStyle = Theme.of(context).textTheme.labelSmall;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      child: Row(
        children: [
          SizedBox(width: 16, child: Text('#', style: labelStyle)),
          const SizedBox(width: 4),
          Expanded(flex: 3, child: Text('Name', style: labelStyle)),
          const SizedBox(width: 4),
          Expanded(flex: 3, child: Text('Rate (₹)', style: labelStyle)),
          const SizedBox(width: 4),
          Expanded(flex: 2, child: Text('Qty', style: labelStyle)),
          const SizedBox(width: 4),
          Expanded(flex: 4, child: Text('Total', style: labelStyle)),
          const SizedBox(width: 28),
        ],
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

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 20,
        vertical: compact ? 6 : 16,
      ),
      child: Row(
        children: [
          SizedBox(
            width: compact ? 16 : 36,
            child: Text(
              '${index + 1}.',
              maxLines: 1,
              style: compact
                  ? Theme.of(context).textTheme.labelSmall
                  : Theme.of(context).textTheme.bodyLarge,
            ),
          ),
          SizedBox(width: compact ? 4 : 12),
          Expanded(
            flex: compact ? 3 : 5,
            child: TextField(
              controller: item.nameController,
              focusNode: item.nameFocusNode,
              textInputAction: TextInputAction.next,
              onEditingComplete: () => item.rateFocusNode.requestFocus(),
              style: TextStyle(fontSize: compact ? 12 : 16),
              decoration: InputDecoration(
                hintText: compact ? 'Name' : 'Product name',
                isDense: compact,
                contentPadding: compact
                    ? const EdgeInsets.symmetric(horizontal: 3, vertical: 9)
                    : null,
              ),
            ),
          ),
          SizedBox(width: compact ? 4 : 12),
          Expanded(
            flex: compact ? 3 : 4,
            child: TextField(
              controller: item.rateController,
              focusNode: item.rateFocusNode,
              onChanged: (_) => onChanged(),
              textInputAction: TextInputAction.next,
              onEditingComplete: () => item.qtyFocusNode.requestFocus(),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textAlign: compact ? TextAlign.center : TextAlign.start,
              style: TextStyle(fontSize: compact ? 12 : 16),
              decoration: InputDecoration(
                hintText: '0.00',
                isDense: compact,
                contentPadding: compact
                    ? const EdgeInsets.symmetric(horizontal: 2, vertical: 9)
                    : null,
              ),
            ),
          ),
          SizedBox(width: compact ? 4 : 12),
          Expanded(
            flex: compact ? 2 : 3,
            child: TextField(
              controller: item.qtyController,
              focusNode: item.qtyFocusNode,
              onChanged: (_) => onChanged(),
              textInputAction: TextInputAction.done,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: compact ? 12 : 16),
              decoration: InputDecoration(
                isDense: compact,
                contentPadding: compact
                    ? const EdgeInsets.symmetric(horizontal: 2, vertical: 9)
                    : null,
              ),
            ),
          ),
          SizedBox(width: compact ? 4 : 12),
          Expanded(
            flex: compact ? 4 : 3,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                '₹${item.total.toStringAsFixed(2)}',
                textAlign: TextAlign.right,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: scheme.secondary,
                      fontSize: compact ? 13 : null,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
          ),
          SizedBox(
            width: compact ? 28 : (canDelete ? 26 : 0),
            child: canDelete
                ? IconButton(
                    padding: EdgeInsets.zero,
                    constraints: BoxConstraints.tightFor(
                      width: compact ? 28 : 26,
                      height: compact ? 30 : 26,
                    ),
                    onPressed: onDelete,
                    icon: Icon(Icons.close_rounded,
                        size: compact ? 20 : 17, color: scheme.error),
                    tooltip: 'Remove item',
                  )
                : null,
          ),
        ],
      ),
    );
  }
}
