import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/supabase_service.dart';
import '../models/rekap_harian_model.dart';
import '../services/rekap_calculator.dart';

class RekapHarianRepository {
  final SupabaseClient? _injectedClient;

  RekapHarianRepository({SupabaseClient? client}) : _injectedClient = client;

  SupabaseClient get _client => _injectedClient ?? SupabaseService.client;

  static const String _columns =
      'id_rekap, id_kasir, nama_kasir, tanggal, total_omzet, total_diskon, '
      'total_pesanan_lunas, jumlah_selesai, jumlah_diproses, jumlah_dibatalkan, '
      'total_item_terjual, rincian_pembayaran, catatan, sudah_dibaca, '
      'dibaca_oleh, waktu_baca, created_at, updated_at';

  Future<RekapHarianModel?> fetchRekapForKasirDate({
    required String idKasir,
    required DateTime tanggal,
  }) async {
    final trimmedKasir = idKasir.trim();
    if (trimmedKasir.isEmpty) return null;

    final row = await _client
        .from('rekap_harian')
        .select(_columns)
        .eq('id_kasir', trimmedKasir)
        .eq('tanggal', RekapHarianModel.formatSqlDate(tanggal))
        .maybeSingle();

    if (row == null) return null;
    return RekapHarianModel.fromJson(row);
  }

  Future<List<RekapHarianModel>> fetchAllRekap() async {
    final rows = await _client
        .from('rekap_harian')
        .select(_columns)
        .order('tanggal', ascending: false)
        .order('updated_at', ascending: false);

    return rows.map(RekapHarianModel.fromJson).toList();
  }

  Stream<List<RekapHarianModel>> streamAllRekap() {
    return _client
        .from('rekap_harian')
        .stream(primaryKey: ['id_rekap'])
        .order('tanggal', ascending: false)
        .map((rows) {
          final parsed = rows.map(RekapHarianModel.fromJson).toList();
          parsed.sort((a, b) {
            final dateCompare = b.tanggal.compareTo(a.tanggal);
            if (dateCompare != 0) return dateCompare;
            final bTime = b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
            final aTime = a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
            return bTime.compareTo(aTime);
          });
          return parsed;
        });
  }

  Future<RekapHarianModel> submitDailyRecap({
    required String idKasir,
    required String namaKasir,
    required RekapCalculationResult summary,
    String? catatan,
  }) async {
    final trimmedKasir = idKasir.trim();
    if (trimmedKasir.isEmpty) {
      throw ArgumentError('ID kasir tidak valid.');
    }
    final trimmedName = namaKasir.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError('Nama kasir tidak boleh kosong.');
    }

    final model = RekapHarianModel(
      idRekap: 0,
      idKasir: trimmedKasir,
      namaKasir: trimmedName,
      tanggal: summary.tanggal,
      totalOmzet: summary.totalOmzet,
      totalDiskon: summary.totalDiskon,
      totalPesananLunas: summary.totalPesananLunas,
      jumlahSelesai: summary.jumlahSelesai,
      jumlahDiproses: summary.jumlahDiproses,
      jumlahDibatalkan: summary.jumlahDibatalkan,
      totalItemTerjual: summary.totalItemTerjual,
      rincianPembayaran: summary.rincianPembayaran,
      catatan: catatan,
    );

    final row = await _client
        .from('rekap_harian')
        .upsert(
          model.toUpsertPayload(),
          onConflict: 'id_kasir,tanggal',
        )
        .select(_columns)
        .single();

    return RekapHarianModel.fromJson(row);
  }

  Future<void> markAsRead({
    required int idRekap,
    required String adminUserId,
  }) async {
    if (idRekap <= 0) {
      throw ArgumentError('ID rekap tidak valid.');
    }
    final trimmedAdmin = adminUserId.trim();
    if (trimmedAdmin.isEmpty) {
      throw ArgumentError('ID admin tidak valid.');
    }

    await _client.from('rekap_harian').update({
      'sudah_dibaca': true,
      'dibaca_oleh': trimmedAdmin,
      'waktu_baca': DateTime.now().toUtc().toIso8601String(),
    }).eq('id_rekap', idRekap);
  }
}
