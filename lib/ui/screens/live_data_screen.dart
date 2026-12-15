import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/unit_converter.dart';
import '../../obd/models/connection_device.dart';
import '../../state/obd_provider.dart';
import '../widgets/geo_arc_gauge.dart';
import 'hud_screen.dart';
import 'sensors_screen.dart';

/// GeoOBD Live Data screen matching Screen 3 of the mockup:
/// Segmented category pills + Dual Purple Half-Arc Gauges + Dual Metric Cards + Sensor List.
class LiveDataScreen extends StatefulWidget {
  const LiveDataScreen({super.key});

  @override
  State<LiveDataScreen> createState() => _LiveDataScreenState();
}

class _LiveDataScreenState extends State<LiveDataScreen> {
  int _tab = 0; // 0: ძირითადი, 1: ძრავა, 2: საწვავი, 3: სხვა

  @override
  Widget build(BuildContext context) {
    final obd = context.watch<ObdProvider>();
    final accent = obd.accent.primary;
    final secondary = obd.accent.secondary;
    final isKa = obd.isKa;
    final units = obd.unitSystem;

    final tabs = isKa
        ? ['ძირითადი', 'ძრავა', 'საწვავი', 'ლამბდა / O2', 'სხვა']
        : ['Main', 'Engine', 'Fuel', 'O2 / Cat', 'Other'];

    return Scaffold(
      appBar: AppBar(
        title: Text(isKa ? 'Live მონაცემები' : 'Live Data'),
        actions: [
          IconButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SensorsScreen(showBackButton: true)),
            ),
            icon: Icon(Icons.show_chart_rounded, color: accent),
            tooltip: isKa ? 'გრაფიკები' : 'Live Charts',
          ),
          IconButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const HudScreen()),
            ),
            icon: Icon(Icons.flip_rounded, color: accent),
            tooltip: 'HUD',
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 26),
          physics: const BouncingScrollPhysics(),
          children: [
            // Top Category Pill Bar (ძირითადი | ძრავა | საწვავი | სხვა)
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppColors.bgCard,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: Row(
                children: List.generate(tabs.length, (i) {
                  final active = _tab == i;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _tab = i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(
                          color: active ? accent : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          tabs[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                            color: active ? Colors.white : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),

            // Demo scenario quick switcher when running in Demo Simulator
            if (obd.isConnected && obd.activeDevice?.type == AdapterTransportType.demo) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 32,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: DemoScenario.values.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) {
                    final sc = DemoScenario.values[idx];
                    final active = obd.demoScenario == sc;
                    return ChoiceChip(
                      label: Text(
                        sc.label(isKa),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: active ? Colors.white : AppColors.textSecondary,
                        ),
                      ),
                      selected: active,
                      selectedColor: accent,
                      backgroundColor: AppColors.bgCard,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => obd.setDemoScenario(sc),
                    );
                  },
                ),
              ),
            ],

            const SizedBox(height: 14),

            if (_tab == 0) _buildMainTab(obd, accent, secondary, isKa, units),
            if (_tab == 1) _buildEngineTab(obd, accent, secondary, isKa, units),
            if (_tab == 2) _buildFuelTab(obd, accent, secondary, isKa, units),
            if (_tab == 3) _buildEmissionsTab(obd, accent, secondary, isKa, units),
            if (_tab == 4) _buildOtherTab(obd, accent, isKa, units),

            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SensorsScreen(showBackButton: true),
                  ),
                ),
                icon: Icon(Icons.list_alt_rounded, color: accent, size: 19),
                label: Text(
                  isKa
                      ? 'ყველა 70+ Live სენსორი და გრაფიკი'
                      : 'View All 70+ Live Sensors & Charts',
                  style: TextStyle(color: accent, fontWeight: FontWeight.w700),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: accent.withValues(alpha: 0.45)),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMainTab(
    ObdProvider obd,
    Color accent,
    Color secondary,
    bool isKa,
    UnitSystem units,
  ) {
    final rpm = obd.sensorValue('010C');
    final speed = UnitConverter.speed(obd.sensorValue('010D'), units);
    final coolant = UnitConverter.temperature(obd.sensorValue('0105'), units);
    final stft = obd.sensorValue('0106');
    final maf = obd.sensorValue('0110');
    final map = obd.sensorValue('010B');
    final load = obd.sensorValue('0104');
    final volt = obd.sensorValue('0142', fallback: obd.vehicleInfo.adapterVoltage ?? 0);

    return Column(
      children: [
        // Dual Half-Arc Purple Gauges (RPM + Speed)
        Row(
          children: [
            Expanded(
              child: GeoArcGauge(
                title: isKa ? 'ძრავის ბრუნი' : 'Engine RPM',
                unit: 'RPM',
                value: rpm,
                min: 0,
                max: 8000,
                minLabel: '0',
                maxLabel: '8,000',
                primaryColor: accent,
                secondaryColor: secondary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GeoArcGauge(
                title: isKa ? 'სიჩქარე' : 'Vehicle Speed',
                unit: UnitConverter.speedUnit(units, isKa),
                value: speed,
                min: 0,
                max: units == UnitSystem.metric ? 240 : 160,
                primaryColor: accent,
                secondaryColor: secondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Dual Metric Cards (Coolant Temp + STFT Fuel Trim)
        Row(
          children: [
            Expanded(
              child: _BigMetricCard(
                icon: Icons.thermostat_rounded,
                value: obd.sensors['0105']?.value != null
                    ? '${coolant.round()}${UnitConverter.tempUnit(units)}'
                    : '--',
                label: isKa ? 'გაგრილების ტემპერატურა' : 'Coolant Temperature',
                accent: accent,
                isWarn: obd.sensorValue('0105') >= 102,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _BigMetricCard(
                icon: Icons.local_gas_station_rounded,
                value: obd.sensors['0106']?.value != null
                    ? '${stft.toStringAsFixed(1)}%'
                    : '--',
                label: isKa ? 'საწვავის კორექცია (STFT)' : 'Fuel Trim (STFT)',
                accent: accent,
                isWarn: stft.abs() >= 12,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Grouped Telemetry List Card (MAF, MAP, Load, Voltage)
        _GroupedSensorList(
          accent: accent,
          rows: [
            _SensorRowData(
              icon: Icons.air_rounded,
              label: isKa ? 'MAF (ჰაერის ნაკადი)' : 'MAF (Air Flow)',
              value: obd.sensors['0110']?.value != null ? '${maf.toStringAsFixed(1)} g/s' : '--',
            ),
            _SensorRowData(
              icon: Icons.compress_rounded,
              label: isKa ? 'MAP (წნევის სენსორი)' : 'MAP (Manifold Press.)',
              value: obd.sensors['010B']?.value != null ? '${map.round()} kPa' : '--',
            ),
            _SensorRowData(
              icon: Icons.speed_rounded,
              label: isKa ? 'დატვირთვა' : 'Engine Load',
              value: obd.sensors['0104']?.value != null ? '${load.round()}%' : '--',
            ),
            _SensorRowData(
              icon: Icons.battery_charging_full_rounded,
              label: isKa ? 'ბატარეის ძაბვა' : 'Battery Voltage',
              value: volt > 0 ? '${volt.toStringAsFixed(1)} V' : '--',
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildEngineTab(
    ObdProvider obd,
    Color accent,
    Color secondary,
    bool isKa,
    UnitSystem units,
  ) {
    final boost = UnitConverter.boostBar(obd.sensorValue('CALC_BOOST'), units);
    final throttle = obd.sensorValue('0111');
    final timing = obd.sensorValue('010E');
    final oil = UnitConverter.temperature(obd.sensorValue('015C'), units);
    final iat = UnitConverter.temperature(obd.sensorValue('010F'), units);
    final hp = obd.sensorValue('CALC_HP');

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: GeoArcGauge(
                title: isKa ? 'ტურბო / ბუსტი' : 'Turbo Boost',
                unit: UnitConverter.boostUnit(units),
                value: boost,
                min: units == UnitSystem.metric ? -0.9 : -13,
                max: units == UnitSystem.metric ? 2.0 : 28,
                decimals: units == UnitSystem.metric ? 2 : 1,
                primaryColor: accent,
                secondaryColor: secondary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GeoArcGauge(
                title: isKa ? 'დროსელი' : 'Throttle',
                unit: '%',
                value: throttle,
                min: 0,
                max: 100,
                primaryColor: accent,
                secondaryColor: secondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _GroupedSensorList(
          accent: accent,
          rows: [
            _SensorRowData(
              icon: Icons.bolt_rounded,
              label: isKa ? 'სავარაუდო სიმძლავრე' : 'Estimated Power',
              value: '${hp.round()} HP',
            ),
            _SensorRowData(
              icon: Icons.flash_on_rounded,
              label: isKa ? 'ანთების კუთხე (Timing)' : 'Timing Advance',
              value: '${timing.toStringAsFixed(1)}°',
            ),
            _SensorRowData(
              icon: Icons.water_drop_rounded,
              label: isKa ? 'ზეთის ტემპერატურა' : 'Engine Oil Temp',
              value: '${oil.round()}${UnitConverter.tempUnit(units)}',
            ),
            _SensorRowData(
              icon: Icons.thermostat_auto_rounded,
              label: isKa ? 'შემავალი ჰაერის ტემპ. (IAT)' : 'Intake Air Temp (IAT)',
              value: '${iat.round()}${UnitConverter.tempUnit(units)}',
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFuelTab(
    ObdProvider obd,
    Color accent,
    Color secondary,
    bool isKa,
    UnitSystem units,
  ) {
    final fuel = UnitConverter.fuelConsumption(obd.sensorValue('CALC_FUEL_100'), units);
    final tank = obd.sensorValue('012F');
    final stft = obd.sensorValue('0106');
    final ltft = obd.sensorValue('0107');
    final rail = UnitConverter.pressureKpa(obd.sensorValue('0123'), units);

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: GeoArcGauge(
                title: isKa ? 'მყისიერი წვა' : 'Instant Fuel',
                unit: UnitConverter.fuelUnit(units, isKa),
                value: fuel,
                min: 0,
                max: units == UnitSystem.metric ? 30 : 60,
                decimals: 1,
                primaryColor: accent,
                secondaryColor: secondary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GeoArcGauge(
                title: isKa ? 'საწვავი ავზში' : 'Fuel Tank',
                unit: '%',
                value: tank,
                min: 0,
                max: 100,
                primaryColor: accent,
                secondaryColor: secondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _GroupedSensorList(
          accent: accent,
          rows: [
            _SensorRowData(
              icon: Icons.tune_rounded,
              label: isKa ? 'მოკლე კორექცია (STFT B1)' : 'Short Fuel Trim (STFT)',
              value: '${stft >= 0 ? '+' : ''}${stft.toStringAsFixed(1)}%',
            ),
            _SensorRowData(
              icon: Icons.analytics_outlined,
              label: isKa ? 'გრძელი კორექცია (LTFT B1)' : 'Long Fuel Trim (LTFT)',
              value: '${ltft >= 0 ? '+' : ''}${ltft.toStringAsFixed(1)}%',
            ),
            _SensorRowData(
              icon: Icons.compress_rounded,
              label: isKa ? 'საწვავის რეილის წნევა' : 'Fuel Rail Pressure',
              value: '${rail.round()} ${UnitConverter.pressureUnit(units)}',
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildEmissionsTab(
    ObdProvider obd,
    Color accent,
    Color secondary,
    bool isKa,
    UnitSystem units,
  ) {
    final o2b1s1 = obd.sensorValue('0114');
    final o2b1s2 = obd.sensorValue('0115');
    final wbLam = obd.sensorValue('0124', fallback: obd.sensorValue('0144', fallback: 1.0));
    final afr = obd.sensorValue('CALC_AFR', fallback: wbLam * 14.7);
    final cat1 = UnitConverter.temperature(obd.sensorValue('013C'), units);
    final cat2 = UnitConverter.temperature(obd.sensorValue('013E'), units);
    final egt = UnitConverter.temperature(obd.sensorValue('0178'), units);
    final dpf = UnitConverter.temperature(obd.sensorValue('017C'), units);
    final egr = obd.sensorValue('012C');
    final evap = obd.sensorValue('012E');

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: GeoArcGauge(
                title: isKa ? 'ლამბდა (Wideband)' : 'Wideband Lambda',
                unit: 'λ',
                value: wbLam,
                min: 0.6,
                max: 1.5,
                decimals: 3,
                primaryColor: accent,
                secondaryColor: secondary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GeoArcGauge(
                title: isKa ? 'ჰაერი / საწვავი (AFR)' : 'Air-Fuel Ratio',
                unit: ':1',
                value: afr,
                min: 10.0,
                max: 20.0,
                decimals: 1,
                primaryColor: accent,
                secondaryColor: secondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _GroupedSensorList(
          accent: accent,
          rows: [
            _SensorRowData(
              icon: Icons.sensors_rounded,
              label: isKa ? 'წინა ლამბდა (O2 B1S1)' : 'Upstream O2 (B1S1)',
              value: obd.sensors['0114']?.value != null ? '${o2b1s1.toStringAsFixed(3)} V' : '--',
            ),
            _SensorRowData(
              icon: Icons.sensors_outlined,
              label: isKa ? 'უკანა ლამბდა (O2 B1S2)' : 'Downstream O2 (B1S2)',
              value: obd.sensors['0115']?.value != null ? '${o2b1s2.toStringAsFixed(3)} V' : '--',
            ),
            _SensorRowData(
              icon: Icons.local_fire_department_rounded,
              label: isKa ? 'კატალიზატორის ტემპ. (B1S1)' : 'Catalyst Temp (B1S1)',
              value: obd.sensors['013C']?.value != null ? '${cat1.round()}${UnitConverter.tempUnit(units)}' : '--',
            ),
            _SensorRowData(
              icon: Icons.local_fire_department_outlined,
              label: isKa ? 'კატალიზატორის ტემპ. (B1S2)' : 'Catalyst Temp (B1S2)',
              value: obd.sensors['013E']?.value != null ? '${cat2.round()}${UnitConverter.tempUnit(units)}' : '--',
            ),
            _SensorRowData(
              icon: Icons.whatshot_rounded,
              label: isKa ? 'გამონაბოლქვის ტემპ. (EGT)' : 'Exhaust Gas Temp (EGT)',
              value: obd.sensors['0178']?.value != null ? '${egt.round()}${UnitConverter.tempUnit(units)}' : '--',
            ),
            _SensorRowData(
              icon: Icons.filter_alt_outlined,
              label: isKa ? 'DPF ფილტრის ტემპ.' : 'DPF Temperature',
              value: obd.sensors['017C']?.value != null ? '${dpf.round()}${UnitConverter.tempUnit(units)}' : '--',
            ),
            _SensorRowData(
              icon: Icons.recycling_rounded,
              label: isKa ? 'EGR კლაპანი' : 'Commanded EGR',
              value: obd.sensors['012C']?.value != null ? '${egr.toStringAsFixed(1)}%' : '--',
            ),
            _SensorRowData(
              icon: Icons.cloud_sync_outlined,
              label: isKa ? 'EVAP ვენტილაცია' : 'EVAP Purge',
              value: obd.sensors['012E']?.value != null ? '${evap.toStringAsFixed(1)}%' : '--',
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildOtherTab(
    ObdProvider obd,
    Color accent,
    bool isKa,
    UnitSystem units,
  ) {
    final ambient = UnitConverter.temperature(obd.sensorValue('0146'), units);
    final baro = obd.sensorValue('0133', fallback: 101);
    final runtime = obd.sensorValue('011F').round();
    final distClr = UnitConverter.distanceKm(obd.sensorValue('0131'), units);
    final odo = UnitConverter.distanceKm(obd.sensorValue('01A6'), units);
    final hvSoc = obd.sensorValue('015B');
    final torqueNm = obd.sensorValue('CALC_TORQUE_NM');
    final pedal = obd.sensorValue('0149');

    return _GroupedSensorList(
      accent: accent,
      rows: [
        _SensorRowData(
          icon: Icons.speed_rounded,
          label: isKa ? 'ოდომეტრი (ECU)' : 'ECU Odometer',
          value: obd.sensors['01A6']?.value != null
              ? '${odo.round()} ${UnitConverter.distanceUnit(units, isKa)}'
              : '--',
        ),
        _SensorRowData(
          icon: Icons.electric_car_rounded,
          label: isKa ? 'ჰიბრიდის ბატარეა (SOC)' : 'Hybrid Battery (SOC)',
          value: obd.sensors['015B']?.value != null ? '${hvSoc.toStringAsFixed(1)}%' : '--',
        ),
        _SensorRowData(
          icon: Icons.rotate_right_rounded,
          label: isKa ? 'ცოცხალი მბრუნავი მომენტი' : 'Live Engine Torque',
          value: obd.sensors['CALC_TORQUE_NM']?.value != null ? '${torqueNm.round()} Nm' : '--',
        ),
        _SensorRowData(
          icon: Icons.linear_scale_rounded,
          label: isKa ? 'გაზის პედალი (Pedal D)' : 'Accelerator Pedal D',
          value: obd.sensors['0149']?.value != null ? '${pedal.toStringAsFixed(1)}%' : '--',
        ),
        _SensorRowData(
          icon: Icons.wb_sunny_outlined,
          label: isKa ? 'გარე ჰაერის ტემპერატურა' : 'Ambient Air Temp',
          value: '${ambient.round()}${UnitConverter.tempUnit(units)}',
        ),
        _SensorRowData(
          icon: Icons.cloud_outlined,
          label: isKa ? 'ატმოსფერული წნევა' : 'Barometric Pressure',
          value: '${baro.round()} kPa',
        ),
        _SensorRowData(
          icon: Icons.timer_outlined,
          label: isKa ? 'ძრავის მუშაობის დრო' : 'Engine Run Time',
          value: '${runtime ~/ 60}m ${runtime % 60}s',
        ),
        _SensorRowData(
          icon: Icons.route_outlined,
          label: isKa ? 'გარბენი განულების შემდეგ' : 'Dist. Since DTC Clear',
          value: '${distClr.round()} ${UnitConverter.distanceUnit(units, isKa)}',
        ),
        _SensorRowData(
          icon: Icons.network_check_rounded,
          label: isKa ? 'ადაპტერის დაყოვნება' : 'Adapter Latency',
          value: '${obd.latencyMs} ms',
        ),
      ],
    );
  }
}

class _BigMetricCard extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color accent;
  final bool isWarn;

  const _BigMetricCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.accent,
    this.isWarn = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 14),
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isWarn ? AppColors.statusWarn.withValues(alpha: 0.55) : AppColors.borderSubtle,
        ),
      ),
      child: Column(
        children: [
          Icon(icon, size: 28, color: isWarn ? AppColors.statusWarn : accent),
          const SizedBox(height: 10),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: isWarn ? AppColors.statusWarn : AppColors.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11.5,
              color: AppColors.textSecondary,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }
}

class _SensorRowData {
  final IconData icon;
  final String label;
  final String value;
  const _SensorRowData({required this.icon, required this.label, required this.value});
}

class _GroupedSensorList extends StatelessWidget {
  final Color accent;
  final List<_SensorRowData> rows;

  const _GroupedSensorList({required this.accent, required this.rows});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        children: List.generate(rows.length, (i) {
          final r = rows[i];
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(
                  children: [
                    Icon(r.icon, size: 20, color: accent),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        r.label,
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Text(
                      r.value,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              if (i < rows.length - 1)
                const Divider(height: 1, indent: 16, endIndent: 16),
            ],
          );
        }),
      ),
    );
  }
}
