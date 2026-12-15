import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../state/obd_provider.dart';
import '../widgets/glass_card.dart';

/// GeoOBD Scan History tab ("ისტორია").
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final obd = context.watch<ObdProvider>();
    final accent = obd.accent.primary;
    final isKa = obd.isKa;
    final history = obd.scanHistory;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
        physics: const BouncingScrollPhysics(),
        children: [
          Text(
            isKa ? 'დიაგნოსტიკის ისტორია' : 'Diagnostic History',
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),
          if (history.isEmpty)
            GlassCard(
              padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
              child: Column(
                children: [
                  Icon(Icons.history_rounded, size: 46, color: accent.withValues(alpha: 0.7)),
                  const SizedBox(height: 12),
                  Text(
                    isKa ? 'ისტორია ცარიელია' : 'No Scan History Yet',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isKa
                        ? 'ჩაატარეთ დიაგნოსტიკა და ყველა სკანირების შედეგი აქ შეინახება.'
                        : 'Run a diagnostic scan and every session will be logged here.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                  ),
                ],
              ),
            )
          else
            ...history.map((item) {
              final hasFaults = item.dtcCodes.isNotEmpty;
              final badgeColor = hasFaults ? AppColors.statusError : AppColors.statusOk;
              final ts =
                  '${item.timestamp.hour.toString().padLeft(2, '0')}:${item.timestamp.minute.toString().padLeft(2, '0')}';

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: GlassCard(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          hasFaults ? Icons.warning_amber_rounded : Icons.check_circle_rounded,
                          color: badgeColor,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.vehicleName,
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              hasFaults
                                  ? '${item.dtcCodes.length} DTC: ${item.dtcCodes.join(', ')}'
                                  : (isKa ? 'შეცდომები არ მოიძებნა' : 'No faults found'),
                              style: TextStyle(
                                fontSize: 12,
                                color: hasFaults ? AppColors.statusError : AppColors.statusOk,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        ts,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
