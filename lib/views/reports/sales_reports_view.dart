import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../config/api_config.dart';
import '../../services/api_service.dart';
import '../../utils/money_format.dart';
import '../../utils/quantity_utils.dart';
import '../../widgets/workspace_ui.dart';

class SalesReportsView extends StatefulWidget {
  const SalesReportsView({super.key});

  @override
  State<SalesReportsView> createState() => _SalesReportsViewState();
}

class _SalesReportsViewState extends State<SalesReportsView> {
  bool _isLoading = true;
  String _selectedPeriod = 'today';
  Map<String, dynamic>? _reportData;

  static const _periods = <(String, String)>[
    ('today', 'Today'),
    ('week', 'This week'),
    ('month', 'This month'),
  ];

  @override
  void initState() {
    super.initState();
    _fetchReport();
  }

  Future<void> _fetchReport() async {
    setState(() => _isLoading = true);
    try {
      final res = await ApiService.get(
        ApiConfig.salesReports,
        queryParameters: {'period': _selectedPeriod},
      );
      if (res['success'] == true && mounted) {
        setState(() {
          _reportData = res['data'] is Map
              ? Map<String, dynamic>.from(res['data'] as Map)
              : null;
          _isLoading = false;
        });
      } else if (mounted) {
        setState(() => _isLoading = false);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  double _numValue(dynamic raw) {
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw?.toString() ?? '') ?? 0.0;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final totalSales = _numValue(_reportData?['totalSales']);
    final totalInvoices = _numValue(_reportData?['totalInvoices']).round();
    final totalProductsSold = _numValue(_reportData?['totalProductsSold']);
    final avgBill = totalInvoices > 0 ? totalSales / totalInvoices : 0.0;

    final topSoldProducts = (_reportData?['topSoldProducts'] as List?) ?? [];
    final salesByCategory = (_reportData?['salesByCategory'] as List?) ?? [];

    final maxProductRevenue = topSoldProducts.fold<double>(
      0.0,
      (prev, item) => math.max(prev, _numValue((item as Map)['totalRevenue'])),
    );
    final totalCategoryRevenue = salesByCategory.fold<double>(
      0.0,
      (prev, item) => prev + _numValue((item as Map)['totalRevenue']),
    );

    final periodLabel = _periods
        .firstWhere(
          (p) => p.$1 == _selectedPeriod,
          orElse: () => ('today', 'Today'),
        )
        .$2;

    return WorkspacePage(
      child: RefreshIndicator(
        onRefresh: _fetchReport,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Sales insights',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        ),
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh',
                  onPressed: _isLoading ? null : _fetchReport,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
            const SizedBox(height: 10),
            // Clean segmented period selector.
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: _periods.map((period) {
                  final selected = _selectedPeriod == period.$1;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () {
                        if (selected) return;
                        setState(() => _selectedPeriod = period.$1);
                        _fetchReport();
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOut,
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(
                          color: selected ? scheme.surface : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: selected
                              ? [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.06),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : null,
                        ),
                        child: Text(
                          period.$2,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                            color: selected
                                ? scheme.primary
                                : scheme.onSurface.withValues(alpha: 0.65),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 14),
            if (_isLoading)
              const SizedBox(
                height: 260,
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              // Hero Revenue & KPI card.
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      scheme.primary,
                      Color.lerp(scheme.primary, Colors.black, 0.18) ??
                          scheme.primary,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: scheme.primary.withValues(alpha: 0.22),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '$periodLabel revenue',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Icon(
                          Icons.auto_graph_rounded,
                          color: Colors.white.withValues(alpha: 0.85),
                          size: 22,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '₹${formatMoney(totalSales)}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.8,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _HeroMetric(
                              label: 'Invoices',
                              value: '$totalInvoices',
                            ),
                          ),
                          _HeroDivider(),
                          Expanded(
                            child: _HeroMetric(
                              label: 'Items sold',
                              value: formatQuantity(totalProductsSold),
                            ),
                          ),
                          _HeroDivider(),
                          Expanded(
                            child: _HeroMetric(
                              label: 'Avg bill',
                              value: '₹${formatMoney(avgBill)}',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 780;
                  final productsCard = _InsightSectionCard(
                    title: 'Top products',
                    icon: Icons.emoji_events_outlined,
                    iconColor: const Color(0xFFD97706),
                    emptyText: 'No product sales recorded for this period.',
                    itemCount: topSoldProducts.length,
                    itemBuilder: (context, index) {
                      final item =
                          Map<String, dynamic>.from(topSoldProducts[index] as Map);
                      final rev = _numValue(item['totalRevenue']);
                      final ratio =
                          maxProductRevenue > 0 ? rev / maxProductRevenue : 0.0;
                      return _RankedBarRow(
                        rank: index + 1,
                        title: (item['productName'] ?? '').toString(),
                        subtitle:
                            '${formatQuantity(item['totalQuantitySold'])} ${item['unit'] ?? 'units'} sold',
                        value: '₹${formatMoney(rev)}',
                        progress: ratio,
                        barColor: scheme.primary,
                      );
                    },
                  );

                  final categoriesCard = _InsightSectionCard(
                    title: 'Sales by category',
                    icon: Icons.pie_chart_outline_rounded,
                    iconColor: const Color(0xFF0D9488),
                    emptyText: 'No category sales recorded for this period.',
                    itemCount: salesByCategory.length,
                    itemBuilder: (context, index) {
                      final item =
                          Map<String, dynamic>.from(salesByCategory[index] as Map);
                      final rev = _numValue(item['totalRevenue']);
                      final share = totalCategoryRevenue > 0
                          ? rev / totalCategoryRevenue
                          : 0.0;
                      final pct = (share * 100).round();
                      return _RankedBarRow(
                        title: (item['categoryName'] ?? '').toString(),
                        subtitle:
                            '${formatQuantity(item['totalQuantitySold'])} ${item['unit'] ?? 'units'} · $pct%',
                        value: '₹${formatMoney(rev)}',
                        progress: share,
                        barColor: const Color(0xFF0D9488),
                      );
                    },
                  );

                  if (wide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: productsCard),
                        const SizedBox(width: 14),
                        Expanded(child: categoriesCard),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      productsCard,
                      const SizedBox(height: 14),
                      categoriesCard,
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),
            ],
          ],
        ),
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.8),
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _HeroDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 28,
      color: Colors.white.withValues(alpha: 0.24),
    );
  }
}

class _InsightSectionCard extends StatelessWidget {
  const _InsightSectionCard({
    required this.title,
    required this.icon,
    required this.iconColor,
    required this.emptyText,
    required this.itemCount,
    required this.itemBuilder,
  });

  final String title;
  final IconData icon;
  final Color iconColor;
  final String emptyText;
  final int itemCount;
  final Widget Function(BuildContext context, int index) itemBuilder;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: iconColor),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (itemCount == 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  emptyText,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
              ),
            )
          else
            Column(
              children: [
                for (var i = 0; i < itemCount; i++) ...[
                  itemBuilder(context, i),
                  if (i != itemCount - 1) const SizedBox(height: 14),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _RankedBarRow extends StatelessWidget {
  const _RankedBarRow({
    this.rank,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.progress,
    required this.barColor,
  });

  final int? rank;
  final String title;
  final String subtitle;
  final String value;
  final double progress;
  final Color barColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final clamped = progress.clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (rank != null) ...[
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: rank == 1
                      ? const Color(0xFFFEF3C7)
                      : scheme.surfaceContainerHighest.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$rank',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: rank == 1
                        ? const Color(0xFFB45309)
                        : scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              value,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: clamped,
            minHeight: 6,
            backgroundColor: barColor.withValues(alpha: 0.12),
            valueColor: AlwaysStoppedAnimation<Color>(barColor),
          ),
        ),
      ],
    );
  }
}
