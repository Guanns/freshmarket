import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../auth/data/services/auth_service.dart';
import '../../../main/presentation/pages/main_layout.dart';
import '../../../orders/data/models/pesanan_model.dart';
import '../../../orders/data/repositories/pesanan_repository.dart';
import '../../../profile/data/models/user_model.dart';

class KasirLayout extends StatefulWidget {
  const KasirLayout({super.key});

  @override
  State<KasirLayout> createState() => _KasirLayoutState();
}

class _KasirLayoutState extends State<KasirLayout> {
  final AuthService _authService = AuthService();
  final PesananRepository _pesananRepository = PesananRepository();

  int _currentIndex = 0;
  bool _isLoading = true;
  bool _isUpdatingOrder = false;
  bool _isSigningOut = false;
  String? _errorMessage;

  UserModel? _kasirProfile;
  List<PesananModel> _orders = const [];

  static const List<String> _tabTitles = [
    'Pesanan Masuk',
    'Tracking Pesanan',
    'Profil Kasir',
  ];

  @override
  void initState() {
    super.initState();
    _loadKasirData();
  }

  Future<void> _loadKasirData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final results = await Future.wait([
        _authService.fetchCurrentUserProfile(),
        _pesananRepository.fetchAllOrders(),
      ]);

      if (!mounted) return;
      setState(() {
        _kasirProfile = results[0] as UserModel?;
        _orders = results[1] as List<PesananModel>;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal memuat data kasir.',
        );
        _isLoading = false;
      });
    }
  }

  Future<void> _handleSignOut() async {
    if (_isSigningOut) return;
    setState(() => _isSigningOut = true);

    try {
      await _authService.signOut();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const MainLayout()),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      _showSnackBar(
        AppFormatters.mapErrorMessage(e, fallback: 'Gagal keluar dari akun.'),
        isError: true,
      );
      setState(() => _isSigningOut = false);
    }
  }

  String? get _currentUserId => SupabaseService.client.auth.currentUser?.id;

  Future<void> _confirmAndUpdateOrderStatus({
    required PesananModel order,
    required String nextStatus,
    required String dialogTitle,
    required String dialogMessage,
    required String confirmLabel,
    bool isDestructive = false,
  }) async {
    if (_isUpdatingOrder) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            dialogTitle,
            style: GoogleFonts.poppins(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimaryColor,
            ),
          ),
          content: Text(
            dialogMessage,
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

    if (confirmed != true || !mounted) return;

    setState(() => _isUpdatingOrder = true);
    try {
      if (nextStatus == 'dibatalkan') {
        await _pesananRepository.rejectOrder(order.idPesanan);
      } else {
        await _pesananRepository.updateOrderStatus(
          idPesanan: order.idPesanan,
          statusPesanan: nextStatus,
          idKasir: _currentUserId,
        );
      }
      if (!mounted) return;
      _showSnackBar(
        'Pesanan #${order.idPesanan} diperbarui menjadi ${_statusLabel(nextStatus)}.',
      );
      await _loadKasirData();
    } catch (e) {
      if (!mounted) return;
      _showSnackBar(
        AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal memperbarui status pesanan.',
        ),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _isUpdatingOrder = false);
      }
    }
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

  String _statusLabel(String status) {
    switch (status.trim().toLowerCase()) {
      case 'pending':
        return 'Menunggu Verifikasi';
      case 'diproses':
        return 'Diproses';
      case 'dikirim':
        return 'Dikirim';
      case 'selesai':
        return 'Selesai';
      case 'dibatalkan':
        return 'Dibatalkan';
      default:
        return status;
    }
  }

  Color _statusColor(String status) {
    switch (status.trim().toLowerCase()) {
      case 'pending':
        return const Color(0xFFB45309);
      case 'diproses':
      case 'dikirim':
      case 'selesai':
        return AppTheme.primaryDarkColor;
      case 'dibatalkan':
        return const Color(0xFFEF4444);
      default:
        return AppTheme.textSecondaryColor;
    }
  }

  String get _kasirName {
    final profileName = _kasirProfile?.nama.trim();
    if (profileName != null && profileName.isNotEmpty) return profileName;
    final metaName = SupabaseService.client.auth.currentUser
        ?.userMetadata?['name']
        ?.toString()
        .trim();
    if (metaName != null && metaName.isNotEmpty) return metaName;
    return 'Kasir FreshMarket';
  }

  String get _kasirEmail {
    final profileEmail = _kasirProfile?.email.trim();
    if (profileEmail != null && profileEmail.isNotEmpty) return profileEmail;
    return SupabaseService.client.auth.currentUser?.email ?? '-';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _tabTitles[_currentIndex],
              style: GoogleFonts.poppins(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimaryColor,
              ),
            ),
            Text(
              '$_kasirName ($_kasirEmail)',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: AppTheme.textSecondaryColor,
              ),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: _isSigningOut ? null : _handleSignOut,
            icon: const Icon(
              Icons.logout_rounded,
              size: 18,
              color: Color(0xFFEF4444),
            ),
            label: Text(
              'Keluar',
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: const Color(0xFFEF4444),
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _isLoading
          ? const LoadingStateView(message: 'Memuat data kasir...')
          : _errorMessage != null
              ? RefreshIndicator(
                  color: AppTheme.primaryColor,
                  onRefresh: _loadKasirData,
                  child: RefreshableStateContainer(
                    child: ErrorStateView(
                      title: 'Gagal Memuat Data Kasir',
                      message: _errorMessage!,
                      onRetry: _loadKasirData,
                    ),
                  ),
                )
              : IndexedStack(
                  index: _currentIndex,
                  children: [
                    _buildIncomingOrdersTab(),
                    _buildTrackingTab(),
                    _buildKasirProfileTab(),
                  ],
                ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE5E7EB), width: 0.5)),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) => setState(() => _currentIndex = index),
          backgroundColor: Colors.white,
          selectedItemColor: AppTheme.primaryColor,
          unselectedItemColor: AppTheme.textLightColor,
          selectedLabelStyle: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
          unselectedLabelStyle: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
          elevation: 0,
          type: BottomNavigationBarType.fixed,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.receipt_long_outlined),
              activeIcon: Icon(Icons.receipt_long_rounded),
              label: 'Pesanan Masuk',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.local_shipping_outlined),
              activeIcon: Icon(Icons.local_shipping_rounded),
              label: 'Tracking',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person_outline_rounded),
              activeIcon: Icon(Icons.person_rounded),
              label: 'Profil',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIncomingOrdersTab() {
    final pendingOrders = _orders
        .where(
          (o) =>
              o.statusPesanan.trim().toLowerCase() == 'pending' &&
              o.statusPembayaran.trim().toLowerCase() == 'lunas',
        )
        .toList();

    return RefreshIndicator(
      color: AppTheme.primaryColor,
      onRefresh: _loadKasirData,
      child: pendingOrders.isEmpty
          ? RefreshableStateContainer(
              child: EmptyStateView(
                icon: Icons.receipt_long_outlined,
                title: 'Belum Ada Pesanan Masuk',
                subtitle: 'Pesanan baru yang menunggu verifikasi akan tampil di sini.',
                actionLabel: 'Muat Ulang',
                onAction: _loadKasirData,
              ),
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: pendingOrders.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final order = pendingOrders[index];
                return _buildOrderCard(
                  order: order,
                  footer: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 46,
                        child: ElevatedButton(
                          onPressed: _isUpdatingOrder
                              ? null
                              : () => _confirmAndUpdateOrderStatus(
                                    order: order,
                                    nextStatus: 'diproses',
                                    dialogTitle: 'Verifikasi & Proses Pesanan?',
                                    dialogMessage:
                                        'Pesanan #${order.idPesanan} akan diverifikasi dan diproses untuk pengiriman.',
                                    confirmLabel: 'Verifikasi',
                                  ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF22C55E),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            'Verifikasi & Proses',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: _isUpdatingOrder
                            ? null
                            : () => _confirmAndUpdateOrderStatus(
                                  order: order,
                                  nextStatus: 'dibatalkan',
                                  dialogTitle: 'Tolak / Batalkan Pesanan?',
                                  dialogMessage:
                                      'Pesanan #${order.idPesanan} akan dibatalkan dan tidak diproses.',
                                  confirmLabel: 'Batalkan',
                                  isDestructive: true,
                                ),
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFFEF4444),
                        ),
                        child: Text(
                          'Tolak / Batalkan',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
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

  Widget _buildTrackingTab() {
    const trackingStatuses = {'diproses', 'dikirim', 'selesai'};
    final trackingOrders = _orders
        .where(
          (o) => trackingStatuses.contains(o.statusPesanan.trim().toLowerCase()),
        )
        .toList();

    return RefreshIndicator(
      color: AppTheme.primaryColor,
      onRefresh: _loadKasirData,
      child: trackingOrders.isEmpty
          ? RefreshableStateContainer(
              child: EmptyStateView(
                icon: Icons.local_shipping_outlined,
                title: 'Belum Ada Pesanan Diproses',
                subtitle:
                    'Pesanan yang sudah diverifikasi akan tampil di sini untuk tracking.',
                actionLabel: 'Muat Ulang',
                onAction: _loadKasirData,
              ),
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: trackingOrders.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final order = trackingOrders[index];
                final status = order.statusPesanan.trim().toLowerCase();

                Widget footer;
                if (status == 'diproses') {
                  footer = Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton(
                        onPressed: _isUpdatingOrder
                            ? null
                            : () => _confirmAndUpdateOrderStatus(
                                  order: order,
                                  nextStatus: 'dikirim',
                                  dialogTitle: 'Kirim Pesanan?',
                                  dialogMessage:
                                      'Status pesanan #${order.idPesanan} akan diubah menjadi Dikirim.',
                                  confirmLabel: 'Kirim',
                                ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF22C55E),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          'Kirim Pesanan',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  );
                } else if (status == 'dikirim') {
                  footer = Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      'Menunggu konfirmasi penerimaan dari pelanggan',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.textSecondaryColor,
                      ),
                    ),
                  );
                } else {
                  final completedText = order.waktuSelesai != null
                      ? 'Selesai pada ${AppFormatters.formatDateTime(order.waktuSelesai!)}'
                      : 'Pesanan telah selesai';
                  footer = Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      completedText,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.primaryDarkColor,
                      ),
                    ),
                  );
                }

                return _buildOrderCard(order: order, footer: footer);
              },
            ),
    );
  }

  Widget _buildOrderCard({
    required PesananModel order,
    required Widget footer,
  }) {
    final invoice = order.noInvoice?.trim();
    final headerTitle = (invoice != null && invoice.isNotEmpty)
        ? '$invoice (#${order.idPesanan})'
        : 'Pesanan #${order.idPesanan}';

    final recipientName = order.namaPenerima?.trim();
    final recipientPhone = order.noHpPenerima?.trim();
    final paymentMethod = order.metodePembayaran?.trim();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  headerTitle,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _statusLabel(order.statusPesanan).toUpperCase(),
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: _statusColor(order.statusPesanan),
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
          const Divider(color: Color(0xFFF3F4F6), height: 18),
          Text(
            (recipientName != null && recipientName.isNotEmpty)
                ? 'Pembeli: $recipientName${(recipientPhone != null && recipientPhone.isNotEmpty) ? ' ($recipientPhone)' : ''}'
                : (recipientPhone != null && recipientPhone.isNotEmpty)
                    ? 'Pembeli: Pelanggan ($recipientPhone)'
                    : 'Pembeli: Pelanggan',
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimaryColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Alamat: ${order.alamatPenerima}',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppTheme.textSecondaryColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Pembayaran: ${(paymentMethod != null && paymentMethod.isNotEmpty) ? paymentMethod : '-'} • ${order.statusPembayaran}',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppTheme.textSecondaryColor,
            ),
          ),
          if (order.detailPesanan.isNotEmpty) ...[
            const Divider(color: Color(0xFFF3F4F6), height: 18),
            ...order.detailPesanan.map((item) {
              final productName = item.produk?.nama.trim().isNotEmpty == true
                  ? item.produk!.nama
                  : 'Produk #${item.idProduk ?? '-'}';
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            productName,
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimaryColor,
                            ),
                          ),
                          Text(
                            '${item.jumlah} x ${AppFormatters.formatRupiah(item.harga)}',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: AppTheme.textSecondaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      AppFormatters.formatRupiah(item.subtotal),
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimaryColor,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
          const Divider(color: Color(0xFFF3F4F6), height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total (${order.detailPesanan.length} item)',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textSecondaryColor,
                ),
              ),
              Text(
                AppFormatters.formatRupiah(order.totalHarga),
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryColor,
                ),
              ),
            ],
          ),
          footer,
        ],
      ),
    );
  }

  Widget _buildKasirProfileTab() {
    final tglDaftar = _kasirProfile != null
        ? AppFormatters.formatDate(_kasirProfile!.tglDaftar)
        : '-';
    final status = (_kasirProfile?.status ?? 'aktif').toLowerCase() == 'aktif'
        ? 'Aktif'
        : 'Nonaktif';

    return RefreshIndicator(
      color: AppTheme.primaryColor,
      onRefresh: _loadKasirData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Informasi Kasir',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
                const SizedBox(height: 16),
                _KasirInfoRow(label: 'Nama', value: _kasirName),
                const Divider(color: Color(0xFFE5E7EB), height: 24),
                _KasirInfoRow(label: 'Email', value: _kasirEmail),
                const Divider(color: Color(0xFFE5E7EB), height: 24),
                const _KasirInfoRow(label: 'Role', value: 'Kasir'),
                const Divider(color: Color(0xFFE5E7EB), height: 24),
                _KasirInfoRow(label: 'Status', value: status),
                const Divider(color: Color(0xFFE5E7EB), height: 24),
                _KasirInfoRow(label: 'Tanggal Daftar', value: tglDaftar),
              ],
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: OutlinedButton.icon(
              onPressed: _isSigningOut ? null : _handleSignOut,
              icon: _isSigningOut
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Color(0xFFEF4444),
                      ),
                    )
                  : const Icon(
                      Icons.logout_rounded,
                      size: 18,
                      color: Color(0xFFEF4444),
                    ),
              label: Text(
                'Keluar',
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFFEF4444),
                ),
              ),
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                side: const BorderSide(color: Color(0xFFFCA5A5), width: 1.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _KasirInfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _KasirInfoRow({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: AppTheme.textSecondaryColor,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimaryColor,
            ),
          ),
        ),
      ],
    );
  }
}
