import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/staff_top_header.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../auth/data/services/auth_service.dart';
import '../../../catalog/data/models/produk_model.dart';
import '../../../catalog/data/repositories/produk_repository.dart';
import '../../../kasir/data/models/rekap_harian_model.dart';
import '../../../kasir/data/repositories/rekap_harian_repository.dart';
import '../../../main/presentation/pages/main_layout.dart';
import '../../../profile/data/models/user_model.dart';
import '../../../profile/data/repositories/user_repository.dart';
import '../../../promo/data/models/voucher_model.dart';
import '../../../promo/data/repositories/voucher_repository.dart';
import '../widgets/admin_income_chart.dart';
import '../widgets/admin_rekap_section.dart';
import '../widgets/produk_form_sheet.dart';
import '../widgets/staff_form_sheet.dart';
import '../widgets/voucher_form_sheet.dart';
import 'admin_review_page.dart';

enum _AdminProductFilter { all, available, lowStock, outOfStock }

class AdminLayout extends StatefulWidget {
  const AdminLayout({super.key});

  @override
  State<AdminLayout> createState() => _AdminLayoutState();
}

class _AdminLayoutState extends State<AdminLayout> with WidgetsBindingObserver {
  final AuthService _authService = AuthService();
  final ProdukRepository _produkRepository = ProdukRepository();
  final VoucherRepository _voucherRepository = VoucherRepository();
  final UserRepository _userRepository = UserRepository();
  final RekapHarianRepository _rekapRepository = RekapHarianRepository();
  final TextEditingController _productSearchController =
      TextEditingController();

  StreamSubscription<List<RekapHarianModel>>? _rekapSubscription;
  final ValueNotifier<int> _dataRevision = ValueNotifier<int>(0);

  int _currentIndex = 0;
  _AdminProductFilter _productFilter = _AdminProductFilter.all;
  String _productSearchQuery = '';
  bool _isLoading = true;
  bool _isLoadingRekap = true;
  bool _isSigningOut = false;
  bool _isDeletingProduct = false;
  bool _isDeletingVoucher = false;
  bool _isUpdatingStaff = false;
  String? _errorMessage;
  String? _rekapErrorMessage;

  UserModel? _adminProfile;
  List<ProdukModel> _products = const [];
  List<VoucherModel> _vouchers = const [];
  List<UserModel> _staffAccounts = const [];
  List<RekapHarianModel> _rekapList = const [];

  static const List<String> _tabTitles = [
    'Ringkasan Admin',
    'Rekap Harian',
    'Kelola Produk',
    'Lainnya',
  ];

