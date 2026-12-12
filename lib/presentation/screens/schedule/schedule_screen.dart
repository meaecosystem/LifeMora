import 'package:flutter/material.dart';

/// Layar jadwal mingguan (slot berulang + checklist append-only).
///
/// Akan dibangun penuh di Fase 4 (lihat docs/roadmap.md): tampilan slot per
/// hari, checklist di dalam tiap slot, toggle tampilan bulanan/mingguan,
/// dan integrasi mulai/stop log aktivitas langsung dari sebuah slot.
class ScheduleScreen extends StatelessWidget {
  const ScheduleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Jadwal')),
      body: const Center(
        child: Text('Tampilan jadwal mingguan akan dibangun di Fase 4.'),
      ),
    );
  }
}
