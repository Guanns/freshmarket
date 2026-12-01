import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/supabase_service.dart';

class RecoveryPinRepository {
  final SupabaseClient? _injectedClient;

  RecoveryPinRepository({SupabaseClient? client}) : _injectedClient = client;

  SupabaseClient get _client => _injectedClient ?? SupabaseService.client;

  static final RegExp _pinRegex = RegExp(r'^\d{6}$');

  Future<bool> hasRecoveryPin() async {
    if (_client.auth.currentUser == null) {
      return false;
    }

    final response = await _client.rpc('has_recovery_pin');
    if (response is bool) {
      return response;
    }
    return response == true;
  }

  Future<void> setRecoveryPin({
    required String newPin,
    String? currentPin,
  }) async {
    final trimmedNewPin = newPin.trim();
    if (!_pinRegex.hasMatch(trimmedNewPin)) {
      throw ArgumentError('PIN Pemulihan harus terdiri dari 6 digit angka.');
    }

    final trimmedCurrentPin = currentPin?.trim();
    if (trimmedCurrentPin != null &&
        trimmedCurrentPin.isNotEmpty &&
        !_pinRegex.hasMatch(trimmedCurrentPin)) {
      throw ArgumentError('PIN Pemulihan lama harus terdiri dari 6 digit angka.');
    }

    await _client.rpc(
      'set_recovery_pin',
      params: {
        'p_new_pin': trimmedNewPin,
        if (trimmedCurrentPin != null && trimmedCurrentPin.isNotEmpty)
          'p_current_pin': trimmedCurrentPin,
      },
    );
  }

  Future<void> resetPasswordWithPin({
    required String email,
    required String pin,
    required String newPassword,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty) {
      throw ArgumentError('Email tidak boleh kosong.');
    }

    final trimmedPin = pin.trim();
    if (!_pinRegex.hasMatch(trimmedPin)) {
      throw ArgumentError('PIN Pemulihan harus terdiri dari 6 digit angka.');
    }

    if (newPassword.trim().length < 6) {
      throw ArgumentError('Kata sandi baru minimal 6 karakter.');
    }

    await _client.rpc(
      'reset_password_with_pin',
      params: {
        'p_email': normalizedEmail,
        'p_pin': trimmedPin,
        'p_new_password': newPassword,
      },
    );
  }
}
