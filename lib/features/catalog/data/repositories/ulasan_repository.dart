import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/supabase_service.dart';
import '../models/ulasan_model.dart';
import 'produk_repository.dart';

class UlasanRepository {
  static final ValueNotifier<int> reviewsVersion = ValueNotifier<int>(0);

  final SupabaseClient? _injectedClient;

  UlasanRepository({SupabaseClient? client}) : _injectedClient = client;

  SupabaseClient get _client => _injectedClient ?? SupabaseService.client;

  static const String _baseColumns =
      'id_ulasan, id_produk, id_user, id_pesanan, rating, komentar, '
      'balasan_admin, tgl_ulasan, tgl_balasan, updated_at';

  static void validateReviewInput({
    required int idProduk,
    required int idPesanan,
    required int rating,
    required String komentar,
  }) {
    if (idProduk <= 0) {
      throw ArgumentError('Produk tidak valid.');
    }
    if (idPesanan <= 0) {
      throw ArgumentError('Pesanan tidak valid.');
    }
    if (rating < 1 || rating > 5) {
      throw ArgumentError('Rating harus antara 1 sampai 5 bintang.');
    }
    if (komentar.trim().isEmpty) {
      throw ArgumentError('Komentar ulasan tidak boleh kosong.');
    }
  }

  static void validateReplyInput(String balasanAdmin) {
    if (balasanAdmin.trim().isEmpty) {
      throw ArgumentError('Balasan admin tidak boleh kosong.');
    }
  }

  Future<List<UlasanModel>> fetchReviewsByProduct(int idProduk) async {
    if (idProduk <= 0) return const [];
    final rows = await _client
        .from('ulasan')
        .select('$_baseColumns, users(nama)')
        .eq('id_produk', idProduk)
        .order('tgl_ulasan', ascending: false);

    return rows.map(UlasanModel.fromJson).toList();
  }

  Future<List<UlasanModel>> fetchAllReviewsForAdmin() async {
    final rows = await _client
        .from('ulasan')
        .select('$_baseColumns, users(nama), produk(nama, gambar)')
        .order('tgl_ulasan', ascending: false);

    return rows.map(UlasanModel.fromJson).toList();
  }

  /// Returns an eligible completed order ID (`status_pesanan = 'selesai'`)
  /// for the current user that contains [idProduk], or `null` if not eligible.
  Future<int?> fetchCompletedOrderIdForProduct(int idProduk) async {
    final currentUser = _client.auth.currentUser;
    if (currentUser == null || idProduk <= 0) return null;

    final rows = await _client
        .from('pesanan')
        .select('id_pesanan, detail_pesanan!inner(id_produk)')
        .eq('id_user', currentUser.id)
        .eq('status_pesanan', 'selesai')
        .eq('detail_pesanan.id_produk', idProduk)
        .order('tgl_pesanan', ascending: false)
        .limit(1);

    if (rows.isEmpty) return null;
    return (rows.first['id_pesanan'] as num?)?.toInt();
  }

  Future<UlasanModel?> fetchUserReviewForProduct(int idProduk) async {
    final currentUser = _client.auth.currentUser;
    if (currentUser == null || idProduk <= 0) return null;

    final rows = await _client
        .from('ulasan')
        .select('$_baseColumns, users(nama)')
        .eq('id_user', currentUser.id)
        .eq('id_produk', idProduk)
        .limit(1);

    if (rows.isEmpty) return null;
    return UlasanModel.fromJson(rows.first);
  }

  /// Fetches all reviews written by the current user, keyed by `idProduk`.
  Future<Map<int, UlasanModel>> fetchUserReviewsMap() async {
    final currentUser = _client.auth.currentUser;
    if (currentUser == null) return const {};

    final rows = await _client
        .from('ulasan')
        .select(_baseColumns)
        .eq('id_user', currentUser.id);

    final map = <int, UlasanModel>{};
    for (final row in rows) {
      final review = UlasanModel.fromJson(row);
      if (review.idProduk > 0) {
        map[review.idProduk] = review;
      }
    }
    return map;
  }

  Future<void> submitOrUpdateReview({
    required int idProduk,
    required int idPesanan,
    required int rating,
    required String komentar,
    int? existingIdUlasan,
  }) async {
    final currentUser = _client.auth.currentUser;
    if (currentUser == null) {
      throw StateError('Silakan masuk terlebih dahulu untuk memberi ulasan.');
    }

    validateReviewInput(
      idProduk: idProduk,
      idPesanan: idPesanan,
      rating: rating,
      komentar: komentar,
    );

    final nowIso = DateTime.now().toUtc().toIso8601String();
    final trimmedComment = komentar.trim();

    if (existingIdUlasan != null && existingIdUlasan > 0) {
      await _client
          .from('ulasan')
          .update({
            'rating': rating,
            'komentar': trimmedComment,
            'updated_at': nowIso,
          })
          .eq('id_ulasan', existingIdUlasan)
          .eq('id_user', currentUser.id);
    } else {
      await _client.from('ulasan').insert({
        'id_produk': idProduk,
        'id_user': currentUser.id,
        'id_pesanan': idPesanan,
        'rating': rating,
        'komentar': trimmedComment,
        'tgl_ulasan': nowIso,
        'updated_at': nowIso,
      });
    }

    reviewsVersion.value++;
    ProdukRepository.productsVersion.value++;
  }

  Future<void> replyToReview({
    required int idUlasan,
    required String balasanAdmin,
  }) async {
    if (idUlasan <= 0) {
      throw ArgumentError('Ulasan tidak valid.');
    }
    validateReplyInput(balasanAdmin);

    final nowIso = DateTime.now().toUtc().toIso8601String();
    await _client.from('ulasan').update({
      'balasan_admin': balasanAdmin.trim(),
      'tgl_balasan': nowIso,
      'updated_at': nowIso,
    }).eq('id_ulasan', idUlasan);

    reviewsVersion.value++;
  }

  Future<void> deleteReview(int idUlasan) async {
    if (idUlasan <= 0) {
      throw ArgumentError('Ulasan tidak valid.');
    }

    await _client.from('ulasan').delete().eq('id_ulasan', idUlasan);
    reviewsVersion.value++;
    ProdukRepository.productsVersion.value++;
  }
}
