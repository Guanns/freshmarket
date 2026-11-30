import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../catalog/data/models/ulasan_model.dart';
import '../../../catalog/data/repositories/ulasan_repository.dart';

enum _ReviewFilter { all, unreplied }

class AdminReviewPage extends StatefulWidget {
  const AdminReviewPage({super.key});

  @override
  State<AdminReviewPage> createState() => _AdminReviewPageState();
}

class _AdminReviewPageState extends State<AdminReviewPage> {
  final UlasanRepository _ulasanRepository = UlasanRepository();

  bool _isLoading = true;
  bool _isBusy = false;
  String? _errorMessage;
  List<UlasanModel> _reviews = const [];
  _ReviewFilter _filter = _ReviewFilter.all;

  @override
  void initState() {
    super.initState();
    UlasanRepository.reviewsVersion.addListener(_onReviewsVersionChanged);
    _loadReviews();
  }

  void _onReviewsVersionChanged() {
    if (mounted) {
      _loadReviews();
    }
  }

  @override
  void dispose() {
    UlasanRepository.reviewsVersion.removeListener(_onReviewsVersionChanged);
    super.dispose();
  }

  Future<void> _loadReviews() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final items = await _ulasanRepository.fetchAllReviewsForAdmin();
      if (!mounted) return;
      setState(() {
        _reviews = items;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal memuat daftar ulasan pelanggan.',
        );
        _isLoading = false;
      });
    }
  }

  List<UlasanModel> get _filteredReviews {
    if (_filter == _ReviewFilter.unreplied) {
      return _reviews.where((r) => !r.hasAdminReply).toList();
    }
    return _reviews;
  }

  int get _unrepliedCount => _reviews.where((r) => !r.hasAdminReply).length;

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

  Future<void> _openReplySheet(UlasanModel review) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _AdminReplySheet(
        review: review,
        ulasanRepository: _ulasanRepository,
      ),
    );

    if (saved == true && mounted) {
      _showSnackBar(
        review.hasAdminReply
            ? 'Balasan admin berhasil diperbarui.'
            : 'Balasan admin berhasil dikirim.',
      );
      await _loadReviews();
    }
  }

  Future<void> _confirmAndDeleteReview(UlasanModel review) async {
    if (_isBusy) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Hapus Ulasan?',
            style: GoogleFonts.poppins(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimaryColor,
            ),
          ),
          content: Text(
            'Ulasan dari "${review.namaUser ?? 'Pelanggan'}" untuk produk "${review.namaProduk ?? 'Produk #${review.idProduk}'}" akan dihapus permanen.',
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
                'Hapus Ulasan',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isBusy = true);
    try {
      await _ulasanRepository.deleteReview(review.idUlasan);
      if (!mounted) return;
      _showSnackBar('Ulasan berhasil dihapus.');
      await _loadReviews();
    } catch (e) {
      if (!mounted) return;
      _showSnackBar(
        AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal menghapus ulasan.',
        ),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const LoadingStateView(message: 'Memuat ulasan pelanggan...');
    }

    if (_errorMessage != null) {
      return RefreshIndicator(
        color: AppTheme.primaryColor,
        onRefresh: _loadReviews,
        child: RefreshableStateContainer(
          child: ErrorStateView(
            title: 'Gagal Memuat Ulasan',
            message: _errorMessage!,
            onRetry: _loadReviews,
          ),
        ),
      );
    }

    final filtered = _filteredReviews;

    return Column(
      children: [
        Container(
          width: double.infinity,
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              _FilterChipButton(
                label: 'Semua (${_reviews.length})',
                selected: _filter == _ReviewFilter.all,
                onTap: () => setState(() => _filter = _ReviewFilter.all),
              ),
              const SizedBox(width: 10),
              _FilterChipButton(
                label: 'Belum Dibalas ($_unrepliedCount)',
                selected: _filter == _ReviewFilter.unreplied,
                onTap: () => setState(() => _filter = _ReviewFilter.unreplied),
              ),
            ],
          ),
        ),
        const Divider(color: Color(0xFFE5E7EB), height: 1),
        Expanded(
          child: RefreshIndicator(
            color: AppTheme.primaryColor,
            onRefresh: _loadReviews,
            child: filtered.isEmpty
                ? RefreshableStateContainer(
                    child: EmptyStateView(
                      icon: Icons.rate_review_outlined,
                      title: _filter == _ReviewFilter.unreplied
                          ? 'Semua Ulasan Sudah Dibalas'
                          : 'Belum Ada Ulasan',
                      subtitle: _filter == _ReviewFilter.unreplied
                          ? 'Tidak ada ulasan pelanggan yang menunggu balasan admin.'
                          : 'Ulasan dari pelanggan akan tampil di sini.',
                    ),
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final review = filtered[index];
                      return _AdminReviewCard(
                        review: review,
                        isBusy: _isBusy,
                        onReply: () => _openReplySheet(review),
                        onDelete: () => _confirmAndDeleteReview(review),
                      );
                    },
                  ),
          ),
        ),
      ],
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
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

