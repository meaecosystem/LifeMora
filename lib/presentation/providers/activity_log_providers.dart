import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/utils/node_time_summary.dart';
import '../../data/repositories/activity_log_repository.dart';
import 'database_provider.dart';

final activityLogRepositoryProvider = Provider<ActivityLogRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return ActivityLogRepository(db);
});

/// Sesi yang sedang aktif (null jika tidak ada sesi berjalan).
///
/// UI layar Log Aktivitas men-subscribe provider ini untuk memutuskan
/// apakah menampilkan tombol "Mulai" (tidak ada sesi aktif) atau tampilan
/// timer berjalan (ada sesi aktif) -- lihat docs/data-model.md bagian
/// "Aturan UI/UX Log Aktivitas".
final activeSessionProvider = StreamProvider.autoDispose<ActivityLog?>((ref) {
  final repo = ref.watch(activityLogRepositoryProvider);
  return repo.watchActiveSession();
});

/// Riwayat log yang sudah selesai, terbaru dulu.
final completedLogsProvider =
    StreamProvider.autoDispose<List<ActivityLog>>((ref) {
  final repo = ref.watch(activityLogRepositoryProvider);
  return repo.watchCompletedLogs();
});

/// Lap milik satu activity log tertentu.
final activityLogLapsProvider = StreamProvider.autoDispose
    .family<List<ActivityLogLap>, int>((ref, activityLogId) {
  final repo = ref.watch(activityLogRepositoryProvider);
  return repo.watchLaps(activityLogId);
});

/// Total waktu tercatat per node roadmap (kunci = id node). Node yang
/// belum punya sesi tidak ada di map; pakai [NodeTimeSummary.empty].
final nodeTimeSummariesProvider =
    StreamProvider.autoDispose<Map<int, NodeTimeSummary>>((ref) {
  final repo = ref.watch(activityLogRepositoryProvider);
  return repo.watchLinkedLogs().map(buildNodeTimeSummaries);
});
