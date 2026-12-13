import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/api_config.dart';
import '../../providers/app_provider.dart';
import '../../services/api_service.dart';
import '../../services/catalogue_service.dart';
import '../../utils/quantity_utils.dart';
import '../../widgets/cart_checkout.dart';
import '../../widgets/workspace_ui.dart';

class PosCheckoutView extends StatefulWidget {
  const PosCheckoutView({super.key});

  @override
  State<PosCheckoutView> createState() => _PosCheckoutViewState();
}

class _PosCheckoutViewState extends State<PosCheckoutView> {
  bool _isLoading = true;
  bool _isLoadingMore = false;
  List<dynamic> _products = [];
  List<dynamic> _categories = [];
  String _searchTerm = '';
  int? _selectedCategoryId;
  int _currentPage = 1;
  bool _hasMore = true;
  Timer? _searchDebounce;
  final ScrollController _productsController = ScrollController();

  // Match the API's supported page limit. Categories was already using 30,
  // which is why it continued to show products while Sell did not.
  static const _pageSize = 30;

  @override
  void initState() {
    super.initState();
    _productsController.addListener(_loadMoreWhenNeeded);
    _loadCatalogue();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _productsController
      ..removeListener(_loadMoreWhenNeeded)
      ..dispose();
    super.dispose();
  }

  Future<void> _loadCatalogue() async {
    // Load categories first: the reliable all-products fallback below needs
    // their ids. Running these in parallel caused Sell to issue an empty
    // unfiltered request before categories arrived.
    await _fetchCategories();
    await _fetchAvailableProducts(reset: true);
  }

  Future<void> _fetchCategories() async {
    try {
      final res = await ApiService.get(ApiConfig.categories);
      if (res['success'] == true && mounted) {
        setState(() => _categories = res['data'] ?? []);
      }
    } catch (_) {
      // Selling can still continue without category filters.
    }
  }

  void _loadMoreWhenNeeded() {
    if (_productsController.hasClients &&
        _productsController.position.extentAfter < 320) {
      _fetchAvailableProducts();
    }
  }

  Future<void> _fetchAvailableProducts({bool reset = false}) async {
    if (_isLoadingMore || (!reset && (!_hasMore || _isLoading))) return;
    final nextPage = reset ? 1 : _currentPage + 1;
    setState(() {
      if (reset) {
        _isLoading = true;
        _hasMore = true;
      } else {
        _isLoadingMore = true;
      }
    });
    try {
      final loadByCategory =
          _selectedCategoryId == null && _categories.isNotEmpty;
      if (loadByCategory && !reset) {
        setState(() => _isLoadingMore = false);
        return;
      }
      List<Map<String, dynamic>> items;
      if (loadByCategory) {
        items = await CatalogueService.fetchAcrossCategories(
          _categories,
          searchTerm: _searchTerm,
          pageSize: _pageSize,
        );
        if (items.isEmpty) {
          try {
            items = await CatalogueService.fetchProducts(
              searchTerm: _searchTerm,
              pageSize: _pageSize,
            );
          } catch (_) {}
        }
      } else {
        items = await CatalogueService.fetchProducts(
          categoryId: _selectedCategoryId,
          searchTerm: _searchTerm,
          page: nextPage,
          pageSize: _pageSize,
        );
      }
      if (mounted) {
        setState(() {
          _products = reset ? items : [..._products, ...items];
          _currentPage = nextPage;
          _hasMore = !loadByCategory && items.length >= _pageSize;
          _isLoading = false;
          _isLoadingMore = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isLoadingMore = false;
        });
      }
    }
  }

  void _setSearch(String value) {
    _searchTerm = value;
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      _fetchAvailableProducts(reset: true);
    });
  }

  void _selectCategory(int? categoryId) {
    if (_selectedCategoryId == categoryId) return;
    setState(() => _selectedCategoryId = categoryId);
    _fetchAvailableProducts(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<AppProvider>(context);
    final compact = MediaQuery.sizeOf(context).width < 760;
    return WorkspacePage(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (provider.cartItems.isNotEmpty)
            Row(
              children: [
                const Spacer(),
                StatusPill(
                  label:
                      '${formatQuantity(provider.cartCount)} · ₹${provider.cartTotal.toStringAsFixed(0)}',
                  color: Theme.of(context).colorScheme.primary,
                ),
              ],
            ),
          if (provider.cartItems.isNotEmpty) const SizedBox(height: 8),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 990;
                final catalogue = _ProductBrowser(
                  categories: _categories,
                  selectedCategoryId: _selectedCategoryId,
                  onSelectCategory: _selectCategory,
                  onSearchChanged: _setSearch,
                  isLoading: _isLoading,
                  isLoadingMore: _isLoadingMore,
                  products: _products,
                  controller: _productsController,
                );
                return wide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(flex: 6, child: catalogue),
                          const SizedBox(width: 16),
                          SizedBox(
                            width: 320,
                            child: CartPanel(pageContext: context),
                          ),
                        ],
                      )
                    : catalogue;
              },
            ),
          ),
          if (compact && provider.cartItems.isNotEmpty) ...[
            const SizedBox(height: 12),
            const CartSummaryBar(),
          ],
        ],
      ),
    );
  }
}

