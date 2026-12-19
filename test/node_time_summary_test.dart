import 'package:flutter_test/flutter_test.dart';
import 'package:lifemora/core/database/app_database.dart';
import 'package:lifemora/core/utils/node_time_summary.dart';

ActivityLog _log(
  int id, {
  int? nodeId,
  required DateTime start,
  DateTime? end,
}) =>
    ActivityLog(
      id: id,
      title: 'Log $id',
      startedAt: start,
      endedAt: end,
      linkedRoadmapNodeId: nodeId,
      linkedScheduleSlotId: null,
      createdAt: start,
    );

void main() {
  final t0 = DateTime(2026, 12, 1, 8);

  test('menjumlahkan sesi selesai per node dan mengabaikan log tanpa node', () {
    final result = buildNodeTimeSummaries([
      _log(1, nodeId: 1, start: t0, end: t0.add(const Duration(minutes: 30))),
      _log(
        2,
        nodeId: 1,
        start: t0.add(const Duration(hours: 2)),
        end: t0.add(const Duration(hours: 3)),
      ),
      _log(3, nodeId: 2, start: t0, end: t0.add(const Duration(minutes: 5))),
      _log(4, start: t0, end: t0.add(const Duration(hours: 9))),
    ]);

    expect(result[1]!.sessions, 2);
    expect(result[1]!.total, const Duration(minutes: 90));
    expect(result[1]!.lastEndedAt, t0.add(const Duration(hours: 3)));
    expect(result[2]!.total, const Duration(minutes: 5));
    expect(result.containsKey(null), isFalse);
    expect(result.length, 2);
  });

  test('sesi berjalan hanya menandai hasRunning, tidak masuk total', () {
    final result = buildNodeTimeSummaries([
      _log(1, nodeId: 7, start: t0),
    ]);
    expect(result[7]!.hasRunning, isTrue);
    expect(result[7]!.sessions, 0);
    expect(result[7]!.total, Duration.zero);
  });
}
