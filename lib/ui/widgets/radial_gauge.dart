import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Precision automotive radial dial gauge (RPM / Speed / Boost) rendered at 60/120fps.
class AutomotiveRadialGauge extends StatelessWidget {
  final String label;
  final String unit;
  final double value;
  final double min;
  final double max;
  final double? warnStart;
  final double? redlineStart;
  final int decimals;
  final Color accentColor;
  final Color secondaryColor;
  final double size;
  final double tickInterval;
  final double labelDivisor;

  const AutomotiveRadialGauge({
    super.key,
    required this.label,
    required this.unit,
    required this.value,
    required this.min,
    required this.max,
    required this.accentColor,
    required this.secondaryColor,
    this.warnStart,
    this.redlineStart,
    this.decimals = 0,
    this.size = 180,
    this.tickInterval = 1000,
    this.labelDivisor = 1000,
  });

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(min, max);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: clamped),
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      builder: (context, animatedVal, _) {
        final isDanger = redlineStart != null && animatedVal >= redlineStart!;
        final isWarn = !isDanger && warnStart != null && animatedVal >= warnStart!;
        final activeColor = isDanger
            ? AppColors.statusError
            : (isWarn ? AppColors.statusWarn : accentColor);

        return SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: Size(size, size),
                painter: _RadialGaugePainter(
                  value: animatedVal,
                  min: min,
                  max: max,
                  warnStart: warnStart,
                  redlineStart: redlineStart,
                  accentColor: activeColor,
                  secondaryColor: secondaryColor,
                  tickInterval: tickInterval,
                  labelDivisor: labelDivisor,
                ),
              ),
              // Center crisp tabular readout
              Padding(
                padding: EdgeInsets.only(top: size * 0.24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      decimals == 0
                          ? animatedVal.round().toString()
                          : animatedVal.toStringAsFixed(decimals),
                      style: TextStyle(
                        fontSize: size * 0.175,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.8,
                        color: isDanger ? AppColors.statusError : AppColors.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      unit,
                      style: TextStyle(
                        fontSize: size * 0.068,
                        fontWeight: FontWeight.w600,
                        color: activeColor,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      label.toUpperCase(),
                      style: TextStyle(
                        fontSize: size * 0.058,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textMuted,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RadialGaugePainter extends CustomPainter {
  final double value;
  final double min;
  final double max;
  final double? warnStart;
  final double? redlineStart;
  final Color accentColor;
  final Color secondaryColor;
  final double tickInterval;
  final double labelDivisor;

  _RadialGaugePainter({
    required this.value,
    required this.min,
    required this.max,
    required this.warnStart,
    required this.redlineStart,
    required this.accentColor,
    required this.secondaryColor,
    required this.tickInterval,
    required this.labelDivisor,
  });

  static const double _startAngle = math.pi * 0.78; // ~140°
  static const double _sweepAngle = math.pi * 1.44; // ~260°

  double _valToAngle(double v) {
    final norm = ((v - min) / (max - min)).clamp(0.0, 1.0);
    return _startAngle + norm * _sweepAngle;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.45;

    // 1. Subtle recessed carbon dial disc
    final bgPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF141D2B),
          const Color(0xFF0A0F18),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, bgPaint);

    // Outer metallic bezel hairline
    final bezelPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.22),
          AppColors.borderSubtle,
          Colors.white.withValues(alpha: 0.06),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, bezelPaint);

    final arcRadius = radius * 0.85;
    final arcRect = Rect.fromCircle(center: center, radius: arcRadius);

    // 2. Background track arc
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.048
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF1B2638);
    canvas.drawArc(arcRect, _startAngle, _sweepAngle, false, trackPaint);

    // 3. Redline zone background indicator
    if (redlineStart != null && redlineStart! < max) {
      final redStart = _valToAngle(redlineStart!);
      final redSweep = (_startAngle + _sweepAngle) - redStart;
      final redZonePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.048
        ..strokeCap = StrokeCap.round
        ..color = AppColors.statusError.withValues(alpha: 0.28);
      canvas.drawArc(arcRect, redStart, redSweep, false, redZonePaint);
    }

    // 4. Illuminated progress arc with glow
    final valAngle = _valToAngle(value);
    final activeSweep = (valAngle - _startAngle).clamp(0.0, _sweepAngle);
    if (activeSweep > 0.005) {
      final glowPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.064
        ..strokeCap = StrokeCap.round
        ..color = accentColor.withValues(alpha: 0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
      canvas.drawArc(arcRect, _startAngle, activeSweep, false, glowPaint);

      final progressPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.048
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          startAngle: 0.0,
          endAngle: _sweepAngle,
          colors: [secondaryColor, accentColor],
          transform: const GradientRotation(_startAngle),
        ).createShader(arcRect);
      canvas.drawArc(arcRect, _startAngle, activeSweep, false, progressPaint);
    }

    // 5. Precision major & minor ticks + dial numbers
    final totalSteps = ((max - min) / tickInterval).round().clamp(2, 16);
    final minorPerMajor = 4;
    final totalMinor = totalSteps * minorPerMajor;

    for (int i = 0; i <= totalMinor; i++) {
      final frac = i / totalMinor;
      final tickVal = min + frac * (max - min);
      final angle = _startAngle + frac * _sweepAngle;
      final isMajor = i % minorPerMajor == 0;
      final inRedline = redlineStart != null && tickVal >= redlineStart!;

      final outerR = arcRadius - size.width * 0.048;
      final innerR = outerR - (isMajor ? size.width * 0.045 : size.width * 0.022);

      final tickPaint = Paint()
        ..strokeWidth = isMajor ? 1.8 : 1.0
        ..strokeCap = StrokeCap.round
        ..color = inRedline
            ? AppColors.statusError.withValues(alpha: isMajor ? 0.95 : 0.55)
            : (isMajor ? AppColors.textSecondary : AppColors.textMuted.withValues(alpha: 0.6));

      final p1 = Offset(center.dx + outerR * math.cos(angle), center.dy + outerR * math.sin(angle));
      final p2 = Offset(center.dx + innerR * math.cos(angle), center.dy + innerR * math.sin(angle));
      canvas.drawLine(p1, p2, tickPaint);

      if (isMajor && size.width >= 145) {
        final labelVal = (tickVal / labelDivisor).round();
        final textPainter = TextPainter(
          text: TextSpan(
            text: '$labelVal',
            style: TextStyle(
              fontSize: size.width * 0.054,
              fontWeight: FontWeight.w600,
              color: inRedline ? AppColors.statusError : AppColors.textMuted,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        final labelR = innerR - size.width * 0.068;
        final pos = Offset(
          center.dx + labelR * math.cos(angle) - textPainter.width / 2,
          center.dy + labelR * math.sin(angle) - textPainter.height / 2,
        );
        textPainter.paint(canvas, pos);
      }
    }

    // 6. Tapered Motorsport Needle + Center Hub
    final needleLen = arcRadius - size.width * 0.02;
    final needleTip = Offset(
      center.dx + needleLen * math.cos(valAngle),
      center.dy + needleLen * math.sin(valAngle),
    );
    final needleBack = Offset(
      center.dx - (size.width * 0.07) * math.cos(valAngle),
      center.dy - (size.width * 0.07) * math.sin(valAngle),
    );

    final needleGlow = Paint()
      ..color = accentColor.withValues(alpha: 0.45)
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawLine(needleBack, needleTip, needleGlow);

    final needlePaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(needleBack, needleTip, needlePaint);

    // Metallic hub cap
    canvas.drawCircle(
      center,
      size.width * 0.052,
      Paint()..color = const Color(0xFF1F2D42),
    );
    canvas.drawCircle(
      center,
      size.width * 0.028,
      Paint()..color = accentColor,
    );
  }

  @override
  bool shouldRepaint(covariant _RadialGaugePainter old) {
    return old.value != value ||
        old.accentColor != accentColor ||
        old.min != min ||
        old.max != max;
  }
}
