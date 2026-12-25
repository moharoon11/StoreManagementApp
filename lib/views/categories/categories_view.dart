import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../config/api_config.dart';
import '../../providers/app_provider.dart';
import '../../services/adaptive_image_service.dart';
import '../../services/api_service.dart';
import '../../services/catalogue_service.dart';
import '../../utils/quantity_utils.dart';
import '../../utils/subscription_access.dart';
import '../../widgets/adaptive_image_preview.dart';
import '../../widgets/cart_checkout.dart';
import '../../widgets/reference_catalogue_layout.dart';
import '../../widgets/workspace_ui.dart';

/// Categories browser sharing the exact split-pane layout used by Sell and Products.
class CategoriesView extends StatefulWidget {
  const CategoriesView({super.key});

  @override
  State<CategoriesView> createState() => _CategoriesViewState();
}

class _CategoriesViewState extends State<CategoriesView> {
  static const _pageSize = 30;

  final _productsController = ScrollController();
  final _searchController = TextEditingController();
  Timer? _searchDebounce;

  bool _isLoading = true;
  bool _isLoadingProducts = false;
  bool _isLoadingMore = false;
  bool _hasMoreProducts = true;
  int _page = 1;
  int? _selectedCategoryId;
  CatalogueFilter _filter = const CatalogueFilter();
  String _search = '';
  List<dynamic> _categories = [];
  List<dynamic> _products = [];

  @override
  void initState() {
    super.initState();
    _productsController.addListener(_loadMoreWhenNeeded);
    _fetchCategories();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _productsController
      ..removeListener(_loadMoreWhenNeeded)
      ..dispose();
    super.dispose();
  }

