import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../cart/data/cart_service.dart';
import '../../../cart/presentation/pages/cart_page.dart';
import '../../../wishlist/data/wishlist_service.dart';
import '../../../wishlist/presentation/pages/wishlist_page.dart';
import '../../../wishlist/presentation/widgets/wishlist_button.dart';
import '../../data/models/produk_model.dart';
import '../../data/repositories/produk_repository.dart';
import '../widgets/product_detail_sheet.dart';

class CatalogPage extends StatefulWidget {
  const CatalogPage({super.key});

  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  final ProdukRepository _produkRepository = ProdukRepository();
  final TextEditingController _searchController = TextEditingController();

  bool _isLoading = true;
  String? _errorMessage;
  List<ProdukModel> _products = const [];
  String _selectedCategory = 'Semua';
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    ProdukRepository.productsVersion.addListener(_onProductsVersionChanged);
    WishlistService.instance.ensureLoaded();
    _loadProducts();
  }

  void _onProductsVersionChanged() {
    if (mounted) {
      _loadProducts();
    }
  }

  @override
  void dispose() {
    ProdukRepository.productsVersion.removeListener(_onProductsVersionChanged);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final items = await _produkRepository.fetchAvailableProducts();
      if (!mounted) return;
      WishlistService.instance.clearCountDeltas();
      setState(() {
        _products = items;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal memuat daftar produk. Periksa koneksi Anda.',
        );
        _isLoading = false;
      });
    }
  }

  List<String> get _categories {
    final unique = <String>{'Semua'};
    for (final item in _products) {
      final cat = item.kategori.trim();
      if (cat.isNotEmpty) {
        unique.add(cat);
      }
    }
    return unique.toList();
  }

  List<ProdukModel> get _filteredProducts {
    final query = _searchQuery.trim().toLowerCase();
    return _products.where((item) {
      final matchesCategory = _selectedCategory == 'Semua' ||
          item.kategori.trim().toLowerCase() ==
              _selectedCategory.toLowerCase();
      final matchesSearch = query.isEmpty ||
          item.nama.toLowerCase().contains(query) ||
          item.kategori.toLowerCase().contains(query);
      return matchesCategory && matchesSearch;
    }).toList();
  }

  void _showProductDetailSheet(ProdukModel produk) {
    showProductDetailSheet(context, produk: produk);
  }

  @override
  Widget build(BuildContext context) {
    final categories = _categories;
    final filtered = _filteredProducts;

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: Text(
          'Katalog Produk',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimaryColor,
          ),
        ),
        actions: [
          ListenableBuilder(
            listenable: WishlistService.instance,
            builder: (context, _) {
              final favCount = WishlistService.instance.count;
              return IconButton(
                tooltip: 'Produk Favorit',
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const WishlistPage(),
                    ),
                  );
                },
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Icon(
                      Icons.favorite_border_rounded,
                      color: AppTheme.textPrimaryColor,
                    ),
                    if (favCount > 0)
                      Positioned(
                        right: -6,
                        top: -6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF43F5E),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          constraints: const BoxConstraints(minWidth: 16),
                          child: Text(
                            favCount > 99 ? '99+' : '$favCount',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          ListenableBuilder(
            listenable: CartService.instance,
            builder: (context, _) {
              final count = CartService.instance.totalQuantity;
              return IconButton(
                tooltip: 'Keranjang Belanja',
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const CartPage()),
                  );
                },
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Icon(
                      Icons.shopping_cart_outlined,
                      color: AppTheme.textPrimaryColor,
                    ),
                    if (count > 0)
                      Positioned(
                        right: -6,
                        top: -6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryColor,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          constraints: const BoxConstraints(minWidth: 16),
                          child: Text(
                            count > 99 ? '99+' : '$count',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // Search and Category Filters
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: (value) {
                    setState(() {
                      _searchQuery = value;
                    });
                  },
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: AppTheme.textPrimaryColor,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Cari buah atau produk segar...',
                    hintStyle: GoogleFonts.poppins(
                      fontSize: 13,
                      color: AppTheme.textLightColor,
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: AppTheme.textLightColor,
                      size: 20,
                    ),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() {
                                _searchQuery = '';
                              });
                            },
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: AppTheme.textLightColor,
                            ),
                          )
                        : null,
                    filled: true,
                    fillColor: AppTheme.backgroundColor,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppTheme.primaryColor,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
                if (categories.length > 1) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: categories.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final category = categories[index];
                        final selected = category == _selectedCategory;
                        return ChoiceChip(
                          label: Text(
                            category,
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: selected
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: selected
                                  ? Colors.white
                                  : AppTheme.textSecondaryColor,
                            ),
                          ),
                          selected: selected,
                          selectedColor: AppTheme.primaryColor,
                          backgroundColor: AppTheme.backgroundColor,
                          side: BorderSide(
                            color: selected
                                ? AppTheme.primaryColor
                                : const Color(0xFFE5E7EB),
                          ),
                          showCheckmark: false,
                          onSelected: (_) {
                            setState(() {
                              _selectedCategory = category;
                            });
                          },
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Divider(color: Color(0xFFE5E7EB), height: 1, thickness: 1),
          Expanded(
            child: RefreshIndicator(
              color: AppTheme.primaryColor,
              onRefresh: _loadProducts,
              child: _buildBody(filtered),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(List<ProdukModel> filtered) {
    if (_isLoading) {
      return const LoadingStateView(message: 'Memuat katalog produk...');
    }

    if (_errorMessage != null) {
      return RefreshableStateContainer(
        child: ErrorStateView(
          title: 'Gagal Memuat Produk',
          message: _errorMessage!,
          onRetry: _loadProducts,
        ),
      );
    }

    if (_products.isEmpty) {
      return RefreshableStateContainer(
        child: EmptyStateView(
          icon: Icons.inventory_2_outlined,
          title: 'Belum Ada Produk',
          subtitle:
              'Produk segar akan tampil di sini setelah tersedia di toko.',
          actionLabel: 'Muat Ulang',
          onAction: _loadProducts,
        ),
      );
    }

    if (filtered.isEmpty) {
      return RefreshableStateContainer(
        child: EmptyStateView(
          icon: Icons.search_off_rounded,
          title: 'Produk Tidak Ditemukan',
          subtitle: 'Coba ubah kata kunci pencarian atau pilih kategori lain.',
          actionLabel: 'Reset Filter',
          onAction: () {
            _searchController.clear();
            setState(() {
              _searchQuery = '';
              _selectedCategory = 'Semua';
            });
          },
        ),
      );
    }

    return GridView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        childAspectRatio: 0.68,
      ),
      itemCount: filtered.length,
      itemBuilder: (context, index) {
        final produk = filtered[index];
        return _ProductCard(
          produk: produk,
          onTap: () => _showProductDetailSheet(produk),
        );
      },
    );
  }
}

