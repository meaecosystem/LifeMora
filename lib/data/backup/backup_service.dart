import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/drift.dart';

import '../../core/backup/lfmr_codec.dart';
import '../../core/database/app_database.dart';

/// Ringkasan isi sebuah backup, ditampilkan ke user sebelum memulihkan.
class BackupSummary {
  final DateTime createdAt;
  final int nodes;
  final int connections;
  final int slots;
  final int checklistItems;
  final int events;
  final int logs;
  final int laps;

  const BackupSummary({
    required this.createdAt,
    required this.nodes,
    required this.connections,
    required this.slots,
    required this.checklistItems,
    required this.events,
    required this.logs,
    required this.laps,
  });
}

/// Isi backup yang sudah divalidasi dan siap ditulis ke database.
class BackupSnapshot {
  final BackupSummary summary;
  final List<RoadmapNodesCompanion> nodes;
  final List<RoadmapConnectionsCompanion> connections;
  final List<ScheduleSlotsCompanion> slots;
  final List<ScheduleChecklistItemsCompanion> checklistItems;
  final List<CalendarEventsCompanion> events;
  final List<ActivityLogsCompanion> logs;
  final List<ActivityLogLapsCompanion> laps;

  const BackupSnapshot({
    required this.summary,
    required this.nodes,
    required this.connections,
    required this.slots,
    required this.checklistItems,
    required this.events,
    required this.logs,
    required this.laps,
  });
}

/// Mengubah seluruh isi database menjadi snapshot JSON (untuk dibungkus
/// [LfmrCodec]) dan sebaliknya memulihkan database dari snapshot.
///
/// Memulihkan MENGGANTI semua data yang ada, dan dilakukan dalam satu
/// transaksi: jika ada yang gagal, data lama tetap utuh.
class BackupService {
  static const String formatName = 'lifemora-backup';

  final AppDatabase _db;

  BackupService(this._db);

  // ---------------------------------------------------------------- Ekspor

  /// Snapshot seluruh data sebagai JSON UTF-8.
  Future<Uint8List> buildPayload() async {
    final nodes = await _db.select(_db.roadmapNodes).get();
    final connections = await _db.select(_db.roadmapConnections).get();
    final slots = await _db.select(_db.scheduleSlots).get();
    final items = await _db.select(_db.scheduleChecklistItems).get();
    final events = await _db.select(_db.calendarEvents).get();
    final logs = await _db.select(_db.activityLogs).get();
    final laps = await _db.select(_db.activityLogLaps).get();

    final json = <String, Object?>{
      'format': formatName,
      'schemaVersion': _db.schemaVersion,
      'createdAt': _fmt(DateTime.now()),
      'tables': {
        'roadmap_nodes': [
          for (final n in nodes)
            {
              'id': n.id,
              'title': n.title,
              'description': n.description,
              'posX': n.posX,
              'posY': n.posY,
              'color': n.color,
              'status': n.status.name,
              'createdAt': _fmt(n.createdAt),
              'updatedAt': _fmt(n.updatedAt),
            },
        ],
        'roadmap_connections': [
          for (final c in connections)
            {
              'id': c.id,
              'fromNodeId': c.fromNodeId,
              'toNodeId': c.toNodeId,
              'label': c.label,
              'createdAt': _fmt(c.createdAt),
            },
        ],
        'schedule_slots': [
          for (final s in slots)
            {
              'id': s.id,
              'title': s.title,
              'dayOfWeek': s.dayOfWeek,
              'startTimeMinutes': s.startTimeMinutes,
              'endTimeMinutes': s.endTimeMinutes,
              'color': s.color,
              'createdAt': _fmt(s.createdAt),
            },
        ],
        'schedule_checklist_items': [
          for (final i in items)
            {
              'id': i.id,
              'slotId': i.slotId,
              'content': i.content,
              'isDone': i.isDone,
              'createdAt': _fmt(i.createdAt),
              'completedAt':
                  i.completedAt == null ? null : _fmt(i.completedAt!),
            },
        ],
        'calendar_events': [
          for (final e in events)
            {
              'id': e.id,
              'title': e.title,
              'date': _fmt(e.date),
              'startTimeMinutes': e.startTimeMinutes,
              'endTimeMinutes': e.endTimeMinutes,
              'color': e.color,
              'createdAt': _fmt(e.createdAt),
            },
        ],
        'activity_logs': [
          for (final l in logs)
            {
              'id': l.id,
              'title': l.title,
              'startedAt': _fmt(l.startedAt),
              'endedAt': l.endedAt == null ? null : _fmt(l.endedAt!),
              'linkedRoadmapNodeId': l.linkedRoadmapNodeId,
              'linkedScheduleSlotId': l.linkedScheduleSlotId,
              'createdAt': _fmt(l.createdAt),
            },
        ],
        'activity_log_laps': [
          for (final p in laps)
            {
              'id': p.id,
              'activityLogId': p.activityLogId,
              'lapAt': _fmt(p.lapAt),
              'note': p.note,
            },
        ],
      },
    };
    return Uint8List.fromList(utf8.encode(jsonEncode(json)));
  }

  // ---------------------------------------------------------------- Impor

