import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Sleek GeoOBD half-circle gradient arc gauge matching the Live Data cockpit mockup.
class GeoArcGauge extends StatelessWidget {
  final String title;
  final String unit;
  final double value;
  final double min;
  final double max;
  final int decimals;
  final Color primaryColor;
  final Color secondaryColor;
  final String? minLabel;
  final String? maxLabel;

  const GeoArcGauge({
    super.key,
    required this.title,
    required this.unit,
    required this.value,
    required this.min,
    required this.max,
    required this.primaryColor,
    required this.secondaryColor,
    this.decimals = 0,
    this.minLabel,
    this.maxLabel,
  });

  String _formatNum(double v) {
    if (decimals > 0) return v.toStringAsFixed(decimals);
    final rounded = v.round();
    if (rounded >= 1000) {
      final str = rounded.toString();
      return '${str.substring(0, str.length - 3)},${str.substring(str.length - 3)}';
    }
    return rounded.toString();
  }

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(min, max);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: clamped),
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      builder: (context, animVal, _) {
        final norm = ((animVal - min) / (max - min)).clamp(0.0, 1.0);
        return Container(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
          decoration: BoxDecoration(
            color: AppColors.bgCard,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Column(
            children: [
              SizedBox(
                height: 112,
                width: double.infinity,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size(132, 112),
                      painter: _GeoArcPainter(
                        progress: norm,
                        primaryColor: primaryColor,
                        secondaryColor: secondaryColor,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _formatNum(animVal),
                            style: const TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                              letterSpacing: -0.5,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            unit,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      left: 12,
                      bottom: 2,
                      child: Text(
                        minLabel ?? _formatNum(min),
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: AppColors.textMuted,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    Positioned(
                      right: 12,
                      bottom: 2,
                      child: Text(
                        maxLabel ?? _formatNum(max),
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: AppColors.textMuted,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _GeoArcPainter extends CustomPainter {
  final double progress;
  final Color primaryColor;
  final Color secondaryColor;

  const _GeoArcPainter({
    required this.progress,
    required this.primaryColor,
    required this.secondaryColor,
  });

  static const double _startAngle = math.pi * 0.80;
  static const double _sweepAngle = math.pi * 1.40;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.56);
    final radius = math.min(size.width, size.height) * 0.45;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9.5
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF28253E);
    canvas.drawArc(rect, _startAngle, _sweepAngle, false, trackPaint);

    final activeSweep = _sweepAngle * progress;
    if (activeSweep > 0.01) {
      final glowPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.round
        ..color = primaryColor.withValues(alpha: 0.25)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
      canvas.drawArc(rect, _startAngle, activeSweep, false, glowPaint);

      final fgPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9.5
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          startAngle: 0,
          endAngle: _sweepAngle,
          colors: [secondaryColor, primaryColor],
          transform: const GradientRotation(_startAngle),
        ).createShader(rect);
      canvas.drawArc(rect, _startAngle, activeSweep, false, fgPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _GeoArcPainter old) {
    return old.progress != progress || old.primaryColor != primaryColor;
  }
}
