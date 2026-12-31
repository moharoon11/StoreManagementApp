import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/api_config.dart';
import '../../providers/app_provider.dart';
import '../../services/api_service.dart';
import '../../utils/date_time_format.dart';
import '../../utils/money_format.dart';
import '../../utils/subscription_access.dart';
import '../../widgets/workspace_ui.dart';
import '../billing/manual_billing_view.dart';

class DashboardView extends StatefulWidget {
  const DashboardView({super.key});

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  bool _isLoading = true;
  Map<String, dynamic>? _dashboardData;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  Future<void> _loadDashboard({bool forceRefresh = false}) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final res = await ApiService.getCached(
        ApiConfig.dashboard,
        ttl: const Duration(seconds: 45),
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      if (res['success'] == true) {
        setState(() {
          _dashboardData = res['data'];
          _isLoading = false;
        });
      } else {
        setState(() {
          _error = (res['message'] ?? 'Unable to load dashboard.').toString();
          _isLoading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  void _openManualBill() {
    if (!requireActiveSubscription(context)) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ManualBillingView()),
    );
  }

  void _openQuickSale(AppProvider provider) {
    if (!requireActiveSubscription(context)) return;
    provider.setNavIndex(1);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return WorkspacePage(
        child: EmptyCanvas(
          icon: Icons.cloud_off_rounded,
          title: 'Dashboard unavailable',
          detail: _error!,
        ),
      );
    }

    final provider = context.watch<AppProvider>();
    final hour = istNow().hour;
    final greeting = hour < 12
        ? 'Good morning'
        : hour < 17
            ? 'Good afternoon'
            : 'Good evening';

    final todaySales = _dashboardData?['todaySales'] ?? 0;
    final todayInvoices = _dashboardData?['todayInvoiceCount'] ?? 0;
    final totalProducts = _dashboardData?['totalProducts'] ?? 0;
    final lowStockProducts =
        (_dashboardData?['lowStockProducts'] as List<dynamic>? ?? []);
    final mostSoldProducts =
        (_dashboardData?['mostSoldProducts'] as List<dynamic>? ?? []);
    final recentInvoices =
        (_dashboardData?['recentInvoices'] as List<dynamic>? ?? []);
    final salesTrend = (_dashboardData?['salesTrend'] as List<dynamic>? ?? []);
    final compact = MediaQuery.sizeOf(context).width < 760;

    return WorkspacePage(
      child: RefreshIndicator(
        onRefresh: () => _loadDashboard(forceRefresh: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            if (!compact) ...[
              PageIntro(
                eyebrow: 'Overview',
                title:
                    '$greeting${provider.username.isEmpty ? '' : ', ${provider.username}'}',
                description:
                    'Start selling, check stock pressure, and keep the store moving from one calmer workspace.',
                action: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FilledButton.icon(
                      onPressed: _openManualBill,
                      icon: const Icon(Icons.receipt_long_rounded, size: 18),
                      label: const Text('New manual bill'),
                    ),
                    IconButton(
                      onPressed: _isLoading
                          ? null
                          : () => _loadDashboard(forceRefresh: true),
                      tooltip: 'Refresh dashboard',
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _openQuickSale(provider),
                      icon: const Icon(Icons.bolt_rounded, size: 18),
                      label: const Text('Quick sale'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],
            if (compact) ...[
              _MobileSalesPulse(
                sales: todaySales,
                invoices: todayInvoices,
                products: totalProducts,
                salesTrend: salesTrend,
                onRefresh: _isLoading
                    ? null
                    : () => _loadDashboard(forceRefresh: true),
              ),
              const SizedBox(height: 12),
              _MobileBillingActions(
                onManualBill: _openManualBill,
                onQuickSale: () => _openQuickSale(provider),
              ),
              const SizedBox(height: 12),
            ] else ...[
              _HeroCard(
                sales: todaySales,
                invoices: todayInvoices,
                products: totalProducts,
              ),
              const SizedBox(height: 16),
              AdaptiveWrapGrid(
                minItemWidth: 200,
                children: [
                  StatTile(
                    label: 'Today sales',
                    value: '₹$todaySales',
                    icon: Icons.payments_outlined,
                    color: Theme.of(context).colorScheme.primary,
                    note: '$todayInvoices invoices processed today',
                  ),
                  StatTile(
                    label: 'Products',
                    value: '$totalProducts',
                    icon: Icons.inventory_2_outlined,
                    color: Theme.of(context).colorScheme.secondary,
                    note: 'Live across your store catalogue',
                  ),
                  StatTile(
                    label: 'Low stock',
                    value: '${lowStockProducts.length}',
                    icon: Icons.notification_important_outlined,
                    color: Theme.of(context).colorScheme.error,
                    note: lowStockProducts.isEmpty
                        ? 'No urgent restocking alerts'
                        : 'Items to review before the day ends',
                  ),
                  StatTile(
                    label: 'Top sellers',
                    value: '${mostSoldProducts.length}',
                    icon: Icons.workspace_premium_outlined,
                    color: Theme.of(context).colorScheme.tertiary,
                    note: 'Products with the strongest movement',
                  ),
                ],
              ),
            ],
            if (!compact && salesTrend.isNotEmpty) ...[
              const SizedBox(height: 16),
              _SalesTrendPanel(salesTrend: salesTrend),
            ],
            const SizedBox(height: 16),
            AdaptiveWrapGrid(
              minItemWidth: compact ? 240 : 280,
              compactMinItemWidth: 220,
              children: [
                _InvoicePanel(
                  invoices: recentInvoices,
                  onViewAll: () => provider.setNavIndex(4),
                ),
                _InventoryPanel(
                  title: 'Stock watch',
                  subtitle: 'Products nearing the limit',
                  icon: Icons.inventory_2_outlined,
                  items: lowStockProducts,
                  emptyLabel: 'Everything looks comfortably stocked.',
                  accent: Theme.of(context).colorScheme.tertiary,
                  rowBuilder: (context, item) => _SimpleMetricRow(
                    title: (item['name'] ?? 'Product').toString(),
                    subtitle:
                        '₹${item['sellingPrice']} · ${item['stockQuantity']} ${item['unit'] ?? 'Piece'} left',
                    trailing: 'Review',
                    trailingColor: Theme.of(context).colorScheme.tertiary,
                  ),
                ),
                _InventoryPanel(
                  title: 'Customer favourites',
                  subtitle: 'What is moving fastest today',
                  icon: Icons.auto_awesome_outlined,
                  items: mostSoldProducts,
                  emptyLabel:
                      'Sales activity will appear here once billing starts.',
                  accent: Theme.of(context).colorScheme.secondary,
                  rowBuilder: (context, item) => _SimpleMetricRow(
                    title: (item['productName'] ?? 'Product').toString(),
                    subtitle:
                        '${item['totalQuantitySold']} ${item['unit'] ?? 'units'} sold',
                    trailing: '₹${item['totalRevenue']}',
                    trailingColor: Theme.of(context).colorScheme.secondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MobileSalesPulse extends StatelessWidget {
  const _MobileSalesPulse({
    required this.sales,
    required this.invoices,
    required this.products,
    required this.salesTrend,
    this.onRefresh,
  });

  final dynamic sales;
  final dynamic invoices;
  final dynamic products;
  final List<dynamic> salesTrend;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                "TODAY'S SALES",
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      letterSpacing: 1.0,
                    ),
              ),
              const Spacer(),
              IconButton(
                onPressed: onRefresh,
                tooltip: 'Refresh dashboard',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints.tightFor(
                  width: 30,
                  height: 30,
                ),
                padding: EdgeInsets.zero,
                icon: Icon(
                  Icons.refresh_rounded,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: scheme.secondary,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'LIVE',
                  style: TextStyle(
                    color: scheme.onSecondary,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '₹$sales',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 12),
          _MobileSalesChart(salesTrend: salesTrend),
          const SizedBox(height: 12),
          Divider(height: 1, color: scheme.outlineVariant),
          const SizedBox(height: 10),
          Row(
            children: [
              _PulseMetric(
                icon: Icons.receipt_long_outlined,
                label: 'TOTAL BILLS',
                value: '$invoices',
              ),
              Container(
                width: 1,
                height: 36,
                color: scheme.outlineVariant,
              ),
              _PulseMetric(
                icon: Icons.inventory_2_outlined,
                label: 'PRODUCTS',
                value: '$products',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Date-wise 7-day bar chart inside the mobile Today's Sales card.
class _MobileSalesChart extends StatelessWidget {
  const _MobileSalesChart({required this.salesTrend});

  final List<dynamic> salesTrend;

  @override
  Widget build(BuildContext context) {
    return _SalesBarChart(
      salesTrend: salesTrend,
      height: 164,
      compact: true,
    );
  }
}

class _PulseMetric extends StatelessWidget {
  const _PulseMetric({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: scheme.primary, size: 20),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: .6,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MobileBillingActions extends StatelessWidget {
  const _MobileBillingActions({
    required this.onManualBill,
    required this.onQuickSale,
  });

  final VoidCallback onManualBill;
  final VoidCallback onQuickSale;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: _BillingActionTile(
            icon: Icons.add_rounded,
            title: 'New bill',
            subtitle: 'Catalogue billing',
            color: scheme.primary,
            onTap: onQuickSale,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _BillingActionTile(
            icon: Icons.bolt_rounded,
            title: 'Quick sale',
            subtitle: 'Manual entry',
            color: scheme.surface,
            outlined: true,
            onTap: onManualBill,
          ),
        ),
      ],
    );
  }
}

class _BillingActionTile extends StatelessWidget {
  const _BillingActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
    this.outlined = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = scheme.primary;
    final fg = outlined ? scheme.onSurface : scheme.onPrimary;
    final subFg = outlined
        ? scheme.onSurfaceVariant
        : scheme.onPrimary.withValues(alpha: .82);
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: outlined ? Border.all(color: accent.withValues(alpha: .35)) : null,
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: outlined ? scheme.primaryContainer : scheme.onPrimary,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: accent, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: fg,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: subFg,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Kept for the wider dashboard layout variant.
// ignore: unused_element
class _QuickFocusStrip extends StatelessWidget {
  const _QuickFocusStrip({required this.lowStock, required this.favourites});

  final int lowStock;
  final int favourites;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: _FocusTile(
            icon: Icons.inventory_2_outlined,
            label: 'Stock watch',
            value: '$lowStock to review',
            color: lowStock > 0 ? scheme.error : scheme.tertiary,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _FocusTile(
            icon: Icons.auto_awesome_outlined,
            label: 'Top movers',
            value: '$favourites active',
            color: scheme.secondary,
          ),
        ),
      ],
    );
  }
}

class _FocusTile extends StatelessWidget {
  const _FocusTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .10),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withValues(alpha: .18)),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium),
                  const SizedBox(height: 2),
                  Text(value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      );
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.sales,
    required this.invoices,
    required this.products,
  });

  final dynamic sales;
  final dynamic invoices;
  final dynamic products;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 960;

    return SurfacePanel(
      padding: EdgeInsets.all(wide ? 24 : 20),
      child: wide
          ? Row(
              children: [
                Expanded(
                  flex: 5,
                  child: _HeroCopy(
                    sales: sales,
                    invoices: invoices,
                    products: products,
                  ),
                ),
                const SizedBox(width: 18),
                Expanded(
                  flex: 4,
                  child: _HeroLedger(
                    sales: sales,
                    invoices: invoices,
                    products: products,
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _HeroCopy(
                  sales: sales,
                  invoices: invoices,
                  products: products,
                ),
                const SizedBox(height: 20),
                _HeroLedger(
                  sales: sales,
                  invoices: invoices,
                  products: products,
                ),
              ],
            ),
    );
  }
}

class _HeroCopy extends StatelessWidget {
  const _HeroCopy({
    required this.sales,
    required this.invoices,
    required this.products,
  });

  final dynamic sales;
  final dynamic invoices;
  final dynamic products;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StatusPill(
          label: 'Operations snapshot',
          color: scheme.primary,
        ),
        const SizedBox(height: 10),
        Text(
          'Move between billing, stock, and reporting without losing context.',
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontSize: 24,
              ),
        ),
        const SizedBox(height: 12),
        Text(
          'Today’s sales, urgent stock pressure, and the catalogue footprint are grouped into one denser panel so the workspace feels calm on mobile and clear on desktop.',
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: scheme.onSurface.withValues(alpha: .7),
              ),
        ),
      ],
    );
  }
}

class _HeroLedger extends StatelessWidget {
  const _HeroLedger({
    required this.sales,
    required this.invoices,
    required this.products,
  });

  final dynamic sales;
  final dynamic invoices;
  final dynamic products;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: .06),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _HeroStat(
            label: 'Today sales',
            value: '₹$sales',
            color: scheme.primary,
          ),
          const SizedBox(height: 14),
          _HeroStat(
            label: 'Bills completed',
            value: '$invoices',
            color: scheme.secondary,
          ),
          const SizedBox(height: 14),
          _HeroStat(
            label: 'Products live',
            value: '$products',
            color: scheme.tertiary,
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: color.withValues(alpha: .14),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(
            Icons.circle,
            size: 12,
            color: color,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label.toUpperCase(),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.onSurface.withValues(alpha: .6),
                      letterSpacing: 1.4,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: scheme.onSurface,
                    ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SalesTrendPanel extends StatelessWidget {
  const _SalesTrendPanel({required this.salesTrend});

  final List<dynamic> salesTrend;

  @override
  Widget build(BuildContext context) {
    return SectionPanel(
      title: '7-Day sales by date',
      subtitle: 'Daily sales totals for the last 7 days.',
      child: _SalesBarChart(
        salesTrend: salesTrend,
        height: 240,
        compact: false,
      ),
    );
  }
}

class _SalesBarChart extends StatefulWidget {
  const _SalesBarChart({
    required this.salesTrend,
    required this.height,
    required this.compact,
  });

  final List<dynamic> salesTrend;
  final double height;
  final bool compact;

  @override
  State<_SalesBarChart> createState() => _SalesBarChartState();
}

class _SalesBarChartState extends State<_SalesBarChart> {
  int? _selectedIndex;

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static const _weekdays = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  double _parseSalesAmount(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }

  DateTime _parseTrendDate(dynamic entry, DateTime fallback) {
    if (entry is Map) {
      final raw = entry['date'] ?? entry['saleDate'] ?? entry['day'];
      final parsed = parseApiDateTime(raw);
      if (parsed != null) return parsed;
    }
    return fallback;
  }

  String _resolveDayLabel(dynamic entry, DateTime date) {
    if (entry is Map) {
      final rawLabel = (entry['dateLabel'] ?? '').toString().trim();
      if (rawLabel.isNotEmpty) return rawLabel;
    }
    return _weekdays[date.weekday - 1];
  }

  String _formatBarAmount(double value) {
    if (value <= 0) return '₹0';
    if (value >= 100000) {
      return '₹${(value / 100000).toStringAsFixed(1)}L';
    }
    if (value >= 10000) {
      return '₹${(value / 1000).toStringAsFixed(0)}k';
    }
    if (value >= 1000) {
      final k = value / 1000;
      return k == k.roundToDouble()
          ? '₹${k.toInt()}k'
          : '₹${k.toStringAsFixed(1)}k';
    }
    return '₹${formatMoney(value)}';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (widget.salesTrend.isEmpty) {
      return Container(
        height: widget.compact ? 110 : 180,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Text(
          'Sales activity will appear here',
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      );
    }

    final count = widget.salesTrend.length;
    final today = istNow();
    final values = <double>[];
    final dates = <DateTime>[];
    final dayLabels = <String>[];
    double maxVal = 0;
    for (var i = 0; i < count; i++) {
      final entry = widget.salesTrend[i];
      final val = entry is Map ? _parseSalesAmount(entry['totalSales']) : 0.0;
      final fallbackDate = today.subtract(Duration(days: count - 1 - i));
      final date = _parseTrendDate(entry, fallbackDate);
      values.add(val);
      dates.add(date);
      dayLabels.add(_resolveDayLabel(entry, date));
      if (val > maxVal) maxVal = val;
    }

    final selected = _selectedIndex != null && _selectedIndex! < count
        ? _selectedIndex!
        : count - 1;
    final selectedDate = dates[selected];
    final selectedAmount = values[selected];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              '${selectedDate.day} ${_months[selectedDate.month - 1]} ${selectedDate.year}',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: scheme.secondary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                'Sold: ₹${formatMoney(selectedAmount)}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: scheme.secondary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: widget.height,
          child: LayoutBuilder(
            builder: (context, constraints) {
              const amountLabelHeight = 18.0;
              const dateLabelHeight = 32.0;
              final maxBarHeight = (constraints.maxHeight -
                      amountLabelHeight -
                      dateLabelHeight -
                      10)
                  .clamp(36.0, 220.0);

              return Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: amountLabelHeight + 4,
                    bottom: dateLabelHeight + 4,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(
                        3,
                        (_) => Divider(
                          height: 1,
                          thickness: 1,
                          color: scheme.outlineVariant.withValues(alpha: 0.65),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < count; i++) ...[
                        Expanded(
                          child: _BarColumn(
                            date: dates[i],
                            dayLabel: dayLabels[i],
                            amountLabel: _formatBarAmount(values[i]),
                            fraction: maxVal > 0
                                ? (values[i] / maxVal).clamp(0.0, 1.0)
                                : 0.0,
                            maxBarHeight: maxBarHeight,
                            isToday: dates[i].year == today.year &&
                                dates[i].month == today.month &&
                                dates[i].day == today.day,
                            isSelected: i == selected,
                            hasSales: values[i] > 0,
                            compact: widget.compact,
                            onTap: () => setState(() => _selectedIndex = i),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _BarColumn extends StatelessWidget {
  const _BarColumn({
    required this.date,
    required this.dayLabel,
    required this.amountLabel,
    required this.fraction,
    required this.maxBarHeight,
    required this.isToday,
    required this.isSelected,
    required this.hasSales,
    required this.compact,
    required this.onTap,
  });

  final DateTime date;
  final String dayLabel;
  final String amountLabel;
  final double fraction;
  final double maxBarHeight;
  final bool isToday;
  final bool isSelected;
  final bool hasSales;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final barHeight = hasSales ? (maxBarHeight * fraction).clamp(8.0, maxBarHeight) : 4.0;
    final barColor = !hasSales
        ? scheme.outlineVariant
        : isSelected
            ? scheme.primary
            : isToday
                ? scheme.secondary
                : scheme.secondary.withValues(alpha: 0.72);
    final dateText =
        '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}';

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            SizedBox(
              height: 18,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  amountLabel,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: compact ? 10 : 11,
                    fontWeight: isSelected || hasSales
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: hasSales
                        ? (isSelected ? scheme.primary : scheme.onSurface)
                        : scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: compact ? 22 : 34,
              height: barHeight,
              decoration: BoxDecoration(
                color: barColor,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(6),
                  bottom: Radius.circular(3),
                ),
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 28,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    dateText,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: compact ? 9.5 : 10.5,
                      fontWeight:
                          isSelected ? FontWeight.w800 : FontWeight.w600,
                      color: isSelected
                          ? scheme.primary
                          : scheme.onSurface,
                      height: 1.1,
                    ),
                  ),
                  Text(
                    dayLabel,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: compact ? 8.5 : 9.5,
                      fontWeight: FontWeight.w500,
                      color: scheme.onSurfaceVariant,
                      height: 1.1,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InvoicePanel extends StatelessWidget {
  const _InvoicePanel({
    required this.invoices,
    required this.onViewAll,
  });

  final List<dynamic> invoices;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    return SectionPanel(
      title: 'Recent bills',
      subtitle: 'Jump back into your latest sales and documents.',
      action: TextButton(
        onPressed: onViewAll,
        child: const Text('View all'),
      ),
      child: invoices.isEmpty
          ? const Text(
              'Completed invoices will appear here once billing starts.')
          : Column(
              children: [
                for (final invoice in invoices.take(4)) ...[
                  _SimpleMetricRow(
                    title: (invoice['invoiceNumber'] ?? 'Invoice').toString(),
                    subtitle: formatPhoneDateTime(invoice['createdAt']),
                    trailing: '₹${invoice['grandTotal']}',
                    trailingColor: Theme.of(context).colorScheme.primary,
                  ),
                  if (invoice != invoices.take(4).last)
                    const SizedBox(height: 12),
                ],
              ],
            ),
    );
  }
}

class _InventoryPanel extends StatelessWidget {
  const _InventoryPanel({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.items,
    required this.emptyLabel,
    required this.accent,
    required this.rowBuilder,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final List<dynamic> items;
  final String emptyLabel;
  final Color accent;
  final Widget Function(BuildContext context, dynamic item) rowBuilder;

  @override
  Widget build(BuildContext context) {
    return SectionPanel(
      title: title,
      subtitle: subtitle,
      action: StatusPill(
        label: '${items.length}',
        color: accent,
      ),
      child: items.isEmpty
          ? Text(
              emptyLabel,
              style: Theme.of(context).textTheme.bodyMedium,
            )
          : Column(
              children: [
                for (final item in items.take(4)) ...[
                  rowBuilder(context, item),
                  if (item != items.take(4).last) const SizedBox(height: 12),
                ],
              ],
            ),
    );
  }
}

class _SimpleMetricRow extends StatelessWidget {
  const _SimpleMetricRow({
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.trailingColor,
  });

  final String title;
  final String subtitle;
  final String trailing;
  final Color trailingColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: .24),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurface.withValues(alpha: .62),
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            trailing,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: trailingColor,
                ),
          ),
        ],
      ),
    );
  }
}
