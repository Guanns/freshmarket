import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/supabase_service.dart';
import '../models/alamat_user_model.dart';

class AlamatUserRepository {
  final SupabaseClient? _injectedClient;

  AlamatUserRepository({SupabaseClient? client}) : _injectedClient = client;

  SupabaseClient get _client => _injectedClient ?? SupabaseService.client;

  static const String _columns =
      'id_alamat, id_user, label, nama_penerima, no_hp, alamat_lengkap, '
      'is_utama, created_at';

  static Map<String, dynamic> _buildAddressPayload({
    required String label,
    required String namaPenerima,
    required String noHp,
    required String alamatLengkap,
    bool? isUtama,
  }) {
    final trimmedLabel = label.trim();
    final trimmedNama = namaPenerima.trim();
    final trimmedNoHp = noHp.trim();
    final trimmedAlamat = alamatLengkap.trim();

    if (trimmedLabel.isEmpty) {
      throw ArgumentError('Label alamat tidak boleh kosong.');
    }
    if (trimmedNama.isEmpty) {
      throw ArgumentError('Nama penerima tidak boleh kosong.');
    }
    if (trimmedNoHp.isEmpty) {
      throw ArgumentError('Nomor HP penerima tidak boleh kosong.');
    }
    if (trimmedAlamat.isEmpty) {
      throw ArgumentError('Alamat lengkap tidak boleh kosong.');
    }

    return {
      'label': trimmedLabel,
      'nama_penerima': trimmedNama,
      'no_hp': trimmedNoHp,
      'alamat_lengkap': trimmedAlamat,
      'is_utama': ?isUtama,
    };
  }

  Future<void> _unsetPrimaryAddresses(String userId) async {
    await _client
        .from('alamat_user')
        .update({'is_utama': false})
        .eq('id_user', userId)
        .eq('is_utama', true);
  }

  Future<List<AlamatUserModel>> fetchUserAddresses() async {
    final currentUser = _client.auth.currentUser;
    if (currentUser == null) return const [];

    final rows = await _client
        .from('alamat_user')
        .select(_columns)
        .eq('id_user', currentUser.id)
        .order('is_utama', ascending: false)
        .order('created_at', ascending: false);

    return rows.map(AlamatUserModel.fromJson).toList();
  }

  Future<AlamatUserModel> createAddress({
    required String label,
    required String namaPenerima,
    required String noHp,
    required String alamatLengkap,
    bool isUtama = false,
  }) async {
    final currentUser = _client.auth.currentUser;
    if (currentUser == null) {
      throw const AuthException('Silakan masuk terlebih dahulu.');
    }

    final payload = _buildAddressPayload(
      label: label,
      namaPenerima: namaPenerima,
      noHp: noHp,
      alamatLengkap: alamatLengkap,
      isUtama: isUtama,
    );
    payload['id_user'] = currentUser.id;

    if (isUtama) {
      await _unsetPrimaryAddresses(currentUser.id);
    }

    final inserted = await _client
        .from('alamat_user')
        .insert(payload)
        .select(_columns)
        .single();

    return AlamatUserModel.fromJson(inserted);
  }

  Future<AlamatUserModel> updateAddress({
    required int idAlamat,
    required String label,
    required String namaPenerima,
    required String noHp,
    required String alamatLengkap,
    bool? isUtama,
  }) async {
    if (idAlamat <= 0) {
      throw ArgumentError('Alamat tidak valid.');
    }

    final currentUser = _client.auth.currentUser;
    if (currentUser == null) {
      throw const AuthException('Silakan masuk terlebih dahulu.');
    }

    final payload = _buildAddressPayload(
      label: label,
      namaPenerima: namaPenerima,
      noHp: noHp,
      alamatLengkap: alamatLengkap,
      isUtama: isUtama,
    );

    if (isUtama == true) {
      await _unsetPrimaryAddresses(currentUser.id);
    }

    final updated = await _client
        .from('alamat_user')
        .update(payload)
        .eq('id_alamat', idAlamat)
        .eq('id_user', currentUser.id)
        .select(_columns)
        .single();

    return AlamatUserModel.fromJson(updated);
  }

  Future<void> deleteAddress(int idAlamat) async {
    if (idAlamat <= 0) {
      throw ArgumentError('Alamat tidak valid.');
    }

    final currentUser = _client.auth.currentUser;
    if (currentUser == null) {
      throw const AuthException('Silakan masuk terlebih dahulu.');
    }

    await _client
        .from('alamat_user')
        .delete()
        .eq('id_alamat', idAlamat)
        .eq('id_user', currentUser.id);
  }

  Future<AlamatUserModel> setPrimaryAddress(int idAlamat) async {
    if (idAlamat <= 0) {
      throw ArgumentError('Alamat tidak valid.');
    }

    final currentUser = _client.auth.currentUser;
    if (currentUser == null) {
      throw const AuthException('Silakan masuk terlebih dahulu.');
    }

    await _unsetPrimaryAddresses(currentUser.id);

    final updated = await _client
        .from('alamat_user')
        .update({'is_utama': true})
        .eq('id_alamat', idAlamat)
        .eq('id_user', currentUser.id)
        .select(_columns)
        .single();

    return AlamatUserModel.fromJson(updated);
  }
}
