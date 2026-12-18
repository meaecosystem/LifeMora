import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../providers/activity_log_providers.dart';
import '../providers/schedule_providers.dart';
import 'slot_dialog.dart';

class ScheduleSlotCard extends ConsumerStatefulWidget {
  const ScheduleSlotCard({super.key, required this.slot});

  final ScheduleSlot slot;

  @override
  ConsumerState<ScheduleSlotCard> createState() => _ScheduleSlotCardState();
}

class _ScheduleSlotCardState extends ConsumerState<ScheduleSlotCard> {
  final _input = TextEditingController();
  bool _showDone = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    _input.clear();
    await ref.read(scheduleRepositoryProvider).addItem(widget.slot.id, text);
  }

  @override
  Widget build(BuildContext context) {
    final slot = widget.slot;
    final items = ref.watch(openItemsProvider(slot.id)).valueOrNull ?? [];
    final doneItems = ref.watch(doneItemsProvider(slot.id)).valueOrNull ?? [];
    final session = ref.watch(activeSessionProvider);
    final active = session.valueOrNull;
    final isMine = active?.linkedScheduleSlotId == slot.id;
    final end = slot.endTimeMinutes;
    final time = end == null
        ? formatMinutes(slot.startTimeMinutes)
        : '${formatMinutes(slot.startTimeMinutes)} - ${formatMinutes(end)}';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        shape: const Border(),
        title: Text(slot.title),
        subtitle: Text(
          items.isEmpty ? time : '$time  •  ${items.length} tugas',
        ),
        trailing: IconButton(
          tooltip: isMine ? 'Stop' : 'Mulai',
          icon: Icon(isMine ? Icons.stop_circle : Icons.play_circle),
          // Nonaktif selama sesi lain berjalan: hanya boleh satu sesi aktif.
          onPressed: !session.hasValue || (active != null && !isMine)
              ? null
              : () async {
                  final repo = ref.read(activityLogRepositoryProvider);
                  if (active != null) {
                    await repo.stopSession(active.id);
                  } else {
                    await repo.startSession(
                      title: slot.title,
                      linkedScheduleSlotId: slot.id,
                    );
                  }
                },
        ),
        children: [
          for (final item in items)
            CheckboxListTile(
              key: ValueKey(item.id),
              value: false,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(item.content),
              onChanged: (_) => ref
                  .read(scheduleRepositoryProvider)
                  .completeItem(item.id),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _input,
              maxLength: 500,
              onSubmitted: (_) => _add(),
              decoration: InputDecoration(
                hintText: 'Tambah tugas',
                counterText: '',
                suffixIcon: IconButton(
                  icon: const Icon(Icons.add),
                  onPressed: _add,
                ),
              ),
            ),
          ),
          if (doneItems.isNotEmpty)
            ListTile(
              dense: true,
              leading: Icon(
                _showDone ? Icons.expand_less : Icons.expand_more,
              ),
              title: Text('Selesai (${doneItems.length})'),
              onTap: () => setState(() => _showDone = !_showDone),
            ),
          if (_showDone)
            for (final item in doneItems)
              CheckboxListTile(
                key: ValueKey('done-${item.id}'),
                value: true,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(
                  item.content,
                  style: TextStyle(
                    decoration: TextDecoration.lineThrough,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.55),
                  ),
                ),
                // Uncentang = kembalikan ke daftar tugas aktif.
                onChanged: (_) =>
                    ref.read(scheduleRepositoryProvider).reopenItem(item.id),
              ),
          TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => SlotDialog(day: slot.dayOfWeek, slot: slot),
            ),
            child: const Text('Edit slot'),
          ),
        ],
      ),
    );
  }
}
