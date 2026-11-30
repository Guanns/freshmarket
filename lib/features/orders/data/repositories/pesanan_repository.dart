import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/supabase_service.dart';
import '../../../catalog/data/repositories/produk_repository.dart';
import '../models/pesanan_model.dart';

class OrderItemInput {
  final int idProduk;
  final int jumlah;
  final int harga;

  const OrderItemInput({
    required this.idProduk,
    required this.jumlah,
    required this.harga,
  });

  int get subtotal => jumlah * harga;
}

class PesananRepository {
  static final ValueNotifier<int> ordersVersion = ValueNotifier<int>(0);

  final SupabaseClient? _injectedClient;

  PesananRepository({SupabaseClient? client}) : _injectedClient = client;

  SupabaseClient get _client => _injectedClient ?? SupabaseService.client;

  static void validateOrderInput({
    required List<OrderItemInput> items,
    required String alamatPenerima,
    int ongkir = 0,
  }) {
    if (alamatPenerima.trim().isEmpty) {
      throw ArgumentError('Alamat penerima tidak boleh kosong.');
    }
    if (items.isEmpty) {
      throw ArgumentError('Pesanan harus memiliki minimal satu produk.');
    }
    for (final item in items) {
      if (item.idProduk <= 0) {
        throw ArgumentError('Produk tidak valid.');
      }
      if (item.jumlah <= 0) {
        throw ArgumentError('Jumlah produk harus lebih dari 0.');
      }
      if (item.harga < 0) {
        throw ArgumentError('Harga produk tidak valid.');
      }
    }
    if (ongkir < 0) {
      throw ArgumentError('Ongkos kirim tidak boleh negatif.');
    }
  }

  static const String _orderColumns =
      'id_pesanan, id_user, kode_voucher, tgl_pesanan, total_harga, '
      'status_pesanan, ongkir, alamat_penerima, no_invoice, '
      'metode_pembayaran, kode_pembayaran, status_pembayaran, batas_bayar, '
      'potongan_diskon, nama_penerima, no_hp_penerima, id_kasir, '
      'waktu_bayar, waktu_selesai';

  static const String _orderSelectWithDetails =
      '$_orderColumns, '
      'detail_pesanan(id_detail, id_pesanan, id_produk, jumlah, harga, subtotal, '
      'produk(id_produk, nama, kategori, harga, stok, gambar, status, deskripsi, sku, stok_minimum, satuan, rating_rata_rata, jumlah_ulasan))';

  Future<List<PesananModel>> fetchUserOrders() async {
    final currentUser = _client.auth.currentUser;
    if (currentUser == null) return const [];

    final rows = await _client
        .from('pesanan')
        .select(_orderSelectWithDetails)
        .eq('id_user', currentUser.id)
        .order('tgl_pesanan', ascending: false);

    return rows.map(PesananModel.fromJson).toList();
  }

  Future<List<PesananModel>> fetchAllOrders() async {
    final rows = await _client
        .from('pesanan')
        .select(_orderSelectWithDetails)
        .order('tgl_pesanan', ascending: false);

    return rows.map(PesananModel.fromJson).toList();
  }

  Future<void> updateOrderStatus({
    required int idPesanan,
    required String statusPesanan,
    String? idKasir,
  }) async {
    if (idPesanan <= 0) {
      throw ArgumentError('Pesanan tidak valid.');
    }
    final normalizedStatus = statusPesanan.trim();
    if (normalizedStatus.isEmpty) {
      throw ArgumentError('Status pesanan tidak boleh kosong.');
    }

    final payload = <String, dynamic>{
      'status_pesanan': normalizedStatus,
    };

    final trimmedKasir = idKasir?.trim();
    if (trimmedKasir != null && trimmedKasir.isNotEmpty) {
      payload['id_kasir'] = trimmedKasir;
    }
    if (normalizedStatus.toLowerCase() == 'selesai') {
      payload['waktu_selesai'] = DateTime.now().toUtc().toIso8601String();
    }

    await _client
        .from('pesanan')
        .update(payload)
        .eq('id_pesanan', idPesanan);

    ordersVersion.value++;
  }

  Future<void> rejectOrder(int idPesanan) async {
    if (idPesanan <= 0) {
      throw ArgumentError('Pesanan tidak valid.');
    }

    await _client.rpc(
      'tolak_pesanan',
      params: {'p_id_pesanan': idPesanan},
    );

    ProdukRepository.productsVersion.value++;
    ordersVersion.value++;
  }

