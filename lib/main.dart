import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'core/services/supabase_service.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/formatters.dart';
import 'core/widgets/state_views.dart';
import 'features/auth/data/services/auth_service.dart';
import 'features/auth/presentation/role_router.dart';
import 'features/main/presentation/pages/main_layout.dart';
import 'features/wishlist/data/wishlist_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseService.init();
  WishlistService.instance.bindAuthState();
  runApp(const MyApp());
}

class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FreshMarket Mobile',
      theme: AppTheme.lightTheme,
      scrollBehavior: const AppScrollBehavior(),
      home: const AuthGate(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final AuthService _authService = AuthService();

  bool _isChecking = true;
  String? _errorMessage;
  Widget? _resolvedDestination;

  @override
  void initState() {
    super.initState();
    _resolveInitialRoute();
  }

  Future<void> _resolveInitialRoute() async {
    final session = _authService.currentSession;
    if (session == null) {
      if (!mounted) return;
      setState(() {
        _resolvedDestination = const MainLayout();
        _isChecking = false;
        _errorMessage = null;
      });
      return;
    }

    setState(() {
      _isChecking = true;
      _errorMessage = null;
    });

    try {
      final profile = await _authService.fetchCurrentUserProfile();
      if (!mounted) return;

      if (profile != null && !profile.isActive) {
        await _authService.signOut();
        if (!mounted) return;

        setState(() {
          _resolvedDestination = const MainLayout();
          _isChecking = false;
        });

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Akun Anda tidak aktif.',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                ),
              ),
              backgroundColor: Colors.redAccent,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          );
        });
        return;
      }

      setState(() {
        _resolvedDestination = destinationForUser(profile);
        _isChecking = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = AppFormatters.mapErrorMessage(
          e,
          fallback: 'Gagal memverifikasi sesi akun. Periksa koneksi Anda.',
        );
        _isChecking = false;
      });
    }
  }

  Future<void> _continueAsGuest() async {
    try {
      await _authService.signOut();
    } catch (_) {
      // Ignore sign-out errors when resetting locally to guest mode.
    }
    if (!mounted) return;
    setState(() {
      _errorMessage = null;
      _resolvedDestination = const MainLayout();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isChecking) {
      return const Scaffold(
        backgroundColor: AppTheme.backgroundColor,
        body: LoadingStateView(message: 'Memeriksa sesi akun...'),
      );
    }

    if (_errorMessage != null) {
      return Scaffold(
        backgroundColor: AppTheme.backgroundColor,
        body: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ErrorStateView(
                title: 'Gagal Memeriksa Sesi',
                message: _errorMessage!,
                onRetry: _resolveInitialRoute,
              ),
              TextButton(
                onPressed: _continueAsGuest,
                child: Text(
                  'Keluar ke Mode Tamu',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondaryColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return _resolvedDestination ?? const MainLayout();
  }
}
