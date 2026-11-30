class VoucherModel {
  final String kodeVoucher;
  final String? deskripsi;
  final int diskon;
  final String jenisDiskon;
  final DateTime tglExp;
  final String statusVoucher;
  final int minBelanja;
  final int kuota;
  final int kuotaTerpakai;
  final int? maksDiskon;

  const VoucherModel({
    required this.kodeVoucher,
    this.deskripsi,
    required this.diskon,
    required this.jenisDiskon,
    required this.tglExp,
    required this.statusVoucher,
    this.minBelanja = 0,
    this.kuota = 0,
    this.kuotaTerpakai = 0,
    this.maksDiskon,
  });

  bool get isPersen => jenisDiskon == 'persen';

  bool get isActive =>
      statusVoucher == 'aktif' && tglExp.isAfter(DateTime.now());

  bool get hasRemainingQuota => kuota <= 0 || kuotaTerpakai < kuota;

  int calculateDiscount(int subtotal) {
    if (subtotal <= 0 || diskon <= 0 || subtotal < minBelanja) return 0;
    if (isPersen) {
      final percent = diskon.clamp(0, 100);
      var amount = ((subtotal * percent) / 100).round();
      if (maksDiskon != null && maksDiskon! > 0 && amount > maksDiskon!) {
        amount = maksDiskon!;
      }
      return amount.clamp(0, subtotal);
    }
    return diskon.clamp(0, subtotal);
  }

  factory VoucherModel.fromJson(Map<String, dynamic> json) {
    return VoucherModel(
      kodeVoucher: json['kode_voucher']?.toString() ?? '',
      deskripsi: json['deskripsi']?.toString(),
      diskon: (json['diskon'] as num?)?.toInt() ?? 0,
      jenisDiskon: json['jenis_diskon']?.toString() ?? 'nominal',
      tglExp: DateTime.tryParse(json['tgl_exp']?.toString() ?? '') ??
          DateTime.now(),
      statusVoucher: json['status_voucher']?.toString() ?? 'aktif',
      minBelanja: (json['min_belanja'] as num?)?.toInt() ?? 0,
      kuota: (json['kuota'] as num?)?.toInt() ?? 0,
      kuotaTerpakai: (json['kuota_terpakai'] as num?)?.toInt() ?? 0,
      maksDiskon: (json['maks_diskon'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'kode_voucher': kodeVoucher,
      'deskripsi': deskripsi,
      'diskon': diskon,
      'jenis_diskon': jenisDiskon,
      'tgl_exp': tglExp.toIso8601String(),
      'status_voucher': statusVoucher,
      'min_belanja': minBelanja,
      'kuota': kuota,
      'kuota_terpakai': kuotaTerpakai,
      'maks_diskon': maksDiskon,
    };
  }
}