class _AdminReviewCard extends StatelessWidget {
  final UlasanModel review;
  final bool isBusy;
  final VoidCallback onReply;
  final VoidCallback onDelete;

  const _AdminReviewCard({
    required this.review,
    required this.isBusy,
    required this.onReply,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final replied = review.hasAdminReply;
    final statusColor =
        replied ? AppTheme.primaryDarkColor : const Color(0xFFD97706);
    final statusBg =
        replied ? AppTheme.primaryLightColor : const Color(0xFFFEF3C7);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      padding: const EdgeInsets.all(14),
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
                      review.namaProduk ?? 'Produk #${review.idProduk}',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimaryColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${review.namaUser ?? 'Pelanggan'} • ${AppFormatters.formatDateTime(review.tglUlasan)}',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: AppTheme.textSecondaryColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  replied ? 'Sudah Dibalas' : 'Belum Dibalas',
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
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
              fontSize: 13,
              color: AppTheme.textPrimaryColor,
              height: 1.45,
            ),
          ),
          if (replied) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(left: 10),
              padding: const EdgeInsets.all(10),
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
                  Text(
                    'Balasan Admin',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryDarkColor,
                    ),
                  ),
                  const SizedBox(height: 2),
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
          const Divider(color: Color(0xFFF3F4F6), height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: isBusy ? null : onReply,
                icon: Icon(
                  replied ? Icons.edit_outlined : Icons.reply_rounded,
                  size: 16,
                  color: AppTheme.primaryDarkColor,
                ),
                label: Text(
                  replied ? 'Edit Balasan' : 'Balas Ulasan',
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
                onPressed: isBusy ? null : onDelete,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 16,
                  color: Color(0xFFEF4444),
                ),
                label: Text(
                  'Hapus Ulasan',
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
  }
}

class _AdminReplySheet extends StatefulWidget {
  final UlasanModel review;
  final UlasanRepository ulasanRepository;

  const _AdminReplySheet({
    required this.review,
    required this.ulasanRepository,
  });

  @override
  State<_AdminReplySheet> createState() => _AdminReplySheetState();
}

class _AdminReplySheetState extends State<_AdminReplySheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _replyController;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _replyController = TextEditingController(
      text: widget.review.balasanAdmin ?? '',
    );
  }

  @override
  void dispose() {
    _replyController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      await widget.ulasanRepository.replyToReview(
        idUlasan: widget.review.idUlasan,
        balasanAdmin: _replyController.text,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal menyimpan balasan admin.',
        );
        _isSaving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, 16, 24, 24 + bottomInset),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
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
                Text(
                  widget.review.hasAdminReply
                      ? 'Edit Balasan Admin'
                      : 'Balas Ulasan Pelanggan',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${widget.review.namaProduk ?? 'Produk'} • ${widget.review.namaUser ?? 'Pelanggan'}',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.primaryDarkColor,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.backgroundColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE5E7EB)),
                  ),
                  child: Text(
                    widget.review.komentar,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: AppTheme.textSecondaryColor,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _replyController,
                  enabled: !_isSaving,
                  maxLines: 4,
                  maxLength: 500,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: AppTheme.textPrimaryColor,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Tulis tanggapan resmi toko untuk ulasan ini...',
                    hintStyle: GoogleFonts.poppins(
                      fontSize: 12,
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
                        color: AppTheme.primaryColor,
                        width: 1.5,
                      ),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Balasan admin wajib diisi.';
                    }
                    return null;
                  },
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _errorMessage!,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: const Color(0xFFDC2626),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF22C55E),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            widget.review.hasAdminReply
                                ? 'Simpan Balasan'
                                : 'Kirim Balasan',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
