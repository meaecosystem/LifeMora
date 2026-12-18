import 'package:drift/drift.dart';

/// Status pengerjaan sebuah node roadmap.
enum RoadmapNodeStatus { todo, inProgress, done }

/// Satu node di peta roadmap (mind map freeform).
///
/// Lihat docs/data-model.md di root repo untuk penjelasan lengkap skema ini.
class RoadmapNodes extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Judul node. Dipakai juga untuk pencocokan otomatis dengan
  /// judul activity log (lihat ActivityLogs).
  TextColumn get title => text().withLength(min: 1, max: 200)();

  TextColumn get description => text().nullable()();

  /// Posisi node di kanvas freeform.
  RealColumn get posX => real().withDefault(const Constant(0))();
  RealColumn get posY => real().withDefault(const Constant(0))();

  /// Kode warna hex, mis. "#5B4FE5". Nullable = pakai warna default tema.
  TextColumn get color => text().nullable()();

  TextColumn get status =>
      textEnum<RoadmapNodeStatus>().withDefault(
        Constant(RoadmapNodeStatus.todo.name),
      )();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

/// Garis koneksi antar node roadmap.
///
/// Sengaja dibuat sebagai tabel relasi many-to-many (bukan kolom parentId
/// di RoadmapNodes) karena koneksi antar node bersifat bebas: satu node
/// bisa terhubung ke berapa pun node lain, tidak dibatasi hierarki
/// parent-child tunggal. Lihat docs/decisions.md bagian "Roadmap / Mind Map".
class RoadmapConnections extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get fromNodeId =>
      integer().references(RoadmapNodes, #id, onDelete: KeyAction.cascade)();
  IntColumn get toNodeId =>
      integer().references(RoadmapNodes, #id, onDelete: KeyAction.cascade)();

  /// Teks opsional yang tampil di atas garis koneksi.
  TextColumn get label => text().nullable()();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Slot jadwal yang berulang setiap minggu, mis. "Matematika" tiap Senin.
///
/// Berbeda dari CalendarEvents (yang tanggal spesifik & tidak berulang).
class ScheduleSlots extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get title => text().withLength(min: 1, max: 200)();

  /// 1 = Senin ... 7 = Minggu (mengikuti konvensi DateTime.weekday Dart).
  IntColumn get dayOfWeek => integer()();

  /// Disimpan sebagai menit-sejak-tengah-malam (0-1439) supaya mudah
  /// diurutkan & dibandingkan tanpa perlu parsing string waktu.
  IntColumn get startTimeMinutes => integer()();
  IntColumn get endTimeMinutes => integer().nullable()();

  TextColumn get color => text().nullable()();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Item checklist di dalam satu ScheduleSlot.
///
/// PENTING: tabel ini bersifat append-only & permanen, BUKAN direset tiap
/// minggu. Item yang belum selesai (isDone = false) akan terus tampil di
/// slot terkait sampai dicentang. Item yang sudah selesai pindah ke arsip
/// "Selesai" dan bisa dikembalikan dengan uncentang. Pengguna bisa menambah item baru ke slot yang sama kapan saja.
/// Lihat docs/decisions.md bagian "Jadwal" untuk alasan di balik model ini.
class ScheduleChecklistItems extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get slotId =>
      integer().references(ScheduleSlots, #id, onDelete: KeyAction.cascade)();

  /// Isi tugas/checklist, mis. "hafalin rumus pecahan". Nama kolom sengaja
  /// "content" (bukan "text") supaya tidak bentrok dengan method text()
  /// bawaan Drift yang dipakai untuk mendeklarasikan kolom ini sendiri.
  TextColumn get content => text().withLength(min: 1, max: 500)();

  BoolColumn get isDone => boolean().withDefault(const Constant(false))();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get completedAt => dateTime().nullable()();
}

/// Event untuk tanggal spesifik yang tidak berulang.
///
/// Opsional/pelengkap dari ScheduleSlots — dipakai untuk hal seperti
/// "ulangan tanggal 15 Januari" yang bukan bagian dari rutinitas mingguan.
class CalendarEvents extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get title => text().withLength(min: 1, max: 200)();

  DateTimeColumn get date => dateTime()();

  IntColumn get startTimeMinutes => integer().nullable()();
  IntColumn get endTimeMinutes => integer().nullable()();

  TextColumn get color => text().nullable()();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Catatan sesi aktivitas berbasis timer (mulai -> selesai).
///
/// Bisa berdiri sendiri (judul bebas, tidak terhubung ke apapun), terhubung
/// ke sebuah RoadmapNode (lewat pencocokan judul + konfirmasi user, lihat
/// docs/decisions.md), atau terhubung ke sebuah ScheduleSlot (jika sesi
/// dimulai langsung dari slot jadwal).
class ActivityLogs extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get title => text().withLength(min: 1, max: 200)();

  DateTimeColumn get startedAt => dateTime()();

  /// null berarti sesi masih berjalan (belum ditekan "Selesai").
  DateTimeColumn get endedAt => dateTime().nullable()();

  IntColumn get linkedRoadmapNodeId => integer()
      .nullable()
      .references(RoadmapNodes, #id, onDelete: KeyAction.setNull)();

  IntColumn get linkedScheduleSlotId => integer()
      .nullable()
      .references(ScheduleSlots, #id, onDelete: KeyAction.setNull)();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Lap/checkpoint opsional di dalam satu sesi ActivityLog.
///
/// Sebuah "lap" hanyalah penanda waktu di tengah sesi yang sedang atau
/// sudah berjalan (mis. menandai pergantian sub-topik dalam satu sesi
/// belajar panjang). Lap TIDAK menghentikan atau mempengaruhi timer utama,
/// dan bukan sesi/log yang berdiri sendiri -- selalu menempel ke satu
/// ActivityLog melalui activityLogId.
class ActivityLogLaps extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get activityLogId => integer()
      .references(ActivityLogs, #id, onDelete: KeyAction.cascade)();

  DateTimeColumn get lapAt => dateTime()();

  /// Catatan singkat opsional untuk lap ini, mis. "pindah ke bab integral".
  TextColumn get note => text().nullable()();
}
