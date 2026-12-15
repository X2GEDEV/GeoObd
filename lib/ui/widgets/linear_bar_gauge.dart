import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Motorsport LED-segmented linear bar gauge (ideal for Turbo Boost, Load, Throttle).
class LinearBarGauge extends StatelessWidget {
  final String label;
  final String unit;
  final double value;
  final double min;
  final double max;
  final double? warnThreshold;
  final double? dangerThreshold;
  final int decimals;
  final Color accentColor;
  final int segments;

  const LinearBarGauge({
    super.key,
    required this.label,
    required this.unit,
    required this.value,
    required this.min,
    required this.max,
    required this.accentColor,
    this.warnThreshold,
    this.dangerThreshold,
    this.decimals = 2,
    this.segments = 24,
  });

  @override
  Widget build(BuildContext context) {
    final norm = ((value - min) / (max - min)).clamp(0.0, 1.0);
    final activeCount = (norm * segments).round();

    Color currentColor = accentColor;
    if (dangerThreshold != null && value >= dangerThreshold!) {
      currentColor = AppColors.statusError;
    } else if (warnThreshold != null && value >= warnThreshold!) {
      currentColor = AppColors.statusWarn;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label.toUpperCase(),
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
                letterSpacing: 1.0,
              ),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  value >= 0 && min < 0
                      ? '+${value.toStringAsFixed(decimals)}'
                      : value.toStringAsFixed(decimals),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: currentColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  unit,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 14,
          child: Row(
            children: List.generate(segments, (i) {
              final segValue = min + ((i + 1) / segments) * (max - min);
              final isLit = i < activeCount;
              Color segColor = accentColor;
              if (dangerThreshold != null && segValue >= dangerThreshold!) {
                segColor = AppColors.statusError;
              } else if (warnThreshold != null && segValue >= warnThreshold!) {
                segColor = AppColors.statusWarn;
              }

              return Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 90),
                  margin: EdgeInsets.only(right: i == segments - 1 ? 0 : 2.5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    color: isLit ? segColor : const Color(0xFF1A2434),
                    boxShadow: isLit
                        ? [
                            BoxShadow(
                              color: segColor.withValues(alpha: 0.45),
                              blurRadius: 6,
                            ),
                          ]
                        : null,
                  ),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }
}