  Future<void> markAsPaid(int idPesanan) async {
    if (idPesanan <= 0) {
      throw ArgumentError('Pesanan tidak valid.');
    }

    final updated = await _client
        .from('pesanan')
        .update({
          'status_pembayaran': 'Lunas',
          'waktu_bayar': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id_pesanan', idPesanan)
        .select('id_pesanan')
        .maybeSingle();

    if (updated == null) {
      throw StateError(
        'Status pembayaran tidak dapat diperbarui. Periksa izin UPDATE (RLS) pada tabel pesanan.',
      );
    }

    ordersVersion.value++;
  }

  Future<void> deleteOrder(int idPesanan) async {
    if (idPesanan <= 0) {
      throw ArgumentError('Pesanan tidak valid.');
    }

    final currentUser = _client.auth.currentUser;
    if (currentUser == null) {
      throw const AuthException('Silakan masuk terlebih dahulu.');
    }

    await _client
        .from('pesanan')
        .delete()
        .eq('id_pesanan', idPesanan)
        .eq('id_user', currentUser.id);

    ordersVersion.value++;
  }

  Future<void> confirmDummyPayment(PesananModel order) async {
    if (order.idPesanan <= 0) {
      throw ArgumentError('Pesanan tidak valid.');
    }
    if (order.statusPembayaran.trim().toLowerCase() == 'lunas') {
      return;
    }

    var handledByRpc = false;
    try {
      await _client.rpc(
        'confirm_order_payment',
        params: {'p_id_pesanan': order.idPesanan},
      );
      handledByRpc = true;
    } on PostgrestException catch (e) {
      // Fallback to direct table updates if RPC is not deployed yet.
      if (e.code != 'PGRST202') {
        rethrow;
      }
    }

    if (!handledByRpc) {
      final updatedOrder = await _client
          .from('pesanan')
          .update({
            'status_pembayaran': 'Lunas',
            'waktu_bayar': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id_pesanan', order.idPesanan)
          .select('id_pesanan, status_pembayaran')
          .maybeSingle();

      if (updatedOrder == null) {
        throw StateError(
          'Status pembayaran tidak dapat diperbarui menjadi Lunas. '
          'Pastikan policy UPDATE atau RPC confirm_order_payment di Supabase sudah aktif.',
        );
      }

      for (final item in order.detailPesanan) {
        final idProduk = item.idProduk;
        if (idProduk == null || item.jumlah <= 0) continue;

        final productRow = await _client
            .from('produk')
            .select('stok')
            .eq('id_produk', idProduk)
            .maybeSingle();

        if (productRow == null) continue;
        final currentStok = (productRow['stok'] as num?)?.toInt() ?? 0;
        final nextStok =
            currentStok > item.jumlah ? currentStok - item.jumlah : 0;

        await _client
            .from('produk')
            .update({
              'stok': nextStok,
              if (nextStok == 0) 'status': 'habis',
            })
            .eq('id_produk', idProduk);
      }

      final voucherCode = order.kodeVoucher?.trim().toUpperCase();
      if (voucherCode != null && voucherCode.isNotEmpty) {
        final existingUsage = await _client
            .from('penggunaan_voucher')
            .select('id_penggunaan')
            .eq('id_pesanan', order.idPesanan)
            .maybeSingle();

        if (existingUsage == null) {
          final userId = _client.auth.currentUser?.id ?? order.idUser;
          await _client.from('penggunaan_voucher').insert({
            'id_user': userId,
            'kode_voucher': voucherCode,
            'id_pesanan': order.idPesanan,
            'tgl_pakai': DateTime.now().toUtc().toIso8601String(),
          });

          final voucherRow = await _client
              .from('voucher')
              .select('kuota_terpakai')
              .eq('kode_voucher', voucherCode)
              .maybeSingle();

          if (voucherRow != null) {
            final used = (voucherRow['kuota_terpakai'] as num?)?.toInt() ?? 0;
            await _client
                .from('voucher')
                .update({'kuota_terpakai': used + 1})
                .eq('kode_voucher', voucherCode);
          }
        }
      }
    }

    ProdukRepository.productsVersion.value++;
    ordersVersion.value++;
  }

  Future<PesananModel> createOrder({
    required List<OrderItemInput> items,
    required String alamatPenerima,
    int ongkir = 0,
    String? kodeVoucher,
    int discount = 0,
    String? noInvoice,
    String? metodePembayaran,
    String? kodePembayaran,
    String? statusPembayaran,
    DateTime? batasBayar,
    String? namaPenerima,
    String? noHpPenerima,
  }) async {
    validateOrderInput(
      items: items,
      alamatPenerima: alamatPenerima,
      ongkir: ongkir,
    );

    final currentUser = _client.auth.currentUser;
    if (currentUser == null) {
      throw const AuthException(
        'Silakan masuk terlebih dahulu untuk membuat pesanan.',
      );
    }

    final itemsSubtotal = items.fold<int>(
      0,
      (sum, item) => sum + item.subtotal,
    );
    final safeDiscount = discount.clamp(0, itemsSubtotal);
    final totalHarga = (itemsSubtotal - safeDiscount) + ongkir;
    final trimmedVoucher = kodeVoucher?.trim().toUpperCase();
    final trimmedNoInvoice = noInvoice?.trim();
    final trimmedMetode = metodePembayaran?.trim();
    final trimmedKodeBayar = kodePembayaran?.trim();
    final trimmedStatusBayar = statusPembayaran?.trim();
    final trimmedNamaPenerima = namaPenerima?.trim();
    final trimmedNoHpPenerima = noHpPenerima?.trim();

    final pesananPayload = <String, dynamic>{
      'id_user': currentUser.id,
      if (trimmedVoucher != null && trimmedVoucher.isNotEmpty)
        'kode_voucher': trimmedVoucher,
      'tgl_pesanan': DateTime.now().toUtc().toIso8601String(),
      'total_harga': totalHarga,
      'status_pesanan': 'pending',
      'ongkir': ongkir,
      'alamat_penerima': alamatPenerima.trim(),
      'potongan_diskon': safeDiscount,
      if (trimmedNoInvoice != null && trimmedNoInvoice.isNotEmpty)
        'no_invoice': trimmedNoInvoice,
      if (trimmedMetode != null && trimmedMetode.isNotEmpty)
        'metode_pembayaran': trimmedMetode,
      if (trimmedKodeBayar != null && trimmedKodeBayar.isNotEmpty)
        'kode_pembayaran': trimmedKodeBayar,
      'status_pembayaran':
          (trimmedStatusBayar != null && trimmedStatusBayar.isNotEmpty)
              ? trimmedStatusBayar
              : 'Belum Bayar',
      if (batasBayar != null) 'batas_bayar': batasBayar.toUtc().toIso8601String(),
      if (trimmedNamaPenerima != null && trimmedNamaPenerima.isNotEmpty)
        'nama_penerima': trimmedNamaPenerima,
      if (trimmedNoHpPenerima != null && trimmedNoHpPenerima.isNotEmpty)
        'no_hp_penerima': trimmedNoHpPenerima,
    };

    final insertedPesanan = await _client
        .from('pesanan')
        .insert(pesananPayload)
        .select(_orderColumns)
        .single();

    final idPesanan = (insertedPesanan['id_pesanan'] as num).toInt();

    final detailPayloads = items
        .map(
          (item) => {
            'id_pesanan': idPesanan,
            'id_produk': item.idProduk,
            'jumlah': item.jumlah,
            'harga': item.harga,
            'subtotal': item.subtotal,
          },
        )
        .toList();

    final insertedDetails = await _client
        .from('detail_pesanan')
        .insert(detailPayloads)
        .select('id_detail, id_pesanan, id_produk, jumlah, harga, subtotal');

    if (trimmedVoucher != null && trimmedVoucher.isNotEmpty) {
      var appliedByRpc = false;
      try {
        await _client.rpc(
          'apply_voucher_on_order',
          params: {
            'p_id_pesanan': idPesanan,
            'p_kode_voucher': trimmedVoucher,
          },
        );
        appliedByRpc = true;
      } on PostgrestException catch (e) {
        if (e.code != 'PGRST202') {
          rethrow;
        }
      }

      if (!appliedByRpc) {
        await _client.from('penggunaan_voucher').insert({
          'id_user': currentUser.id,
          'kode_voucher': trimmedVoucher,
          'id_pesanan': idPesanan,
          'tgl_pakai': DateTime.now().toUtc().toIso8601String(),
        });

        final voucherRow = await _client
            .from('voucher')
            .select('kuota_terpakai')
            .eq('kode_voucher', trimmedVoucher)
            .maybeSingle();

        if (voucherRow != null) {
          final used = (voucherRow['kuota_terpakai'] as num?)?.toInt() ?? 0;
          await _client
              .from('voucher')
              .update({'kuota_terpakai': used + 1})
              .eq('kode_voucher', trimmedVoucher);
        }
      }
    }

    ordersVersion.value++;

    return PesananModel.fromJson({
      ...insertedPesanan,
      'detail_pesanan': insertedDetails,
    });
  }
}
