import 'package:flutter/material.dart';

import '../utils/money_format.dart';
import '../utils/quantity_utils.dart';

/// Backward-compatible color helper that points to the default palette.
/// Widgets inside `reference_catalogue_layout.dart` read `Theme.of(context)`
/// directly so live Light / Dark / Warm + Primary / Secondary updates work.
abstract final class CataloguePalette {
  static const background = Color(0xFFFFFFFF);
  static const divider = Color(0xFFECEEF2);
  static const railItemBg = Color(0xFFF4F5F7);
  static const railSelectedBg = Color(0xFFEFF6FF);
  static const accent = Color(0xFF2563EB);
  static const accentSoft = Color(0xFFEFF6FF);
  static const priceGreen = Color(0xFF1B8A3D);
  static const imageBorder = Color(0xFFE2E6EC);
  static const imageBg = Color(0xFFF8F9FB);
  static const textPrimary = Color(0xFF171A1F);
  static const textSecondary = Color(0xFF6B7280);
  static const danger = Color(0xFFDC2626);
}

/// API-backed catalogue filter state matching `ProductFilterDto`.
class CatalogueFilter {
  const CatalogueFilter({
    this.minPrice,
    this.maxPrice,
    this.favouritesOnly = false,
    this.sortByMostSold = false,
  });

  final double? minPrice;
  final double? maxPrice;
  final bool favouritesOnly;
  final bool sortByMostSold;

  bool get hasPriceFilter => minPrice != null || maxPrice != null;
  bool get hasAnyFilter => hasPriceFilter || favouritesOnly || sortByMostSold;

  int get activeCount =>
      (hasPriceFilter ? 1 : 0) +
      (favouritesOnly ? 1 : 0) +
      (sortByMostSold ? 1 : 0);

  String get priceLabel {
    if (minPrice != null && maxPrice != null) {
      return '₹${formatMoney(minPrice)}–₹${formatMoney(maxPrice)}';
    }
    if (minPrice != null) return '₹${formatMoney(minPrice)}+';
    if (maxPrice != null) return 'Up to ₹${formatMoney(maxPrice)}';
    return 'Price';
  }

