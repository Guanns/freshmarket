import '../../../catalog/data/models/produk_model.dart';

class DetailPesananModel {
  final int idDetail;
  final int idPesanan;
  final int? idProduk;
  final int jumlah;
  final int harga;
  final int subtotal;
  final ProdukModel? produk;

  const DetailPesananModel({
    required this.idDetail,
    required this.idPesanan,
    this.idProduk,
    required this.jumlah,
    required this.harga,
    required this.subtotal,
    this.produk,
  });

  factory DetailPesananModel.fromJson(Map<String, dynamic> json) {
    final rawProduk = json['produk'];
    return DetailPesananModel(
      idDetail: (json['id_detail'] as num?)?.toInt() ?? 0,
      idPesanan: (json['id_pesanan'] as num?)?.toInt() ?? 0,
      idProduk: (json['id_produk'] as num?)?.toInt(),
      jumlah: (json['jumlah'] as num?)?.toInt() ?? 0,
      harga: (json['harga'] as num?)?.toInt() ?? 0,
      subtotal: (json['subtotal'] as num?)?.toInt() ?? 0,
      produk: rawProduk is Map<String, dynamic>
          ? ProdukModel.fromJson(rawProduk)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id_detail': idDetail,
      'id_pesanan': idPesanan,
      'id_produk': idProduk,
      'jumlah': jumlah,
      'harga': harga,
      'subtotal': subtotal,
    };
  }
}
