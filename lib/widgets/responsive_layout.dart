import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../utils/quantity_utils.dart';
import '../utils/subscription_access.dart';
import '../views/billing/pos_checkout_view.dart';
import '../views/categories/categories_view.dart';
import '../views/dashboard/dashboard_view.dart';
import '../views/invoices/invoice_history_view.dart';
import '../views/invoices/customer_credit_invoices_view.dart';
import '../views/payments/payment_transactions_view.dart';
import '../views/products/products_view.dart';
import '../views/reports/sales_reports_view.dart';
import '../views/settings/subscription_details_view.dart';
import '../views/subscription/subscription_view.dart';
import '../views/settings/theme_settings_view.dart';
import '../views/stock/stock_management_view.dart';
import '../views/store/store_profile_view.dart';
import 'cart_checkout.dart';
import 'superbill_logo.dart';
import 'ui_breakpoints.dart';
import 'workspace_ui.dart';

const _navItems = <_Destination>[
  _Destination(
    title: 'Home',
    subtitle: 'Overview & quick actions',
    icon: Icons.home_outlined,
    selectedIcon: Icons.home_rounded,
    accent: Color(0xFF2563EB),
  ),
  _Destination(
    title: 'Sell',
    subtitle: 'Fast billing & checkout',
    icon: Icons.point_of_sale_outlined,
    selectedIcon: Icons.point_of_sale_rounded,
    accent: Color(0xFF2563EB),
  ),
  _Destination(
    title: 'Products',
    subtitle: 'Items & pricing',
    icon: Icons.inventory_2_outlined,
    selectedIcon: Icons.inventory_2_rounded,
    accent: Color(0xFF6D28D9),
  ),
  _Destination(
    title: 'Categories',
    subtitle: 'Organise products',
    icon: Icons.account_tree_outlined,
    selectedIcon: Icons.account_tree_rounded,
    accent: Color(0xFF6D28D9),
  ),
  _Destination(
    title: 'Invoices',
    subtitle: 'History & PDFs',
    icon: Icons.receipt_long_outlined,
    selectedIcon: Icons.receipt_long_rounded,
    accent: Color(0xFF1B8A3D),
  ),
  _Destination(
    title: 'Credit',
    subtitle: 'Pending balances',
    icon: Icons.account_balance_wallet_outlined,
    selectedIcon: Icons.account_balance_wallet_rounded,
    accent: Color(0xFFD97706),
  ),
  _Destination(
    title: 'Payments',
    subtitle: 'Payment activity',
    icon: Icons.payments_outlined,
    selectedIcon: Icons.payments_rounded,
    accent: Color(0xFF1B8A3D),
  ),
  _Destination(
    title: 'Stock',
    subtitle: 'Inventory updates',
    icon: Icons.warehouse_outlined,
    selectedIcon: Icons.warehouse_rounded,
    accent: Color(0xFF475569),
  ),
  _Destination(
    title: 'Insights',
    subtitle: 'Sales reports',
    icon: Icons.auto_graph_outlined,
    selectedIcon: Icons.auto_graph_rounded,
    accent: Color(0xFF2563EB),
  ),
  _Destination(
    title: 'Business',
    subtitle: 'Store profile',
    icon: Icons.storefront_outlined,
    selectedIcon: Icons.storefront_rounded,
    accent: Color(0xFF475569),
  ),
  _Destination(
    title: 'More',
    subtitle: 'All store tools',
    icon: Icons.dashboard_customize_outlined,
    selectedIcon: Icons.dashboard_customize_rounded,
    accent: Color(0xFF2563EB),
  ),
];

class ResponsiveLayout extends StatelessWidget {
  const ResponsiveLayout({super.key});

