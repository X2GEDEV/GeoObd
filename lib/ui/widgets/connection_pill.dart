import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../obd/models/connection_device.dart';
import '../../state/obd_provider.dart';

/// Floating header pill displaying real-time OBD2 connection status, battery voltage,
/// adapter latency, and quick tap to manage connection.
class ConnectionStatusPill extends StatelessWidget {
  final VoidCallback onTap;

  const ConnectionStatusPill({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final obd = context.watch<ObdProvider>();
    final s = obd.strings;
    final voltage = obd.sensorValue('0142', fallback: obd.vehicleInfo.adapterVoltage ?? 0);

    final (Color dotColor, String title) = switch (obd.status) {
      ObdConnectionStatus.connected => (
          AppColors.statusOk,
          obd.activeDevice?.name ?? s.connected,
        ),
      ObdConnectionStatus.connecting => (AppColors.statusWarn, s.connecting),
      ObdConnectionStatus.initializing => (AppColors.statusInfo, s.initializing),
      ObdConnectionStatus.error => (AppColors.statusError, s.disconnected),
      ObdConnectionStatus.disconnected => (AppColors.textMuted, s.tapToConnect),
    };

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: AppColors.bgCardElevated.withValues(alpha: 0.92),
          border: Border.all(
            color: obd.isConnected
                ? dotColor.withValues(alpha: 0.45)
                : AppColors.borderSubtle,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: dotColor,
                boxShadow: [
                  BoxShadow(
                    color: dotColor.withValues(alpha: 0.6),
                    blurRadius: 8,
                    spreadRadius: 1,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (obd.isConnected)
                    Text(
                      obd.vehicleInfo.protocolName ?? 'ELM327 OBD-II',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            if (obd.isConnected) ...[
              if (voltage > 5)
                _MiniBadge(
                  text: '${voltage.toStringAsFixed(1)}V',
                  color: voltage < 11.8 ? AppColors.statusWarn : AppColors.statusOk,
                ),
              const SizedBox(width: 6),
              _MiniBadge(
                text: '${obd.latencyMs}ms',
                color: obd.accent.primary,
              ),
            ] else ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: obd.accent.primary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  s.connect,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: obd.accent.primary,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  final String text;
  final Color color;

  const _MiniBadge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
