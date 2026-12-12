import 'package:flutter/material.dart';

import '../activity_log/activity_log_screen.dart';
import '../roadmap/roadmap_screen.dart';
import '../schedule/schedule_screen.dart';

/// Layar akar dengan navigasi ke tiga modul utama LifeMora.
///
/// Masih berupa kerangka navigasi (Fase 1). Isi tiap layar akan dibangun
/// bertahap di fase-fase berikutnya, lihat docs/roadmap.md.
class RootScreen extends StatefulWidget {
  const RootScreen({super.key});

  @override
  State<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends State<RootScreen> {
  int _currentIndex = 0;

  static const _screens = [
    RoadmapScreen(),
    ScheduleScreen(),
    ActivityLogScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() => _currentIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.account_tree_outlined),
            selectedIcon: Icon(Icons.account_tree),
            label: 'Roadmap',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_today_outlined),
            selectedIcon: Icon(Icons.calendar_today),
            label: 'Jadwal',
          ),
          NavigationDestination(
            icon: Icon(Icons.timer_outlined),
            selectedIcon: Icon(Icons.timer),
            label: 'Log Aktivitas',
          ),
        ],
      ),
    );
  }
}
