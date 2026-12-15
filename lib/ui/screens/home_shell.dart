import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../state/obd_provider.dart';
import 'connection_screen.dart';
import 'geo_home_screen.dart';
import 'history_screen.dart';
import 'pro_screen.dart';

/// Main GeoOBD 4-tab navigation shell matching the mockup:
/// მთავარი | ისტორია | პრემიუმი | პროფილი
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tabIndex = 0;

  void _openProfileConnection() => setState(() => _tabIndex = 3);

  @override
  Widget build(BuildContext context) {
    final obd = context.watch<ObdProvider>();
    final isKa = obd.isKa;
    final accent = obd.accent.primary;

    return Scaffold(
      body: Stack(
        children: [
          // Subtle royal-purple ambient glow behind header
          Positioned(
            top: -120,
            left: -60,
            right: -60,
            height: 280,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment.topCenter,
                    radius: 0.9,
                    colors: [
                      accent.withValues(alpha: 0.14),
                      AppColors.bgObsidian.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          IndexedStack(
            index: _tabIndex,
            children: [
              GeoHomeScreen(onOpenConnection: _openProfileConnection),
              const HistoryScreen(),
              ProScreen(onOpenConnection: _openProfileConnection),
              const ConnectionScreen(),
            ],
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(color: AppColors.borderSubtle, width: 1),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _tabIndex,
          onDestinationSelected: (i) => setState(() => _tabIndex = i),
          height: 66,
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home_rounded),
              label: isKa ? 'მთავარი' : 'Home',
            ),
            NavigationDestination(
              icon: const Icon(Icons.history_rounded),
              selectedIcon: const Icon(Icons.history_rounded),
              label: isKa ? 'ისტორია' : 'History',
            ),
            NavigationDestination(
              icon: const Icon(Icons.star_outline_rounded),
              selectedIcon: const Icon(Icons.star_rounded),
              label: isKa ? 'პრემიუმი' : 'Pro',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: obd.isConnected,
                smallSize: 8,
                backgroundColor: AppColors.statusOk,
                child: const Icon(Icons.person_outline_rounded),
              ),
              selectedIcon: Badge(
                isLabelVisible: obd.isConnected,
                smallSize: 8,
                backgroundColor: AppColors.statusOk,
                child: const Icon(Icons.person_rounded),
              ),
              label: isKa ? 'პროფილი' : 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}
