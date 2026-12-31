import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/api_config.dart';
import '../../providers/app_provider.dart';
import '../../services/api_service.dart';
import '../../services/catalogue_service.dart';
import '../../utils/quantity_utils.dart';
import '../../utils/subscription_access.dart';
import '../../widgets/cart_checkout.dart';
import '../../widgets/reference_catalogue_layout.dart';

class PosCheckoutView extends StatefulWidget {
  const PosCheckoutView({super.key});

  @override
  State<PosCheckoutView> createState() => _PosCheckoutViewState();
}

class _PosCheckoutViewState extends State<PosCheckoutView> {
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasSelectedAll = false;
  List<dynamic> _products = [];
  List<dynamic> _categories = [];
  String _searchTerm = '';
  int? _selectedCategoryId;
  CatalogueFilter _filter = const CatalogueFilter();
  int _currentPage = 1;
  bool _hasMore = true;
  Timer? _searchDebounce;
  final ScrollController _productsController = ScrollController();
  final TextEditingController _searchController = TextEditingController();

  // Match the API's supported page limit.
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
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadCatalogue({bool forceRefresh = false}) async {
    await _fetchCategories(forceRefresh: forceRefresh);
    await _fetchAvailableProducts(reset: true, forceRefresh: forceRefresh);
  }

  Future<void> _fetchCategories({bool forceRefresh = false}) async {
    try {
      final res = await ApiService.getCached(
        ApiConfig.categories,
        ttl: const Duration(minutes: 5),
        forceRefresh: forceRefresh,
      );
      if (res['success'] == true && mounted) {
        final items = res['data'] as List? ?? [];
        setState(() {
          _categories = items;
          if (!_hasSelectedAll && _selectedCategoryId == null && items.isNotEmpty) {
            _selectedCategoryId = items.first['id'] as int?;
          }
        });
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

  Future<void> _fetchAvailableProducts({
    bool reset = false,
    bool forceRefresh = false,
  }) async {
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
          minPrice: _filter.minPrice,
          maxPrice: _filter.maxPrice,
          isFavourite: _filter.favouritesOnly,
          sortByMostSold: _filter.sortByMostSold,
          pageSize: _pageSize,
          forceRefresh: forceRefresh,
        );
        if (items.isEmpty) {
          try {
            items = await CatalogueService.fetchProducts(
              searchTerm: _searchTerm,
              minPrice: _filter.minPrice,
              maxPrice: _filter.maxPrice,
              isFavourite: _filter.favouritesOnly,
              sortByMostSold: _filter.sortByMostSold,
              pageSize: _pageSize,
              forceRefresh: forceRefresh,
            );
          } catch (_) {}
        }
      } else {
        items = await CatalogueService.fetchProducts(
          categoryId: _selectedCategoryId,
          searchTerm: _searchTerm,
          minPrice: _filter.minPrice,
          maxPrice: _filter.maxPrice,
          isFavourite: _filter.favouritesOnly,
          sortByMostSold: _filter.sortByMostSold,
          page: nextPage,
          pageSize: _pageSize,
          forceRefresh: forceRefresh,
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
    if (_selectedCategoryId == categoryId &&
        _hasSelectedAll == (categoryId == null)) {
      return;
    }
    setState(() {
      _selectedCategoryId = categoryId;
      _hasSelectedAll = categoryId == null;
    });
    _fetchAvailableProducts(reset: true);
  }

  void _setFilter(CatalogueFilter filter) {
    if (_filter == filter) return;
    setState(() => _filter = filter);
    _fetchAvailableProducts(reset: true);
  }

  String get _headerTitle {
    if (_selectedCategoryId == null) return 'Sell';
    for (final item in _categories) {
      if (item is Map && item['id'] == _selectedCategoryId) {
        final name = (item['name'] ?? '').toString().trim();
        if (name.isNotEmpty) return name;
      }
    }
    return 'Sell';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final provider = context.watch<AppProvider>();
    return ReferenceCatalogueLayout(
      title: _headerTitle,
      categories: _categories,
      selectedCategoryId: _selectedCategoryId,
      onSelectCategory: _selectCategory,
      searchController: _searchController,
      onSearchChanged: _setSearch,
      filter: _filter,
      onFilterChanged: _setFilter,
      products: _products,
      loading: _isLoading,
      loadingMore: _isLoadingMore,
      scrollController: _productsController,
      onRefresh: () => _loadCatalogue(forceRefresh: true),
      emptyIcon: Icons.point_of_sale_outlined,
      emptyMessage:
          _filter.favouritesOnly ? 'No favourite products' : 'No products found',
      headerActions: [
        IconButton(
          onPressed: _isLoading ? null : () => _loadCatalogue(forceRefresh: true),
          tooltip: 'Refresh',
          icon: Icon(
            Icons.refresh_rounded,
            size: 22,
            color: scheme.onSurface,
          ),
        ),
      ],
      bottomBar: provider.cartItems.isEmpty
          ? null
          : CatalogueCartBar(
              itemCount: provider.cartCount,
              total: provider.cartTotal,
              onOpenCart: () => openCart(context),
              onClear: () => confirmClearSale(context, provider),
            ),
      productBuilder: (context, product) {
        final productId = product['id'] as int;
        final stock = quantityValue(product['stockQuantity']);
        final selectedQuantity =
            quantityValue(provider.cartItems[productId]?['quantity']);
        return CatalogueProductCard(
          product: product,
          cartQuantity: selectedQuantity,
          isFavourite: provider.isFavourite(productId),
          onToggleFavourite: () {
            if (!requireActiveSubscription(context)) return;
            provider.toggleFavourite(productId);
          },
          onTap: stock > 0 ? () => provider.addToCart(product) : null,
          onAdd: () => provider.addToCart(product),
          onRemove: () => provider.removeFromCart(productId),
          onEditQuantity: () => editCartQuantity(
            context,
            provider,
            product,
            selectedQuantity,
          ),
        );
      },
    );
  }
}
