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
import '../../widgets/reference_catalogue_layout.dart';
import '../../widgets/workspace_ui.dart';
import 'product_edit_view.dart';

class ProductsView extends StatefulWidget {
  const ProductsView({super.key});

  @override
  State<ProductsView> createState() => _ProductsViewState();
}

class _ProductsViewState extends State<ProductsView> {
  bool _isLoading = true;
  bool _hasSelectedAll = false;
  List<dynamic> _products = [];
  List<dynamic> _categories = [];

  String _searchTerm = '';
  int? _selectedCategoryId;
  CatalogueFilter _filter = const CatalogueFilter();
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData({bool forceRefresh = false}) async {
    setState(() => _isLoading = true);
    await _fetchCategories(forceRefresh: forceRefresh);
    await _fetchProducts(forceRefresh: forceRefresh);
  }

  Future<void> _fetchCategories({bool forceRefresh = false}) async {
    try {
      final res = await ApiService.getCached(
        ApiConfig.categories,
        ttl: const Duration(minutes: 5),
        forceRefresh: forceRefresh,
      );
      if (res['success'] == true) {
        _categories = res['data'] ?? [];
        if (!_hasSelectedAll &&
            _selectedCategoryId == null &&
            _categories.isNotEmpty) {
          _selectedCategoryId = _categories.first['id'] as int?;
        }
      }
    } catch (_) {}
  }

