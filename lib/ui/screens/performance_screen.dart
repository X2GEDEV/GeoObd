import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/unit_converter.dart';
import '../../obd/models/connection_device.dart';
import '../../state/obd_provider.dart';
import '../widgets/glass_card.dart';

class PerformanceScreen extends StatelessWidget {
  final bool showBackButton;

  const PerformanceScreen({super.key, this.showBackButton = false});

  @override
  Widget build(BuildContext context) {
    final obd = context.watch<ObdProvider>();
    final s = obd.strings;
    final accent = obd.accent.primary;
    final units = obd.unitSystem;

    final speedKmh = obd.sensorValue('010D');
    final displaySpeed = UnitConverter.speed(speedKmh, units);
    final targetDisplay = units == UnitSystem.metric ? 100.0 : 60.0;
    final progress = (displaySpeed / targetDisplay).clamp(0.0, 1.0);
    final info = obd.vehicleInfo;

    final statusText = switch (obd.accelState) {
      AccelTimerState.idle => s.stopToArm,
      AccelTimerState.armed => s.armedWaiting,
      AccelTimerState.running => s.runningTest,
      AccelTimerState.finished =>
        '${units == UnitSystem.metric ? s.zeroToHundred : s.zeroToSixty} — ${obd.accelElapsedSec.toStringAsFixed(2)} s',
    };

    final statusColor = switch (obd.accelState) {
      AccelTimerState.idle => AppColors.textSecondary,
      AccelTimerState.armed => AppColors.statusWarn,
      AccelTimerState.running => accent,
      AccelTimerState.finished => AppColors.statusOk,
    };

    final body = SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        physics: const BouncingScrollPhysics(),
        children: [
          Text(
            s.perfTitle,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),

          // 0-100 km/h (0-60 mph) Launch Timer Card
          GlassCard(
            padding: const EdgeInsets.all(20),
            borderColor: statusColor.withValues(alpha: 0.45),
            glowColor: obd.accelState == AccelTimerState.running ? accent : null,
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.timer_rounded, color: accent, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          units == UnitSystem.metric ? s.zeroToHundred : s.zeroToSixty,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    if (obd.bestAccelSec != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.statusOk.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${s.bestTime}: ${obd.bestAccelSec!.toStringAsFixed(2)}s',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.statusOk,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  '${obd.accelElapsedSec.toStringAsFixed(2)} s',
                  style: TextStyle(
                    fontSize: 48,
                    fontWeight: FontWeight.w900,
                    color: statusColor,
                    letterSpacing: -1,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  statusText,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: statusColor,
                  ),
                ),
                const SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 10,
                    backgroundColor: const Color(0xFF1A2536),
                    valueColor: AlwaysStoppedAnimation<Color>(accent),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '0',
                      style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                    ),
                    Text(
                      '${displaySpeed.round()} ${UnitConverter.speedUnit(units, obd.isKa)}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: accent,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      '${targetDisplay.round()} ${UnitConverter.speedUnit(units, obd.isKa)}',
                      style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: obd.isConnected ? obd.armAccelerationTimer : null,
                        icon: const Icon(Icons.flag_rounded, size: 18),
                        label: Text(s.armTest, style: const TextStyle(fontWeight: FontWeight.w700)),
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: const Color(0xFF05080D),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton(
                      onPressed: obd.resetAccelerationTimer,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textSecondary,
                        side: const BorderSide(color: AppColors.borderBright),
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: Text(s.resetTest),
                    ),
                  ],
                ),
                if (obd.isConnected && obd.activeDevice?.type == AdapterTransportType.demo) ...[
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: () {
                      obd.setDemoScenario(DemoScenario.sportAttack);
                      obd.armAccelerationTimer();
                    },
                    child: Text(
                      obd.isKa
                          ? 'გაუშვი Demo 0–100 აჩქარების ტესტი'
                          : 'Run Demo 0–100 Pull Automatically',
                      style: TextStyle(fontSize: 12, color: accent, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ],
            ),
          ),

          if (obd.accelHistory.isNotEmpty) ...[
            const SizedBox(height: 14),
            GlassCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    obd.isKa ? 'ბოლო გაზომვები' : 'Recent Runs',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  ...obd.accelHistory.asMap().entries.map(
                        (e) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '#${e.key + 1}  ${e.value.targetSpeedKmh >= 99 ? '0–100 km/h' : '0–60 mph'}',
                                style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                              ),
                              Text(
                                '${e.value.seconds.toStringAsFixed(2)} s',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: accent,
                                  fontSize: 14,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 16),

          // Vehicle & ECU Identity Card
          GlassCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.memory_rounded, color: accent, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          s.vehicleInfo,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    if (obd.isConnected)
                      TextButton(
                        onPressed: obd.refreshVin,
                        child: Text(s.readVin, style: TextStyle(color: accent, fontSize: 12)),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                _InfoRow(
                  label: s.vinCode,
                  value: info.vin ?? '--',
                  highlight: true,
                  accent: accent,
                ),
                if (info.manufacturerHint != null)
                  _InfoRow(
                    label: obd.isKa ? 'მწარმოებელი (WMI)' : 'Manufacturer (WMI)',
                    value: info.manufacturerHint!,
                  ),
                _InfoRow(label: s.protocol, value: info.protocolName ?? '--'),
                _InfoRow(label: s.adapterVersion, value: info.adapterVersion ?? '--'),
                _InfoRow(
                  label: s.supportedPids,
                  value: info.supportedPids.isEmpty ? '--' : '${info.supportedPids.length} PIDs',
                ),
                _InfoRow(
                  label: obd.isKa ? 'ძრავის მუშაობის დრო' : 'Engine Run Time',
                  value: obd.sensors['011F']?.value != null
                      ? _formatDuration(obd.sensors['011F']!.value!.round())
                      : '--',
                ),
                _InfoRow(
                  label: obd.isKa ? 'გარბენი განულების შემდეგ' : 'Dist. Since DTC Clear',
                  value: obd.sensors['0131']?.value != null
                      ? '${UnitConverter.distanceKm(obd.sensors['0131']!.value!, units).round()} ${UnitConverter.distanceUnit(units, obd.isKa)}'
                      : '--',
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (showBackButton) {
      return Scaffold(
        appBar: AppBar(title: Text(s.perfTitle)),
        body: body,
      );
    }
    return body;
  }

  String _formatDuration(int totalSeconds) {
    final h = totalSeconds ~/ 3600;
    final m = (totalSeconds % 3600) ~/ 60;
    final sec = totalSeconds % 60;
    if (h > 0) return '${h}h ${m}m ${sec}s';
    return '${m}m ${sec}s';
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;
  final Color? accent;

  const _InfoRow({
    required this.label,
    required this.value,
    this.highlight = false,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: highlight ? 13.5 : 12.5,
                fontWeight: highlight ? FontWeight.w800 : FontWeight.w600,
                color: highlight ? (accent ?? AppColors.textPrimary) : AppColors.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
