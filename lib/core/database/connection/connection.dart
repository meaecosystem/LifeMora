import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Membuka koneksi database SQLite lokal di file system device.
///
/// Dipisah ke file tersendiri (bukan inline di app_database.dart) supaya
/// nanti mudah ditambahkan varian lain (mis. koneksi khusus Flutter Web
/// yang tidak bisa pakai dart:io) tanpa menyentuh definisi tabel/migrasi.
LazyDatabase connect() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'lifemora.db'));
    return NativeDatabase.createInBackground(file);
  });
}
