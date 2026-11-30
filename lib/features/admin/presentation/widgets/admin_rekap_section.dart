import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../kasir/data/models/rekap_harian_model.dart';

class AdminRekapSection extends StatefulWidget {
  final List<RekapHarianModel> rekapList;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback onRetry;
  final Future<void> Function(RekapHarianModel rekap) onMarkAsRead;

  const AdminRekapSection({
    super.key,
    required this.rekapList,
    required this.isLoading,
    required this.errorMessage,
    required this.onRetry,
    required this.onMarkAsRead,
  });

  @override
  State<AdminRekapSection> createState() => _AdminRekapSectionState();
}

class _AdminRekapSectionState extends State<AdminRekapSection> {
  bool _sortNewestFirst = true;

  List<RekapHarianModel> get _sortedRekapList {
    final sorted = List<RekapHarianModel>.from(widget.rekapList);
    sorted.sort((a, b) {
      final dateCmp = a.tanggal.compareTo(b.tanggal);
      if (dateCmp != 0) {
        return _sortNewestFirst ? -dateCmp : dateCmp;
      }
      final timeA = a.updatedAt ?? a.createdAt ?? a.tanggal;
      final timeB = b.updatedAt ?? b.createdAt ?? b.tanggal;
      final timeCmp = timeA.compareTo(timeB);
      if (timeCmp != 0) {
        return _sortNewestFirst ? -timeCmp : timeCmp;
      }
      return _sortNewestFirst
          ? b.idRekap.compareTo(a.idRekap)
          : a.idRekap.compareTo(b.idRekap);
    });
    return sorted;
  }

  @override
  Widget build(BuildContext context) {
    final sortedRekapList = _sortedRekapList;
    final unreadCount = sortedRekapList.where((r) => !r.sudahDibaca).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Rekap Harian Kasir',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimaryColor,
                ),
              ),
            ),
            if (unreadCount > 0) ...[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: Text(
                  '$unreadCount Baru',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFB45309),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            InkWell(
              onTap: () {
                setState(() => _sortNewestFirst = !_sortNewestFirst);
              },
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _sortNewestFirst
                          ? Icons.arrow_downward_rounded
                          : Icons.arrow_upward_rounded,
                      size: 14,
                      color: AppTheme.primaryDarkColor,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _sortNewestFirst ? 'Terbaru' : 'Terlama',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.primaryDarkColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (widget.isLoading && sortedRekapList.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Row(
              children: [
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: AppTheme.primaryColor,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Memuat rekap harian kasir...',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: AppTheme.textSecondaryColor,
                  ),
                ),
              ],
            ),
          )
        else if (widget.errorMessage != null && sortedRekapList.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFFECACA)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.errorMessage!,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: const Color(0xFFB91C1C),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: widget.onRetry,
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFFE5E7EB)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    'Muat Ulang',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.primaryDarkColor,
                    ),
                  ),
                ),
              ],
            ),
          )
        else if (sortedRekapList.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Text(
              'Belum ada rekap harian yang dikirim kasir.',
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: AppTheme.textSecondaryColor,
              ),
            ),
          )
        else
          ...List.generate(sortedRekapList.length, (index) {
            final rekap = sortedRekapList[index];
            return Padding(
              padding: EdgeInsets.only(
                bottom: index == sortedRekapList.length - 1 ? 0 : 12,
              ),
              child: _AdminRekapCard(
                rekap: rekap,
                onTap: () => showAdminRekapDetailSheet(
                  context,
                  rekap: rekap,
                  onMarkAsRead: () => widget.onMarkAsRead(rekap),
                ),
              ),
            );
          }),
      ],
    );
  }
}

class _AdminRekapCard extends StatelessWidget {
  final RekapHarianModel rekap;
  final VoidCallback onTap;

