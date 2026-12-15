import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/unit_converter.dart';
import '../../obd/models/connection_device.dart';
import '../../obd/transport/classic_bt_transport.dart';
import '../../obd/transport/wifi_transport.dart';
import '../../state/obd_provider.dart';
import '../widgets/glass_card.dart';
import 'terminal_screen.dart';

class ConnectionScreen extends StatefulWidget {
  const ConnectionScreen({super.key});

  @override
  State<ConnectionScreen> createState() => _ConnectionScreenState();
}

class _ConnectionScreenState extends State<ConnectionScreen> {
  int _tab = 0; // 0: BLE, 1: Wi-Fi, 2: Classic BT, 3: Demo
  final _hostCtrl = TextEditingController(text: '192.168.0.10');
  final _portCtrl = TextEditingController(text: '35000');

  @override
  void dispose() {
    _hostCtrl.dispose();
    _portCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final obd = context.watch<ObdProvider>();
    final s = obd.strings;
    final accent = obd.accent.primary;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        physics: const BouncingScrollPhysics(),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                s.connectionCenter,
                style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
              ),
              if (obd.isConnected)
                TextButton.icon(
                  onPressed: obd.disconnect,
                  icon: const Icon(Icons.power_settings_new_rounded, color: AppColors.statusError, size: 18),
                  label: Text(
                    s.disconnect,
                    style: const TextStyle(color: AppColors.statusError, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),

          if (obd.lastError != null) ...[
            GlassCard(
              padding: const EdgeInsets.all(12),
              borderColor: AppColors.statusError.withValues(alpha: 0.6),
              child: Row(
                children: [
                  const Icon(Icons.error_outline_rounded, color: AppColors.statusError, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      obd.lastError!,
                      style: const TextStyle(fontSize: 12.5, color: AppColors.statusError),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Transport Tabs
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppColors.bgCard,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Row(
              children: [
                _TransportTab(s.tabBle, _tab == 0, accent, () => setState(() => _tab = 0)),
                _TransportTab(s.tabWifi, _tab == 1, accent, () => setState(() => _tab = 1)),
                _TransportTab(s.tabClassic, _tab == 2, accent, () => setState(() => _tab = 2)),
                _TransportTab(s.tabDemo, _tab == 3, accent, () => setState(() => _tab = 3)),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Active Transport Panel
          if (_tab == 0) _buildBlePanel(obd, accent),
          if (_tab == 1) _buildWifiPanel(obd, accent),
          if (_tab == 2) _buildClassicPanel(obd, accent),
          if (_tab == 3) _buildDemoPanel(obd, accent),

          const SizedBox(height: 22),

          // Settings & Customization Section
          Text(
            s.settings,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),

          GlassCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Language Switcher
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(s.language, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                    SegmentedButton<AppLanguage>(
                      segments: const [
                        ButtonSegment(value: AppLanguage.ka, label: Text('ქართული', style: TextStyle(fontSize: 12))),
                        ButtonSegment(value: AppLanguage.en, label: Text('English', style: TextStyle(fontSize: 12))),
                      ],
                      selected: {obd.language},
                      onSelectionChanged: (set) => obd.setLanguage(set.first),
                    ),
                  ],
                ),
                const Divider(height: 26),

                // Units Switcher
                Text(s.units, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: Text(s.metric, style: const TextStyle(fontSize: 11.5)),
                        selected: obd.unitSystem == UnitSystem.metric,
                        selectedColor: accent.withValues(alpha: 0.2),
                        onSelected: (_) => obd.setUnitSystem(UnitSystem.metric),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: Text(s.imperial, style: const TextStyle(fontSize: 11.5)),
                        selected: obd.unitSystem == UnitSystem.imperial,
                        selectedColor: accent.withValues(alpha: 0.2),
                        onSelected: (_) => obd.setUnitSystem(UnitSystem.imperial),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 26),

                // Cockpit Accent Swatches
                Text(s.cockpitTheme, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: CockpitAccent.values.map((themeAccent) {
                    final selected = obd.accent == themeAccent;
                    return GestureDetector(
                      onTap: () => obd.setAccent(themeAccent),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: selected
                              ? themeAccent.primary.withValues(alpha: 0.18)
                              : AppColors.bgSurface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected ? themeAccent.primary : AppColors.borderSubtle,
                            width: selected ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 14,
                              height: 14,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: themeAccent.primary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              themeAccent.label(obd.isKa),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Raw ELM327 AT Terminal Entry
          GlassCard(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const TerminalScreen()),
              );
            },
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.terminal_rounded, color: accent),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.openTerminal, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                      const SizedBox(height: 2),
                      Text(s.terminalSub, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBlePanel(ObdProvider obd, Color accent) {
    final s = obd.strings;
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            obd.isKa
                ? 'მუშაობს Android-ზეც და iOS-ზეც (Vgate iCar Pro BLE, Veepeak BLE+, OBDLink CX, ELM327 BLE).'
                : 'Works on both Android & iOS (Vgate iCar Pro BLE, Veepeak BLE+, OBDLink CX, ELM327 BLE).',
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: obd.isScanningDevices ? null : obd.scanBleDevices,
            icon: obd.isScanningDevices
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                  )
                : const Icon(Icons.bluetooth_searching_rounded, size: 19),
            label: Text(
              obd.isScanningDevices ? s.scanningDevices : s.scanDevices,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: const Color(0xFF05080D),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
            ),
          ),
          if (obd.bleDevices.isNotEmpty) ...[
            const SizedBox(height: 12),
            ...obd.bleDevices.map((dev) => _DeviceRow(device: dev, obd: obd, accent: accent)),
          ],
        ],
      ),
    );
  }

  Widget _buildWifiPanel(ObdProvider obd, Color accent) {
    final s = obd.strings;
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.wifiHint, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _hostCtrl,
                  decoration: InputDecoration(
                    labelText: 'IP Address',
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _portCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Port',
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: obd.isBusyConnecting
                ? null
                : () {
                    final host = _hostCtrl.text.trim();
                    final port = int.tryParse(_portCtrl.text.trim()) ?? 35000;
                    obd.connectToDevice(
                      ObdDeviceInfo(
                        id: 'wifi_${host}_$port',
                        name: 'Wi-Fi ELM327 ($host)',
                        subtitle: '$host : $port',
                        type: AdapterTransportType.wifi,
                        host: host,
                        port: port,
                      ),
                    );
                  },
            icon: const Icon(Icons.wifi_rounded, size: 19),
            label: Text(s.connect, style: const TextStyle(fontWeight: FontWeight.w700)),
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: const Color(0xFF05080D),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
            ),
          ),
          const SizedBox(height: 12),
          ...WifiObdTransport.presets.map((p) => _DeviceRow(device: p, obd: obd, accent: accent)),
        ],
      ),
    );
  }

  Widget _buildClassicPanel(ObdProvider obd, Color accent) {
    final s = obd.strings;
    if (!ClassicBtObdTransport.isSupportedPlatform) {
      return GlassCard(
        padding: const EdgeInsets.all(16),
        borderColor: AppColors.statusWarn.withValues(alpha: 0.4),
        child: Row(
          children: [
            const Icon(Icons.info_outline_rounded, color: AppColors.statusWarn),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                s.classicAndroidOnly,
                style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
              ),
            ),
          ],
        ),
      );
    }

    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            obd.isKa
                ? 'ჯერ დააწყვილეთ ELM327 Bluetooth პარამეტრებში (PIN: 1234 ან 0000), შემდეგ აირჩიეთ სიიდან.'
                : 'Pair your ELM327 adapter in Android Bluetooth settings first (PIN 1234 or 0000), then select below.',
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: obd.isScanningDevices ? null : obd.loadClassicPairedDevices,
            icon: const Icon(Icons.bluetooth_connected_rounded, size: 19),
            label: Text(
              obd.isKa ? 'დაწყვილებული მოწყობილობების ჩატვირთვა' : 'Load Paired Bluetooth Devices',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: const Color(0xFF05080D),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
            ),
          ),
          if (obd.classicDevices.isNotEmpty) ...[
            const SizedBox(height: 12),
            ...obd.classicDevices.map((dev) => _DeviceRow(device: dev, obd: obd, accent: accent)),
          ],
        ],
      ),
    );
  }

  Widget _buildDemoPanel(ObdProvider obd, Color accent) {
    final s = obd.strings;
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            obd.isKa
                ? 'ვირტუალური ELM327 v2.3 სიმულატორი — ამოწმებს რეალურ OBD2 ჰექს-პროტოკოლს, სენსორებს, VIN-ს, შეცდომების წაკითხვასა და წაშლას ავტომობილის გარეშე.'
                : 'Virtual ELM327 v2.3 ECU simulator — exercises real OBD2 hex parsing, live gauges, VIN, DTC read/clear, and 0–100 launches without a car.',
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: DemoScenario.values.map((sc) {
              final active = obd.demoScenario == sc;
              return ChoiceChip(
                label: Text(sc.label(obd.isKa), style: const TextStyle(fontSize: 12)),
                selected: active,
                selectedColor: accent.withValues(alpha: 0.22),
                onSelected: (_) => obd.setDemoScenario(sc),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: obd.isBusyConnecting ? null : () => obd.connectDemo(),
            icon: const Icon(Icons.play_arrow_rounded, size: 21),
            label: Text(
              '${s.connect} — ${s.demoMode}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: const Color(0xFF05080D),
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
            ),
          ),
        ],
      ),
    );
  }
}

