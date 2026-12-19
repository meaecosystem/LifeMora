import '../database/app_database.dart';

/// Ringkasan waktu yang tercatat untuk satu node roadmap, dihitung dari
/// activity log yang terkait ke node tersebut.
class NodeTimeSummary {
  /// Total durasi dari sesi yang sudah selesai.
  final Duration total;

  /// Jumlah sesi yang sudah selesai.
  final int sessions;

  /// Kapan sesi terakhir selesai (null jika belum ada).
  final DateTime? lastEndedAt;

  /// True jika ada sesi untuk node ini yang masih berjalan.
  final bool hasRunning;

  const NodeTimeSummary({
    this.total = Duration.zero,
    this.sessions = 0,
    this.lastEndedAt,
    this.hasRunning = false,
  });

  static const NodeTimeSummary empty = NodeTimeSummary();
}

/// Mengelompokkan [logs] per node roadmap. Log tanpa node terkait
/// diabaikan. Sesi yang masih berjalan tidak dihitung ke total (hanya
/// menandai [NodeTimeSummary.hasRunning]).
Map<int, NodeTimeSummary> buildNodeTimeSummaries(Iterable<ActivityLog> logs) {
  final result = <int, NodeTimeSummary>{};
  for (final log in logs) {
    final nodeId = log.linkedRoadmapNodeId;
    if (nodeId == null) continue;
    final current = result[nodeId] ?? NodeTimeSummary.empty;
    final ended = log.endedAt;
    if (ended == null) {
      result[nodeId] = NodeTimeSummary(
        total: current.total,
        sessions: current.sessions,
        lastEndedAt: current.lastEndedAt,
        hasRunning: true,
      );
    } else {
      final last = current.lastEndedAt;
      result[nodeId] = NodeTimeSummary(
        total: current.total + ended.difference(log.startedAt),
        sessions: current.sessions + 1,
        lastEndedAt: last == null || ended.isAfter(last) ? ended : last,
        hasRunning: current.hasRunning,
      );
    }
  }
  return result;
}
