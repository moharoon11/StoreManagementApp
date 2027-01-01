import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_native_contact_picker/flutter_native_contact_picker.dart';

import '../../config/api_config.dart';
import '../../services/api_service.dart';
import '../../utils/money_format.dart';

/// Full-screen customer picker opened from Checkout.
///
/// Features:
/// - **Add Customer**: expands inline below the row (no modal) with optional
///   name, strict 10-digit mobile number, and a Save button.
/// - **Import from Contacts**: native OS picker (no full-contacts permission).
/// - **Store Customers**: collapsible section (collapsed by default) that
///   expands to show saved customers & invoice history.
class SearchCustomerScreen extends StatefulWidget {
  const SearchCustomerScreen({
    super.key,
    this.initialCustomers = const [],
  });

  final List<Map<String, dynamic>> initialCustomers;

  @override
  State<SearchCustomerScreen> createState() => _SearchCustomerScreenState();
}

class _SearchCustomerScreenState extends State<SearchCustomerScreen> {
  final _searchController = TextEditingController();
  final _addFormKey = GlobalKey<FormState>();
  final _addNameController = TextEditingController();
  final _addMobileController = TextEditingController();
  final _contactPicker = FlutterNativeContactPicker();

  List<Map<String, dynamic>> _customers = [];
  bool _isLoading = false;
  bool _isBusy = false;
  bool _isSavingCustomer = false;
  bool _showAddForm = false;
  bool _showStoreCustomers = false;
  String? _addErrorText;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _customers = List<Map<String, dynamic>>.from(widget.initialCustomers);
    _loadCustomers(forceRefresh: _customers.isEmpty);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _addNameController.dispose();
    _addMobileController.dispose();
    super.dispose();
  }

  static String _normalize10(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 10) return digits.substring(digits.length - 10);
    return digits;
  }

  static String _initials(String name, String mobile) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return mobile.length >= 2 ? mobile.substring(mobile.length - 2) : 'CU';
    }
    final parts =
        trimmed.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) {
      return (parts[0][0] + parts[1][0]).toUpperCase();
    }
    return trimmed.length >= 2
        ? trimmed.substring(0, 2).toUpperCase()
        : trimmed[0].toUpperCase();
  }

  Future<void> _loadCustomers({
    String search = '',
    bool forceRefresh = false,
  }) async {
    setState(() => _isLoading = true);
    try {
      final query = <String, String>{'limit': '100'};
      if (search.trim().isNotEmpty) query['search'] = search.trim();
      final res = search.trim().isEmpty
          ? await ApiService.getCached(
              ApiConfig.customers,
              queryParameters: query,
              ttl: const Duration(minutes: 2),
              forceRefresh: forceRefresh,
            )
          : await ApiService.get(
              ApiConfig.customers,
              queryParameters: query,
            );
      if (!mounted) return;
      if (res is Map && res['success'] == true && res['data'] is List) {
        final items = (res['data'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        setState(() => _customers = items);
      }
    } catch (_) {
      // Keep locally loaded entries when offline.
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    setState(() {
      if (value.trim().isNotEmpty) {
        _showStoreCustomers = true;
      }
    });
    _debounce = Timer(const Duration(milliseconds: 280), () {
      _loadCustomers(search: value);
    });
  }

  bool _existsLocally(String mobile10) {
    return _customers.any(
      (c) =>
          _normalize10((c['customerMobileNumber'] ?? '').toString()) ==
          mobile10,
    );
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    final scheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? scheme.error : null,
        ),
      );
  }

  Future<Map<String, dynamic>?> _saveCustomerToApi({
    required String name,
    required String mobile10,
  }) async {
    final res = await ApiService.post(ApiConfig.customers, {
      'customerName': name.trim(),
      'customerMobileNumber': mobile10,
    });
    if (res is Map && res['success'] == true && res['data'] is Map) {
      return Map<String, dynamic>.from(res['data'] as Map);
    }
    throw Exception(
      (res is Map ? res['message'] : null)?.toString() ??
          'Could not add customer.',
    );
  }

  void _toggleAddForm() {
    setState(() {
      _showAddForm = !_showAddForm;
      _addErrorText = null;
      if (!_showAddForm) {
        _addNameController.clear();
        _addMobileController.clear();
      }
    });
  }

  Future<void> _submitInlineAddCustomer() async {
    if (!(_addFormKey.currentState?.validate() ?? false) || _isSavingCustomer) {
      return;
    }

    final mobile = _addMobileController.text.trim();
    if (_existsLocally(mobile)) {
      setState(() {
        _addErrorText = 'A customer with this mobile number already exists.';
      });
      return;
    }

    setState(() {
      _isSavingCustomer = true;
      _addErrorText = null;
    });

    try {
      final created = await _saveCustomerToApi(
        name: _addNameController.text.trim(),
        mobile10: mobile,
      );
      if (created != null && mounted) {
        Navigator.of(context).pop(created);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSavingCustomer = false;
        _addErrorText = e.toString().replaceFirst('Exception: ', '').trim();
      });
    }
  }

  Future<void> _importFromContacts() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      final contact = await _contactPicker.selectPhoneNumber();
      if (contact == null || !mounted) return;

      final rawPhone = (contact.selectedPhoneNumber ?? '').trim().isNotEmpty
          ? contact.selectedPhoneNumber!
          : ((contact.phoneNumbers != null && contact.phoneNumbers!.isNotEmpty)
              ? contact.phoneNumbers!.first
              : '');
      final mobile10 = _normalize10(rawPhone);
      final name = (contact.fullName ?? '').trim();

      if (mobile10.length != 10) {
        _showMessage(
          'Selected contact does not have a valid 10-digit mobile number.',
          isError: true,
        );
        return;
      }

      if (_existsLocally(mobile10)) {
        _showMessage(
          'A customer with mobile number $mobile10 already exists.',
          isError: true,
        );
        return;
      }

      final created = await _saveCustomerToApi(
        name: name,
        mobile10: mobile10,
      );
      if (created != null && mounted) {
        Navigator.of(context).pop(created);
      }
    } catch (e) {
      final message = e.toString().replaceFirst('Exception: ', '').trim();
      _showMessage(
        message.isEmpty ? 'Could not import contact.' : message,
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final query = _searchController.text.trim().toLowerCase();
    final queryDigits = query.replaceAll(RegExp(r'\D'), '');

    final visibleCustomers = query.isEmpty
        ? _customers
        : _customers.where((c) {
            final name = (c['customerName'] ?? '').toString().toLowerCase();
            final mobile =
                (c['customerMobileNumber'] ?? '').toString().toLowerCase();
            return name.contains(query) ||
                mobile.contains(query) ||
                (queryDigits.isNotEmpty && mobile.contains(queryDigits));
          }).toList();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _searchController,
          onChanged: _onSearchChanged,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Search Customer',
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
            suffixIcon: _searchController.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () {
                      _searchController.clear();
                      _onSearchChanged('');
                    },
                  ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh customers',
            onPressed: _isLoading
                ? null
                : () => _loadCustomers(
                      search: _searchController.text,
                      forceRefresh: true,
                    ),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Stack(
        children: [
          RefreshIndicator(
            onRefresh: () => _loadCustomers(
              search: _searchController.text,
              forceRefresh: true,
            ),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                // Top action card (Add Customer inline expand + Import from Contacts).
                Container(
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      ListTile(
                        leading: Icon(
                          Icons.add_circle_rounded,
                          color: _showAddForm
                              ? scheme.primary
                              : scheme.onSurface.withValues(alpha: 0.72),
                          size: 24,
                        ),
                        title: const Text(
                          'Add Customer',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        trailing: Icon(
                          _showAddForm
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          color: scheme.onSurfaceVariant,
                        ),
                        onTap: _isBusy ? null : _toggleAddForm,
                      ),
                      AnimatedCrossFade(
                        firstChild: const SizedBox.shrink(),
                        secondChild: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                          child: Form(
                            key: _addFormKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                TextFormField(
                                  controller: _addNameController,
                                  textCapitalization: TextCapitalization.words,
                                  textInputAction: TextInputAction.next,
                                  maxLength: 150,
                                  decoration: const InputDecoration(
                                    labelText: 'Customer name (optional)',
                                    prefixIcon:
                                        Icon(Icons.person_outline_rounded),
                                    counterText: '',
                                    isDense: true,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  controller: _addMobileController,
                                  keyboardType: TextInputType.phone,
                                  textInputAction: TextInputAction.done,
                                  maxLength: 10,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(10),
                                  ],
                                  onChanged: (_) {
                                    if (_addErrorText != null) {
                                      setState(() => _addErrorText = null);
                                    }
                                  },
                                  onFieldSubmitted: (_) =>
                                      _submitInlineAddCustomer(),
                                  decoration: const InputDecoration(
                                    labelText: 'Mobile number *',
                                    hintText: '10-digit mobile number',
                                    prefixIcon: Icon(Icons.phone_outlined),
                                    counterText: '',
                                    isDense: true,
                                  ),
                                  validator: (value) {
                                    final mobile = (value ?? '').trim();
                                    if (mobile.isEmpty) {
                                      return 'Mobile number is required.';
                                    }
                                    if (!RegExp(r'^[0-9]{10}$')
                                        .hasMatch(mobile)) {
                                      return 'Enter a valid 10-digit mobile number.';
                                    }
                                    return null;
                                  },
                                ),
                                if (_addErrorText != null) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    _addErrorText!,
                                    style: TextStyle(
                                      color: scheme.error,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 12),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    TextButton(
                                      onPressed: _isSavingCustomer
                                          ? null
                                          : _toggleAddForm,
                                      child: const Text('Cancel'),
                                    ),
                                    const SizedBox(width: 8),
                                    FilledButton(
                                      onPressed: _isSavingCustomer
                                          ? null
                                          : _submitInlineAddCustomer,
                                      child: _isSavingCustomer
                                          ? const SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white,
                                              ),
                                            )
                                          : const Text('Save'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        crossFadeState: _showAddForm
                            ? CrossFadeState.showSecond
                            : CrossFadeState.showFirst,
                        duration: const Duration(milliseconds: 220),
                        sizeCurve: Curves.easeOutCubic,
                      ),
                      Divider(
                        height: 1,
                        thickness: 1,
                        color: scheme.outlineVariant.withValues(alpha: 0.65),
                      ),
                      ListTile(
                        leading: Icon(
                          Icons.person_add_alt_1_rounded,
                          color: scheme.onSurface.withValues(alpha: 0.72),
                          size: 23,
                        ),
                        title: const Text(
                          'Import from Contacts',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onTap: _isBusy ? null : _importFromContacts,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                // Collapsible Store Customers card (collapsed by default).
                Container(
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      ListTile(
                        leading: CircleAvatar(
                          radius: 18,
                          backgroundColor:
                              scheme.primary.withValues(alpha: 0.13),
                          child: Icon(
                            Icons.people_outline_rounded,
                            size: 19,
                            color: scheme.primary,
                          ),
                        ),
                        title: const Text(
                          'Store Customers',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          _isLoading && _customers.isEmpty
                              ? 'Loading...'
                              : '${visibleCustomers.length} ${visibleCustomers.length == 1 ? 'customer' : 'customers'}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                        ),
                        trailing: Icon(
                          _showStoreCustomers
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          color: scheme.onSurfaceVariant,
                        ),
                        onTap: () {
                          setState(() {
                            _showStoreCustomers = !_showStoreCustomers;
                          });
                        },
                      ),
                      AnimatedCrossFade(
                        firstChild: const SizedBox.shrink(),
                        secondChild: Column(
                          children: [
                            Divider(
                              height: 1,
                              thickness: 1,
                              color:
                                  scheme.outlineVariant.withValues(alpha: 0.65),
                            ),
                            if (_isLoading && visibleCustomers.isEmpty)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 28),
                                child:
                                    Center(child: CircularProgressIndicator()),
                              )
                            else if (visibleCustomers.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 24,
                                ),
                                child: Text(
                                  query.isEmpty
                                      ? 'No customers saved yet.'
                                      : 'No matching customers found.',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                ),
                              )
                            else
                              Column(
                                children: [
                                  for (var i = 0;
                                      i < visibleCustomers.length;
                                      i++) ...[
                                    _CustomerListTile(
                                      customer: visibleCustomers[i],
                                      initials: _initials(
                                        (visibleCustomers[i]['customerName'] ??
                                                '')
                                            .toString(),
                                        (visibleCustomers[i]
                                                    ['customerMobileNumber'] ??
                                                '')
                                            .toString(),
                                      ),
                                      onTap: () => Navigator.of(context)
                                          .pop(visibleCustomers[i]),
                                    ),
                                    if (i != visibleCustomers.length - 1)
                                      Divider(
                                        height: 1,
                                        thickness: 1,
                                        indent: 68,
                                        color: scheme.outlineVariant
                                            .withValues(alpha: 0.65),
                                      ),
                                  ],
                                ],
                              ),
                          ],
                        ),
                        crossFadeState: _showStoreCustomers
                            ? CrossFadeState.showSecond
                            : CrossFadeState.showFirst,
                        duration: const Duration(milliseconds: 220),
                        sizeCurve: Curves.easeOutCubic,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_isBusy)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.14),
                child: const Center(child: CircularProgressIndicator()),
              ),
            ),
        ],
      ),
    );
  }
}

class _CustomerListTile extends StatelessWidget {
  const _CustomerListTile({
    required this.customer,
    required this.initials,
    required this.onTap,
  });

  final Map<String, dynamic> customer;
  final String initials;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rawName = (customer['customerName'] ?? '').toString().trim();
    final mobile = (customer['customerMobileNumber'] ?? '').toString().trim();
    final title = rawName.isEmpty ? mobile : rawName;
    final totalDue = (customer['totalDue'] as num?)?.toDouble() ?? 0.0;
    final invoiceCount = (customer['invoiceCount'] as num?)?.toInt() ?? 0;
    final subtitleParts = <String>[
      if (rawName.isNotEmpty) mobile,
      if (invoiceCount > 0)
        '$invoiceCount ${invoiceCount == 1 ? 'bill' : 'bills'}',
    ];

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: scheme.primary.withValues(alpha: 0.13),
              child: Text(
                initials,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: scheme.primary,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  if (subtitleParts.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitleParts.join('  ·  '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              totalDue > 0 ? '₹${formatMoney(totalDue)} due' : 'No dues',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: totalDue > 0 ? scheme.error : scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
