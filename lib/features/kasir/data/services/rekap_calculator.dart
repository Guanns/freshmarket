import '../../../orders/data/models/pesanan_model.dart';

class RekapCalculationResult {
  final DateTime tanggal;
  final int totalOmzet;
  final int totalDiskon;
  final int totalPesananLunas;
  final int jumlahSelesai;
  final int jumlahDiproses;
  final int jumlahDibatalkan;
  final int totalItemTerjual;
  final Map<String, int> rincianPembayaran;

  const RekapCalculationResult({
    required this.tanggal,
    required this.totalOmzet,
    required this.totalDiskon,
    required this.totalPesananLunas,
    required this.jumlahSelesai,
    required this.jumlahDiproses,
    required this.jumlahDibatalkan,
    required this.totalItemTerjual,
    required this.rincianPembayaran,
  });

  int get totalPesananHariIni =>
      jumlahSelesai + jumlahDiproses + jumlahDibatalkan;
}

class RekapCalculator {
  RekapCalculator._();

  static DateTime normalizeLocalDate(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  static bool isSameLocalDate(DateTime timestamp, DateTime targetDate) {
    final local = timestamp.toLocal();
    final start = DateTime(targetDate.year, targetDate.month, targetDate.day);
    final end = DateTime(
      targetDate.year,
      targetDate.month,
      targetDate.day,
      23,
      59,
      59,
      999,
      999,
    );
    return !local.isBefore(start) && !local.isAfter(end);
  }

  static RekapCalculationResult calculate({
    required List<PesananModel> orders,
    required DateTime tanggal,
  }) {
    final normalizedDate = normalizeLocalDate(tanggal);

    var totalOmzet = 0;
    var totalDiskon = 0;
    var totalPesananLunas = 0;
    var jumlahSelesai = 0;
    var jumlahDiproses = 0;
    var jumlahDibatalkan = 0;
    var totalItemTerjual = 0;
    final paymentBreakdown = <String, int>{};

    for (final order in orders) {
      if (!isSameLocalDate(order.tglPesanan, normalizedDate)) {
        continue;
      }

      final statusPesanan = order.statusPesanan.trim().toLowerCase();
      final statusPembayaran = order.statusPembayaran.trim().toLowerCase();

      if (statusPesanan == 'selesai') {
        jumlahSelesai++;
      } else if (statusPesanan == 'pending' ||
          statusPesanan == 'diproses' ||
          statusPesanan == 'dikirim') {
        jumlahDiproses++;
      } else if (statusPesanan == 'dibatalkan') {
        jumlahDibatalkan++;
      }

      if (statusPembayaran == 'lunas' && statusPesanan != 'dibatalkan') {
        totalOmzet += order.totalHarga;
        totalDiskon += order.potonganDiskon;
        totalPesananLunas++;

        for (final detail in order.detailPesanan) {
          totalItemTerjual += detail.jumlah;
        }

        final rawMethod = order.metodePembayaran?.trim();
        final methodKey =
            (rawMethod != null && rawMethod.isNotEmpty) ? rawMethod : 'Lainnya';
        paymentBreakdown[methodKey] =
            (paymentBreakdown[methodKey] ?? 0) + order.totalHarga;
      }
    }

    return RekapCalculationResult(
      tanggal: normalizedDate,
      totalOmzet: totalOmzet,
      totalDiskon: totalDiskon,
      totalPesananLunas: totalPesananLunas,
      jumlahSelesai: jumlahSelesai,
      jumlahDiproses: jumlahDiproses,
      jumlahDibatalkan: jumlahDibatalkan,
      totalItemTerjual: totalItemTerjual,
      rincianPembayaran: Map<String, int>.unmodifiable(paymentBreakdown),
    );
  }
}
