import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/staff_top_header.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../auth/data/services/auth_service.dart';
import '../../../main/presentation/pages/main_layout.dart';
import '../../../orders/data/models/detail_pesanan_model.dart';
import '../../../orders/data/models/pesanan_model.dart';
import '../../../orders/data/repositories/pesanan_repository.dart';
import '../../../profile/data/models/user_model.dart';
import '../../data/models/rekap_harian_model.dart';
import '../../data/repositories/rekap_harian_repository.dart';
import '../../data/services/rekap_calculator.dart';
import '../widgets/kasir_rekap_tab.dart';

class KasirLayout extends StatefulWidget {
  const KasirLayout({super.key});

  @override
  State<KasirLayout> createState() => _KasirLayoutState();
}

class _KasirLayoutState extends State<KasirLayout> with WidgetsBindingObserver {
  final AuthService _authService = AuthService();
  final PesananRepository _pesananRepository = PesananRepository();
  final RekapHarianRepository _rekapRepository = RekapHarianRepository();
  final TextEditingController _rekapNoteController = TextEditingController();
  final TextEditingController _trackingSearchController = TextEditingController();

  RealtimeChannel? _pesananChannel;

  int _currentIndex = 0;
  bool _isLoading = true;
  bool _isSilentRefreshing = false;
  bool _isUpdatingOrder = false;
  bool _isSigningOut = false;
  bool _isLoadingRekap = false;
  bool _isSubmittingRekap = false;
  String? _errorMessage;
  String? _rekapError;

  UserModel? _kasirProfile;
  List<PesananModel> _orders = const [];
  DateTime _selectedRekapDate =
      RekapCalculator.normalizeLocalDate(DateTime.now());
  RekapHarianModel? _submittedRekap;

  DateTime? _trackingSelectedDate =
      RekapCalculator.normalizeLocalDate(DateTime.now());
  String _trackingStatusFilter = 'semua';

  static const List<String> _tabTitles = [
    'Pesanan Masuk',
    'Tracking Pesanan',
    'Rekap Harian',
  ];

