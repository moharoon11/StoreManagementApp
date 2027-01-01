import 'package:flutter/material.dart';

import '../../config/api_config.dart';
import '../../services/api_service.dart';
import '../../utils/quantity_utils.dart';
import '../../widgets/workspace_ui.dart';

enum _StockFilter { all, stockIn, stockOut }

class StockManagementView extends StatefulWidget {
  const StockManagementView({super.key});

  @override
  State<StockManagementView> createState() => _StockManagementViewState();
}

class _StockManagementViewState extends State<StockManagementView> {
  final _searchController = TextEditingController();
  bool _isLoading = true;
  _StockFilter _filter = _StockFilter.all;
  String _searchQuery = '';
  List<Map<String, dynamic>> _movements = [];

  @override
  void initState() {
    super.initState();
    _fetchMovements();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchMovements() async {
    setState(() => _isLoading = true);
    try {
      final res = await ApiService.get(ApiConfig.stockMovements);
      if (!mounted) return;
      final data = res['data'];
      final raw = data is List
          ? data
          : data is Map
              ? (data['items'] ?? data['movements'] ?? []) as List
              : <dynamic>[];
      setState(() {
        _movements = raw
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  int get _inCount => _movements
      .where((m) => quantityValue(m['quantityChanged']) > 0)
      .length;

  int get _outCount => _movements
      .where((m) => quantityValue(m['quantityChanged']) < 0)
      .length;

  List<Map<String, dynamic>> get _filteredMovements {
    final query = _searchQuery.trim().toLowerCase();
    return _movements.where((m) {
      final qty = quantityValue(m['quantityChanged']);
      if (_filter == _StockFilter.stockIn && qty <= 0) return false;
      if (_filter == _StockFilter.stockOut && qty >= 0) return false;
      if (query.isEmpty) return true;
      final name = (m['productName'] ?? '').toString().toLowerCase();
      final reason = (m['reason'] ?? '').toString().toLowerCase();
      return name.contains(query) || reason.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final filtered = _filteredMovements;

    return WorkspacePage(
      child: RefreshIndicator(
        onRefresh: _fetchMovements,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Stock movements',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.4,
                              ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Refresh',
                        onPressed: _isLoading ? null : _fetchMovements,
                        icon: const Icon(Icons.refresh_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Compact 3-column KPI strip.
                  Row(
                    children: [
                      Expanded(
                        child: _StockSummaryCard(
                          label: 'Total',
                          value: '${_movements.length}',
                          icon: Icons.swap_vert_rounded,
                          color: scheme.primary,
                          selected: _filter == _StockFilter.all,
                          onTap: () =>
                              setState(() => _filter = _StockFilter.all),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StockSummaryCard(
                          label: 'Stock in',
                          value: '$_inCount',
                          icon: Icons.south_west_rounded,
                          color: const Color(0xFF16A34A),
                          selected: _filter == _StockFilter.stockIn,
                          onTap: () =>
                              setState(() => _filter = _StockFilter.stockIn),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StockSummaryCard(
                          label: 'Stock out',
                          value: '$_outCount',
                          icon: Icons.north_east_rounded,
                          color: scheme.error,
                          selected: _filter == _StockFilter.stockOut,
                          onTap: () =>
                              setState(() => _filter = _StockFilter.stockOut),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Compact search field.
                  TextField(
                    controller: _searchController,
                    onChanged: (v) => setState(() => _searchQuery = v),
                    decoration: InputDecoration(
                      hintText: 'Search product or reason...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      suffixIcon: _searchQuery.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            ),
                      isDense: true,
                      filled: true,
                      fillColor: scheme.surface,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: scheme.outlineVariant),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: scheme.outlineVariant),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
              ),
            ),
            if (_isLoading)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              )
            else if (filtered.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: EmptyCanvas(
                    icon: Icons.inventory_2_outlined,
                    title: _movements.isEmpty
                        ? 'No stock movements yet'
                        : 'No matching movements',
                    detail: _movements.isEmpty
                        ? 'Sales, returns, and stock updates will show up here.'
                        : 'Try clearing your search or switching the filter.',
                  ),
                ),
              )
            else
              SliverToBoxAdapter(
                child: Container(
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (var i = 0; i < filtered.length; i++) ...[
                        _MovementRow(movement: filtered[i]),
                        if (i != filtered.length - 1)
                          Divider(
                            height: 1,
                            thickness: 1,
                            indent: 64,
                            color: scheme.outlineVariant.withValues(alpha: 0.6),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 20)),
          ],
        ),
      ),
    );
  }
}

class _StockSummaryCard extends StatelessWidget {
  const _StockSummaryCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? color.withValues(alpha: 0.11) : scheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? color : scheme.outlineVariant,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 15, color: color),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: selected
                            ? color
                            : scheme.onSurface.withValues(alpha: 0.65),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                value,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: selected ? color : scheme.onSurface,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MovementRow extends StatelessWidget {
  const _MovementRow({required this.movement});

  final Map<String, dynamic> movement;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final changed = quantityValue(movement['quantityChanged']);
    final isAddition = changed > 0;
    final accent = isAddition ? const Color(0xFF16A34A) : scheme.error;
    final unit = (movement['unit'] ?? 'pc').toString();
    final productName = (movement['productName'] ?? 'Unnamed product').toString();
    final reason = (movement['reason'] ?? '').toString().trim();
    final prevQty = formatQuantity(movement['previousQuantity']);
    final newQty = formatQuantity(movement['newQuantity']);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              isAddition ? Icons.south_west_rounded : Icons.north_east_rounded,
              color: accent,
              size: 19,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  productName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 3),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '$prevQty → $newQty $unit',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                          ),
                    ),
                    if (reason.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          reason,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '${isAddition ? '+' : ''}${formatQuantity(changed)} $unit',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: accent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
