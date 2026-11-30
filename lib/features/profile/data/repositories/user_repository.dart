import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/supabase_service.dart';
import '../models/user_model.dart';

class UserRepository {
  final SupabaseClient? _injectedClient;

  UserRepository({SupabaseClient? client}) : _injectedClient = client;

  SupabaseClient get _client => _injectedClient ?? SupabaseService.client;

  static const String _columns =
      'id_user, nama, email, role, status, no_hp, tgl_daftar';

  Future<UserModel?> fetchCurrentProfile() async {
    final currentUser = _client.auth.currentUser;
    if (currentUser == null) return null;

    final data = await _client
        .from('users')
        .select(_columns)
        .eq('id_user', currentUser.id)
        .maybeSingle();

    if (data == null) return null;
    return UserModel.fromJson(data);
  }

  Future<UserModel> updateNama(String nama) async {
    final trimmedNama = nama.trim();
    if (trimmedNama.isEmpty) {
      throw ArgumentError('Nama tidak boleh kosong.');
    }

    final currentUser = _client.auth.currentUser;
    if (currentUser == null) {
      throw const AuthException('Silakan masuk terlebih dahulu.');
    }

    final data = await _client
        .from('users')
        .update({'nama': trimmedNama})
        .eq('id_user', currentUser.id)
        .select(_columns)
        .single();

    return UserModel.fromJson(data);
  }

  Future<UserModel> updateProfile({
    required String nama,
    String? noHp,
  }) async {
    final trimmedNama = nama.trim();
    if (trimmedNama.isEmpty) {
      throw ArgumentError('Nama tidak boleh kosong.');
    }

    final currentUser = _client.auth.currentUser;
    if (currentUser == null) {
      throw const AuthException('Silakan masuk terlebih dahulu.');
    }

    final trimmedNoHp = noHp?.trim();
    final data = await _client
        .from('users')
        .update({
          'nama': trimmedNama,
          'no_hp': (trimmedNoHp != null && trimmedNoHp.isNotEmpty)
              ? trimmedNoHp
              : null,
        })
        .eq('id_user', currentUser.id)
        .select(_columns)
        .single();

    return UserModel.fromJson(data);
  }

  Future<List<UserModel>> fetchStaffAccounts() async {
    final data = await _client
        .from('users')
        .select(_columns)
        .inFilter('role', ['admin', 'kasir'])
        .order('tgl_daftar', ascending: false);

    return (data as List<dynamic>)
        .map((row) => UserModel.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  Future<UserModel> createStaffAccount({
    required String nama,
    required String email,
    required String password,
    required String role,
    String? noHp,
  }) async {
    final trimmedNama = nama.trim();
    final trimmedEmail = email.trim();
    final normalizedRole = role.trim().toLowerCase();

    if (trimmedNama.isEmpty) {
      throw ArgumentError('Nama tidak boleh kosong.');
    }
    if (trimmedEmail.isEmpty) {
      throw ArgumentError('Email tidak boleh kosong.');
    }
    if (password.length < 6) {
      throw ArgumentError('Kata sandi minimal 6 karakter.');
    }
    if (normalizedRole != 'admin' && normalizedRole != 'kasir') {
      throw ArgumentError('Role staf harus admin atau kasir.');
    }

    // Isolated client so signUp does not overwrite the active admin session.
    final tempClient = SupabaseClient(
      SupabaseService.supabaseUrl,
      SupabaseService.supabasePublishableKey,
      authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit),
    );

    try {
      final authResponse = await tempClient.auth.signUp(
        email: trimmedEmail,
        password: password,
        data: {'name': trimmedNama},
      );
      final user = authResponse.user;
      if (user == null) {
        throw const AuthException('Gagal membuat akun autentikasi staf.');
      }

      final trimmedNoHp = noHp?.trim();
      final data = await _client
          .from('users')
          .upsert({
            'id_user': user.id,
            'nama': trimmedNama,
            'email': trimmedEmail,
            'role': normalizedRole,
            'no_hp': (trimmedNoHp != null && trimmedNoHp.isNotEmpty)
                ? trimmedNoHp
                : null,
            'status': 'aktif',
          })
          .select(_columns)
          .single();

      return UserModel.fromJson(data);
    } finally {
      await tempClient.auth.signOut();
      await tempClient.dispose();
    }
  }

  Future<UserModel> updateStaffAccount({
    required String idUser,
    required String nama,
    required String role,
    required String status,
    String? noHp,
  }) async {
    final trimmedNama = nama.trim();
    final normalizedRole = role.trim().toLowerCase();
    final normalizedStatus = status.trim().toLowerCase();

    if (trimmedNama.isEmpty) {
      throw ArgumentError('Nama tidak boleh kosong.');
    }
    if (normalizedRole != 'admin' && normalizedRole != 'kasir') {
      throw ArgumentError('Role staf harus admin atau kasir.');
    }
    if (normalizedStatus != 'aktif' && normalizedStatus != 'nonaktif') {
      throw ArgumentError('Status staf harus aktif atau nonaktif.');
    }
    if (idUser == _client.auth.currentUser?.id && normalizedStatus != 'aktif') {
      throw ArgumentError('Anda tidak dapat menonaktifkan akun sendiri.');
    }

    final trimmedNoHp = noHp?.trim();
    final data = await _client
        .from('users')
        .update({
          'nama': trimmedNama,
          'role': normalizedRole,
          'status': normalizedStatus,
          'no_hp': (trimmedNoHp != null && trimmedNoHp.isNotEmpty)
              ? trimmedNoHp
              : null,
        })
        .eq('id_user', idUser)
        .select(_columns)
        .single();

    return UserModel.fromJson(data);
  }

  Future<void> updateStaffPassword({
    required String targetUserId,
    required String newPassword,
  }) async {
    if (newPassword.length < 6) {
      throw ArgumentError('Kata sandi minimal 6 karakter.');
    }

    if (targetUserId == _client.auth.currentUser?.id) {
      await _client.auth.updateUser(UserAttributes(password: newPassword));
    } else {
      await _client.rpc(
        'admin_update_staff_password',
        params: {
          'target_user_id': targetUserId,
          'new_password': newPassword,
        },
      );
    }
  }
}
