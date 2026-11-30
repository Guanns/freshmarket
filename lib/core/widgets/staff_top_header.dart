import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';

/// Clean, structured top app bar for staff dashboards (Admin & Kasir).
class StaffTopHeader extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final IconData icon;
  final String roleLabel;
  final String userName;
  final String userEmail;
  final bool isSigningOut;
  final VoidCallback onSignOut;

  const StaffTopHeader({
    super.key,
    required this.title,
    required this.icon,
    required this.roleLabel,
    required this.userName,
    required this.userEmail,
    required this.isSigningOut,
    required this.onSignOut,
  });

  static const double _toolbarHeight = 68;
  static const double _borderHeight = 1;

  @override
  Size get preferredSize =>
      const Size.fromHeight(_toolbarHeight + _borderHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      automaticallyImplyLeading: false,
      toolbarHeight: _toolbarHeight,
      titleSpacing: 16,
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      title: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppTheme.primaryLightColor.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppTheme.primaryColor.withValues(alpha: 0.25),
              ),
            ),
            child: Icon(
              icon,
              size: 20,
              color: AppTheme.primaryDarkColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimaryColor,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 3),
                Tooltip(
                  message: '$userName ($userEmail)',
                  child: Text(
                    userName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.textSecondaryColor,
                      height: 1.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 16),
          child: Center(
            child: Material(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                onTap: isSigningOut ? null : onSignOut,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: const Color(0xFFFECACA),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isSigningOut)
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFFDC2626),
                          ),
                        )
                      else
                        const Icon(
                          Icons.logout_rounded,
                          size: 15,
                          color: Color(0xFFDC2626),
                        ),
                      const SizedBox(width: 5),
                      Text(
                        'Keluar',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFDC2626),
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(_borderHeight),
        child: Container(
          height: _borderHeight,
          color: const Color(0xFFE5E7EB),
        ),
      ),
    );
  }
}
