import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../catalog/data/models/produk_model.dart';
import '../../../catalog/data/repositories/produk_repository.dart';

class WishlistRepository {
  final SupabaseClient? _injectedClient;

  WishlistRepository({SupabaseClient? client}) : _injectedClient = client;

  SupabaseClient get _client => _injectedClient ?? SupabaseService.client;

  String? get currentUserId => _client.auth.currentUser?.id;

  Future<Set<int>> fetchFavoriteProductIds() async {
    final userId = currentUserId;
    if (userId == null) return <int>{};

    final rows = await _client
        .from('wishlist')
        .select('id_produk')
        .eq('id_user', userId);

    final ids = <int>{};
    for (final row in rows) {
      final id = (row['id_produk'] as num?)?.toInt();
      if (id != null && id > 0) {
        ids.add(id);
      }
    }
    return ids;
  }

  Future<List<ProdukModel>> fetchWishlistProducts() async {
    final userId = currentUserId;
    if (userId == null) return const [];

    final rows = await _client
        .from('wishlist')
        .select('id_wishlist, created_at, produk(${ProdukRepository.columns})')
        .eq('id_user', userId)
        .order('created_at', ascending: false);

    final products = <ProdukModel>[];
    for (final row in rows) {
      final rawProduk = row['produk'];
      if (rawProduk is Map<String, dynamic>) {
        products.add(ProdukModel.fromJson(rawProduk));
      }
    }
    return products;
  }

  Future<void> addFavorite(int idProduk) async {
    final userId = currentUserId;
    if (userId == null) {
      throw StateError('Pengguna belum masuk.');
    }

    await _client.from('wishlist').upsert(
      {
        'id_user': userId,
        'id_produk': idProduk,
      },
      onConflict: 'id_user,id_produk',
    );
  }

  Future<void> removeFavorite(int idProduk) async {
    final userId = currentUserId;
    if (userId == null) {
      throw StateError('Pengguna belum masuk.');
    }

    await _client
        .from('wishlist')
        .delete()
        .eq('id_user', userId)
        .eq('id_produk', idProduk);
  }
}
