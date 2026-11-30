import 'detail_pesanan_model.dart';

class PesananModel {
  final int idPesanan;
  final String idUser;
  final String? kodeVoucher;
  final DateTime tglPesanan;
  final int totalHarga;
  final String statusPesanan;
  final int ongkir;
  final String alamatPenerima;
  final String? noInvoice;
  final String? metodePembayaran;
  final String? kodePembayaran;
  final String statusPembayaran;
  final DateTime? batasBayar;
  final int potonganDiskon;
  final String? namaPenerima;
  final String? noHpPenerima;
  final String? idKasir;
  final DateTime? waktuBayar;
  final DateTime? waktuSelesai;
  final List<DetailPesananModel> detailPesanan;

  const PesananModel({
    required this.idPesanan,
    required this.idUser,
    this.kodeVoucher,
    required this.tglPesanan,
    required this.totalHarga,
    required this.statusPesanan,
    required this.ongkir,
    required this.alamatPenerima,
    this.noInvoice,
    this.metodePembayaran,
    this.kodePembayaran,
    this.statusPembayaran = 'Belum Bayar',
    this.batasBayar,
    this.potonganDiskon = 0,
    this.namaPenerima,
    this.noHpPenerima,
    this.idKasir,
    this.waktuBayar,
    this.waktuSelesai,
    this.detailPesanan = const [],
  });

  factory PesananModel.fromJson(Map<String, dynamic> json) {
    final rawDetails = json['detail_pesanan'];
    final parsedDetails = rawDetails is List
        ? rawDetails
            .whereType<Map<String, dynamic>>()
            .map(DetailPesananModel.fromJson)
            .toList()
        : const <DetailPesananModel>[];

    final rawStatusPembayaran = json['status_pembayaran']?.toString().trim();

    return PesananModel(
      idPesanan: (json['id_pesanan'] as num?)?.toInt() ?? 0,
      idUser: json['id_user']?.toString() ?? '',
      kodeVoucher: json['kode_voucher']?.toString(),
      tglPesanan: DateTime.tryParse(json['tgl_pesanan']?.toString() ?? '') ??
          DateTime.now(),
      totalHarga: (json['total_harga'] as num?)?.toInt() ?? 0,
      statusPesanan: json['status_pesanan']?.toString() ?? 'pending',
      ongkir: (json['ongkir'] as num?)?.toInt() ?? 0,
      alamatPenerima: json['alamat_penerima']?.toString() ?? '',
      noInvoice: json['no_invoice']?.toString(),
      metodePembayaran: json['metode_pembayaran']?.toString(),
      kodePembayaran: json['kode_pembayaran']?.toString(),
      statusPembayaran:
          (rawStatusPembayaran != null && rawStatusPembayaran.isNotEmpty)
              ? rawStatusPembayaran
              : 'Belum Bayar',
      batasBayar: json['batas_bayar'] != null
          ? DateTime.tryParse(json['batas_bayar'].toString())
          : null,
      potonganDiskon: (json['potongan_diskon'] as num?)?.toInt() ?? 0,
      namaPenerima: json['nama_penerima']?.toString(),
      noHpPenerima: json['no_hp_penerima']?.toString(),
      idKasir: json['id_kasir']?.toString(),
      waktuBayar: json['waktu_bayar'] != null
          ? DateTime.tryParse(json['waktu_bayar'].toString())
          : null,
      waktuSelesai: json['waktu_selesai'] != null
          ? DateTime.tryParse(json['waktu_selesai'].toString())
          : null,
      detailPesanan: parsedDetails,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id_pesanan': idPesanan,
      'id_user': idUser,
      'kode_voucher': kodeVoucher,
      'tgl_pesanan': tglPesanan.toIso8601String(),
      'total_harga': totalHarga,
      'status_pesanan': statusPesanan,
      'ongkir': ongkir,
      'alamat_penerima': alamatPenerima,
      'no_invoice': noInvoice,
      'metode_pembayaran': metodePembayaran,
      'kode_pembayaran': kodePembayaran,
      'status_pembayaran': statusPembayaran,
      'batas_bayar': batasBayar?.toIso8601String(),
      'potongan_diskon': potonganDiskon,
      'nama_penerima': namaPenerima,
      'no_hp_penerima': noHpPenerima,
      'id_kasir': idKasir,
      'waktu_bayar': waktuBayar?.toIso8601String(),
      'waktu_selesai': waktuSelesai?.toIso8601String(),
    };
  }
}
