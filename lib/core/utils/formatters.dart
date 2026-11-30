import 'package:supabase_flutter/supabase_flutter.dart';

class AppFormatters {
  AppFormatters._();

  static const List<String> _monthNames = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  static String formatRupiah(int amount) {
    final isNegative = amount < 0;
    final digits = amount.abs().toString();
    final buffer = StringBuffer();

    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(digits[i]);
    }

    return isNegative ? '-Rp ${buffer.toString()}' : 'Rp ${buffer.toString()}';
  }

  static String formatDate(DateTime dateTime) {
    final local = dateTime.toLocal();
    final month = _monthNames[local.month - 1];
    return '${local.day} $month ${local.year}';
  }

  static String formatDateTime(DateTime dateTime) {
    final local = dateTime.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '${formatDate(local)}, $hour:$minute';
  }

  static String mapErrorMessage(
    Object error, {
    String fallback = 'Terjadi kesalahan. Silakan coba lagi.',
  }) {
    if (error is AuthException) {
      return error.message.isNotEmpty ? error.message : fallback;
    }
    if (error is PostgrestException) {
      return error.message.isNotEmpty ? error.message : fallback;
    }
    if (error is ArgumentError) {
      return error.message?.toString() ?? fallback;
    }
    if (error is StateError) {
      return error.message.isNotEmpty ? error.message : fallback;
    }
    return fallback;
  }
}
