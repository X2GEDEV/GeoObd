import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'state/obd_provider.dart';
import 'ui/screens/home_shell.dart';

class ApexObdApp extends StatelessWidget {
  const ApexObdApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<ObdProvider>(
      create: (_) => ObdProvider(),
      child: Consumer<ObdProvider>(
        builder: (context, obd, _) {
          return MaterialApp(
            title: 'GeoOBD',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.build(obd.accent),
            home: const HomeShell(),
          );
        },
      ),
    );
  }
}
