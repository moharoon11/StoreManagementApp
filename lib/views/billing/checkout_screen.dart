import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../config/api_config.dart';
import '../../providers/app_provider.dart';
import '../../services/api_service.dart';
import '../../services/invoice_pdf_service.dart';
import '../../services/platform_capabilities.dart';
import '../../services/storage_service.dart';
import '../../services/whatsapp_invoice_share_service.dart';
import '../../utils/quantity_utils.dart';
import '../../utils/money_format.dart';
import '../../utils/date_time_format.dart';
import '../../utils/amount_range_input_formatter.dart';
import '../../widgets/ui_breakpoints.dart';
import '../../widgets/workspace_ui.dart';
import '../../widgets/cart_checkout.dart' show editCartQuantity;

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({
    super.key,
    this.isManual = false,
    this.manualItems,
    this.manualTotal,
  });

  final bool isManual;
  final List<Map<String, dynamic>>? manualItems;
  final double? manualTotal;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _mobileController = TextEditingController();
  final _nameFocus = FocusNode();
  final _mobileFocus = FocusNode();
  late final TextEditingController _amountReceivedController;
  final _discountController = TextEditingController();

  DateTime _invoiceDate = istNow();
  bool _isReceived = true;
  bool _isProcessing = false;
  _DiscountType _discountType = _DiscountType.amount;

  List<Map<String, dynamic>> _savedCustomers = const [];
  List<Map<String, dynamic>> _customerSuggestions = const [];
  bool _isSearchingCustomers = false;
  bool _suppressSuggestions = false;
  Timer? _customerSearchDebounce;

  static const _paidColor = Color(0xFF2E7D32);

  bool _isGenericManualName(String value) {
    final normalized = value.trim().toLowerCase();
    return normalized.isEmpty ||
        normalized == 'manual item' ||
        normalized == 'manualitem' ||
        normalized == 'item';
  }

  @override
  void initState() {
    super.initState();
    final total = widget.isManual
        ? widget.manualTotal ?? 0.0
        : Provider.of<AppProvider>(context, listen: false).cartTotal;
    _amountReceivedController =
        TextEditingController(text: total.toStringAsFixed(2));
    _nameFocus.addListener(_onCustomerFocusChanged);
    _mobileFocus.addListener(_onCustomerFocusChanged);
    _loadSavedCustomers();
  }

  @override
  void dispose() {
    _customerSearchDebounce?.cancel();
    _nameFocus
      ..removeListener(_onCustomerFocusChanged)
      ..dispose();
    _mobileFocus
      ..removeListener(_onCustomerFocusChanged)
      ..dispose();
    _nameController.dispose();
    _mobileController.dispose();
    _amountReceivedController.dispose();
    _discountController.dispose();
    super.dispose();
  }

  void _onCustomerFocusChanged() {
    if (!mounted) return;
    if (!_nameFocus.hasFocus && !_mobileFocus.hasFocus) {
      if (_customerSuggestions.isNotEmpty) {
        setState(() => _customerSuggestions = const []);
      }
      return;
    }
    if (_suppressSuggestions) return;
    final query = _nameFocus.hasFocus
        ? _nameController.text.trim()
        : _mobileController.text.trim();
    _updateCustomerSuggestions(query, allowRemote: false);
  }

  Future<void> _loadSavedCustomers({bool forceRefresh = false}) async {
    try {
      final res = await ApiService.getCached(
        ApiConfig.customers,
        queryParameters: const {'limit': '30'},
        ttl: const Duration(minutes: 2),
        forceRefresh: forceRefresh,
      );
      if (res is Map && res['success'] == true && res['data'] is List) {
        final items = (res['data'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        if (!mounted) return;
        setState(() => _savedCustomers = items);
      }
    } catch (_) {
      // Customer history is a convenience shortcut; checkout works without it.
    }
  }

  List<Map<String, dynamic>> _filterLocalCustomers(String query) {
    final trimmed = query.trim().toLowerCase();
    if (trimmed.isEmpty) return _savedCustomers.take(5).toList();
    final digits = trimmed.replaceAll(RegExp(r'\D'), '');
    return _savedCustomers.where((c) {
      final name = (c['customerName'] ?? '').toString().toLowerCase();
      final phone = (c['customerMobileNumber'] ?? '').toString().toLowerCase();
      final phoneDigits = phone.replaceAll(RegExp(r'\D'), '');
      return name.contains(trimmed) ||
          phone.contains(trimmed) ||
          (digits.isNotEmpty && phoneDigits.contains(digits));
    }).take(5).toList();
  }

  void _updateCustomerSuggestions(String query, {bool allowRemote = true}) {
    if (_suppressSuggestions) return;
    final localMatches = _filterLocalCustomers(query);
    setState(() => _customerSuggestions = localMatches);

    if (!allowRemote) return;
    _customerSearchDebounce?.cancel();
    final trimmed = query.trim();
    if (trimmed.length < 2) return;
    _customerSearchDebounce = Timer(const Duration(milliseconds: 280), () async {
      if (!mounted || _suppressSuggestions) return;
      setState(() => _isSearchingCustomers = true);
      try {
        final res = await ApiService.get(
          ApiConfig.customers,
          queryParameters: {'search': trimmed, 'limit': '8'},
        );
        if (!mounted || _suppressSuggestions) return;
        if (res is Map && res['success'] == true && res['data'] is List) {
          final remote = (res['data'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          setState(() => _customerSuggestions = remote.take(5).toList());
        }
      } catch (_) {
        // Keep local matches if the network call fails.
      } finally {
        if (mounted) setState(() => _isSearchingCustomers = false);
      }
    });
  }

  void _applyCustomer(Map<String, dynamic> customer) {
    final name = (customer['customerName'] ?? '').toString().trim();
    final rawMobile = (customer['customerMobileNumber'] ?? '').toString().trim();
    final digits = rawMobile.replaceAll(RegExp(r'\D'), '');
    final mobile = digits.length > 10 ? digits.substring(digits.length - 10) : digits;
    _suppressSuggestions = true;
    _customerSearchDebounce?.cancel();
    setState(() {
      _nameController.text = name;
      _mobileController.text = mobile;
      _customerSuggestions = const [];
    });
    FocusScope.of(context).unfocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _suppressSuggestions = false;
    });
  }

  void _clearCustomer() {
    _customerSearchDebounce?.cancel();
    _suppressSuggestions = true;
    setState(() {
      _nameController.clear();
      _mobileController.clear();
      _customerSuggestions = const [];
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _suppressSuggestions = false;
    });
  }

  Future<void> _openCustomerPicker() async {
    if (_savedCustomers.isEmpty) {
      await _loadSavedCustomers(forceRefresh: true);
    }
    if (!mounted) return;
    final selected = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _CustomerPickerSheet(
        initialCustomers: _savedCustomers,
      ),
    );
    if (selected != null && mounted) {
      _applyCustomer(selected);
    }
  }

  double get _grandTotalValue => widget.isManual
      ? widget.manualTotal ?? 0.0
      : Provider.of<AppProvider>(context, listen: false).cartTotal;

  double _enteredAmountFor(double grandTotal) {
    final rawAmount = _amountReceivedController.text.trim();
    if (rawAmount.isEmpty) return 0.0;
    return double.tryParse(rawAmount) ?? 0.0;
  }

  double get _discountInput =>
      double.tryParse(_discountController.text.trim()) ?? 0;

  double _discountAmountFor(double subtotal) {
    final value = _discountInput;
    if (_discountType == _DiscountType.percentage) {
      return (subtotal * (value / 100)).clamp(0.0, subtotal).toDouble();
    }
    return value.clamp(0.0, subtotal).toDouble();
  }

  double get _payableTotal =>
      (_grandTotalValue - _discountAmountFor(_grandTotalValue))
          .clamp(0.0, double.infinity)
          .toDouble();

  void _syncReceivedStateFromAmount() {
    final grandTotal = _payableTotal;
    final enteredAmount = _enteredAmountFor(grandTotal);
    final shouldMarkReceived = enteredAmount >= grandTotal && grandTotal > 0;
    if (_isReceived != shouldMarkReceived) {
      setState(() => _isReceived = shouldMarkReceived);
    } else {
      setState(() {});
    }
  }

  Map<String, dynamic> _decorateManualInvoiceResponse(
    Map<String, dynamic> invoice,
  ) {
    if (!widget.isManual) return invoice;

    final manualItems = widget.manualItems ?? const <Map<String, dynamic>>[];
    final responseItems = (invoice['items'] as List?) ?? const [];
    if (responseItems.isEmpty) return invoice;

    final mergedItems = <Map<String, dynamic>>[];
    for (var index = 0; index < responseItems.length; index++) {
      final responseItem =
          Map<String, dynamic>.from(responseItems[index] as Map);
      final sourceItem = index < manualItems.length
          ? manualItems[index]
          : const <String, dynamic>{};
      final productName = (responseItem['productName'] ?? '').toString().trim();
      final fallbackName = (sourceItem['productName'] ?? '').toString().trim();
      final rate = (responseItem['sellingPrice'] as num?)?.toDouble() ??
          (sourceItem['rate'] as num?)?.toDouble() ??
          0.0;
      final quantity = quantityValue(
        responseItem['quantity'] ?? sourceItem['quantity'] ?? 0,
      );
      mergedItems.add({
        ...responseItem,
        'productName': !_isGenericManualName(productName)
            ? productName
            : (fallbackName.isNotEmpty
                ? fallbackName
                : 'Manual item ${index + 1}'),
        'sellingPrice': rate,
        'quantity': quantity,
        'total':
            (responseItem['total'] as num?)?.toDouble() ?? (rate * quantity),
      });
    }

    return {
      ...invoice,
      'items': mergedItems,
    };
  }

  void _onToggleReceived(bool value) {
    final grandTotal = _payableTotal;
    setState(() {
      _isReceived = value;
      _amountReceivedController.text =
          value ? grandTotal.toStringAsFixed(2) : '0.00';
    });
  }

  Future<void> _completeCheckout() async {
    if (!(_formKey.currentState?.validate() ?? false) || _isProcessing) {
      return;
    }

    setState(() => _isProcessing = true);
    final messenger = ScaffoldMessenger.of(context);
    final provider = context.read<AppProvider>();
    final errorColor = Theme.of(context).colorScheme.error;

    try {
      final customerName = _nameController.text.trim();
      // A name is optional for the cashier. The hosted API currently rejects
      // an empty value, so retain the familiar walk-in-customer default when
      // the field is left blank.
      final resolvedCustomerName =
          customerName.isEmpty ? 'Walk-in customer' : customerName;
      final customerMobile = _mobileController.text.trim();
      final invoiceDate = DateFormat('yyyy-MM-dd').format(_invoiceDate);
      final subtotal = _grandTotalValue;
      final discountAmount = _discountAmountFor(subtotal);
      final grandTotal =
          (subtotal - discountAmount).clamp(0.0, double.infinity).toDouble();
      final enteredAmount = _enteredAmountFor(grandTotal);
      // The server treats a fully-received invoice as exactly paid. Sending a
      // stale or manually edited amount while this switch is on can cause its
      // payment validation to reject an otherwise valid manual bill.
      final amountReceived = _isReceived
          ? grandTotal
          : enteredAmount.clamp(0.0, grandTotal).toDouble();

      late final Map<String, dynamic> response;
      if (widget.isManual) {
        // Send a fresh, strongly typed payload rather than forwarding dynamic
        // UI values. The API expects a decimal rate and whole-item quantity.
        final manualItems = [
          for (final item
              in widget.manualItems ?? const <Map<String, dynamic>>[])
            if ((item['rate'] as num?) != null &&
                (item['rate'] as num) > 0 &&
                quantityValue(item['quantity']) > 0)
              {
                'productName': (item['productName'] ?? '').toString().trim(),
                'rate': (item['rate'] as num).toDouble(),
                'quantity': quantityValue(item['quantity']).round(),
              },
        ];
        response = await ApiService.post(ApiConfig.manualCheckout, {
          'customerName': resolvedCustomerName,
          'customerMobileNumber': customerMobile,
          'isReceived': _isReceived,
          'amountReceived': amountReceived,
          'discountType': _discountType.apiValue,
          'discountValue': _discountInput,
          'invoiceDate': invoiceDate,
          'items': manualItems,
        });
      } else {
        final items = provider.cartItems.values.map((item) {
          return {
            'productId': item['product']['id'],
            'quantity': item['quantity'],
          };
        }).toList();

        response = await ApiService.post(ApiConfig.checkout, {
          'customerName': resolvedCustomerName,
          'customerMobileNumber': customerMobile,
          'isReceived': _isReceived,
          'amountReceived': amountReceived,
          'discountType': _discountType.apiValue,
          'discountValue': _discountInput,
          'invoiceDate': invoiceDate,
          'items': items,
        });
      }

      if (response['success'] == true) {
        final invoice = response['data'];
        if (invoice is Map && invoice['createdAt'] != null) {
          ApiTimeConfig.calibrateFromServerNow(invoice['createdAt']);
          await StorageService.saveServerNowOffsetMinutes(
            ApiTimeConfig.serverNowOffset.inMinutes,
          );
        }
        if (invoice is Map && invoice['id'] is num) {
          await StorageService.saveInvoiceDiscount(
            (invoice['id'] as num).toInt(),
            {
              'subtotal': subtotal,
              'grandTotal': grandTotal,
              'discountType': _discountType.apiValue,
              'discountValue': _discountInput,
              'discountAmount': discountAmount,
            },
          );
        }
        if (!widget.isManual) {
          provider.clearCart();
        }
        if (!mounted) return;
        final navigator = Navigator.of(context);
        final responseInvoice = invoice is Map
            ? {
                ...Map<String, dynamic>.from(invoice),
                'subtotal': subtotal,
                'grandTotal': grandTotal,
                'discountType': _discountType.apiValue,
                'discountValue': _discountInput,
                'discountAmount': discountAmount,
              }
            : invoice;
        await _showInvoiceSuccessDialog(
          context,
          responseInvoice is Map
              ? _decorateManualInvoiceResponse(
                  Map<String, dynamic>.from(responseInvoice))
              : responseInvoice,
          _invoiceDate,
        );
        if (!mounted) return;
        navigator.pop(widget.isManual ? true : null);
      } else {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              (response['message'] ?? 'Checkout failed.').toString(),
            ),
          ),
        );
      }
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Checkout error: ${e.toString().replaceAll('Exception: ', '')}',
          ),
          backgroundColor: errorColor,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  List<_PreviewLine> _previewLines(AppProvider provider) {
    if (widget.isManual) {
      final items = widget.manualItems ?? const <Map<String, dynamic>>[];
      return items.asMap().entries.map((entry) {
        final item = entry.value;
        final qty = quantityValue(item['quantity'] ?? item['qty']);
        final price = (item['rate'] as num?)?.toDouble() ??
            (item['price'] as num?)?.toDouble() ??
            0.0;
        final productName = (item['productName'] ?? '').toString().trim();
        return _PreviewLine(
          title: productName.isEmpty ? 'Item ${entry.key + 1}' : productName,
          quantity: qty,
          unit: '',
          price: price,
        );
      }).toList();
    }

    return provider.cartItems.values.map((item) {
      final product = Map<String, dynamic>.from(item['product'] as Map);
      return _PreviewLine(
        title: (product['name'] ?? 'Product').toString(),
        quantity: quantityValue(item['quantity']),
        unit: productUnit(product),
        price: (product['sellingPrice'] as num?)?.toDouble() ?? 0.0,
        productId: product['id'] as int?,
      );
    }).toList();
  }

  Future<void> _editPreviewLineQuantity(_PreviewLine line) async {
    final productId = line.productId;
    if (productId == null) return;
    final provider = context.read<AppProvider>();
    final cartItem = provider.cartItems[productId];
    if (cartItem == null) return;
    final product = Map<String, dynamic>.from(cartItem['product'] as Map);
    await editCartQuantity(context, provider, product, line.quantity);
  }

  Future<void> _showInvoiceSuccessDialog(
    BuildContext context,
    dynamic invoice,
    DateTime invoiceDate,
  ) async {
    final invoiceId = invoice['id'] as int;
    final pdfFilename = 'Invoice_${invoice['invoiceNumber']}.pdf';

    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (pageContext) {
          final scheme = Theme.of(pageContext).colorScheme;
          return Scaffold(
            appBar: AppBar(
              title: const Text('Invoice created'),
            ),
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: scheme.outlineVariant),
                        ),
                        child: Column(
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: scheme.secondary.withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.check_circle_rounded,
                                color: scheme.secondary,
                                size: 32,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Checkout completed',
                              style: Theme.of(pageContext).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 18),
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: scheme.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: scheme.outlineVariant),
                              ),
                              child: Column(
                                children: [
                                  _InvoiceMetaRow(
                                    label: 'Invoice number',
                                    value: '${invoice['invoiceNumber']}',
                                  ),
                                  const SizedBox(height: 8),
                                  _InvoiceMetaRow(
                                    label: 'Invoice date',
                                    value: DateFormat('dd MMM yyyy')
                                        .format(invoiceDate),
                                  ),
                                  const SizedBox(height: 8),
                                  _InvoiceMetaRow(
                                    label: 'Grand total',
                                    value: '₹${invoice['grandTotal']}',
                                    accent: scheme.primary,
                                  ),
                                  if (((invoice['discountAmount'] as num?)
                                              ?.toDouble() ??
                                          0) >
                                      0) ...[
                                    const SizedBox(height: 8),
                                    _InvoiceMetaRow(
                                      label:
                                          invoice['discountType'] == 'PERCENTAGE'
                                              ? 'Discount (${invoice['discountValue']}%)'
                                              : 'Discount',
                                      value: '-₹${invoice['discountAmount']}',
                                      accent: scheme.secondary,
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  _InvoiceMetaRow(
                                    label: 'Balance due',
                                    value: '₹${invoice['balanceDue'] ?? '0.00'}',
                                    accent: ((invoice['balanceDue'] as num?)
                                                ?.toDouble() ??
                                            0) >
                                        0
                                        ? scheme.error
                                        : scheme.secondary,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              alignment: WrapAlignment.center,
                              children: [
                                _InvoiceActionButton(
                                  icon: Icons.picture_as_pdf_outlined,
                                  label: 'Save PDF',
                                  color: scheme.error,
                                  onTap: () async {
                                    try {
                                      final bytes =
                                          await InvoicePdfService.fetch(
                                              invoiceId);
                                      final wasSaved =
                                          await InvoicePdfService.save(
                                        bytes,
                                        pdfFilename,
                                      );
                                      if (pageContext.mounted && wasSaved) {
                                        ScaffoldMessenger.of(pageContext)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              PlatformCapabilities.isDesktop
                                                  ? 'PDF saved locally.'
                                                  : 'PDF saved successfully.',
                                            ),
                                          ),
                                        );
                                      }
                                    } catch (e) {
                                      if (pageContext.mounted) {
                                        ScaffoldMessenger.of(pageContext)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text('Error saving PDF: $e'),
                                          ),
                                        );
                                      }
                                    }
                                  },
                                ),
                                _InvoiceActionButton(
                                  icon:
                                      PlatformCapabilities.opensPdfInsteadOfShare
                                          ? Icons.open_in_new_rounded
                                          : Icons.share_outlined,
                                  label: PlatformCapabilities
                                          .opensPdfInsteadOfShare
                                      ? 'Open PDF'
                                      : 'Share',
                                  color: scheme.secondary,
                                  onTap: () async {
                                    try {
                                      final bytes =
                                          await InvoicePdfService.fetch(
                                              invoiceId);
                                      await Printing.sharePdf(
                                        bytes: bytes,
                                        filename: pdfFilename,
                                        subject:
                                            'Invoice ${invoice['invoiceNumber']}',
                                        body:
                                            'Invoice #${invoice['invoiceNumber']} - Total: ₹${invoice['grandTotal']}',
                                      );
                                    } catch (e) {
                                      if (pageContext.mounted) {
                                        ScaffoldMessenger.of(pageContext)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              PlatformCapabilities
                                                      .opensPdfInsteadOfShare
                                                  ? 'Error opening PDF: $e'
                                                  : 'Error sharing PDF: $e',
                                            ),
                                          ),
                                        );
                                      }
                                    }
                                  },
                                ),
                                _InvoiceActionButton(
                                  icon: Icons.chat_rounded,
                                  label: 'WhatsApp customer',
                                  color: const Color(0xFF25D366),
                                  onTap: () async {
                                    try {
                                      final bytes = await InvoicePdfService.fetch(invoiceId);
                                      await WhatsAppInvoiceShareService.share(
                                        bytes: bytes,
                                        filename: pdfFilename,
                                        invoiceNumber: '${invoice['invoiceNumber']}',
                                        customerPhone: '${invoice['customerMobileNumber'] ?? _mobileController.text}',
                                        total: '₹${invoice['grandTotal']}',
                                      );
                                    } catch (e) {
                                      if (pageContext.mounted) {
                                        ScaffoldMessenger.of(pageContext).showSnackBar(
                                          SnackBar(content: Text('Could not share invoice: $e')),
                                        );
                                      }
                                    }
                                  },
                                ),
                                _InvoiceActionButton(
                                  icon: Icons.print_outlined,
                                  label: 'Print',
                                  color: scheme.primary,
                                  onTap: () async {
                                    try {
                                      final bytes =
                                          await InvoicePdfService.fetch(
                                              invoiceId);
                                      await Printing.layoutPdf(
                                        onLayout: (format) async => bytes,
                                        name: pdfFilename,
                                      );
                                    } catch (e) {
                                      if (pageContext.mounted) {
                                        ScaffoldMessenger.of(pageContext)
                                            .showSnackBar(
                                          SnackBar(
                                            content:
                                                Text('Error printing PDF: $e'),
                                          ),
                                        );
                                      }
                                    }
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            bottomNavigationBar: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: SizedBox(
                  height: 48,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(pageContext),
                    child: const Text('Done'),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final lines = _previewLines(provider);
    final subtotal = _grandTotalValue;
    final discountAmount = _discountAmountFor(subtotal);
    final grandTotal =
        (subtotal - discountAmount).clamp(0.0, double.infinity).toDouble();
    final amountReceived = _enteredAmountFor(grandTotal);
    final balanceDue = (grandTotal - amountReceived).clamp(
      0.0,
      double.infinity,
    );
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 940;
    final compact = width < Ui.compactMax;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isManual ? 'Manual checkout' : 'Checkout'),
      ),
      body: WorkspaceBackdrop(
        child: WorkspacePage(
          child: lines.isEmpty
              ? const EmptyCanvas(
                  icon: Icons.shopping_bag_outlined,
                  title: 'Nothing to check out',
                  detail:
                      'Add products or manual bill lines before opening checkout.',
                )
              : Form(
                  key: _formKey,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final details = _CheckoutDetailsPanel(
                        nameController: _nameController,
                        mobileController: _mobileController,
                        nameFocus: _nameFocus,
                        mobileFocus: _mobileFocus,
                        customerSuggestions: _customerSuggestions,
                        isSearchingCustomers: _isSearchingCustomers,
                        onCustomerQueryChanged: _updateCustomerSuggestions,
                        onSelectCustomer: _applyCustomer,
                        onClearCustomer: _clearCustomer,
                        onOpenCustomerPicker: _openCustomerPicker,
                        amountReceivedController: _amountReceivedController,
                        invoiceDate: _invoiceDate,
                        isReceived: _isReceived,
                        paidColor: _paidColor,
                        grandTotal: grandTotal,
                        subtotal: subtotal,
                        discountAmount: discountAmount,
                        discountController: _discountController,
                        discountType: _discountType,
                        balanceDue: balanceDue,
                        onToggleReceived: _onToggleReceived,
                        onAmountChanged: _syncReceivedStateFromAmount,
                        onDiscountChanged: () {
                          setState(() {
                            final payable = _payableTotal;
                            if (_isReceived ||
                                _enteredAmountFor(payable) > payable) {
                              _amountReceivedController.text =
                                  payable.toStringAsFixed(2);
                            }
                          });
                        },
                        onDiscountTypeChanged: (type) => setState(() {
                          _discountType = type;
                          _discountController.clear();
                          if (_isReceived) {
                            _amountReceivedController.text =
                                _payableTotal.toStringAsFixed(2);
                          }
                        }),
                      );

                      final review = _CheckoutReviewPanel(
                        lines: lines,
                        grandTotal: grandTotal,
                        onEditQuantity:
                            widget.isManual ? null : _editPreviewLineQuantity,
                      );

                      final summary = compact
                          ? Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                StatusPill(
                                  label: '${lines.length} lines',
                                  color: scheme.primary,
                                ),
                                StatusPill(
                                  label:
                                      '₹${grandTotal.toStringAsFixed(0)} total',
                                  color: scheme.secondary,
                                ),
                                StatusPill(
                                  label: balanceDue > 0
                                      ? '₹${balanceDue.toStringAsFixed(0)} due'
                                      : 'Fully received',
                                  color: balanceDue > 0
                                      ? scheme.error
                                      : _paidColor,
                                ),
                              ],
                            )
                          : AdaptiveWrapGrid(
                              minItemWidth: 180,
                              children: [
                                StatTile(
                                  label: 'Bill lines',
                                  value: '${lines.length}',
                                  icon: Icons.receipt_long_outlined,
                                  color: scheme.primary,
                                  note: widget.isManual
                                      ? 'Manual entries prepared for billing'
                                      : 'Products in the current checkout',
                                ),
                                StatTile(
                                  label: 'Grand total',
                                  value: '₹${formatMoney(grandTotal)}',
                                  icon: Icons.payments_outlined,
                                  color: scheme.secondary,
                                  note: discountAmount > 0
                                      ? '₹${formatMoney(discountAmount)} discount applied'
                                      : 'Current bill amount',
                                ),
                                StatTile(
                                  label: 'Balance due',
                                  value: '₹${formatMoney(balanceDue)}',
                                  icon: Icons.account_balance_wallet_outlined,
                                  color: balanceDue > 0
                                      ? scheme.error
                                      : _paidColor,
                                  note: balanceDue > 0
                                      ? 'Outstanding after this checkout'
                                      : 'Marked as fully received',
                                ),
                              ],
                            );

                      return ListView(
                        children: [
                          PageIntro(
                            eyebrow:
                                widget.isManual ? 'Manual bill' : 'Checkout',
                            title: compact
                                ? 'Complete the sale'
                                : 'Review payment and complete the sale',
                            description: compact
                                ? 'Confirm the customer, payment, and bill items before saving the invoice.'
                                : 'Customer details, payment receipt, and invoice items are grouped into a calmer layout so the last step feels quick instead of cramped.',
                          ),
                          SizedBox(height: compact ? 12 : 16),
                          summary,
                          SizedBox(height: compact ? 12 : 16),
                          if (wide && constraints.maxWidth >= 880)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: details),
                                const SizedBox(width: 16),
                                Expanded(child: review),
                              ],
                            )
                          else ...[
                            details,
                            const SizedBox(height: 16),
                            review,
                          ],
                          SizedBox(height: compact ? 12 : 18),
                        ],
                      );
                    },
                  ),
                ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.surface,
            border: Border(top: BorderSide(color: scheme.outlineVariant)),
            boxShadow: [
              BoxShadow(
                color: scheme.shadow.withValues(alpha: .05),
                blurRadius: 16,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              compact ? 14 : 18,
              12,
              compact ? 14 : 18,
              compact ? 12 : 14,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final narrow = constraints.maxWidth < 560;
                final summary = _CheckoutBottomSummary(
                  grandTotal: grandTotal,
                  balanceDue: balanceDue,
                );

                final action = SizedBox(
                  width: narrow ? double.infinity : 230,
                  child: FilledButton.icon(
                    onPressed: _isProcessing || lines.isEmpty
                        ? null
                        : _completeCheckout,
                    icon: _isProcessing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(
                            Icons.check_circle_outline_rounded,
                            size: 18,
                          ),
                    label: Text(
                      _isProcessing ? 'Processing...' : 'Complete checkout',
                    ),
                  ),
                );

                if (narrow) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [summary, const SizedBox(height: 12), action],
                  );
                }

                return Row(
                  children: [
                    Expanded(child: summary),
                    const SizedBox(width: 16),
                    action,
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

enum _DiscountType {
  amount('AMOUNT'),
  percentage('PERCENTAGE');

  const _DiscountType(this.apiValue);
  final String apiValue;
}

class _PreviewLine {
  const _PreviewLine({
    required this.title,
    required this.quantity,
    required this.unit,
    required this.price,
    this.productId,
  });

  final String title;
  final double quantity;
  final String unit;
  final double price;
  final int? productId;

  double get total => quantity * price;
}

class _CheckoutDetailsPanel extends StatelessWidget {
  const _CheckoutDetailsPanel({
    required this.nameController,
    required this.mobileController,
    required this.nameFocus,
    required this.mobileFocus,
    required this.customerSuggestions,
    required this.isSearchingCustomers,
    required this.onCustomerQueryChanged,
    required this.onSelectCustomer,
    required this.onClearCustomer,
    required this.onOpenCustomerPicker,
    required this.amountReceivedController,
    required this.invoiceDate,
    required this.isReceived,
    required this.paidColor,
    required this.grandTotal,
    required this.subtotal,
    required this.discountAmount,
    required this.discountController,
    required this.discountType,
    required this.balanceDue,
    required this.onToggleReceived,
    required this.onAmountChanged,
    required this.onDiscountChanged,
    required this.onDiscountTypeChanged,
  });

  final TextEditingController nameController;
  final TextEditingController mobileController;
  final FocusNode nameFocus;
  final FocusNode mobileFocus;
  final List<Map<String, dynamic>> customerSuggestions;
  final bool isSearchingCustomers;
  final ValueChanged<String> onCustomerQueryChanged;
  final ValueChanged<Map<String, dynamic>> onSelectCustomer;
  final VoidCallback onClearCustomer;
  final VoidCallback onOpenCustomerPicker;
  final TextEditingController amountReceivedController;
  final DateTime invoiceDate;
  final bool isReceived;
  final Color paidColor;
  final double grandTotal;
  final double subtotal;
  final double discountAmount;
  final TextEditingController discountController;
  final _DiscountType discountType;
  final double balanceDue;
  final ValueChanged<bool> onToggleReceived;
  final VoidCallback onAmountChanged;
  final VoidCallback onDiscountChanged;
  final ValueChanged<_DiscountType> onDiscountTypeChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        SectionPanel(
          title: 'Customer details',
          subtitle: 'Customer info for today\'s sale.',
          action: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (nameController.text.isNotEmpty ||
                  mobileController.text.isNotEmpty)
                IconButton(
                  tooltip: 'Clear customer',
                  visualDensity: VisualDensity.compact,
                  onPressed: onClearCustomer,
                  icon: Icon(
                    Icons.clear_rounded,
                    size: 18,
                    color: scheme.error,
                  ),
                ),
              TextButton.icon(
                onPressed: onOpenCustomerPicker,
                icon: const Icon(Icons.contacts_outlined, size: 18),
                label: const Text('Saved'),
              ),
            ],
          ),
          child: Column(
            children: [
              TextFormField(
                controller: nameController,
                focusNode: nameFocus,
                textCapitalization: TextCapitalization.words,
                onChanged: onCustomerQueryChanged,
                decoration: InputDecoration(
                  labelText: 'Customer name (optional)',
                  prefixIcon: const Icon(Icons.person_outline_rounded),
                  suffixIcon: nameController.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear name',
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            nameController.clear();
                            onCustomerQueryChanged(
                              mobileController.text.trim(),
                            );
                          },
                        ),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: mobileController,
                focusNode: mobileFocus,
                maxLength: 10,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                onChanged: onCustomerQueryChanged,
                decoration: InputDecoration(
                  labelText: 'Customer mobile number',
                  hintText: '10-digit mobile number',
                  prefixIcon: const Icon(Icons.phone_outlined),
                  counterText: '',
                  suffixIcon: isSearchingCustomers
                      ? const Padding(
                          padding: EdgeInsets.all(14),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : mobileController.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear mobile number',
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                mobileController.clear();
                                onCustomerQueryChanged(
                                  nameController.text.trim(),
                                );
                              },
                            ),
                ),
                validator: (value) {
                  final mobile = (value ?? '').trim();
                  if (mobile.isEmpty) {
                    return 'Customer mobile number is required.';
                  }
                  if (!RegExp(r'^[0-9]{10}$').hasMatch(mobile)) {
                    return 'Enter a valid 10-digit mobile number.';
                  }
                  return null;
                },
              ),
              if (customerSuggestions.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Column(
                    children: [
                      for (var i = 0; i < customerSuggestions.length; i++) ...[
                        _CustomerSuggestionRow(
                          customer: customerSuggestions[i],
                          onTap: () => onSelectCustomer(customerSuggestions[i]),
                        ),
                        if (i != customerSuggestions.length - 1)
                          Divider(
                            height: 1,
                            thickness: 1,
                            color: scheme.outlineVariant.withValues(alpha: 0.7),
                          ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Invoice date',
                  prefixIcon: Icon(Icons.calendar_today_outlined),
                  suffixIcon: Icon(Icons.lock_outline_rounded),
                ),
                child: Text(
                  DateFormat('dd MMM yyyy').format(invoiceDate),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionPanel(
          title: 'Payment receipt',
          subtitle: 'Capture how much was received right now.',
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: .18),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Received in full',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isReceived
                                ? 'This bill is marked as paid.'
                                : 'You can keep an outstanding balance.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      value: isReceived,
                      activeColor: paidColor,
                      activeTrackColor: paidColor.withValues(alpha: .4),
                      onChanged: onToggleReceived,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SegmentedButton<_DiscountType>(
                segments: const [
                  ButtonSegment(
                    value: _DiscountType.amount,
                    icon: Icon(Icons.currency_rupee_rounded),
                    label: Text('Amount'),
                  ),
                  ButtonSegment(
                    value: _DiscountType.percentage,
                    icon: Icon(Icons.percent_rounded),
                    label: Text('Percent'),
                  ),
                ],
                selected: {discountType},
                onSelectionChanged: (value) =>
                    onDiscountTypeChanged(value.first),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: discountController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  AmountRangeInputFormatter(
                    maxAmount: discountType == _DiscountType.percentage
                        ? 100
                        : subtotal,
                  ),
                ],
                onChanged: (_) => onDiscountChanged(),
                decoration: InputDecoration(
                  labelText: discountType == _DiscountType.percentage
                      ? 'Discount percentage'
                      : 'Discount amount',
                  prefixText:
                      discountType == _DiscountType.amount ? '₹ ' : null,
                  suffixText:
                      discountType == _DiscountType.percentage ? '%' : null,
                  helperText: discountAmount > 0
                      ? 'You save ₹${formatMoney(discountAmount)}'
                      : 'Optional discount for this bill',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amountReceivedController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  AmountRangeInputFormatter(maxAmount: grandTotal),
                ],
                onChanged: (_) => onAmountChanged(),
                decoration: const InputDecoration(
                  labelText: 'Amount received',
                  prefixText: '₹ ',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _MiniSummaryCard(
                      label: discountAmount > 0 ? 'Payable total' : 'Total',
                      value: '₹${formatMoney(grandTotal)}',
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MiniSummaryCard(
                      label: 'Balance due',
                      value: '₹${formatMoney(balanceDue)}',
                      color: balanceDue > 0 ? scheme.error : scheme.secondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CheckoutReviewPanel extends StatelessWidget {
  const _CheckoutReviewPanel({
    required this.lines,
    required this.grandTotal,
    this.onEditQuantity,
  });

  final List<_PreviewLine> lines;
  final double grandTotal;
  final ValueChanged<_PreviewLine>? onEditQuantity;

  @override
  Widget build(BuildContext context) {
    return SectionPanel(
      title: 'Bill review',
      subtitle:
          '${lines.length} line${lines.length == 1 ? '' : 's'} in this sale.',
      child: Column(
        children: [
          for (var i = 0; i < lines.length; i++) ...[
            _CheckoutItemTile(
              index: i + 1,
              line: lines[i],
              onEditQuantity: onEditQuantity == null
                  ? null
                  : () => onEditQuantity!(lines[i]),
            ),
            if (i != lines.length - 1) const SizedBox(height: 10),
          ],
          const SizedBox(height: 14),
          Divider(
            height: 1,
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Text(
                'Grand total',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const Spacer(),
              Text(
                '₹${formatMoney(grandTotal)}',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CheckoutItemTile extends StatelessWidget {
  const _CheckoutItemTile({
    required this.index,
    required this.line,
    this.onEditQuantity,
  });

  final int index;
  final _PreviewLine line;
  final VoidCallback? onEditQuantity;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final unit = line.unit.isEmpty ? '' : ' ${line.unit}';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: .18),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(11),
                ),
                alignment: Alignment.center,
                child: Text(
                  '$index',
                  style: Theme.of(context)
                      .textTheme
                      .labelLarge
                      ?.copyWith(color: scheme.primary),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  line.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              Text(
                '₹${formatMoney(line.total)}',
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(color: scheme.secondary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              if (onEditQuantity != null)
                OutlinedButton.icon(
                  onPressed: onEditQuantity,
                  icon: const Icon(Icons.edit_outlined, size: 15),
                  label: Text('${formatQuantity(line.quantity)}$unit'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    visualDensity: VisualDensity.compact,
                  ),
                )
              else
                Text(
                  'Quantity: ${formatQuantity(line.quantity)}$unit',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '₹${formatMoney(line.price)} per unit',
                  textAlign: TextAlign.right,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurface.withValues(alpha: .62),
                      ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniSummaryCard extends StatelessWidget {
  const _MiniSummaryCard({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style:
                Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
          ),
          const SizedBox(height: 6),
          Text(value, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    );
  }
}

class _CheckoutBottomSummary extends StatelessWidget {
  const _CheckoutBottomSummary({
    required this.grandTotal,
    required this.balanceDue,
  });

  final double grandTotal;
  final double balanceDue;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Sale summary',
          style: Theme.of(context)
              .textTheme
              .labelMedium
              ?.copyWith(color: scheme.primary),
        ),
        const SizedBox(height: 4),
        Text(
          '₹${formatMoney(grandTotal)}',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 4),
        Text(
          balanceDue > 0
              ? '₹${formatMoney(balanceDue)} still due'
              : 'Fully received',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: balanceDue > 0 ? scheme.error : scheme.secondary,
              ),
        ),
      ],
    );
  }
}

class _InvoiceMetaRow extends StatelessWidget {
  const _InvoiceMetaRow({
    required this.label,
    required this.value,
    this.accent,
  });

  final String label;
  final String value;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        Text(
          value,
          style:
              Theme.of(context).textTheme.titleSmall?.copyWith(color: accent),
        ),
      ],
    );
  }
}

class _InvoiceActionButton extends StatelessWidget {
  const _InvoiceActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Future<void> Function() onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: () {
        onTap();
      },
      icon: Icon(icon, color: color, size: 18),
      label: Text(label, style: TextStyle(color: color)),
    );
  }
}

class _CustomerSuggestionRow extends StatelessWidget {
  const _CustomerSuggestionRow({
    required this.customer,
    required this.onTap,
  });

  final Map<String, dynamic> customer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rawName = (customer['customerName'] ?? '').toString().trim();
    final mobile = (customer['customerMobileNumber'] ?? '').toString().trim();
    final name = rawName.isEmpty ? mobile : rawName;
    final count = (customer['invoiceCount'] as num?)?.toInt() ?? 0;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(
          children: [
            CircleAvatar(
              radius: 15,
              backgroundColor: scheme.primaryContainer,
              child: Icon(
                Icons.person_outline_rounded,
                size: 16,
                color: scheme.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  if (rawName.isNotEmpty)
                    Text(
                      mobile,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                ],
              ),
            ),
            if (count > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: scheme.secondary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '$count ${count == 1 ? 'bill' : 'bills'}',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: scheme.secondary,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CustomerPickerSheet extends StatefulWidget {
  const _CustomerPickerSheet({required this.initialCustomers});

  final List<Map<String, dynamic>> initialCustomers;

  @override
  State<_CustomerPickerSheet> createState() => _CustomerPickerSheetState();
}

class _CustomerPickerSheetState extends State<_CustomerPickerSheet> {
  final _searchController = TextEditingController();
  late List<Map<String, dynamic>> _customers;
  bool _isLoading = false;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _customers = List<Map<String, dynamic>>.from(widget.initialCustomers);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _customers = List<Map<String, dynamic>>.from(widget.initialCustomers);
        _isLoading = false;
      });
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 280), () async {
      if (!mounted) return;
      setState(() => _isLoading = true);
      try {
        final res = await ApiService.get(
          ApiConfig.customers,
          queryParameters: {'search': trimmed, 'limit': '30'},
        );
        if (!mounted) return;
        if (res is Map && res['success'] == true && res['data'] is List) {
          setState(() {
            _customers = (res['data'] as List)
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .toList();
          });
        }
      } catch (_) {
        // Fallback to local filtering when offline.
        final q = trimmed.toLowerCase();
        final digits = q.replaceAll(RegExp(r'\D'), '');
        if (mounted) {
          setState(() {
            _customers = widget.initialCustomers.where((c) {
              final name =
                  (c['customerName'] ?? '').toString().toLowerCase();
              final phone =
                  (c['customerMobileNumber'] ?? '').toString().toLowerCase();
              final phoneDigits = phone.replaceAll(RegExp(r'\D'), '');
              return name.contains(q) ||
                  phone.contains(q) ||
                  (digits.isNotEmpty && phoneDigits.contains(digits));
            }).toList();
          });
        }
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final viewInsets = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, viewInsets + 16),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.72,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Saved customers',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                'Tap a customer to auto-fill name and mobile number.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Search by name or mobile number',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            _onSearchChanged('');
                          },
                        ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _customers.isEmpty
                        ? Center(
                            child: Text(
                              'No matching customers found.',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                          )
                        : ListView.separated(
                            itemCount: _customers.length,
                            separatorBuilder: (_, __) => Divider(
                              height: 1,
                              color: scheme.outlineVariant.withValues(alpha: 0.7),
                            ),
                            itemBuilder: (_, index) {
                              final customer = _customers[index];
                              return _CustomerSuggestionRow(
                                customer: customer,
                                onTap: () => Navigator.pop(context, customer),
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
