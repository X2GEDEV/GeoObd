import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../obd/models/connection_device.dart';
import '../../obd/services/vin_decoder_service.dart';
import '../../state/obd_provider.dart';
import '../widgets/vehicle_editor_sheet.dart';
import 'ai_mechanic_screen.dart';
import 'diagnostics_screen.dart';
import 'live_data_screen.dart';
import 'performance_screen.dart';
import 'report_screen.dart';
import 'workshops_screen.dart';

class GeoHomeScreen extends StatelessWidget {
  final VoidCallback onOpenConnection;

  const GeoHomeScreen({super.key, required this.onOpenConnection});

  @override
  Widget build(BuildContext context) {
    final obd = context.watch<ObdProvider>();
    final accent = obd.accent.primary;
    final isKa = obd.isKa;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
        physics: const BouncingScrollPhysics(),
        children: [
          // Top Brand Bar: Engine Icon + GeoOBD + Settings Gear
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  _EngineLogoIcon(color: accent, size: 28),
                  const SizedBox(width: 9),
                  RichText(
                    text: TextSpan(
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                      children: [
                        const TextSpan(
                          text: 'Geo',
                          style: TextStyle(color: AppColors.textPrimary),
                        ),
                        TextSpan(
                          text: 'OBD',
                          style: TextStyle(color: accent),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              IconButton(
                onPressed: onOpenConnection,
                icon: const Icon(
                  Icons.settings_outlined,
                  color: AppColors.textSecondary,
                  size: 24,
                ),
                tooltip: isKa ? 'პარამეტრები და კავშირი' : 'Settings & Connection',
              ),
            ],
          ),

          const SizedBox(height: 6),

          // Hero Car Showcase (auto-updated from ECU VIN or custom gallery photo; tap to edit)
          Center(
            child: Column(
              children: [
                GestureDetector(
                  onTap: () => showVehicleEditorSheet(context),
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      SizedBox(
                        height: 126,
                        width: 256,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: obd.customCarPhotoBytes != null
                              ? Image.memory(
                                  obd.customCarPhotoBytes!,
                                  fit: BoxFit.cover,
                                )
                              : Image.asset(
                                  obd.vehicleBodyType.assetPath,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Icon(
                                    Icons.directions_car_filled_rounded,
                                    size: 86,
                                    color: accent.withValues(alpha: 0.7),
                                  ),
                                ),
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.all(6),
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: AppColors.bgCard.withValues(alpha: 0.85),
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.borderBright),
                        ),
                        child: obd.isDecodingVin
                            ? SizedBox(
                                width: 13,
                                height: 13,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: accent,
                                ),
                              )
                            : Icon(
                                Icons.camera_alt_outlined,
                                size: 14,
                                color: accent,
                              ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                GestureDetector(
                  onTap: () => showVehicleEditorSheet(context),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        obd.vehicleTitle,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.edit_outlined,
                        size: 15,
                        color: AppColors.textMuted,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  obd.vehicleSubtitle,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),

                // Emerald Connection Pill / Quick Demo Connect
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    GestureDetector(
                      onTap: onOpenConnection,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: obd.isConnected
                              ? AppColors.statusOk.withValues(alpha: 0.16)
                              : AppColors.bgCard,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: obd.isConnected
                                ? AppColors.statusOk.withValues(alpha: 0.45)
                                : AppColors.borderBright,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              obd.isConnected
                                  ? Icons.bluetooth_connected_rounded
                                  : Icons.bluetooth_searching_rounded,
                              size: 16,
                              color: obd.isConnected ? AppColors.statusOk : accent,
                            ),
                            const SizedBox(width: 7),
                            Text(
                              obd.isConnected
                                  ? (isKa
                                      ? 'დაკავშირებულია (ELM327)'
                                      : 'Connected (ELM327)')
                                  : obd.status == ObdConnectionStatus.connecting ||
                                          obd.status == ObdConnectionStatus.initializing
                                      ? (isKa ? 'უკავშირდება...' : 'Connecting...')
                                      : (isKa ? 'OBD2 დაკავშირება' : 'Connect OBD2'),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: obd.isConnected
                                    ? AppColors.statusOk
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (!obd.isConnected) ...[
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: obd.isBusyConnecting
                            ? null
                            : () async {
                                await obd.connectDemo();
                                await obd.scanDtcs();
                              },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: accent.withValues(alpha: 0.55)),
                          ),
                          child: Text(
                            'DEMO',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: accent,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),

          // 2x3 Feature Grid matching GeoOBD mockup
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.24,
            children: [
              _GeoFeatureTile(
                icon: Icons.engineering_outlined,
                customIcon: _EngineLogoIcon(color: accent, size: 26),
                title: isKa ? 'დიაგნოსტიკა' : 'Diagnostics',
                subtitle: isKa ? 'შეცდომების წაკითხვა' : 'Read & clear DTCs',
                badgeCount: obd.dtcs.length,
                accent: accent,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => DiagnosticsScreen(
                      onOpenConnection: onOpenConnection,
                      showBackButton: true,
                    ),
                  ),
                ),
              ),
              _GeoFeatureTile(
                icon: Icons.bar_chart_rounded,
                title: isKa ? 'Live მონაცემები' : 'Live Data',
                subtitle: isKa ? 'სენსორების რეალური მონაცემები' : 'Real-time ECU sensors',
                accent: accent,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const LiveDataScreen(),
                  ),
                ),
              ),
              _GeoFeatureTile(
                icon: Icons.assignment_outlined,
                title: isKa ? 'ანგარიში' : 'Health Report',
                subtitle: isKa ? 'მანქანის მდგომარეობა' : 'Full vehicle condition',
                accent: accent,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ReportScreen(),
                  ),
                ),
              ),
              _GeoFeatureTile(
                icon: Icons.directions_car_outlined,
                title: isKa ? 'მანქანის შემოწმება' : 'Vehicle Check',
                subtitle: isKa ? '0–100 და VIN / ECU' : '0–100 & VIN / ECU',
                accent: accent,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const PerformanceScreen(showBackButton: true),
                  ),
                ),
              ),
              _GeoFeatureTile(
                icon: Icons.build_outlined,
                title: isKa ? 'ხელოსნები' : 'Workshops',
                subtitle: isKa ? 'სერვისების მოძებნა' : 'Find trusted services',
                accent: accent,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const WorkshopsScreen(),
                  ),
                ),
              ),
              _GeoFeatureTile(
                icon: Icons.auto_awesome_rounded,
                title: isKa ? 'AI მექანიკოსი' : 'AI Mechanic',
                subtitle: isKa ? 'ჭკვიანი დიაგნოსტიკა' : 'Smart fault assistant',
                accent: accent,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const AiMechanicScreen(),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GeoFeatureTile extends StatelessWidget {
  final IconData icon;
  final Widget? customIcon;
  final String title;
  final String subtitle;
  final Color accent;
  final int badgeCount;
  final VoidCallback onTap;

  const _GeoFeatureTile({
    required this.icon,
    this.customIcon,
    required this.title,
    required this.subtitle,
    required this.accent,
    this.badgeCount = 0,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        splashColor: accent.withValues(alpha: 0.14),
        child: Ink(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: AppColors.bgCard,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  customIcon ?? Icon(icon, size: 26, color: accent),
                  if (badgeCount > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.statusError.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.statusError.withValues(alpha: 0.5)),
                      ),
                      child: Text(
                        '$badgeCount',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.statusError,
                        ),
                      ),
                    ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Custom vector Check-Engine silhouette icon matching the GeoOBD brand emblem.
class _EngineLogoIcon extends StatelessWidget {
  final Color color;
  final double size;

  const _EngineLogoIcon({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size * 1.22, size),
      painter: _EngineIconPainter(color: color),
    );
  }
}

class _EngineIconPainter extends CustomPainter {
  final Color color;
  const _EngineIconPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.height * 0.095
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final w = size.width;
    final h = size.height;

    // Top valve cover cap
    canvas.drawLine(Offset(w * 0.34, h * 0.14), Offset(w * 0.62, h * 0.14), p);
    canvas.drawLine(Offset(w * 0.48, h * 0.14), Offset(w * 0.48, h * 0.28), p);

    // Main engine block silhouette
    final block = Path()
      ..moveTo(w * 0.24, h * 0.34)
      ..lineTo(w * 0.34, h * 0.28)
      ..lineTo(w * 0.66, h * 0.28)
      ..lineTo(w * 0.72, h * 0.38)
      ..lineTo(w * 0.82, h * 0.38)
      ..lineTo(w * 0.82, h * 0.44)
      ..lineTo(w * 0.90, h * 0.44)
      ..lineTo(w * 0.90, h * 0.72)
      ..lineTo(w * 0.82, h * 0.72)
      ..lineTo(w * 0.82, h * 0.78)
      ..lineTo(w * 0.68, h * 0.78)
      ..lineTo(w * 0.62, h * 0.86)
      ..lineTo(w * 0.34, h * 0.86)
      ..lineTo(w * 0.26, h * 0.74)
      ..lineTo(w * 0.20, h * 0.74)
      ..lineTo(w * 0.20, h * 0.38)
      ..close();
    canvas.drawPath(block, p);

    // Left fan / belt pulley stem
    canvas.drawLine(Offset(w * 0.08, h * 0.42), Offset(w * 0.08, h * 0.70), p);
    canvas.drawLine(Offset(w * 0.08, h * 0.56), Offset(w * 0.20, h * 0.56), p);
  }

  @override
  bool shouldRepaint(covariant _EngineIconPainter old) => old.color != color;
}
