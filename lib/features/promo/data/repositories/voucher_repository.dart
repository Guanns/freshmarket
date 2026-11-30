import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/supabase_service.dart';
import '../models/voucher_model.dart';

class VoucherRepository {
  static const Set<String> allowedDiscountTypes = {'persen', 'nominal'};
  static const Set<String> allowedStatuses = {'aktif', 'nonaktif'};

  final SupabaseClient? _injectedClient;

  VoucherRepository({SupabaseClient? client}) : _injectedClient = client;

  SupabaseClient get _client => _injectedClient ?? SupabaseService.client;

  static const String _columns =
      'kode_voucher, deskripsi, diskon, jenis_diskon, tgl_exp, status_voucher, '
      'min_belanja, kuota, kuota_terpakai, maks_diskon';

  static Map<String, dynamic> _buildVoucherPayload({
    required String kodeVoucher,
    String? deskripsi,
    required int diskon,
    required String jenisDiskon,
    required DateTime tglExp,
    required String statusVoucher,
    required int minBelanja,
    required int kuota,
    int? kuotaTerpakai,
    int? maksDiskon,
  }) {
    final trimmedCode = kodeVoucher.trim().toUpperCase();
    if (trimmedCode.isEmpty) {
      throw ArgumentError('Kode voucher tidak boleh kosong.');
    }
    final normalizedType = jenisDiskon.trim();
    if (!allowedDiscountTypes.contains(normalizedType)) {
      throw ArgumentError('Jenis diskon harus persen atau nominal.');
    }
    if (diskon <= 0) {
      throw ArgumentError('Nilai diskon harus lebih dari 0.');
    }
    if (normalizedType == 'persen' && diskon > 100) {
      throw ArgumentError('Diskon persen tidak boleh lebih dari 100%.');
    }
    final normalizedStatus = statusVoucher.trim();
    if (!allowedStatuses.contains(normalizedStatus)) {
      throw ArgumentError('Status voucher harus aktif atau nonaktif.');
    }
    if (minBelanja < 0) {
      throw ArgumentError('Minimum belanja tidak boleh negatif.');
    }
    if (kuota < 0) {
      throw ArgumentError('Kuota voucher tidak boleh negatif.');
    }
    if (kuotaTerpakai != null && kuotaTerpakai < 0) {
      throw ArgumentError('Kuota terpakai tidak boleh negatif.');
    }
    if (maksDiskon != null && maksDiskon < 0) {
      throw ArgumentError('Maksimum diskon tidak boleh negatif.');
    }

    final trimmedDescription = deskripsi?.trim();
    return {
      'kode_voucher': trimmedCode,
      'deskripsi': (trimmedDescription != null && trimmedDescription.isNotEmpty)
          ? trimmedDescription
          : null,
      'diskon': diskon,
      'jenis_diskon': normalizedType,
      'tgl_exp': tglExp.toUtc().toIso8601String(),
      'status_voucher': normalizedStatus,
      'min_belanja': minBelanja,
      'kuota': kuota,
      'kuota_terpakai': ?kuotaTerpakai,
      'maks_diskon': maksDiskon,
    };
  }

  Future<List<VoucherModel>> fetchActiveVouchers() async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final rows = await _client
        .from('voucher')
        .select(_columns)
        .eq('status_voucher', 'aktif')
        .gt('tgl_exp', nowIso)
        .order('tgl_exp', ascending: true);

