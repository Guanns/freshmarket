import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../auth/presentation/pages/login_page.dart';
import '../../../catalog/data/models/ulasan_model.dart';
import '../../../catalog/data/repositories/ulasan_repository.dart';
import '../../../catalog/presentation/widgets/review_form_sheet.dart';
import '../../data/models/detail_pesanan_model.dart';
import '../../data/models/pesanan_model.dart';
import '../../data/repositories/pesanan_repository.dart';
import 'payment_page.dart';

enum _OrderFilter { all, unpaid, ongoing, completed, cancelled }

class OrdersPage extends StatefulWidget {
  final VoidCallback? onExploreCatalog;

  const OrdersPage({
    super.key,
    this.onExploreCatalog,
  });

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  final PesananRepository _pesananRepository = PesananRepository();
  final UlasanRepository _ulasanRepository = UlasanRepository();

  StreamSubscription<AuthState>? _authSubscription;
  User? _currentUser;
  bool _isLoading = false;
  bool _isUpdatingOrder = false;
  String? _errorMessage;
  List<PesananModel> _orders = const [];
  Map<int, UlasanModel> _userReviewsByProduct = const {};
  _OrderFilter _selectedFilter = _OrderFilter.all;

  @override
  void initState() {
    super.initState();
    _currentUser = SupabaseService.client.auth.currentUser;
    if (_currentUser != null) {
      _loadOrders();
    }

    PesananRepository.ordersVersion.addListener(_onOrdersVersionChanged);
    UlasanRepository.reviewsVersion.addListener(_onOrdersVersionChanged);
    _authSubscription =
        SupabaseService.client.auth.onAuthStateChange.listen((authState) {
      if (!mounted) return;
      final nextUser = authState.session?.user;
      final userChanged = nextUser?.id != _currentUser?.id;
      setState(() {
        _currentUser = nextUser;
        if (nextUser == null) {
          _orders = const [];
          _userReviewsByProduct = const {};
          _errorMessage = null;
          _isLoading = false;
          _selectedFilter = _OrderFilter.all;
        }
      });
      if (nextUser != null && userChanged) {
        _loadOrders();
      }
    });
  }

  void _onOrdersVersionChanged() {
    if (_currentUser != null && mounted) {
      _loadOrders();
    }
  }

