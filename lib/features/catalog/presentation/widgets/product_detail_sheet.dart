import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../cart/data/cart_service.dart';
import '../../../wishlist/data/wishlist_service.dart';
import '../../../wishlist/presentation/widgets/wishlist_button.dart';
import '../../data/models/produk_model.dart';
import '../../data/models/ulasan_model.dart';
import '../../data/repositories/ulasan_repository.dart';
import 'review_form_sheet.dart';

Future<void> showProductDetailSheet(
  BuildContext context, {
  required ProdukModel produk,
  UlasanRepository? ulasanRepository,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      return DraggableScrollableSheet(
        initialChildSize: 0.78,
        minChildSize: 0.5,
        maxChildSize: 0.94,
        expand: false,
        builder: (context, scrollController) {
          return _ProductDetailSheet(
            produk: produk,
            scrollController: scrollController,
            ulasanRepository: ulasanRepository ?? UlasanRepository(),
            parentMessenger: ScaffoldMessenger.of(context),
          );
        },
      );
    },
  );
}

class _ProductDetailSheet extends StatefulWidget {
  final ProdukModel produk;
  final ScrollController scrollController;
  final UlasanRepository ulasanRepository;
  final ScaffoldMessengerState parentMessenger;

  const _ProductDetailSheet({
    required this.produk,
    required this.scrollController,
    required this.ulasanRepository,
    required this.parentMessenger,
  });

  @override
  State<_ProductDetailSheet> createState() => _ProductDetailSheetState();
}

class _ProductDetailSheetState extends State<_ProductDetailSheet> {
  int _quantity = 1;
  bool _isLoadingReviews = true;
  String? _reviewsError;
  List<UlasanModel> _reviews = const [];
  int? _eligibleOrderId;
  UlasanModel? _myReview;

  @override
  void initState() {
    super.initState();
    _loadReviewSection();
  }

  Future<void> _loadReviewSection() async {
    setState(() {
      _isLoadingReviews = true;
      _reviewsError = null;
    });

    try {
      final results = await Future.wait([
        widget.ulasanRepository.fetchReviewsByProduct(widget.produk.idProduk),
        widget.ulasanRepository
            .fetchCompletedOrderIdForProduct(widget.produk.idProduk),
        widget.ulasanRepository
            .fetchUserReviewForProduct(widget.produk.idProduk),
      ]);
      if (!mounted) return;
      setState(() {
        _reviews = results[0] as List<UlasanModel>;
        _eligibleOrderId = results[1] as int?;
        _myReview = results[2] as UlasanModel?;
        _isLoadingReviews = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _reviewsError = AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal memuat ulasan produk.',
        );
        _isLoadingReviews = false;
      });
    }
  }

  double get _displayAverageRating {
    if (_reviews.isNotEmpty) {
      final total = _reviews.fold<int>(0, (sum, r) => sum + r.rating);
      return double.parse((total / _reviews.length).toStringAsFixed(1));
    }
    return widget.produk.ratingRataRata;
  }

  int get _displayReviewCount {
    if (!_isLoadingReviews && _reviewsError == null) {
      return _reviews.length;
    }
    return widget.produk.jumlahUlasan;
  }

  Future<void> _openReviewModal() async {
    final orderId = _myReview?.idPesanan ?? _eligibleOrderId;
    if (orderId == null) return;

    final saved = await showReviewFormSheet(
      context,
      idProduk: widget.produk.idProduk,
      namaProduk: widget.produk.nama,
      idPesanan: orderId,
      initialReview: _myReview,
      ulasanRepository: widget.ulasanRepository,
    );

    if (saved == true && mounted) {
      widget.parentMessenger.showSnackBar(
        SnackBar(
          content: Text(
            _myReview != null
                ? 'Ulasan berhasil diperbarui.'
                : 'Terima kasih atas ulasan Anda!',
            style: GoogleFonts.poppins(color: Colors.white),
          ),
          backgroundColor: const Color(0xFF22C55E),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
      await _loadReviewSection();
    }
  }

  @override
  Widget build(BuildContext context) {
    final produk = widget.produk;
    final maxStock = produk.stok;
    final canOrder = produk.isAvailable;
    final reviewCount = _displayReviewCount;
    final avgRating = _displayAverageRating;

    return SafeArea(
      child: ListView(
        controller: widget.scrollController,
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFD1D5DB),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 18),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              height: 180,
              width: double.infinity,
              child: ProductImage(imageUrl: produk.gambar),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            produk.kategori,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.primaryDarkColor,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  produk.nama,
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              WishlistButton(
                idProduk: produk.idProduk,
                iconSize: 24,
                showBackground: false,
                messenger: widget.parentMessenger,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppFormatters.formatRupiah(produk.harga),
                style: GoogleFonts.poppins(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryColor,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListenableBuilder(
                    listenable: WishlistService.instance,
                    builder: (context, _) {
                      final favCount = WishlistService.instance
                          .displayFavoriteCount(produk);
                      if (favCount <= 0) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.favorite_rounded,
                              size: 14,
                              color: Color(0xFFF43F5E),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '$favCount favorit',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: AppTheme.textSecondaryColor,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  Text(
                    'Stok: ${produk.stok}',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.textSecondaryColor,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (produk.deskripsi != null &&
              produk.deskripsi!.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              produk.deskripsi!,
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: AppTheme.textSecondaryColor,
                height: 1.5,
              ),
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      onPressed: _quantity > 1
                          ? () => setState(() => _quantity--)
                          : null,
                      icon: const Icon(Icons.remove_rounded, size: 18),
                    ),
                    Text(
                      '$_quantity',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimaryColor,
                      ),
                    ),
                    IconButton(
                      onPressed: canOrder && _quantity < maxStock
                          ? () => setState(() => _quantity++)
                          : null,
                      icon: const Icon(Icons.add_rounded, size: 18),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: canOrder
                        ? () {
                            CartService.instance.addItem(
                              produk,
                              quantity: _quantity,
                            );
                            Navigator.pop(context);
                            widget.parentMessenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  '${produk.nama} ditambahkan ke keranjang.',
                                  style: GoogleFonts.poppins(
                                    color: Colors.white,
                                  ),
                                ),
                                backgroundColor: const Color(0xFF22C55E),
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            );
                          }
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF22C55E),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      canOrder ? 'Tambah ke Keranjang' : 'Stok Habis',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const Divider(color: Color(0xFFE5E7EB), height: 32),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Ulasan Pembeli',
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimaryColor,
                      ),
                    ),
                    if (reviewCount > 0)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            size: 16,
                            color: AppTheme.accentColor,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${avgRating.toStringAsFixed(1)} ($reviewCount ulasan)',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimaryColor,
                            ),
                          ),
                        ],
                      )
                    else
                      Text(
                        'Belum ada ulasan',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: AppTheme.textLightColor,
                        ),
                      ),
                  ],
                ),
              ),
              if (!_isLoadingReviews &&
                  (_myReview != null || _eligibleOrderId != null)) ...[
                const SizedBox(width: 12),
                TextButton.icon(
                  onPressed: _openReviewModal,
                  icon: Icon(
                    _myReview != null
                        ? Icons.edit_outlined
                        : Icons.rate_review_outlined,
                    size: 15,
                    color: AppTheme.primaryDarkColor,
                  ),
                  label: Text(
                    _myReview != null ? 'Edit Ulasan' : 'Tulis Ulasan',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.primaryDarkColor,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    overlayColor: Colors.transparent,
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          if (_isLoadingReviews)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ),
            )
          else if (_reviewsError != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                _reviewsError!,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: const Color(0xFFDC2626),
                ),
              ),
            )
          else if (_reviews.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.backgroundColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE5E7EB)),
              ),
              child: Text(
                'Belum ada ulasan untuk produk ini.',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: AppTheme.textSecondaryColor,
                ),
              ),
            )
          else
            ..._reviews.map((review) => _ReviewItemCard(review: review)),
        ],
      ),
    );
  }
}