  Future<void> _fetchCategories({bool forceRefresh = false}) async {
    setState(() => _isLoading = true);
    try {
      final res = await ApiService.getCached(
        ApiConfig.categories,
        ttl: const Duration(minutes: 5),
        forceRefresh: forceRefresh,
      );
      final items = res['success'] == true ? (res['data'] as List? ?? []) : [];
      if (!mounted) return;
      final hasCurrent = items.any((item) => item['id'] == _selectedCategoryId);
      setState(() {
        _categories = items;
        _selectedCategoryId = hasCurrent
            ? _selectedCategoryId
            : (items.isEmpty ? null : items.first['id'] as int?);
        _isLoading = false;
        if (_selectedCategoryId == null) _products = [];
      });
      if (_selectedCategoryId != null) {
        await _fetchProducts(reset: true, forceRefresh: forceRefresh);
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchProducts({
    bool reset = false,
    bool forceRefresh = false,
  }) async {
    if (_selectedCategoryId == null ||
        _isLoadingMore ||
        (!reset && (!_hasMoreProducts || _isLoadingProducts))) {
      return;
    }
    final nextPage = reset ? 1 : _page + 1;
    setState(() {
      if (reset) {
        _isLoadingProducts = true;
        _hasMoreProducts = true;
      } else {
        _isLoadingMore = true;
      }
    });
    try {
      final items = await CatalogueService.fetchProducts(
        categoryId: _selectedCategoryId,
        searchTerm: _search,
        minPrice: _filter.minPrice,
        maxPrice: _filter.maxPrice,
        isFavourite: _filter.favouritesOnly,
        sortByMostSold: _filter.sortByMostSold,
        page: nextPage,
        pageSize: _pageSize,
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      setState(() {
        _products = reset ? items : [..._products, ...items];
        _page = nextPage;
        _hasMoreProducts = items.length >= _pageSize;
        _isLoadingProducts = false;
        _isLoadingMore = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoadingProducts = false;
          _isLoadingMore = false;
        });
      }
    }
  }

  void _loadMoreWhenNeeded() {
    if (_productsController.hasClients &&
        _productsController.position.extentAfter < 280) {
      _fetchProducts();
    }
  }

  void _selectCategory(int categoryId) {
    if (_selectedCategoryId == categoryId) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _selectedCategoryId = categoryId;
      _search = '';
      _searchController.clear();
    });
    _fetchProducts(reset: true);
  }

  void _setSearch(String value) {
    _search = value.trim();
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 320), () {
      _fetchProducts(reset: true);
    });
  }

  void _setFilter(CatalogueFilter filter) {
    if (_filter == filter) return;
    setState(() => _filter = filter);
    _fetchProducts(reset: true);
  }

  Map<String, dynamic>? get _currentCategory {
    for (final item in _categories) {
      final category = Map<String, dynamic>.from(item as Map);
      if (category['id'] == _selectedCategoryId) return category;
    }
    return null;
  }

  Future<void> _deleteCategory(Map<String, dynamic> category) async {
    final name = (category['name'] ?? 'this category').toString();
    final remove = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete category?'),
        content: Text('Delete "$name"? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (remove != true) return;
    try {
      await ApiService.delete('${ApiConfig.categories}/${category['id']}');
      await _fetchCategories();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceAll('Exception: ', '')),
        ),
      );
    }
  }

  Future<void> _openCategoryEditor({Map<String, dynamic>? category}) async {
    if (!requireActiveSubscription(context)) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _CategoryEditorView(category: category),
      ),
    );
    if (saved == true && mounted) await _fetchCategories();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (_isLoading) {
      return ColoredBox(
        color: scheme.surface,
        child: Center(
          child: CircularProgressIndicator(color: scheme.primary),
        ),
      );
    }

    if (_categories.isEmpty) {
      return ColoredBox(
        color: scheme.surface,
        child: Column(
          children: [
            Container(
              height: 54,
              padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
              decoration: BoxDecoration(
                color: scheme.surface,
                border: Border(
                  bottom: BorderSide(color: scheme.outlineVariant),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Categories',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => _fetchCategories(forceRefresh: true),
                    tooltip: 'Refresh',
                    icon: Icon(
                      Icons.refresh_rounded,
                      size: 22,
                      color: scheme.onSurface,
                    ),
                  ),
                  IconButton(
                    onPressed: _openCategoryEditor,
                    tooltip: 'Add category',
                    icon: Icon(
                      Icons.add_rounded,
                      size: 24,
                      color: scheme.primary,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.account_tree_outlined,
                      size: 40,
                      color: scheme.onSurfaceVariant.withValues(alpha: 0.45),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'No categories yet',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    final provider = context.watch<AppProvider>();
    final selected = _currentCategory;
    final headerTitle = (selected?['name'] ?? 'Categories').toString();

    return ReferenceCatalogueLayout(
      title: headerTitle,
      categories: _categories,
      selectedCategoryId: _selectedCategoryId,
      showAllOption: false,
      onSelectCategory: (id) {
        if (id != null) _selectCategory(id);
      },
      searchController: _searchController,
      onSearchChanged: _setSearch,
      filter: _filter,
      onFilterChanged: _setFilter,
      products: _products,
      loading: _isLoadingProducts,
      loadingMore: _isLoadingMore,
      scrollController: _productsController,
      onRefresh: () => _fetchCategories(forceRefresh: true),
      emptyIcon: Icons.inventory_2_outlined,
      emptyMessage: 'No products found',
      headerActions: [
        IconButton(
          tooltip: 'Refresh',
          onPressed: () => _fetchCategories(forceRefresh: true),
          icon: Icon(
            Icons.refresh_rounded,
            size: 22,
            color: scheme.onSurface,
          ),
        ),
        IconButton(
          tooltip: 'Add category',
          onPressed: _openCategoryEditor,
          icon: Icon(
            Icons.add_rounded,
            size: 24,
            color: scheme.primary,
          ),
        ),
        if (selected != null)
          PopupMenuButton<String>(
            icon: Icon(
              Icons.more_vert_rounded,
              size: 22,
              color: scheme.onSurface,
            ),
            onSelected: (value) {
              if (value == 'edit') {
                _openCategoryEditor(category: selected);
              } else {
                _deleteCategory(selected);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit category')),
              PopupMenuItem(value: 'delete', child: Text('Delete category')),
            ],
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

/// A dedicated, scrollable route for creating and editing categories.
class _CategoryEditorView extends StatefulWidget {
  const _CategoryEditorView({this.category});

  final Map<String, dynamic>? category;

  @override
  State<_CategoryEditorView> createState() => _CategoryEditorViewState();
}

class _CategoryEditorViewState extends State<_CategoryEditorView> {
  late final TextEditingController _nameController;
  String _imageUrl = '';
  XFile? _pickedImage;
  bool _isUploading = false;
  bool _isSaving = false;

  bool get _isEditing => widget.category != null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.category?['name']?.toString() ?? '',
    );
    _imageUrl = widget.category?['imageUrl']?.toString() ?? '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final image = await AdaptiveImageService.pickForUser(
        context,
        sheetTitle: 'Category image',
        galleryLabel: 'Choose category image',
      );
      if (image == null || !mounted) return;
      setState(() {
        _pickedImage = image;
        _isUploading = true;
      });
      final uploaded = await ApiService.uploadImage(image);
      if (!mounted) return;
      setState(() {
        _imageUrl = uploaded ?? _imageUrl;
        _isUploading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _isUploading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not upload image: $error')),
      );
    }
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a category name.')),
      );
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _isSaving = true);
    try {
      final body = <String, dynamic>{'name': name, 'imageUrl': _imageUrl};
      final response = _isEditing
          ? await ApiService.put(
              '${ApiConfig.categories}/${widget.category!['id']}',
              body,
            )
          : await ApiService.post(ApiConfig.categories, body);
      if (response is Map && response['success'] == false) {
        throw Exception(response['message'] ?? 'Could not save category.');
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final busy = _isSaving || _isUploading;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit category' : 'Add category'),
      ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(
              16,
              16,
              16,
              MediaQuery.viewInsetsOf(context).bottom + 24,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth >= 640 ? 560 : double.infinity,
                ),
                child: SurfacePanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _isEditing ? 'Category details' : 'New category',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Use a short, recognisable name to keep browsing tidy.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurface.withValues(alpha: .66),
                            ),
                      ),
                      const SizedBox(height: 20),
                      Center(
                        child: Semantics(
                          button: true,
                          label: 'Choose category image',
                          child: InkWell(
                            onTap: busy ? null : _pickImage,
                            borderRadius: BorderRadius.circular(20),
                            child: Ink(
                              width: 136,
                              height: 104,
                              decoration: BoxDecoration(
                                color: scheme.primary.withValues(alpha: .08),
                                borderRadius: BorderRadius.circular(20),
                                border:
                                    Border.all(color: scheme.outlineVariant),
                              ),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  AdaptiveImagePreview(
                                    pickedImage: _pickedImage,
                                    imageUrl: _imageUrl,
                                    fit: BoxFit.cover,
                                    placeholder: Icon(
                                      Icons.add_photo_alternate_outlined,
                                      color: scheme.primary,
                                    ),
                                  ),
                                  if (_isUploading)
                                    const Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: busy ? null : _pickImage,
                        icon: const Icon(Icons.image_outlined, size: 18),
                        label: const Text('Choose image'),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _nameController,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _save(),
                        decoration: const InputDecoration(
                          labelText: 'Category name',
                          prefixIcon: Icon(Icons.account_tree_outlined),
                        ),
                      ),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        onPressed: busy ? null : _save,
                        icon: _isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.check_rounded),
                        label: Text(
                          _isEditing ? 'Save changes' : 'Create category',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
