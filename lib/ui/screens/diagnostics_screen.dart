import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/unit_converter.dart';
import '../../obd/models/connection_device.dart';
import '../../obd/models/dtc_code.dart';
import '../../state/obd_provider.dart';
import '../widgets/glass_card.dart';
import 'ai_mechanic_screen.dart';

/// GeoOBD Diagnostics screen matching the crimson-banner + DTC card + purple clear CTA layout.
class DiagnosticsScreen extends StatefulWidget {
  final VoidCallback onOpenConnection;
  final bool showBackButton;

  const DiagnosticsScreen({
    super.key,
    required this.onOpenConnection,
    this.showBackButton = false,
  });

  @override
  State<DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _DiagnosticsScreenState extends State<DiagnosticsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final obd = context.read<ObdProvider>();
      if (obd.isConnected && obd.dtcs.isEmpty && !obd.isScanningDtcs) {
        obd.scanDtcs();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final obd = context.watch<ObdProvider>();
    final s = obd.strings;
    final accent = obd.accent.primary;
    final isKa = obd.isKa;
    final faultCount = obd.dtcs.length;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.showBackButton,
        title: Text(isKa ? 'დიაგნოსტიკა' : 'Diagnostics'),
        actions: [
          if (obd.isConnected)
            IconButton(
              onPressed: obd.isScanningDtcs ? null : obd.scanDtcs,
              icon: obd.isScanningDtcs
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: accent),
                    )
                  : Icon(Icons.refresh_rounded, color: accent),
              tooltip: s.scanNow,
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
                physics: const BouncingScrollPhysics(),
                children: [
                  // Hero Status Card (Red when faults exist, Green when healthy)
                  _StatusHeroBanner(
                    faultCount: faultCount,
                    isScanning: obd.isScanningDtcs,
                    isConnected: obd.isConnected,
                    isKa: isKa,
                    accent: accent,
                    onTapAction: !obd.isConnected
                        ? widget.onOpenConnection
                        : obd.scanDtcs,
                  ),

                  const SizedBox(height: 16),

                  // Demo Quick Faults Helper
                  if (obd.isConnected &&
                      faultCount == 0 &&
                      obd.activeDevice?.type == AdapterTransportType.demo)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Center(
                        child: TextButton.icon(
                          onPressed: obd.injectDemoFaults,
                          icon: Icon(Icons.bug_report_outlined, size: 17, color: accent),
                          label: Text(
                            isKa
                                ? 'Demo შეცდომების სიმულაცია (P0420, P0300)'
                                : 'Simulate Demo DTCs (P0420, P0300)',
                            style: TextStyle(color: accent, fontSize: 12.5),
                          ),
                        ),
                      ),
                    ),

                  // DTC Cards with Left Colored Accent Bar
                  if (obd.dtcs.isNotEmpty)
                    ...obd.dtcs.asMap().entries.map((entry) {
                      final dtc = entry.value;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _GeoDtcCard(
                          dtc: dtc,
                          isKa: isKa,
                          accent: accent,
                          onAskAi: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => AiMechanicScreen(
                                  initialQuestion: isKa
                                      ? 'მანქანამ ამოაგდო შეცდომა ${dtc.code} (${dtc.titleKa}). რას ნიშნავს და როგორ მოვაგვარო?'
                                      : 'My car threw code ${dtc.code} (${dtc.titleEn}). What does it mean and how do I fix it?',
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    }),

                  // Freeze Frame Snapshot (Mode 02)
                  if (obd.freezeFrame.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    GlassCard(
                      padding: const EdgeInsets.all(15),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.ac_unit_rounded, size: 17, color: accent),
                              const SizedBox(width: 8),
                              Text(
                                s.freezeFrame,
                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (obd.freezeFrame['020C'] != null)
                                _MiniChip('RPM', '${obd.freezeFrame['020C']!.round()}'),
                              if (obd.freezeFrame['020D'] != null)
                                _MiniChip(
                                  s.speed,
                                  '${UnitConverter.speed(obd.freezeFrame['020D']!, obd.unitSystem).round()} ${UnitConverter.speedUnit(obd.unitSystem, isKa)}',
                                ),
                              if (obd.freezeFrame['0205'] != null)
                                _MiniChip(
                                  s.coolant,
                                  '${UnitConverter.temperature(obd.freezeFrame['0205']!, obd.unitSystem).round()}${UnitConverter.tempUnit(obd.unitSystem)}',
                                ),
                              if (obd.freezeFrame['0204'] != null)
                                _MiniChip(s.engineLoad, '${obd.freezeFrame['0204']!.round()}%'),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],

                  // I/M Emissions Readiness Monitors
                  if (obd.readinessMonitors.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    GlassCard(
                      padding: const EdgeInsets.all(15),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.eco_rounded, size: 17, color: AppColors.statusOk),
                              const SizedBox(width: 8),
                              Text(
                                s.imReadiness,
                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ...obd.readinessMonitors.where((m) => m.supported).map(
                                (m) => Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 5),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          m.name(isKa),
                                          style: const TextStyle(fontSize: 12.5),
                                        ),
                                      ),
                                      Text(
                                        m.ready ? s.ready : s.notReady,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: m.ready
                                              ? AppColors.statusOk
                                              : AppColors.statusWarn,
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
                ],
              ),
            ),

            // Full-width Vivid Purple Bottom Action Button (matches GeoOBD mockup)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 16),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton.icon(
                  onPressed: !obd.isConnected
                      ? widget.onOpenConnection
                      : (faultCount > 0
                          ? () => _confirmClearDtcs(context, obd)
                          : (obd.isScanningDtcs ? null : obd.scanDtcs)),
                  icon: Icon(
                    !obd.isConnected
                        ? Icons.bluetooth_searching_rounded
                        : (faultCount > 0
                            ? Icons.delete_outline_rounded
                            : Icons.radar_rounded),
                    size: 20,
                  ),
                  label: Text(
                    !obd.isConnected
                        ? (isKa ? 'OBD2 დაკავშირება' : 'Connect OBD2')
                        : (faultCount > 0
                            ? (isKa ? 'შეცდომების წაშლა' : 'Clear Trouble Codes')
                            : (isKa ? 'ხელახალი სკანირება' : 'Scan Again')),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmClearDtcs(BuildContext context, ObdProvider obd) async {
    final s = obd.strings;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgCardElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.borderBright),
        ),
        title: Text(s.clearCodesTitle, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700)),
        content: Text(s.clearCodesBody, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.cancel)),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.statusError),
            child: Text(s.confirmClear),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      final ok = await obd.clearDtcs();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ok
                  ? (obd.isKa ? 'შეცდომები წარმატებით წაიშალა (Mode 04)' : 'Codes cleared successfully')
                  : (obd.isKa ? 'შეცდომების წაშლა ვერ მოხერხდა' : 'Failed to clear codes'),
            ),
          ),
        );
      }
    }
  }
}

