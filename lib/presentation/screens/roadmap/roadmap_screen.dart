import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../widgets/connection_delete_dialog.dart';
import '../../widgets/create_node_dialog.dart';
import '../../widgets/node_detail_dialog.dart';
import '../../widgets/roadmap_canvas.dart';

/// Layar peta roadmap (mind map freeform).
///
/// Lihat docs/decisions.md bagian "Roadmap / Mind Map" untuk aturan
/// interaksi lengkap. Layar ini sendiri hanya merangkai RoadmapCanvas
/// dengan dialog-dialog terkait (buat node, detail/edit node, hapus
/// koneksi) dan tombol "+" mengambang.
class RoadmapScreen extends ConsumerWidget {
  const RoadmapScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Roadmap')),
      body: RoadmapCanvas(
        onNodeTap: (node) => showNodeDetailDialog(context, ref, node),
        onConnectionTap: (connection) =>
            showConnectionDeleteDialog(context, ref, connection),
        onEmptyCanvasLongPress: (canvasPosition) => showCreateNodeDialog(
          context,
          ref,
          posX: canvasPosition.dx,
          posY: canvasPosition.dy,
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          // FAB membuat node di titik tetap (tengah area kanvas yang
          // sering terlihat) -- berbeda dari long-press yang membuat node
          // persis di titik yang ditekan. Lihat docs/decisions.md: FAB
          // dan long-press adalah dua cara yang sengaja disediakan
          // berdampingan untuk membuat node baru.
          showCreateNodeDialog(context, ref, posX: 200, posY: 200);
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
