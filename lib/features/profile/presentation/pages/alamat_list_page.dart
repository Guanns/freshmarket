import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/state_views.dart';
import '../../data/models/alamat_user_model.dart';
import '../../data/repositories/alamat_user_repository.dart';
import '../widgets/alamat_form_sheet.dart';

class AlamatListPage extends StatefulWidget {
  const AlamatListPage({super.key});

  @override
  State<AlamatListPage> createState() => _AlamatListPageState();
}

class _AlamatListPageState extends State<AlamatListPage> {
  final AlamatUserRepository _alamatRepository = AlamatUserRepository();

  bool _isLoading = true;
  bool _isMutating = false;
  String? _errorMessage;
  List<AlamatUserModel> _addresses = const [];

  @override
  void initState() {
    super.initState();
    _loadAddresses();
  }

  Future<void> _loadAddresses() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final list = await _alamatRepository.fetchUserAddresses();
      if (!mounted) return;
      setState(() {
        _addresses = list;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal memuat daftar alamat.',
        );
        _isLoading = false;
      });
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

  Future<void> _openForm({AlamatUserModel? initialAddress}) async {
    if (_isMutating) return;
    final saved = await showAlamatFormSheet(
      context,
      initialAddress: initialAddress,
      repository: _alamatRepository,
    );
    if (saved == true && mounted) {
      _showSnackBar(
        initialAddress == null
            ? 'Alamat berhasil ditambahkan.'
            : 'Alamat berhasil diperbarui.',
      );
      await _loadAddresses();
    }
  }

  Future<void> _setPrimary(AlamatUserModel address) async {
    if (_isMutating || address.isUtama) return;
    setState(() => _isMutating = true);

    try {
      await _alamatRepository.setPrimaryAddress(address.idAlamat);
      if (!mounted) return;
      _showSnackBar('${address.label} dijadikan alamat utama.');
      await _loadAddresses();
    } catch (e) {
      if (!mounted) return;
      _showSnackBar(
        AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal mengubah alamat utama.',
        ),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _confirmDelete(AlamatUserModel address) async {
    if (_isMutating) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Hapus Alamat',
            style: GoogleFonts.poppins(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimaryColor,
            ),
          ),
          content: Text(
            'Yakin ingin menghapus alamat "${address.label}"?',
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
                style: GoogleFonts.poppins(color: AppTheme.textSecondaryColor),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFEF4444),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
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
    setState(() => _isMutating = true);

    try {
      await _alamatRepository.deleteAddress(address.idAlamat);
      if (!mounted) return;
      _showSnackBar('Alamat berhasil dihapus.');
      await _loadAddresses();
    } catch (e) {
      if (!mounted) return;
      _showSnackBar(
        AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal menghapus alamat.',
        ),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        title: Text(
          'Alamat Pengiriman',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimaryColor,
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isMutating ? null : () => _openForm(),
        backgroundColor: const Color(0xFF22C55E),
        foregroundColor: Colors.white,
        elevation: 2,
        icon: const Icon(Icons.add_location_alt_outlined),
        label: Text(
          'Tambah Alamat',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
      ),
      body: RefreshIndicator(
        color: AppTheme.primaryColor,
        onRefresh: _loadAddresses,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const LoadingStateView(message: 'Memuat daftar alamat...');
    }

    if (_errorMessage != null) {
      return RefreshableStateContainer(
        child: ErrorStateView(
          title: 'Gagal Memuat Alamat',
          message: _errorMessage!,
          onRetry: _loadAddresses,
        ),
      );
    }

    if (_addresses.isEmpty) {
      return RefreshableStateContainer(
        child: EmptyStateView(
          icon: Icons.location_off_outlined,
          title: 'Belum Ada Alamat Tersimpan',
          subtitle:
              'Tambahkan alamat pengiriman agar proses checkout lebih cepat.',
          actionLabel: 'Tambah Alamat',
          onAction: () => _openForm(),
        ),
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
      itemCount: _addresses.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final address = _addresses[index];
        return _buildAddressCard(address);
      },
    );
  }

  Widget _buildAddressCard(AlamatUserModel address) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: address.isUtama
              ? AppTheme.primaryColor
              : const Color(0xFFE5E7EB),
          width: address.isUtama ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        address.label,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimaryColor,
                        ),
                      ),
                    ),
                    if (address.isUtama) ...[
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
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            address.namaPenerima,
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimaryColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            address.noHp,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppTheme.textSecondaryColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            address.alamatLengkap,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppTheme.textSecondaryColor,
              height: 1.45,
            ),
          ),
          const Divider(color: Color(0xFFF3F4F6), height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (!address.isUtama)
                TextButton(
                  onPressed: _isMutating ? null : () => _setPrimary(address),
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.primaryDarkColor,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  child: Text(
                    'Jadikan Utama',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              TextButton.icon(
                onPressed: _isMutating
                    ? null
                    : () => _openForm(initialAddress: address),
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: Text(
                  'Edit',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: AppTheme.textPrimaryColor,
                  overlayColor: Colors.transparent,
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
              const SizedBox(width: 12),
              TextButton.icon(
                onPressed: _isMutating ? null : () => _confirmDelete(address),
                icon: const Icon(Icons.delete_outline, size: 16),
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
  }
}
