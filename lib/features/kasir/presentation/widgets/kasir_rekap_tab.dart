import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../data/models/rekap_harian_model.dart';
import '../../data/services/rekap_calculator.dart';

class KasirRekapTab extends StatelessWidget {
  final DateTime selectedDate;
  final RekapCalculationResult summary;
  final RekapHarianModel? submittedRekap;
  final bool isLoadingRekap;
  final bool isSubmitting;
  final String? rekapError;
  final TextEditingController noteController;
  final Future<void> Function() onRefresh;
  final VoidCallback onPickDate;
  final VoidCallback onSubmit;

  const KasirRekapTab({
    super.key,
    required this.selectedDate,
    required this.summary,
    required this.submittedRekap,
    required this.isLoadingRekap,
    required this.isSubmitting,
    required this.rekapError,
    required this.noteController,
    required this.onRefresh,
    required this.onPickDate,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final isAlreadySent = submittedRekap != null;
    final paymentEntries = summary.rincianPembayaran.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return RefreshIndicator(
      color: AppTheme.primaryColor,
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          _buildDateAndStatusCard(),
          if (rekapError != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Text(
                rekapError!,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: const Color(0xFFB91C1C),
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _RekapMetricCard(
                  label: 'Total Omzet',
                  value: AppFormatters.formatRupiah(summary.totalOmzet),
                  highlight: true,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _RekapMetricCard(
                  label: 'Pesanan Lunas',
                  value: '${summary.totalPesananLunas}',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _RekapMetricCard(
                  label: 'Item Terjual',
                  value: '${summary.totalItemTerjual}',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _RekapMetricCard(
                  label: 'Total Diskon',
                  value: AppFormatters.formatRupiah(summary.totalDiskon),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildStatusBreakdownCard(),
          const SizedBox(height: 16),
          _buildPaymentBreakdownCard(paymentEntries),
          const SizedBox(height: 16),
          _buildNoteCard(),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: (isSubmitting || isLoadingRekap) ? null : onSubmit,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF22C55E),
                foregroundColor: Colors.white,
                disabledBackgroundColor: const Color(0xFFD1D5DB),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: isSubmitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      isAlreadySent ? 'Perbarui Rekap' : 'Kirim Rekap ke Admin',
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildDateAndStatusCard() {
    late final String statusText;
    late final Color statusBg;
    late final Color statusFg;
    late final Color statusBorder;

    if (submittedRekap == null) {
      statusText = 'Belum Dikirim';
      statusBg = const Color(0xFFF3F4F6);
      statusFg = AppTheme.textSecondaryColor;
      statusBorder = const Color(0xFFE5E7EB);
    } else if (submittedRekap!.sudahDibaca) {
      statusText = 'Sudah Dibaca Admin';
      statusBg = AppTheme.primaryLightColor;
      statusFg = AppTheme.primaryDarkColor;
      statusBorder = const Color(0xFFA7F3D0);
    } else {
      statusText = 'Menunggu Dibaca Admin';
      statusBg = const Color(0xFFFEF3C7);
      statusFg = const Color(0xFFB45309);
      statusBorder = const Color(0xFFFDE68A);
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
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
                      'Tanggal Rekap',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: AppTheme.textSecondaryColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppFormatters.formatDate(selectedDate),
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimaryColor,
                      ),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: isSubmitting ? null : onPickDate,
                icon: const Icon(
                  Icons.calendar_today_rounded,
                  size: 16,
                  color: AppTheme.primaryDarkColor,
                ),
                label: Text(
                  'Pilih Tanggal',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.primaryDarkColor,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFE5E7EB)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
          const Divider(color: Color(0xFFE5E7EB), height: 24),
          Row(
            children: [
              Text(
                'Status Pengiriman',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: AppTheme.textSecondaryColor,
                ),
              ),
              const Spacer(),
              if (isLoadingRekap)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppTheme.primaryColor,
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: statusBorder),
                  ),
                  child: Text(
                    statusText,
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: statusFg,
                    ),
                  ),
                ),
            ],
          ),
          if (submittedRekap?.sudahDibaca == true &&
              submittedRekap?.waktuBaca != null) ...[
            const SizedBox(height: 8),
            Text(
              'Dibaca pada ${AppFormatters.formatDateTime(submittedRekap!.waktuBaca!)}',
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: AppTheme.textSecondaryColor,
              ),
            ),
          ] else if (submittedRekap?.updatedAt != null) ...[
            const SizedBox(height: 8),
            Text(
              'Terakhir dikirim ${AppFormatters.formatDateTime(submittedRekap!.updatedAt!)}',
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: AppTheme.textSecondaryColor,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusBreakdownCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Ringkasan Status Pesanan',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimaryColor,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _StatusCountTile(
                  label: 'Selesai',
                  count: summary.jumlahSelesai,
                  color: AppTheme.primaryDarkColor,
                  bgColor: AppTheme.primaryLightColor,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatusCountTile(
                  label: 'Berjalan',
                  count: summary.jumlahDiproses,
                  color: const Color(0xFFB45309),
                  bgColor: const Color(0xFFFEF3C7),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatusCountTile(
                  label: 'Dibatalkan',
                  count: summary.jumlahDibatalkan,
                  color: const Color(0xFFB91C1C),
                  bgColor: const Color(0xFFFEE2E2),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentBreakdownCard(List<MapEntry<String, int>> entries) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Rincian Metode Pembayaran',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimaryColor,
            ),
          ),
          const SizedBox(height: 12),
          if (entries.isEmpty)
            Text(
              'Belum ada pesanan lunas pada tanggal ini.',
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: AppTheme.textSecondaryColor,
              ),
            )
          else
            ...List.generate(entries.length, (index) {
              final entry = entries[index];
              return Column(
                children: [
                  if (index > 0)
                    const Divider(color: Color(0xFFE5E7EB), height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          entry.key,
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            color: AppTheme.textSecondaryColor,
                          ),
                        ),
                      ),
                      Text(
                        AppFormatters.formatRupiah(entry.value),
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimaryColor,
                        ),
                      ),
                    ],
                  ),
                ],
              );
            }),
        ],
      ),
    );
  }

  Widget _buildNoteCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Catatan Kasir',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimaryColor,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: noteController,
            maxLines: 3,
            enabled: !isSubmitting,
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: AppTheme.textPrimaryColor,
            ),
            decoration: InputDecoration(
              hintText: 'Tambahkan catatan operasional (opsional)...',
              hintStyle: GoogleFonts.poppins(
                fontSize: 12,
                color: AppTheme.textLightColor,
              ),
              filled: true,
              fillColor: AppTheme.backgroundColor,
              contentPadding: const EdgeInsets.all(12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppTheme.primaryColor),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RekapMetricCard extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;

  const _RekapMetricCard({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: highlight ? const Color(0xFFA7F3D0) : const Color(0xFFE5E7EB),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppTheme.textSecondaryColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: highlight
                  ? AppTheme.primaryDarkColor
                  : AppTheme.textPrimaryColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusCountTile extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final Color bgColor;

  const _StatusCountTile({
    required this.label,
    required this.count,
    required this.color,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            '$count',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
