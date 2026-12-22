import 'package:flutter/material.dart';

import '../utils/money_format.dart';
import '../utils/quantity_utils.dart';

/// Scoped visual tokens matching the clean split-pane catalogue layout.
abstract final class CataloguePalette {
  static const background = Color(0xFFFFFFFF);
  static const divider = Color(0xFFECEEF2);
  static const railItemBg = Color(0xFFF4F5F7);
  static const railSelectedBg = Color(0xFFF5EEFB);
  static const accent = Color(0xFFE11D6D);
  static const accentSoft = Color(0xFFFDECF3);
  static const priceGreen = Color(0xFF1B8A3D);
  static const imageBorder = Color(0xFFE6E9EE);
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
    final showSearch = _searching || widget.searchController.text.isNotEmpty;

    return ColoredBox(
      color: CataloguePalette.background,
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
          const Divider(height: 1, thickness: 1, color: CataloguePalette.divider),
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
                  gridContent = const Center(
                    child: CircularProgressIndicator(
                      color: CataloguePalette.accent,
                    ),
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
                        return const Center(
                          child: CircularProgressIndicator(
                            color: CataloguePalette.accent,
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
                          color: CataloguePalette.accent,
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
                        const VerticalDivider(
                          width: 1,
                          thickness: 1,
                          color: CataloguePalette.divider,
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
    if (searching) {
      return Container(
        height: 54,
        color: CataloguePalette.background,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          children: [
            IconButton(
              onPressed: onCloseSearch,
              tooltip: 'Close search',
              icon: const Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 19,
                color: CataloguePalette.textPrimary,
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
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: CataloguePalette.textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Search products',
                    hintStyle: const TextStyle(
                      fontSize: 14,
                      color: CataloguePalette.textSecondary,
                    ),
                    filled: true,
                    fillColor: CataloguePalette.railItemBg,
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
                      borderSide: const BorderSide(
                        color: CataloguePalette.accent,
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
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: CataloguePalette.textSecondary,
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
      color: CataloguePalette.background,
      padding: const EdgeInsets.fromLTRB(16, 0, 6, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
                color: CataloguePalette.textPrimary,
              ),
            ),
          ),
          ...actions,
          IconButton(
            onPressed: onOpenSearch,
            tooltip: 'Search',
            icon: const Icon(
              Icons.search_rounded,
              size: 24,
              color: CataloguePalette.textPrimary,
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
    final total = categories.length + (showAllOption ? 1 : 0);
    final boxSize = compact ? 50.0 : 58.0;

    return ColoredBox(
      color: CataloguePalette.background,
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
                        ? CataloguePalette.railSelectedBg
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
                              ? Colors.white
                              : CataloguePalette.railItemBg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: isAll
                            ? Icon(
                                Icons.grid_view_rounded,
                                size: compact ? 24 : 26,
                                color: selected
                                    ? CataloguePalette.accent
                                    : CataloguePalette.textSecondary,
                              )
                            : imageUrl.isNotEmpty
                                ? Image.network(
                                    imageUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Icon(
                                      Icons.category_outlined,
                                      size: compact ? 22 : 24,
                                      color: selected
                                          ? CataloguePalette.accent
                                          : CataloguePalette.textSecondary,
                                    ),
                                  )
                                : Icon(
                                    Icons.category_outlined,
                                    size: compact ? 22 : 24,
                                    color: selected
                                        ? CataloguePalette.accent
                                        : CataloguePalette.textSecondary,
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
                          color: selected
                              ? CataloguePalette.accent
                              : CataloguePalette.textPrimary,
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
                      decoration: const BoxDecoration(
                        color: CataloguePalette.accent,
                        borderRadius: BorderRadius.horizontal(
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

/// Unified product card matching the screenshot layout across Sell, Products,
/// and Categories. Contains only real product data (no offers, ads, or ratings).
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
                color: CataloguePalette.imageBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: CataloguePalette.imageBorder),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(11),
                    child: imageUrl.isEmpty
                        ? const _ProductPlaceholder()
                        : Image.network(
                            imageUrl,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                const _ProductPlaceholder(),
                          ),
                  ),
                  if (onToggleFavourite != null)
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Material(
                        color: Colors.white.withValues(alpha: 0.9),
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
                                  ? CataloguePalette.accent
                                  : CataloguePalette.textSecondary,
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
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: CataloguePalette.imageBorder),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.edit_outlined,
                          size: 16,
                          color: CataloguePalette.accent,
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
              color: CataloguePalette.priceGreen,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '₹$price',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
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
            style: const TextStyle(
              color: CataloguePalette.textPrimary,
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
                  ? CataloguePalette.danger
                  : CataloguePalette.textSecondary,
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
  const _ProductPlaceholder();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Icon(
        Icons.inventory_2_outlined,
        size: 30,
        color: Color(0xFFB7C0CC),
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
    return Material(
      color: Colors.white,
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
                  ? CataloguePalette.accent.withValues(alpha: 0.72)
                  : CataloguePalette.imageBorder,
              width: 1.3,
            ),
          ),
          child: Icon(
            Icons.add_rounded,
            size: 20,
            color: enabled
                ? CataloguePalette.accent
                : const Color(0xFFB7C0CC),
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
    return Material(
      color: CataloguePalette.accent,
      borderRadius: BorderRadius.circular(9),
      elevation: 2,
      shadowColor: CataloguePalette.accent.withValues(alpha: 0.3),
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
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 7, vertical: 6),
                child: Icon(
                  Icons.remove_rounded,
                  size: 16,
                  color: Colors.white,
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
                    style: const TextStyle(
                      color: Colors.white,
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
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.45),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Floating bottom cart bar styled after the screenshot (without offer text).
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
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: CataloguePalette.divider),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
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
              icon: const Icon(
                Icons.delete_outline_rounded,
                size: 20,
                color: CataloguePalette.textSecondary,
              ),
            )
          else
            const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '₹${formatMoney(total)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: CataloguePalette.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          Material(
            color: CataloguePalette.accent,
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
                    const Icon(
                      Icons.shopping_cart_outlined,
                      size: 18,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 6),
                    const Text(
                      'Cart',
                      style: TextStyle(
                        color: Colors.white,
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
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        formatQuantity(itemCount),
                        style: const TextStyle(
                          color: CataloguePalette.accent,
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
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 36, color: const Color(0xFFB7C0CC)),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: CataloguePalette.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact horizontal filter strip matching the screenshot, exposing only the
/// real filters supported by `GET /api/products` (`SortByMostSold`,
/// `IsFavourite`, `MinPrice`, `MaxPrice`).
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
      backgroundColor: Colors.white,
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
    return Container(
      height: 50,
      color: CataloguePalette.background,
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
    final active = activeCount > 0;
    return Material(
      color: active ? CataloguePalette.accentSoft : Colors.white,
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
              color: active
                  ? CataloguePalette.accent
                  : CataloguePalette.imageBorder,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.tune_rounded,
                size: 18,
                color: active
                    ? CataloguePalette.accent
                    : CataloguePalette.textPrimary,
              ),
              if (active) ...[
                const SizedBox(width: 4),
                Container(
                  constraints: const BoxConstraints(minWidth: 16),
                  height: 16,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: CataloguePalette.accent,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$activeCount',
                    style: const TextStyle(
                      color: Colors.white,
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
    final fg = selected ? CataloguePalette.accent : CataloguePalette.textPrimary;
    return Material(
      color: selected ? CataloguePalette.accentSoft : Colors.white,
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
              color: selected
                  ? CataloguePalette.accent
                  : CataloguePalette.imageBorder,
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
                  const Expanded(
                    child: Text(
                      'Filters',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: CataloguePalette.textPrimary,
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
                    child: const Text(
                      'Reset',
                      style: TextStyle(
                        color: CataloguePalette.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const Divider(height: 16, color: CataloguePalette.divider),
              const Text(
                'Sort by',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: CataloguePalette.textPrimary,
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
                activeTrackColor: CataloguePalette.accent,
                title: const Text(
                  'Favourites only',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: CataloguePalette.textPrimary,
                  ),
                ),
                value: _favouritesOnly,
                onChanged: (value) => setState(() => _favouritesOnly = value),
              ),
              const SizedBox(height: 10),
              const Text(
                'Price range (₹)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: CataloguePalette.textPrimary,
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
                      decoration: InputDecoration(
                        hintText: 'Min ₹',
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(
                            color: CataloguePalette.imageBorder,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      '–',
                      style: TextStyle(color: CataloguePalette.textSecondary),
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
                      decoration: InputDecoration(
                        hintText: 'Max ₹',
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(
                            color: CataloguePalette.imageBorder,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 8),
                Text(
                  _errorText!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: CataloguePalette.danger,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _apply,
                style: FilledButton.styleFrom(
                  backgroundColor: CataloguePalette.accent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                child: const Text(
                  'Apply filters',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
