import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../auth/data/repositories/recovery_pin_repository.dart';
import '../../../auth/presentation/pages/login_page.dart';
import '../../../auth/presentation/widgets/recovery_pin_sheet.dart';
import '../../../main/presentation/pages/main_layout.dart';
import '../../../wishlist/data/wishlist_service.dart';
import '../../../wishlist/presentation/pages/wishlist_page.dart';
import '../../data/models/alamat_user_model.dart';
import '../../data/models/user_model.dart';
import '../../data/repositories/alamat_user_repository.dart';
import '../../data/repositories/user_repository.dart';
import 'alamat_list_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final UserRepository _userRepository = UserRepository();
  final AlamatUserRepository _alamatRepository = AlamatUserRepository();
  final RecoveryPinRepository _recoveryPinRepository = RecoveryPinRepository();

  bool _isLoading = true;
  bool _isSigningOut = false;
  bool _isUpdatingName = false;
  bool _hasRecoveryPin = false;
  UserModel? _profile;
  List<AlamatUserModel> _addresses = const [];
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  UserModel? _buildFallbackProfile() {
    final authUser = SupabaseService.client.auth.currentUser;
    if (authUser == null) return null;

    final metaName = authUser.userMetadata?['name']?.toString().trim();
    return UserModel(
      idUser: authUser.id,
      nama: (metaName != null && metaName.isNotEmpty)
          ? metaName
          : 'Pengguna FreshMarket',
      email: authUser.email ?? '-',
      role: 'customer',
      status: 'aktif',
      tglDaftar: DateTime.tryParse(authUser.createdAt) ?? DateTime.now(),
    );
  }

  Future<void> _loadProfile() async {
    final authUser = SupabaseService.client.auth.currentUser;
    if (authUser == null) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _hasRecoveryPin = false;
        _profile = null;
        _addresses = const [];
        _errorMessage = null;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    WishlistService.instance.ensureLoaded();

    try {
      final fetched = await _userRepository.fetchCurrentProfile();
      List<AlamatUserModel> addresses = const [];
      try {
        addresses = await _alamatRepository.fetchUserAddresses();
      } catch (_) {
        addresses = const [];
      }
      var hasRecoveryPin = _hasRecoveryPin;
      try {
        hasRecoveryPin = await _recoveryPinRepository.hasRecoveryPin();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _profile = fetched ?? _buildFallbackProfile();
        _addresses = addresses;
        _hasRecoveryPin = hasRecoveryPin;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _profile = _buildFallbackProfile();
        _errorMessage = AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal memuat detail profil dari server.',
        );
        _isLoading = false;
      });
    }
  }

  Future<void> _reloadRecoveryPinStatus({bool? fallbackValue}) async {
    try {
      final hasPin = await _recoveryPinRepository.hasRecoveryPin();
      if (!mounted) return;
      setState(() {
        _hasRecoveryPin = hasPin;
      });
    } catch (_) {
      if (!mounted || fallbackValue == null) return;
      setState(() {
        _hasRecoveryPin = fallbackValue;
      });
    }
  }

  Future<void> _openRecoveryPinSheet() async {
    final wasExisting = _hasRecoveryPin;
    final saved = await showRecoveryPinSheet(
      context,
      hasExistingPin: wasExisting,
    );
    if (saved != true || !mounted) return;

    await _reloadRecoveryPinStatus(fallbackValue: true);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          wasExisting
              ? 'PIN Pemulihan berhasil diperbarui.'
              : 'PIN Pemulihan berhasil disimpan.',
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

  Future<void> _reloadAddresses() async {
    try {
      final addresses = await _alamatRepository.fetchUserAddresses();
      if (!mounted) return;
      setState(() {
        _addresses = addresses;
      });
    } catch (_) {}
  }

  Future<void> _openAlamatList() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AlamatListPage()),
    );
    if (!mounted) return;
    await _reloadAddresses();
  }

  Future<void> _showEditNameDialog() async {
    final profile = _profile;
    if (profile == null || _isUpdatingName) return;

    final controller = TextEditingController(text: profile.nama);
    final formKey = GlobalKey<FormState>();

    final newName = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Ubah Nama',
            style: GoogleFonts.poppins(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimaryColor,
            ),
          ),
          content: Form(
            key: formKey,
            child: TextFormField(
              controller: controller,
              autofocus: true,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: AppTheme.textPrimaryColor,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Nama tidak boleh kosong';
                }
                return null;
              },
              decoration: InputDecoration(
                hintText: 'Masukkan nama lengkap',
                hintStyle: GoogleFonts.poppins(
                  fontSize: 13,
                  color: AppTheme.textLightColor,
                ),
                filled: true,
                fillColor: AppTheme.backgroundColor,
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
                    color: Color(0xFF22C55E),
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(
                'Batal',
                style: GoogleFonts.poppins(
                  color: AppTheme.textSecondaryColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(dialogContext, controller.text.trim());
                }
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
                'Simpan',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
    );

    controller.dispose();
    if (newName == null || newName == profile.nama || !mounted) return;

    setState(() {
      _isUpdatingName = true;
    });

    try {
      final updated = await _userRepository.updateNama(newName);
      if (!mounted) return;
      setState(() {
        _profile = updated;
        _errorMessage = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Nama berhasil diperbarui.',
            style: GoogleFonts.poppins(color: Colors.white),
          ),
          backgroundColor: const Color(0xFF22C55E),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppFormatters.mapErrorMessage(
              e,
              fallback: 'Gagal memperbarui nama.',
            ),
            style: GoogleFonts.poppins(color: Colors.white),
          ),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isUpdatingName = false;
        });
      }
    }
  }

  Future<void> _handleSignOut() async {
    if (_isSigningOut) return;

    setState(() {
      _isSigningOut = true;
    });

    try {
      await SupabaseService.client.auth.signOut();
      WishlistService.instance.clear();
      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const MainLayout()),
        (route) => false,
      );
    } on AuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.message,
            style: GoogleFonts.poppins(color: Colors.white),
          ),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Gagal keluar dari akun: $e',
            style: GoogleFonts.poppins(color: Colors.white),
          ),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSigningOut = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: Text(
          'Profil Pengguna',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimaryColor,
          ),
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const LoadingStateView(message: 'Memuat profil...');
    }

    final profile = _profile;
    if (profile == null) {
      return EmptyStateView(
        icon: Icons.person_outline_rounded,
        title: 'Belum Masuk',
        subtitle: 'Masuk untuk melihat informasi akun FreshMarket Anda.',
        actionLabel: 'Masuk',
        onAction: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const LoginPage()),
          );
        },
      );
    }

    final initial =
        profile.nama.isNotEmpty ? profile.nama[0].toUpperCase() : 'F';

    return RefreshIndicator(
      color: AppTheme.primaryColor,
      onRefresh: _loadProfile,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          if (_errorMessage != null) ...[
            Container(
              padding: const EdgeInsets.all(14),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    color: Color(0xFFEF4444),
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: const Color(0xFFB91C1C),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Header Card
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: AppTheme.primaryLightColor,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    initial,
                    style: GoogleFonts.poppins(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryDarkColor,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile.nama,
                        style: GoogleFonts.poppins(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimaryColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        profile.email,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: AppTheme.textSecondaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _isUpdatingName ? null : _showEditNameDialog,
                  tooltip: 'Ubah Nama',
                  icon: _isUpdatingName
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppTheme.primaryColor,
                          ),
                        )
                      : const Icon(
                          Icons.edit_outlined,
                          size: 20,
                          color: AppTheme.primaryDarkColor,
                        ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Account Details Card
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Informasi Akun',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
                const SizedBox(height: 16),
                _buildInfoRow(
                  label: 'Nama',
                  value: profile.nama,
                ),
                const Divider(color: Color(0xFFE5E7EB), height: 24),
                _buildInfoRow(
                  label: 'Email',
                  value: profile.email,
                ),
                const Divider(color: Color(0xFFE5E7EB), height: 24),
                _buildInfoRow(
                  label: 'Tanggal Daftar',
                  value: AppFormatters.formatDate(profile.tglDaftar),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Favorit / Wishlist Card
          _buildWishlistCard(),

          const SizedBox(height: 16),

          // PIN Pemulihan Card
          _buildRecoveryPinCard(),

          const SizedBox(height: 16),

          // Alamat Pengiriman Card
          _buildAlamatCard(),

          const SizedBox(height: 28),

          // Keluar Button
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

  Widget _buildWishlistCard() {
    return ListenableBuilder(
      listenable: WishlistService.instance,
      builder: (context, _) {
        final favCount = WishlistService.instance.count;
        return Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const WishlistPage()),
              );
            },
            borderRadius: BorderRadius.circular(20),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE5E7EB)),
              ),
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF1F2),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.favorite_rounded,
                      color: Color(0xFFF43F5E),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Favorit / Wishlist',
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimaryColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          favCount > 0
                              ? '$favCount produk tersimpan'
                              : 'Belum ada produk favorit',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: AppTheme.textSecondaryColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (favCount > 0)
                    Container(
                      margin: const EdgeInsets.only(right: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF1F2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '$favCount',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFFF43F5E),
                        ),
                      ),
                    ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppTheme.textLightColor,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildRecoveryPinCard() {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: _openRecoveryPinSheet,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _hasRecoveryPin
                  ? const Color(0xFFE5E7EB)
                  : const Color(0xFFFDE68A),
            ),
          ),
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _hasRecoveryPin
                      ? const Color(0xFFECFDF5)
                      : const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.pin_outlined,
                  color: _hasRecoveryPin
                      ? AppTheme.primaryDarkColor
                      : const Color(0xFFB45309),
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PIN Pemulihan',
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimaryColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Digunakan untuk reset kata sandi instan',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: AppTheme.textSecondaryColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                margin: const EdgeInsets.only(right: 6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _hasRecoveryPin
                      ? const Color(0xFFECFDF5)
                      : const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _hasRecoveryPin ? 'Aktif' : 'Belum Diatur',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: _hasRecoveryPin
                        ? AppTheme.primaryDarkColor
                        : const Color(0xFFB45309),
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppTheme.textLightColor,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAlamatCard() {
    final primary = _addresses.isEmpty
        ? null
        : _addresses.firstWhere(
            (a) => a.isUtama,
            orElse: () => _addresses.first,
          );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Alamat Pengiriman',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
              ),
              TextButton(
                onPressed: _openAlamatList,
                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.primaryDarkColor,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  'Kelola Alamat',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (primary == null)
            Text(
              'Belum ada alamat tersimpan',
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: AppTheme.textSecondaryColor,
              ),
            )
          else ...[
            Row(
              children: [
                Text(
                  primary.label,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
                if (primary.isUtama) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Utama',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.primaryDarkColor,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${primary.namaPenerima} • ${primary.noHp}',
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppTheme.textPrimaryColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              primary.alamatLengkap,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: AppTheme.textSecondaryColor,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInfoRow({
    required String label,
    required String value,
    Color? valueColor,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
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
              color: valueColor ?? AppTheme.textPrimaryColor,
            ),
          ),
        ),
      ],
    );
  }
}
