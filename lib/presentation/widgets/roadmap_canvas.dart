import 'dart:math' as math;
import 'dart:ui' show PointMode;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/theme/app_theme.dart';
import '../providers/roadmap_providers.dart';
import 'roadmap_canvas_controller.dart';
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

  /// Mengendalikan zoom/pan; dimiliki RoadmapScreen supaya editor node bisa
  /// ikut memindahkan tampilan.
  final RoadmapCanvasController controller;

  const RoadmapCanvas({
    super.key,
    required this.controller,
    required this.onNodeTap,
    required this.onEmptyCanvasLongPress,
    required this.onConnectionTap,
  });

  @override
  ConsumerState<RoadmapCanvas> createState() => _RoadmapCanvasState();
}

class _RoadmapCanvasState extends ConsumerState<RoadmapCanvas> {
  /// Posisi tiap node SELAGI di-drag (override sementara terhadap posisi
  /// dari database, supaya gerakan terasa instan tanpa menunggu write +
  /// stream roundtrip ke DB setiap frame). Ditulis ke DB & dibersihkan
  /// dari map ini begitu drag dilepas.
  final Map<int, Offset> _liveDragPositions = {};

  /// Posisi mentah (belum di-clamp) selama drag, supaya node yang mentok
  /// di tepi kanvas langsung ikut jari lagi begitu jari kembali ke dalam.
  final Map<int, Offset> _rawDragPositions = {};

  bool _didInitView = false;

  /// Node yang sedang menjadi sumber tarikan garis koneksi baru, jika ada.
  int? _connectingFromNodeId;
  Offset? _connectingCurrentPoint;

  final GlobalKey _canvasKey = GlobalKey();

  Offset _toCanvas(Offset global) =>
      (_canvasKey.currentContext!.findRenderObject()! as RenderBox)
          .globalToLocal(global);

  /// Koneksi yang garisnya berada dekat titik [point], jika ada.
  RoadmapConnection? _connectionAt(
    Offset point,
    List<RoadmapConnection> connections,
    Map<int, Offset> positions,
  ) {
    const center = Offset(
      RoadmapNodeDimensions.width / 2,
      RoadmapNodeDimensions.height / 2,
    );
    for (final connection in connections) {
      final from = positions[connection.fromNodeId];
      final to = positions[connection.toNodeId];
      if (from == null || to == null) continue;
      final a = from + center;
      final ab = to - from;
      if (ab.distanceSquared == 0) continue;
      final ap = point - a;
      final t = ((ap.dx * ab.dx + ap.dy * ab.dy) / ab.distanceSquared)
          .clamp(0.0, 1.0);
      if ((ap - ab * t).distance <= 16) return connection;
    }
    return null;
  }

  /// Posisi node selalu di-clamp ke dalam kanvas, sehingga node lama yang
  /// tersimpan di luar batas otomatis "tertarik" kembali ke tepi.
  Offset _basePositionOf(RoadmapNode node) {
    return _liveDragPositions[node.id] ??
        RoadmapCanvasController.clampPosition(Offset(node.posX, node.posY));
  }

  void _onNodeDragUpdate(RoadmapNode node, DragUpdateDetails details) {
    setState(() {
      final raw = (_rawDragPositions[node.id] ?? _basePositionOf(node)) +
          details.delta;
      _rawDragPositions[node.id] = raw;
      _liveDragPositions[node.id] = RoadmapCanvasController.clampPosition(raw);
    });
  }

