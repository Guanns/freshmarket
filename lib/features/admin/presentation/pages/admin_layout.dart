import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../auth/data/services/auth_service.dart';
import '../../../catalog/data/models/produk_model.dart';
import '../../../catalog/data/repositories/produk_repository.dart';
import '../../../main/presentation/pages/main_layout.dart';
import '../../../profile/data/models/user_model.dart';
import '../../../profile/data/repositories/user_repository.dart';
import '../../../promo/data/models/voucher_model.dart';
import '../../../promo/data/repositories/voucher_repository.dart';
import '../widgets/produk_form_sheet.dart';
import '../widgets/staff_form_sheet.dart';
import '../widgets/voucher_form_sheet.dart';
import 'admin_review_page.dart';

class AdminLayout extends StatefulWidget {
  const AdminLayout({super.key});

  @override
  State<AdminLayout> createState() => _AdminLayoutState();
}

class _AdminLayoutState extends State<AdminLayout> {
  final AuthService _authService = AuthService();
  final ProdukRepository _produkRepository = ProdukRepository();
  final VoucherRepository _voucherRepository = VoucherRepository();
  final UserRepository _userRepository = UserRepository();

  int _currentIndex = 0;
  bool _isLoading = true;
  bool _isSigningOut = false;
  bool _isDeletingProduct = false;
  bool _isDeletingVoucher = false;
  bool _isUpdatingStaff = false;
  String? _errorMessage;

  UserModel? _adminProfile;
  List<ProdukModel> _products = const [];
  List<VoucherModel> _vouchers = const [];
  List<UserModel> _staffAccounts = const [];

  static const List<String> _tabTitles = [
    'Ringkasan Admin',
    'Kelola Produk',
    'Daftar Voucher',
    'Kelola Akun Staf',
    'Kelola Ulasan',
  ];

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final results = await Future.wait([
        _authService.fetchCurrentUserProfile(),
        _produkRepository.fetchAllProducts(),
        _voucherRepository.fetchAllVouchers(),
        _userRepository.fetchStaffAccounts(),
      ]);

