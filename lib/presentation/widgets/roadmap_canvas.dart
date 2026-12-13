import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/theme/app_theme.dart';
import '../providers/roadmap_providers.dart';
import 'roadmap_connections_painter.dart';
import 'roadmap_node_widget.dart';

/// Kanvas freeform tempat seluruh node roadmap ditempatkan & dihubungkan.
///
/// Tiga interaksi utama yang ditangani di sini (lihat docs/decisions.md
/// bagian "Roadmap / Mind Map"):
/// 1. Drag badan node -> memindahkan posisinya (disimpan ke DB saat dilepas).
/// 2. Drag dari "handle" kecil di pojok node -> menarik garis koneksi
///    menuju node lain; dilepas di atas node lain = koneksi baru dibuat.
/// 3. Long-press di area kosong kanvas -> membuat node baru di titik itu
///    (FAB "+" di pojok layar, dirender oleh RoadmapScreen, adalah cara
///    kedua untuk membuat node baru -- lihat docs/decisions.md).
///
/// Zoom & pan kanvas secara keseluruhan ditangani oleh InteractiveViewer
/// bawaan Flutter, bukan logic kustom.
class RoadmapCanvas extends ConsumerStatefulWidget {
  /// Dipanggil saat sebuah node ditap (bukan di-drag) -- RoadmapScreen
  /// memakai ini untuk membuka dialog detail/edit node.
  final void Function(RoadmapNode node) onNodeTap;

  /// Dipanggil saat area kosong kanvas di-long-press, dengan posisi di
  /// koordinat kanvas (sudah memperhitungkan offset pan/zoom saat ini) --
  /// RoadmapScreen memakai ini untuk membuka dialog "buat node baru".
  final void Function(Offset canvasPosition) onEmptyCanvasLongPress;

  /// Dipanggil saat sebuah garis koneksi ditap -- RoadmapScreen memakai
  /// ini untuk menawarkan opsi hapus koneksi tersebut.
  final void Function(RoadmapConnection connection) onConnectionTap;

  const RoadmapCanvas({
    super.key,
    required this.onNodeTap,
    required this.onEmptyCanvasLongPress,
    required this.onConnectionTap,
  });

  @override
  ConsumerState<RoadmapCanvas> createState() => _RoadmapCanvasState();
}

/// Ukuran area kanvas logis (bukan ukuran layar). Node bisa ditempatkan di
/// mana saja dalam area ini; InteractiveViewer menyediakan scroll/zoom
/// untuk menjelajahinya. Cukup besar supaya roadmap yang berkembang tidak
/// cepat kehabisan ruang, tapi tetap terbatas (bukan tak terhingga) supaya
/// perhitungan tetap sederhana.
const double _canvasWidth = 4000;
const double _canvasHeight = 4000;

class _RoadmapCanvasState extends ConsumerState<RoadmapCanvas> {
  /// Posisi tiap node SELAGI di-drag (override sementara terhadap posisi
  /// dari database, supaya gerakan terasa instan tanpa menunggu write +
  /// stream roundtrip ke DB setiap frame). Ditulis ke DB & dibersihkan
  /// dari map ini begitu drag dilepas.
  final Map<int, Offset> _liveDragPositions = {};

  /// Node yang sedang menjadi sumber tarikan garis koneksi baru, jika ada.
  int? _connectingFromNodeId;
  Offset? _connectingCurrentPoint;

  Offset _basePositionOf(RoadmapNode node) {
    return _liveDragPositions[node.id] ?? Offset(node.posX, node.posY);
  }

  void _onNodeDragUpdate(RoadmapNode node, DragUpdateDetails details) {
    setState(() {
      final current = _basePositionOf(node);
      _liveDragPositions[node.id] = current + details.delta;
    });
  }

  Future<void> _onNodeDragEnd(RoadmapNode node) async {
    final finalPosition = _liveDragPositions[node.id];
    if (finalPosition == null) return;

    final repo = ref.read(roadmapRepositoryProvider);
    await repo.updateNodePosition(node.id, finalPosition.dx, finalPosition.dy);

    // Posisi sekarang sudah tersimpan di DB; map live-drag dibersihkan
    // supaya build berikutnya memakai nilai dari stream provider lagi
    // (yang sudah konsisten dengan apa yang baru saja ditulis).
    setState(() => _liveDragPositions.remove(node.id));
  }

  void _onConnectHandleDragStart(RoadmapNode node, Offset canvasPoint) {
    setState(() {
      _connectingFromNodeId = node.id;
      _connectingCurrentPoint = canvasPoint;
    });
  }

  void _onConnectHandleDragUpdate(Offset canvasPoint) {
    if (_connectingFromNodeId == null) return;
    setState(() => _connectingCurrentPoint = canvasPoint);
  }

  Future<void> _onConnectHandleDragEnd(
    List<RoadmapNode> nodes,
    Offset releasePoint,
  ) async {
    final fromNodeId = _connectingFromNodeId;
    setState(() {
      _connectingFromNodeId = null;
      _connectingCurrentPoint = null;
    });
    if (fromNodeId == null) return;

    final targetNode = _nodeAtPoint(nodes, releasePoint, excludeId: fromNodeId);
    if (targetNode == null) return; // Dilepas di area kosong -> batal.

    final repo = ref.read(roadmapRepositoryProvider);
    await repo.createConnection(fromNodeId: fromNodeId, toNodeId: targetNode.id);
  }

