import 'package:flutter/material.dart';

import 'screens/dashboard_screen.dart';
import 'services/vitals_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  VitalsService.installDevHttpOverrides();
  runApp(const SmartPatientMonitorApp());
}

class SmartPatientMonitorApp extends StatefulWidget {
  const SmartPatientMonitorApp({super.key});

  @override
  State<SmartPatientMonitorApp> createState() => _SmartPatientMonitorAppState();
}

class _SmartPatientMonitorAppState extends State<SmartPatientMonitorApp> {
  late final VitalsService _vitalsService;

  @override
  void initState() {
    super.initState();
    _vitalsService = VitalsService()..startPolling();
  }

  @override
  void dispose() {
    _vitalsService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Smart Patient Monitor',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0D1117),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF00E5A3),
          surface: Color(0xFF161B22),
        ),
      ),
      home: DashboardScreen(vitalsService: _vitalsService),
    );
  }
}
