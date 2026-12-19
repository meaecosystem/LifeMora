import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/utils/duration_formatter.dart';
import '../../core/utils/node_time_summary.dart';
import '../providers/activity_log_providers.dart';

/// Teks ringkas waktu tercatat sebuah node, mis. "2j 10m • 5 sesi".
/// Null jika node belum punya sesi sama sekali.
String? describeNodeTime(NodeTimeSummary? summary) {
  if (summary == null) return null;
  if (summary.sessions == 0 && !summary.hasRunning) return null;
  final parts = <String>[
    if (summary.sessions > 0)
      '${DurationFormatter.compact(summary.total)} • ${summary.sessions} sesi',
    if (summary.hasRunning) 'sedang berjalan',
  ];
  return parts.join(' • ');
}

/// Bagian "Waktu" di detail node: ringkasan total waktu + tombol
/// mulai/stop timer yang langsung terkait ke node ini.
class NodeTimeSection extends ConsumerWidget {
  final int nodeId;
  final String nodeTitle;

  const NodeTimeSection({
    super.key,
    required this.nodeId,
    required this.nodeTitle,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final summary = ref.watch(nodeTimeSummariesProvider).valueOrNull?[nodeId];
    final activeAsync = ref.watch(activeSessionProvider);
    final active = activeAsync.valueOrNull;
    final isThisNode = active?.linkedRoadmapNodeId == nodeId;
    final otherRunning = active != null && !isThisNode;

    final summaryText = describeNodeTime(summary);
    final lastEnded = summary?.lastEndedAt;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.timer_outlined, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                summaryText ?? 'Belum ada waktu tercatat',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight:
                      summaryText == null ? FontWeight.w400 : FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        if (lastEnded != null)
          Padding(
            padding: const EdgeInsets.only(left: 26, top: 2),
            child: Text(
              'Sesi terakhir selesai ${_formatDay(lastEnded)}',
              style: theme.textTheme.bodySmall,
            ),
          ),
        const SizedBox(height: 8),
        FilledButton.tonalIcon(
          onPressed: !activeAsync.hasValue || otherRunning
              ? null
              : () => _toggle(context, ref, active),
          icon: Icon(isThisNode ? Icons.stop : Icons.play_arrow),
          label: Text(isThisNode ? 'Stop timer' : 'Mulai timer'),
        ),
        if (otherRunning)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Selesaikan sesi "${active?.title}" dulu.',
              style: theme.textTheme.bodySmall,
            ),
          ),
      ],
    );
  }

  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref,
    ActivityLog? active,
  ) async {
    final repo = ref.read(activityLogRepositoryProvider);
    try {
      if (active != null && active.linkedRoadmapNodeId == nodeId) {
        await repo.stopSession(active.id);
      } else {
        await repo.startSession(
          title: nodeTitle,
          linkedRoadmapNodeId: nodeId,
        );
      }
    } on StateError catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  static String _formatDay(DateTime value) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(value.year, value.month, value.day);
    final diff = today.difference(day).inDays;
    final time =
        '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
    if (diff == 0) return 'hari ini, $time';
    if (diff == 1) return 'kemarin, $time';
    return '${value.day}/${value.month}/${value.year}, $time';
  }
}