  Future<void> _fetchProducts({bool forceRefresh = false}) async {
    try {
      if (_selectedCategoryId == null && _categories.isNotEmpty) {
        final categoryItems = await CatalogueService.fetchAcrossCategories(
          _categories,
          searchTerm: _searchTerm,
          minPrice: _filter.minPrice,
          maxPrice: _filter.maxPrice,
          isFavourite: _filter.favouritesOnly,
          sortByMostSold: _filter.sortByMostSold,
          forceRefresh: forceRefresh,
        );
        var items = categoryItems;
        if (items.isEmpty) {
          try {
            items = await CatalogueService.fetchProducts(
              searchTerm: _searchTerm,
              minPrice: _filter.minPrice,
              maxPrice: _filter.maxPrice,
              isFavourite: _filter.favouritesOnly,
              sortByMostSold: _filter.sortByMostSold,
              forceRefresh: forceRefresh,
            );
          } catch (_) {}
        }
        if (mounted) {
          setState(() {
            _products = items;
            _isLoading = false;
          });
        }
        return;
      }
      final items = await CatalogueService.fetchProducts(
        categoryId: _selectedCategoryId,
        searchTerm: _searchTerm,
        minPrice: _filter.minPrice,
        maxPrice: _filter.maxPrice,
        isFavourite: _filter.favouritesOnly,
        sortByMostSold: _filter.sortByMostSold,
        forceRefresh: forceRefresh,
      );
      if (mounted) {
        setState(() {
          _products = items;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showAddProductModal() {
    if (!requireActiveSubscription(context)) return;

    final nameController = TextEditingController();
    final costPriceController = TextEditingController();
    final sellingPriceController = TextEditingController();
    final stockController = TextEditingController(text: '10');
    final newCatController = TextEditingController();

    final hasSelectedCategory = _selectedCategoryId != null &&
        _categories.any(
          (cat) => cat is Map && cat['id'] == _selectedCategoryId,
        );
    int? selectedCategory = hasSelectedCategory
        ? _selectedCategoryId
        : (_categories.isNotEmpty ? _categories.first['id'] as int? : null);
    bool createNewCategory = false;
    String selectedUnit = 'Piece';
    String productImageUrl = '';
    bool isUploading = false;
    bool isSaving = false;
    XFile? pickedImageFile;

    final addProductRoute = MaterialPageRoute<void>(
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          Future<void> pickProductImage() async {
            final image = await AdaptiveImageService.pickForUser(
              context,
              sheetTitle: 'Add product image',
              galleryLabel: 'Choose product image',
            );
            if (image == null) return;

            setModalState(() {
              pickedImageFile = image;
            });
          }

          Widget buildPair(Widget first, Widget second) {
            return LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 520) {
                  return Column(
                    children: [
                      first,
                      const SizedBox(height: 12),
                      second,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: first),
                    const SizedBox(width: 12),
                    Expanded(child: second),
                  ],
                );
              },
            );
          }

          final scheme = Theme.of(context).colorScheme;
          final wide = MediaQuery.sizeOf(context).width >= 860;

          Widget imagePicker() => GestureDetector(
                onTap: pickProductImage,
                child: Container(
                  width: double.infinity,
                  height: 206,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest.withValues(
                      alpha: .26,
                    ),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      AdaptiveImagePreview(
                        pickedImage: pickedImageFile,
                        imageUrl: productImageUrl,
                        fit: BoxFit.cover,
                        placeholder: const _ImagePlaceholder(),
                      ),
                      if (isUploading)
                        const Center(child: CircularProgressIndicator()),
                    ],
                  ),
                ),
              );

          Widget formFields() => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nameController,
                    onChanged: (_) => setModalState(() {}),
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Product name *',
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest.withValues(
                        alpha: .18,
                      ),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        Checkbox(
                          value: createNewCategory,
                          onChanged: (value) {
                            setModalState(
                              () => createNewCategory = value ?? false,
                            );
                          },
                        ),
                        const Expanded(
                          child: Text('Create a new category inline'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (createNewCategory)
                    TextField(
                      controller: newCatController,
                      decoration: const InputDecoration(
                        labelText: 'New category name *',
                      ),
                    )
                  else
                    DropdownButtonFormField<int>(
                      value: selectedCategory,
                      decoration: const InputDecoration(
                        labelText: 'Select category',
                      ),
                      items: _categories.map<DropdownMenuItem<int>>((cat) {
                        return DropdownMenuItem<int>(
                          value: cat['id'],
                          child: Text((cat['name'] ?? '').toString()),
                        );
                      }).toList(),
                      onChanged: (value) =>
                          setModalState(() => selectedCategory = value),
                    ),
                  const SizedBox(height: 12),
                  buildPair(
                    TextField(
                      controller: costPriceController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Cost price (₹)',
                      ),
                    ),
                    TextField(
                      controller: sellingPriceController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Selling price (₹) *',
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  buildPair(
                    TextField(
                      controller: stockController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Initial stock quantity *',
                      ),
                    ),
                    DropdownButtonFormField<String>(
                      value: selectedUnit,
                      decoration: const InputDecoration(labelText: 'Unit *'),
                      items: productUnits
                          .map(
                            (unit) => DropdownMenuItem(
                              value: unit,
                              child: Text(unit),
                            ),
                          )
                          .toList(),
                      onChanged: (unit) {
                        if (unit == null) return;
                        setModalState(() => selectedUnit = unit);
                      },
                    ),
                  ),
                ],
              );

          return Scaffold(
            appBar: AppBar(
              title: const Text('Add product'),
            ),
            body: WorkspacePage(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 920),
                  child: SurfacePanel(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.only(
                        bottom: MediaQuery.viewInsetsOf(context).bottom,
                      ),
                      child: wide
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: imagePicker()),
                                const SizedBox(width: 16),
                                Expanded(child: formFields()),
                              ],
                            )
                          : Column(
                              children: [
                                imagePicker(),
                                const SizedBox(height: 16),
                                formFields(),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
            ),
            bottomNavigationBar: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: SurfacePanel(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final narrow = constraints.maxWidth < 520;
                      final summary = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'New item',
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(color: scheme.primary),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            nameController.text.trim().isEmpty
                                ? 'Waiting for product details'
                                : nameController.text.trim(),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ],
                      );

                      final action = SizedBox(
                        width: narrow ? double.infinity : 220,
                        child: FilledButton(
                          onPressed: (isUploading || isSaving)
                              ? null
                              : () async {
                                  if (nameController.text.trim().isEmpty ||
                                      sellingPriceController.text
                                          .trim()
                                          .isEmpty) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Product name and selling price are required.',
                                        ),
                                      ),
                                    );
                                    return;
                                  }