  /// Mencari node yang area kartunya memuat [point], dipakai untuk
  /// menentukan node tujuan saat drag-to-connect dilepas.
  RoadmapNode? _nodeAtPoint(
    List<RoadmapNode> nodes,
    Offset point, {
    int? excludeId,
  }) {
    for (final node in nodes) {
      if (node.id == excludeId) continue;
      final topLeft = _basePositionOf(node);
      final rect = topLeft &
          const Size(
            RoadmapNodeDimensions.width,
            RoadmapNodeDimensions.height,
          );
      if (rect.contains(point)) return node;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final nodesAsync = ref.watch(roadmapNodesProvider);
    final connectionsAsync = ref.watch(roadmapConnectionsProvider);

    return nodesAsync.when(
      data: (nodes) {
        return connectionsAsync.when(
          data: (connections) => _buildCanvas(context, nodes, connections),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(child: Text('Gagal memuat koneksi: $error')),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(child: Text('Gagal memuat node: $error')),
    );
  }

  Widget _buildCanvas(
    BuildContext context,
    List<RoadmapNode> nodes,
    List<RoadmapConnection> connections,
  ) {
    final nodePositions = {
      for (final node in nodes) node.id: _basePositionOf(node),
    };

    return InteractiveViewer(
      constrained: false,
      minScale: 0.3,
      maxScale: 2.5,
      boundaryMargin: const EdgeInsets.all(400),
      child: SizedBox(
        width: _canvasWidth,
        height: _canvasHeight,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPressStart: (details) {
            widget.onEmptyCanvasLongPress(details.localPosition);
          },
          child: Stack(
            children: [
              // Latar belakang transparan agar GestureDetector di atas
              // tetap menangkap long-press di area tanpa node.
              Positioned.fill(child: Container(color: Colors.transparent)),

              CustomPaint(
                size: const Size(_canvasWidth, _canvasHeight),
                painter: RoadmapConnectionsPainter(
                  connections: connections,
                  nodePositions: nodePositions,
                  draggingConnection: _connectingFromNodeId != null &&
                          _connectingCurrentPoint != null
                      ? DraggingConnection(
                          fromNodeId: _connectingFromNodeId!,
                          currentPoint: _connectingCurrentPoint!,
                        )
                      : null,
                ),
              ),

              // Lapisan tak kasat mata untuk menangkap tap pada garis
              // koneksi. Ditempatkan sebelum node di Stack supaya node
              // tetap bisa menang menangkap tap di area yang tumpang
              // tindih dengan sebuah garis.
              ..._buildConnectionHitAreas(connections, nodePositions),

              for (final node in nodes) _buildPositionedNode(node, nodes),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildConnectionHitAreas(
    List<RoadmapConnection> connections,
    Map<int, Offset> nodePositions,
  ) {
    const hitAreaThickness = 20.0;
    final widgets = <Widget>[];

    for (final connection in connections) {
      final fromPos = nodePositions[connection.fromNodeId];
      final toPos = nodePositions[connection.toNodeId];
      if (fromPos == null || toPos == null) continue;

      const nodeCenter = Offset(
        RoadmapNodeDimensions.width / 2,
        RoadmapNodeDimensions.height / 2,
      );
      final from = fromPos + nodeCenter;
      final to = toPos + nodeCenter;

      widgets.add(
        Positioned(
          left: (from.dx < to.dx ? from.dx : to.dx) - hitAreaThickness / 2,
          top: (from.dy < to.dy ? from.dy : to.dy) - hitAreaThickness / 2,
          width: (from.dx - to.dx).abs() + hitAreaThickness,
          height: (from.dy - to.dy).abs() + hitAreaThickness,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => widget.onConnectionTap(connection),
          ),
        ),
      );
    }

    return widgets;
  }

  Widget _buildPositionedNode(RoadmapNode node, List<RoadmapNode> allNodes) {
    final position = _basePositionOf(node);

    return Positioned(
      left: position.dx,
      top: position.dy,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onNodeTap(node),
        onPanUpdate: (details) => _onNodeDragUpdate(node, details),
        onPanEnd: (_) => _onNodeDragEnd(node),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            RoadmapNodeWidget(
              node: node,
              isConnectSource: _connectingFromNodeId == node.id,
            ),
            // Handle kecil di pojok kanan-bawah: area terpisah khusus
            // untuk memulai drag-to-connect, supaya tidak ambigu dengan
            // drag badan node (yang berarti "pindahkan node").
            Positioned(
              right: -8,
              bottom: -8,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: (details) {
                  final canvasPoint = position +
                      const Offset(
                        RoadmapNodeDimensions.width - 4,
                        RoadmapNodeDimensions.height - 4,
                      );
                  _onConnectHandleDragStart(node, canvasPoint);
                },
                onPanUpdate: (details) {
                  final current = _connectingCurrentPoint ?? position;
                  _onConnectHandleDragUpdate(current + details.delta);
                },
                onPanEnd: (_) {
                  final releasePoint = _connectingCurrentPoint;
                  if (releasePoint != null) {
                    _onConnectHandleDragEnd(allNodes, releasePoint);
                  }
                },
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: const Icon(
                    Icons.arrow_outward,
                    size: 14,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
