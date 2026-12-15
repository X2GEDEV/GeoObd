import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../state/obd_provider.dart';

/// Pro-grade raw ELM327 AT & OBD-II hex command terminal.
class TerminalScreen extends StatefulWidget {
  const TerminalScreen({super.key});

  @override
  State<TerminalScreen> createState() => _TerminalScreenState();
}

class _TerminalScreenState extends State<TerminalScreen> {
  final _cmdCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  static const _quickCommands = [
    'ATZ',
    'ATI',
    'ATRV',
    'ATDP',
    '0100',
    '010C',
    '0105',
    '03',
    '0902',
  ];

  @override
  void dispose() {
    _cmdCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _send(ObdProvider obd, String cmd) async {
    final trimmed = cmd.trim();
    if (trimmed.isEmpty) return;
    _cmdCtrl.clear();
    await obd.sendRawCommand(trimmed);
    if (_scrollCtrl.hasClients) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final obd = context.watch<ObdProvider>();
    final accent = obd.accent.primary;
    final logs = obd.terminalLog;

    return Scaffold(
      appBar: AppBar(
        title: Text(obd.strings.openTerminal),
      ),
      body: Column(
        children: [
          // Quick AT / PID Chips
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _quickCommands.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final cmd = _quickCommands[i];
                return ActionChip(
                  label: Text(
                    cmd,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      color: accent,
                    ),
                  ),
                  backgroundColor: AppColors.bgCard,
                  side: const BorderSide(color: AppColors.borderSubtle),
                  onPressed: obd.isConnected ? () => _send(obd, cmd) : null,
                );
              },
            ),
          ),
          const SizedBox(height: 8),

          // Console Output
          Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF05080E),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: logs.isEmpty
                  ? Center(
                      child: Text(
                        obd.isConnected
                            ? 'ELM327 Ready (>). Tap a command above or type below.'
                            : 'Connect to an OBD2 adapter (or Demo) to use the AT Terminal.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          color: AppColors.textMuted,
                          fontSize: 12.5,
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: _scrollCtrl,
                      itemCount: logs.length,
                      itemBuilder: (_, idx) {
                        final entry = logs[idx];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '> ${entry.command}',
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontWeight: FontWeight.w700,
                                      color: accent,
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    '${entry.latencyMs}ms',
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      color: AppColors.textMuted,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              SelectableText(
                                entry.response,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  color: AppColors.statusOk,
                                  fontSize: 12.5,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ),

          // Command Input Bar
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _cmdCtrl,
                      textCapitalization: TextCapitalization.characters,
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'ATRV, 010C, 0902...',
                        filled: true,
                        fillColor: AppColors.bgCard,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: AppColors.borderSubtle),
                        ),
                      ),
                      onSubmitted: (v) => _send(obd, v),
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton.filled(
                    onPressed: obd.isConnected ? () => _send(obd, _cmdCtrl.text) : null,
                    style: IconButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: const Color(0xFF05080D),
                      padding: const EdgeInsets.all(14),
                    ),
                    icon: const Icon(Icons.send_rounded),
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