      if (!mounted) return;
      setState(() {
        _adminProfile = results[0] as UserModel?;
        _products = results[1] as List<ProdukModel>;
        _vouchers = results[2] as List<VoucherModel>;
        _staffAccounts = results[3] as List<UserModel>;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal memuat data dashboard admin.',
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

  Future<void> _openCreateProduct() async {
    final saved = await showProdukFormSheet(
      context,
      produkRepository: _produkRepository,
    );
    if (saved == true && mounted) {
      _showSnackBar('Produk berhasil ditambahkan.');
      await _loadDashboardData();
    }
  }

  Future<void> _openEditProduct(ProdukModel produk) async {
    final saved = await showProdukFormSheet(
      context,
      produkRepository: _produkRepository,
      initialProduct: produk,
    );
    if (saved == true && mounted) {
      _showSnackBar('Produk berhasil diperbarui.');
      await _loadDashboardData();
    }
  }

  Future<void> _confirmAndDeleteProduct(ProdukModel produk) async {
    if (_isDeletingProduct) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Hapus Produk?',
            style: GoogleFonts.poppins(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimaryColor,
            ),
          ),
          content: Text(
            'Produk "${produk.nama}" akan dihapus permanen dari katalog.',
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
                backgroundColor: const Color(0xFFEF4444),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                'Hapus',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isDeletingProduct = true);
    try {
      await _produkRepository.deleteProduct(produk.idProduk);
      if (!mounted) return;
      _showSnackBar('Produk "${produk.nama}" berhasil dihapus.');
      await _loadDashboardData();
    } catch (e) {
      if (!mounted) return;
      _showSnackBar(
        AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal menghapus produk.',
        ),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _isDeletingProduct = false);
      }
    }
  }

  String? get _currentUserId => SupabaseService.client.auth.currentUser?.id;

  Future<void> _openCreateStaff() async {
    final saved = await showStaffFormSheet(
      context,
      userRepository: _userRepository,
      currentUserId: _currentUserId,
    );
    if (saved == true && mounted) {
      _showSnackBar('Akun staf berhasil ditambahkan.');
      await _loadDashboardData();
    }
  }

  Future<void> _openEditStaff(UserModel staff) async {
    final saved = await showStaffFormSheet(
      context,
      userRepository: _userRepository,
      initialStaff: staff,
      currentUserId: _currentUserId,
    );
    if (saved == true && mounted) {
      _showSnackBar('Akun staf berhasil diperbarui.');
      await _loadDashboardData();
    }
  }

  Future<void> _openChangePasswordDialog({
    required String targetUserId,
    required String displayName,
  }) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _ChangePasswordDialog(
        displayName: displayName,
        onSubmit: (newPassword) => _userRepository.updateStaffPassword(
          targetUserId: targetUserId,
          newPassword: newPassword,
        ),
      ),
    );
    if (changed == true && mounted) {
      _showSnackBar('Kata sandi "$displayName" berhasil diperbarui.');
    }
  }

  Future<void> _confirmAndToggleStaffStatus(UserModel staff) async {
    if (_isUpdatingStaff || staff.idUser == _currentUserId) return;

    final nextStatus = staff.isActive ? 'nonaktif' : 'aktif';
    final actionLabel = staff.isActive ? 'Nonaktifkan' : 'Aktifkan';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            '$actionLabel Akun Staf?',
            style: GoogleFonts.poppins(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimaryColor,
            ),
          ),
          content: Text(
            staff.isActive
                ? 'Akun "${staff.nama}" akan dinonaktifkan dan tidak dapat mengakses sistem.'
                : 'Akun "${staff.nama}" akan diaktifkan kembali.',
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
                backgroundColor: staff.isActive
                    ? const Color(0xFFEF4444)
                    : const Color(0xFF22C55E),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                actionLabel,
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isUpdatingStaff = true);
    try {
      await _userRepository.updateStaffAccount(
        idUser: staff.idUser,
        nama: staff.nama,
        role: staff.normalizedRole,
        status: nextStatus,
        noHp: staff.noHp,
      );
      if (!mounted) return;
      _showSnackBar(
        'Akun "${staff.nama}" berhasil di${nextStatus == 'aktif' ? 'aktifkan' : 'nonaktifkan'}.',
      );
      await _loadDashboardData();
    } catch (e) {
      if (!mounted) return;
      _showSnackBar(
        AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal memperbarui status akun staf.',
        ),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _isUpdatingStaff = false);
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

  String get _adminName {
    final profileName = _adminProfile?.nama.trim();
    if (profileName != null && profileName.isNotEmpty) return profileName;
    final metaName = SupabaseService.client.auth.currentUser
        ?.userMetadata?['name']
        ?.toString()
        .trim();
    if (metaName != null && metaName.isNotEmpty) return metaName;
    return 'Admin FreshMarket';
  }

  String get _adminEmail {
    final profileEmail = _adminProfile?.email.trim();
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
              '$_adminName ($_adminEmail)',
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
            icon: _isSigningOut
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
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
          ? const LoadingStateView(message: 'Memuat data admin...')
          : _errorMessage != null
              ? RefreshIndicator(
                  color: AppTheme.primaryColor,
                  onRefresh: _loadDashboardData,
                  child: RefreshableStateContainer(
                    child: ErrorStateView(
                      title: 'Gagal Memuat Dashboard',
                      message: _errorMessage!,
                      onRetry: _loadDashboardData,
                    ),
                  ),
                )
              : IndexedStack(
                  index: _currentIndex,
                  children: [
                    _buildSummaryTab(),
                    _buildProductsTab(),
                    _buildVouchersTab(),
                    _buildStaffTab(),
                    const AdminReviewPage(),
                  ],
                ),
      floatingActionButton: _buildFloatingActionButton(),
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
              icon: Icon(Icons.dashboard_outlined),
              activeIcon: Icon(Icons.dashboard_rounded),
              label: 'Ringkasan',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.inventory_2_outlined),
              activeIcon: Icon(Icons.inventory_2_rounded),
              label: 'Produk',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.local_offer_outlined),
              activeIcon: Icon(Icons.local_offer_rounded),
              label: 'Voucher',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.manage_accounts_outlined),
              activeIcon: Icon(Icons.manage_accounts_rounded),
              label: 'Staf',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.rate_review_outlined),
              activeIcon: Icon(Icons.rate_review_rounded),
              label: 'Ulasan',
            ),
          ],
        ),
      ),
    );
  }

  Widget? _buildFloatingActionButton() {
    if (_isLoading || _errorMessage != null) return null;
    if (_currentIndex != 1 && _currentIndex != 2 && _currentIndex != 3) {
      return null;
    }

    late final VoidCallback onPressed;
    late final String label;
    if (_currentIndex == 1) {
      onPressed = _openCreateProduct;
      label = 'Tambah Produk';
    } else if (_currentIndex == 2) {
      onPressed = _openCreateVoucher;
      label = 'Tambah Voucher';
    } else {
      onPressed = _openCreateStaff;
      label = 'Tambah Staf';
    }

    return FloatingActionButton.extended(
      onPressed: onPressed,
      backgroundColor: const Color(0xFF22C55E),
      foregroundColor: Colors.white,
      elevation: 1,
      icon: const Icon(Icons.add_rounded),
      label: Text(
        label,
        style: GoogleFonts.poppins(
          fontSize: 13,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildSummaryTab() {
    final activeProducts =
        _products.where((p) => p.status.toLowerCase() == 'tersedia').length;
    final activeVouchers =
        _vouchers.where((v) => v.statusVoucher == 'aktif').length;

    return RefreshIndicator(
      color: AppTheme.primaryColor,
      onRefresh: _loadDashboardData,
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
                  'Akun Administrator',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.primaryDarkColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _adminName,
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _adminEmail,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: AppTheme.textSecondaryColor,
                  ),
                ),
                const SizedBox(height: 16),
                if (_currentUserId != null) ...[
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: OutlinedButton.icon(
                      onPressed: () => _openChangePasswordDialog(
                        targetUserId: _currentUserId!,
                        displayName: _adminName,
                      ),
                      icon: const Icon(
                        Icons.lock_reset_rounded,
                        size: 18,
                        color: AppTheme.primaryDarkColor,
                      ),
                      label: Text(
                        'Ubah Kata Sandi',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primaryDarkColor,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFFE5E7EB)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: OutlinedButton.icon(
                    onPressed: _isSigningOut ? null : _handleSignOut,
                    icon: const Icon(
                      Icons.logout_rounded,
                      size: 18,
                      color: Color(0xFFEF4444),
                    ),
                    label: Text(
                      'Keluar',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFFEF4444),
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFFFCA5A5)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  label: 'Total Produk',
                  value: '${_products.length}',
                  caption: '$activeProducts tersedia',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MetricCard(
                  label: 'Total Voucher',
                  value: '${_vouchers.length}',
                  caption: '$activeVouchers aktif',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProductsTab() {
    return RefreshIndicator(
      color: AppTheme.primaryColor,
      onRefresh: _loadDashboardData,
      child: _products.isEmpty
          ? RefreshableStateContainer(
              child: EmptyStateView(
                icon: Icons.inventory_2_outlined,
                title: 'Belum Ada Produk',
                subtitle:
                    'Tambahkan produk pertama untuk ditampilkan di katalog.',
                actionLabel: 'Tambah Produk',
                onAction: _openCreateProduct,
              ),
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
              itemCount: _products.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final produk = _products[index];
                final statusColor = produk.status == 'tersedia'
                    ? AppTheme.primaryDarkColor
                    : (produk.status == 'habis'
                        ? const Color(0xFFB45309)
                        : AppTheme.textSecondaryColor);

                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE5E7EB)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: SizedBox(
                              width: 56,
                              height: 56,
                              child: produk.gambar != null &&
                                      produk.gambar!.trim().isNotEmpty
                                  ? Image.network(
                                      produk.gambar!.trim(),
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) =>
                                          _buildProductThumbFallback(),
                                    )
                                  : _buildProductThumbFallback(),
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
                                      child: Text(
                                        produk.nama,
                                        style: GoogleFonts.poppins(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          color: AppTheme.textPrimaryColor,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      produk.status.toUpperCase(),
                                      style: GoogleFonts.poppins(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: statusColor,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${produk.kategori} • Stok: ${produk.stok}',
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    color: AppTheme.textSecondaryColor,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  AppFormatters.formatRupiah(produk.harga),
                                  style: GoogleFonts.poppins(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.primaryColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Divider(color: Color(0xFFF3F4F6), height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton.icon(
                            onPressed: _isDeletingProduct
                                ? null
                                : () => _openEditProduct(produk),
                            icon: const Icon(
                              Icons.edit_outlined,
                              size: 16,
                              color: AppTheme.primaryDarkColor,
                            ),
                            label: Text(
                              'Edit',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.primaryDarkColor,
                              ),
                            ),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton.icon(
                            onPressed: _isDeletingProduct
                                ? null
                                : () => _confirmAndDeleteProduct(produk),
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
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }

  Widget _buildProductThumbFallback() {
    return Container(
      color: AppTheme.primaryLightColor.withValues(alpha: 0.45),
      alignment: Alignment.center,
      child: const Icon(
        Icons.eco_outlined,
        size: 24,
        color: AppTheme.primaryColor,
      ),
    );
  }

  Future<void> _openCreateVoucher() async {
    final changed = await showVoucherFormSheet(
      context,
      voucherRepository: _voucherRepository,
    );
    if (changed == true && mounted) {
      _showSnackBar('Voucher baru berhasil ditambahkan.');
      await _loadDashboardData();
    }
  }

  Future<void> _openEditVoucher(VoucherModel voucher) async {
    final changed = await showVoucherFormSheet(
      context,
      voucherRepository: _voucherRepository,
      initialVoucher: voucher,
    );
    if (changed == true && mounted) {
      _showSnackBar('Voucher ${voucher.kodeVoucher} berhasil diperbarui.');
      await _loadDashboardData();
    }
  }

  Future<void> _confirmDeleteVoucher(VoucherModel voucher) async {
    if (_isDeletingVoucher) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Hapus Voucher?',
            style: GoogleFonts.poppins(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimaryColor,
            ),
          ),
          content: Text(
            'Voucher "${voucher.kodeVoucher}" akan dihapus permanen jika belum pernah digunakan, atau dinonaktifkan jika sudah tercatat pada pesanan.',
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
                backgroundColor: const Color(0xFFEF4444),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                'Hapus',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isDeletingVoucher = true);
    try {
      final hardDeleted =
          await _voucherRepository.smartDeleteVoucher(voucher.kodeVoucher);
      if (!mounted) return;
      _showSnackBar(
        hardDeleted
            ? 'Voucher ${voucher.kodeVoucher} berhasil dihapus.'
            : 'Voucher ${voucher.kodeVoucher} sudah pernah digunakan, status diubah menjadi nonaktif.',
      );
      await _loadDashboardData();
    } catch (e) {
      if (!mounted) return;
      _showSnackBar(
        AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal menghapus voucher.',
        ),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _isDeletingVoucher = false);
      }
    }
  }

  Widget _buildVouchersTab() {
    return RefreshIndicator(
      color: AppTheme.primaryColor,
      onRefresh: _loadDashboardData,
      child: _vouchers.isEmpty
          ? RefreshableStateContainer(
              child: EmptyStateView(
                icon: Icons.local_offer_outlined,
                title: 'Belum Ada Voucher',
                subtitle: 'Tambahkan voucher promo untuk pelanggan FreshMarket.',
                actionLabel: 'Tambah Voucher',
                onAction: _openCreateVoucher,
              ),
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              itemCount: _vouchers.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final voucher = _vouchers[index];
                final discountLabel = voucher.isPersen
                    ? 'Diskon ${voucher.diskon}%${(voucher.maksDiskon != null && voucher.maksDiskon! > 0) ? ' (maks. ${AppFormatters.formatRupiah(voucher.maksDiskon!)})' : ''}'
                    : 'Potongan ${AppFormatters.formatRupiah(voucher.diskon)}';
                final quotaLabel = voucher.kuota > 0
                    ? '${voucher.kuotaTerpakai} / ${voucher.kuota}'
                    : '${voucher.kuotaTerpakai} / Tanpa batas';
                final isAktif = voucher.statusVoucher == 'aktif';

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
                        children: [
                          Expanded(
                            child: Text(
                              voucher.kodeVoucher,
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primaryDarkColor,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isAktif
                                  ? const Color(0xFFECFDF5)
                                  : const Color(0xFFF3F4F6),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              voucher.statusVoucher.toUpperCase(),
                              style: GoogleFonts.poppins(
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                                color: isAktif
                                    ? AppTheme.primaryDarkColor
                                    : AppTheme.textSecondaryColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        discountLabel,
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimaryColor,
                        ),
                      ),
                      if (voucher.deskripsi != null &&
                          voucher.deskripsi!.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          voucher.deskripsi!,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: AppTheme.textSecondaryColor,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        children: [
                          Text(
                            'Kuota: $quotaLabel',
                            style: GoogleFonts.poppins(
                              fontSize: 11.5,
                              color: AppTheme.textSecondaryColor,
                            ),
                          ),
                          if (voucher.minBelanja > 0)
                            Text(
                              'Min. ${AppFormatters.formatRupiah(voucher.minBelanja)}',
                              style: GoogleFonts.poppins(
                                fontSize: 11.5,
                                color: AppTheme.textSecondaryColor,
                              ),
                            ),
                          Text(
                            'Exp: ${AppFormatters.formatDate(voucher.tglExp)}',
                            style: GoogleFonts.poppins(
                              fontSize: 11.5,
                              color: AppTheme.textLightColor,
                            ),
                          ),
                        ],
                      ),
                      const Divider(color: Color(0xFFF3F4F6), height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton.icon(
                            onPressed: _isDeletingVoucher
                                ? null
                                : () => _openEditVoucher(voucher),
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            label: Text(
                              'Edit',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: TextButton.styleFrom(
                              foregroundColor: AppTheme.primaryDarkColor,
                            ),
                          ),
                          const SizedBox(width: 4),
                          TextButton.icon(
                            onPressed: _isDeletingVoucher
                                ? null
                                : () => _confirmDeleteVoucher(voucher),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 16,
                            ),
                            label: Text(
                              'Hapus',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFFEF4444),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }

  Widget _buildStaffTab() {
    return RefreshIndicator(
      color: AppTheme.primaryColor,
      onRefresh: _loadDashboardData,
      child: _staffAccounts.isEmpty
          ? RefreshableStateContainer(
              child: EmptyStateView(
                icon: Icons.manage_accounts_outlined,
                title: 'Belum Ada Akun Staf',
                subtitle: 'Tambahkan akun admin atau kasir untuk mengelola toko.',
                actionLabel: 'Tambah Staf',
                onAction: _openCreateStaff,
              ),
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
              itemCount: _staffAccounts.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final staff = _staffAccounts[index];
                final isSelf = staff.idUser == _currentUserId;
                final isAdminRole = staff.normalizedRole == 'admin';
                final hasPhone =
                    staff.noHp != null && staff.noHp!.trim().isNotEmpty;

                return Container(
                  padding: const EdgeInsets.all(14),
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
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isSelf ? '${staff.nama} (Anda)' : staff.nama,
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.textPrimaryColor,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  staff.email,
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    color: AppTheme.textSecondaryColor,
                                  ),
                                ),
                                if (hasPhone) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    staff.noHp!.trim(),
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      color: AppTheme.textSecondaryColor,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                staff.normalizedRole.toUpperCase(),
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: isAdminRole
                                      ? AppTheme.primaryDarkColor
                                      : AppTheme.textPrimaryColor,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                staff.status.toUpperCase(),
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: staff.isActive
                                      ? AppTheme.primaryDarkColor
                                      : const Color(0xFFEF4444),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const Divider(color: Color(0xFFF3F4F6), height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton.icon(
                            onPressed: _isUpdatingStaff
                                ? null
                                : () => _openEditStaff(staff),
                            icon: const Icon(
                              Icons.edit_outlined,
                              size: 16,
                              color: AppTheme.primaryDarkColor,
                            ),
                            label: Text(
                              'Edit',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.primaryDarkColor,
                              ),
                            ),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                          const SizedBox(width: 6),
                          TextButton.icon(
                            onPressed: _isUpdatingStaff
                                ? null
                                : () => _openChangePasswordDialog(
                                      targetUserId: staff.idUser,
                                      displayName: staff.nama,
                                    ),
                            icon: const Icon(
                              Icons.lock_reset_rounded,
                              size: 16,
                              color: AppTheme.textPrimaryColor,
                            ),
                            label: Text(
                              'Ubah Sandi',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textPrimaryColor,
                              ),
                            ),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                          if (!isSelf) ...[
                            const SizedBox(width: 6),
                            TextButton.icon(
                              onPressed: _isUpdatingStaff
                                  ? null
                                  : () => _confirmAndToggleStaffStatus(staff),
                              icon: Icon(
                                staff.isActive
                                    ? Icons.person_off_outlined
                                    : Icons.person_outline_rounded,
                                size: 16,
                                color: staff.isActive
                                    ? const Color(0xFFEF4444)
                                    : AppTheme.primaryDarkColor,
                              ),
                              label: Text(
                                staff.isActive ? 'Nonaktifkan' : 'Aktifkan',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: staff.isActive
                                      ? const Color(0xFFEF4444)
                                      : AppTheme.primaryDarkColor,
                                ),
                              ),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  final String displayName;
  final Future<void> Function(String newPassword) onSubmit;

  const _ChangePasswordDialog({
    required this.displayName,
    required this.onSubmit,
  });

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  bool _obscure = true;
  bool _isSaving = false;
  String? _error;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      await widget.onSubmit(_passwordController.text);
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal memperbarui kata sandi.',
        );
        _isSaving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        'Ubah Kata Sandi',
        style: GoogleFonts.poppins(
          fontSize: 17,
          fontWeight: FontWeight.bold,
          color: AppTheme.textPrimaryColor,
        ),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Masukkan kata sandi baru untuk ${widget.displayName}.',
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: AppTheme.textSecondaryColor,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: const Color(0xFFB91C1C),
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextFormField(
              controller: _passwordController,
              enabled: !_isSaving,
              obscureText: _obscure,
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: AppTheme.textPrimaryColor,
              ),
              validator: (value) {
                if ((value ?? '').length < 6) {
                  return 'Kata sandi minimal 6 karakter';
                }
                return null;
              },
              decoration: InputDecoration(
                hintText: 'Minimal 6 karakter',
                hintStyle: GoogleFonts.poppins(
                  fontSize: 13,
                  color: AppTheme.textLightColor,
                ),
                filled: true,
                fillColor: AppTheme.backgroundColor,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 20,
                    color: AppTheme.textSecondaryColor,
                  ),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide:
                      const BorderSide(color: AppTheme.primaryColor, width: 1.5),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context, false),
          child: Text(
            'Batal',
            style: GoogleFonts.poppins(
              color: AppTheme.textSecondaryColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        ElevatedButton(
          onPressed: _isSaving ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF22C55E),
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: _isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(
                  'Simpan',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                ),
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String label;
  final String value;
  final String caption;

  const _MetricCard({
    required this.label,
    required this.value,
    required this.caption,
  });

  @override
  Widget build(BuildContext context) {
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
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppTheme.textSecondaryColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimaryColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            caption,
            style: GoogleFonts.poppins(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppTheme.primaryDarkColor,
            ),
          ),
        ],
      ),
    );
  }
}
