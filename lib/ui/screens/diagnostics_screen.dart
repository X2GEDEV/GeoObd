import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/unit_converter.dart';
import '../../obd/models/connection_device.dart';
import '../../obd/models/dtc_code.dart';
import '../../obd/protocol/uds_module_profiles.dart';
import '../../state/obd_provider.dart';
import '../widgets/glass_card.dart';
import 'ai_mechanic_screen.dart';

/// GeoOBD Multi-Module Diagnostics screen:
/// Engine ECU (OBD-II 03/07/0A/04) + ABS/ESP (UDS 19 02 / 14) + Airbag SRS (UDS 19 02 / 14).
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
  DiagnosticModule _module = DiagnosticModule.engine;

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
    final activeDtcs = obd.dtcsForModule(_module);
    final faultCount = activeDtcs.length;

    final respondedHeader = _module == DiagnosticModule.abs
        ? obd.absRespondedHeader
        : (_module == DiagnosticModule.airbag ? obd.airbagRespondedHeader : null);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.showBackButton,
        title: Text(isKa ? 'დიაგნოსტიკა' : 'Diagnostics'),
        actions: [
          if (obd.isConnected)
            IconButton(
              onPressed: obd.isScanningDtcs ? null : () => obd.scanModuleDtcs(_module),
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
            // 3-Module Selector Bar (ძრავა ECU | ABS / ESP | Airbag SRS)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 10),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.bgCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Row(
                  children: DiagnosticModule.values.map((m) {
                    final active = _module == m;
                    final count = obd.dtcsForModule(m).length;
                    return Expanded(
                      child: GestureDetector(
                        onTap: () {
                          setState(() => _module = m);
                          if (obd.isConnected &&
                              obd.dtcsForModule(m).isEmpty &&
                              !obd.isScanningDtcs) {
                            obd.scanModuleDtcs(m);
                          }
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          decoration: BoxDecoration(
                            color: active ? accent : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            count > 0 ? '${m.label(isKa)} ($count)' : m.label(isKa),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                              color: active ? Colors.white : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),

            // Brand CAN Profile Selector when on ABS or Airbag tab
            if (_module != DiagnosticModule.engine)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.bgCard,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: AppColors.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _module == DiagnosticModule.abs
                            ? Icons.album_outlined
                            : Icons.airline_seat_recline_extra_rounded,
                        size: 18,
                        color: accent,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<VehicleBrandProfile>(
                            value: obd.brandProfile,
                            dropdownColor: AppColors.bgCardElevated,
                            isDense: true,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                            items: VehicleBrandProfile.values
                                .map(
                                  (b) => DropdownMenuItem(
                                    value: b,
                                    child: Text(b.label(isKa)),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) obd.setBrandProfile(v);
                            },
                          ),
                        ),
                      ),
                      if (respondedHeader != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.statusOk.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'CAN $respondedHeader',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.statusOk,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 2, 18, 20),
                physics: const BouncingScrollPhysics(),
                children: [
                  // Hero Status Card (honestly shows amber warning if UDS module did not respond)
                  _StatusHeroBanner(
                    module: _module,
                    faultCount: faultCount,
                    moduleUnreachable: _module != DiagnosticModule.engine &&
                        obd.isConnected &&
                        !obd.isScanningDtcs &&
                        respondedHeader == null &&
                        obd.udsNotice != null,
                    isScanning: obd.isScanningDtcs,
                    isConnected: obd.isConnected,
                    isKa: isKa,
                    accent: accent,
                    onTapAction: !obd.isConnected
                        ? widget.onOpenConnection
                        : () => obd.scanModuleDtcs(_module),
                  ),

                  // UDS Compatibility Notice (if clone ELM327 blocked ATSH or no response)
                  if (_module != DiagnosticModule.engine && obd.udsNotice != null) ...[
                    const SizedBox(height: 12),
                    GlassCard(
                      padding: const EdgeInsets.all(13),
                      borderColor: AppColors.statusWarn.withValues(alpha: 0.5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.info_outline_rounded,
                              color: AppColors.statusWarn, size: 19),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              obd.udsNotice!,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 14),

                  // Demo Quick Faults Helper
                  if (obd.isConnected &&
                      faultCount == 0 &&
                      obd.activeDevice?.type == AdapterTransportType.demo)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Center(
                        child: TextButton.icon(
                          onPressed: () {
                            obd.injectDemoFaults();
                            if (_module != DiagnosticModule.engine) {
                              obd.scanModuleDtcs(_module);
                            }
                          },
                          icon: Icon(Icons.bug_report_outlined, size: 17, color: accent),
                          label: Text(
                            isKa
                                ? 'Demo შეცდომების სიმულაცია'
                                : 'Simulate Demo Faults',
                            style: TextStyle(color: accent, fontSize: 12.5),
                          ),
                        ),
                      ),
                    ),

                  // DTC Cards with Left Colored Accent Bar
                  if (activeDtcs.isNotEmpty)
                    ...activeDtcs.map((dtc) {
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

                  // Engine-specific Freeze Frame & I/M Readiness
                  if (_module == DiagnosticModule.engine && obd.freezeFrame.isNotEmpty) ...[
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

                  if (_module == DiagnosticModule.engine && obd.readinessMonitors.isNotEmpty) ...[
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

            // Bottom Full-Width Action Bar: Scan + Clear / Reset Light
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 16),
              child: Row(
                children: [
                  if (obd.isConnected && _module != DiagnosticModule.engine) ...[
                    Expanded(
                      flex: 2,
                      child: SizedBox(
                        height: 52,
                        child: OutlinedButton.icon(
                          onPressed: obd.isScanningDtcs
                              ? null
                              : () => obd.scanModuleDtcs(_module),
                          icon: Icon(Icons.radar_rounded, size: 19, color: accent),
                          label: Text(
                            isKa ? 'სკანი' : 'Scan',
                            style: TextStyle(color: accent, fontWeight: FontWeight.w700),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: accent.withValues(alpha: 0.55)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    flex: 3,
                    child: SizedBox(
                      height: 52,
                      child: FilledButton.icon(
                        onPressed: !obd.isConnected
                            ? widget.onOpenConnection
                            : (faultCount > 0 || _module != DiagnosticModule.engine
                                ? () => _confirmClearModule(context, obd)
                                : (obd.isScanningDtcs
                                    ? null
                                    : () => obd.scanModuleDtcs(_module))),
                        icon: Icon(
                          !obd.isConnected
                              ? Icons.bluetooth_searching_rounded
                              : (faultCount > 0 || _module != DiagnosticModule.engine
                                  ? Icons.delete_outline_rounded
                                  : Icons.radar_rounded),
                          size: 20,
                        ),
                        label: Text(
                          !obd.isConnected
                              ? (isKa ? 'OBD2 დაკავშირება' : 'Connect OBD2')
                              : _clearButtonLabel(isKa, faultCount),
                          style: const TextStyle(
                            fontSize: 14.5,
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
          ],
        ),
      ),
    );
  }

  String _clearButtonLabel(bool isKa, int faultCount) {
    if (_module == DiagnosticModule.airbag) {
      return isKa ? 'Airbag ნათურის ჩაქრობა' : 'Clear Airbag (SRS)';
    }
    if (_module == DiagnosticModule.abs) {
      return isKa ? 'ABS შეცდომების წაშლა' : 'Clear ABS Codes';
    }
    return faultCount > 0
        ? (isKa ? 'შეცდომების წაშლა' : 'Clear Trouble Codes')
        : (isKa ? 'ხელახალი სკანირება' : 'Scan Again');
  }

  Future<void> _confirmClearModule(BuildContext context, ObdProvider obd) async {
    final s = obd.strings;
    final isKa = obd.isKa;

    final (title, body) = switch (_module) {
      DiagnosticModule.engine => (s.clearCodesTitle, s.clearCodesBody),
      DiagnosticModule.abs => (
          isKa ? 'წავშალოთ ABS / ESP შეცდომები?' : 'Clear ABS / ESP Trouble Codes?',
          isKa
              ? 'გაიგზავნება UDS წაშლის ბრძანება (14 FF FF FF) ABS ბლოკში. რეკომენდებულია ზამოკი იყოს ჩართული, ავტომობილი კი გაჩერებული.'
              : 'Sends UDS ClearDiagnosticInformation (14 FF FF FF) to the ABS controller. Keep vehicle parked with Ignition ON.',
        ),
      DiagnosticModule.airbag => (
          isKa ? 'ჩავაქროთ Airbag (SRS) შეცდომები?' : 'Clear Airbag (SRS) Codes?',
          isKa
              ? 'გაიგზავნება UDS წაშლის ბრძანება (14 FF FF FF) SRS ბლოკში. იშლება ელექტრული შეცდომები (შტეკერი, შლეიფი, ძაბვა). შენიშვნა: ავარიის შემდეგ ჩაწერილი Crash Data OBD-ით არ იშლება.'
              : 'Sends UDS Clear (14 FF FF FF) to the SRS Airbag module. Clears electrical/soft faults; deployed Crash Data in EEPROM cannot be cleared over OBD.',
        ),
    };

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgCardElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.borderBright),
        ),
        title: Text(title, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700)),
        content: Text(body, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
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
      final res = await obd.clearModuleDtcs(_module);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 5),
            content: Text(res.message),
          ),
        );
      }
    }
  }
}

class _StatusHeroBanner extends StatelessWidget {
  final DiagnosticModule module;
  final int faultCount;
  final bool moduleUnreachable;
  final bool isScanning;
  final bool isConnected;
  final bool isKa;
  final Color accent;
  final VoidCallback onTapAction;

  const _StatusHeroBanner({
    required this.module,
    required this.faultCount,
    this.moduleUnreachable = false,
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
        : (moduleUnreachable
            ? AppColors.statusWarn
            : (hasFaults ? AppColors.statusError : AppColors.statusOk));

    final iconData = !isConnected
        ? Icons.bluetooth_searching_rounded
        : (moduleUnreachable
            ? Icons.link_off_rounded
            : (hasFaults
                ? (module == DiagnosticModule.airbag
                    ? Icons.airline_seat_recline_extra_rounded
                    : Icons.warning_amber_rounded)
                : Icons.verified_rounded));

    return GestureDetector(
      onTap: onTapAction,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 20),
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
                width: 42,
                height: 42,
                child: CircularProgressIndicator(strokeWidth: 3, color: bannerColor),
              )
            else
              Icon(iconData, size: 46, color: bannerColor),
            const SizedBox(height: 10),
            Text(
              isScanning
                  ? (isKa ? 'იკითხება ${module.label(true)}...' : 'Scanning ${module.label(false)}...')
                  : !isConnected
                      ? (isKa ? 'OBD2 არ არის დაკავშირებული' : 'Adapter Not Connected')
                      : moduleUnreachable
                          ? (isKa
                              ? '${module.label(true)}: კავშირი ვერ დამყარდა'
                              : '${module.label(false)}: Module Did Not Respond')
                          : (hasFaults
                              ? (isKa
                                  ? '${module.label(true)}: ნაპოვნია $faultCount შეცდომა'
                                  : '${module.label(false)}: $faultCount Faults Found')
                              : (isKa
                                  ? '${module.label(true)}: შეცდომები არ მოიძებნა'
                                  : '${module.label(false)}: No Faults Found')),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17.5,
                fontWeight: FontWeight.w800,
                color: moduleUnreachable
                    ? AppColors.statusWarn
                    : (hasFaults ? const Color(0xFFFF6B6B) : AppColors.textPrimary),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              !isConnected
                  ? (isKa
                      ? 'დააჭირეთ აქ ადაპტერზე დასაკავშირებლად'
                      : 'Tap here to connect your ELM327 adapter')
                  : moduleUnreachable
                      ? (isKa
                          ? 'აირჩიეთ მანქანის მარკა (მაგ: Alfa Romeo / Fiat / Jeep) და ხელახლა სცადეთ'
                          : 'Select your car brand profile above and tap to retry')
                      : (hasFaults
                          ? (isKa
                              ? 'დააჭირეთ კოდს დეტალებისა და AI მექანიკოსის რჩევისთვის'
                              : 'Tap any code for details and AI Mechanic advice')
                          : (isKa
                              ? 'სისტემა მწყობრშია — სკანირებისთვის დააჭირეთ აქ'
                              : 'System healthy — tap here to re-scan')),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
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
                    Row(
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
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.bgSurface,
                            borderRadius: BorderRadius.circular(7),
                            border: Border.all(color: AppColors.borderSubtle),
                          ),
                          child: Text(
                            dtc.typeLabel(isKa),
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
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
