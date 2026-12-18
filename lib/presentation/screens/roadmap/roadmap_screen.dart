import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../widgets/connection_delete_dialog.dart';
import '../../widgets/create_node_dialog.dart';
import '../../widgets/node_detail_dialog.dart';
import '../../widgets/roadmap_canvas.dart';
import '../../widgets/roadmap_canvas_controller.dart';
import '../../widgets/roadmap_node_editor_sheet.dart';

/// Layar peta roadmap (mind map freeform).
///
/// Dua cara bekerja dengan node: langsung di kanvas (drag bebas,
/// long-press untuk membuat node) atau lewat Editor Node -- overlay daftar
/// vertikal yang bisa dibuka dari tombol mengambang.
class RoadmapScreen extends ConsumerStatefulWidget {
  const RoadmapScreen({super.key});

  @override
  ConsumerState<RoadmapScreen> createState() => _RoadmapScreenState();
}

class _RoadmapScreenState extends ConsumerState<RoadmapScreen> {
  final _canvasController = RoadmapCanvasController();
  bool _editorOpen = false;

  @override
  void dispose() {
    _canvasController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Roadmap')),
      body: Stack(
        children: [
          Positioned.fill(
            child: RoadmapCanvas(
              controller: _canvasController,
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
          ),
          if (_editorOpen)
            Positioned.fill(
              child: RoadmapNodeEditorSheet(
                canvasController: _canvasController,
                onClose: () => setState(() => _editorOpen = false),
              ),
            ),
        ],
      ),
      floatingActionButton: _editorOpen
          ? null
          : FloatingActionButton.extended(
              onPressed: () => setState(() => _editorOpen = true),
              icon: const Icon(Icons.view_list),
              label: const Text('Editor'),
            ),
    );
  }
}
