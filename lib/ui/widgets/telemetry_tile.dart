import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../obd/models/obd_pid.dart';
import 'glass_card.dart';

/// Compact digital telemetry tile with live mini sparkline and threshold badge.
class TelemetryTile extends StatelessWidget {
  final String title;
  final String valueText;
  final String unit;
  final IconData icon;
  final Color accentColor;
  final List<TelemetryPoint> history;
  final bool isWarning;
  final bool isDanger;
  final VoidCallback? onTap;

  const TelemetryTile({
    super.key,
    required this.title,
    required this.valueText,
    required this.unit,
    required this.icon,
    required this.accentColor,
    this.history = const [],
    this.isWarning = false,
    this.isDanger = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = isDanger
        ? AppColors.statusError
        : (isWarning ? AppColors.statusWarn : accentColor);

    return GlassCard(
      padding: const EdgeInsets.all(13),
      borderRadius: 18,
      borderColor: isDanger
          ? AppColors.statusError.withValues(alpha: 0.6)
          : (isWarning ? AppColors.statusWarn.withValues(alpha: 0.5) : null),
      glowColor: isDanger ? AppColors.statusError : null,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: activeColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 15, color: activeColor),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Flexible(
                      child: Text(
                        valueText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                          color: isDanger ? AppColors.statusError : AppColors.textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      unit,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: activeColor,
                      ),
                    ),
                  ],
                ),
              ),
              if (history.length >= 2)
                SizedBox(
                  width: 46,
                  height: 20,
                  child: CustomPaint(
                    painter: _SparklinePainter(
                      points: history.length > 24
                          ? history.sublist(history.length - 24)
                          : history,
                      color: activeColor,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  final List<TelemetryPoint> points;
  final Color color;

  _SparklinePainter({required this.points, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    double minV = points.first.value;
    double maxV = points.first.value;
    for (final p in points) {
      if (p.value < minV) minV = p.value;
      if (p.value > maxV) maxV = p.value;
    }
    final range = (maxV - minV).abs() < 0.001 ? 1.0 : (maxV - minV);

    final path = Path();
    for (int i = 0; i < points.length; i++) {
      final x = (i / (points.length - 1)) * size.width;
      final y = size.height - ((points[i].value - minV) / range) * size.height;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter old) => true;
}
