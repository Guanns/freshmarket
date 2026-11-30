import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/supabase_service.dart';
import '../models/penggunaan_voucher_model.dart';

class PenggunaanVoucherRepository {
  final SupabaseClient? _injectedClient;

  PenggunaanVoucherRepository({SupabaseClient? client})
      : _injectedClient = client;

  SupabaseClient get _client => _injectedClient ?? SupabaseService.client;

  static const String _columns =
      'id_penggunaan, id_user, kode_voucher, id_pesanan, tgl_pakai';

  Future<Set<String>> fetchUsedVoucherCodes() async {
    final currentUser = _client.auth.currentUser;
    if (currentUser == null) return const {};

    final rows = await _client
        .from('penggunaan_voucher')
        .select('kode_voucher')
        .eq('id_user', currentUser.id);

    return rows
        .map((row) => row['kode_voucher']?.toString().trim().toUpperCase() ?? '')
        .where((code) => code.isNotEmpty)
        .toSet();
  }

  Future<bool> hasUserUsedVoucher(String kodeVoucher) async {
    final trimmedCode = kodeVoucher.trim().toUpperCase();
    if (trimmedCode.isEmpty) return false;

    final currentUser = _client.auth.currentUser;
    if (currentUser == null) return false;

    final existing = await _client
        .from('penggunaan_voucher')
        .select('id_penggunaan')
        .eq('id_user', currentUser.id)
        .eq('kode_voucher', trimmedCode)
        .maybeSingle();

    return existing != null;
  }

  Future<PenggunaanVoucherModel> recordVoucherUsage({
    required String kodeVoucher,
    required int idPesanan,
  }) async {
    final trimmedCode = kodeVoucher.trim();
    if (trimmedCode.isEmpty) {
      throw ArgumentError('Kode voucher tidak boleh kosong.');
    }
    if (idPesanan <= 0) {
      throw ArgumentError('Pesanan tidak valid.');
    }

    final currentUser = _client.auth.currentUser;
    if (currentUser == null) {
      throw const AuthException('Silakan masuk terlebih dahulu.');
    }

    final inserted = await _client
        .from('penggunaan_voucher')
        .insert({
          'id_user': currentUser.id,
          'kode_voucher': trimmedCode,
          'id_pesanan': idPesanan,
          'tgl_pakai': DateTime.now().toUtc().toIso8601String(),
        })
        .select(_columns)
        .single();

    return PenggunaanVoucherModel.fromJson(inserted);
  }
}