class _ReviewItemCard extends StatelessWidget {
  final UlasanModel review;

  const _ReviewItemCard({required this.review});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  review.namaUser ?? 'Pelanggan',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
              ),
              Text(
                AppFormatters.formatDate(review.tglUlasan),
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  color: AppTheme.textLightColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: List.generate(5, (index) {
              return Icon(
                index < review.rating
                    ? Icons.star_rounded
                    : Icons.star_outline_rounded,
                size: 16,
                color: index < review.rating
                    ? AppTheme.accentColor
                    : const Color(0xFFD1D5DB),
              );
            }),
          ),
          const SizedBox(height: 8),
          Text(
            review.komentar,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppTheme.textSecondaryColor,
              height: 1.45,
            ),
          ),
          if (review.hasAdminReply) ...[
            const SizedBox(height: 10),
            Container(
              margin: const EdgeInsets.only(left: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.primaryLightColor.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.primaryColor.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Balasan Admin',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primaryDarkColor,
                        ),
                      ),
                      if (review.tglBalasan != null)
                        Text(
                          AppFormatters.formatDate(review.tglBalasan!),
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            color: AppTheme.textSecondaryColor,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    review.balasanAdmin!,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: AppTheme.textPrimaryColor,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class ProductImage extends StatelessWidget {
  final String? imageUrl;

  const ProductImage({super.key, required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    final trimmed = imageUrl?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return Container(
        color: AppTheme.primaryLightColor.withValues(alpha: 0.45),
        alignment: Alignment.center,
        child: const Icon(
          Icons.eco_outlined,
          size: 36,
          color: AppTheme.primaryColor,
        ),
      );
    }

    return Image.network(
      trimmed,
      fit: BoxFit.cover,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return Container(
          color: const Color(0xFFF3F4F6),
          alignment: Alignment.center,
          child: const SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppTheme.primaryColor,
            ),
          ),
        );
      },
      errorBuilder: (context, error, stackTrace) {
        return Container(
          color: const Color(0xFFF3F4F6),
          alignment: Alignment.center,
          child: const Icon(
            Icons.image_not_supported_outlined,
            size: 32,
            color: AppTheme.textLightColor,
          ),
        );
      },
    );
  }
}
