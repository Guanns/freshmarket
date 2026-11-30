import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/supabase_service.dart';
import '../models/produk_model.dart';

class ProdukRepository {
  static final ValueNotifier<int> productsVersion = ValueNotifier<int>(0);

  static const Set<String> allowedStatuses = {
    'tersedia',
    'habis',
    'nonaktif',
  };

  final SupabaseClient? _injectedClient;

  ProdukRepository({SupabaseClient? client}) : _injectedClient = client;

  SupabaseClient get _client => _injectedClient ?? SupabaseService.client;

  static const String _columns =
      'id_produk, nama, kategori, harga, stok, gambar, status, deskripsi, '
      'sku, stok_minimum, satuan, rating_rata_rata, jumlah_ulasan, jumlah_favorit';

  static const String columns = _columns;

  static void validateProductInput({
    required String nama,
    required String kategori,
    required int harga,
    required int stok,
    required String status,
    String? gambar,
    int stokMinimum = 5,
    String satuan = 'kg',
  }) {
    if (nama.trim().isEmpty) {
      throw ArgumentError('Nama produk tidak boleh kosong.');
    }
    if (kategori.trim().isEmpty) {
      throw ArgumentError('Kategori produk tidak boleh kosong.');
    }
    if (harga < 0) {
      throw ArgumentError('Harga produk tidak boleh negatif.');
    }
    if (stok < 0) {
      throw ArgumentError('Stok produk tidak boleh negatif.');
    }
    if (stokMinimum < 0) {
      throw ArgumentError('Stok minimum tidak boleh negatif.');
    }
    if (satuan.trim().isEmpty) {
      throw ArgumentError('Satuan produk tidak boleh kosong.');
    }
    if (!allowedStatuses.contains(status.trim())) {
      throw ArgumentError(
        'Status produk harus tersedia, habis, atau nonaktif.',
      );
    }
    final trimmedImage = gambar?.trim();
    if (trimmedImage != null && trimmedImage.isNotEmpty) {
      final lower = trimmedImage.toLowerCase();
      if (!lower.startsWith('http://') && !lower.startsWith('https://')) {
        throw ArgumentError(
          'URL gambar harus diawali dengan http:// atau https://.',
        );
      }
    }
  }

  static Map<String, dynamic> _buildProductPayload({
    required String nama,
    required String kategori,
    required int harga,
    required int stok,
    required String status,
    String? gambar,
    String? deskripsi,
    String? sku,
    int stokMinimum = 5,
    String satuan = 'kg',
  }) {
    validateProductInput(
      nama: nama,
      kategori: kategori,
      harga: harga,
      stok: stok,
      status: status,
      gambar: gambar,
      stokMinimum: stokMinimum,
      satuan: satuan,
    );

    final trimmedImage = gambar?.trim();
    final trimmedDescription = deskripsi?.trim();
    final trimmedSku = sku?.trim();

    return {
      'nama': nama.trim(),
      'kategori': kategori.trim(),
      'harga': harga,
      'stok': stok,
      'gambar':
          (trimmedImage != null && trimmedImage.isNotEmpty) ? trimmedImage : null,
      'status': status.trim(),
      'deskripsi': (trimmedDescription != null && trimmedDescription.isNotEmpty)
          ? trimmedDescription
          : null,
      'sku': (trimmedSku != null && trimmedSku.isNotEmpty) ? trimmedSku : null,
      'stok_minimum': stokMinimum,
      'satuan': satuan.trim(),
    };
  }

  Future<List<ProdukModel>> fetchAvailableProducts({
    String? kategori,
    String? searchQuery,
  }) async {
    var query = _client
        .from('produk')
        .select(_columns)
        .eq('status', 'tersedia');

    final trimmedCategory = kategori?.trim();
    if (trimmedCategory != null &&
        trimmedCategory.isNotEmpty &&
        trimmedCategory != 'Semua') {
      query = query.eq('kategori', trimmedCategory);
    }

    final trimmedSearch = searchQuery?.trim();
    if (trimmedSearch != null && trimmedSearch.isNotEmpty) {
      query = query.ilike('nama', '%$trimmedSearch%');
    }

    final rows = await query.order('id_produk', ascending: false);
    return rows.map(ProdukModel.fromJson).toList();
  }

  Future<List<ProdukModel>> fetchAllProducts() async {
    final rows = await _client
        .from('produk')
        .select(_columns)
        .order('id_produk', ascending: false);
    return rows.map(ProdukModel.fromJson).toList();
  }

  Future<List<ProdukModel>> fetchCriticalStockProducts() async {
    final rows = await _client
        .from('produk')
        .select(_columns)
        .order('stok', ascending: true);
    return rows
        .map(ProdukModel.fromJson)
        .where((product) => product.isCriticalStock)
        .toList();
  }

  Future<ProdukModel> createProduct({
    required String nama,
    required String kategori,
    required int harga,
    required int stok,
    required String status,
    String? gambar,
    String? deskripsi,
    String? sku,
    int stokMinimum = 5,
    String satuan = 'kg',
  }) async {
    final payload = _buildProductPayload(
      nama: nama,
      kategori: kategori,
      harga: harga,
      stok: stok,
      status: status,
      gambar: gambar,
      deskripsi: deskripsi,
      sku: sku,
      stokMinimum: stokMinimum,
      satuan: satuan,
    );

    final inserted = await _client
        .from('produk')
        .insert(payload)
        .select(_columns)
        .single();

    productsVersion.value++;
    return ProdukModel.fromJson(inserted);
  }

  Future<ProdukModel> updateProduct({
    required int idProduk,
    required String nama,
    required String kategori,
    required int harga,
    required int stok,
    required String status,
    String? gambar,
    String? deskripsi,
    String? sku,
    int stokMinimum = 5,
    String satuan = 'kg',
  }) async {
    if (idProduk <= 0) {
      throw ArgumentError('Produk tidak valid.');
    }

    final payload = _buildProductPayload(
      nama: nama,
      kategori: kategori,
      harga: harga,
      stok: stok,
      status: status,
      gambar: gambar,
      deskripsi: deskripsi,
      sku: sku,
      stokMinimum: stokMinimum,
      satuan: satuan,
    );

    final updated = await _client
        .from('produk')
        .update(payload)
        .eq('id_produk', idProduk)
        .select(_columns)
        .single();

    productsVersion.value++;
    return ProdukModel.fromJson(updated);
  }

  Future<void> deleteProduct(int idProduk) async {
    if (idProduk <= 0) {
      throw ArgumentError('Produk tidak valid.');
    }

    await _client.from('produk').delete().eq('id_produk', idProduk);
    productsVersion.value++;
  }
}
