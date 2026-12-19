import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../core/utils/default_title_generator.dart';

/// Hasil pemeriksaan apakah sebuah judul cocok dengan node roadmap yang
/// sudah ada, dipakai untuk menawarkan pengaitan log ke roadmap.
class RoadmapTitleMatchResult {
  final int roadmapNodeId;
  final String roadmapNodeTitle;

  const RoadmapTitleMatchResult({
    required this.roadmapNodeId,
    required this.roadmapNodeTitle,
  });
}

/// Mengelola seluruh operasi terkait ActivityLogs & ActivityLogLaps.
///
/// Aturan inti yang dijaga repository ini (lihat docs/decisions.md &
/// docs/data-model.md bagian "Aturan UI/UX Log Aktivitas"):
/// - Hanya boleh ada SATU sesi aktif (endedAt == null) dalam satu waktu.
/// - Judul kosong diisi otomatis dengan pola "Aktivitas N".
/// - Durasi selalu dihitung dari selisih startedAt vs waktu sekarang,
///   tidak pernah bergantung pada proses yang terus berjalan.
class ActivityLogRepository {
  final AppDatabase _db;

  ActivityLogRepository(this._db);

  /// Stream sesi yang sedang aktif (endedAt masih null), atau null jika
  /// tidak ada sesi yang berjalan. UI layar log aktivitas men-subscribe ini
  /// untuk menentukan apakah menampilkan tombol "Mulai" atau tampilan
  /// timer berjalan.
  Stream<ActivityLog?> watchActiveSession() {
    final query = _db.select(_db.activityLogs)
      ..where((t) => t.endedAt.isNull())
      ..orderBy([(t) => OrderingTerm.desc(t.startedAt)])
      ..limit(1);
    return query.watchSingleOrNull();
  }

  /// Stream seluruh log yang sudah selesai (endedAt terisi), diurutkan
  /// terbaru dulu -- dipakai untuk riwayat.
  Stream<List<ActivityLog>> watchCompletedLogs() {
    final query = _db.select(_db.activityLogs)
      ..where((t) => t.endedAt.isNotNull())
      ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]);
    return query.watch();
  }

  /// Memulai sesi baru. Melempar [StateError] jika sudah ada sesi aktif --
  /// pemanggil (UI) seharusnya sudah mencegah ini duluan dengan mengecek
  /// [watchActiveSession], tapi pengecekan ini tetap jadi jaring pengaman
  /// terakhir di level data supaya aturan "hanya satu sesi aktif" tidak
  /// pernah bisa dilanggar walau ada race condition di UI.
  ///
  /// [title] boleh kosong/null -- akan diisi otomatis dengan pola
  /// "Aktivitas N" (lihat DefaultTitleGenerator).
  /// [linkedRoadmapNodeId] diisi jika pengguna sudah mengonfirmasi
  /// pengaitan ke sebuah node roadmap (lihat [findRoadmapTitleMatch]).
  /// [linkedScheduleSlotId] diisi jika sesi dimulai langsung dari sebuah
  /// slot jadwal.
  Future<ActivityLog> startSession({
    String? title,
    int? linkedRoadmapNodeId,
    int? linkedScheduleSlotId,
  }) async {
    return _db.transaction(() async {
      final alreadyActive = await (_db.select(_db.activityLogs)
            ..where((t) => t.endedAt.isNull()))
          .getSingleOrNull();
      if (alreadyActive != null) {
        throw StateError(
          'Sudah ada sesi aktif (id=${alreadyActive.id}). '
          'Selesaikan sesi tersebut dulu sebelum memulai yang baru.',
        );
      }

      final resolvedTitle = await _resolveTitle(title);
      final now = DateTime.now();

      final id = await _db.into(_db.activityLogs).insert(
            ActivityLogsCompanion.insert(
              title: resolvedTitle,
              startedAt: now,
              linkedRoadmapNodeId: Value(linkedRoadmapNodeId),
              linkedScheduleSlotId: Value(linkedScheduleSlotId),
            ),
          );

      return (_db.select(_db.activityLogs)..where((t) => t.id.equals(id)))
          .getSingle();
    });
  }

  /// Jika [title] kosong/null, hasilkan judul default "Aktivitas N"
  /// berdasarkan log tanpa judul yang masih ada saat ini.
  Future<String> _resolveTitle(String? title) async {
    final trimmed = title?.trim() ?? '';
    if (trimmed.isNotEmpty) return trimmed;

    final allTitles = await (_db.selectOnly(_db.activityLogs)
          ..addColumns([_db.activityLogs.title]))
        .map((row) => row.read(_db.activityLogs.title)!)
        .get();

    return DefaultTitleGenerator.next(allTitles);
  }

  /// Mengubah judul sesi yang sedang aktif (dipanggil saat pengguna
  /// mengetik di kolom judul selagi timer berjalan).
  Future<void> renameActiveSession(int id, String newTitle) async {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return; // Jangan simpan judul kosong secara eksplisit.
    await (_db.update(_db.activityLogs)..where((t) => t.id.equals(id)))
        .write(ActivityLogsCompanion(title: Value(trimmed)));
  }

  /// Semua log (selesai maupun berjalan) yang terkait ke sebuah node
  /// roadmap. Dipakai untuk ringkasan waktu per node.
  Stream<List<ActivityLog>> watchLinkedLogs() =>
      (_db.select(_db.activityLogs)
            ..where((t) => t.linkedRoadmapNodeId.isNotNull()))
          .watch();

  /// Menandai sesi selesai dengan waktu sekarang.
  Future<void> stopSession(int id) async {
    await (_db.update(_db.activityLogs)..where((t) => t.id.equals(id))).write(
      ActivityLogsCompanion(endedAt: Value(DateTime.now())),
    );
  }

  /// Menambahkan satu lap/checkpoint ke sesi [activityLogId]. Tidak
  /// mempengaruhi timer utama sama sekali -- murni pencatatan waktu.
  Future<void> addLap(int activityLogId, {String? note}) async {
    await _db.into(_db.activityLogLaps).insert(
          ActivityLogLapsCompanion.insert(
            activityLogId: activityLogId,
            lapAt: DateTime.now(),
            note: Value(note),
          ),
        );
  }

  /// Stream seluruh lap milik satu activity log, urut waktu.
  Stream<List<ActivityLogLap>> watchLaps(int activityLogId) {
    final query = _db.select(_db.activityLogLaps)
      ..where((t) => t.activityLogId.equals(activityLogId))
      ..orderBy([(t) => OrderingTerm.asc(t.lapAt)]);
    return query.watch();
  }

  /// Mencari apakah [title] cocok persis (case-insensitive + trim, lihat
  /// TitleMatcher) dengan judul salah satu node roadmap yang ada. Dipakai
  /// UI untuk menawarkan dialog konfirmasi pengaitan log ke roadmap --
  /// repository ini TIDAK PERNAH mengaitkan secara otomatis tanpa
  /// persetujuan pengguna (lihat docs/decisions.md).
  Future<RoadmapTitleMatchResult?> findRoadmapTitleMatch(String title) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return null;

    final nodes = await _db.select(_db.roadmapNodes).get();

    for (final node in nodes) {
      if (_normalize(node.title) == _normalize(trimmed)) {
        return RoadmapTitleMatchResult(
          roadmapNodeId: node.id,
          roadmapNodeTitle: node.title,
        );
      }
    }
    return null;
  }

  String _normalize(String value) {
    return value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  }
}
