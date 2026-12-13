import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../providers/roadmap_providers.dart';

/// Dialog konfirmasi hapus garis koneksi, dibuka saat sebuah garis ditap
/// di kanvas (lihat RoadmapCanvas.onConnectionTap).
///
/// Sengaja dipisah dari alur hapus node (lihat docs/decisions.md bagian
/// "Edit/hapus node & koneksi") -- menghapus sebuah koneksi tidak pernah
/// menghapus node yang dihubungkannya.
Future<void> showConnectionDeleteDialog(
  BuildContext context,
  WidgetRef ref,
  RoadmapConnection connection,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Hapus koneksi?'),
      content: const Text('Garis koneksi ini akan dihapus. Node yang terhubung tidak akan terpengaruh.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
          child: const Text('Hapus'),
        ),
      ],
    ),
  );

  if (confirmed == true) {
    final repo = ref.read(roadmapRepositoryProvider);
    await repo.deleteConnection(connection.id);
  }
}
