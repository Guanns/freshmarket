class AlamatUserModel {
  final int idAlamat;
  final String idUser;
  final String label;
  final String namaPenerima;
  final String noHp;
  final String alamatLengkap;
  final bool isUtama;
  final DateTime createdAt;

  const AlamatUserModel({
    required this.idAlamat,
    required this.idUser,
    required this.label,
    required this.namaPenerima,
    required this.noHp,
    required this.alamatLengkap,
    this.isUtama = false,
    required this.createdAt,
  });

  factory AlamatUserModel.fromJson(Map<String, dynamic> json) {
    return AlamatUserModel(
      idAlamat: (json['id_alamat'] as num?)?.toInt() ?? 0,
      idUser: json['id_user']?.toString() ?? '',
      label: json['label']?.toString() ?? '',
      namaPenerima: json['nama_penerima']?.toString() ?? '',
      noHp: json['no_hp']?.toString() ?? '',
      alamatLengkap: json['alamat_lengkap']?.toString() ?? '',
      isUtama: json['is_utama'] as bool? ?? false,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id_alamat': idAlamat,
      'id_user': idUser,
      'label': label,
      'nama_penerima': namaPenerima,
      'no_hp': noHp,
      'alamat_lengkap': alamatLengkap,
      'is_utama': isUtama,
      'created_at': createdAt.toIso8601String(),
    };
  }

  AlamatUserModel copyWith({
    int? idAlamat,
    String? idUser,
    String? label,
    String? namaPenerima,
    String? noHp,
    String? alamatLengkap,
    bool? isUtama,
    DateTime? createdAt,
  }) {
    return AlamatUserModel(
      idAlamat: idAlamat ?? this.idAlamat,
      idUser: idUser ?? this.idUser,
      label: label ?? this.label,
      namaPenerima: namaPenerima ?? this.namaPenerima,
      noHp: noHp ?? this.noHp,
      alamatLengkap: alamatLengkap ?? this.alamatLengkap,
      isUtama: isUtama ?? this.isUtama,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
