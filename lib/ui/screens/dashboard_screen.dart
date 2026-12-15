import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/unit_converter.dart';
import '../../obd/models/connection_device.dart';
import '../../state/obd_provider.dart';
import '../widgets/connection_pill.dart';
import '../widgets/glass_card.dart';
import '../widgets/linear_bar_gauge.dart';
import '../widgets/radial_gauge.dart';
import '../widgets/telemetry_tile.dart';
import 'hud_screen.dart';

class DashboardScreen extends StatefulWidget {
  final VoidCallback onOpenConnection;

  const DashboardScreen({super.key, required this.onOpenConnection});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _pageIndex = 0; // 0 = Sport Cockpit, 1 = Turbo & Engine

  @override
  Widget build(BuildContext context) {
    final obd = context.watch<ObdProvider>();
    final s = obd.strings;
    final accent = obd.accent.primary;
    final secondary = obd.accent.secondary;

    return SafeArea(
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ConnectionStatusPill(onTap: widget.onOpenConnection),
                  const SizedBox(height: 14),
                  // Cockpit Mode Selector + HUD Launch Button
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: AppColors.bgCard,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.borderSubtle),
                          ),
                          child: Row(
                            children: [
                              _ModeTab(
                                label: s.sportCockpit,
                                selected: _pageIndex == 0,
                                accent: accent,
                                onTap: () => setState(() => _pageIndex = 0),
                              ),
                              _ModeTab(
                                label: s.turboMetrics,
                                selected: _pageIndex == 1,
                                accent: accent,
                                onTap: () => setState(() => _pageIndex = 1),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Tooltip(
                        message: s.hudMode,
                        child: GlassCard(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                          borderRadius: 14,
                          borderColor: accent.withValues(alpha: 0.45),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const HudScreen(),
                              ),
                            );
                          },
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.flip_rounded, size: 17, color: accent),
                              const SizedBox(width: 5),
                              Text(
                                'HUD',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: accent,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Quick-start banner if disconnected
          if (!obd.isConnected)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              sliver: SliverToBoxAdapter(
                child: GlassCard(
                  padding: const EdgeInsets.all(14),
                  borderColor: accent.withValues(alpha: 0.38),
                  glowColor: accent,
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.directions_car_filled_rounded, color: accent, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              obd.isKa ? 'OBD2 ადაპტერი არ არის ჩართული' : 'No OBD2 Adapter Connected',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              obd.isKa
                                  ? 'გაუშვით Demo სიმულატორი ან დააკავშირეთ BLE/Wi-Fi ადაპტერი'
                                  : 'Try the live Demo Car Simulator or connect a BLE/Wi-Fi adapter',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: obd.isBusyConnecting ? null : () => obd.connectDemo(),
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: const Color(0xFF05080D),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          'DEMO',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // Demo Scenario Quick Bar when running in Simulator Mode
          if (obd.isConnected && obd.activeDevice?.type == AdapterTransportType.demo)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              sliver: SliverToBoxAdapter(
                child: SizedBox(
                  height: 34,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: DemoScenario.values.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, idx) {
                      final sc = DemoScenario.values[idx];
                      final active = obd.demoScenario == sc;
                      return ChoiceChip(
                        label: Text(
                          sc.label(obd.isKa),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: active ? const Color(0xFF05080D) : AppColors.textSecondary,
                          ),
                        ),
                        selected: active,
                        selectedColor: accent,
                        backgroundColor: AppColors.bgCard,
                        side: BorderSide(
                          color: active ? accent : AppColors.borderSubtle,
                        ),
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => obd.setDemoScenario(sc),
                      );
                    },
                  ),
                ),
              ),
            ),

