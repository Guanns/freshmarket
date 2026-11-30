import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/supabase_service.dart';
import '../models/keranjang_model.dart';

class KeranjangRepository {
  final SupabaseClient? _injectedClient;

  KeranjangRepository({SupabaseClient? client}) : _injectedClient = client;

  SupabaseClient get _client => _injectedClient ?? SupabaseService.client;

  static const String _columnsWithProduk =
      'id_keranjang, id_user, id_produk, jumlah, created_at, '
      'produk(id_produk, nama, kategori, harga, stok, gambar, status, deskripsi, sku, stok_minimum, satuan)';

  Future<List<KeranjangModel>> fetchUserCart() async {
    final currentUser = _client.auth.currentUser;
    if (currentUser == null) return const [];

    final rows = await _client
        .from('keranjang')
        .select(_columnsWithProduk)
        .eq('id_user', currentUser.id)
        .order('created_at', ascending: true);

    return rows.map(KeranjangModel.fromJson).toList();
  }

  Future<KeranjangModel> upsertCartItem({
    required int idProduk,
    required int jumlah,
  }) async {
    if (idProduk <= 0) {
      throw ArgumentError('Produk tidak valid.');
    }
    if (jumlah <= 0) {
      throw ArgumentError('Jumlah produk harus lebih dari 0.');
    }

    final currentUser = _client.auth.currentUser;
    if (currentUser == null) {
      throw const AuthException('Silakan masuk terlebih dahulu.');
    }

    final upserted = await _client
        .from('keranjang')
        .upsert(
          {
            'id_user': currentUser.id,
            'id_produk': idProduk,
            'jumlah': jumlah,
          },
          onConflict: 'id_user,id_produk',
        )
        .select(_columnsWithProduk)
        .single();

    return KeranjangModel.fromJson(upserted);
  }

  Future<void> removeCartItem(int idProduk) async {
    if (idProduk <= 0) {
      throw ArgumentError('Produk tidak valid.');
    }

    final currentUser = _client.auth.currentUser;
    if (currentUser == null) {
      throw const AuthException('Silakan masuk terlebih dahulu.');
    }

    await _client
        .from('keranjang')
        .delete()
        .eq('id_user', currentUser.id)
        .eq('id_produk', idProduk);
  }

  Future<void> clearUserCart() async {
    final currentUser = _client.auth.currentUser;
    if (currentUser == null) {
      throw const AuthException('Silakan masuk terlebih dahulu.');
    }

    await _client.from('keranjang').delete().eq('id_user', currentUser.id);
  }
}
