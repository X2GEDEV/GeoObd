import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../state/obd_provider.dart';
import '../widgets/glass_card.dart';

/// GeoOBD Vehicle Health Report screen ("ანგარიში").
class ReportScreen extends StatelessWidget {
  const ReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final obd = context.watch<ObdProvider>();
    final accent = obd.accent.primary;
    final isKa = obd.isKa;

    final faultCount = obd.dtcs.length;
    final volt = obd.sensorValue('0142', fallback: obd.vehicleInfo.adapterVoltage ?? 0);
    final coolant = obd.sensorValue('0105');
    final score = (100 - faultCount * 18 - (volt > 0 && volt < 12.0 ? 12 : 0))
        .clamp(20, 100);
    final scoreColor = score >= 85
        ? AppColors.statusOk
        : (score >= 60 ? AppColors.statusWarn : AppColors.statusError);

    return Scaffold(
      appBar: AppBar(
        title: Text(isKa ? 'მანქანის ანგარიში' : 'Vehicle Health Report'),
        actions: [
          IconButton(
            onPressed: () {
              final summary = _buildTextReport(obd, score);
              Clipboard.setData(ClipboardData(text: summary));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    isKa
                        ? 'ანგარიში დაკოპირდა ბუფერში'
                        : 'Health report copied to clipboard',
                  ),
                ),
              );
            },
            icon: Icon(Icons.copy_rounded, color: accent),
            tooltip: isKa ? 'დაკოპირება' : 'Copy Report',
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
          physics: const BouncingScrollPhysics(),
          children: [
            // Overall Health Score Card
            GlassCard(
              padding: const EdgeInsets.all(22),
              borderColor: scoreColor.withValues(alpha: 0.45),
              child: Row(
                children: [
                  SizedBox(
                    width: 82,
                    height: 82,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 82,
                          height: 82,
                          child: CircularProgressIndicator(
                            value: score / 100.0,
                            strokeWidth: 7,
                            backgroundColor: const Color(0xFF28253E),
                            color: scoreColor,
                          ),
                        ),
                        Text(
                          '$score%',
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w900,
                            color: scoreColor,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          obd.vehicleTitle,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          obd.vehicleSubtitle,
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          score >= 85
                              ? (isKa ? 'მდგომარეობა: შესანიშნავი' : 'Condition: Excellent')
                              : score >= 60
                                  ? (isKa ? 'მდგომარეობა: საჭიროებს ყურადღებას' : 'Condition: Needs Attention')
                                  : (isKa ? 'მდგომარეობა: სასწრაფო შემოწმება' : 'Condition: Immediate Service'),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: scoreColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // System Checklist
            GlassCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isKa ? 'სისტემების შეჯამება' : 'Systems Overview',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  _ReportRow(
                    icon: Icons.warning_amber_rounded,
                    label: isKa ? 'აქტიური შეცდომები (DTC)' : 'Active Trouble Codes',
                    value: faultCount == 0
                        ? (isKa ? '0 (მწყობრშია)' : '0 (Clean)')
                        : '$faultCount (${obd.dtcs.map((e) => e.code).join(', ')})',
                    color: faultCount == 0 ? AppColors.statusOk : AppColors.statusError,
                  ),
                  _ReportRow(
                    icon: Icons.battery_charging_full_rounded,
                    label: isKa ? 'აკუმულატორი / დამუხტვა' : 'Battery / Alternator',
                    value: volt > 0 ? '${volt.toStringAsFixed(2)} V' : '--',
                    color: volt == 0
                        ? AppColors.textMuted
                        : (volt >= 12.2 ? AppColors.statusOk : AppColors.statusWarn),
                  ),
                  _ReportRow(
                    icon: Icons.thermostat_rounded,
                    label: isKa ? 'გაგრილების სისტემა' : 'Cooling System',
                    value: obd.sensors['0105']?.value != null ? '${coolant.round()} °C' : '--',
                    color: coolant > 105 ? AppColors.statusError : AppColors.statusOk,
                  ),
                  _ReportRow(
                    icon: Icons.qr_code_rounded,
                    label: 'VIN',
                    value: obd.vehicleInfo.vin ?? '--',
                    color: accent,
                  ),
                  _ReportRow(
                    icon: Icons.cable_rounded,
                    label: isKa ? 'OBD2 პროტოკოლი' : 'OBD2 Protocol',
                    value: obd.vehicleInfo.protocolName ?? '--',
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _buildTextReport(ObdProvider obd, int score) {
    final codes = obd.dtcs.isEmpty ? 'None' : obd.dtcs.map((e) => '${e.code} (${e.titleKa})').join(', ');
    return 'GeoOBD Diagnostic Report\n'
        'Vehicle: ${obd.vehicleTitle} (${obd.vehicleSubtitle})\n'
        'VIN: ${obd.vehicleInfo.vin ?? 'N/A'}\n'
        'Health Score: $score%\n'
        'DTCs: $codes\n'
        'Battery: ${obd.sensorValue('0142').toStringAsFixed(2)} V\n'
        'Coolant: ${obd.sensorValue('0105').round()} °C';
  }
}

class _ReportRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _ReportRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 19, color: color),
          const SizedBox(width: 11),
          Expanded(
            child: Text(label, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
