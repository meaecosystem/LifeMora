import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';

/// Mengelola seluruh operasi terkait RoadmapNodes & RoadmapConnections.
///
/// Koneksi antar node sengaja bebas many-to-many (lihat docs/decisions.md
/// bagian "Roadmap / Mind Map") -- repository ini tidak memberlakukan
/// batasan hierarki apa pun selain mencegah sebuah node terhubung ke
/// dirinya sendiri dan mencegah koneksi duplikat.
class RoadmapRepository {
  final AppDatabase _db;

  RoadmapRepository(this._db);

  Stream<List<RoadmapNode>> watchNodes() {
    return _db.select(_db.roadmapNodes).watch();
  }

  Stream<List<RoadmapConnection>> watchConnections() {
    return _db.select(_db.roadmapConnections).watch();
  }

  Future<RoadmapNode> createNode({
    required String title,
    required double posX,
    required double posY,
    String? description,
    String? color,
    RoadmapNodeStatus status = RoadmapNodeStatus.todo,
  }) async {
    final id = await _db.into(_db.roadmapNodes).insert(
          RoadmapNodesCompanion.insert(
            title: title,
            posX: Value(posX),
            posY: Value(posY),
            description: Value(description),
            color: Value(color),
            status: Value(status),
          ),
        );
    return (_db.select(_db.roadmapNodes)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  /// Memperbarui posisi node, dipanggil berkali-kali selagi node di-drag.
  /// Dipisah dari [updateNodeDetails] karena frekuensi panggilnya jauh
  /// lebih tinggi (tiap frame drag) dan tidak perlu menyentuh updatedAt
  /// dengan cara yang sama seperti perubahan konten.
  Future<void> updateNodePosition(int id, double posX, double posY) async {
    await (_db.update(_db.roadmapNodes)..where((t) => t.id.equals(id))).write(
      RoadmapNodesCompanion(
        posX: Value(posX),
        posY: Value(posY),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> updateNodeDetails({
    required int id,
    required String title,
    String? description,
    String? color,
    required RoadmapNodeStatus status,
  }) async {
    await (_db.update(_db.roadmapNodes)..where((t) => t.id.equals(id))).write(
      RoadmapNodesCompanion(
        title: Value(title),
        description: Value(description),
        color: Value(color),
        status: Value(status),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Menghapus node. Koneksi yang melibatkan node ini otomatis ikut
  /// terhapus lewat ON DELETE CASCADE di skema (lihat tables.dart).
  Future<void> deleteNode(int id) async {
    await (_db.delete(_db.roadmapNodes)..where((t) => t.id.equals(id))).go();
  }

  /// Membuat koneksi dari [fromNodeId] ke [toNodeId]. Mengembalikan null
  /// (tanpa membuat apa pun) jika [fromNodeId] == [toNodeId] (node tidak
  /// boleh terhubung ke dirinya sendiri) atau koneksi antara kedua node
  /// ini (pada arah mana pun) sudah ada sebelumnya.
  Future<RoadmapConnection?> createConnection({
    required int fromNodeId,
    required int toNodeId,
    String? label,
  }) async {
    if (fromNodeId == toNodeId) return null;

    final existing = await (_db.select(_db.roadmapConnections)
          ..where((t) =>
              (t.fromNodeId.equals(fromNodeId) &
                  t.toNodeId.equals(toNodeId)) |
              (t.fromNodeId.equals(toNodeId) &
                  t.toNodeId.equals(fromNodeId))))
        .getSingleOrNull();
    if (existing != null) return null;

    final id = await _db.into(_db.roadmapConnections).insert(
          RoadmapConnectionsCompanion.insert(
            fromNodeId: fromNodeId,
            toNodeId: toNodeId,
            label: Value(label),
          ),
        );
    return (_db.select(_db.roadmapConnections)..where((t) => t.id.equals(id)))
        .getSingle();
  }

  Future<void> deleteConnection(int id) async {
    await (_db.delete(_db.roadmapConnections)..where((t) => t.id.equals(id)))
        .go();
  }
}