  static const List<IconData> _tabIcons = [
    Icons.dashboard_rounded,
    Icons.receipt_long_rounded,
    Icons.inventory_2_rounded,
    Icons.grid_view_rounded,
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _subscribeRekapStream();
    _loadDashboardData();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _rekapSubscription?.cancel();
    _productSearchController.dispose();
    _dataRevision.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshRekapList();
    }
  }

  void _subscribeRekapStream() {
    _rekapSubscription?.cancel();
    _rekapSubscription = _rekapRepository.streamAllRekap().listen(
      (items) {
        if (!mounted) return;
        setState(() {
          _rekapList = items;
          _isLoadingRekap = false;
          _rekapErrorMessage = null;
        });
      },
      onError: (Object error) {
        if (!mounted) return;
        setState(() {
          _rekapErrorMessage = AppFormatters.mapErrorMessage(
            error,
            fallback: 'Gagal menyinkronkan rekap harian kasir.',
          );
          _isLoadingRekap = false;
        });
      },
    );
  }

  Future<void> _refreshRekapList() async {
    try {
      final items = await _rekapRepository.fetchAllRekap();
      if (!mounted) return;
      setState(() {
        _rekapList = items;
        _isLoadingRekap = false;
        _rekapErrorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _rekapErrorMessage = AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal memuat rekap harian kasir.',
        );
        _isLoadingRekap = false;
      });
    }
  }

  Future<void> _markRekapAsRead(RekapHarianModel rekap) async {
    final adminId = _currentUserId;
    if (adminId == null) {
      _showSnackBar('Sesi admin tidak ditemukan.', isError: true);
      return;
    }

    try {
      await _rekapRepository.markAsRead(
        idRekap: rekap.idRekap,
        adminUserId: adminId,
      );
      await _refreshRekapList();
      if (!mounted) return;
      _showSnackBar(
        'Rekap ${rekap.namaKasir} (${AppFormatters.formatDate(rekap.tanggal)}) ditandai sudah dibaca.',
      );
    } catch (e) {
      if (!mounted) return;
      _showSnackBar(
        AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal menandai rekap sudah dibaca.',
        ),
        isError: true,
      );
    }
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
      _dataRevision.value++;
      await _refreshRekapList();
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
    _dataRevision.value++;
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
        _dataRevision.value++;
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
    final unreadRekapCount = _rekapList.where((r) => !r.sudahDibaca).length;

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: StaffTopHeader(
        title: _tabTitles[_currentIndex],
        icon: _tabIcons[_currentIndex],
        roleLabel: 'Admin',
        userName: _adminName,
        userEmail: _adminEmail,
        isSigningOut: _isSigningOut,
        onSignOut: _handleSignOut,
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
                    _buildRekapTab(),
                    _buildProductsTab(),
                    _buildMoreTab(),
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
          onTap: (index) {
            setState(() => _currentIndex = index);
            if (index == 0 || index == 1) {
              _refreshRekapList();
            }
          },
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
          items: [
            const BottomNavigationBarItem(
              icon: Icon(Icons.dashboard_outlined),
              activeIcon: Icon(Icons.dashboard_rounded),
              label: 'Ringkasan',
            ),
            BottomNavigationBarItem(
              icon: _buildBadgedNavIcon(
                icon: Icons.receipt_long_outlined,
                count: unreadRekapCount,
              ),
              activeIcon: _buildBadgedNavIcon(
                icon: Icons.receipt_long_rounded,
                count: unreadRekapCount,
              ),
              label: 'Rekap',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.inventory_2_outlined),
              activeIcon: Icon(Icons.inventory_2_rounded),
              label: 'Produk',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.grid_view_outlined),
              activeIcon: Icon(Icons.grid_view_rounded),
              label: 'Lainnya',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBadgedNavIcon({
    required IconData icon,
    required int count,
  }) {
    if (count <= 0) {
      return Icon(icon);
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(icon),
        Positioned(
          right: -9,
          top: -5,
          child: Container(
            constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            decoration: BoxDecoration(
              color: const Color(0xFFEF4444),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white, width: 1.5),
            ),
            alignment: Alignment.center,
            child: Text(
              count > 99 ? '99+' : '$count',
              style: GoogleFonts.poppins(
                fontSize: 9,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                height: 1.1,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget? _buildFloatingActionButton() {
    if (_isLoading || _errorMessage != null || _currentIndex != 2) {
      return null;
    }

    return FloatingActionButton.extended(
      onPressed: _openCreateProduct,
      backgroundColor: const Color(0xFF22C55E),
      foregroundColor: Colors.white,
      elevation: 1,
      icon: const Icon(Icons.add_rounded),
      label: Text(
        'Tambah Produk',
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
    final criticalProducts = _products.where((p) => p.isCriticalStock).toList()
      ..sort((a, b) => a.stok.compareTo(b.stok));

    return RefreshIndicator(
      color: AppTheme.primaryColor,
      onRefresh: _loadDashboardData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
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
          if (criticalProducts.isNotEmpty) ...[
            const SizedBox(height: 16),
            _buildLowStockAlertCard(criticalProducts),
          ],
          const SizedBox(height: 16),
          AdminIncomeChart(
            rekapList: _rekapList,
            isLoading: _isLoadingRekap,
          ),
        ],
      ),
    );
  }

  Widget _buildLowStockAlertCard(List<ProdukModel> criticalProducts) {
    final previewItems = criticalProducts.take(4).toList();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                size: 18,
                color: Color(0xFFD97706),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Peringatan Stok Menipis',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: Text(
                  '${criticalProducts.length}',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFB45309),
                  ),
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: () {
                  setState(() {
                    _productFilter = _AdminProductFilter.lowStock;
                    _currentIndex = 2;
                  });
                },
                style: TextButton.styleFrom(
                  overlayColor: Colors.transparent,
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  'Lihat Semua',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.primaryDarkColor,
                  ),
                ),
              ),
            ],
          ),
          const Divider(color: Color(0xFFF3F4F6), height: 18),
          ...previewItems.asMap().entries.map((entry) {
            final idx = entry.key;
            final produk = entry.value;
            final isEmptyStock = produk.stok <= 0;
            return Column(
              children: [
                if (idx > 0)
                  const Divider(color: Color(0xFFF3F4F6), height: 12),
                InkWell(
                  onTap: () => _openEditProduct(produk),
                  hoverColor: Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                produk.nama,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textPrimaryColor,
                                ),
                              ),
                              Text(
                                'Stok: ${produk.stok} / min ${produk.stokMinimum}',
                                style: GoogleFonts.poppins(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: isEmptyStock
                                      ? const Color(0xFFDC2626)
                                      : const Color(0xFFB45309),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: AppTheme.textLightColor,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _buildRekapTab() {
    return RefreshIndicator(
      color: AppTheme.primaryColor,
      onRefresh: _refreshRekapList,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          AdminRekapSection(
            rekapList: _rekapList,
            isLoading: _isLoadingRekap,
            errorMessage: _rekapErrorMessage,
            onRetry: _refreshRekapList,
            onMarkAsRead: _markRekapAsRead,
          ),
        ],
      ),
    );
  }

  Widget _buildMoreTab() {
    return RefreshIndicator(
      color: AppTheme.primaryColor,
      onRefresh: _loadDashboardData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Manajemen Toko',
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSecondaryColor,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Column(
              children: [
                _HubMenuTile(
                  icon: Icons.local_offer_outlined,
                  title: 'Kelola Voucher',
                  subtitle: 'Atur promo, diskon, dan kuota voucher',
                  badgeText: '${_vouchers.length} voucher',
                  onTap: _openVouchersPage,
                ),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: Color(0xFFF3F4F6),
                ),
                _HubMenuTile(
                  icon: Icons.manage_accounts_outlined,
                  title: 'Kelola Akun Staf',
                  subtitle: 'Tambah, edit, dan atur status admin atau kasir',
                  badgeText: '${_staffAccounts.length} staf',
                  onTap: _openStaffPage,
                ),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: Color(0xFFF3F4F6),
                ),
                _HubMenuTile(
                  icon: Icons.rate_review_outlined,
                  title: 'Kelola Ulasan',
                  subtitle: 'Pantau dan balas ulasan pelanggan',
                  onTap: _openReviewsPage,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Akun Administrator',
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSecondaryColor,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color:
                              AppTheme.primaryLightColor.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.admin_panel_settings_outlined,
                          size: 20,
                          color: AppTheme.primaryDarkColor,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _adminName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimaryColor,
                              ),
                            ),
                            Text(
                              _adminEmail,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                color: AppTheme.textSecondaryColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: Color(0xFFF3F4F6),
                ),
                _HubMenuTile(
                  icon: Icons.lock_reset_rounded,
                  title: 'Ubah Kata Sandi',
                  subtitle: 'Perbarui kata sandi akun admin Anda',
                  onTap: () {
                    final userId = _currentUserId;
                    if (userId == null) {
                      _showSnackBar(
                        'Sesi admin tidak ditemukan.',
                        isError: true,
                      );
                      return;
                    }
                    _openChangePasswordDialog(
                      targetUserId: userId,
                      displayName: _adminName,
                    );
                  },
                ),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: Color(0xFFF3F4F6),
                ),
                _HubMenuTile(
                  icon: Icons.logout_rounded,
                  iconColor: const Color(0xFFEF4444),
                  iconBgColor: const Color(0xFFFEF2F2),
                  title: 'Keluar',
                  titleColor: const Color(0xFFEF4444),
                  subtitle: 'Akhiri sesi admin saat ini',
                  trailing: _isSigningOut
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFFEF4444),
                          ),
                        )
                      : null,
                  onTap: _isSigningOut ? null : _handleSignOut,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openVouchersPage() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _AdminSubPageScaffold(
          title: 'Kelola Voucher',
          revision: _dataRevision,
          bodyBuilder: (_) => _buildVouchersTab(),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: _openCreateVoucher,
            backgroundColor: const Color(0xFF22C55E),
            foregroundColor: Colors.white,
            elevation: 1,
            icon: const Icon(Icons.add_rounded),
            label: Text(
              'Tambah Voucher',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openStaffPage() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _AdminSubPageScaffold(
          title: 'Kelola Akun Staf',
          revision: _dataRevision,
          bodyBuilder: (_) => _buildStaffTab(),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: _openCreateStaff,
            backgroundColor: const Color(0xFF22C55E),
            foregroundColor: Colors.white,
            elevation: 1,
            icon: const Icon(Icons.add_rounded),
            label: Text(
              'Tambah Staf',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openReviewsPage() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: AppTheme.backgroundColor,
          appBar: _buildSubPageAppBar('Kelola Ulasan'),
          body: const AdminReviewPage(),
        ),
      ),
    );
  }

  void _resetProductFilters() {
    _productSearchController.clear();
    setState(() {
      _productSearchQuery = '';
      _productFilter = _AdminProductFilter.all;
    });
  }

  bool _matchesProductFilter(ProdukModel produk, _AdminProductFilter filter) {
    final status = produk.status.trim().toLowerCase();
    switch (filter) {
      case _AdminProductFilter.all:
        return true;
      case _AdminProductFilter.available:
        return status == 'tersedia' && produk.stok > 0;
      case _AdminProductFilter.lowStock:
        return produk.isCriticalStock;
      case _AdminProductFilter.outOfStock:
        return produk.stok <= 0 || status == 'habis';
    }
  }

  Widget _buildProductsTab() {
    if (_products.isEmpty) {
      return RefreshIndicator(
        color: AppTheme.primaryColor,
        onRefresh: _loadDashboardData,
        child: RefreshableStateContainer(
          child: EmptyStateView(
            icon: Icons.inventory_2_outlined,
            title: 'Belum Ada Produk',
            subtitle:
                'Tambahkan produk pertama untuk ditampilkan di katalog.',
            actionLabel: 'Tambah Produk',
            onAction: _openCreateProduct,
          ),
        ),
      );
    }

    final query = _productSearchQuery.trim().toLowerCase();
    final searchMatched = query.isEmpty
        ? _products
        : _products.where((p) {
            final nameMatch = p.nama.toLowerCase().contains(query);
            final categoryMatch = p.kategori.toLowerCase().contains(query);
            final skuMatch = (p.sku ?? '').toLowerCase().contains(query);
            return nameMatch || categoryMatch || skuMatch;
          }).toList();

    final countAll = searchMatched.length;
    final countAvailable = searchMatched
        .where((p) => _matchesProductFilter(p, _AdminProductFilter.available))
        .length;
    final countLowStock = searchMatched
        .where((p) => _matchesProductFilter(p, _AdminProductFilter.lowStock))
        .length;
    final countOutOfStock = searchMatched
        .where((p) => _matchesProductFilter(p, _AdminProductFilter.outOfStock))
        .length;

    final filteredProducts = _productFilter == _AdminProductFilter.all
        ? searchMatched
        : searchMatched
            .where((p) => _matchesProductFilter(p, _productFilter))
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
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _productSearchController,
                maxLines: 1,
                onChanged: (value) {
                  setState(() => _productSearchQuery = value);
                },
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: AppTheme.textPrimaryColor,
                ),
                decoration: InputDecoration(
                  hintText: 'Cari nama, kategori, atau SKU...',
                  hintStyle: GoogleFonts.poppins(
                    fontSize: 13,
                    color: AppTheme.textLightColor,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: AppTheme.textLightColor,
                    size: 20,
                  ),
                  suffixIcon: _productSearchQuery.isNotEmpty
                      ? IconButton(
                          onPressed: () {
                            _productSearchController.clear();
                            setState(() => _productSearchQuery = '');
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
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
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
                    borderSide: const BorderSide(
                      color: AppTheme.primaryColor,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _AdminFilterChipButton(
                      label: 'Semua ($countAll)',
                      selected: _productFilter == _AdminProductFilter.all,
                      onTap: () => setState(
                          () => _productFilter = _AdminProductFilter.all),
                    ),
                    const SizedBox(width: 8),
                    _AdminFilterChipButton(
                      label: 'Tersedia ($countAvailable)',
                      selected:
                          _productFilter == _AdminProductFilter.available,
                      onTap: () => setState(
                          () => _productFilter = _AdminProductFilter.available),
                    ),
                    const SizedBox(width: 8),
                    _AdminFilterChipButton(
                      label: 'Stok Menipis ($countLowStock)',
                      selected:
                          _productFilter == _AdminProductFilter.lowStock,
                      onTap: () => setState(
                          () => _productFilter = _AdminProductFilter.lowStock),
                    ),
                    const SizedBox(width: 8),
                    _AdminFilterChipButton(
                      label: 'Habis ($countOutOfStock)',
                      selected:
                          _productFilter == _AdminProductFilter.outOfStock,
                      onTap: () => setState(() =>
                          _productFilter = _AdminProductFilter.outOfStock),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: AppTheme.primaryColor,
            onRefresh: _loadDashboardData,
            child: filteredProducts.isEmpty
                ? RefreshableStateContainer(
                    child: EmptyStateView(
                      icon: Icons.search_off_rounded,
                      title: 'Produk Tidak Ditemukan',
                      subtitle:
                          'Tidak ada produk yang sesuai dengan pencarian atau filter yang dipilih.',
                      actionLabel: 'Reset Filter',
                      onAction: _resetProductFilters,
                    ),
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                    itemCount: filteredProducts.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final produk = filteredProducts[index];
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
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              produk.nama,
                                              style: GoogleFonts.poppins(
                                                fontSize: 14,
                                                fontWeight: FontWeight.bold,
                                                color:
                                                    AppTheme.textPrimaryColor,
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
                                        AppFormatters.formatRupiah(
                                            produk.harga),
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
                                    overlayColor: Colors.transparent,
                                    padding: EdgeInsets.zero,
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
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
                                    overlayColor: Colors.transparent,
                                    padding: EdgeInsets.zero,
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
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
    _dataRevision.value++;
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
        _dataRevision.value++;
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
                              overlayColor: Colors.transparent,
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                          const SizedBox(width: 12),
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
                              overlayColor: Colors.transparent,
                              padding: EdgeInsets.zero,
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
                              overlayColor: Colors.transparent,
                              padding: EdgeInsets.zero,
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
                              overlayColor: Colors.transparent,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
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
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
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

PreferredSizeWidget _buildSubPageAppBar(String title) {
  return AppBar(
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.transparent,
    elevation: 0,
    scrolledUnderElevation: 0,
    centerTitle: false,
    title: Text(
      title,
      style: GoogleFonts.poppins(
        fontSize: 16.5,
        fontWeight: FontWeight.w700,
        color: AppTheme.textPrimaryColor,
      ),
    ),
    bottom: const PreferredSize(
      preferredSize: Size.fromHeight(1),
      child: Divider(height: 1, thickness: 1, color: Color(0xFFE5E7EB)),
    ),
  );
}

class _AdminSubPageScaffold extends StatelessWidget {
  final String title;
  final Listenable revision;
  final WidgetBuilder bodyBuilder;
  final Widget? floatingActionButton;

  const _AdminSubPageScaffold({
    required this.title,
    required this.revision,
    required this.bodyBuilder,
    this.floatingActionButton,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: _buildSubPageAppBar(title),
      body: ListenableBuilder(
        listenable: revision,
        builder: (context, _) => bodyBuilder(context),
      ),
      floatingActionButton: floatingActionButton,
    );
  }
}

class _HubMenuTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color? iconBgColor;
  final String title;
  final Color titleColor;
  final String subtitle;
  final String? badgeText;
  final Widget? trailing;
  final VoidCallback? onTap;

  const _HubMenuTile({
    required this.icon,
    this.iconColor = AppTheme.primaryDarkColor,
    this.iconBgColor,
    required this.title,
    this.titleColor = AppTheme.textPrimaryColor,
    required this.subtitle,
    this.badgeText,
    this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: iconBgColor ??
                    AppTheme.primaryLightColor.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 20, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: titleColor,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: AppTheme.textSecondaryColor,
                    ),
                  ),
                ],
              ),
            ),
            if (badgeText != null) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  badgeText!,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.primaryDarkColor,
                  ),
                ),
              ),
            ],
            const SizedBox(width: 6),
            trailing ??
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: AppTheme.textLightColor,
                ),
          ],
        ),
      ),
    );
  }
}

class _AdminFilterChipButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _AdminFilterChipButton({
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
