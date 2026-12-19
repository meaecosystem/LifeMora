import 'package:drift/drift.dart' show OrderingTerm;
import 'package:intl/intl.dart';

import '../../core/database/app_database.dart';
import '../../core/utils/duration_formatter.dart';
import '../../core/utils/node_time_summary.dart';

/// Satu tabel data yang enak dibaca manusia: judul sheet/file, header
/// kolom, dan baris-barisnya. Nilai bertipe num dijadikan sel angka di
/// XLSX; lainnya dijadikan teks.
class ExportTable {
  /// Nama untuk sheet (XLSX) dan file (CSV).
  final String name;
  final List<String> headers;
  final List<List<Object?>> rows;

  const ExportTable({
    required this.name,
    required this.headers,
    required this.rows,
  });
}

/// Data yang bisa dipilih untuk dibagikan.
enum ExportDataset {
  roadmap('Roadmap', 'Node roadmap beserta koneksinya'),
  schedule('Jadwal', 'Slot jadwal dan checklist tugasnya'),
  activityLog('Log Aktivitas', 'Riwayat sesi timer'),
  nodeTime('Waktu per Node', 'Total waktu tercatat per node roadmap');

  final String label;
  final String description;
  const ExportDataset(this.label, this.description);
}

/// Membaca database dan menyusunnya menjadi [ExportTable] yang rapi.
class ExportTableBuilder {
  final AppDatabase _db;

  ExportTableBuilder(this._db);

  static final DateFormat _dateTime = DateFormat('yyyy-MM-dd HH:mm');
  static const _dayNames = [
    '',
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  Future<ExportTable> build(ExportDataset dataset) {
    return switch (dataset) {
      ExportDataset.roadmap => _roadmap(),
      ExportDataset.schedule => _schedule(),
      ExportDataset.activityLog => _activityLog(),
      ExportDataset.nodeTime => _nodeTime(),
    };
  }

  static String _dt(DateTime? value) =>
      value == null ? '' : _dateTime.format(value);

  static String _clock(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
      '${(minutes % 60).toString().padLeft(2, '0')}';

  static String _statusLabel(RoadmapNodeStatus status) => switch (status) {
        RoadmapNodeStatus.todo => 'Belum',
        RoadmapNodeStatus.inProgress => 'Sedang jalan',
        RoadmapNodeStatus.done => 'Selesai',
      };

  static int _minutes(Duration d) => (d.inSeconds / 60).round();

  Future<ExportTable> _roadmap() async {
    final nodes = await (_db.select(_db.roadmapNodes)
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    final connections = await _db.select(_db.roadmapConnections).get();
    final titleById = {for (final n in nodes) n.id: n.title};

    String joinTitles(Iterable<int> ids) =>
        ids.map((id) => titleById[id] ?? '?').join('; ');

    final rows = <List<Object?>>[
      for (final n in nodes)
        [
          n.id,
          n.title,
          n.description ?? '',
          _statusLabel(n.status),
          n.color ?? '',
          joinTitles(
            connections.where((c) => c.fromNodeId == n.id).map((c) => c.toNodeId),
          ),
          joinTitles(
            connections.where((c) => c.toNodeId == n.id).map((c) => c.fromNodeId),
          ),
          _dt(n.createdAt),
          _dt(n.updatedAt),
        ],
    ];
    return ExportTable(
      name: 'Roadmap',
      headers: const [
        'ID',
        'Judul',
        'Deskripsi',
        'Status',
        'Warna',
        'Mengarah ke',
        'Datang dari',
        'Dibuat',
        'Diubah',
      ],
      rows: rows,
    );
  }

  Future<ExportTable> _schedule() async {
    final slots = await (_db.select(_db.scheduleSlots)
          ..orderBy([
            (t) => OrderingTerm.asc(t.dayOfWeek),
            (t) => OrderingTerm.asc(t.startTimeMinutes),
          ]))
        .get();
    final items = await (_db.select(_db.scheduleChecklistItems)
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();

    final rows = <List<Object?>>[];
    for (final slot in slots) {
      final day = (slot.dayOfWeek >= 1 && slot.dayOfWeek <= 7)
          ? _dayNames[slot.dayOfWeek]
          : '${slot.dayOfWeek}';
      final start = _clock(slot.startTimeMinutes);
      final end = slot.endTimeMinutes == null ? '' : _clock(slot.endTimeMinutes!);
      final slotItems = items.where((i) => i.slotId == slot.id).toList();

      if (slotItems.isEmpty) {
        rows.add([day, start, end, slot.title, '', '', '', '']);
        continue;
      }
      for (final item in slotItems) {
        rows.add([
          day,
          start,
          end,
          slot.title,
          item.content,
          item.isDone ? 'Selesai' : 'Belum',
          _dt(item.createdAt),
          _dt(item.completedAt),
        ]);
      }
    }
    return ExportTable(
      name: 'Jadwal',
      headers: const [
        'Hari',
        'Mulai',
        'Selesai',
        'Slot',
        'Tugas',
        'Status tugas',
        'Dibuat',
        'Selesai pada',
      ],
      rows: rows,
    );
  }

  Future<ExportTable> _activityLog() async {
    final logs = await (_db.select(_db.activityLogs)
          ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]))
        .get();
    final nodes = await _db.select(_db.roadmapNodes).get();
    final slots = await _db.select(_db.scheduleSlots).get();
    final laps = await _db.select(_db.activityLogLaps).get();
    final nodeTitle = {for (final n in nodes) n.id: n.title};
    final slotTitle = {for (final s in slots) s.id: s.title};

    final rows = <List<Object?>>[
      for (final log in logs)
        [
          log.title,
          _dt(log.startedAt),
          log.endedAt == null ? 'Sedang berjalan' : _dt(log.endedAt),
          log.endedAt == null
              ? null
              : _minutes(log.endedAt!.difference(log.startedAt)),
          log.endedAt == null
              ? ''
              : DurationFormatter.compact(
                  log.endedAt!.difference(log.startedAt),
                ),
          nodeTitle[log.linkedRoadmapNodeId] ?? '',
          slotTitle[log.linkedScheduleSlotId] ?? '',
          laps.where((l) => l.activityLogId == log.id).length,
        ],
    ];
    return ExportTable(
      name: 'Log Aktivitas',
      headers: const [
        'Aktivitas',
        'Mulai',
        'Selesai',
        'Durasi (menit)',
        'Durasi',
        'Node roadmap',
        'Slot jadwal',
        'Jumlah lap',
      ],
      rows: rows,
    );
  }

  Future<ExportTable> _nodeTime() async {
    final nodes = await (_db.select(_db.roadmapNodes)
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
    final logs = await (_db.select(_db.activityLogs)
          ..where((t) => t.linkedRoadmapNodeId.isNotNull()))
        .get();
    final summaries = buildNodeTimeSummaries(logs);

    final rows = <List<Object?>>[
      for (final n in nodes)
        () {
          final s = summaries[n.id] ?? NodeTimeSummary.empty;
          return <Object?>[
            n.title,
            _statusLabel(n.status),
            s.sessions,
            _minutes(s.total),
            s.sessions == 0 ? '' : DurationFormatter.compact(s.total),
            _dt(s.lastEndedAt),
          ];
        }(),
    ];
    return ExportTable(
      name: 'Waktu per Node',
      headers: const [
        'Node',
        'Status',
        'Jumlah sesi',
        'Total waktu (menit)',
        'Total waktu',
        'Sesi terakhir',
      ],
      rows: rows,
    );
  }
}
