import 'package:drift/drift.dart';

import 'tables.dart';
import 'connection/connection.dart' as impl;

part 'app_database.g.dart';

/// Database utama LifeMora.
///
/// Skema lengkap & alasan desain tiap tabel ada di docs/data-model.md
/// dan docs/decisions.md di root repo.
@DriftDatabase(
  tables: [
    RoadmapNodes,
    RoadmapConnections,
    ScheduleSlots,
    ScheduleChecklistItems,
    CalendarEvents,
    ActivityLogs,
    ActivityLogLaps,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(impl.connect());

  /// Konstruktor khusus untuk testing, menerima QueryExecutor custom
  /// (mis. in-memory database) tanpa menyentuh filesystem device.
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (Migrator m) async {
        await m.createAll();
      },
      onUpgrade: (Migrator m, int from, int to) async {
        // Tambahkan langkah migrasi di sini setiap kali schemaVersion naik.
        // Jangan pernah mengubah/menghapus skema lama secara langsung —
        // selalu lewat migrasi bertahap supaya data pengguna yang sudah
        // ada tidak hilang. Contoh pola:
        //
        // if (from < 2) {
        //   await m.addColumn(roadmapNodes, roadmapNodes.someNewColumn);
        // }
      },
      beforeOpen: (details) async {
        await customStatement('PRAGMA foreign_keys = ON');
      },
    );
  }
}
