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

  /// Item yang belum selesai; yang sudah dicentang pindah ke arsip
  /// ([watchDoneItems]).
  Stream<List<ScheduleChecklistItem>> watchOpenItems(int slotId) =>
      (_db.select(_db.scheduleChecklistItems)
            ..where((t) => t.slotId.equals(slotId) & t.isDone.equals(false))
            ..orderBy([(t) => OrderingTerm.asc(t.id)]))
          .watch();

  /// Arsip: item yang sudah dicentang, yang terbaru selesai di atas.
  Stream<List<ScheduleChecklistItem>> watchDoneItems(int slotId) =>
      (_db.select(_db.scheduleChecklistItems)
            ..where((t) => t.slotId.equals(slotId) & t.isDone.equals(true))
            ..orderBy([(t) => OrderingTerm.desc(t.completedAt)]))
          .watch();

  /// Seluruh item yang belum selesai di semua slot (untuk ringkasan Beranda).
  Stream<List<ScheduleChecklistItem>> watchAllOpenItems() =>
      (_db.select(_db.scheduleChecklistItems)
            ..where((t) => t.isDone.equals(false)))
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

  /// Mengembalikan item dari arsip ke daftar aktif (uncentang).
  Future<void> reopenItem(int id) async {
    await (_db.update(_db.scheduleChecklistItems)
          ..where((t) => t.id.equals(id)))
        .write(const ScheduleChecklistItemsCompanion(
      isDone: Value(false),
      completedAt: Value(null),
    ));
  }
}
