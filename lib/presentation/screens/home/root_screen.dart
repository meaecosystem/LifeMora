import 'package:flutter/material.dart';

import '../activity_log/activity_log_screen.dart';
import '../roadmap/roadmap_screen.dart';
import '../schedule/schedule_screen.dart';
import 'home_screen.dart';

/// Layar akar dengan navigasi ke empat modul utama LifeMora:
/// Beranda (ringkasan), Roadmap, Jadwal, dan Log Aktivitas.
class RootScreen extends StatefulWidget {
  const RootScreen({super.key});

  @override
  State<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends State<RootScreen> {
  int _currentIndex = 0;

  void _goTo(int index) => setState(() => _currentIndex = index);

  late final List<Widget> _screens = [
    HomeScreen(onNavigate: _goTo),
    const RoadmapScreen(),
    const ScheduleScreen(),
    const ActivityLogScreen(),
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
        onDestinationSelected: _goTo,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Beranda',
          ),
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
            label: 'Log',
          ),
        ],
      ),
    );
  }
}
