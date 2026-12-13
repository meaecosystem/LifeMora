import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/roadmap_providers.dart';

/// Dialog sederhana untuk membuat node roadmap baru di posisi tertentu.
///
/// Dipanggil dari dua tempat (lihat docs/decisions.md): tombol "+"
/// mengambang di RoadmapScreen, dan long-press di area kosong kanvas
/// (lihat RoadmapCanvas.onEmptyCanvasLongPress).
Future<void> showCreateNodeDialog(
  BuildContext context,
  WidgetRef ref, {
  required double posX,
  required double posY,
}) async {
  final controller = TextEditingController();

  final title = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Node baru'),
      content: TextField(
        controller: controller,
        autofocus: true,
        decoration: const InputDecoration(hintText: 'Judul node'),
        onSubmitted: (value) => Navigator.of(context).pop(value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(controller.text),
          child: const Text('Buat'),
        ),
      ],
    ),
  );

  controller.dispose();

  final trimmed = title?.trim() ?? '';
  if (trimmed.isEmpty) return;

  final repo = ref.read(roadmapRepositoryProvider);
  await repo.createNode(title: trimmed, posX: posX, posY: posY);
}
