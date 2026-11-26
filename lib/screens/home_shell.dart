import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../services/vital_monitor_controller.dart';
import 'history_screen.dart';
import 'live_monitor_screen.dart';
import 'sensors_guide_screen.dart';
import 'wifi_connection_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.controller});

  final VitalMonitorController controller;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  int _historyRefreshToken = 0;

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final s = AppStrings(ctrl.isArabic);
    final user = ctrl.currentUser;

    final pages = <Widget>[
      LiveMonitorScreen(controller: ctrl),
      HistoryScreen(
        controller: ctrl,
        refreshToken: _historyRefreshToken,
      ),
      WifiConnectionScreen(controller: ctrl),
      SensorsGuideScreen(controller: ctrl),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFF0A111D),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F1929),
        elevation: 0,
        titleSpacing: 14,
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: const Color(0xFF00BFA5).withOpacity(0.18),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Center(
                child: Text(
                  user?.initials ?? 'U',
                  style: const TextStyle(
                    color: Color(0xFF64FFDA),
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.appTitle,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    user?.username ?? '',
                    style: const TextStyle(
                      color: Color(0xFF8FA4C4),
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: ctrl.toggleLocale,
            icon: const Icon(Icons.language, size: 20),
            tooltip: ctrl.isArabic ? 'English' : 'العربية',
          ),
          IconButton(
            onPressed: ctrl.logout,
            icon: const Icon(Icons.logout_rounded, size: 20),
            tooltip: s.t('تبديل المستخدم', 'Switch User'),
          ),
        ],
      ),
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        backgroundColor: const Color(0xFF0F1929),
        indicatorColor: const Color(0xFF00BFA5).withOpacity(0.22),
        selectedIndex: _index,
        onDestinationSelected: (i) {
          setState(() {
            _index = i;
            if (i == 1) {
              _historyRefreshToken++;
            }
          });
        },
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.monitor_heart_outlined),
            selectedIcon: const Icon(
              Icons.monitor_heart_rounded,
              color: Color(0xFF64FFDA),
            ),
            label: s.tabLive,
          ),
          NavigationDestination(
            icon: const Icon(Icons.show_chart_rounded),
            selectedIcon: const Icon(
              Icons.show_chart_rounded,
              color: Color(0xFF64FFDA),
            ),
            label: s.tabHistory,
          ),
          NavigationDestination(
            icon: const Icon(Icons.wifi_rounded),
            selectedIcon: const Icon(
              Icons.wifi_rounded,
              color: Color(0xFF64FFDA),
            ),
            label: s.tabWifi,
          ),
          NavigationDestination(
            icon: const Icon(Icons.medical_information_outlined),
            selectedIcon: const Icon(
              Icons.medical_information_rounded,
              color: Color(0xFF64FFDA),
            ),
            label: s.tabGuide,
          ),
        ],
      ),
    );
  }
}
