class UserModel {
  final String idUser;
  final String nama;
  final String email;
  final String role;
  final String status;
  final String? noHp;
  final DateTime tglDaftar;

  const UserModel({
    required this.idUser,
    required this.nama,
    required this.email,
    required this.role,
    required this.status,
    this.noHp,
    required this.tglDaftar,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      idUser: json['id_user']?.toString() ?? '',
      nama: json['nama']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      role: json['role']?.toString() ?? 'customer',
      status: json['status']?.toString() ?? 'aktif',
      noHp: json['no_hp']?.toString(),
      tglDaftar: DateTime.tryParse(json['tgl_daftar']?.toString() ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id_user': idUser,
      'nama': nama,
      'email': email,
      'role': role,
      'status': status,
      'no_hp': noHp,
      'tgl_daftar': tglDaftar.toIso8601String(),
    };
  }

  bool get isActive => status.trim().toLowerCase() == 'aktif';

  String get normalizedRole => role.trim().toLowerCase();

  UserModel copyWith({
    String? idUser,
    String? nama,
    String? email,
    String? role,
    String? status,
    String? noHp,
    DateTime? tglDaftar,
  }) {
    return UserModel(
      idUser: idUser ?? this.idUser,
      nama: nama ?? this.nama,
      email: email ?? this.email,
      role: role ?? this.role,
      status: status ?? this.status,
      noHp: noHp ?? this.noHp,
      tglDaftar: tglDaftar ?? this.tglDaftar,
    );
  }
}
