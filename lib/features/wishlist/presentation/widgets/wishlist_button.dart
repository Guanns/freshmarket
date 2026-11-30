import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../auth/presentation/pages/login_page.dart';
import '../../data/wishlist_service.dart';

class WishlistButton extends StatefulWidget {
  final int idProduk;
  final double iconSize;
  final bool showBackground;
  final WishlistService? service;
  final ScaffoldMessengerState? messenger;
  final VoidCallback? onChanged;

  const WishlistButton({
    super.key,
    required this.idProduk,
    this.iconSize = 20,
    this.showBackground = true,
    this.service,
    this.messenger,
    this.onChanged,
  });

  @override
  State<WishlistButton> createState() => _WishlistButtonState();
}

class _WishlistButtonState extends State<WishlistButton> {
  double _scale = 1.0;

  WishlistService get _service => widget.service ?? WishlistService.instance;

  void _triggerScalePulse() {
    setState(() => _scale = 1.24);
    Future<void>.delayed(const Duration(milliseconds: 140), () {
      if (mounted) {
        setState(() => _scale = 1.0);
      }
    });
  }

  void _showGuestPrompt(BuildContext context) {
    final messenger = widget.messenger ?? ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context, rootNavigator: true);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Masuk untuk menyimpan produk ke favorit.',
          style: GoogleFonts.poppins(color: Colors.white, fontSize: 12),
        ),
        backgroundColor: AppTheme.textPrimaryColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        action: SnackBarAction(
          label: 'Masuk',
          textColor: AppTheme.primaryLightColor,
          onPressed: () {
            if (!navigator.mounted) return;
            navigator.push(
              MaterialPageRoute(builder: (_) => const LoginPage()),
            );
          },
        ),
      ),
    );
  }

  Future<void> _handleTap(BuildContext context) async {
    final user = SupabaseService.client.auth.currentUser;
    if (user == null) {
      _showGuestPrompt(context);
      return;
    }

    _triggerScalePulse();
    final messenger = widget.messenger ?? ScaffoldMessenger.of(context);

    try {
      await _service.toggleFavorite(widget.idProduk);
      widget.onChanged?.call();
    } catch (e) {
      if (!mounted) return;
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            AppFormatters.mapErrorMessage(
              e,
              fallback: 'Gagal memperbarui daftar favorit.',
            ),
            style: GoogleFonts.poppins(color: Colors.white, fontSize: 12),
          ),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _service,
      builder: (context, _) {
        final isFav = _service.isFavorite(widget.idProduk);
        final icon = AnimatedScale(
          scale: _scale,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutBack,
          child: Icon(
            isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            size: widget.iconSize,
            color: isFav
                ? const Color(0xFFF43F5E)
                : AppTheme.textLightColor,
          ),
        );

        return Material(
          color: widget.showBackground
              ? Colors.white.withValues(alpha: 0.92)
              : Colors.transparent,
          shape: const CircleBorder(),
          elevation: widget.showBackground ? 1 : 0,
          shadowColor: Colors.black.withValues(alpha: 0.12),
          child: InkWell(
            onTap: () => _handleTap(context),
            customBorder: const CircleBorder(),
            child: Padding(
              padding: EdgeInsets.all(widget.showBackground ? 7 : 6),
              child: icon,
            ),
          ),
        );
      },
    );
  }
}
