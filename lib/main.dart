import 'package:flutter/material.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'services/vital_monitor_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const VitalPulseApp());
}

class VitalPulseApp extends StatefulWidget {
  const VitalPulseApp({super.key});

  @override
  State<VitalPulseApp> createState() => _VitalPulseAppState();
}

class _VitalPulseAppState extends State<VitalPulseApp> {
  final VitalMonitorController _controller = VitalMonitorController();
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _controller.initialize().then((_) {
      if (mounted) {
        setState(() => _initialized = true);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final isAr = _controller.isArabic;
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'VitalPulse Monitor',
          theme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF00BFA5),
              brightness: Brightness.dark,
            ),
            scaffoldBackgroundColor: const Color(0xFF0A111D),
          ),
          builder: (context, child) {
            return Directionality(
              textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: !_initialized
              ? const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                )
              : (_controller.currentUser == null
                  ? LoginScreen(controller: _controller)
                  : HomeShell(controller: _controller)),
        );
      },
    );
  }
}