  /// Memvalidasi payload JSON hasil [LfmrCodec.decode]. Melempar
  /// [LfmrFormatException] jika isinya tidak valid.
  BackupSnapshot parsePayload(Uint8List payload) {
    try {
      final root = jsonDecode(utf8.decode(payload)) as Map<String, dynamic>;
      if (root['format'] != formatName) {
        throw const LfmrFormatException('File ini bukan backup LifeMora.');
      }
      final version = root['schemaVersion'] as int;
      if (version > _db.schemaVersion) {
        throw const LfmrFormatException(
          'Backup ini dibuat oleh versi LifeMora yang lebih baru. Perbarui '
          'aplikasi dulu.',
        );
      }
      final tables = root['tables'] as Map<String, dynamic>;
      List<Map<String, dynamic>> rows(String name) =>
          ((tables[name] ?? const []) as List)
              .map((e) => e as Map<String, dynamic>)
              .toList();

      final nodes = rows('roadmap_nodes').map((m) {
        return RoadmapNodesCompanion.insert(
          id: Value(m['id'] as int),
          title: m['title'] as String,
          description: Value(m['description'] as String?),
          posX: Value((m['posX'] as num).toDouble()),
          posY: Value((m['posY'] as num).toDouble()),
          color: Value(m['color'] as String?),
          status: Value(
            RoadmapNodeStatus.values.byName(m['status'] as String),
          ),
          createdAt: Value(_parse(m['createdAt'])),
          updatedAt: Value(_parse(m['updatedAt'])),
        );
      }).toList();

      final connections = rows('roadmap_connections').map((m) {
        return RoadmapConnectionsCompanion.insert(
          id: Value(m['id'] as int),
          fromNodeId: m['fromNodeId'] as int,
          toNodeId: m['toNodeId'] as int,
          label: Value(m['label'] as String?),
          createdAt: Value(_parse(m['createdAt'])),
        );
      }).toList();

      final slots = rows('schedule_slots').map((m) {
        return ScheduleSlotsCompanion.insert(
          id: Value(m['id'] as int),
          title: m['title'] as String,
          dayOfWeek: m['dayOfWeek'] as int,
          startTimeMinutes: m['startTimeMinutes'] as int,
          endTimeMinutes: Value(m['endTimeMinutes'] as int?),
          color: Value(m['color'] as String?),
          createdAt: Value(_parse(m['createdAt'])),
        );
      }).toList();

      final items = rows('schedule_checklist_items').map((m) {
        return ScheduleChecklistItemsCompanion.insert(
          id: Value(m['id'] as int),
          slotId: m['slotId'] as int,
          content: m['content'] as String,
          isDone: Value(m['isDone'] as bool),
          createdAt: Value(_parse(m['createdAt'])),
          completedAt: Value(_parseOrNull(m['completedAt'])),
        );
      }).toList();

      final events = rows('calendar_events').map((m) {
        return CalendarEventsCompanion.insert(
          id: Value(m['id'] as int),
          title: m['title'] as String,
          date: _parse(m['date']),
          startTimeMinutes: Value(m['startTimeMinutes'] as int?),
          endTimeMinutes: Value(m['endTimeMinutes'] as int?),
          color: Value(m['color'] as String?),
          createdAt: Value(_parse(m['createdAt'])),
        );
      }).toList();

      final logs = rows('activity_logs').map((m) {
        return ActivityLogsCompanion.insert(
          id: Value(m['id'] as int),
          title: m['title'] as String,
          startedAt: _parse(m['startedAt']),
          endedAt: Value(_parseOrNull(m['endedAt'])),
          linkedRoadmapNodeId: Value(m['linkedRoadmapNodeId'] as int?),
          linkedScheduleSlotId: Value(m['linkedScheduleSlotId'] as int?),
          createdAt: Value(_parse(m['createdAt'])),
        );
      }).toList();

      final laps = rows('activity_log_laps').map((m) {
        return ActivityLogLapsCompanion.insert(
          id: Value(m['id'] as int),
          activityLogId: m['activityLogId'] as int,
          lapAt: _parse(m['lapAt']),
          note: Value(m['note'] as String?),
        );
      }).toList();

      return BackupSnapshot(
        summary: BackupSummary(
          createdAt: _parse(root['createdAt']),
          nodes: nodes.length,
          connections: connections.length,
          slots: slots.length,
          checklistItems: items.length,
          events: events.length,
          logs: logs.length,
          laps: laps.length,
        ),
        nodes: nodes,
        connections: connections,
        slots: slots,
        checklistItems: items,
        events: events,
        logs: logs,
        laps: laps,
      );
    } on LfmrFormatException {
      rethrow;
    } catch (_) {
      throw const LfmrFormatException('Isi backup tidak valid atau rusak.');
    }
  }

  /// Mengganti SELURUH data dengan isi [snapshot], dalam satu transaksi.
  Future<void> restore(BackupSnapshot snapshot) {
    return _db.transaction(() async {
      // Hapus anak dulu, baru induk.
      await _db.delete(_db.activityLogLaps).go();
      await _db.delete(_db.activityLogs).go();
      await _db.delete(_db.calendarEvents).go();
      await _db.delete(_db.scheduleChecklistItems).go();
      await _db.delete(_db.scheduleSlots).go();
      await _db.delete(_db.roadmapConnections).go();
      await _db.delete(_db.roadmapNodes).go();

      // Masukkan induk dulu, baru anak (id asli dipertahankan supaya
      // semua relasi tetap nyambung).
      await _db.batch((b) {
        b.insertAll(_db.roadmapNodes, snapshot.nodes);
        b.insertAll(_db.roadmapConnections, snapshot.connections);
        b.insertAll(_db.scheduleSlots, snapshot.slots);
        b.insertAll(_db.scheduleChecklistItems, snapshot.checklistItems);
        b.insertAll(_db.calendarEvents, snapshot.events);
        b.insertAll(_db.activityLogs, snapshot.logs);
        b.insertAll(_db.activityLogLaps, snapshot.laps);
      });
    });
  }

  static String _fmt(DateTime value) => value.toUtc().toIso8601String();

  static DateTime _parse(Object? value) =>
      DateTime.parse(value as String).toLocal();

  static DateTime? _parseOrNull(Object? value) =>
      value == null ? null : _parse(value);
}