class _ProductBrowser extends StatelessWidget {
  const _ProductBrowser({
    required this.categories,
    required this.selectedCategoryId,
    required this.onSelectCategory,
    required this.onSearchChanged,
    required this.isLoading,
    required this.isLoadingMore,
    required this.products,
    required this.controller,
  });

  final List<dynamic> categories;
  final int? selectedCategoryId;
  final ValueChanged<int?> onSelectCategory;
  final ValueChanged<String> onSearchChanged;
  final bool isLoading;
  final bool isLoadingMore;
  final List<dynamic> products;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    return SurfacePanel(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final phone = constraints.maxWidth < 460;
          final columns = phone
              ? 1
              : math.max(
                  1,
                  (constraints.maxWidth / 214).floor(),
                );
          final useList = phone;
          final cardExtent = columns == 1 && !useList
              ? 128.0
              : phone
                  ? 194.0
                  : 236.0;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: constraints.maxWidth < 420 ? constraints.maxWidth : 320,
                child: TextField(
                  onChanged: onSearchChanged,
                  decoration: const InputDecoration(
                    hintText: 'Search product',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: categories.length + 1,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, index) {
                    final category = index == 0 ? null : categories[index - 1];
                    final id = category?['id'] as int?;
                    final selected = selectedCategoryId == id;
                    return FilterChip(
                      selected: selected,
                      showCheckmark: false,
                      label: Text(category?['name'] ?? 'All products'),
                      onSelected: (_) => onSelectCategory(id),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : products.isEmpty
                        ? const EmptyCanvas(
                            icon: Icons.point_of_sale_outlined,
                            title: 'No products found',
                            detail:
                                'Try another category or a different search.',
                          )
                        : useList
                            ? ListView.separated(
                                controller: controller,
                                itemCount:
                                    products.length + (isLoadingMore ? 1 : 0),
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (_, index) {
                                  if (index == products.length) {
                                    return const Padding(
                                      padding:
                                          EdgeInsets.symmetric(vertical: 16),
                                      child: Center(
                                        child: CircularProgressIndicator(),
                                      ),
                                    );
                                  }
                                  final product = Map<String, dynamic>.from(
                                      products[index] as Map);
                                  return _SellProductCard(
                                    product: product,
                                    compact: true,
                                  );
                                },
                              )
                            : GridView.builder(
                                controller: controller,
                                itemCount:
                                    products.length + (isLoadingMore ? 1 : 0),
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: columns,
                                  mainAxisSpacing: 12,
                                  crossAxisSpacing: 12,
                                  mainAxisExtent: cardExtent,
                                ),
                                itemBuilder: (_, index) {
                                  if (index == products.length) {
                                    return const Center(
                                      child: CircularProgressIndicator(),
                                    );
                                  }
                                  final product = Map<String, dynamic>.from(
                                      products[index] as Map);
                                  return _SellProductCard(
                                    product: product,
                                    compact: columns == 1,
                                    dense: phone,
                                  );
                                },
                              ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SellProductCard extends StatelessWidget {
  const _SellProductCard({
    required this.product,
    required this.compact,
    this.dense = false,
  });

  final Map<String, dynamic> product;
  final bool compact;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final scheme = Theme.of(context).colorScheme;
    final stock = quantityValue(product['stockQuantity']);
    final selectedQuantity =
        quantityValue(provider.cartItems[product['id']]?['quantity']);
    final productId = product['id'] as int;
    final imageUrl = (product['imageUrl'] ?? '').toString();

    Widget actionButton({
      required IconData icon,
      required VoidCallback? onTap,
      required Color color,
      required Color iconColor,
    }) {
      final size = compact ? 34.0 : (dense ? 34.0 : 38.0);
      final radius = compact ? 12.0 : (dense ? 12.0 : 14.0);
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(radius),
          ),
          child: Icon(
            icon,
            size: compact ? 17 : 18,
            color: iconColor,
          ),
        ),
      );
    }

    final addAction = actionButton(
      icon: Icons.add_rounded,
      onTap: stock > 0 ? () => provider.addToCart(product) : null,
      color: stock > 0
          ? scheme.primary.withValues(alpha: .12)
          : scheme.surfaceContainerHighest.withValues(alpha: .42),
      iconColor:
          stock > 0 ? scheme.primary : scheme.onSurface.withValues(alpha: .34),
    );

    final removeAction = selectedQuantity > 0
        ? actionButton(
            icon: Icons.remove_rounded,
            onTap: () => provider.removeFromCart(productId),
            color: scheme.surfaceContainerHighest.withValues(alpha: .5),
            iconColor: scheme.onSurfaceVariant,
          )
        : null;

    final actionRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (removeAction != null) ...[
          removeAction,
          const SizedBox(width: 6),
        ],
        addAction,
      ],
    );

