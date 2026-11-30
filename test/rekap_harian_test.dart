import 'package:flutter_test/flutter_test.dart';
import 'package:freshmarket_mobile/features/kasir/data/models/rekap_harian_model.dart';
import 'package:freshmarket_mobile/features/kasir/data/services/rekap_calculator.dart';
import 'package:freshmarket_mobile/features/orders/data/models/detail_pesanan_model.dart';
import 'package:freshmarket_mobile/features/orders/data/models/pesanan_model.dart';

PesananModel _buildOrder({
  required int id,
  required DateTime tglPesanan,
  required int totalHarga,
  int potonganDiskon = 0,
  String statusPesanan = 'selesai',
  String statusPembayaran = 'Lunas',
  String? metodePembayaran = 'QRIS',
  List<int> quantities = const [1],
}) {
  return PesananModel(
    idPesanan: id,
    idUser: 'user-1',
    tglPesanan: tglPesanan,
    totalHarga: totalHarga,
    potonganDiskon: potonganDiskon,
    statusPesanan: statusPesanan,
    statusPembayaran: statusPembayaran,
    metodePembayaran: metodePembayaran,
    ongkir: 0,
    alamatPenerima: 'Jl. Test',
    detailPesanan: [
      for (var i = 0; i < quantities.length; i++)
        DetailPesananModel(
          idDetail: i + 1,
          idPesanan: id,
          idProduk: i + 1,
          jumlah: quantities[i],
          harga: 10000,
          subtotal: quantities[i] * 10000,
        ),
    ],
  );
}

void main() {
  group('RekapCalculator', () {
    test('aggregates paid non-cancelled orders for target local date', () {
      final targetDate = DateTime(2026, 11, 30);
      final orders = [
        // Included paid & completed
        _buildOrder(
          id: 1,
          tglPesanan: DateTime(2026, 11, 30, 8, 15),
          totalHarga: 50000,
          potonganDiskon: 5000,
          statusPesanan: 'selesai',
          statusPembayaran: 'Lunas',
          metodePembayaran: 'QRIS',
          quantities: [2, 1],
        ),
        // Included paid & active (diproses)
        _buildOrder(
          id: 2,
          tglPesanan: DateTime(2026, 11, 30, 14, 30),
          totalHarga: 30000,
          potonganDiskon: 0,
          statusPesanan: 'diproses',
          statusPembayaran: 'lunas',
          metodePembayaran: 'Transfer Bank',
          quantities: [3],
        ),
        // Unpaid pending order: counted in jumlahDiproses, excluded from omzet
        _buildOrder(
          id: 3,
          tglPesanan: DateTime(2026, 11, 30, 16, 0),
          totalHarga: 25000,
          potonganDiskon: 2000,
          statusPesanan: 'pending',
          statusPembayaran: 'Belum Bayar',
          metodePembayaran: 'COD',
          quantities: [4],
        ),
        // Cancelled order even if marked Lunas: counted in jumlahDibatalkan, excluded from omzet
        _buildOrder(
          id: 4,
          tglPesanan: DateTime(2026, 11, 30, 23, 59, 59),
          totalHarga: 40000,
          potonganDiskon: 1000,
          statusPesanan: 'dibatalkan',
          statusPembayaran: 'Lunas',
          metodePembayaran: 'QRIS',
          quantities: [5],
        ),
        // Different local date: completely ignored
        _buildOrder(
          id: 5,
          tglPesanan: DateTime(2026, 11, 29, 23, 59, 59),
          totalHarga: 99000,
          statusPesanan: 'selesai',
          statusPembayaran: 'Lunas',
          metodePembayaran: 'QRIS',
          quantities: [10],
        ),
      ];

      final result = RekapCalculator.calculate(
        orders: orders,
        tanggal: targetDate,
      );

      expect(result.tanggal, DateTime(2026, 11, 30));
      expect(result.totalOmzet, 80000);
      expect(result.totalDiskon, 5000);
      expect(result.totalPesananLunas, 2);
      expect(result.totalItemTerjual, 6);
      expect(result.jumlahSelesai, 1);
      expect(result.jumlahDiproses, 2);
      expect(result.jumlahDibatalkan, 1);
      expect(result.rincianPembayaran, {
        'QRIS': 50000,
        'Transfer Bank': 30000,
      });
    });

    test('falls back to Lainnya when metodePembayaran is null or blank', () {
      final targetDate = DateTime(2026, 11, 30);
      final orders = [
        _buildOrder(
          id: 1,
          tglPesanan: DateTime(2026, 11, 30, 10, 0),
          totalHarga: 20000,
          statusPesanan: 'dikirim',
          statusPembayaran: 'Lunas',
          metodePembayaran: '   ',
          quantities: [1],
        ),
      ];

      final result = RekapCalculator.calculate(
        orders: orders,
        tanggal: targetDate,
      );

      expect(result.rincianPembayaran, {'Lainnya': 20000});
      expect(result.jumlahDiproses, 1);
    });
  });

  group('RekapHarianModel', () {
    test('parses JSON and builds upsert payload resetting read status', () {
      final model = RekapHarianModel.fromJson({
        'id_rekap': 12,
        'id_kasir': 'kasir-uuid',
        'nama_kasir': 'Budi Kasir',
        'tanggal': '2026-11-30',
        'total_omzet': 150000,
        'total_diskon': 10000,
        'total_pesanan_lunas': 3,
        'jumlah_selesai': 2,
        'jumlah_diproses': 1,
        'jumlah_dibatalkan': 0,
        'total_item_terjual': 7,
        'rincian_pembayaran': {'QRIS': 100000, 'Tunai': 50000},
        'catatan': 'Shift pagi lancar',
        'sudah_dibaca': true,
        'dibaca_oleh': 'admin-uuid',
        'waktu_baca': '2026-11-30T10:00:00.000Z',
      });

      expect(model.idRekap, 12);
      expect(model.tanggal, DateTime(2026, 11, 30));
      expect(model.rincianPembayaran, {'QRIS': 100000, 'Tunai': 50000});
      expect(model.sudahDibaca, isTrue);

      final payload = model.toUpsertPayload(
        nowUtc: DateTime.utc(2026, 11, 30, 12, 0),
      );
      expect(payload['tanggal'], '2026-11-30');
      expect(payload['sudah_dibaca'], isFalse);
      expect(payload['dibaca_oleh'], isNull);
      expect(payload['waktu_baca'], isNull);
      expect(payload['updated_at'], '2026-11-30T12:00:00.000Z');
    });
  });
}