  const _AdminRekapCard({
    required this.rekap,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isUnread = !rekap.sudahDibaca;
    final paymentEntries = rekap.rincianPembayaran.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isUnread
                  ? const Color(0xFFFCD34D)
                  : const Color(0xFFE5E7EB),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rekap.namaKasir,
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textPrimaryColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          AppFormatters.formatDate(rekap.tanggal),
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: AppTheme.textSecondaryColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isUnread
                          ? const Color(0xFFFEF3C7)
                          : AppTheme.primaryLightColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      isUnread ? 'Baru' : 'Sudah Dibaca',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: isUnread
                            ? const Color(0xFFB45309)
                            : AppTheme.primaryDarkColor,
                      ),
                    ),
                  ),
                ],
              ),
              const Divider(color: Color(0xFFE5E7EB), height: 20),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Total Omzet',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            color: AppTheme.textSecondaryColor,
                          ),
                        ),
                        Text(
                          AppFormatters.formatRupiah(rekap.totalOmzet),
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryDarkColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${rekap.totalPesananLunas} lunas • ${rekap.totalItemTerjual} item',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimaryColor,
                        ),
                      ),
                      Text(
                        'Selesai ${rekap.jumlahSelesai} • Berjalan ${rekap.jumlahDiproses} • Batal ${rekap.jumlahDibatalkan}',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: AppTheme.textSecondaryColor,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (paymentEntries.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: paymentEntries.map((entry) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.backgroundColor,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE5E7EB)),
                      ),
                      child: Text(
                        '${entry.key}: ${AppFormatters.formatRupiah(entry.value)}',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: AppTheme.textSecondaryColor,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
              if (rekap.catatan != null && rekap.catatan!.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'Catatan: ${rekap.catatan!}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: AppTheme.textSecondaryColor,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showAdminRekapDetailSheet(
  BuildContext context, {
  required RekapHarianModel rekap,
  required Future<void> Function() onMarkAsRead,
}) {
  final paymentEntries = rekap.rincianPembayaran.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      var isMarking = false;
      return StatefulBuilder(
        builder: (context, setModalState) {
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD1D5DB),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Detail Rekap Harian',
                              style: GoogleFonts.poppins(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textPrimaryColor,
                              ),
                            ),
                            Text(
                              '${rekap.namaKasir} • ${AppFormatters.formatDate(rekap.tanggal)}',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                color: AppTheme.textSecondaryColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: rekap.sudahDibaca
                              ? AppTheme.primaryLightColor
                              : const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          rekap.sudahDibaca ? 'Sudah Dibaca' : 'Baru',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: rekap.sudahDibaca
                                ? AppTheme.primaryDarkColor
                                : const Color(0xFFB45309),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(color: Color(0xFFE5E7EB), height: 24),
                  _DetailRow(
                    label: 'Total Omzet',
                    value: AppFormatters.formatRupiah(rekap.totalOmzet),
                    boldValue: true,
                  ),
                  const SizedBox(height: 8),
                  _DetailRow(
                    label: 'Total Diskon',
                    value: AppFormatters.formatRupiah(rekap.totalDiskon),
                  ),
                  const SizedBox(height: 8),
                  _DetailRow(
                    label: 'Pesanan Lunas',
                    value: '${rekap.totalPesananLunas}',
                  ),
                  const SizedBox(height: 8),
                  _DetailRow(
                    label: 'Total Item Terjual',
                    value: '${rekap.totalItemTerjual}',
                  ),
                  const SizedBox(height: 8),
                  _DetailRow(
                    label: 'Status Pesanan',
                    value:
                        'Selesai ${rekap.jumlahSelesai} | Berjalan ${rekap.jumlahDiproses} | Batal ${rekap.jumlahDibatalkan}',
                  ),
                  if (rekap.updatedAt != null) ...[
                    const SizedBox(height: 8),
                    _DetailRow(
                      label: 'Dikirim pada',
                      value: AppFormatters.formatDateTime(rekap.updatedAt!),
                    ),
                  ],
                  if (rekap.sudahDibaca && rekap.waktuBaca != null) ...[
                    const SizedBox(height: 8),
                    _DetailRow(
                      label: 'Dibaca pada',
                      value: AppFormatters.formatDateTime(rekap.waktuBaca!),
                    ),
                  ],
                  const Divider(color: Color(0xFFE5E7EB), height: 24),
                  Text(
                    'Rincian Pembayaran',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimaryColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (paymentEntries.isEmpty)
                    Text(
                      'Tidak ada transaksi lunas.',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: AppTheme.textSecondaryColor,
                      ),
                    )
                  else
                    ...paymentEntries.map(
                      (entry) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: _DetailRow(
                          label: entry.key,
                          value: AppFormatters.formatRupiah(entry.value),
                        ),
                      ),
                    ),
                  if (rekap.catatan != null && rekap.catatan!.isNotEmpty) ...[
                    const Divider(color: Color(0xFFE5E7EB), height: 24),
                    Text(
                      'Catatan Kasir',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimaryColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.backgroundColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE5E7EB)),
                      ),
                      child: Text(
                        rekap.catatan!,
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          color: AppTheme.textPrimaryColor,
                        ),
                      ),
                    ),
                  ],
                  if (!rekap.sudahDibaca) ...[
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: isMarking
                            ? null
                            : () async {
                                setModalState(() => isMarking = true);
                                try {
                                  await onMarkAsRead();
                                  if (sheetContext.mounted) {
                                    Navigator.pop(sheetContext);
                                  }
                                } finally {
                                  if (sheetContext.mounted) {
                                    setModalState(() => isMarking = false);
                                  }
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF22C55E),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: isMarking
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.4,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                'Tandai Sudah Dibaca',
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final bool boldValue;

  const _DetailRow({
    required this.label,
    required this.value,
    this.boldValue = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 130,
          child: Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppTheme.textSecondaryColor,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: boldValue ? FontWeight.bold : FontWeight.w600,
              color: boldValue
                  ? AppTheme.primaryDarkColor
                  : AppTheme.textPrimaryColor,
            ),
          ),
        ),
      ],
    );
  }
}
