import 'dart:convert';

class RekapHarianModel {
  final int idRekap;
  final String idKasir;
  final String namaKasir;
  final DateTime tanggal;
  final int totalOmzet;
  final int totalDiskon;
  final int totalPesananLunas;
  final int jumlahSelesai;
  final int jumlahDiproses;
  final int jumlahDibatalkan;
  final int totalItemTerjual;
  final Map<String, int> rincianPembayaran;
  final String? catatan;
  final bool sudahDibaca;
  final String? dibacaOleh;
  final DateTime? waktuBaca;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const RekapHarianModel({
    required this.idRekap,
    required this.idKasir,
    required this.namaKasir,
    required this.tanggal,
    required this.totalOmzet,
    required this.totalDiskon,
    required this.totalPesananLunas,
    required this.jumlahSelesai,
    required this.jumlahDiproses,
    required this.jumlahDibatalkan,
    required this.totalItemTerjual,
    required this.rincianPembayaran,
    this.catatan,
    this.sudahDibaca = false,
    this.dibacaOleh,
    this.waktuBaca,
    this.createdAt,
    this.updatedAt,
  });

  static String formatSqlDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  static DateTime parseSqlDate(dynamic raw) {
    final text = raw?.toString().trim() ?? '';
    if (text.length >= 10) {
      final datePart = text.substring(0, 10);
      final parts = datePart.split('-');
      if (parts.length == 3) {
        final year = int.tryParse(parts[0]);
        final month = int.tryParse(parts[1]);
        final day = int.tryParse(parts[2]);
        if (year != null && month != null && day != null) {
          return DateTime(year, month, day);
        }
      }
    }
    final parsed = DateTime.tryParse(text);
    if (parsed != null) {
      final local = parsed.toLocal();
      return DateTime(local.year, local.month, local.day);
    }
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  static Map<String, int> parsePaymentBreakdown(dynamic raw) {
    Map<String, dynamic>? source;
    if (raw is Map<String, dynamic>) {
      source = raw;
    } else if (raw is Map) {
      source = Map<String, dynamic>.from(raw);
    } else if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          source = Map<String, dynamic>.from(decoded);
        }
      } catch (_) {
        source = null;
      }
    }

    if (source == null || source.isEmpty) {
      return const {};
    }

    final result = <String, int>{};
    for (final entry in source.entries) {
      final key = entry.key.trim();
      if (key.isEmpty) continue;
      final value = (entry.value as num?)?.toInt() ??
          int.tryParse(entry.value?.toString() ?? '') ??
          0;
      result[key] = value;
    }
    return Map<String, int>.unmodifiable(result);
  }

  factory RekapHarianModel.fromJson(Map<String, dynamic> json) {
    final rawCatatan = json['catatan']?.toString().trim();
    return RekapHarianModel(
      idRekap: (json['id_rekap'] as num?)?.toInt() ?? 0,
      idKasir: json['id_kasir']?.toString() ?? '',
      namaKasir: json['nama_kasir']?.toString() ?? 'Kasir',
      tanggal: parseSqlDate(json['tanggal']),
      totalOmzet: (json['total_omzet'] as num?)?.toInt() ?? 0,
      totalDiskon: (json['total_diskon'] as num?)?.toInt() ?? 0,
      totalPesananLunas: (json['total_pesanan_lunas'] as num?)?.toInt() ?? 0,
      jumlahSelesai: (json['jumlah_selesai'] as num?)?.toInt() ?? 0,
      jumlahDiproses: (json['jumlah_diproses'] as num?)?.toInt() ?? 0,
      jumlahDibatalkan: (json['jumlah_dibatalkan'] as num?)?.toInt() ?? 0,
      totalItemTerjual: (json['total_item_terjual'] as num?)?.toInt() ?? 0,
      rincianPembayaran: parsePaymentBreakdown(json['rincian_pembayaran']),
      catatan: (rawCatatan != null && rawCatatan.isNotEmpty) ? rawCatatan : null,
      sudahDibaca: json['sudah_dibaca'] == true,
      dibacaOleh: json['dibaca_oleh']?.toString(),
      waktuBaca: json['waktu_baca'] != null
          ? DateTime.tryParse(json['waktu_baca'].toString())
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString())
          : null,
    );
  }

  Map<String, dynamic> toUpsertPayload({DateTime? nowUtc}) {
    final timestamp = (nowUtc ?? DateTime.now().toUtc()).toIso8601String();
    final trimmedCatatan = catatan?.trim();
    return {
      'id_kasir': idKasir,
      'nama_kasir': namaKasir,
      'tanggal': formatSqlDate(tanggal),
      'total_omzet': totalOmzet,
      'total_diskon': totalDiskon,
      'total_pesanan_lunas': totalPesananLunas,
      'jumlah_selesai': jumlahSelesai,
      'jumlah_diproses': jumlahDiproses,
      'jumlah_dibatalkan': jumlahDibatalkan,
      'total_item_terjual': totalItemTerjual,
      'rincian_pembayaran': rincianPembayaran,
      'catatan':
          (trimmedCatatan != null && trimmedCatatan.isNotEmpty) ? trimmedCatatan : null,
      'sudah_dibaca': false,
      'dibaca_oleh': null,
      'waktu_baca': null,
      'updated_at': timestamp,
    };
  }
}
