import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../state/obd_provider.dart';
import '../widgets/glass_card.dart';
import 'dashboard_screen.dart';
import 'hud_screen.dart';
import 'performance_screen.dart';
import 'sensors_screen.dart';
import 'terminal_screen.dart';

/// GeoOBD Pro Tools hub ("პრემიუმი"): HUD, Sport Radial Gauges, Live Oscilloscope, 0-100, AT Terminal.
class ProScreen extends StatelessWidget {
  final VoidCallback onOpenConnection;

  const ProScreen({super.key, required this.onOpenConnection});

  @override
  Widget build(BuildContext context) {
    final obd = context.watch<ObdProvider>();
    final accent = obd.accent.primary;
    final isKa = obd.isKa;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
        physics: const BouncingScrollPhysics(),
        children: [
          Row(
            children: [
              Icon(Icons.workspace_premium_rounded, color: accent, size: 26),
              const SizedBox(width: 8),
              Text(
                isKa ? 'GeoOBD პრო ინსტრუმენტები' : 'GeoOBD Pro Tools',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            isKa
                ? 'ყველა პროფესიონალური ფუნქცია გააქტიურებულია'
                : 'All pro telemetry & diagnostic modules unlocked',
            style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          _ProToolCard(
            icon: Icons.speed_rounded,
            title: isKa ? 'სპორტული ციფერბლატები (CarScanner)' : 'Sport Radial Cockpit',
            subtitle: isKa
                ? '60fps რადიალური ტახომეტრი, სპიდომეტრი და LED ბუსტის სკალა'
                : '60fps analog tachometer, speedometer & motorsport boost bar',
            accent: accent,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  appBar: AppBar(title: Text(isKa ? 'სპორტული დაფა' : 'Sport Cockpit')),
                  body: DashboardScreen(onOpenConnection: onOpenConnection),
                ),
              ),
            ),
          ),
          _ProToolCard(
            icon: Icons.flip_rounded,
            title: isKa ? 'HUD საქარე მინის პროექცია' : 'OLED Windshield HUD Mode',
            subtitle: isKa
                ? 'სარკისებრი ღამის რეჟიმი სიჩქარით და RPM შიფტ-ბარით'
                : 'Mirrored high-contrast night projection with RPM shift bar',
            accent: accent,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const HudScreen()),
            ),
          ),
          _ProToolCard(
            icon: Icons.show_chart_rounded,
            title: isKa ? 'ცოცხალი ოსცილოგრაფი (3 არხი)' : 'Live 3-Channel Oscilloscope',
            subtitle: isKa
                ? '22+ სენსორის რეალურ დროში გრაფიკები და მინ/მაქს სტატისტიკა'
                : 'Plot up to 3 ECU PIDs simultaneously with min/max tracking',
            accent: accent,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SensorsScreen(showBackButton: true)),
            ),
          ),
          _ProToolCard(
            icon: Icons.timer_rounded,
            title: isKa ? '0–100 კმ/სთ აჩქარების ტაიმერი' : '0–100 km/h Launch Timer',
            subtitle: isKa
                ? 'ავტომატური სტარტის დაფიქსირება და საუკეთესო შედეგების ისტორია'
                : 'Auto launch detection with best run leaderboard & VIN info',
            accent: accent,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const PerformanceScreen(showBackButton: true)),
            ),
          ),
          _ProToolCard(
            icon: Icons.terminal_rounded,
            title: isKa ? 'ELM327 AT / Hex ტერმინალი' : 'ELM327 Raw AT Terminal',
            subtitle: isKa
                ? 'პირდაპირი ATZ, ATRV, 010C, 0902 ბრძანებების გაგზავნა'
                : 'Send direct AT & OBD-II hex commands with latency timing',
            accent: accent,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const TerminalScreen()),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProToolCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final VoidCallback onTap;

  const _ProToolCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassCard(
        padding: const EdgeInsets.all(15),
        onTap: onTap,
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: accent, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}
