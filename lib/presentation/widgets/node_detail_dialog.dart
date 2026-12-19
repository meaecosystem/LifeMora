import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/theme/app_theme.dart';
import '../providers/roadmap_providers.dart';
import 'node_time_section.dart';

/// Dialog detail node: edit judul/deskripsi/warna/status, atau hapus node.
///
/// Dibuka dengan men-tap sebuah node di kanvas (lihat
/// RoadmapCanvas.onNodeTap). Penghapusan node dilakukan dari sini --
/// terpisah dari alur hapus garis koneksi (lihat docs/decisions.md bagian
/// "Edit/hapus node & koneksi").
Future<void> showNodeDetailDialog(
  BuildContext context,
  WidgetRef ref,
  RoadmapNode node,
) async {
  await showDialog<void>(
    context: context,
    builder: (context) => _NodeDetailDialog(node: node),
  );
}

class _NodeDetailDialog extends ConsumerStatefulWidget {
  final RoadmapNode node;

  const _NodeDetailDialog({required this.node});

  @override
  ConsumerState<_NodeDetailDialog> createState() => _NodeDetailDialogState();
}

class _NodeDetailDialogState extends ConsumerState<_NodeDetailDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late RoadmapNodeStatus _status;
  String? _selectedColor;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.node.title);
    _descriptionController =
        TextEditingController(text: widget.node.description ?? '');
    _status = widget.node.status;
    _selectedColor = widget.node.color;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _onSavePressed() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) return;

    final repo = ref.read(roadmapRepositoryProvider);
    await repo.updateNodeDetails(
      id: widget.node.id,
      title: title,
      description: _descriptionController.text.trim().isEmpty
          ? null
          : _descriptionController.text.trim(),
      color: _selectedColor,
      status: _status,
    );

    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _onDeletePressed() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus node?'),
        content: Text(
          'Node "${widget.node.title}" beserta seluruh koneksinya akan '
          'dihapus permanen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final repo = ref.read(roadmapRepositoryProvider);
    await repo.deleteNode(widget.node.id);

    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Detail Node'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            NodeTimeSection(
              nodeId: widget.node.id,
              nodeTitle: widget.node.title,
            ),
            const Divider(height: 24),
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(labelText: 'Judul'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descriptionController,
              decoration: const InputDecoration(labelText: 'Deskripsi (opsional)'),
              maxLines: 3,
            ),
            const SizedBox(height: 16),
            const Text('Status'),
            const SizedBox(height: 8),
            SegmentedButton<RoadmapNodeStatus>(
              segments: const [
                ButtonSegment(
                  value: RoadmapNodeStatus.todo,
                  label: Text('Belum'),
                ),
                ButtonSegment(
                  value: RoadmapNodeStatus.inProgress,
                  label: Text('Jalan'),
                ),
                ButtonSegment(
                  value: RoadmapNodeStatus.done,
                  label: Text('Selesai'),
                ),
              ],
              selected: {_status},
              onSelectionChanged: (selection) {
                setState(() => _status = selection.first);
              },
            ),
            const SizedBox(height: 16),
            const Text('Warna'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: AppColors.nodePalette.map((color) {
                // ignore: deprecated_member_use
                final hex = '#${color.value.toRadixString(16).substring(2)}';
                final isSelected = _selectedColor == hex;
                return GestureDetector(
                  onTap: () => setState(() => _selectedColor = hex),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: isSelected
                          ? Border.all(color: Colors.black, width: 2)
                          : null,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _onDeletePressed,
          style: TextButton.styleFrom(foregroundColor: Colors.red),
          child: const Text('Hapus'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _onSavePressed,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
