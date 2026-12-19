import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/theme/app_theme.dart';
import '../providers/activity_log_providers.dart';
import '../providers/roadmap_providers.dart';
import 'roadmap_canvas_controller.dart';
import 'node_time_section.dart';
import 'roadmap_node_widget.dart';

/// Editor node berupa overlay daftar vertikal.
///
/// Node di kanvas tetap bebas di-drag, sedangkan editor ini menampilkan
/// semua node sebagai daftar vertikal yang rapi: nama bisa diedit langsung,
/// status bisa diubah dengan satu ketukan, dan baris bisa dibuka untuk
/// mengedit deskripsi, warna, atau menghapus node. Panel ini bisa
/// ditarik naik/turun, dan kanvas di belakangnya tetap bisa dipakai.
class RoadmapNodeEditorSheet extends ConsumerStatefulWidget {
  final RoadmapCanvasController canvasController;
  final VoidCallback onClose;

  const RoadmapNodeEditorSheet({
    super.key,
    required this.canvasController,
    required this.onClose,
  });

  @override
  ConsumerState<RoadmapNodeEditorSheet> createState() =>
      _RoadmapNodeEditorSheetState();
}

class _RoadmapNodeEditorSheetState
    extends ConsumerState<RoadmapNodeEditorSheet> {
  final _sheetController = DraggableScrollableController();
  final _newTitle = TextEditingController();
  final _newTitleFocus = FocusNode();

  @override
  void dispose() {
    _sheetController.dispose();
    _newTitle.dispose();
    _newTitleFocus.dispose();
    super.dispose();
  }

  /// Tinggi (px layar) bagian bawah kanvas yang sedang tertutup panel.
  double _coveredHeight() {
    if (!_sheetController.isAttached) return 0;
    return widget.canvasController.viewportSize.height * _sheetController.size;
  }

  Future<void> _addNode(int existingCount) async {
    final title = _newTitle.text.trim();
    if (title.isEmpty) return;
    _newTitle.clear();

    // Node baru ditaruh di tengah bagian kanvas yang terlihat, digeser
    // sedikit per node supaya tidak menumpuk persis. Setelah itu bebas
    // di-drag di kanvas.
    final center = widget.canvasController
        .visibleCenterScene(bottomCovered: _coveredHeight());
    final stagger = (existingCount % 6) * 28.0;
    final position = RoadmapCanvasController.clampPosition(
      Offset(
        center.dx - RoadmapNodeDimensions.width / 2 + stagger,
        center.dy - RoadmapNodeDimensions.height / 2 + stagger,
      ),
    );

    await ref
        .read(roadmapRepositoryProvider)
        .createNode(title: title, posX: position.dx, posY: position.dy);
    if (mounted) _newTitleFocus.requestFocus();
  }

  void _locate(RoadmapNode node) {
    final topLeft =
        RoadmapCanvasController.clampPosition(Offset(node.posX, node.posY));
    widget.canvasController.focusOn(
      topLeft +
          const Offset(
            RoadmapNodeDimensions.width / 2,
            RoadmapNodeDimensions.height / 2,
          ),
      targetScale: widget.canvasController.scale < 0.8
          ? 0.8
          : widget.canvasController.scale,
      bottomCovered: _coveredHeight(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final nodes = [...(ref.watch(roadmapNodesProvider).valueOrNull ?? [])]
      ..sort((a, b) => a.id.compareTo(b.id));
    final connections =
        ref.watch(roadmapConnectionsProvider).valueOrNull ?? const [];
    final connectionCount = <int, int>{};
    for (final c in connections) {
      connectionCount[c.fromNodeId] = (connectionCount[c.fromNodeId] ?? 0) + 1;
      connectionCount[c.toNodeId] = (connectionCount[c.toNodeId] ?? 0) + 1;
    }

    return DraggableScrollableSheet(
      controller: _sheetController,
      initialChildSize: 0.5,
      minChildSize: 0.18,
      maxChildSize: 0.92,
      snap: true,
      snapSizes: const [0.18, 0.5, 0.92],
      builder: (context, scrollController) {
        return Material(
          elevation: 12,
          color: theme.colorScheme.surface,
          surfaceTintColor: Colors.transparent,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          clipBehavior: Clip.antiAlias,
          child: CustomScrollView(
            controller: scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(child: _buildHeader(theme, nodes.length)),
              if (nodes.isEmpty)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(
                      child: Text(
                        'Belum ada node. Ketik nama di atas lalu tekan +.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                )
              else
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final node = nodes[index];
                      return _NodeEditorRow(
                        key: ValueKey(node.id),
                        node: node,
                        connectionCount: connectionCount[node.id] ?? 0,
                        onLocate: () => _locate(node),
                      );
                    },
                    childCount: nodes.length,
                  ),
                ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 32 + MediaQuery.of(context).viewInsets.bottom,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(ThemeData theme, int nodeCount) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                'Editor Node',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 8),
              Text('$nodeCount node', style: theme.textTheme.bodySmall),
              const Spacer(),
              IconButton(
                tooltip: 'Tutup editor',
                icon: const Icon(Icons.close),
                onPressed: widget.onClose,
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextField(
              controller: _newTitle,
              focusNode: _newTitleFocus,
              maxLength: 200,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _addNode(nodeCount),
              decoration: InputDecoration(
                hintText: 'Tambah node baru',
                counterText: '',
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                suffixIcon: IconButton(
                  tooltip: 'Tambah node',
                  icon: const Icon(Icons.add_circle),
                  onPressed: () => _addNode(nodeCount),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Satu baris node di editor: judul bisa diedit langsung, dot status bisa
/// diketuk untuk ganti status, dan baris bisa dibuka untuk detail lain.
class _NodeEditorRow extends ConsumerStatefulWidget {
  final RoadmapNode node;
  final int connectionCount;
  final VoidCallback onLocate;

  const _NodeEditorRow({
    super.key,
    required this.node,
    required this.connectionCount,
    required this.onLocate,
  });

  @override
  ConsumerState<_NodeEditorRow> createState() => _NodeEditorRowState();
}

class _NodeEditorRowState extends ConsumerState<_NodeEditorRow> {
  late final TextEditingController _title;
  late final TextEditingController _description;
  final _titleFocus = FocusNode();
  final _descriptionFocus = FocusNode();
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.node.title);
    _description = TextEditingController(text: widget.node.description ?? '');
    _titleFocus.addListener(() {
      if (mounted && !_titleFocus.hasFocus) _save();
    });
    _descriptionFocus.addListener(() {
      if (mounted && !_descriptionFocus.hasFocus) _save();
    });
  }

  @override
  void didUpdateWidget(covariant _NodeEditorRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Sinkronkan teks dari database selama kolom tidak sedang diedit.
    if (!_titleFocus.hasFocus && _title.text != widget.node.title) {
      _title.text = widget.node.title;
    }
    final description = widget.node.description ?? '';
    if (!_descriptionFocus.hasFocus && _description.text != description) {
      _description.text = description;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _titleFocus.dispose();
    _descriptionFocus.dispose();
    super.dispose();
  }

  Future<void> _save({
    String? color,
    RoadmapNodeStatus? status,
  }) async {
    final node = widget.node;
    final title = _title.text.trim();
    if (title.isEmpty) {
      // Judul tidak boleh kosong: kembalikan ke judul tersimpan.
      _title.text = node.title;
    }
    final description = _description.text.trim();
    await ref.read(roadmapRepositoryProvider).updateNodeDetails(
          id: node.id,
          title: title.isEmpty ? node.title : title,
          description: description.isEmpty ? null : description,
          color: color ?? node.color,
          status: status ?? node.status,
        );
  }

  void _cycleStatus() {
    final next = switch (widget.node.status) {
      RoadmapNodeStatus.todo => RoadmapNodeStatus.inProgress,
      RoadmapNodeStatus.inProgress => RoadmapNodeStatus.done,
      RoadmapNodeStatus.done => RoadmapNodeStatus.todo,
    };
    _save(status: next);
  }

  Future<void> _delete() async {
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
    await ref.read(roadmapRepositoryProvider).deleteNode(widget.node.id);
  }

  static Color _statusColor(RoadmapNodeStatus status) => switch (status) {
        RoadmapNodeStatus.todo => AppColors.statusTodo,
        RoadmapNodeStatus.inProgress => AppColors.statusInProgress,
        RoadmapNodeStatus.done => AppColors.statusDone,
      };

  static String _statusLabel(RoadmapNodeStatus status) => switch (status) {
        RoadmapNodeStatus.todo => 'Belum',
        RoadmapNodeStatus.inProgress => 'Jalan',
        RoadmapNodeStatus.done => 'Selesai',
      };

  @override
  Widget build(BuildContext context) {
    final node = widget.node;
    final theme = Theme.of(context);
    final timeText = describeNodeTime(
      ref.watch(nodeTimeSummariesProvider).valueOrNull?[node.id],
    );

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Status: ${_statusLabel(node.status)} (ketuk untuk '
                      'mengubah)',
                  onPressed: _cycleStatus,
                  icon: Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      color: _statusColor(node.status),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Expanded(
                  child: TextField(
                    controller: _title,
                    focusNode: _titleFocus,
                    maxLength: 200,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _save(),
                    style: theme.textTheme.bodyLarge
                        ?.copyWith(fontWeight: FontWeight.w600),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      isDense: true,
                      counterText: '',
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Lihat di kanvas',
                  icon: const Icon(Icons.my_location),
                  onPressed: widget.onLocate,
                ),
                IconButton(
                  tooltip: _expanded ? 'Ringkas' : 'Detail',
                  icon: Icon(_expanded ? Icons.expand_less : Icons.expand_more),
                  onPressed: () => setState(() => _expanded = !_expanded),
                ),
              ],
            ),
            if (timeText != null)
              Padding(
                padding: const EdgeInsets.only(left: 52, bottom: 4),
                child: Text(timeText, style: theme.textTheme.bodySmall),
              ),
            if (_expanded)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    NodeTimeSection(nodeId: node.id, nodeTitle: node.title),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _description,
                      focusNode: _descriptionFocus,
                      minLines: 1,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Deskripsi (opsional)',
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final status in RoadmapNodeStatus.values)
                          ChoiceChip(
                            label: Text(_statusLabel(status)),
                            selected: node.status == status,
                            onSelected: (_) => _save(status: status),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: AppColors.nodePalette.map((color) {
                        final hex =
                            // ignore: deprecated_member_use
                            '#${color.value.toRadixString(16).substring(2)}';
                        final isSelected = node.color == hex;
                        return GestureDetector(
                          onTap: () => _save(color: hex),
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: isSelected
                                  ? Border.all(
                                      color: theme.colorScheme.onSurface,
                                      width: 2,
                                    )
                                  : null,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text(
                          '${widget.connectionCount} koneksi',
                          style: theme.textTheme.bodySmall,
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: _delete,
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.red,
                          ),
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('Hapus'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
