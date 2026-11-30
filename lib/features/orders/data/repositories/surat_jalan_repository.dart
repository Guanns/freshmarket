import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/supabase_service.dart';
import '../models/surat_jalan_model.dart';

class SuratJalanRepository {
  final SupabaseClient? _injectedClient;

  SuratJalanRepository({SupabaseClient? client}) : _injectedClient = client;

  SupabaseClient get _client => _injectedClient ?? SupabaseService.client;

  static const String _columns =
      'id_surat_jalan, no_surat_jalan, id_pesanan, id_kasir, nama_kurir, '
      'tgl_kirim, catatan';

  Future<SuratJalanModel?> fetchByOrderId(int idPesanan) async {
    if (idPesanan <= 0) return null;

    final data = await _client
        .from('surat_jalan')
        .select(_columns)
        .eq('id_pesanan', idPesanan)
        .maybeSingle();

    if (data == null) return null;
    return SuratJalanModel.fromJson(data);
  }

  Future<SuratJalanModel> createSuratJalan({
    required String noSuratJalan,
    required int idPesanan,
    String? namaKurir,
    String? catatan,
  }) async {
    final trimmedNo = noSuratJalan.trim();
    if (trimmedNo.isEmpty) {
      throw ArgumentError('Nomor surat jalan tidak boleh kosong.');
    }
    if (idPesanan <= 0) {
      throw ArgumentError('Pesanan tidak valid.');
    }

    final currentUser = _client.auth.currentUser;
    if (currentUser == null) {
      throw const AuthException('Silakan masuk terlebih dahulu.');
    }

    final trimmedKurir = namaKurir?.trim();
    final trimmedCatatan = catatan?.trim();

    final inserted = await _client
        .from('surat_jalan')
        .insert({
          'no_surat_jalan': trimmedNo,
          'id_pesanan': idPesanan,
          'id_kasir': currentUser.id,
          'nama_kurir': (trimmedKurir != null && trimmedKurir.isNotEmpty)
              ? trimmedKurir
              : null,
          'tgl_kirim': DateTime.now().toUtc().toIso8601String(),
          'catatan': (trimmedCatatan != null && trimmedCatatan.isNotEmpty)
              ? trimmedCatatan
              : null,
        })
        .select(_columns)
        .single();

    return SuratJalanModel.fromJson(inserted);
  }
}