  @override
  void dispose() {
    PesananRepository.ordersVersion.removeListener(_onOrdersVersionChanged);
    UlasanRepository.reviewsVersion.removeListener(_onOrdersVersionChanged);
    _authSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadOrders() async {
    if (_currentUser == null) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final results = await Future.wait([
        _pesananRepository.fetchUserOrders(),
        _ulasanRepository.fetchUserReviewsMap(),
      ]);
      if (!mounted) return;
      setState(() {
        _orders = results[0] as List<PesananModel>;
        _userReviewsByProduct = results[1] as Map<int, UlasanModel>;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal memuat riwayat pesanan. Periksa koneksi Anda.',
        );
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: Text(
          'Pesanan Saya',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimaryColor,
          ),
        ),
      ),
      body: _currentUser == null
          ? EmptyStateView(
              icon: Icons.receipt_long_outlined,
              title: 'Masuk untuk Melihat Pesanan',
              subtitle:
                  'Riwayat dan status pesanan Anda akan tampil setelah masuk ke akun FreshMarket.',
              actionLabel: 'Masuk Sekarang',
              onAction: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const LoginPage()),
                );
              },
            )
          : _buildAuthenticatedBody(),
    );
  }

  bool _matchesFilter(PesananModel order, _OrderFilter filter) {
    final payment = order.statusPembayaran.trim().toLowerCase();
    final status = order.statusPesanan.trim().toLowerCase();
    switch (filter) {
      case _OrderFilter.all:
        return true;
      case _OrderFilter.unpaid:
        return payment != 'lunas' && status != 'dibatalkan';
      case _OrderFilter.ongoing:
        return payment == 'lunas' &&
            (status == 'pending' ||
                status == 'diproses' ||
                status == 'dikirim');
      case _OrderFilter.completed:
        return status == 'selesai';
      case _OrderFilter.cancelled:
        return status == 'dibatalkan';
    }
  }

  Widget _buildAuthenticatedBody() {
    if (_isLoading) {
      return const LoadingStateView(message: 'Memuat riwayat pesanan...');
    }

    if (_errorMessage != null) {
      return RefreshIndicator(
        color: AppTheme.primaryColor,
        onRefresh: _loadOrders,
        child: RefreshableStateContainer(
          child: ErrorStateView(
            title: 'Gagal Memuat Pesanan',
            message: _errorMessage!,
            onRetry: _loadOrders,
          ),
        ),
      );
    }

    if (_orders.isEmpty) {
      return RefreshIndicator(
        color: AppTheme.primaryColor,
        onRefresh: _loadOrders,
        child: RefreshableStateContainer(
          child: EmptyStateView(
            icon: Icons.receipt_long_outlined,
            title: 'Belum Ada Pesanan',
            subtitle:
                'Pesanan yang Anda buat dari katalog akan tercatat di sini.',
            actionLabel:
                widget.onExploreCatalog != null ? 'Mulai Belanja' : 'Muat Ulang',
            onAction: widget.onExploreCatalog ?? _loadOrders,
          ),
        ),
      );
    }

    final countAll = _orders.length;
    final countUnpaid =
        _orders.where((o) => _matchesFilter(o, _OrderFilter.unpaid)).length;
    final countOngoing =
        _orders.where((o) => _matchesFilter(o, _OrderFilter.ongoing)).length;
    final countCompleted =
        _orders.where((o) => _matchesFilter(o, _OrderFilter.completed)).length;
    final countCancelled =
        _orders.where((o) => _matchesFilter(o, _OrderFilter.cancelled)).length;

    final filteredOrders = _selectedFilter == _OrderFilter.all
        ? _orders
        : _orders
            .where((o) => _matchesFilter(o, _selectedFilter))
            .toList();

    return Column(
      children: [
        Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(
              bottom: BorderSide(color: Color(0xFFE5E7EB), width: 1),
            ),
          ),
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _OrderFilterChip(
                  label: 'Semua ($countAll)',
                  selected: _selectedFilter == _OrderFilter.all,
                  onTap: () =>
                      setState(() => _selectedFilter = _OrderFilter.all),
                ),
                const SizedBox(width: 8),
                _OrderFilterChip(
                  label: 'Belum Bayar ($countUnpaid)',
                  selected: _selectedFilter == _OrderFilter.unpaid,
                  onTap: () =>
                      setState(() => _selectedFilter = _OrderFilter.unpaid),
                ),
                const SizedBox(width: 8),
                _OrderFilterChip(
                  label: 'Berjalan ($countOngoing)',
                  selected: _selectedFilter == _OrderFilter.ongoing,
                  onTap: () =>
                      setState(() => _selectedFilter = _OrderFilter.ongoing),
                ),
                const SizedBox(width: 8),
                _OrderFilterChip(
                  label: 'Selesai ($countCompleted)',
                  selected: _selectedFilter == _OrderFilter.completed,
                  onTap: () =>
                      setState(() => _selectedFilter = _OrderFilter.completed),
                ),
                const SizedBox(width: 8),
                _OrderFilterChip(
                  label: 'Dibatalkan ($countCancelled)',
                  selected: _selectedFilter == _OrderFilter.cancelled,
                  onTap: () =>
                      setState(() => _selectedFilter = _OrderFilter.cancelled),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: AppTheme.primaryColor,
            onRefresh: _loadOrders,
            child: filteredOrders.isEmpty
                ? RefreshableStateContainer(
                    child: EmptyStateView(
                      icon: Icons.filter_list_off_rounded,
                      title: 'Tidak Ada Pesanan',
                      subtitle:
                          'Belum ada pesanan pada kategori status yang dipilih.',
                      actionLabel: 'Reset Filter',
                      onAction: () =>
                          setState(() => _selectedFilter = _OrderFilter.all),
                    ),
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    itemCount: filteredOrders.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 14),
                    itemBuilder: (context, index) {
                      final order = filteredOrders[index];
                      final isUnpaid =
                          order.statusPembayaran.trim().toLowerCase() !=
                              'lunas' &&
                          order.statusPesanan.trim().toLowerCase() !=
                              'dibatalkan';
                      return _OrderCard(
                        order: order,
                        isBusy: _isUpdatingOrder,
                        userReviewsByProduct: _userReviewsByProduct,
                        onOpenPayment:
                            isUnpaid ? () => _openPaymentPage(order) : null,
                        onConfirmReceived: () => _confirmReceiveOrder(order),
                        onDelete: () => _confirmDeleteOrder(order),
                        onReviewProduct: (detail, existingReview) =>
                            _openReviewSheet(order, detail, existingReview),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }

  Future<void> _openPaymentPage(PesananModel order) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PaymentPage(order: order),
      ),
    );
    if (!mounted) return;
    await _loadOrders();
  }

  Future<void> _openReviewSheet(
    PesananModel order,
    DetailPesananModel detail,
    UlasanModel? existingReview,
  ) async {
    final idProduk = detail.idProduk;
    if (idProduk == null) return;
    final productName = detail.produk?.nama ?? 'Produk #$idProduk';

    final saved = await showReviewFormSheet(
      context,
      idProduk: idProduk,
      namaProduk: productName,
      idPesanan: order.idPesanan,
      initialReview: existingReview,
      ulasanRepository: _ulasanRepository,
    );

    if (saved == true && mounted) {
      _showSnackBar(
        existingReview != null
            ? 'Ulasan berhasil diperbarui.'
            : 'Terima kasih atas ulasan Anda!',
      );
      await _loadOrders();
    }
  }

  Future<void> _confirmReceiveOrder(PesananModel order) async {
    if (_isUpdatingOrder) return;
    final confirmed = await _showConfirmDialog(
      title: 'Konfirmasi Pesanan Diterima?',
      message:
          'Pastikan seluruh item pada Pesanan #${order.idPesanan} sudah Anda terima dengan baik.',
      confirmLabel: 'Pesanan Diterima',
      isDestructive: false,
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isUpdatingOrder = true);
    try {
      await _pesananRepository.updateOrderStatus(
        idPesanan: order.idPesanan,
        statusPesanan: 'selesai',
      );
      if (!mounted) return;
      _showSnackBar('Pesanan #${order.idPesanan} telah selesai.');
    } catch (e) {
      if (!mounted) return;
      _showSnackBar(
        AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal mengonfirmasi pesanan.',
        ),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _isUpdatingOrder = false);
      }
    }
  }

  Future<void> _confirmDeleteOrder(PesananModel order) async {
    if (_isUpdatingOrder) return;
    final confirmed = await _showConfirmDialog(
      title: 'Hapus Riwayat Pesanan?',
      message:
          'Riwayat Pesanan #${order.idPesanan} akan dihapus dari daftar pesanan Anda.',
      confirmLabel: 'Hapus',
      isDestructive: true,
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isUpdatingOrder = true);
    try {
      await _pesananRepository.deleteOrder(order.idPesanan);
      if (!mounted) return;
      _showSnackBar('Riwayat Pesanan #${order.idPesanan} berhasil dihapus.');
    } catch (e) {
      if (!mounted) return;
      _showSnackBar(
        AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal menghapus riwayat pesanan.',
        ),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _isUpdatingOrder = false);
      }
    }
  }

  Future<bool?> _showConfirmDialog({
    required String title,
    required String message,
    required String confirmLabel,
    required bool isDestructive,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimaryColor,
            ),
          ),
          content: Text(
            message,
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: AppTheme.textSecondaryColor,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(
                'Batal',
                style: GoogleFonts.poppins(
                  color: AppTheme.textSecondaryColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: isDestructive
                    ? const Color(0xFFEF4444)
                    : const Color(0xFF22C55E),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                confirmLabel,
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w500,
          ),
        ),
        backgroundColor: isError ? Colors.redAccent : const Color(0xFF22C55E),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  final PesananModel order;
  final bool isBusy;
  final Map<int, UlasanModel> userReviewsByProduct;
  final VoidCallback? onOpenPayment;
  final VoidCallback onConfirmReceived;
  final VoidCallback onDelete;
  final void Function(DetailPesananModel detail, UlasanModel? existingReview)
      onReviewProduct;

  const _OrderCard({
    required this.order,
    required this.isBusy,
    required this.userReviewsByProduct,
    this.onOpenPayment,
    required this.onConfirmReceived,
    required this.onDelete,
    required this.onReviewProduct,
  });

  ({String label, Color color}) _statusMeta(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return (label: 'Menunggu', color: const Color(0xFFD97706));
      case 'diproses':
        return (label: 'Diproses', color: const Color(0xFF2563EB));
      case 'dikirim':
        return (label: 'Dikirim', color: const Color(0xFF0284C7));
      case 'selesai':
        return (label: 'Selesai', color: AppTheme.primaryDarkColor);
      case 'dibatalkan':
        return (label: 'Dibatalkan', color: const Color(0xFFDC2626));
      default:
        return (label: status, color: AppTheme.textSecondaryColor);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _statusMeta(order.statusPesanan);
    final isUnpaid =
        order.statusPembayaran.trim().toLowerCase() != 'lunas' &&
        order.statusPesanan.trim().toLowerCase() != 'dibatalkan';

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        hoverColor: Colors.transparent,
        onTap: isUnpaid && !isBusy ? onOpenPayment : null,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Pesanan #${order.idPesanan}',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimaryColor,
                ),
              ),
              Text(
                status.label,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: status.color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            AppFormatters.formatDateTime(order.tglPesanan),
            style: GoogleFonts.poppins(
              fontSize: 11,
              color: AppTheme.textSecondaryColor,
            ),
          ),
          const Divider(color: Color(0xFFE5E7EB), height: 22),

          if (order.detailPesanan.isEmpty)
            Text(
              'Detail item tidak tersedia',
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: AppTheme.textSecondaryColor,
              ),
            )
          else
            ...order.detailPesanan.map((detail) {
              final productName = detail.produk?.nama ??
                  'Produk #${detail.idProduk ?? '-'}';
              final isCompleted =
                  order.statusPesanan.trim().toLowerCase() == 'selesai';
              final existingReview = detail.idProduk != null
                  ? userReviewsByProduct[detail.idProduk!]
                  : null;

              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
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
                                productName,
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textPrimaryColor,
                                ),
                              ),
                              Text(
                                '${detail.jumlah} x ${AppFormatters.formatRupiah(detail.harga)}',
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  color: AppTheme.textSecondaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          AppFormatters.formatRupiah(detail.subtotal),
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimaryColor,
                          ),
                        ),
                      ],
                    ),
                    if (isCompleted && detail.idProduk != null) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: isBusy
                              ? null
                              : () => onReviewProduct(detail, existingReview),
                          icon: Icon(
                            existingReview != null
                                ? Icons.edit_outlined
                                : Icons.star_outline_rounded,
                            size: 14,
                            color: AppTheme.primaryDarkColor,
                          ),
                          label: Text(
                            existingReview != null
                                ? 'Edit Ulasan'
                                : 'Beri Ulasan',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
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
                      ),
                    ],
                  ],
                ),
              );
            }),

          const Divider(color: Color(0xFFE5E7EB), height: 20),

          Text(
            'Alamat: ${order.alamatPenerima}',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppTheme.textSecondaryColor,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Text(
                order.metodePembayaran != null &&
                        order.metodePembayaran!.trim().isNotEmpty
                    ? '${order.metodePembayaran} • '
                    : 'Pembayaran: ',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: AppTheme.textSecondaryColor,
                ),
              ),
              Text(
                order.statusPembayaran,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: order.statusPembayaran.trim().toLowerCase() == 'lunas'
                      ? AppTheme.primaryDarkColor
                      : const Color(0xFFD97706),
                ),
              ),
            ],
          ),
          if (order.kodeVoucher != null &&
              order.kodeVoucher!.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Voucher: ${order.kodeVoucher}',
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.primaryDarkColor,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Ongkir: ${AppFormatters.formatRupiah(order.ongkir)}',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: AppTheme.textSecondaryColor,
                ),
              ),
              Text(
                'Total ${AppFormatters.formatRupiah(order.totalHarga)}',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryColor,
                ),
              ),
            ],
          ),
          if (order.statusPembayaran.trim().toLowerCase() == 'belum bayar' &&
              order.statusPesanan.trim().toLowerCase() != 'dibatalkan') ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton(
                onPressed: isBusy ? null : onOpenPayment,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF22C55E),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  'Bayar Sekarang',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
          if (order.statusPesanan.trim().toLowerCase() == 'dikirim') ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton(
                onPressed: isBusy ? null : onConfirmReceived,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF22C55E),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  'Pesanan Diterima',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
          if (order.statusPesanan.trim().toLowerCase() == 'selesai' ||
              order.statusPesanan.trim().toLowerCase() == 'dibatalkan') ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: isBusy ? null : onDelete,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 16,
                  color: Color(0xFFEF4444),
                ),
                label: Text(
                  'Hapus',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFEF4444),
                  ),
                ),
                style: TextButton.styleFrom(
                  overlayColor: Colors.transparent,
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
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

class _OrderFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _OrderFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      hoverColor: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppTheme.primaryColor : AppTheme.backgroundColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppTheme.primaryColor : const Color(0xFFE5E7EB),
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppTheme.textSecondaryColor,
          ),
        ),
      ),
    );
  }
}
