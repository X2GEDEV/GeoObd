import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../obd/models/obd_pid.dart';
import '../../obd/protocol/obd_pid_registry.dart';
import '../../state/obd_provider.dart';
import '../widgets/glass_card.dart';

class SensorsScreen extends StatefulWidget {
  final bool showBackButton;

  const SensorsScreen({super.key, this.showBackButton = false});

  @override
  State<SensorsScreen> createState() => _SensorsScreenState();
}

class _SensorsScreenState extends State<SensorsScreen> {
  String _query = '';
  PidCategory? _category;

  static const List<Color> _seriesColors = [
    Color(0xFF00E5FF),
    Color(0xFFFF9F0A),
    Color(0xFF10B981),
  ];

  @override
  Widget build(BuildContext context) {
    final obd = context.watch<ObdProvider>();
    final s = obd.strings;
    final accent = obd.accent.primary;

    final filteredPids = ObdPidRegistry.all.where((pid) {
      if (_category != null && pid.category != _category) return false;
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return pid.nameEn.toLowerCase().contains(q) ||
          pid.nameKa.toLowerCase().contains(q) ||
          pid.shortName.toLowerCase().contains(q) ||
          pid.id.toLowerCase().contains(q);
    }).toList();

    final body = SafeArea(
      child: Column(
        children: [
          // Top Header + Live Multi-Channel Oscilloscope Chart
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      s.sensorsTitle,
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                    ),
                    TextButton.icon(
                      onPressed: obd.toggleChartPaused,
                      icon: Icon(
                        obd.chartPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                        size: 18,
                        color: accent,
                      ),
                      label: Text(
                        obd.chartPaused ? s.resumeChart : s.pauseChart,
                        style: TextStyle(color: accent, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _LiveTelemetryChartCard(
                  obd: obd,
                  seriesColors: _seriesColors,
                ),
                const SizedBox(height: 12),
                // Search Bar
                TextField(
                  onChanged: (v) => setState(() => _query = v),
                  style: const TextStyle(fontSize: 13.5),
                  decoration: InputDecoration(
                    hintText: s.searchSensors,
                    hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 13),
                    prefixIcon: const Icon(Icons.search_rounded, color: AppColors.textSecondary, size: 20),
                    filled: true,
                    fillColor: AppColors.bgCard,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.borderSubtle),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.borderSubtle),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: accent),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                // Category Filter Bar
                SizedBox(
                  height: 32,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _CatPill(
                        label: obd.isKa ? 'ყველა' : 'All',
                        selected: _category == null,
                        accent: accent,
                        onTap: () => setState(() => _category = null),
                      ),
                      ...PidCategory.values.map(
                        (c) => Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: _CatPill(
                            label: _catLabel(c, obd.isKa),
                            selected: _category == c,
                            accent: accent,
                            onTap: () => setState(() => _category = c),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Live PID List
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              physics: const BouncingScrollPhysics(),
              itemCount: filteredPids.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, idx) {
                final def = filteredPids[idx];
                final state = obd.sensors[def.id];
                final pinIndex = obd.pinnedChartPids.indexOf(def.id);
                final isPinned = pinIndex != -1;
                final pinColor = isPinned ? _seriesColors[pinIndex % _seriesColors.length] : null;
                final val = state?.value;

                return GlassCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  borderRadius: 16,
                  borderColor: pinColor?.withValues(alpha: 0.65),
                  onTap: () => obd.toggleChartPid(def.id),
                  child: Row(
                    children: [
                      Container(
                        width: 4,
                        height: 34,
                        decoration: BoxDecoration(
                          color: pinColor ?? AppColors.borderSubtle,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              def.name(obd.isKa),
                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              state?.minSeen != null
                                  ? '${def.id} • ${s.minVal}: ${state!.minSeen!.toStringAsFixed(def.decimals)}  ${s.maxVal}: ${state.maxSeen!.toStringAsFixed(def.decimals)}'
                                  : def.id,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textMuted,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            val != null ? val.toStringAsFixed(def.decimals) : '--',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: pinColor ?? AppColors.textPrimary,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          Text(
                            def.unit,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );

    if (widget.showBackButton) {
      return Scaffold(
        appBar: AppBar(title: Text(s.sensorsTitle)),
        body: body,
      );
    }
    return body;
  }

  String _catLabel(PidCategory c, bool isKa) {
    switch (c) {
      case PidCategory.engine:
        return isKa ? 'ძრავა' : 'Engine';
      case PidCategory.fuel:
        return isKa ? 'საწვავი' : 'Fuel';
      case PidCategory.airBoost:
        return isKa ? 'ტურბო / ჰაერი' : 'Air & Boost';
      case PidCategory.emissions:
        return isKa ? 'ლამბდა / O2' : 'O2 & Emissions';
      case PidCategory.temperature:
        return isKa ? 'ტემპერატურა' : 'Temp';
      case PidCategory.electrical:
        return isKa ? 'ელექტრო / HV' : 'Electrical';
      case PidCategory.trip:
        return isKa ? 'სიჩქარე / გზა' : 'Trip & ODO';
    }
  }
}

class _LiveTelemetryChartCard extends StatelessWidget {
  final ObdProvider obd;
  final List<Color> seriesColors;

  const _LiveTelemetryChartCard({
    required this.obd,
    required this.seriesColors,
  });

  @override
  Widget build(BuildContext context) {
    final pinned = obd.pinnedChartPids;
    final lineBars = <LineChartBarData>[];

    for (int i = 0; i < pinned.length; i++) {
      final state = obd.sensors[pinned[i]];
      if (state == null || state.history.length < 2) continue;
      final def = state.definition;
      final span = (def.max - def.min).abs() < 0.001 ? 1.0 : (def.max - def.min);
      final color = seriesColors[i % seriesColors.length];

      final spots = <FlSpot>[];
      for (int x = 0; x < state.history.length; x++) {
        final normY = (((state.history[x].value - def.min) / span) * 100.0).clamp(0.0, 100.0);
        spots.add(FlSpot(x.toDouble(), normY));
      }

      lineBars.add(
        LineChartBarData(
          spots: spots,
          isCurved: true,
          curveSmoothness: 0.25,
          color: color,
          barWidth: 2.3,
          dotData: const FlDotData(show: false),
          belowBarData: BarAreaData(
            show: i == 0,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                color.withValues(alpha: 0.22),
                color.withValues(alpha: 0.0),
              ],
            ),
          ),
        ),
      );
    }

    return GlassCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 6,
            children: List.generate(pinned.length, (i) {
              final st = obd.sensors[pinned[i]];
              if (st == null) return const SizedBox.shrink();
              final c = seriesColors[i % seriesColors.length];
              final valText = st.value != null
                  ? '${st.value!.toStringAsFixed(st.definition.decimals)} ${st.definition.unit}'
                  : '--';
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: c),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '${st.definition.shortName}: $valText',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: c,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              );
            }),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 130,
            child: lineBars.isEmpty
                ? Center(
                    child: Text(
                      obd.strings.tapSensorToChart,
                      style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                    ),
                  )
                : LineChart(
                    LineChartData(
                      minY: 0,
                      maxY: 100,
                      clipData: const FlClipData.all(),
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        horizontalInterval: 25,
                        getDrawingHorizontalLine: (_) => const FlLine(
                          color: Color(0xFF1C2738),
                          strokeWidth: 1,
                        ),
                      ),
                      titlesData: const FlTitlesData(show: false),
                      borderData: FlBorderData(show: false),
                      lineTouchData: const LineTouchData(enabled: false),
                      lineBarsData: lineBars,
                    ),
                    duration: Duration.zero,
                  ),
          ),
        ],
      ),
    );
  }
}

class _CatPill extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _CatPill({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.18) : AppColors.bgCard,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? accent : AppColors.borderSubtle,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: selected ? accent : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
