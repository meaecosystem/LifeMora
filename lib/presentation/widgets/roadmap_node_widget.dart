import 'package:flutter/material.dart';

import '../../core/database/app_database.dart';
import '../../core/theme/app_theme.dart';

/// Ukuran kartu node, dipakai juga oleh RoadmapCanvas & ConnectionsPainter
/// untuk menghitung titik sambung garis koneksi secara konsisten.
class RoadmapNodeDimensions {
  const RoadmapNodeDimensions._();
  static const double width = 140;
  static const double height = 64;
}

Color _colorForStatus(RoadmapNodeStatus status) {
  // Switch expression (bukan switch statement) dipakai di sini karena
  // bentuknya dijamin exhaustive oleh compiler untuk semua member enum --
  // switch statement lama bisa dianggap analyzer berpotensi "selesai
  // tanpa return" walau sebenarnya semua kasus sudah tertangani.
  return switch (status) {
    RoadmapNodeStatus.todo => AppColors.statusTodo,
    RoadmapNodeStatus.inProgress => AppColors.statusInProgress,
    RoadmapNodeStatus.done => AppColors.statusDone,
  };
}

/// Satu kartu node di kanvas roadmap.
///
/// Widget ini sendiri TIDAK menangani gesture apa pun (drag, tap, dsb) --
/// semua interaksi ditangani oleh RoadmapCanvas di level yang lebih tinggi
/// (lihat komentar di roadmap_canvas.dart) supaya satu tempat yang
/// bertanggung jawab memutuskan apakah sebuah gesture berarti "pindahkan
/// node ini" atau "mulai buat koneksi dari node ini".
class RoadmapNodeWidget extends StatelessWidget {
  final RoadmapNode node;
  final bool isHighlighted;
  final bool isConnectSource;

  const RoadmapNodeWidget({
    super.key,
    required this.node,
    this.isHighlighted = false,
    this.isConnectSource = false,
  });

  @override
  Widget build(BuildContext context) {
    final nodeColor = node.color != null
        ? Color(int.parse(node.color!.replaceFirst('#', '0xFF')))
        : AppColors.primary;

    return Container(
      width: RoadmapNodeDimensions.width,
      height: RoadmapNodeDimensions.height,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isConnectSource
              ? AppColors.primary
              : (isHighlighted ? nodeColor : nodeColor.withValues(alpha: 0.4)),
          width: isConnectSource ? 3 : 2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: _colorForStatus(node.status),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  node.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
