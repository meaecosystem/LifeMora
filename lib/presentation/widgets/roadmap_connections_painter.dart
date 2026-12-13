import 'package:flutter/material.dart';

import '../../core/database/app_database.dart';
import '../../core/theme/app_theme.dart';
import 'roadmap_node_widget.dart';

/// State sementara selagi pengguna menarik jari dari [fromNodeId] menuju
/// [currentPoint] untuk membuat koneksi baru (lihat RoadmapCanvas). Belum
/// tersimpan ke database -- hanya dipakai untuk menggambar garis "sedang
/// ditarik" sampai pengguna melepas jari di atas node tujuan.
class DraggingConnection {
  final int fromNodeId;
  final Offset currentPoint;

  const DraggingConnection({
    required this.fromNodeId,
    required this.currentPoint,
  });
}

/// Menggambar seluruh garis koneksi antar node, ditambah satu garis
/// "sementara" saat pengguna sedang menarik jari dari satu node menuju
/// titik lain (proses membuat koneksi baru, belum dilepas).
///
/// Posisi setiap node diambil dari [nodePositions] -- map id node ke
/// Offset pojok-kiri-atas kartunya di koordinat kanvas -- yang diisi &
/// diperbarui secara realtime oleh RoadmapCanvas selagi node di-drag,
/// sehingga garis ikut bergerak mengikuti node tanpa delay.
class RoadmapConnectionsPainter extends CustomPainter {
  final List<RoadmapConnection> connections;
  final Map<int, Offset> nodePositions;
  final DraggingConnection? draggingConnection;

  RoadmapConnectionsPainter({
    required this.connections,
    required this.nodePositions,
    this.draggingConnection,
  });

  Offset _centerOf(Offset topLeft) {
    return topLeft +
        const Offset(
          RoadmapNodeDimensions.width / 2,
          RoadmapNodeDimensions.height / 2,
        );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = AppColors.primary.withValues(alpha: 0.5)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    for (final connection in connections) {
      final fromPos = nodePositions[connection.fromNodeId];
      final toPos = nodePositions[connection.toNodeId];
      if (fromPos == null || toPos == null) continue;

      canvas.drawLine(_centerOf(fromPos), _centerOf(toPos), linePaint);
    }

    final dragging = draggingConnection;
    if (dragging != null) {
      final fromPos = nodePositions[dragging.fromNodeId];
      if (fromPos != null) {
        final draggingPaint = Paint()
          ..color = AppColors.primary.withValues(alpha: 0.8)
          ..strokeWidth = 2.5
          ..style = PaintingStyle.stroke;
        canvas.drawLine(_centerOf(fromPos), dragging.currentPoint, draggingPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant RoadmapConnectionsPainter oldDelegate) {
    return oldDelegate.connections != connections ||
        oldDelegate.nodePositions != nodePositions ||
        oldDelegate.draggingConnection != draggingConnection;
  }
}
