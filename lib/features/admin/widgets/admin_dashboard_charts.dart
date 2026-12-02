import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:dream_community_app/core/models/admin_dashboard_model.dart';
import 'package:dream_community_app/core/theme/app_theme.dart';

class AdminDashboardCharts extends StatefulWidget {
  final AdminDashboardModel data;

  const AdminDashboardCharts({super.key, required this.data});

  @override
  State<AdminDashboardCharts> createState() => _AdminDashboardChartsState();
}

class _AdminDashboardChartsState extends State<AdminDashboardCharts> {
  String _revRange = '6m'; // '7d' | '6m'

  String _formatCompactCurrency(double amount) {
    if (amount >= 1000) {
      return '\$${(amount / 1000).toStringAsFixed(1)}k';
    }
    return '\$${amount.toStringAsFixed(0)}';
  }

  @override
  Widget build(BuildContext context) {
    final kpi = widget.data.kpi;
    final charts = widget.data.charts;
    final revPoints = _revRange == '7d' ? charts.revenue7d : charts.revenue6m;
    final revMax = revPoints.fold<double>(0, (m, p) => math.max(m, p.total));
    final periodSum = revPoints.fold<double>(0, (s, p) => s + p.total);

    final totalRev = kpi.merchRevenue + kpi.tierRevenue;
    final merchPct = totalRev > 0 ? (kpi.merchRevenue / totalRev).clamp(0.0, 1.0) : 0.5;
    final tierPct = totalRev > 0 ? (kpi.tierRevenue / totalRev).clamp(0.0, 1.0) : 0.5;

    final signups = charts.signups7d;
    final signupMax = signups.fold<int>(0, (m, p) => math.max(m, p.count));
    final signupSum = signups.fold<int>(0, (s, p) => s + p.count);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. REVENUE TREND LINE/AREA CHART + MERCH/TIER SPLIT
        TweenAnimationBuilder<double>(
          key: ValueKey('rev_chart_$_revRange'),
          tween: Tween(begin: 0.0, end: 1.0),
          duration: const Duration(milliseconds: 850),
          curve: Curves.easeOutCubic,
          builder: (context, anim, _) => Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF0A1929),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.cyan.withValues(alpha: 0.25)),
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
                            'REVENUE TREND',
                            style: AppColors.geistBold(10).copyWith(
                              color: AppColors.cyan,
                              letterSpacing: 1.1,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${_formatCompactCurrency(periodSum * anim)} ${_revRange == "7d" ? "last 7 days" : "last 6 months"}',
                            style: GoogleFonts.sora(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: const Color(0xFF040A12),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _rangeChip('7D', '7d'),
                          _rangeChip('6M', '6m'),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Smooth Animated Area Chart
                if (revPoints.isNotEmpty)
                  SizedBox(
                    height: 118,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _AreaLineChartPainter(
                        values: revPoints.map((e) => e.total).toList(),
                        maxVal: revMax > 0 ? revMax : 100,
                        lineColor: AppColors.cyan,
                        progress: anim,
                      ),
                    ),
                  ),
                if (revPoints.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: revPoints
                        .map((p) => Text(
                              p.label,
                              style: AppColors.geistMedium(9).copyWith(color: Colors.white54),
                            ))
                        .toList(),
                  ),
                ],
                const SizedBox(height: 14),