class _TransportTab extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _TransportTab(this.label, this.selected, this.accent, this.onTap);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? accent.withValues(alpha: 0.16) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: selected ? Border.all(color: accent.withValues(alpha: 0.45)) : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? accent : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _DeviceRow extends StatelessWidget {
  final ObdDeviceInfo device;
  final ObdProvider obd;
  final Color accent;

  const _DeviceRow({
    required this.device,
    required this.obd,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final isCurrent = obd.isConnected && obd.activeDevice?.id == device.id;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        color: AppColors.bgSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isCurrent ? AppColors.statusOk.withValues(alpha: 0.55) : AppColors.borderSubtle,
        ),
      ),
      child: ListTile(
        dense: true,
        leading: Icon(
          device.type == AdapterTransportType.wifi ? Icons.wifi_rounded : Icons.bluetooth_rounded,
          color: isCurrent ? AppColors.statusOk : accent,
        ),
        title: Text(device.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
        subtitle: Text(device.subtitle, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        trailing: isCurrent
            ? const Icon(Icons.check_circle_rounded, color: AppColors.statusOk)
            : TextButton(
                onPressed: obd.isBusyConnecting ? null : () => obd.connectToDevice(device),
                child: Text(obd.strings.connect, style: TextStyle(color: accent, fontWeight: FontWeight.w700)),
              ),
      ),
    );
  }
}