  void _onNodeDragCancel(RoadmapNode node) {
    setState(() {
      _rawDragPositions.remove(node.id);
      _liveDragPositions.remove(node.id);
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
    setState(() {
      _liveDragPositions.remove(node.id);
      _rawDragPositions.remove(node.id);
    });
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
    final controller = widget.controller;
    final nodePositions = {
      for (final node in nodes) node.id: _basePositionOf(node),
    };
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = Size(constraints.maxWidth, constraints.maxHeight);
        controller.viewportSize = viewport;
        // Skala minimum: kanvas tidak boleh lebih kecil dari layar, jadi
        // area di luar kanvas tidak pernah terlihat.
        controller.minScale = math
            .max(
              viewport.width / RoadmapCanvasController.width,
              viewport.height / RoadmapCanvasController.height,
            )
            .clamp(0.02, 1.0)
            .toDouble();

        if (!_didInitView) {
          _didInitView = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            controller.fitAll(nodePositions.values);
          });
        }

        return Stack(
          children: [
            InteractiveViewer(
              transformationController: controller.transformation,
              constrained: false,
              minScale: controller.minScale,
              maxScale: RoadmapCanvasController.maxScale,
              boundaryMargin: EdgeInsets.zero,
              child: SizedBox(
                key: _canvasKey,
                width: RoadmapCanvasController.width,
                height: RoadmapCanvasController.height,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (details) {
                    final hit = _connectionAt(
                      details.localPosition,
                      connections,
                      nodePositions,
                    );
                    if (hit != null) widget.onConnectionTap(hit);
                  },
                  onLongPressStart: (details) {
                    widget.onEmptyCanvasLongPress(
                      RoadmapCanvasController.clampPosition(
                        details.localPosition,
                      ),
                    );
                  },
                  child: Stack(
                    children: [
                      // Latar kanvas: grid titik + bingkai tebal sebagai
                      // batas yang jelas.
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _CanvasBackgroundPainter(
                            background: isDark
                                ? const Color(0xFF1D1C2B)
                                : Colors.white,
                            dot: isDark
                                ? const Color(0x33FFFFFF)
                                : const Color(0x26000000),
                            border: AppColors.primary.withValues(alpha: 0.55),
                          ),
                        ),
                      ),

                      CustomPaint(
                        size: const Size(
                          RoadmapCanvasController.width,
                          RoadmapCanvasController.height,
                        ),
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

                      for (final node in nodes)
                        _buildPositionedNode(node, nodes),
                    ],
                  ),
                ),
              ),
            ),
            if (nodes.isEmpty)
              const IgnorePointer(
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(
                      'Belum ada node.\nBuka Editor atau tekan lama di '
                      'kanvas untuk menambah node.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            Positioned(
              top: 12,
              right: 12,
              child: IconButton.filledTonal(
                tooltip: 'Lihat semua node',
                icon: const Icon(Icons.fit_screen),
                onPressed: () => controller.fitAll(nodePositions.values),
              ),
            ),
          ],
        );
      },
    );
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
        onPanCancel: () => _onNodeDragCancel(node),
        // Diberi ruang ekstra 16px: area di luar batas Stack tidak bisa
        // disentuh, jadi handle harus berada sepenuhnya di dalamnya.
        child: SizedBox(
          width: RoadmapNodeDimensions.width + 16,
          height: RoadmapNodeDimensions.height + 16,
          child: Stack(
            children: [
              RoadmapNodeWidget(
                node: node,
                isConnectSource: _connectingFromNodeId == node.id,
              ),
              // Handle pojok kanan-bawah khusus untuk drag-to-connect.
              Positioned(
                right: 0,
                bottom: 0,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanStart: (details) => _onConnectHandleDragStart(
                    node,
                    _toCanvas(details.globalPosition),
                  ),
                  onPanUpdate: (details) => _onConnectHandleDragUpdate(
                    _toCanvas(details.globalPosition),
                  ),
                  onPanEnd: (_) {
                    final releasePoint = _connectingCurrentPoint;
                    if (releasePoint != null) {
                      _onConnectHandleDragEnd(allNodes, releasePoint);
                    }
                  },
                  child: SizedBox(
                    width: 40,
                    height: 40,
                    child: Center(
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
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Latar kanvas: warna dasar, grid titik, dan bingkai tebal di tepi sebagai
/// batas kanvas yang jelas (node tidak bisa melewati bingkai ini).
class _CanvasBackgroundPainter extends CustomPainter {
  final Color background;
  final Color dot;
  final Color border;

  const _CanvasBackgroundPainter({
    required this.background,
    required this.dot,
    required this.border,
  });

  static const double _gridSpacing = 150;
  static const double _borderWidth = 14;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = background);

    final points = <Offset>[];
    for (var x = _gridSpacing; x < size.width; x += _gridSpacing) {
      for (var y = _gridSpacing; y < size.height; y += _gridSpacing) {
        points.add(Offset(x, y));
      }
    }
    canvas.drawPoints(
      PointMode.points,
      points,
      Paint()
        ..color = dot
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawRect(
      rect.deflate(_borderWidth / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _borderWidth
        ..color = border,
    );
  }

  @override
  bool shouldRepaint(covariant _CanvasBackgroundPainter old) =>
      old.background != background || old.dot != dot || old.border != border;
}