                // Merch vs Tier Proportion Bar
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: SizedBox(
                    height: 7,
                    child: Row(
                      children: [
                        Flexible(
                          flex: math.max(1, (merchPct * 100 * anim).round()),
                          child: Container(color: AppColors.cyan),
                        ),
                        Flexible(
                          flex: math.max(1, (tierPct * 100 * anim).round()),
                          child: Container(color: const Color(0xFF22C55E)),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _legendDot(AppColors.cyan, 'Merch ${_formatCompactCurrency(kpi.merchRevenue * anim)}'),
                    const SizedBox(width: 14),
                    _legendDot(const Color(0xFF22C55E), 'Tiers ${_formatCompactCurrency(kpi.tierRevenue * anim)}'),
                    const Spacer(),
                    if (revMax > 0)
                      Text(
                        'Peak ${_formatCompactCurrency(revMax)}',
                        style: AppColors.geistBold(9).copyWith(color: Colors.white54),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 2. NEW SIGNUPS (7D BAR CHART)
        if (signups.isNotEmpty)
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 750),
            curve: Curves.easeOutCubic,
            builder: (context, anim, _) => Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF0A1929),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'NEW SIGNUPS (7 DAYS)',
                        style: AppColors.geistBold(10).copyWith(
                          color: const Color(0xFFF59E0B),
                          letterSpacing: 1.1,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '+${(signupSum * anim).round()} joined',
                        style: AppColors.soraBold(12).copyWith(color: Colors.white),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: signupSum > 0 ? 70 : 36,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: signups.map((pt) {
                        final targetRatio = signupMax > 0 ? (pt.count / signupMax).clamp(0.08, 1.0) : 0.08;
                        final ratio = (targetRatio * anim).clamp(0.04, 1.0);
                        return Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              if (pt.count > 0)
                                Opacity(
                                  opacity: anim,
                                  child: Padding(
                                    padding: const EdgeInsets.only(bottom: 3),
                                    child: Text(
                                      '${pt.count}',
                                      style: AppColors.geistBold(9).copyWith(color: AppColors.cyan),
                                    ),
                                  ),
                                ),
                              Flexible(
                                child: FractionallySizedBox(
                                  heightFactor: ratio,
                                  child: Container(
                                    width: 18,
                                    decoration: BoxDecoration(
                                      color: pt.count > 0
                                          ? AppColors.cyan
                                          : Colors.white.withValues(alpha: 0.08),
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                pt.label,
                                style: AppColors.geistRegular(9).copyWith(color: Colors.white54),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _rangeChip(String label, String value) {
    final active = _revRange == value;
    return GestureDetector(
      onTap: () => setState(() => _revRange = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: active ? AppColors.cyan : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: AppColors.geistBold(10).copyWith(
            color: active ? const Color(0xFF040A12) : Colors.white54,
          ),
        ),
      ),
    );
  }

  Widget _legendDot(Color color, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 5),
        Text(text, style: AppColors.geistBold(10).copyWith(color: Colors.white70)),
      ],
    );
  }
}

class _AreaLineChartPainter extends CustomPainter {
  final List<double> values;
  final double maxVal;
  final Color lineColor;
  final double progress;

  _AreaLineChartPainter({
    required this.values,
    required this.maxVal,
    required this.lineColor,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;

    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 1;

    for (final frac in [0.25, 0.5, 0.75, 1.0]) {
      final y = size.height * frac;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    const topPad = 10.0;
    const bottomPad = 6.0;
    final chartH = size.height - topPad - bottomPad;
    final stepX = values.length > 1 ? size.width / (values.length - 1) : size.width;

    final points = <Offset>[];
    for (int i = 0; i < values.length; i++) {
      final norm = maxVal > 0 ? (values[i] / maxVal).clamp(0.0, 1.0) : 0.0;
      final x = values.length > 1 ? i * stepX : size.width / 2;
      final y = topPad + chartH * (1.0 - norm * progress);
      points.add(Offset(x, y));
    }

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width * progress.clamp(0.0, 1.0), size.height));

    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (int i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final ctrlX = (p0.dx + p1.dx) / 2;
      linePath.cubicTo(ctrlX, p0.dy, ctrlX, p1.dy, p1.dx, p1.dy);
    }

    final fillPath = Path.from(linePath)
      ..lineTo(points.last.dx, size.height)
      ..lineTo(points.first.dx, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          lineColor.withValues(alpha: 0.30 * progress),
          lineColor.withValues(alpha: 0.01),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawPath(fillPath, fillPaint);

    final glowPaint = Paint()
      ..color = lineColor.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawPath(linePath, glowPaint);

    final strokePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(linePath, strokePaint);

    final dotFill = Paint()..color = lineColor;
    final dotStroke = Paint()
      ..color = const Color(0xFF0A1929)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    for (final pt in points) {
      canvas.drawCircle(pt, 4.0 * progress, dotFill);
      canvas.drawCircle(pt, 4.0 * progress, dotStroke);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AreaLineChartPainter oldDelegate) {
    return oldDelegate.values != values ||
        oldDelegate.maxVal != maxVal ||
        oldDelegate.progress != progress;
  }
}

