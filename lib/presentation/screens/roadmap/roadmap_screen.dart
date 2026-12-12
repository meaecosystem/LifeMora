import 'package:flutter/material.dart';

/// Layar peta roadmap (mind map freeform).
///
/// Akan dibangun penuh di Fase 3 (lihat docs/roadmap.md): kanvas freeform
/// dengan drag & drop node, garis koneksi many-to-many antar node, dan
/// integrasi mulai/stop log aktivitas langsung dari sebuah node.
class RoadmapScreen extends StatelessWidget {
  const RoadmapScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Roadmap')),
      body: const Center(
        child: Text('Kanvas roadmap akan dibangun di Fase 3.'),
      ),
    );
  }
}