          // Active Cockpit Page
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            sliver: SliverToBoxAdapter(
              child: _pageIndex == 0
                  ? _SportCockpitView(obd: obd, accent: accent, secondary: secondary)
                  : _TurboEngineView(obd: obd, accent: accent, secondary: secondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _ModeTab({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? accent.withValues(alpha: 0.16) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: selected ? Border.all(color: accent.withValues(alpha: 0.4)) : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? accent : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _SportCockpitView extends StatelessWidget {
  final ObdProvider obd;
  final Color accent;
  final Color secondary;

  const _SportCockpitView({
    required this.obd,
    required this.accent,
    required this.secondary,
  });

  @override
  Widget build(BuildContext context) {
    final s = obd.strings;
    final units = obd.unitSystem;

    final rpm = obd.sensorValue('010C');
    final speedRaw = obd.sensorValue('010D');
    final speed = UnitConverter.speed(speedRaw, units);
    final maxSpeed = units == UnitSystem.metric ? 260.0 : 160.0;

    final boostRaw = obd.sensorValue('CALC_BOOST');
    final boost = UnitConverter.boostBar(boostRaw, units);
    final coolantRaw = obd.sensorValue('0105');
    final coolant = UnitConverter.temperature(coolantRaw, units);
    final oilRaw = obd.sensorValue('015C');
    final oil = UnitConverter.temperature(oilRaw, units);
    final volt = obd.sensorValue('0142', fallback: obd.vehicleInfo.adapterVoltage ?? 0);
    final throttle = obd.sensorValue('0111');
    final load = obd.sensorValue('0104');
    final fuelRaw = obd.sensorValue('CALC_FUEL_100');
    final fuel = UnitConverter.fuelConsumption(fuelRaw, units);

    return Column(
      children: [
        // Primary Dual Instrument Cluster (RPM & Speed)
        LayoutBuilder(
          builder: (context, constraints) {
            final gaugeSize = ((constraints.maxWidth - 14) / 2).clamp(150.0, 220.0);
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                GlassCard(
                  padding: const EdgeInsets.all(8),
                  borderRadius: 24,
                  child: AutomotiveRadialGauge(
                    label: s.rpm,
                    unit: 'x1000',
                    value: rpm,
                    min: 0,
                    max: 8000,
                    warnStart: 6000,
                    redlineStart: 6800,
                    accentColor: accent,
                    secondaryColor: secondary,
                    size: gaugeSize - 16,
                    tickInterval: 1000,
                    labelDivisor: 1000,
                  ),
                ),
                GlassCard(
                  padding: const EdgeInsets.all(8),
                  borderRadius: 24,
                  child: AutomotiveRadialGauge(
                    label: s.speed,
                    unit: UnitConverter.speedUnit(units, obd.isKa),
                    value: speed,
                    min: 0,
                    max: maxSpeed,
                    warnStart: maxSpeed * 0.65,
                    redlineStart: maxSpeed * 0.85,
                    accentColor: accent,
                    secondaryColor: secondary,
                    size: gaugeSize - 16,
                    tickInterval: units == UnitSystem.metric ? 40 : 20,
                    labelDivisor: 1,
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),

        // Motorsport LED Boost / Vacuum Bar
        GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: LinearBarGauge(
            label: s.boost,
            unit: UnitConverter.boostUnit(units),
            value: boost,
            min: units == UnitSystem.metric ? -0.9 : -13.0,
            max: units == UnitSystem.metric ? 1.8 : 26.0,
            warnThreshold: units == UnitSystem.metric ? 1.3 : 19.0,
            dangerThreshold: units == UnitSystem.metric ? 1.6 : 23.0,
            decimals: units == UnitSystem.metric ? 2 : 1,
            accentColor: accent,
          ),
        ),
        const SizedBox(height: 14),

        // 6 Telemetry Sparkline Tiles (2-column Grid)
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.52,
          children: [
            TelemetryTile(
              title: s.coolant,
              valueText: obd.sensors['0105']?.value != null ? coolant.round().toString() : '--',
              unit: UnitConverter.tempUnit(units),
              icon: Icons.thermostat_rounded,
              accentColor: const Color(0xFF38BDF8),
              history: obd.sensors['0105']?.history ?? const [],
              isWarning: coolantRaw >= 102,
              isDanger: coolantRaw >= 112,
            ),
            TelemetryTile(
              title: s.battery,
              valueText: volt > 0 ? volt.toStringAsFixed(2) : '--',
              unit: 'V',
              icon: Icons.battery_charging_full_rounded,
              accentColor: AppColors.statusOk,
              history: obd.sensors['0142']?.history ?? const [],
              isWarning: volt > 0 && (volt < 12.1 || volt > 14.9),
              isDanger: volt > 0 && (volt < 11.4 || volt > 15.5),
            ),
            TelemetryTile(
              title: s.throttle,
              valueText: obd.sensors['0111']?.value != null ? throttle.toStringAsFixed(0) : '--',
              unit: '%',
              icon: Icons.speed_rounded,
              accentColor: accent,
              history: obd.sensors['0111']?.history ?? const [],
            ),
            TelemetryTile(
              title: s.engineLoad,
              valueText: obd.sensors['0104']?.value != null ? load.toStringAsFixed(0) : '--',
              unit: '%',
              icon: Icons.bolt_rounded,
              accentColor: const Color(0xFFA855F7),
              history: obd.sensors['0104']?.history ?? const [],
              isWarning: load >= 85,
              isDanger: load >= 95,
            ),
            TelemetryTile(
              title: s.fuelConsumption,
              valueText: obd.sensors['CALC_FUEL_100']?.value != null ? fuel.toStringAsFixed(1) : '--',
              unit: UnitConverter.fuelUnit(units, obd.isKa),
              icon: Icons.local_gas_station_rounded,
              accentColor: const Color(0xFFF59E0B),
              history: obd.sensors['CALC_FUEL_100']?.history ?? const [],
            ),
            TelemetryTile(
              title: s.oilTemp,
              valueText: obd.sensors['015C']?.value != null ? oil.round().toString() : '--',
              unit: UnitConverter.tempUnit(units),
              icon: Icons.water_drop_rounded,
              accentColor: const Color(0xFFFB7185),
              history: obd.sensors['015C']?.history ?? const [],
              isWarning: oilRaw >= 118,
              isDanger: oilRaw >= 130,
            ),
          ],
        ),
      ],
    );
  }
}

class _TurboEngineView extends StatelessWidget {
  final ObdProvider obd;
  final Color accent;
  final Color secondary;

  const _TurboEngineView({
    required this.obd,
    required this.accent,
    required this.secondary,
  });

  @override
  Widget build(BuildContext context) {
    final s = obd.strings;
    final units = obd.unitSystem;

    final boost = UnitConverter.boostBar(obd.sensorValue('CALC_BOOST'), units);
    final hp = obd.sensorValue('CALC_HP');
    final maf = obd.sensorValue('0110');
    final timing = obd.sensorValue('010E');
    final iat = UnitConverter.temperature(obd.sensorValue('010F'), units);
    final stft = obd.sensorValue('0106');
    final ltft = obd.sensorValue('0107');
    final rail = UnitConverter.pressureKpa(obd.sensorValue('0123'), units);

    return Column(
      children: [
        GlassCard(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              AutomotiveRadialGauge(
                label: s.boost,
                unit: UnitConverter.boostUnit(units),
                value: boost,
                min: units == UnitSystem.metric ? -1.0 : -14.0,
                max: units == UnitSystem.metric ? 2.0 : 28.0,
                warnStart: units == UnitSystem.metric ? 1.4 : 20.0,
                redlineStart: units == UnitSystem.metric ? 1.7 : 24.0,
                decimals: units == UnitSystem.metric ? 2 : 1,
                accentColor: accent,
                secondaryColor: secondary,
                size: 160,
                tickInterval: units == UnitSystem.metric ? 0.5 : 7,
                labelDivisor: 1,
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    obd.isKa ? 'სიმძლავრე (Est.)' : 'EST. POWER',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textMuted,
                      letterSpacing: 1,
                    ),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        hp.round().toString(),
                        style: TextStyle(
                          fontSize: 38,
                          fontWeight: FontWeight.w900,
                          color: accent,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 5),
                      const Text(
                        'HP',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${s.maf}: ${maf.toStringAsFixed(1)} g/s',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${s.timing}: ${timing.toStringAsFixed(1)}°',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.52,
          children: [
            TelemetryTile(
              title: s.stft,
              valueText: '${stft >= 0 ? '+' : ''}${stft.toStringAsFixed(1)}',
              unit: '%',
              icon: Icons.tune_rounded,
              accentColor: accent,
              history: obd.sensors['0106']?.history ?? const [],
              isWarning: stft.abs() >= 10,
              isDanger: stft.abs() >= 18,
            ),
            TelemetryTile(
              title: s.ltft,
              valueText: '${ltft >= 0 ? '+' : ''}${ltft.toStringAsFixed(1)}',
              unit: '%',
              icon: Icons.analytics_outlined,
              accentColor: const Color(0xFF10B981),
              history: obd.sensors['0107']?.history ?? const [],
              isWarning: ltft.abs() >= 10,
              isDanger: ltft.abs() >= 18,
            ),
            TelemetryTile(
              title: s.intakeTemp,
              valueText: iat.round().toString(),
              unit: UnitConverter.tempUnit(units),
              icon: Icons.air_rounded,
              accentColor: const Color(0xFF38BDF8),
              history: obd.sensors['010F']?.history ?? const [],
            ),
            TelemetryTile(
              title: obd.isKa ? 'რეილის წნევა' : 'FUEL RAIL',
              valueText: rail.round().toString(),
              unit: UnitConverter.pressureUnit(units),
              icon: Icons.compress_rounded,
              accentColor: const Color(0xFFF59E0B),
              history: obd.sensors['0123']?.history ?? const [],
            ),
          ],
        ),
      ],
    );
  }
}
