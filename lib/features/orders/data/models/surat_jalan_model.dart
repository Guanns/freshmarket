class SuratJalanModel {
  final int idSuratJalan;
  final String noSuratJalan;
  final int idPesanan;
  final String? idKasir;
  final String? namaKurir;
  final DateTime tglKirim;
  final String? catatan;

  const SuratJalanModel({
    required this.idSuratJalan,
    required this.noSuratJalan,
    required this.idPesanan,
    this.idKasir,
    this.namaKurir,
    required this.tglKirim,
    this.catatan,
  });

  factory SuratJalanModel.fromJson(Map<String, dynamic> json) {
    return SuratJalanModel(
      idSuratJalan: (json['id_surat_jalan'] as num?)?.toInt() ?? 0,
      noSuratJalan: json['no_surat_jalan']?.toString() ?? '',
      idPesanan: (json['id_pesanan'] as num?)?.toInt() ?? 0,
      idKasir: json['id_kasir']?.toString(),
      namaKurir: json['nama_kurir']?.toString(),
      tglKirim: DateTime.tryParse(json['tgl_kirim']?.toString() ?? '') ??
          DateTime.now(),
      catatan: json['catatan']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id_surat_jalan': idSuratJalan,
      'no_surat_jalan': noSuratJalan,
      'id_pesanan': idPesanan,
      'id_kasir': idKasir,
      'nama_kurir': namaKurir,
      'tgl_kirim': tglKirim.toIso8601String(),
      'catatan': catatan,
    };
  }

  SuratJalanModel copyWith({
    int? idSuratJalan,
    String? noSuratJalan,
    int? idPesanan,
    String? idKasir,
    String? namaKurir,
    DateTime? tglKirim,
    String? catatan,
  }) {
    return SuratJalanModel(
      idSuratJalan: idSuratJalan ?? this.idSuratJalan,
      noSuratJalan: noSuratJalan ?? this.noSuratJalan,
      idPesanan: idPesanan ?? this.idPesanan,
      idKasir: idKasir ?? this.idKasir,
      namaKurir: namaKurir ?? this.namaKurir,
      tglKirim: tglKirim ?? this.tglKirim,
      catatan: catatan ?? this.catatan,
    );
  }
}
