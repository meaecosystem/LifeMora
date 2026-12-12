import 'package:flutter/material.dart';

/// Layar log aktivitas (timer mulai/selesai).
///
/// Akan dibangun penuh di Fase 2 (lihat docs/roadmap.md): tombol mulai/
/// selesai, riwayat log bergaya visual, dan dialog konfirmasi pengaitan
/// otomatis ke node roadmap (lihat docs/decisions.md bagian "Log Aktivitas").
class ActivityLogScreen extends StatelessWidget {
  const ActivityLogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Log Aktivitas')),
      body: const Center(
        child: Text('Timer & riwayat log aktivitas akan dibangun di Fase 2.'),
      ),
    );
  }
}
