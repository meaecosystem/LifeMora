import 'package:flutter/material.dart';

/// Dialog konfirmasi saat judul activity log yang baru saja diketik cocok
/// persis dengan judul sebuah node roadmap yang sudah ada.
///
/// Ini SATU-SATUNYA dialog yang muncul di alur mulai aktivitas (lihat
/// docs/decisions.md bagian "Log Aktivitas" & "Roadmap / Mind Map") --
/// bukan dialog konfirmasi untuk "mulai aktivitas" itu sendiri (yang
/// sengaja TIDAK memakai dialog apa pun), melainkan khusus untuk
/// menawarkan pengaitan ke roadmap, yang memang harus selalu lewat
/// persetujuan eksplisit pengguna sebelum dua data ini disambungkan.
///
/// Mengembalikan true jika pengguna memilih untuk mengaitkan, false/null
/// jika memilih tidak (atau menutup dialog dengan cara lain).
Future<bool> showRoadmapLinkConfirmationDialog(
  BuildContext context, {
  required String roadmapNodeTitle,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Kaitkan ke roadmap?'),
      content: Text(
        'Judul ini cocok dengan node roadmap "$roadmapNodeTitle". '
        'Kaitkan log aktivitas ini dengannya?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Tidak, biarkan terpisah'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Ya, kaitkan'),
        ),
      ],
    ),
  );

  return result ?? false;
}