class _ProductCard extends StatelessWidget {
  final ProdukModel produk;
  final VoidCallback onTap;

  const _ProductCard({
    required this.produk,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(17),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ProductImage(imageUrl: produk.gambar),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: WishlistButton(
                          idProduk: produk.idProduk,
                          iconSize: 18,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            produk.kategori,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.primaryDarkColor,
                            ),
                          ),
                        ),
                        if (produk.jumlahUlasan > 0) ...[
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.star_rounded,
                            size: 13,
                            color: AppTheme.accentColor,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            produk.ratingRataRata.toStringAsFixed(1),
                            style: GoogleFonts.poppins(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimaryColor,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      produk.nama,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimaryColor,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            AppFormatters.formatRupiah(produk.harga),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryColor,
                            ),
                          ),
                        ),
                        ListenableBuilder(
                          listenable: WishlistService.instance,
                          builder: (context, _) {
                            final favCount = WishlistService.instance
                                .displayFavoriteCount(produk);
                            if (favCount <= 0) return const SizedBox.shrink();
                            return Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.favorite_rounded,
                                  size: 12,
                                  color: Color(0xFFF43F5E),
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  '$favCount',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.textSecondaryColor,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            'Stok: ${produk.stok}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: AppTheme.textSecondaryColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        ListenableBuilder(
                          listenable: CartService.instance,
                          builder: (context, _) {
                            final qty = CartService.instance
                                .quantityFor(produk.idProduk);
                            return _QuickCartAction(
                              produk: produk,
                              qty: qty,
                            );
                          },
                        ),
                      ],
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

class _QuickCartAction extends StatelessWidget {
  final ProdukModel produk;
  final int qty;

  const _QuickCartAction({
    required this.produk,
    required this.qty,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: qty == 0 ? _buildAddButton() : _buildStepper(),
    );
  }

  Widget _buildAddButton() {
    final canAdd = produk.isAvailable;
    return Material(
      color: canAdd ? AppTheme.primaryColor : const Color(0xFFF3F4F6),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: canAdd ? () => CartService.instance.addItem(produk) : null,
        hoverColor: Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 30,
          height: 30,
          decoration: canAdd
              ? null
              : BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
          alignment: Alignment.center,
          child: Icon(
            Icons.add_rounded,
            size: 18,
            color: canAdd ? Colors.white : AppTheme.textLightColor,
          ),
        ),
      ),
    );
  }

  Widget _buildStepper() {
    final canIncrement = qty < produk.stok;
    return Container(
      height: 30,
      decoration: BoxDecoration(
        color: const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: AppTheme.primaryColor.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () =>
                  CartService.instance.updateQuantity(produk.idProduk, qty - 1),
              hoverColor: Colors.transparent,
              borderRadius: const BorderRadius.horizontal(
                left: Radius.circular(7),
              ),
              child: const SizedBox(
                width: 26,
                height: 30,
                child: Icon(
                  Icons.remove_rounded,
                  size: 15,
                  color: AppTheme.primaryDarkColor,
                ),
              ),
            ),
          ),
          Container(
            constraints: const BoxConstraints(minWidth: 20),
            padding: const EdgeInsets.symmetric(horizontal: 2),
            alignment: Alignment.center,
            child: Text(
              '$qty',
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryDarkColor,
              ),
            ),
          ),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: canIncrement
                  ? () => CartService.instance
                      .updateQuantity(produk.idProduk, qty + 1)
                  : null,
              hoverColor: Colors.transparent,
              borderRadius: const BorderRadius.horizontal(
                right: Radius.circular(7),
              ),
              child: SizedBox(
                width: 26,
                height: 30,
                child: Icon(
                  Icons.add_rounded,
                  size: 15,
                  color: canIncrement
                      ? AppTheme.primaryDarkColor
                      : AppTheme.textLightColor,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
