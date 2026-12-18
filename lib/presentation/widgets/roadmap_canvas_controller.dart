import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'roadmap_node_widget.dart';

/// Pengendali kanvas roadmap: menyimpan transformasi zoom/pan dan ukuran
/// viewport, supaya widget lain (mis. editor node) bisa memindahkan
/// tampilan ke sebuah node atau menempatkan node baru di bagian kanvas
/// yang sedang terlihat.
///
/// Ukuran kanvas logis dan aturan batasnya didefinisikan di sini supaya
/// satu sumber kebenaran dipakai oleh kanvas, editor, dan logic clamp.
class RoadmapCanvasController {
  /// Ukuran area kanvas logis (bukan ukuran layar). Sengaja besar; batasnya
  /// digambar jelas dan node tidak bisa dibawa keluar dari area ini.
  static const double width = 10000;
  static const double height = 10000;

  /// Ruang tambahan di sekitar node (area sentuh handle koneksi), harus
  /// sama dengan yang dipakai RoadmapCanvas saat menggambar node.
  static const double nodeTouchPadding = 16;

  static const double maxScale = 2.5;

  final TransformationController transformation = TransformationController();

  /// Diisi oleh RoadmapCanvas setiap kali layout berubah.
  Size viewportSize = Size.zero;

  /// Skala terkecil: kanvas tidak pernah lebih kecil dari viewport.
  double minScale = 0.1;

  double get scale => transformation.value.getMaxScaleOnAxis();

  /// Menjaga posisi kiri-atas node tetap di dalam kanvas.
  static Offset clampPosition(Offset position) {
    const maxX = width - RoadmapNodeDimensions.width - nodeTouchPadding;
    const maxY = height - RoadmapNodeDimensions.height - nodeTouchPadding;
    return Offset(
      position.dx.clamp(0.0, maxX).toDouble(),
      position.dy.clamp(0.0, maxY).toDouble(),
    );
  }

  /// Titik tengah area kanvas yang terlihat, dalam koordinat kanvas.
  /// [bottomCovered] = tinggi (px layar) di bagian bawah yang tertutup
  /// overlay, supaya titik tengahnya dihitung dari bagian yang benar-benar
  /// terlihat.
  Offset visibleCenterScene({double bottomCovered = 0}) {
    if (viewportSize.isEmpty) return const Offset(width / 2, height / 2);
    final visibleHeight = math.max(0.0, viewportSize.height - bottomCovered);
    return transformation.toScene(
      Offset(viewportSize.width / 2, visibleHeight / 2),
    );
  }

  /// Memindahkan tampilan supaya [scenePoint] berada di tengah area yang
  /// terlihat. Posisi selalu dijaga agar tidak melewati batas kanvas.
  void focusOn(
    Offset scenePoint, {
    double? targetScale,
    double bottomCovered = 0,
  }) {
    if (viewportSize.isEmpty) return;
    final s = (targetScale ?? scale).clamp(minScale, maxScale).toDouble();
    transformation.value = _matrixFor(scenePoint, s, bottomCovered);
  }

  /// Menampilkan semua node sekaligus (atau pusat kanvas jika kosong).
  void fitAll(Iterable<Offset> topLefts, {double bottomCovered = 0}) {
    if (viewportSize.isEmpty) return;
    if (topLefts.isEmpty) {
      transformation.value =
          _matrixFor(const Offset(width / 2, height / 2), 1.0, bottomCovered);
      return;
    }
    var minX = double.infinity, minY = double.infinity;
    var maxX = -double.infinity, maxY = -double.infinity;
    for (final p in topLefts) {
      minX = math.min(minX, p.dx);
      minY = math.min(minY, p.dy);
      maxX = math.max(maxX, p.dx + RoadmapNodeDimensions.width);
      maxY = math.max(maxY, p.dy + RoadmapNodeDimensions.height);
    }
    const pad = 80.0;
    final boundsWidth = (maxX - minX) + pad * 2;
    final boundsHeight = (maxY - minY) + pad * 2;
    final visibleHeight = math.max(1.0, viewportSize.height - bottomCovered);
    final s = math
        .min(viewportSize.width / boundsWidth, visibleHeight / boundsHeight)
        .clamp(minScale, 1.0)
        .toDouble();
    transformation.value = _matrixFor(
      Offset((minX + maxX) / 2, (minY + maxY) / 2),
      s,
      bottomCovered,
    );
  }

  Matrix4 _matrixFor(Offset scenePoint, double s, double bottomCovered) {
    final visibleHeight = math.max(1.0, viewportSize.height - bottomCovered);
    final tx = _clampAxis(
      viewportSize.width / 2 - scenePoint.dx * s,
      viewportSize.width,
      width * s,
    );
    final ty = _clampAxis(
      visibleHeight / 2 - scenePoint.dy * s,
      viewportSize.height,
      height * s,
    );
    // Matrix4 kolom-mayor: entri 12 & 13 adalah translasi x & y.
    return Matrix4(
      s, 0, 0, 0, //
      0, s, 0, 0, //
      0, 0, 1, 0, //
      tx, ty, 0, 1,
    );
  }

  double _clampAxis(double t, double viewport, double content) {
    if (content <= viewport) return (viewport - content) / 2;
    return t.clamp(viewport - content, 0.0).toDouble();
  }

  void dispose() => transformation.dispose();
}
