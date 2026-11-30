import '../../../catalog/data/models/produk_model.dart';

class KeranjangModel {
  final int idKeranjang;
  final String idUser;
  final int idProduk;
  final int jumlah;
  final DateTime createdAt;
  final ProdukModel? produk;

  const KeranjangModel({
    required this.idKeranjang,
    required this.idUser,
    required this.idProduk,
    required this.jumlah,
    required this.createdAt,
    this.produk,
  });

  int get subtotal => (produk?.harga ?? 0) * jumlah;

  factory KeranjangModel.fromJson(Map<String, dynamic> json) {
    final rawProduk = json['produk'];
    return KeranjangModel(
      idKeranjang: (json['id_keranjang'] as num?)?.toInt() ?? 0,
      idUser: json['id_user']?.toString() ?? '',
      idProduk: (json['id_produk'] as num?)?.toInt() ?? 0,
      jumlah: (json['jumlah'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
      produk: rawProduk is Map<String, dynamic>
          ? ProdukModel.fromJson(rawProduk)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id_keranjang': idKeranjang,
      'id_user': idUser,
      'id_produk': idProduk,
      'jumlah': jumlah,
      'created_at': createdAt.toIso8601String(),
    };
  }

  KeranjangModel copyWith({
    int? idKeranjang,
    String? idUser,
    int? idProduk,
    int? jumlah,
    DateTime? createdAt,
    ProdukModel? produk,
  }) {
    return KeranjangModel(
      idKeranjang: idKeranjang ?? this.idKeranjang,
      idUser: idUser ?? this.idUser,
      idProduk: idProduk ?? this.idProduk,
      jumlah: jumlah ?? this.jumlah,
      createdAt: createdAt ?? this.createdAt,
      produk: produk ?? this.produk,
    );
  }
}