  CatalogueFilter copyWith({
    double? minPrice,
    double? maxPrice,
    bool clearMinPrice = false,
    bool clearMaxPrice = false,
    bool? favouritesOnly,
    bool? sortByMostSold,
  }) {
    return CatalogueFilter(
      minPrice: clearMinPrice ? null : (minPrice ?? this.minPrice),
      maxPrice: clearMaxPrice ? null : (maxPrice ?? this.maxPrice),
      favouritesOnly: favouritesOnly ?? this.favouritesOnly,
      sortByMostSold: sortByMostSold ?? this.sortByMostSold,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CatalogueFilter &&
          other.minPrice == minPrice &&
          other.maxPrice == maxPrice &&
          other.favouritesOnly == favouritesOnly &&
          other.sortByMostSold == sortByMostSold;

  @override
  int get hashCode =>
      Object.hash(minPrice, maxPrice, favouritesOnly, sortByMostSold);
}

/// Shared header + left category rail + API filter strip + 2-column (responsive)
/// product grid used identically by Sell, Products, and Categories.
class ReferenceCatalogueLayout extends StatefulWidget {
  const ReferenceCatalogueLayout({
    super.key,
    required this.title,
    required this.categories,
    required this.selectedCategoryId,
    required this.onSelectCategory,
    required this.searchController,
    required this.onSearchChanged,
    required this.products,
    required this.productBuilder,
    this.showAllOption = true,
    this.headerActions = const [],
    this.filter,
    this.onFilterChanged,
    this.loading = false,
    this.loadingMore = false,
    this.scrollController,
    this.onRefresh,
    this.bottomBar,
    this.emptyMessage = 'No products found',
    this.emptyIcon = Icons.inventory_2_outlined,
  });

  final String title;
  final List<dynamic> categories;
  final int? selectedCategoryId;
  final ValueChanged<int?> onSelectCategory;
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final List<dynamic> products;
  final Widget Function(BuildContext context, Map<String, dynamic> product)
      productBuilder;
  final bool showAllOption;
  final List<Widget> headerActions;
  final CatalogueFilter? filter;
  final ValueChanged<CatalogueFilter>? onFilterChanged;
  final bool loading;
  final bool loadingMore;
  final ScrollController? scrollController;
  final Future<void> Function()? onRefresh;
  final Widget? bottomBar;
  final String emptyMessage;
  final IconData emptyIcon;

  @override
  State<ReferenceCatalogueLayout> createState() =>
      _ReferenceCatalogueLayoutState();
}

class _ReferenceCatalogueLayoutState extends State<ReferenceCatalogueLayout> {
  bool _searching = false;
  final FocusNode _searchFocus = FocusNode();

  @override
  void dispose() {
    _searchFocus.dispose();
    super.dispose();
  }

  void _openSearch() {
    setState(() => _searching = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  void _closeSearch() {
    _searchFocus.unfocus();
    final hadText = widget.searchController.text.isNotEmpty;
    widget.searchController.clear();
    setState(() => _searching = false);
    if (hadText) widget.onSearchChanged('');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final showSearch = _searching || widget.searchController.text.isNotEmpty;

    return ColoredBox(
      color: scheme.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CatalogueHeader(
            title: widget.title,
            searching: showSearch,
            searchController: widget.searchController,
            searchFocus: _searchFocus,
            onOpenSearch: _openSearch,
            onCloseSearch: _closeSearch,
            onSearchChanged: (value) {
              widget.onSearchChanged(value);
              setState(() {});
            },
            actions: widget.headerActions,
          ),
          Divider(height: 1, thickness: 1, color: scheme.outlineVariant),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 600;
                final railWidth = compact ? 80.0 : 108.0;
                final gridAvailableWidth =
                    (constraints.maxWidth - railWidth - 1).clamp(160.0, 4000.0);
                final columns = _columnCount(gridAvailableWidth);
                const horizontalPadding = 20.0;
                const spacing = 10.0;
                final cardWidth = (gridAvailableWidth -
                        horizontalPadding -
                        spacing * (columns - 1)) /
                    columns;
                final imageHeight = cardWidth.clamp(108.0, 176.0);
                final mainAxisExtent = imageHeight + 82.0;

                Widget gridContent;
                if (widget.loading) {
                  gridContent = Center(
                    child: CircularProgressIndicator(color: scheme.primary),
                  );
                } else if (widget.products.isEmpty) {
                  gridContent = _EmptyCatalogueState(
                    icon: widget.emptyIcon,
                    message: widget.emptyMessage,
                  );
                } else {
                  final grid = GridView.builder(
                    controller: widget.scrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      10,
                      10,
                      10,
                      widget.bottomBar != null ? 86 : 16,
                    ),
                    itemCount:
                        widget.products.length + (widget.loadingMore ? 1 : 0),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      mainAxisSpacing: 14,
                      crossAxisSpacing: spacing,
                      mainAxisExtent: mainAxisExtent,
                    ),
                    itemBuilder: (context, index) {
                      if (index == widget.products.length) {
                        return Center(
                          child: CircularProgressIndicator(
                            color: scheme.primary,
                          ),
                        );
                      }
                      final product = Map<String, dynamic>.from(
                        widget.products[index] as Map,
                      );
                      return widget.productBuilder(context, product);
                    },
                  );
                  gridContent = widget.onRefresh != null
                      ? RefreshIndicator(
                          color: scheme.primary,
                          onRefresh: widget.onRefresh!,
                          child: grid,
                        )
                      : grid;
                }

                return Stack(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          width: railWidth,
                          child: _CategoryRail(
                            categories: widget.categories,
                            selectedId: widget.selectedCategoryId,
                            showAllOption: widget.showAllOption,
                            compact: compact,
                            onSelect: widget.onSelectCategory,
                          ),
                        ),
                        VerticalDivider(
                          width: 1,
                          thickness: 1,
                          color: scheme.outlineVariant,
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (widget.filter != null &&
                                  widget.onFilterChanged != null)
                                _CatalogueFilterBar(
                                  filter: widget.filter!,
                                  onChanged: widget.onFilterChanged!,
                                ),
                              Expanded(child: gridContent),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (widget.bottomBar != null)
                      Positioned(
                        left: 10,
                        right: 10,
                        bottom: 10,
                        child: widget.bottomBar!,
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  static int _columnCount(double gridWidth) {
    if (gridWidth < 500) return 2;
    if (gridWidth < 740) return 3;
    if (gridWidth < 980) return 4;
    return 5;
  }
}

class _CatalogueHeader extends StatelessWidget {
  const _CatalogueHeader({
    required this.title,
    required this.searching,
    required this.searchController,
    required this.searchFocus,
    required this.onOpenSearch,
    required this.onCloseSearch,
    required this.onSearchChanged,
    required this.actions,
  });

  final String title;
  final bool searching;
  final TextEditingController searchController;
  final FocusNode searchFocus;
  final VoidCallback onOpenSearch;
  final VoidCallback onCloseSearch;
  final ValueChanged<String> onSearchChanged;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (searching) {
      return Container(
        height: 54,
        color: scheme.surface,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          children: [
            IconButton(
              onPressed: onCloseSearch,
              tooltip: 'Close search',
              icon: Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 19,
                color: scheme.onSurface,
              ),
            ),
            Expanded(
              child: SizedBox(
                height: 40,
                child: TextField(
                  controller: searchController,
                  focusNode: searchFocus,
                  onChanged: onSearchChanged,
                  textInputAction: TextInputAction.search,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: scheme.onSurface,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Search products',
                    hintStyle: TextStyle(
                      fontSize: 14,
                      color: scheme.onSurfaceVariant,
                    ),
                    filled: true,
                    fillColor: scheme.surfaceContainer,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: scheme.primary,
                        width: 1.2,
                      ),
                    ),
                    suffixIcon: searchController.text.isEmpty
                        ? null
                        : IconButton(
                            onPressed: () {
                              searchController.clear();
                              onSearchChanged('');
                            },
                            icon: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],
        ),
      );
    }

    return Container(
      height: 54,
      color: scheme.surface,
      padding: const EdgeInsets.fromLTRB(16, 0, 6, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
                color: scheme.onSurface,
              ),
            ),
          ),
          ...actions,
          IconButton(
            onPressed: onOpenSearch,
            tooltip: 'Search',
            icon: Icon(
              Icons.search_rounded,
              size: 24,
              color: scheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryRail extends StatelessWidget {
  const _CategoryRail({
    required this.categories,
    required this.selectedId,
    required this.showAllOption,
    required this.compact,
    required this.onSelect,
  });

  final List<dynamic> categories;
  final int? selectedId;
  final bool showAllOption;
  final bool compact;
  final ValueChanged<int?> onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final total = categories.length + (showAllOption ? 1 : 0);
    final boxSize = compact ? 50.0 : 58.0;

    return ColoredBox(
      color: scheme.surface,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: total,
        itemBuilder: (context, index) {
          final isAll = showAllOption && index == 0;
          final category = isAll
              ? null
              : Map<String, dynamic>.from(
                  categories[index - (showAllOption ? 1 : 0)] as Map,
                );
          final id = isAll ? null : category!['id'] as int?;
          final selected = id == selectedId;
          final label = isAll ? 'All' : (category!['name'] ?? '').toString();
          final imageUrl = isAll ? '' : (category!['imageUrl'] ?? '').toString();

          return InkWell(
            onTap: () => onSelect(id),
            child: Stack(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: double.infinity,
                  margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                  decoration: BoxDecoration(
                    color: selected
                        ? scheme.primaryContainer
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: boxSize,
                        height: boxSize,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: selected
                              ? scheme.surface
                              : scheme.surfaceContainer,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: isAll
                            ? Icon(
                                Icons.grid_view_rounded,
                                size: compact ? 24 : 26,
                                color: selected
                                    ? scheme.primary
                                    : scheme.onSurfaceVariant,
                              )
                            : imageUrl.isNotEmpty
                                ? Image.network(
                                    imageUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Icon(
                                      Icons.category_outlined,
                                      size: compact ? 22 : 24,
                                      color: selected
                                          ? scheme.primary
                                          : scheme.onSurfaceVariant,
                                    ),
                                  )
                                : Icon(
                                    Icons.category_outlined,
                                    size: compact ? 22 : 24,
                                    color: selected
                                        ? scheme.primary
                                        : scheme.onSurfaceVariant,
                                  ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: compact ? 10.5 : 11.5,
                          height: 1.2,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected ? scheme.primary : scheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  Positioned(
                    right: 0,
                    top: 14,
                    bottom: 14,
                    child: Container(
                      width: 3.5,
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        borderRadius: const BorderRadius.horizontal(
                          left: Radius.circular(4),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Unified product card used across Sell, Products, and Categories.
class CatalogueProductCard extends StatelessWidget {
  const CatalogueProductCard({
    super.key,
    required this.product,
    this.onTap,
    this.cartQuantity = 0,
    this.onAdd,
    this.onRemove,
    this.onEditQuantity,
    this.isFavourite,
    this.onToggleFavourite,
    this.showEditBadge = false,
  });

  final Map<String, dynamic> product;
  final VoidCallback? onTap;
  final double cartQuantity;
  final VoidCallback? onAdd;
  final VoidCallback? onRemove;
  final VoidCallback? onEditQuantity;
  final bool? isFavourite;
  final VoidCallback? onToggleFavourite;
  final bool showEditBadge;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final imageUrl = (product['imageUrl'] ?? '').toString();
    final name = (product['name'] ?? '').toString();
    final price = formatMoney(product['sellingPrice']);
    final stock = quantityValue(product['stockQuantity']);
    final inStock = stock > 0;
    final metaLabel =
        inStock ? formatProductQuantity(stock, product) : 'Out of stock';

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: scheme.outline),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(11),
                    child: imageUrl.isEmpty
                        ? _ProductPlaceholder(color: scheme.onSurfaceVariant)
                        : Image.network(
                            imageUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => _ProductPlaceholder(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                  ),
                  if (onToggleFavourite != null)
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Material(
                        color: scheme.surface.withValues(alpha: 0.92),
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: onToggleFavourite,
                          child: Padding(
                            padding: const EdgeInsets.all(5),
                            child: Icon(
                              (isFavourite ?? false)
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              size: 16,
                              color: (isFavourite ?? false)
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (onAdd != null)
                    Positioned(
                      right: 6,
                      bottom: 6,
                      child: cartQuantity > 0
                          ? _QuantityStepperPill(
                              quantity: cartQuantity,
                              onDecrease: onRemove,
                              onIncrease: inStock ? onAdd : null,
                              onEditQuantity: onEditQuantity,
                            )
                          : _AddIconButton(
                              enabled: inStock,
                              onTap: inStock ? onAdd : null,
                            ),
                    )
                  else if (showEditBadge)
                    Positioned(
                      right: 6,
                      bottom: 6,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: scheme.outline),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Icon(
                          Icons.edit_outlined,
                          size: 16,
                          color: scheme.primary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 7),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
            decoration: BoxDecoration(
              color: scheme.secondary,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '₹$price',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: scheme.onSecondary,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                height: 1.15,
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              height: 1.22,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            metaLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: !inStock || stock <= 5
                  ? scheme.error
                  : scheme.onSurfaceVariant,
              fontSize: 11,
              fontWeight: FontWeight.w500,
              height: 1.15,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductPlaceholder extends StatelessWidget {
  const _ProductPlaceholder({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Icon(
        Icons.inventory_2_outlined,
        size: 30,
        color: color.withValues(alpha: 0.4),
      ),
    );
  }
}

class _AddIconButton extends StatelessWidget {
  const _AddIconButton({
    required this.enabled,
    required this.onTap,
  });

  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(9),
      elevation: enabled ? 1.5 : 0,
      shadowColor: Colors.black.withValues(alpha: 0.14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: enabled
                  ? scheme.primary.withValues(alpha: 0.78)
                  : scheme.outline,
              width: 1.3,
            ),
          ),
          child: Icon(
            Icons.add_rounded,
            size: 20,
            color: enabled
                ? scheme.primary
                : scheme.onSurfaceVariant.withValues(alpha: 0.4),
          ),
        ),
      ),
    );
  }
}

class _QuantityStepperPill extends StatelessWidget {
  const _QuantityStepperPill({
    required this.quantity,
    required this.onDecrease,
    required this.onIncrease,
    required this.onEditQuantity,
  });

  final double quantity;
  final VoidCallback? onDecrease;
  final VoidCallback? onIncrease;
  final VoidCallback? onEditQuantity;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.primary,
      borderRadius: BorderRadius.circular(9),
      elevation: 2,
      shadowColor: scheme.primary.withValues(alpha: 0.3),
      child: SizedBox(
        height: 32,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: onDecrease,
              borderRadius: const BorderRadius.horizontal(
                left: Radius.circular(9),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
                child: Icon(
                  Icons.remove_rounded,
                  size: 16,
                  color: scheme.onPrimary,
                ),
              ),
            ),
            InkWell(
              onTap: onEditQuantity,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 20),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Text(
                    formatQuantity(quantity),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: scheme.onPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
            InkWell(
              onTap: onIncrease,
              borderRadius: const BorderRadius.horizontal(
                right: Radius.circular(9),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
                child: Icon(
                  Icons.add_rounded,
                  size: 16,
                  color: onIncrease != null
                      ? scheme.onPrimary
                      : scheme.onPrimary.withValues(alpha: 0.45),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Floating bottom cart bar matching the active theme.
class CatalogueCartBar extends StatelessWidget {
  const CatalogueCartBar({
    super.key,
    required this.itemCount,
    required this.total,
    required this.onOpenCart,
    this.onClear,
  });

  final double itemCount;
  final double total;
  final VoidCallback onOpenCart;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          if (onClear != null)
            IconButton(
              onPressed: onClear,
              tooltip: 'Clear cart',
              visualDensity: VisualDensity.compact,
              icon: Icon(
                Icons.delete_outline_rounded,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
            )
          else
            const SizedBox(width: 10),
          Expanded(
            child: Text(
              '₹${formatMoney(total)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: scheme.onSurface,
              ),
            ),
          ),
          Material(
            color: scheme.primary,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              onTap: onOpenCart,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.shopping_cart_outlined,
                      size: 18,
                      color: scheme.onPrimary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Cart',
                      style: TextStyle(
                        color: scheme.onPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      constraints: const BoxConstraints(minWidth: 22),
                      height: 22,
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: scheme.onPrimary,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        formatQuantity(itemCount),
                        style: TextStyle(
                          color: scheme.primary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyCatalogueState extends StatelessWidget {
  const _EmptyCatalogueState({
    required this.icon,
    required this.message,
  });

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 36,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.45),
            ),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact horizontal filter strip exposing only real `GET /api/products`
/// filters (`SortByMostSold`, `IsFavourite`, `MinPrice`, `MaxPrice`).
class _CatalogueFilterBar extends StatelessWidget {
  const _CatalogueFilterBar({
    required this.filter,
    required this.onChanged,
  });

  final CatalogueFilter filter;
  final ValueChanged<CatalogueFilter> onChanged;

  Future<void> _openFilterSheet(BuildContext context) async {
    final result = await showModalBottomSheet<CatalogueFilter>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _CatalogueFilterSheet(initialFilter: filter),
    );
    if (result != null && result != filter) {
      onChanged(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: 50,
      color: scheme.surface,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        children: [
          _FilterIconChip(
            activeCount: filter.activeCount,
            onTap: () => _openFilterSheet(context),
          ),
          const SizedBox(width: 7),
          _FilterPillChip(
            label: 'Most Sold',
            selected: filter.sortByMostSold,
            onTap: () => onChanged(
              filter.copyWith(sortByMostSold: !filter.sortByMostSold),
            ),
          ),
          const SizedBox(width: 7),
          _FilterPillChip(
            label: 'Favourites',
            icon: filter.favouritesOnly
                ? Icons.favorite_rounded
                : Icons.favorite_border_rounded,
            selected: filter.favouritesOnly,
            onTap: () => onChanged(
              filter.copyWith(favouritesOnly: !filter.favouritesOnly),
            ),
          ),
          const SizedBox(width: 7),
          _FilterPillChip(
            label: filter.priceLabel,
            showDropdownArrow: true,
            selected: filter.hasPriceFilter,
            onTap: () => _openFilterSheet(context),
          ),
          if (filter.hasAnyFilter) ...[
            const SizedBox(width: 7),
            _FilterPillChip(
              label: 'Clear',
              selected: false,
              onTap: () => onChanged(const CatalogueFilter()),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterIconChip extends StatelessWidget {
  const _FilterIconChip({
    required this.activeCount,
    required this.onTap,
  });

  final int activeCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final active = activeCount > 0;
    return Material(
      color: active ? scheme.primaryContainer : scheme.surface,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: active ? scheme.primary : scheme.outline,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.tune_rounded,
                size: 18,
                color: active ? scheme.primary : scheme.onSurface,
              ),
              if (active) ...[
                const SizedBox(width: 4),
                Container(
                  constraints: const BoxConstraints(minWidth: 16),
                  height: 16,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$activeCount',
                    style: TextStyle(
                      color: scheme.onPrimary,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterPillChip extends StatelessWidget {
  const _FilterPillChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.showDropdownArrow = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final bool showDropdownArrow;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = selected ? scheme.primary : scheme.onSurface;
    return Material(
      color: selected ? scheme.primaryContainer : scheme.surface,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? scheme.primary : scheme.outline,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 15, color: fg),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: fg,
                ),
              ),
              if (showDropdownArrow) ...[
                const SizedBox(width: 2),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 16,
                  color: fg,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CatalogueFilterSheet extends StatefulWidget {
  const _CatalogueFilterSheet({required this.initialFilter});

  final CatalogueFilter initialFilter;

  @override
  State<_CatalogueFilterSheet> createState() => _CatalogueFilterSheetState();
}

class _CatalogueFilterSheetState extends State<_CatalogueFilterSheet> {
  late bool _favouritesOnly;
  late bool _sortByMostSold;
  late final TextEditingController _minPriceController;
  late final TextEditingController _maxPriceController;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _favouritesOnly = widget.initialFilter.favouritesOnly;
    _sortByMostSold = widget.initialFilter.sortByMostSold;
    _minPriceController = TextEditingController(
      text: widget.initialFilter.minPrice != null
          ? formatMoney(widget.initialFilter.minPrice)
          : '',
    );
    _maxPriceController = TextEditingController(
      text: widget.initialFilter.maxPrice != null
          ? formatMoney(widget.initialFilter.maxPrice)
          : '',
    );
  }

  @override
  void dispose() {
    _minPriceController.dispose();
    _maxPriceController.dispose();
    super.dispose();
  }

  void _apply() {
    final minText = _minPriceController.text.trim();
    final maxText = _maxPriceController.text.trim();
    final minPrice = minText.isEmpty ? null : double.tryParse(minText);
    final maxPrice = maxText.isEmpty ? null : double.tryParse(maxText);

    if (minText.isNotEmpty && (minPrice == null || minPrice < 0)) {
      setState(() => _errorText = 'Enter a valid minimum price.');
      return;
    }
    if (maxText.isNotEmpty && (maxPrice == null || maxPrice < 0)) {
      setState(() => _errorText = 'Enter a valid maximum price.');
      return;
    }
    if (minPrice != null && maxPrice != null && minPrice > maxPrice) {
      setState(() => _errorText = 'Min price cannot be greater than max price.');
      return;
    }

    Navigator.pop(
      context,
      CatalogueFilter(
        minPrice: minPrice,
        maxPrice: maxPrice,
        favouritesOnly: _favouritesOnly,
        sortByMostSold: _sortByMostSold,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(18, 16, 18, 18 + bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Filters',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _favouritesOnly = false;
                        _sortByMostSold = false;
                        _minPriceController.clear();
                        _maxPriceController.clear();
                        _errorText = null;
                      });
                    },
                    child: const Text('Reset'),
                  ),
                ],
              ),
              Divider(height: 16, color: scheme.outlineVariant),
              Text(
                'Sort by',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  _FilterPillChip(
                    label: 'Newest',
                    selected: !_sortByMostSold,
                    onTap: () => setState(() => _sortByMostSold = false),
                  ),
                  _FilterPillChip(
                    label: 'Most Sold',
                    selected: _sortByMostSold,
                    onTap: () => setState(() => _sortByMostSold = true),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Favourites only',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
                value: _favouritesOnly,
                onChanged: (value) => setState(() => _favouritesOnly = value),
              ),
              const SizedBox(height: 10),
              Text(
                'Price range (₹)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _minPriceController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) {
                        if (_errorText != null) setState(() => _errorText = null);
                      },
                      decoration: const InputDecoration(
                        hintText: 'Min ₹',
                        isDense: true,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      '–',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _maxPriceController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) {
                        if (_errorText != null) setState(() => _errorText = null);
                      },
                      decoration: const InputDecoration(
                        hintText: 'Max ₹',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 8),
                Text(
                  _errorText!,
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _apply,
                child: const Text('Apply filters'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