    return rows.map(VoucherModel.fromJson).toList();
  }

  Future<VoucherModel?> fetchActiveVoucherByCode(String kodeVoucher) async {
    final trimmedCode = kodeVoucher.trim().toUpperCase();
    if (trimmedCode.isEmpty) return null;

    final nowIso = DateTime.now().toUtc().toIso8601String();
    final data = await _client
        .from('voucher')
        .select(_columns)
        .eq('kode_voucher', trimmedCode)
        .eq('status_voucher', 'aktif')
        .gt('tgl_exp', nowIso)
        .maybeSingle();

    if (data == null) return null;
    return VoucherModel.fromJson(data);
  }

  Future<List<VoucherModel>> fetchAllVouchers() async {
    final rows = await _client
        .from('voucher')
        .select(_columns)
        .order('tgl_exp', ascending: false);

    return rows.map(VoucherModel.fromJson).toList();
  }

  Future<VoucherModel> createVoucher({
    required String kodeVoucher,
    String? deskripsi,
    required int diskon,
    required String jenisDiskon,
    required DateTime tglExp,
    String statusVoucher = 'aktif',
    int minBelanja = 0,
    int kuota = 0,
    int kuotaTerpakai = 0,
    int? maksDiskon,
  }) async {
    final payload = _buildVoucherPayload(
      kodeVoucher: kodeVoucher,
      deskripsi: deskripsi,
      diskon: diskon,
      jenisDiskon: jenisDiskon,
      tglExp: tglExp,
      statusVoucher: statusVoucher,
      minBelanja: minBelanja,
      kuota: kuota,
      kuotaTerpakai: kuotaTerpakai,
      maksDiskon: maksDiskon,
    );

    final inserted = await _client
        .from('voucher')
        .insert(payload)
        .select(_columns)
        .single();

    return VoucherModel.fromJson(inserted);
  }

  Future<VoucherModel> updateVoucher({
    required String kodeVoucher,
    String? deskripsi,
    required int diskon,
    required String jenisDiskon,
    required DateTime tglExp,
    required String statusVoucher,
    int minBelanja = 0,
    int kuota = 0,
    int? kuotaTerpakai,
    int? maksDiskon,
  }) async {
    final payload = _buildVoucherPayload(
      kodeVoucher: kodeVoucher,
      deskripsi: deskripsi,
      diskon: diskon,
      jenisDiskon: jenisDiskon,
      tglExp: tglExp,
      statusVoucher: statusVoucher,
      minBelanja: minBelanja,
      kuota: kuota,
      kuotaTerpakai: kuotaTerpakai,
      maksDiskon: maksDiskon,
    )..remove('kode_voucher');

    final updated = await _client
        .from('voucher')
        .update(payload)
        .eq('kode_voucher', kodeVoucher.trim().toUpperCase())
        .select(_columns)
        .single();

    return VoucherModel.fromJson(updated);
  }

  Future<void> deleteVoucher(String kodeVoucher) async {
    final trimmedCode = kodeVoucher.trim().toUpperCase();
    if (trimmedCode.isEmpty) {
      throw ArgumentError('Kode voucher tidak boleh kosong.');
    }

    await _client.from('voucher').delete().eq('kode_voucher', trimmedCode);
  }

  /// Returns `true` if hard-deleted, `false` if soft-deactivated (`nonaktif`).
  Future<bool> smartDeleteVoucher(String kodeVoucher) async {
    final trimmedCode = kodeVoucher.trim().toUpperCase();
    if (trimmedCode.isEmpty) {
      throw ArgumentError('Kode voucher tidak boleh kosong.');
    }

    final usedInLog = await _client
        .from('penggunaan_voucher')
        .select('id_penggunaan')
        .eq('kode_voucher', trimmedCode)
        .limit(1)
        .maybeSingle();

    final usedInOrder = await _client
        .from('pesanan')
        .select('id_pesanan')
        .eq('kode_voucher', trimmedCode)
        .limit(1)
        .maybeSingle();

    if (usedInLog != null || usedInOrder != null) {
      await _client
          .from('voucher')
          .update({'status_voucher': 'nonaktif'})
          .eq('kode_voucher', trimmedCode);
      return false;
    }

    await _client.from('voucher').delete().eq('kode_voucher', trimmedCode);
    return true;
  }

  Future<VoucherModel> incrementUsage(String kodeVoucher) async {
    final trimmedCode = kodeVoucher.trim().toUpperCase();
    if (trimmedCode.isEmpty) {
      throw ArgumentError('Kode voucher tidak boleh kosong.');
    }

    final existing = await _client
        .from('voucher')
        .select(_columns)
        .eq('kode_voucher', trimmedCode)
        .single();

    final currentUsed = (existing['kuota_terpakai'] as num?)?.toInt() ?? 0;
    final updated = await _client
        .from('voucher')
        .update({'kuota_terpakai': currentUsed + 1})
        .eq('kode_voucher', trimmedCode)
        .select(_columns)
        .single();

    return VoucherModel.fromJson(updated);
  }
}