    Widget tappableCard(Widget child) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: stock > 0 ? () => provider.addToCart(product) : null,
          child: child,
        );

    if (compact) {
      return tappableCard(SurfacePanel(
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            _SellProductImage(
              imageUrl: imageUrl,
              compact: true,
              stock: stock,
              showStockBadge: false,
              selectedQuantity: selectedQuantity,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          (product['name'] ?? '').toString(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    fontSize: 15,
                                  ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      _StockBadge(stock: stock),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    (product['categoryName'] ?? 'Product').toString(),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.primary,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '₹${product['sellingPrice']}',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontSize: 15.5),
                        ),
                      ),
                      actionRow,
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ));
    }

    return tappableCard(SurfacePanel(
      padding: EdgeInsets.all(dense ? 9 : 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SellProductImage(
            imageUrl: imageUrl,
            dense: dense,
            stock: stock,
            selectedQuantity: selectedQuantity,
          ),
          SizedBox(height: dense ? 6 : 8),
          Text(
            (product['categoryName'] ?? 'Product').toString(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: scheme.primary,
                  letterSpacing: dense ? .7 : 1.2,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            (product['name'] ?? '').toString(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: dense
                ? Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    )
                : Theme.of(context).textTheme.titleSmall,
          ),
          SizedBox(height: dense ? 6 : 8),
          const Spacer(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      dense
                          ? '₹${product['sellingPrice']}'
                          : '₹${product['sellingPrice']} / ${productUnit(product)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: (dense
                              ? Theme.of(context).textTheme.titleSmall
                              : Theme.of(context).textTheme.labelLarge)
                          ?.copyWith(
                        color: stock > 0 ? scheme.primary : scheme.error,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              actionRow,
            ],
          ),
        ],
      ),
    ));
  }
}

class _SellProductImage extends StatelessWidget {
  const _SellProductImage({
    required this.imageUrl,
    required this.stock,
    this.compact = false,
    this.dense = false,
    this.showStockBadge = true,
    this.selectedQuantity = 0,
  });

  final String imageUrl;
  final double stock;
  final bool compact;
  final bool dense;
  final bool showStockBadge;
  final double selectedQuantity;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final borderRadius = BorderRadius.circular(dense ? 18 : 20);
    final image = Container(
      width: compact ? 72 : double.infinity,
      height: compact
          ? 72
          : dense
              ? 68
              : 82,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: .26),
        borderRadius: borderRadius,
      ),
      child: imageUrl.isEmpty
          ? Icon(
              Icons.inventory_2_outlined,
              color: scheme.onSurface.withValues(alpha: .34),
              size: dense ? 28 : 32,
            )
          : Image.network(
              imageUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Icon(
                Icons.inventory_2_outlined,
                color: scheme.onSurface.withValues(alpha: .34),
                size: dense ? 28 : 32,
              ),
            ),
    );

    if (selectedQuantity <= 0 && !showStockBadge) return image;

    return Stack(
      children: [
        image,
        if (showStockBadge)
          Positioned(
            top: 5,
            right: 5,
            child: _StockBadge(stock: stock),
          ),
        if (selectedQuantity > 0)
          Positioned(
            top: 5,
            left: 5,
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 5 : 6,
                vertical: compact ? 2 : 2.5,
              ),
              decoration: BoxDecoration(
                color: scheme.primary,
                borderRadius: BorderRadius.circular(999),
                boxShadow: [
                  BoxShadow(
                    color: scheme.shadow.withValues(alpha: .14),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                formatQuantity(selectedQuantity),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.onPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: compact ? 10 : 10.5,
                    ),
              ),
            ),
          ),
      ],
    );
  }
}

class _StockBadge extends StatelessWidget {
  const _StockBadge({required this.stock});

  final double stock;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final available = stock > 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: available ? scheme.surface : scheme.errorContainer,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: available
              ? scheme.outlineVariant
              : scheme.error.withValues(alpha: .35),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.inventory_2_outlined,
            size: 11,
            color: available ? scheme.secondary : scheme.error,
          ),
          const SizedBox(width: 3),
          Text(
            '${formatQuantity(stock)} left',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color: available ? scheme.onSurface : scheme.error,
                ),
          ),
        ],
      ),
    );
  }
}