  static const List<IconData> _tabIcons = [
    Icons.receipt_long_rounded,
    Icons.local_shipping_rounded,
    Icons.summarize_rounded,
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _subscribePesananRealtime();
    _loadKasirData();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_pesananChannel != null) {
      SupabaseService.client.removeChannel(_pesananChannel!);
      _pesananChannel = null;
    }
    _rekapNoteController.dispose();
    _trackingSearchController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadKasirData(silent: true);
    }
  }

  void _subscribePesananRealtime() {
    _pesananChannel = SupabaseService.client
        .channel('kasir-pesanan-realtime')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'pesanan',
          callback: (_) {
            if (mounted) {
              _loadKasirData(silent: true);
            }
          },
        )
        .subscribe();
  }

  Future<void> _loadKasirData({bool silent = false}) async {
    if (silent) {
      if (_isLoading || _isSilentRefreshing) return;
      _isSilentRefreshing = true;
      try {
        final orders = await _pesananRepository.fetchAllOrders();
        if (!mounted) return;
        setState(() {
          _orders = orders;
        });
      } catch (_) {
        // Keep existing data intact on silent refresh failure.
      } finally {
        _isSilentRefreshing = false;
      }
      return;
    }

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
      await _loadSubmittedRekapForSelectedDate();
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

  Future<void> _loadSubmittedRekapForSelectedDate({bool syncNote = true}) async {
    final userId = _currentUserId;
    if (userId == null) return;

    setState(() {
      _isLoadingRekap = true;
      _rekapError = null;
    });

    try {
      final rekap = await _rekapRepository.fetchRekapForKasirDate(
        idKasir: userId,
        tanggal: _selectedRekapDate,
      );
      if (!mounted) return;
      setState(() {
        _submittedRekap = rekap;
        _isLoadingRekap = false;
        if (syncNote) {
          _rekapNoteController.text = rekap?.catatan ?? '';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _rekapError = AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal memuat status rekap harian.',
        );
        _isLoadingRekap = false;
      });
    }
  }

  Future<void> _pickRekapDate() async {
    final now = DateTime.now();
    final today = RekapCalculator.normalizeLocalDate(now);
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedRekapDate.isAfter(today) ? today : _selectedRekapDate,
      firstDate: DateTime(today.year - 1, 1, 1),
      lastDate: today,
    );
    if (picked == null || !mounted) return;

    final normalized = RekapCalculator.normalizeLocalDate(picked);
    if (normalized == _selectedRekapDate) return;

    setState(() {
      _selectedRekapDate = normalized;
    });
    await _loadSubmittedRekapForSelectedDate(syncNote: true);
  }

  Future<void> _confirmAndSubmitRekap() async {
    if (_isSubmittingRekap || _isLoadingRekap) return;
    final userId = _currentUserId;
    if (userId == null) {
      _showSnackBar('Sesi kasir tidak ditemukan.', isError: true);
      return;
    }

    final summary = RekapCalculator.calculate(
      orders: _orders,
      tanggal: _selectedRekapDate,
    );
    final isUpdate = _submittedRekap != null;
    final formattedDate = AppFormatters.formatDate(_selectedRekapDate);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            isUpdate ? 'Perbarui Rekap Harian?' : 'Kirim Rekap ke Admin?',
            style: GoogleFonts.poppins(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimaryColor,
            ),
          ),
          content: Text(
            isUpdate
                ? 'Rekap tanggal $formattedDate (${AppFormatters.formatRupiah(summary.totalOmzet)}) akan diperbarui dan ditandai belum dibaca oleh Admin.'
                : 'Rekap tanggal $formattedDate dengan total omzet ${AppFormatters.formatRupiah(summary.totalOmzet)} akan dikirim ke Admin.',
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
                backgroundColor: const Color(0xFF22C55E),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                isUpdate ? 'Perbarui' : 'Kirim',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _isSubmittingRekap = true;
      _rekapError = null;
    });

    try {
      final saved = await _rekapRepository.submitDailyRecap(
        idKasir: userId,
        namaKasir: _kasirName,
        summary: summary,
        catatan: _rekapNoteController.text,
      );
      if (!mounted) return;
      setState(() {
        _submittedRekap = saved;
        _isSubmittingRekap = false;
      });
      _showSnackBar(
        isUpdate
            ? 'Rekap tanggal $formattedDate berhasil diperbarui.'
            : 'Rekap tanggal $formattedDate berhasil dikirim ke Admin.',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmittingRekap = false);
      _showSnackBar(
        AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal mengirim rekap harian.',
        ),
        isError: true,
      );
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
    final incomingCount = _orders
        .where(
          (o) =>
              o.statusPesanan.trim().toLowerCase() == 'pending' &&
              o.statusPembayaran.trim().toLowerCase() == 'lunas',
        )
        .length;

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: StaffTopHeader(
        title: _tabTitles[_currentIndex],
        icon: _tabIcons[_currentIndex],
        roleLabel: 'Kasir',
        userName: _kasirName,
        userEmail: _kasirEmail,
        isSigningOut: _isSigningOut,
        onSignOut: _handleSignOut,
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
                    KasirRekapTab(
                      selectedDate: _selectedRekapDate,
                      summary: RekapCalculator.calculate(
                        orders: _orders,
                        tanggal: _selectedRekapDate,
                      ),
                      submittedRekap: _submittedRekap,
                      isLoadingRekap: _isLoadingRekap,
                      isSubmitting: _isSubmittingRekap,
                      rekapError: _rekapError,
                      noteController: _rekapNoteController,
                      onRefresh: _loadKasirData,
                      onPickDate: _pickRekapDate,
                      onSubmit: _confirmAndSubmitRekap,
                    ),
                  ],
                ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE5E7EB), width: 0.5)),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) {
            setState(() => _currentIndex = index);
            if (index == 0) {
              _loadKasirData(silent: true);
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
            BottomNavigationBarItem(
              icon: _buildIncomingNavIcon(
                icon: Icons.receipt_long_outlined,
                count: incomingCount,
              ),
              activeIcon: _buildIncomingNavIcon(
                icon: Icons.receipt_long_rounded,
                count: incomingCount,
              ),
              label: 'Pesanan Masuk',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.local_shipping_outlined),
              activeIcon: Icon(Icons.local_shipping_rounded),
              label: 'Tracking',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.summarize_outlined),
              activeIcon: Icon(Icons.summarize_rounded),
              label: 'Rekap',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIncomingNavIcon({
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

  void _resetTrackingFilters() {
    setState(() {
      _trackingSelectedDate =
          RekapCalculator.normalizeLocalDate(DateTime.now());
      _trackingSearchController.clear();
      _trackingStatusFilter = 'semua';
    });
  }

  Future<void> _pickTrackingDate() async {
    final now = DateTime.now();
    final today = RekapCalculator.normalizeLocalDate(now);
    final initial = _trackingSelectedDate ?? today;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(today.year - 2),
      lastDate: DateTime(today.year + 1),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppTheme.primaryColor,
              onPrimary: Colors.white,
              onSurface: AppTheme.textPrimaryColor,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked == null || !mounted) return;
    setState(() {
      _trackingSelectedDate = RekapCalculator.normalizeLocalDate(picked);
    });
  }

  Widget _buildTrackingTab() {
    const trackingStatuses = {'diproses', 'dikirim', 'selesai'};
    final trackingOrders = _orders
        .where(
          (o) =>
              trackingStatuses.contains(o.statusPesanan.trim().toLowerCase()),
        )
        .toList();

    final query = _trackingSearchController.text.trim().toLowerCase();
    final today = RekapCalculator.normalizeLocalDate(DateTime.now());
    final isToday = _trackingSelectedDate != null &&
        RekapCalculator.isSameLocalDate(_trackingSelectedDate!, today);

    final baseFilteredOrders = trackingOrders.where((order) {
      if (_trackingSelectedDate != null &&
          !RekapCalculator.isSameLocalDate(
              order.tglPesanan, _trackingSelectedDate!)) {
        return false;
      }
      if (query.isNotEmpty) {
        final invoice = (order.noInvoice ?? '').toLowerCase();
        final id = order.idPesanan.toString();
        final name = (order.namaPenerima ?? '').toLowerCase();
        final matchInvoice = invoice.contains(query);
        final matchName = name.contains(query);
        final matchId =
            id.contains(query.replaceAll('#', '')) || '#$id'.contains(query);
        if (!matchInvoice && !matchName && !matchId) {
          return false;
        }
      }
      return true;
    }).toList();

    final countSemua = baseFilteredOrders.length;
    final countDiproses = baseFilteredOrders
        .where((o) => o.statusPesanan.trim().toLowerCase() == 'diproses')
        .length;
    final countDikirim = baseFilteredOrders
        .where((o) => o.statusPesanan.trim().toLowerCase() == 'dikirim')
        .length;
    final countSelesai = baseFilteredOrders
        .where((o) => o.statusPesanan.trim().toLowerCase() == 'selesai')
        .length;

    final displayedOrders = _trackingStatusFilter == 'semua'
        ? baseFilteredOrders
        : baseFilteredOrders
            .where(
              (o) =>
                  o.statusPesanan.trim().toLowerCase() ==
                  _trackingStatusFilter,
            )
            .toList();

    return Column(
      children: [
        _buildTrackingFilterHeader(
          today: today,
          isToday: isToday,
          countSemua: countSemua,
          countDiproses: countDiproses,
          countDikirim: countDikirim,
          countSelesai: countSelesai,
        ),
        Expanded(
          child: RefreshIndicator(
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
                : displayedOrders.isEmpty
                    ? RefreshableStateContainer(
                        child: EmptyStateView(
                          icon: Icons.search_off_rounded,
                          title: 'Pesanan Tidak Ditemukan',
                          subtitle:
                              'Tidak ada pesanan yang sesuai dengan filter atau kata kunci pencarian.',
                          actionLabel: 'Reset Filter',
                          onAction: _resetTrackingFilters,
                        ),
                      )
                    : ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(16),
                        itemCount: displayedOrders.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          return _buildCompactOrderCard(displayedOrders[index]);
                        },
                      ),
          ),
        ),
      ],
    );
  }

  Widget _buildTrackingFilterHeader({
    required DateTime today,
    required bool isToday,
    required int countSemua,
    required int countDiproses,
    required int countDikirim,
    required int countSelesai,
  }) {
    String dateButtonLabel;
    if (_trackingSelectedDate == null) {
      dateButtonLabel = 'Semua Tanggal';
    } else if (isToday) {
      dateButtonLabel = 'Hari Ini • ${AppFormatters.formatDate(today)}';
    } else {
      dateButtonLabel = AppFormatters.formatDate(_trackingSelectedDate!);
    }

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Color(0xFFE5E7EB), width: 1),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: _pickTrackingDate,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: AppTheme.backgroundColor,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_outlined,
                          size: 15,
                          color: AppTheme.textSecondaryColor,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            dateButtonLabel,
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimaryColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 18,
                          color: AppTheme.textSecondaryColor,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () {
                  setState(() {
                    if (isToday) {
                      _trackingSelectedDate = null;
                    } else {
                      _trackingSelectedDate = today;
                    }
                  });
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isToday
                        ? AppTheme.backgroundColor
                        : AppTheme.primaryLightColor.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isToday
                          ? const Color(0xFFE5E7EB)
                          : AppTheme.primaryColor,
                    ),
                  ),
                  child: Text(
                    isToday ? 'Semua' : 'Hari Ini',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isToday
                          ? AppTheme.textSecondaryColor
                          : AppTheme.primaryDarkColor,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            height: 38,
            decoration: BoxDecoration(
              color: AppTheme.backgroundColor,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: TextField(
              controller: _trackingSearchController,
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: AppTheme.textPrimaryColor,
              ),
              decoration: InputDecoration(
                hintText: 'Cari invoice atau nama pembeli...',
                hintStyle: GoogleFonts.poppins(
                  fontSize: 12,
                  color: AppTheme.textLightColor,
                ),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  size: 18,
                  color: AppTheme.textLightColor,
                ),
                suffixIcon: _trackingSearchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 16),
                        color: AppTheme.textLightColor,
                        onPressed: () {
                          _trackingSearchController.clear();
                          setState(() {});
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 9),
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _FilterChipButton(
                  label: 'Semua ($countSemua)',
                  selected: _trackingStatusFilter == 'semua',
                  onTap: () => setState(() => _trackingStatusFilter = 'semua'),
                ),
                const SizedBox(width: 8),
                _FilterChipButton(
                  label: 'Diproses ($countDiproses)',
                  selected: _trackingStatusFilter == 'diproses',
                  onTap: () =>
                      setState(() => _trackingStatusFilter = 'diproses'),
                ),
                const SizedBox(width: 8),
                _FilterChipButton(
                  label: 'Dikirim ($countDikirim)',
                  selected: _trackingStatusFilter == 'dikirim',
                  onTap: () =>
                      setState(() => _trackingStatusFilter = 'dikirim'),
                ),
                const SizedBox(width: 8),
                _FilterChipButton(
                  label: 'Selesai ($countSelesai)',
                  selected: _trackingStatusFilter == 'selesai',
                  onTap: () =>
                      setState(() => _trackingStatusFilter = 'selesai'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactOrderCard(PesananModel order) {
    final invoice = order.noInvoice?.trim();
    final invoiceDisplay = (invoice != null && invoice.isNotEmpty)
        ? '$invoice (#${order.idPesanan})'
        : 'Pesanan #${order.idPesanan}';

    final recipientName = order.namaPenerima?.trim();
    final buyerName = (recipientName != null && recipientName.isNotEmpty)
        ? recipientName
        : 'Pelanggan';

    final isDiproses = order.statusPesanan.trim().toLowerCase() == 'diproses';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: InkWell(
        onTap: () => _showTrackingOrderDetailSheet(order),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      invoiceDisplay,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimaryColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildTrackingStatusBadge(order.statusPesanan),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      buyerName,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimaryColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _formatOrderTime(order.tglPesanan),
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: AppTheme.textLightColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                _formatItemSummary(order.detailPesanan),
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: AppTheme.textSecondaryColor,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    AppFormatters.formatRupiah(order.totalHarga),
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                  if (isDiproses)
                    SizedBox(
                      height: 30,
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
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: Text(
                          'Kirim',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTrackingStatusBadge(String status) {
    final clean = status.trim().toLowerCase();
    Color bg;
    Color text;
    Color border;
    String label;

    switch (clean) {
      case 'diproses':
        bg = const Color(0xFFFEF3C7);
        border = const Color(0xFFFDE68A);
        text = const Color(0xFFB45309);
        label = 'Diproses';
        break;
      case 'dikirim':
        bg = const Color(0xFFEEF2FF);
        border = const Color(0xFFC7D2FE);
        text = const Color(0xFF4338CA);
        label = 'Dikirim';
        break;
      case 'selesai':
        bg = const Color(0xFFECFDF5);
        border = const Color(0xFFA7F3D0);
        text = const Color(0xFF047857);
        label = 'Selesai';
        break;
      default:
        bg = const Color(0xFFF3F4F6);
        border = const Color(0xFFE5E7EB);
        text = AppTheme.textSecondaryColor;
        label = _statusLabel(status);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border, width: 0.8),
      ),
      child: Text(
        label,
        style: GoogleFonts.poppins(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: text,
        ),
      ),
    );
  }

  String _formatOrderTime(DateTime tglPesanan) {
    final local = tglPesanan.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    if (_trackingSelectedDate != null) {
      return '$hour:$minute';
    }
    return '${AppFormatters.formatDate(local)}, $hour:$minute';
  }

  String _formatItemSummary(List<DetailPesananModel> items) {
    if (items.isEmpty) return '0 item';
    final first = items.first;
    final firstName =
        (first.produk?.nama != null && first.produk!.nama.trim().isNotEmpty)
            ? first.produk!.nama.trim()
            : (first.idProduk != null ? 'Produk #${first.idProduk}' : 'Item');
    if (items.length == 1) {
      return '$firstName • ${first.jumlah}x';
    }
    final remaining = items.length - 1;
    return '$firstName (+$remaining item lainnya)';
  }

  void _showTrackingOrderDetailSheet(PesananModel order) {
    FocusScope.of(context).unfocus();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final invoice = order.noInvoice?.trim();
        final invoiceTitle = (invoice != null && invoice.isNotEmpty)
            ? '$invoice (#${order.idPesanan})'
            : 'Pesanan #${order.idPesanan}';
        final recipientName = order.namaPenerima?.trim();
        final recipientPhone = order.noHpPenerima?.trim();
        final paymentMethod = order.metodePembayaran?.trim();

        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetContext).size.height * 0.88,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(top: 12, bottom: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE5E7EB),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Detail Pesanan',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimaryColor,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 20),
                        onPressed: () => Navigator.pop(sheetContext),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        splashRadius: 20,
                        color: AppTheme.textSecondaryColor,
                      ),
                    ],
                  ),
                ),
                const Divider(color: Color(0xFFE5E7EB), height: 1),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.backgroundColor,
                          borderRadius: BorderRadius.circular(12),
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
                                    invoiceTitle,
                                    style: GoogleFonts.poppins(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.textPrimaryColor,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _buildTrackingStatusBadge(order.statusPesanan),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              AppFormatters.formatDateTime(order.tglPesanan),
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
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Informasi Pembeli & Pengiriman',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimaryColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE5E7EB)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildDetailRow(
                              label: 'Pembeli',
                              value: (recipientName != null &&
                                      recipientName.isNotEmpty)
                                  ? recipientName
                                  : 'Pelanggan',
                            ),
                            const SizedBox(height: 8),
                            _buildDetailRow(
                              label: 'Nomor HP',
                              value: (recipientPhone != null &&
                                      recipientPhone.isNotEmpty)
                                  ? recipientPhone
                                  : '-',
                            ),
                            const SizedBox(height: 8),
                            _buildDetailRow(
                              label: 'Alamat',
                              value: order.alamatPenerima.isNotEmpty
                                  ? order.alamatPenerima
                                  : '-',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Rincian Produk (${order.detailPesanan.length} item)',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimaryColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE5E7EB)),
                        ),
                        child: Column(
                          children: [
                            if (order.detailPesanan.isEmpty)
                              Text(
                                'Tidak ada rincian produk.',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  color: AppTheme.textSecondaryColor,
                                ),
                              )
                            else
                              ...order.detailPesanan.asMap().entries.map((entry) {
                                final idx = entry.key;
                                final item = entry.value;
                                final productName =
                                    item.produk?.nama.trim().isNotEmpty == true
                                        ? item.produk!.nama
                                        : 'Produk #${item.idProduk ?? '-'}';
                                return Column(
                                  children: [
                                    if (idx > 0)
                                      const Divider(
                                          color: Color(0xFFF3F4F6), height: 16),
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                productName,
                                                style: GoogleFonts.poppins(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color:
                                                      AppTheme.textPrimaryColor,
                                                ),
                                              ),
                                              Text(
                                                '${item.jumlah} x ${AppFormatters.formatRupiah(item.harga)}',
                                                style: GoogleFonts.poppins(
                                                  fontSize: 11,
                                                  color: AppTheme
                                                      .textSecondaryColor,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          AppFormatters.formatRupiah(
                                              item.subtotal),
                                          style: GoogleFonts.poppins(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: AppTheme.textPrimaryColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                );
                              }),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.backgroundColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE5E7EB)),
                        ),
                        child: Column(
                          children: [
                            if (order.ongkir > 0) ...[
                              _buildSummaryRow(
                                label: 'Ongkos Kirim',
                                value: AppFormatters.formatRupiah(order.ongkir),
                              ),
                              const SizedBox(height: 6),
                            ],
                            if (order.potonganDiskon > 0) ...[
                              _buildSummaryRow(
                                label: order.kodeVoucher != null &&
                                        order.kodeVoucher!.isNotEmpty
                                    ? 'Diskon Voucher (${order.kodeVoucher})'
                                    : 'Diskon Voucher',
                                value:
                                    '-${AppFormatters.formatRupiah(order.potonganDiskon)}',
                                valueColor: const Color(0xFF047857),
                              ),
                              const SizedBox(height: 6),
                            ],
                            const Divider(
                                color: Color(0xFFE5E7EB), height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Total Pembayaran',
                                  style: GoogleFonts.poppins(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.textPrimaryColor,
                                  ),
                                ),
                                Text(
                                  AppFormatters.formatRupiah(order.totalHarga),
                                  style: GoogleFonts.poppins(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.primaryColor,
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
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(
                      top: BorderSide(color: Color(0xFFE5E7EB), width: 1),
                    ),
                  ),
                  child: _buildSheetFooter(order, sheetContext),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSheetFooter(PesananModel order, BuildContext sheetContext) {
    final status = order.statusPesanan.trim().toLowerCase();
    if (status == 'diproses') {
      return SizedBox(
        width: double.infinity,
        height: 46,
        child: ElevatedButton(
          onPressed: _isUpdatingOrder
              ? null
              : () {
                  Navigator.pop(sheetContext);
                  _confirmAndUpdateOrderStatus(
                    order: order,
                    nextStatus: 'dikirim',
                    dialogTitle: 'Kirim Pesanan?',
                    dialogMessage:
                        'Status pesanan #${order.idPesanan} akan diubah menjadi Dikirim.',
                    confirmLabel: 'Kirim',
                  );
                },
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
      );
    } else if (status == 'dikirim') {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppTheme.backgroundColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.local_shipping_outlined,
              size: 18,
              color: AppTheme.textSecondaryColor,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Menunggu konfirmasi penerimaan dari pelanggan',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textSecondaryColor,
                ),
              ),
            ),
          ],
        ),
      );
    } else {
      final completedText = order.waktuSelesai != null
          ? 'Selesai pada ${AppFormatters.formatDateTime(order.waktuSelesai!)}'
          : 'Pesanan telah selesai';
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFECFDF5),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFA7F3D0)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.check_circle_outline_rounded,
              size: 18,
              color: Color(0xFF047857),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                completedText,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF047857),
                ),
              ),
            ),
          ],
        ),
      );
    }
  }

  Widget _buildDetailRow({required String label, required String value}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 80,
          child: Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppTheme.textSecondaryColor,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimaryColor,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryRow({
    required String label,
    required String value,
    Color? valueColor,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: AppTheme.textSecondaryColor,
          ),
        ),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: valueColor ?? AppTheme.textPrimaryColor,
          ),
        ),
      ],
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
}

class _FilterChipButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChipButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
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
