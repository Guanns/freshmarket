import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../auth/presentation/pages/login_page.dart';
import '../../../cart/data/cart_service.dart';
import '../../../catalog/data/models/produk_model.dart';
import '../../../catalog/presentation/widgets/product_detail_sheet.dart';
import '../../data/repositories/wishlist_repository.dart';
import '../../data/wishlist_service.dart';
import '../widgets/wishlist_button.dart';

class WishlistPage extends StatefulWidget {
  const WishlistPage({super.key});

  @override
  State<WishlistPage> createState() => _WishlistPageState();
}

class _WishlistPageState extends State<WishlistPage> {
  final WishlistRepository _repository = WishlistRepository();

  bool _isLoading = true;
  String? _errorMessage;
  List<ProdukModel> _products = const [];

  @override
  void initState() {
    super.initState();
    WishlistService.instance.addListener(_onWishlistChanged);
    _loadWishlist();
  }

  @override
  void dispose() {
    WishlistService.instance.removeListener(_onWishlistChanged);
    super.dispose();
  }

  void _onWishlistChanged() {
    if (!mounted) return;
    final favIds = WishlistService.instance.favoriteIds;
    setState(() {
      _products =
          _products.where((item) => favIds.contains(item.idProduk)).toList();
    });
  }

  Future<void> _loadWishlist() async {
    final user = SupabaseService.client.auth.currentUser;
    if (user == null) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = null;
        _products = const [];
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final items = await _repository.fetchWishlistProducts();
      await WishlistService.instance.loadFavorites();
      if (!mounted) return;
      setState(() {
        _products = items;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal memuat daftar favorit Anda.',
        );
        _isLoading = false;
      });
    }
  }

  void _addToCart(ProdukModel produk) {
    if (!produk.isAvailable) return;
    CartService.instance.addItem(produk, quantity: 1);
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${produk.nama} ditambahkan ke keranjang.',
          style: GoogleFonts.poppins(color: Colors.white),
        ),
        backgroundColor: const Color(0xFF22C55E),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: Text(
          'Produk Favorit',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimaryColor,
          ),
        ),
      ),
      body: RefreshIndicator(
        color: AppTheme.primaryColor,
        onRefresh: _loadWishlist,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (SupabaseService.client.auth.currentUser == null) {
      return RefreshableStateContainer(
        child: EmptyStateView(
          icon: Icons.favorite_border_rounded,
          title: 'Belum Masuk',
          subtitle: 'Masuk untuk melihat dan menyimpan produk favorit Anda.',
          actionLabel: 'Masuk',
          onAction: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const LoginPage()),
            );
          },
        ),
      );
    }

    if (_isLoading) {
      return const LoadingStateView(message: 'Memuat produk favorit...');
    }

    if (_errorMessage != null) {
      return RefreshableStateContainer(
        child: ErrorStateView(
          title: 'Gagal Memuat Favorit',
          message: _errorMessage!,
          onRetry: _loadWishlist,
        ),
      );
    }

    if (_products.isEmpty) {
      return RefreshableStateContainer(
        child: EmptyStateView(
          icon: Icons.favorite_border_rounded,
          title: 'Belum Ada Produk Favorit',
          subtitle:
              'Ketuk ikon hati pada produk yang Anda sukai untuk menyimpannya di sini.',
          actionLabel: 'Jelajahi Katalog',
          onAction: () => Navigator.pop(context),
        ),
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: _products.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final produk = _products[index];
        return _WishlistItemCard(
          produk: produk,
          onTap: () => showProductDetailSheet(context, produk: produk),
          onAddToCart: () => _addToCart(produk),
        );
      },
    );
  }
}

class _WishlistItemCard extends StatelessWidget {
  final ProdukModel produk;
  final VoidCallback onTap;
  final VoidCallback onAddToCart;

  const _WishlistItemCard({
    required this.produk,
    required this.onTap,
    required this.onAddToCart,
  });

  String? get _unavailableLabel {
    if (produk.status != 'tersedia') return 'Tidak Tersedia';
    if (produk.stok <= 0) return 'Stok Habis';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final unavailableLabel = _unavailableLabel;
    final canOrder = produk.isAvailable;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: 92,
                  height: 92,
                  child: ProductImage(imageUrl: produk.gambar),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                produk.kategori,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.primaryDarkColor,
                                ),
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
                            ],
                          ),
                        ),
                        WishlistButton(
                          idProduk: produk.idProduk,
                          iconSize: 20,
                          showBackground: false,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      AppFormatters.formatRupiah(produk.harga),
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (unavailableLabel != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFFFECACA),
                              ),
                            ),
                            child: Text(
                              unavailableLabel,
                              style: GoogleFonts.poppins(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFFDC2626),
                              ),
                            ),
                          )
                        else
                          Text(
                            'Stok: ${produk.stok}',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: AppTheme.textSecondaryColor,
                            ),
                          ),
                        ElevatedButton(
                          onPressed: canOrder ? onAddToCart : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryColor,
                            disabledBackgroundColor: const Color(0xFFE5E7EB),
                            foregroundColor: Colors.white,
                            disabledForegroundColor: AppTheme.textLightColor,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 11,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: Text(
                            '+ Keranjang',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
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