  static const _views = <Widget>[
    DashboardView(),
    PosCheckoutView(),
    ProductsView(),
    CategoriesView(),
    InvoiceHistoryView(),
    CustomerCreditInvoicesView(),
    PaymentTransactionsView(),
    StockManagementView(),
    SalesReportsView(),
    StoreProfileView(),
    _MoreWorkspaceView(),
  ];

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final compact = MediaQuery.sizeOf(context).width < Ui.compactMax;
    final isFullScreenReport = compact && provider.selectedNavIndex == 4;
    final hasOwnFullWidthHeader = provider.selectedNavIndex == 1 ||
        provider.selectedNavIndex == 2 ||
        provider.selectedNavIndex == 3 ||
        provider.selectedNavIndex == 10;
    final active = _navItems[provider.selectedNavIndex];
    // Screens are recreated only when opened. This keeps every catalogue,
    // report, and stock view current without asking the user to refresh.
    final content = KeyedSubtree(
      key: ValueKey(provider.selectedNavIndex),
      child: _views[provider.selectedNavIndex],
    );

    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: hasOwnFullWidthHeader
          ? scheme.surface
          : Theme.of(context).scaffoldBackgroundColor,
      body: isFullScreenReport
          ? const InvoiceHistoryView(fullScreen: true)
          : hasOwnFullWidthHeader && compact
              ? SafeArea(
                  bottom: false,
                  child: content,
                )
              : WorkspaceBackdrop(
                  child: SafeArea(
                    child: compact
                        ? _CompactWorkspace(
                            active: active,
                            child: content,
                            onOpenCart: () =>
                                _openWorkspaceCart(context),
                            onOpenBusiness: () => provider.setNavIndex(9),
                          )
                        : _DesktopWorkspace(
                            active: active,
                            selectedIndex: provider.selectedNavIndex,
                            onSelect: (index) => _selectWorkspaceDestination(
                              context,
                              provider,
                              index,
                            ),
                            fullWidthContent: hasOwnFullWidthHeader,
                            child: content,
                            onQuickSale: () => _selectWorkspaceDestination(
                              context,
                              provider,
                              1,
                            ),
                            onOpenCart: () =>
                                _openWorkspaceCart(context),
                            onOpenBusiness: () => provider.setNavIndex(9),
                          ),
                  ),
                ),
      bottomNavigationBar: compact && !isFullScreenReport
          ? _BottomWorkspaceBar(
              selectedIndex: _bottomIndex(provider.selectedNavIndex),
              onSelect: (index) {
                if (index == 4) {
                  _selectWorkspaceDestination(context, provider, 10);
                  return;
                }
                _selectWorkspaceDestination(
                  context,
                  provider,
                  [0, 1, 2, 3][index],
                );
              },
            )
          : null,
    );
  }

  static int _bottomIndex(int index) =>
      switch (index) { 0 => 0, 1 => 1, 2 => 2, 3 => 3, _ => 4 };

  void _showMore(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => Consumer<AppProvider>(
        builder: (context, provider, _) {
          final scheme = Theme.of(context).colorScheme;
          final width = MediaQuery.sizeOf(context).width;
          // Two columns remain easy to scan on phones while compact tiles keep
          // the full menu inside short device heights.
          final crossAxisCount = width >= 720 ? 3 : 2;

          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * .88,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Workspace menu',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            color: scheme.primary,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Jump between tools or sign out.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurface.withValues(alpha: .66),
                          ),
                    ),
                    const SizedBox(height: 18),
                    GridView.count(
                      shrinkWrap: true,
                      crossAxisCount: crossAxisCount,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: width >= 720
                          ? 2.45
                          : width < 450
                              ? 2.05
                              : 2.3,
                      children: [
                        for (var index = 0; index < _navItems.length; index++)
                          _MenuTile(
                            item: _navItems[index],
                            selected: provider.selectedNavIndex == index,
                            onTap: () {
                              _selectWorkspaceDestination(
                                context,
                                provider,
                                index,
                              );
                              Navigator.pop(sheetContext);
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          provider.logout();
                        },
                        icon: Icon(Icons.logout_rounded, color: scheme.error),
                        label: Text(
                          'Sign out',
                          style: TextStyle(color: scheme.error),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

void _selectWorkspaceDestination(
  BuildContext context,
  AppProvider provider,
  int index,
) {
  if (index == 1 && !requireActiveSubscription(context)) return;
  provider.setNavIndex(index);
}

void _openWorkspaceCart(BuildContext context) {
  if (!requireActiveSubscription(context)) return;
  openCart(context);
}

class _MoreWorkspaceView extends StatelessWidget {
  const _MoreWorkspaceView();

  void _openSettingsDrawer(BuildContext context) {
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close settings',
      barrierColor: Colors.black.withValues(alpha: 0.42),
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (dialogContext, _, __) => Align(
        alignment: Alignment.centerRight,
        child: _MoreSettingsDrawer(parentContext: context),
      ),
      transitionBuilder: (_, animation, __, child) {
        final offset = Tween<Offset>(
          begin: const Offset(1, 0),
          end: Offset.zero,
        ).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        );
        return SlideTransition(position: offset, child: child);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final scheme = Theme.of(context).colorScheme;
    final accountName =
        provider.username.trim().isEmpty ? 'Business' : provider.username.trim();
    final storeName = provider.storeName.trim().isEmpty
        ? accountName
        : provider.storeName.trim();

    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 54,
            color: scheme.surface,
            padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'More',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Settings',
                  onPressed: () => _openSettingsDrawer(context),
                  icon: Icon(
                    Icons.settings_outlined,
                    size: 23,
                    color: scheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: scheme.outlineVariant),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
              children: [
                _MoreStoreCard(
                  storeName: storeName,
                  accountName: accountName,
                  logoUrl: provider.storeLogoUrl,
                  onTap: () => provider.setNavIndex(9),
                ),
                const SizedBox(height: 18),
                const _MoreSectionLabel('Billing & Finance'),
                const SizedBox(height: 8),
                _MoreSectionCard(
                  indices: const [4, 5, 6, 8],
                  selectedIndex: provider.selectedNavIndex,
                  onSelect: provider.setNavIndex,
                ),
                const SizedBox(height: 18),
                const _MoreSectionLabel('Store & Inventory'),
                const SizedBox(height: 8),
                _MoreSectionCard(
                  indices: const [7, 9],
                  selectedIndex: provider.selectedNavIndex,
                  onSelect: provider.setNavIndex,
                ),
                const SizedBox(height: 18),
                const _MoreSectionLabel('Quick Jump'),
                const SizedBox(height: 8),
                _MoreQuickGrid(
                  indices: const [0, 1, 2, 3],
                  selectedIndex: provider.selectedNavIndex,
                  onSelect: (index) =>
                      _selectWorkspaceDestination(context, provider, index),
                ),
                const SizedBox(height: 20),
                Material(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    onTap: provider.logout,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: scheme.error.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.logout_rounded,
                            size: 19,
                            color: scheme.error,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Sign out',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: scheme.error,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Right-side slide-over drawer opened from the Settings icon in More.
/// Designed cleanly so future account & store tools (QR scanner, delete
/// account, etc.) can be appended directly beneath Themes & Colors.
class _MoreSettingsDrawer extends StatelessWidget {
  const _MoreSettingsDrawer({required this.parentContext});

  final BuildContext parentContext;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final scheme = Theme.of(context).colorScheme;
    final drawerWidth =
        (MediaQuery.sizeOf(context).width * 0.82).clamp(260.0, 350.0);
    final username = provider.username.trim();
    final storeName = provider.storeName.trim().isEmpty
        ? (username.isEmpty ? 'Your store' : username)
        : provider.storeName.trim();
    final phone = provider.storePhone.trim();

    return Material(
      color: scheme.surface,
      elevation: 16,
      child: SizedBox(
        width: drawerWidth,
        height: double.infinity,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Drawer header with close button.
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 8, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Settings',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(
                        Icons.close_rounded,
                        size: 22,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              // Store identity summary (logo, store name, username, phone).
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _StoreIdentityAvatar(
                      logoUrl: provider.storeLogoUrl,
                      fallback: storeName,
                      compact: false,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            storeName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurface,
                            ),
                          ),
                          if (username.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              '@$username',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                          if (phone.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Icon(
                                  Icons.phone_outlined,
                                  size: 13,
                                  color: scheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    phone,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, thickness: 1, color: scheme.outlineVariant),
              // Settings list — ready for future tools (QR scanner, delete account, etc.).
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 12,
                  ),
                  children: [
                    _DrawerActionTile(
                      icon: Icons.palette_outlined,
                      title: 'Themes & Colors',
                      subtitle:
                          '${provider.themeStyle.label} theme · Tap to customise',
                      onTap: () {
                        Navigator.of(context).pop();
                        Navigator.of(parentContext).push(
                          MaterialPageRoute(
                            builder: (_) => const ThemeSettingsView(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 4),
                    _DrawerActionTile(
                      icon: Icons.workspace_premium_outlined,
                      title: 'Subscription',
                      subtitle: 'Plan dates & remaining time',
                      onTap: () {
                        Navigator.of(context).pop();
                        Navigator.of(parentContext).push(
                          MaterialPageRoute(
                            builder: (_) => provider.hasSubscriptionAccess
                                ? const SubscriptionDetailsView()
                                : const SubscriptionView(),
                          ),
                        );
                      },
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

class _DrawerActionTile extends StatelessWidget {
  const _DrawerActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 20, color: scheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MoreStoreCard extends StatelessWidget {
  const _MoreStoreCard({
    required this.storeName,
    required this.accountName,
    required this.logoUrl,
    required this.onTap,
  });

  final String storeName;
  final String accountName;
  final String logoUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Row(
            children: [
              _StoreIdentityAvatar(
                logoUrl: logoUrl,
                fallback: storeName,
                compact: false,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      storeName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      storeName == accountName
                          ? 'Manage store profile'
                          : accountName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Profile',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MoreSectionLabel extends StatelessWidget {
  const _MoreSectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.9,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _MoreSectionCard extends StatelessWidget {
  const _MoreSectionCard({
    required this.indices,
    required this.selectedIndex,
    required this.onSelect,
  });

  final List<int> indices;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        children: [
          for (var i = 0; i < indices.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 1,
                indent: 62,
                color: scheme.outlineVariant,
              ),
            _MoreListRow(
              item: _navItems[indices[i]],
              selected: selectedIndex == indices[i],
              onTap: () => onSelect(indices[i]),
            ),
          ],
        ],
      ),
    );
  }
}

class _MoreListRow extends StatelessWidget {
  const _MoreListRow({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _Destination item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final iconColor = selected ? scheme.primary : item.accent;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: selected
                    ? scheme.primaryContainer
                    : iconColor.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                selected ? item.selectedIcon : item.icon,
                size: 20,
                color: iconColor,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: selected ? scheme.primary : scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    item.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _MoreQuickGrid extends StatelessWidget {
  const _MoreQuickGrid({
    required this.indices,
    required this.selectedIndex,
    required this.onSelect,
  });

  final List<int> indices;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < indices.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: _MoreQuickTile(
              item: _navItems[indices[i]],
              selected: selectedIndex == indices[i],
              onTap: () => onSelect(indices[i]),
            ),
          ),
        ],
      ],
    );
  }
}

class _MoreQuickTile extends StatelessWidget {
  const _MoreQuickTile({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _Destination item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = selected ? scheme.primary : item.accent;
    return Material(
      color: selected ? scheme.primaryContainer : scheme.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? scheme.primary.withValues(alpha: 0.35)
                  : scheme.outlineVariant,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: selected ? scheme.surface : scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  selected ? item.selectedIcon : item.icon,
                  size: 20,
                  color: color,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected ? scheme.primary : scheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DesktopWorkspace extends StatelessWidget {
  const _DesktopWorkspace({
    required this.active,
    required this.selectedIndex,
    required this.onSelect,
    required this.child,
    required this.onQuickSale,
    required this.onOpenCart,
    required this.onOpenBusiness,
    this.fullWidthContent = false,
  });

  final _Destination active;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final Widget child;
  final VoidCallback onQuickSale;
  final VoidCallback onOpenCart;
  final VoidCallback onOpenBusiness;
  final bool fullWidthContent;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _WorkspaceCommandBar(
          active: active,
          selectedIndex: selectedIndex,
          onSelect: onSelect,
          onQuickSale: onQuickSale,
          onOpenCart: onOpenCart,
          onOpenBusiness: onOpenBusiness,
        ),
        Divider(
          height: 1,
          thickness: 1,
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
        Expanded(child: child),
      ],
    );
  }
}

class _WorkspaceCommandBar extends StatelessWidget {
  const _WorkspaceCommandBar({
    required this.active,
    required this.selectedIndex,
    required this.onSelect,
    required this.onQuickSale,
    required this.onOpenCart,
    required this.onOpenBusiness,
  });

  final _Destination active;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onQuickSale;
  final VoidCallback onOpenCart;
  final VoidCallback onOpenBusiness;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final provider = context.watch<AppProvider>();

    Widget actions() => Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _StoreIdentityButton(
              username: provider.username,
              storeName: provider.storeName,
              logoUrl: provider.storeLogoUrl,
              onPressed: onOpenBusiness,
            ),
            FilledButton.icon(
              onPressed: onQuickSale,
              icon: const Icon(Icons.bolt_rounded, size: 18),
              label: const Text('New sale'),
            ),
            _HeaderActionIcon(
              onPressed: onOpenCart,
              tooltip: 'Current sale',
              child: Badge(
                isLabelVisible: provider.cartCount > 0,
                label: Text(formatQuantity(provider.cartCount)),
                backgroundColor: scheme.primary,
                textColor: scheme.onPrimary,
                child: Icon(
                  Icons.shopping_bag_outlined,
                  color: scheme.onSurface.withValues(alpha: .82),
                ),
              ),
            ),
          ],
        );

    return ColoredBox(
      color: scheme.surface,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            child: Row(
              children: [
                Expanded(child: _BrandSummary(active: active)),
                const SizedBox(width: 16),
                Flexible(child: actions()),
              ],
            ),
          ),
          Divider(height: 1, color: scheme.outlineVariant),
          SizedBox(
            height: 46,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              itemCount: _navItems.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (context, index) => _WorkspaceTab(
                item: _navItems[index],
                selected: selectedIndex == index,
                onTap: () => onSelect(index),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactWorkspace extends StatelessWidget {
  const _CompactWorkspace({
    required this.active,
    required this.child,
    required this.onOpenCart,
    required this.onOpenBusiness,
  });

  final _Destination active;
  final Widget child;
  final VoidCallback onOpenCart;
  final VoidCallback onOpenBusiness;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _CompactHeader(
          active: active,
          onOpenCart: onOpenCart,
          onOpenBusiness: onOpenBusiness,
        ),
        Divider(
          height: 1,
          thickness: 1,
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
        Expanded(child: child),
      ],
    );
  }
}

class _CompactHeader extends StatelessWidget {
  const _CompactHeader({
    required this.active,
    required this.onOpenCart,
    required this.onOpenBusiness,
  });

  final _Destination active;
  final VoidCallback onOpenCart;
  final VoidCallback onOpenBusiness;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final provider = context.watch<AppProvider>();
    final phone = Ui.isPhone(context);

    return Container(
      height: 54,
      color: scheme.surface,
      padding: const EdgeInsets.fromLTRB(8, 0, 10, 0),
      child: Row(
        children: [
          if (provider.selectedNavIndex != 0) ...[
            IconButton(
              tooltip: 'Back',
              onPressed: provider.goBack,
              icon: Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 19,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(width: 2),
          ] else ...[
            const SizedBox(width: 6),
            const SuperBillLogo(size: 34),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  active.title == 'Home' ? 'SuperBill' : active.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    color: scheme.onSurface,
                  ),
                ),
                Text(
                  _formatToday(DateTime.now()),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          _StoreIdentityButton(
            username: provider.username,
            storeName: provider.storeName,
            logoUrl: provider.storeLogoUrl,
            onPressed: onOpenBusiness,
            compact: true,
          ),
          const SizedBox(width: 4),
          _HeaderActionIcon(
            onPressed: onOpenCart,
            tooltip: 'Current sale',
            child: Badge(
              isLabelVisible: provider.cartCount > 0,
              label: Text(formatQuantity(provider.cartCount)),
              backgroundColor: scheme.primary,
              textColor: scheme.onPrimary,
              child: Icon(
                Icons.shopping_cart_outlined,
                color: scheme.onSurface,
                size: phone ? 19 : 21,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BrandSummary extends StatelessWidget {
  const _BrandSummary({required this.active});

  final _Destination active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SuperBillLogo(size: 40),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'SuperBill',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(
                '${active.title} · ${_formatToday(DateTime.now())}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BottomWorkspaceBar extends StatelessWidget {
  const _BottomWorkspaceBar({
    required this.selectedIndex,
    required this.onSelect,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final phone = Ui.isPhone(context);

    return SafeArea(
      top: false,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surface,
          border: Border(
            top: BorderSide(color: scheme.outlineVariant),
          ),
          boxShadow: [
            BoxShadow(
              color: scheme.shadow.withValues(alpha: .035),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: NavigationBar(
          height: phone ? 60 : 64,
          selectedIndex: selectedIndex,
          onDestinationSelected: onSelect,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.point_of_sale_outlined),
              selectedIcon: Icon(Icons.point_of_sale_rounded),
              label: 'Sell',
            ),
            NavigationDestination(
              icon: Icon(Icons.inventory_2_outlined),
              selectedIcon: Icon(Icons.inventory_2_rounded),
              label: 'Products',
            ),
            NavigationDestination(
              icon: Icon(Icons.account_tree_outlined),
              selectedIcon: Icon(Icons.account_tree_rounded),
              label: 'Categories',
            ),
            NavigationDestination(
              icon: Icon(Icons.dashboard_customize_outlined),
              selectedIcon: Icon(Icons.dashboard_customize_rounded),
              label: 'More',
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkspaceTab extends StatelessWidget {
  const _WorkspaceTab({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _Destination item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Tooltip(
      message: item.subtitle,
      child: Material(
        color: selected
            ? scheme.primary.withValues(alpha: .14)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected
                  ? scheme.primary.withValues(alpha: .28)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selected ? item.selectedIcon : item.icon,
                size: 16,
                color: selected ? scheme.primary : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Text(
                item.title,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight:
                          selected ? FontWeight.w700 : FontWeight.w600,
                      color:
                          selected ? scheme.primary : scheme.onSurface,
                    ),
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _Destination item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = item.accent;

    return Material(
      color: selected
          ? accent.withValues(alpha: .12)
          : accent.withValues(alpha: .045),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: selected ? .18 : .11),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  selected ? item.selectedIcon : item.icon,
                  color: accent,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: selected ? accent : scheme.onSurface,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StoreIdentityButton extends StatelessWidget {
  const _StoreIdentityButton({
    required this.username,
    required this.storeName,
    required this.logoUrl,
    required this.onPressed,
    this.compact = false,
  });

  final String username;
  final String storeName;
  final String logoUrl;
  final VoidCallback onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final accountName = username.trim().isEmpty ? 'Business' : username.trim();
    final displayName =
        storeName.trim().isEmpty ? accountName : storeName.trim();
    final avatar = _StoreIdentityAvatar(
      logoUrl: logoUrl,
      fallback: displayName,
      compact: compact,
    );

    return Tooltip(
      message: 'Open business profile',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(compact ? 14 : 16),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 4 : 10,
              vertical: compact ? 4 : 7,
            ),
            decoration: BoxDecoration(
              color: scheme.secondary.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(compact ? 14 : 16),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: compact
                ? avatar
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      avatar,
                      const SizedBox(width: 9),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 150),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                            if (displayName != accountName)
                              Text(
                                accountName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: scheme.onSurface
                                          .withValues(alpha: .62),
                                    ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _StoreIdentityAvatar extends StatelessWidget {
  const _StoreIdentityAvatar({
    required this.logoUrl,
    required this.fallback,
    required this.compact,
  });

  final String logoUrl;
  final String fallback;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 32.0 : 38.0;
    final scheme = Theme.of(context).colorScheme;
    final initial =
        fallback.trim().isEmpty ? 'B' : fallback.trim()[0].toUpperCase();
    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: logoUrl.trim().isEmpty
            ? ColoredBox(
                color: scheme.primary,
                child: Center(
                  child: Text(
                    initial,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: scheme.onPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
              )
            : Image.network(
                logoUrl,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => ColoredBox(
                  color: scheme.primary,
                  child: Center(
                    child: Text(initial,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              color: scheme.onPrimary,
                              fontWeight: FontWeight.w700,
                            )),
                  ),
                ),
              ),
      ),
    );
  }
}

class _HeaderActionIcon extends StatelessWidget {
  const _HeaderActionIcon({
    required this.onPressed,
    required this.tooltip,
    required this.child,
  });

  final VoidCallback onPressed;
  final String tooltip;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final phone = Ui.isPhone(context);

    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      style: IconButton.styleFrom(
        backgroundColor: scheme.surface.withValues(alpha: .88),
        minimumSize: Size.square(phone ? 40 : 44),
        padding: EdgeInsets.zero,
        side: BorderSide(color: scheme.outlineVariant),
      ),
      icon: child,
    );
  }
}

String _formatToday(DateTime date) {
  const months = [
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
  return '${months[date.month - 1]} ${date.day}, ${date.year}';
}

class _Destination {
  const _Destination({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selectedIcon,
    required this.accent,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final IconData selectedIcon;
  final Color accent;
}
