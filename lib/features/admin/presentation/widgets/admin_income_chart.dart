import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../kasir/data/models/rekap_harian_model.dart';

enum _ChartRange { all, days30, days7 }

class _DailyIncomePoint {
  final DateTime date;
  final int totalOmzet;

  const _DailyIncomePoint({
    required this.date,
    required this.totalOmzet,
  });
}

class AdminIncomeChart extends StatefulWidget {
  final List<RekapHarianModel> rekapList;
  final bool isLoading;

  const AdminIncomeChart({
    super.key,
    required this.rekapList,
    required this.isLoading,
  });

  @override
  State<AdminIncomeChart> createState() => _AdminIncomeChartState();
}

class _AdminIncomeChartState extends State<AdminIncomeChart> {
  _ChartRange _selectedRange = _ChartRange.all;
  int? _selectedIndex;

  List<_DailyIncomePoint> _buildPoints() {
    if (widget.rekapList.isEmpty) return const [];

    final grouped = <DateTime, int>{};
    for (final rekap in widget.rekapList) {
      final day = DateTime(
        rekap.tanggal.year,
        rekap.tanggal.month,
        rekap.tanggal.day,
      );
      grouped[day] = (grouped[day] ?? 0) + rekap.totalOmzet;
    }

    final sortedDates = grouped.keys.toList()..sort();
    var points = sortedDates
        .map((d) => _DailyIncomePoint(date: d, totalOmzet: grouped[d] ?? 0))
        .toList();

    if (_selectedRange != _ChartRange.all && points.isNotEmpty) {
      final latestDate = points.last.date;
      final daysBack = _selectedRange == _ChartRange.days7 ? 6 : 29;
      final cutoff = latestDate.subtract(Duration(days: daysBack));
      points = points.where((p) => !p.date.isBefore(cutoff)).toList();
    }

    return points;
  }

  double? _computeGrowthPercent(List<_DailyIncomePoint> points) {
    if (points.length < 2) return null;
    final first = points.first.totalOmzet;
    final last = points.last.totalOmzet;
    if (first == 0) {
      return last == 0 ? 0.0 : 100.0;
    }
    return ((last - first) / first) * 100.0;
  }

  String _formatCompactRupiah(int amount) {
    final abs = amount.abs();
    if (abs >= 1000000000) {
      final val = amount / 1000000000;
      return '${val.toStringAsFixed(val.truncateToDouble() == val ? 0 : 1)}M';
    }
    if (abs >= 1000000) {
      final val = amount / 1000000;
      return '${val.toStringAsFixed(val.truncateToDouble() == val ? 0 : 1)}jt';
    }
    if (abs >= 1000) {
      final val = amount / 1000;
      return '${val.toStringAsFixed(0)}rb';
    }
    return '$amount';
  }

  String _formatShortDate(DateTime date) {
    const months = [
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
    return '${date.day} ${months[date.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final points = _buildPoints();
    final totalIncome = points.fold<int>(0, (sum, p) => sum + p.totalOmzet);
    final growthPercent = _computeGrowthPercent(points);

    final activeIndex = (_selectedIndex != null &&
            _selectedIndex! >= 0 &&
            _selectedIndex! < points.length)
        ? _selectedIndex!
        : (points.isNotEmpty ? points.length - 1 : null);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pertumbuhan Pemasukan',
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimaryColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Akumulasi omzet harian dari rekap kasir',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: AppTheme.textSecondaryColor,
                      ),
                    ),
                  ],
                ),
              ),
              if (growthPercent != null) _GrowthBadge(percent: growthPercent),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total Periode',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: AppTheme.textSecondaryColor,
                      ),
                    ),
                    Text(
                      AppFormatters.formatRupiah(totalIncome),
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryDarkColor,
                      ),
                    ),
                  ],
                ),
              ),
              _RangeSelector(
                selected: _selectedRange,
                onChanged: (range) {
                  setState(() {
                    _selectedRange = range;
                    _selectedIndex = null;
                  });
                },
              ),
            ],
          ),
          if (activeIndex != null && points.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.backgroundColor,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE5E7EB)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppFormatters.formatDate(points[activeIndex].date),
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textSecondaryColor,
                    ),
                  ),
                  Text(
                    AppFormatters.formatRupiah(points[activeIndex].totalOmzet),
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryDarkColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (widget.isLoading && widget.rekapList.isEmpty)
            const SizedBox(
              height: 160,
              child: Center(
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: AppTheme.primaryColor,
                ),
              ),
            )
          else if (points.isEmpty)
            SizedBox(
              height: 140,
              child: Center(
                child: Text(
                  'Belum ada data pemasukan untuk ditampilkan.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: AppTheme.textSecondaryColor,
                  ),
                ),
              ),
            )
          else
            _IncomeLineChartArea(
              points: points,
              selectedIndex: activeIndex,
              formatY: _formatCompactRupiah,
              formatX: _formatShortDate,
              onSelectIndex: (index) {
                setState(() => _selectedIndex = index);
              },
            ),
        ],
      ),
    );
  }
}