class _StatusHeroBanner extends StatelessWidget {
  final int faultCount;
  final bool isScanning;
  final bool isConnected;
  final bool isKa;
  final Color accent;
  final VoidCallback onTapAction;

  const _StatusHeroBanner({
    required this.faultCount,
    required this.isScanning,
    required this.isConnected,
    required this.isKa,
    required this.accent,
    required this.onTapAction,
  });

  @override
  Widget build(BuildContext context) {
    final hasFaults = faultCount > 0;
    final bannerColor = !isConnected
        ? accent
        : (hasFaults ? AppColors.statusError : AppColors.statusOk);

    return GestureDetector(
      onTap: onTapAction,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              bannerColor.withValues(alpha: 0.22),
              bannerColor.withValues(alpha: 0.08),
            ],
          ),
          border: Border.all(
            color: bannerColor.withValues(alpha: 0.38),
          ),
        ),
        child: Column(
          children: [
            if (isScanning)
              SizedBox(
                width: 44,
                height: 44,
                child: CircularProgressIndicator(strokeWidth: 3, color: bannerColor),
              )
            else
              Icon(
                !isConnected
                    ? Icons.bluetooth_searching_rounded
                    : (hasFaults ? Icons.warning_amber_rounded : Icons.verified_rounded),
                size: 48,
                color: bannerColor,
              ),
            const SizedBox(height: 12),
            Text(
              isScanning
                  ? (isKa ? 'იკითხება ECU...' : 'Scanning ECU...')
                  : !isConnected
                      ? (isKa ? 'OBD2 არ არის დაკავშირებული' : 'Adapter Not Connected')
                      : (hasFaults
                          ? (isKa ? 'ნაპოვნია $faultCount შეცდომა' : 'Found $faultCount Trouble Codes')
                          : (isKa ? 'შეცდომები არ მოიძებნა' : 'No Trouble Codes Found')),
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: hasFaults ? const Color(0xFFFF6B6B) : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              !isConnected
                  ? (isKa
                      ? 'დააჭირეთ აქ ადაპტერზე დასაკავშირებლად'
                      : 'Tap here to connect your ELM327 adapter')
                  : (hasFaults
                      ? (isKa
                          ? 'მანქანაში დაფიქსირდა შეცდომის კოდები (DTC)'
                          : 'Diagnostic trouble codes detected in vehicle ECU')
                      : (isKa
                          ? 'ყველა სისტემა მწყობრშია — Check Engine გამორთულია'
                          : 'All monitored systems healthy — MIL is OFF')),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GeoDtcCard extends StatelessWidget {
  final DtcCode dtc;
  final bool isKa;
  final Color accent;
  final VoidCallback onAskAi;

  const _GeoDtcCard({
    required this.dtc,
    required this.isKa,
    required this.accent,
    required this.onAskAi,
  });

  @override
  Widget build(BuildContext context) {
    final barColor = switch (dtc.severity) {
      DtcSeverity.critical => AppColors.statusError,
      DtcSeverity.warning => AppColors.statusWarn,
      DtcSeverity.info => AppColors.statusInfo,
    };

    return Container(
      decoration: BoxDecoration(
        color: AppColors.bgCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          title: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 3.5,
                height: 20,
                margin: const EdgeInsets.only(top: 2, right: 10),
                decoration: BoxDecoration(
                  color: barColor,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dtc.code,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: barColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      dtc.title(isKa),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${isKa ? 'შესაძლო მიზეზი' : 'Possible causes'}: ${dtc.causes(isKa).take(2).join(', ')}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                dtc.description(isKa),
                style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.4),
              ),
            ),
            const SizedBox(height: 10),
            ...dtc.causes(isKa).map(
                  (c) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('• ', style: TextStyle(color: barColor, fontWeight: FontWeight.w800)),
                        Expanded(
                          child: Text(
                            c,
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onAskAi,
                icon: Icon(Icons.auto_awesome_rounded, size: 17, color: accent),
                label: Text(
                  isKa ? 'ჰკითხე AI მექანიკოსს (${dtc.code})' : 'Ask AI Mechanic about ${dtc.code}',
                  style: TextStyle(color: accent, fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: accent.withValues(alpha: 0.55)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  final String label;
  final String value;
  const _MiniChip(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.bgSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Text(
        '$label: $value',
        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
      ),
    );
  }
}
