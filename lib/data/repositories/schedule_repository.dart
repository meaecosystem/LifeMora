import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';

/// Operasi slot jadwal mingguan dan checklist append-only.
class ScheduleRepository {
  final AppDatabase _db;

  ScheduleRepository(this._db);

  Stream<List<ScheduleSlot>> watchSlots(int day) => (_db.select(_db.scheduleSlots)
        ..where((t) => t.dayOfWeek.equals(day))
        ..orderBy([(t) => OrderingTerm.asc(t.startTimeMinutes)]))
      .watch();

  /// [id] null berarti slot baru.
  Future<void> saveSlot({
    int? id,
    required String title,
    required int day,
    required int start,
    int? end,
  }) async {
    final data = ScheduleSlotsCompanion(
      title: Value(title.trim()),
      dayOfWeek: Value(day),
      startTimeMinutes: Value(start),
      endTimeMinutes: Value(end),
    );
    if (id == null) {
      await _db.into(_db.scheduleSlots).insert(data);
    } else {
      await (_db.update(_db.scheduleSlots)..where((t) => t.id.equals(id)))
          .write(data);
    }
  }

  Future<void> deleteSlot(int id) =>
      (_db.delete(_db.scheduleSlots)..where((t) => t.id.equals(id))).go();

  /// Hanya item yang belum selesai; yang sudah dicentang tidak tampil lagi.
  Stream<List<ScheduleChecklistItem>> watchOpenItems(int slotId) =>
      (_db.select(_db.scheduleChecklistItems)
            ..where((t) => t.slotId.equals(slotId) & t.isDone.equals(false))
            ..orderBy([(t) => OrderingTerm.asc(t.id)]))
          .watch();

  Future<void> addItem(int slotId, String content) async {
    await _db.into(_db.scheduleChecklistItems).insert(
          ScheduleChecklistItemsCompanion.insert(
            slotId: slotId,
            content: content.trim(),
          ),
        );
  }

  Future<void> completeItem(int id) async {
    await (_db.update(_db.scheduleChecklistItems)
          ..where((t) => t.id.equals(id)))
        .write(ScheduleChecklistItemsCompanion(
      isDone: const Value(true),
      completedAt: Value(DateTime.now()),
    ));
  }
}
