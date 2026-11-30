class UlasanModel {
  final int idUlasan;
  final int idProduk;
  final String idUser;
  final int idPesanan;
  final int rating;
  final String komentar;
  final String? balasanAdmin;
  final DateTime tglUlasan;
  final DateTime? tglBalasan;
  final DateTime updatedAt;
  final String? namaUser;
  final String? namaProduk;
  final String? gambarProduk;

  const UlasanModel({
    required this.idUlasan,
    required this.idProduk,
    required this.idUser,
    required this.idPesanan,
    required this.rating,
    required this.komentar,
    this.balasanAdmin,
    required this.tglUlasan,
    this.tglBalasan,
    required this.updatedAt,
    this.namaUser,
    this.namaProduk,
    this.gambarProduk,
  });

  bool get hasAdminReply =>
      balasanAdmin != null && balasanAdmin!.trim().isNotEmpty;

  factory UlasanModel.fromJson(Map<String, dynamic> json) {
    final rawUser = json['users'];
    final rawProduk = json['produk'];
    final userName = rawUser is Map<String, dynamic>
        ? rawUser['nama']?.toString().trim()
        : null;
    final productName = rawProduk is Map<String, dynamic>
        ? rawProduk['nama']?.toString().trim()
        : null;
    final productImage = rawProduk is Map<String, dynamic>
        ? rawProduk['gambar']?.toString().trim()
        : null;

    return UlasanModel(
      idUlasan: (json['id_ulasan'] as num?)?.toInt() ?? 0,
      idProduk: (json['id_produk'] as num?)?.toInt() ?? 0,
      idUser: json['id_user']?.toString() ?? '',
      idPesanan: (json['id_pesanan'] as num?)?.toInt() ?? 0,
      rating: (json['rating'] as num?)?.toInt() ?? 0,
      komentar: json['komentar']?.toString() ?? '',
      balasanAdmin: json['balasan_admin']?.toString(),
      tglUlasan: DateTime.tryParse(json['tgl_ulasan']?.toString() ?? '') ??
          DateTime.now(),
      tglBalasan: json['tgl_balasan'] != null
          ? DateTime.tryParse(json['tgl_balasan'].toString())
          : null,
      updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? '') ??
          DateTime.now(),
      namaUser: (userName != null && userName.isNotEmpty) ? userName : null,
      namaProduk:
          (productName != null && productName.isNotEmpty) ? productName : null,
      gambarProduk: (productImage != null && productImage.isNotEmpty)
          ? productImage
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id_ulasan': idUlasan,
      'id_produk': idProduk,
      'id_user': idUser,
      'id_pesanan': idPesanan,
      'rating': rating,
      'komentar': komentar,
      'balasan_admin': balasanAdmin,
      'tgl_ulasan': tglUlasan.toIso8601String(),
      'tgl_balasan': tglBalasan?.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}
