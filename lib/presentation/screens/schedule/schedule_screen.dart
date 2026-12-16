import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/schedule_providers.dart';
import '../../widgets/schedule_slot_card.dart';
import '../../widgets/slot_dialog.dart';

/// Layar jadwal mingguan (slot berulang + checklist append-only).
class ScheduleScreen extends ConsumerStatefulWidget {
  const ScheduleScreen({super.key});

  @override
  ConsumerState<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends ConsumerState<ScheduleScreen> {
  static const _days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
  int _day = DateTime.now().weekday;

  @override
  Widget build(BuildContext context) {
    final slots = ref.watch(slotsByDayProvider(_day));

    return Scaffold(
      appBar: AppBar(title: const Text('Jadwal')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => showDialog<void>(
          context: context,
          builder: (_) => SlotDialog(day: _day),
        ),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                for (var d = 1; d <= 7; d++)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(_days[d - 1]),
                      selected: _day == d,
                      onSelected: (_) => setState(() => _day = d),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: slots.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Gagal memuat jadwal: $e')),
              data: (list) => list.isEmpty
                  ? const Center(child: Text('Belum ada slot di hari ini.'))
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                      children: [
                        for (final s in list)
                          ScheduleSlotCard(key: ValueKey(s.id), slot: s),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