class _GrowthBadge extends StatelessWidget {
  final double percent;

  const _GrowthBadge({required this.percent});

  @override
  Widget build(BuildContext context) {
    final isPositive = percent > 0;
    final isNegative = percent < 0;
    final bgColor = isPositive
        ? AppTheme.primaryLightColor
        : (isNegative ? const Color(0xFFFEE2E2) : const Color(0xFFF3F4F6));
    final fgColor = isPositive
        ? AppTheme.primaryDarkColor
        : (isNegative ? const Color(0xFFB91C1C) : AppTheme.textSecondaryColor);
    final icon = isPositive
        ? Icons.trending_up_rounded
        : (isNegative ? Icons.trending_down_rounded : Icons.trending_flat_rounded);
    final sign = isPositive ? '+' : '';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fgColor),
          const SizedBox(width: 4),
          Text(
            '$sign${percent.toStringAsFixed(1)}%',
            style: GoogleFonts.poppins(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: fgColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _RangeSelector extends StatelessWidget {
  final _ChartRange selected;
  final ValueChanged<_ChartRange> onChanged;

  const _RangeSelector({
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppTheme.backgroundColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildChip('7H', _ChartRange.days7),
          _buildChip('30H', _ChartRange.days30),
          _buildChip('Semua', _ChartRange.all),
        ],
      ),
    );
  }

  Widget _buildChip(String label, _ChartRange range) {
    final isSelected = selected == range;
    return GestureDetector(
      onTap: () => onChanged(range),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primaryColor : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : AppTheme.textSecondaryColor,
          ),
        ),
      ),
    );
  }
}

class _IncomeLineChartArea extends StatelessWidget {
  final List<_DailyIncomePoint> points;
  final int? selectedIndex;
  final String Function(int amount) formatY;
  final String Function(DateTime date) formatX;
  final ValueChanged<int> onSelectIndex;

  const _IncomeLineChartArea({
    required this.points,
    required this.selectedIndex,
    required this.formatY,
    required this.formatX,
    required this.onSelectIndex,
  });

  static const double _leftPadding = 46;
  static const double _rightPadding = 12;
  static const double _topPadding = 10;
  static const double _bottomPadding = 26;

