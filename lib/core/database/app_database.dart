import 'package:drift/drift.dart';

import 'connection/connection.dart' as impl;
import 'tables.dart';

// 'export' (bukan sekadar 'import' di atas) SENGAJA ditambahkan: file lain
// yang mengimpor app_database.dart perlu bisa langsung memakai
// RoadmapNodeStatus dan class/enum lain yang didefinisikan di tables.dart,
// tanpa harus mengimpor tables.dart secara terpisah. Tanpa export ini,
// kode yang mengimpor app_database.dart hanya mendapat AppDatabase & class
// turunannya, tapi tidak mendapat enum/class lain dari tables.dart --
// itulah persis penyebab error "Undefined class 'RoadmapNodeStatus'" yang
// pernah terjadi di roadmap_repository.dart, node_detail_dialog.dart, dan
// roadmap_node_widget.dart (semuanya hanya meng-import app_database.dart).
export 'tables.dart';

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