                                  setModalState(() => isSaving = true);
                                  try {
                                    if (pickedImageFile != null) {
                                      setModalState(() => isUploading = true);
                                      final url = await ApiService.uploadImage(
                                        pickedImageFile!,
                                      );
                                      if (url != null) {
                                        productImageUrl = url;
                                      }
                                      pickedImageFile = null;
                                      setModalState(() => isUploading = false);
                                    }

                                    final body = <String, dynamic>{
                                      'name': nameController.text.trim(),
                                      'costPrice': double.tryParse(
                                            costPriceController.text,
                                          ) ??
                                          0.0,
                                      'sellingPrice': double.tryParse(
                                            sellingPriceController.text,
                                          ) ??
                                          0.0,
                                      'stockQuantity': double.tryParse(
                                              stockController.text) ??
                                          0,
                                      'unit': selectedUnit,
                                      'imageUrl': productImageUrl,
                                    };

                                    if (createNewCategory) {
                                      body['newCategoryName'] =
                                          newCatController.text.trim();
                                    } else if (selectedCategory != null) {
                                      body['categoryId'] = selectedCategory!;
                                    }

                                    await ApiService.post(
                                      ApiConfig.products,
                                      body,
                                    );
                                    if (ctx.mounted) Navigator.pop(ctx);
                                    await _fetchCategories();
                                    await _fetchProducts();
                                  } catch (error) {
                                    setModalState(() {
                                      isUploading = false;
                                      isSaving = false;
                                    });
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          error.toString().replaceFirst(
                                            'Exception: ',
                                            '',
                                          ),
                                        ),
                                      ),
                                    );
                                  }
                                },
                          child: Text(
                            isUploading
                                ? 'Uploading image...'
                                : isSaving
                                    ? 'Creating...'
                                    : 'Create product',
                          ),
                        ),
                      );

                      if (narrow) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            summary,
                            const SizedBox(height: 12),
                            action,
                          ],
                        );
                      }

                      return Row(
                        children: [
                          Expanded(child: summary),
                          const SizedBox(width: 16),
                          action,
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
    Navigator.of(context).push(addProductRoute);
    addProductRoute.completed.whenComplete(() {
      nameController.dispose();
      costPriceController.dispose();
      sellingPriceController.dispose();
      stockController.dispose();
      newCatController.dispose();
    });
  }

  void _setFilter(CatalogueFilter filter) {
    if (_filter == filter) return;
    setState(() {
      _filter = filter;
      _isLoading = true;
    });
    _fetchProducts();
  }

  String get _headerTitle {
    if (_selectedCategoryId == null) return 'Products';
    for (final item in _categories) {
      if (item is Map && item['id'] == _selectedCategoryId) {
        final name = (item['name'] ?? '').toString().trim();
        if (name.isNotEmpty) return name;
      }
    }
    return 'Products';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final provider = context.watch<AppProvider>();
    return ReferenceCatalogueLayout(
      title: _headerTitle,
      categories: _categories,
      selectedCategoryId: _selectedCategoryId,
      onSelectCategory: (id) {
        setState(() {
          _selectedCategoryId = id;
          _hasSelectedAll = id == null;
          _isLoading = true;
        });
        _fetchProducts();
      },
      searchController: _searchController,
      onSearchChanged: (value) {
        _searchTerm = value;
        _fetchProducts();
      },
      filter: _filter,
      onFilterChanged: _setFilter,
      products: _products,
      loading: _isLoading,
      onRefresh: () => _loadInitialData(forceRefresh: true),
      emptyIcon: Icons.inventory_2_outlined,
      emptyMessage:
          _filter.favouritesOnly ? 'No favourite products' : 'No products found',
      headerActions: [
        IconButton(
          tooltip: 'Refresh',
          onPressed: () => _loadInitialData(forceRefresh: true),
          icon: Icon(
            Icons.refresh_rounded,
            size: 22,
            color: scheme.onSurface,
          ),
        ),
        IconButton(
          tooltip: 'Add product',
          onPressed: _showAddProductModal,
          icon: Icon(
            Icons.add_rounded,
            size: 24,
            color: scheme.primary,
          ),
        ),
      ],
      productBuilder: (_, product) {
        final productId = product['id'] as int;
        return CatalogueProductCard(
          product: product,
          isFavourite: provider.isFavourite(productId),
          onToggleFavourite: () {
            if (!requireActiveSubscription(context)) return;
            provider.toggleFavourite(productId);
          },
          showEditBadge: true,
          onTap: () => _openProductEditor(product),
        );
      },
    );
  }

  Future<void> _openProductEditor(Map<String, dynamic> product) async {
    if (!requireActiveSubscription(context)) return;
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProductEditView(
          product: product,
          categories: _categories,
        ),
      ),
    );
    if (result == true) {
      _fetchProducts();
    }
  }
}

class _ImagePlaceholder extends StatelessWidget {
  const _ImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.add_photo_alternate_outlined,
            color: scheme.primary, size: 34),
        const SizedBox(height: 8),
        Text(
          'Upload product image',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: scheme.onSurface.withValues(alpha: .62),
              ),
        ),
      ],
    );
  }
}
