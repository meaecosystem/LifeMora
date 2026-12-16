import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../providers/schedule_providers.dart';

String formatMinutes(int m) =>
    '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

/// Dialog tambah/edit slot. [slot] null berarti slot baru.
class SlotDialog extends ConsumerStatefulWidget {
  const SlotDialog({super.key, required this.day, this.slot});

  final int day;
  final ScheduleSlot? slot;

  @override
  ConsumerState<SlotDialog> createState() => _SlotDialogState();
}

class _SlotDialogState extends ConsumerState<SlotDialog> {
  late final _title = TextEditingController(text: widget.slot?.title);
  late int _start = widget.slot?.startTimeMinutes ?? 7 * 60;
  late int? _end = widget.slot?.endTimeMinutes;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<int?> _pick(int initial) async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
    );
    return t == null ? null : t.hour * 60 + t.minute;
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) return;
    await ref.read(scheduleRepositoryProvider).saveSlot(
          id: widget.slot?.id,
          title: _title.text,
          day: widget.day,
          start: _start,
          end: _end,
        );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.slot == null ? 'Slot baru' : 'Edit slot'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _title,
            autofocus: widget.slot == null,
            maxLength: 200,
            decoration: const InputDecoration(labelText: 'Judul'),
          ),
          ListTile(
            title: const Text('Mulai'),
            trailing: Text(formatMinutes(_start)),
            onTap: () async {
              final v = await _pick(_start);
              if (v != null && mounted) setState(() => _start = v);
            },
          ),
          ListTile(
            title: const Text('Selesai (opsional)'),
            trailing: Text(_end == null ? '-' : formatMinutes(_end!)),
            onTap: () async {
              final v = await _pick(_end ?? _start);
              if (v != null && mounted) setState(() => _end = v);
            },
            onLongPress: () => setState(() => _end = null),
          ),
        ],
      ),
      actions: [
        if (widget.slot != null)
          TextButton(
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  content: const Text('Hapus slot beserta checklist-nya?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(c, false),
                      child: const Text('Batal'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: const Text('Hapus'),
                    ),
                  ],
                ),
              );
              if (ok != true) return;
              await ref
                  .read(scheduleRepositoryProvider)
                  .deleteSlot(widget.slot!.id);
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Hapus'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(onPressed: _save, child: const Text('Simpan')),
      ],
    );
  }
}
