class PenggunaanVoucherModel {
  final int idPenggunaan;
  final String idUser;
  final String kodeVoucher;
  final int idPesanan;
  final DateTime tglPakai;

  const PenggunaanVoucherModel({
    required this.idPenggunaan,
    required this.idUser,
    required this.kodeVoucher,
    required this.idPesanan,
    required this.tglPakai,
  });

  factory PenggunaanVoucherModel.fromJson(Map<String, dynamic> json) {
    return PenggunaanVoucherModel(
      idPenggunaan: (json['id_penggunaan'] as num?)?.toInt() ?? 0,
      idUser: json['id_user']?.toString() ?? '',
      kodeVoucher: json['kode_voucher']?.toString() ?? '',
      idPesanan: (json['id_pesanan'] as num?)?.toInt() ?? 0,
      tglPakai: DateTime.tryParse(json['tgl_pakai']?.toString() ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id_penggunaan': idPenggunaan,
      'id_user': idUser,
      'kode_voucher': kodeVoucher,
      'id_pesanan': idPesanan,
      'tgl_pakai': tglPakai.toIso8601String(),
    };
  }
}
