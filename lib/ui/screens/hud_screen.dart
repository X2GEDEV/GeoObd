import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/unit_converter.dart';
import '../../state/obd_provider.dart';

/// High-contrast OLED Heads-Up Display (HUD) with horizontal mirroring for windshield reflection.
class HudScreen extends StatefulWidget {
  const HudScreen({super.key});

  @override
  State<HudScreen> createState() => _HudScreenState();
}

class _HudScreenState extends State<HudScreen> {
  bool _mirrored = true;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final obd = context.watch<ObdProvider>();
    final s = obd.strings;
    final units = obd.unitSystem;
    final accent = obd.accent.primary;

    final speed = UnitConverter.speed(obd.sensorValue('010D'), units);
    final rpm = obd.sensorValue('010C');
    final coolant = UnitConverter.temperature(obd.sensorValue('0105'), units);
    final boost = UnitConverter.boostBar(obd.sensorValue('CALC_BOOST'), units);
    final rpmFrac = (rpm / 7500.0).clamp(0.0, 1.0);

    final hudContent = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // RPM Shift Bar
          Row(
            children: List.generate(24, (i) {
              final lit = (i / 24) < rpmFrac;
              final color = i >= 19
                  ? AppColors.statusError
                  : (i >= 15 ? AppColors.statusWarn : accent);
              return Expanded(
                child: Container(
                  height: 18,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: lit ? color : const Color(0xFF141820),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 28),
          // Giant OLED Speed Readout
          Text(
            speed.round().toString(),
            style: TextStyle(
              fontSize: 132,
              height: 0.95,
              fontWeight: FontWeight.w900,
              color: accent,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            UnitConverter.speedUnit(units, obd.isKa).toUpperCase(),
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: 3,
              color: accent.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 36),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _HudMetric(
                label: 'RPM',
                value: rpm.round().toString(),
                color: rpm > 6500 ? AppColors.statusError : Colors.white,
              ),
              _HudMetric(
                label: s.coolant,
                value: '${coolant.round()}${UnitConverter.tempUnit(units)}',
                color: obd.sensorValue('0105') > 105 ? AppColors.statusError : const Color(0xFF38BDF8),
              ),
              _HudMetric(
                label: 'BOOST',
                value: '${boost >= 0 ? '+' : ''}${boost.toStringAsFixed(1)} ${UnitConverter.boostUnit(units)}',
                color: AppColors.statusOk,
              ),
            ],
          ),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Center(
            child: Transform(
              alignment: Alignment.center,
              transform: _mirrored
                  ? Matrix4.diagonal3Values(-1.0, 1.0, 1.0)
                  : Matrix4.identity(),
              child: hudContent,
            ),
          ),
          Positioned(
            top: 24,
            left: 16,
            right: 16,
            child: SafeArea(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton.icon(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white70),
                    label: Text(s.exitHud, style: const TextStyle(color: Colors.white70)),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => setState(() => _mirrored = !_mirrored),
                    icon: Icon(Icons.flip_rounded, color: accent),
                    label: Text(
                      _mirrored ? '${s.mirrorHud}: ON' : '${s.mirrorHud}: OFF',
                      style: TextStyle(color: accent, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HudMetric extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _HudMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.white54,
            letterSpacing: 1.2,
          ),
        ),
      ],
    );
  }
}
