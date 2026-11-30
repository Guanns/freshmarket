import 'package:flutter/material.dart';
import '../../admin/presentation/pages/admin_layout.dart';
import '../../kasir/presentation/pages/kasir_layout.dart';
import '../../main/presentation/pages/main_layout.dart';
import '../../profile/data/models/user_model.dart';

Widget destinationForUser(UserModel? profile) {
  switch (profile?.normalizedRole) {
    case 'admin':
      return const AdminLayout();
    case 'kasir':
      return const KasirLayout();
    default:
      return const MainLayout();
  }
}

String loginMessageForUser(UserModel? profile) {
  switch (profile?.normalizedRole) {
    case 'admin':
      return 'Berhasil masuk sebagai Admin.';
    case 'kasir':
      return 'Berhasil masuk sebagai Kasir.';
    default:
      return 'Berhasil masuk! Selamat berbelanja.';
  }
}
