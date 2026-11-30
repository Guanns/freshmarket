class ProdukModel {
  final int idProduk;
  final String nama;
  final String kategori;
  final int harga;
  final int stok;
  final String? gambar;
  final String status;
  final String? deskripsi;
  final String? sku;
  final int stokMinimum;
  final String satuan;
  final double ratingRataRata;
  final int jumlahUlasan;
  final int jumlahFavorit;

  const ProdukModel({
    required this.idProduk,
    required this.nama,
    required this.kategori,
    required this.harga,
    required this.stok,
    this.gambar,
    required this.status,
    this.deskripsi,
    this.sku,
    this.stokMinimum = 5,
    this.satuan = 'kg',
    this.ratingRataRata = 0.0,
    this.jumlahUlasan = 0,
    this.jumlahFavorit = 0,
  });

  bool get isAvailable => status == 'tersedia' && stok > 0;

  bool get isCriticalStock => stok <= stokMinimum;

  factory ProdukModel.fromJson(Map<String, dynamic> json) {
    final rawSatuan = json['satuan']?.toString().trim();
    return ProdukModel(
      idProduk: (json['id_produk'] as num?)?.toInt() ?? 0,
      nama: json['nama']?.toString() ?? '',
      kategori: json['kategori']?.toString() ?? '',
      harga: (json['harga'] as num?)?.toInt() ?? 0,
      stok: (json['stok'] as num?)?.toInt() ?? 0,
      gambar: json['gambar']?.toString(),
      status: json['status']?.toString() ?? 'tersedia',
      deskripsi: json['deskripsi']?.toString(),
      sku: json['sku']?.toString(),
      stokMinimum: (json['stok_minimum'] as num?)?.toInt() ?? 5,
      satuan: (rawSatuan != null && rawSatuan.isNotEmpty) ? rawSatuan : 'kg',
      ratingRataRata: (json['rating_rata_rata'] as num?)?.toDouble() ?? 0.0,
      jumlahUlasan: (json['jumlah_ulasan'] as num?)?.toInt() ?? 0,
      jumlahFavorit: (json['jumlah_favorit'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id_produk': idProduk,
      'nama': nama,
      'kategori': kategori,
      'harga': harga,
      'stok': stok,
      'gambar': gambar,
      'status': status,
      'deskripsi': deskripsi,
      'sku': sku,
      'stok_minimum': stokMinimum,
      'satuan': satuan,
      'rating_rata_rata': ratingRataRata,
      'jumlah_ulasan': jumlahUlasan,
      'jumlah_favorit': jumlahFavorit,
    };
  }
}