  void _handleTouch(Offset localPosition, double width) {
    if (points.isEmpty) return;
    if (points.length == 1) {
      onSelectIndex(0);
      return;
    }
    final plotWidth = math.max(1.0, width - _leftPadding - _rightPadding);
    final relativeX = (localPosition.dx - _leftPadding).clamp(0.0, plotWidth);
    final ratio = relativeX / plotWidth;
    final index = (ratio * (points.length - 1)).round().clamp(0, points.length - 1);
    onSelectIndex(index);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) => _handleTouch(details.localPosition, width),
          onHorizontalDragUpdate: (details) =>
              _handleTouch(details.localPosition, width),
          child: SizedBox(
            height: 180,
            width: double.infinity,
            child: CustomPaint(
              painter: _IncomeChartPainter(
                points: points,
                selectedIndex: selectedIndex,
                formatY: formatY,
                formatX: formatX,
                leftPadding: _leftPadding,
                rightPadding: _rightPadding,
                topPadding: _topPadding,
                bottomPadding: _bottomPadding,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _IncomeChartPainter extends CustomPainter {
  final List<_DailyIncomePoint> points;
  final int? selectedIndex;
  final String Function(int amount) formatY;
  final String Function(DateTime date) formatX;
  final double leftPadding;
  final double rightPadding;
  final double topPadding;
  final double bottomPadding;

  _IncomeChartPainter({
    required this.points,
    required this.selectedIndex,
    required this.formatY,
    required this.formatX,
    required this.leftPadding,
    required this.rightPadding,
    required this.topPadding,
    required this.bottomPadding,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    final plotLeft = leftPadding;
    final plotRight = size.width - rightPadding;
    final plotTop = topPadding;
    final plotBottom = size.height - bottomPadding;
    final plotWidth = math.max(1.0, plotRight - plotLeft);
    final plotHeight = math.max(1.0, plotBottom - plotTop);

    final maxVal = points.fold<int>(0, (m, p) => math.max(m, p.totalOmzet));
    final effectiveMax = maxVal > 0 ? maxVal.toDouble() : 100000.0;

    final gridPaint = Paint()
      ..color = const Color(0xFFE5E7EB)
      ..strokeWidth = 1;

    final labelStyle = GoogleFonts.poppins(
      fontSize: 10,
      color: AppTheme.textLightColor,
    );

    const gridSteps = 3;
    for (var i = 0; i <= gridSteps; i++) {
      final ratio = i / gridSteps;
      final y = plotBottom - (ratio * plotHeight);
      canvas.drawLine(Offset(plotLeft, y), Offset(plotRight, y), gridPaint);

      final value = (effectiveMax * ratio).round();
      final tp = TextPainter(
        text: TextSpan(text: formatY(value), style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: leftPadding - 6);
      tp.paint(canvas, Offset(leftPadding - tp.width - 6, y - tp.height / 2));
    }

    final offsets = <Offset>[];
    for (var i = 0; i < points.length; i++) {
      final x = points.length == 1
          ? plotLeft + plotWidth / 2
          : plotLeft + (i / (points.length - 1)) * plotWidth;
      final yRatio = (points[i].totalOmzet / effectiveMax).clamp(0.0, 1.0);
      final y = plotBottom - (yRatio * plotHeight);
      offsets.add(Offset(x, y));
    }

    if (offsets.length > 1) {
      final linePath = Path()..moveTo(offsets.first.dx, offsets.first.dy);
      for (var i = 0; i < offsets.length - 1; i++) {
        final p0 = offsets[i];
        final p1 = offsets[i + 1];
        final midX = (p0.dx + p1.dx) / 2;
        linePath.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
      }

      final fillPath = Path.from(linePath)
        ..lineTo(offsets.last.dx, plotBottom)
        ..lineTo(offsets.first.dx, plotBottom)
        ..close();

      final fillPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppTheme.primaryColor.withValues(alpha: 0.28),
            AppTheme.primaryColor.withValues(alpha: 0.02),
          ],
        ).createShader(Rect.fromLTRB(plotLeft, plotTop, plotRight, plotBottom));
      canvas.drawPath(fillPath, fillPaint);

      final linePaint = Paint()
        ..color = AppTheme.primaryColor
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(linePath, linePaint);
    }

    if (selectedIndex != null &&
        selectedIndex! >= 0 &&
        selectedIndex! < offsets.length) {
      final active = offsets[selectedIndex!];
      final guidePaint = Paint()
        ..color = AppTheme.primaryDarkColor.withValues(alpha: 0.25)
        ..strokeWidth = 1.2;
      canvas.drawLine(
        Offset(active.dx, plotTop),
        Offset(active.dx, plotBottom),
        guidePaint,
      );
    }

    final dotFillPaint = Paint()..color = Colors.white;
    final dotStrokePaint = Paint()
      ..color = AppTheme.primaryColor
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke;
    final activeDotPaint = Paint()..color = AppTheme.primaryDarkColor;

    for (var i = 0; i < offsets.length; i++) {
      final pos = offsets[i];
      final isSelected = i == selectedIndex;
      if (isSelected) {
        canvas.drawCircle(
          pos,
          7,
          Paint()..color = AppTheme.primaryColor.withValues(alpha: 0.2),
        );
        canvas.drawCircle(pos, 4.5, activeDotPaint);
        canvas.drawCircle(
          pos,
          4.5,
          Paint()
            ..color = Colors.white
            ..strokeWidth = 1.5
            ..style = PaintingStyle.stroke,
        );
      } else if (offsets.length <= 14) {
        canvas.drawCircle(pos, 3.2, dotFillPaint);
        canvas.drawCircle(pos, 3.2, dotStrokePaint);
      }
    }

    // X-axis labels (up to 4 evenly spaced labels to avoid overlap)
    final labelIndices = <int>{};
    if (points.length <= 4) {
      for (var i = 0; i < points.length; i++) {
        labelIndices.add(i);
      }
    } else {
      labelIndices.add(0);
      labelIndices.add((points.length - 1) ~/ 3);
      labelIndices.add(((points.length - 1) * 2) ~/ 3);
      labelIndices.add(points.length - 1);
    }

    for (final idx in labelIndices) {
      final tp = TextPainter(
        text: TextSpan(text: formatX(points[idx].date), style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      final dx = (offsets[idx].dx - tp.width / 2)
          .clamp(plotLeft, math.max(plotLeft, plotRight - tp.width))
          .toDouble();
      tp.paint(canvas, Offset(dx, plotBottom + 8));
    }
  }

  @override
  bool shouldRepaint(covariant _IncomeChartPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.selectedIndex != selectedIndex;
  }
}
