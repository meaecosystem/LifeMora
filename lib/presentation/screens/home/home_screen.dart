import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/duration_formatter.dart';
import '../../providers/activity_log_providers.dart';
import '../../providers/roadmap_providers.dart';
import '../../providers/schedule_providers.dart';
import '../../widgets/slot_dialog.dart' show formatMinutes;
import '../data/data_screen.dart';

/// Indeks tab di RootScreen, dipakai untuk berpindah dari Beranda.
class HomeTab {
  const HomeTab._();
  static const roadmap = 1;
  static const schedule = 2;
  static const log = 3;
}

/// Beranda / ringkasan: sesi berjalan, fokus hari ini, jadwal hari ini,
/// progres roadmap, dan aktivitas terbaru dalam satu layar.
class HomeScreen extends ConsumerWidget {
  /// Dipanggil untuk pindah ke tab lain (lihat [HomeTab]).
  final void Function(int tabIndex) onNavigate;

  const HomeScreen({super.key, required this.onNavigate});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dateLabel =
        DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(DateTime.now());

    return Scaffold(
      appBar: AppBar(
        title: const Text('Beranda'),
        actions: [
          IconButton(
            tooltip: 'Data & Backup',
            icon: const Icon(Icons.inventory_2_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const DataScreen()),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              dateLabel,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          _SessionCard(onNavigate: onNavigate),
          const SizedBox(height: 12),
          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _FocusTodayCard()),
              SizedBox(width: 12),
              Expanded(child: _OpenTasksCard()),
            ],
          ),
          const SizedBox(height: 20),
          _SectionHeader(
            title: 'Jadwal hari ini',
            onSeeAll: () => onNavigate(HomeTab.schedule),
          ),
          const _TodaySchedule(),
          const SizedBox(height: 20),
          _SectionHeader(
            title: 'Roadmap',
            onSeeAll: () => onNavigate(HomeTab.roadmap),
          ),
          const _RoadmapSummary(),
          const SizedBox(height: 20),
          _SectionHeader(
            title: 'Aktivitas terbaru',
            onSeeAll: () => onNavigate(HomeTab.log),
          ),
          const _RecentLogs(),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback onSeeAll;

  const _SectionHeader({required this.title, required this.onSeeAll});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Text(
            title,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const Spacer(),
          TextButton(onPressed: onSeeAll, child: const Text('Lihat')),
        ],
      ),
    );
  }
}

/// Membangun ulang child setiap detik, hanya dipakai saat ada sesi berjalan.
class _EverySecond extends StatefulWidget {
  final Widget Function(DateTime now) builder;

  const _EverySecond({required this.builder});

  @override
  State<_EverySecond> createState() => _EverySecondState();
}

class _EverySecondState extends State<_EverySecond> {
  late final Timer _timer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_now);
}

class _SessionCard extends ConsumerWidget {
  final void Function(int tabIndex) onNavigate;

  const _SessionCard({required this.onNavigate});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final session = ref.watch(activeSessionProvider).valueOrNull;

    if (session == null) {
      return Card(
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          leading: const Icon(Icons.timer_outlined),
          title: const Text('Tidak ada aktivitas berjalan'),
          subtitle: const Text('Mulai timer untuk mencatat waktumu'),
          trailing: FilledButton(
            onPressed: () => onNavigate(HomeTab.log),
            child: const Text('Mulai'),
          ),
        ),
      );
    }

    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Sedang berjalan',
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              session.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 4),
            _EverySecond(
              builder: (now) => Text(
                DurationFormatter.hms(now.difference(session.startedAt)),
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onPrimaryContainer,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                FilledButton.icon(
                  onPressed: () => ref
                      .read(activityLogRepositoryProvider)
                      .stopSession(session.id),
                  icon: const Icon(Icons.stop),
                  label: const Text('Stop'),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: () => onNavigate(HomeTab.log),
                  child: const Text('Buka log'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String? caption;

  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    this.caption,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppColors.primary),
            const SizedBox(height: 8),
            Text(
              value,
              style: theme.textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            Text(label, style: theme.textTheme.bodyMedium),
            if (caption != null)
              Text(caption!, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _FocusTodayCard extends ConsumerWidget {
  const _FocusTodayCard();

  /// Total waktu aktivitas yang beririsan dengan hari ini, termasuk sesi
  /// yang masih berjalan, plus jumlah sesinya.
  (Duration, int) _summarize(
    List<ActivityLog> done,
    ActivityLog? active,
    DateTime now,
  ) {
    final startOfDay = DateTime(now.year, now.month, now.day);
    var total = Duration.zero;
    var count = 0;
    void add(DateTime start, DateTime end) {
      final from = start.isBefore(startOfDay) ? startOfDay : start;
      if (end.isAfter(from)) {
        total += end.difference(from);
        count++;
      }
    }

    for (final log in done) {
      final end = log.endedAt;
      if (end != null) add(log.startedAt, end);
    }
    if (active != null) add(active.startedAt, now);
    return (total, count);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final done = ref.watch(completedLogsProvider).valueOrNull ?? [];
    final active = ref.watch(activeSessionProvider).valueOrNull;

    Widget card(DateTime now) {
      final (total, count) = _summarize(done, active, now);
      return _StatCard(
        icon: Icons.local_fire_department_outlined,
        label: 'Fokus hari ini',
        value: DurationFormatter.compact(total),
        caption: '$count sesi',
      );
    }

    // Hanya perlu tick tiap detik kalau ada sesi yang sedang berjalan.
    return active == null
        ? card(DateTime.now())
        : _EverySecond(builder: card);
  }
}

class _OpenTasksCard extends ConsumerWidget {
  const _OpenTasksCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(allOpenItemsProvider).valueOrNull ?? [];
    return _StatCard(
      icon: Icons.checklist,
      label: 'Tugas belum selesai',
      value: '${open.length}',
      caption: 'di semua slot jadwal',
    );
  }
}

class _TodaySchedule extends ConsumerWidget {
  const _TodaySchedule();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final slots =
        ref.watch(slotsByDayProvider(DateTime.now().weekday)).valueOrNull ??
            [];

    if (slots.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('Tidak ada slot jadwal hari ini.'),
        ),
      );
    }

    final nowMinutes = DateTime.now().hour * 60 + DateTime.now().minute;
    // Slot berikutnya/yang sedang berlangsung disorot.
    final nextId = slots
        .where((s) => (s.endTimeMinutes ?? s.startTimeMinutes) >= nowMinutes)
        .map((s) => s.id)
        .firstOrNull;

    return Card(
      child: Column(
        children: [
          for (final slot in slots.take(5))
            _SlotRow(slot: slot, highlighted: slot.id == nextId),
          if (slots.length > 5)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                '+${slots.length - 5} slot lainnya',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}

class _SlotRow extends ConsumerWidget {
  final ScheduleSlot slot;
  final bool highlighted;

  const _SlotRow({required this.slot, required this.highlighted});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final openCount =
        ref.watch(openItemsProvider(slot.id)).valueOrNull?.length ?? 0;
    final end = slot.endTimeMinutes;
    final time = end == null
        ? formatMinutes(slot.startTimeMinutes)
        : '${formatMinutes(slot.startTimeMinutes)} - ${formatMinutes(end)}';

    return ListTile(
      dense: true,
      selected: highlighted,
      leading: Icon(
        highlighted ? Icons.play_arrow_rounded : Icons.schedule,
        color: highlighted ? AppColors.primary : null,
      ),
      title: Text(slot.title),
      subtitle: Text(time),
      trailing: openCount == 0
          ? null
          : Chip(
              label: Text('$openCount tugas'),
              visualDensity: VisualDensity.compact,
            ),
    );
  }
}

class _RoadmapSummary extends ConsumerWidget {
  const _RoadmapSummary();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final nodes = ref.watch(roadmapNodesProvider).valueOrNull ?? [];

    if (nodes.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('Belum ada node roadmap.'),
        ),
      );
    }

    int count(RoadmapNodeStatus s) => nodes.where((n) => n.status == s).length;
    final done = count(RoadmapNodeStatus.done);
    final inProgress = count(RoadmapNodeStatus.inProgress);
    final todo = count(RoadmapNodeStatus.todo);
    final active =
        nodes.where((n) => n.status == RoadmapNodeStatus.inProgress).toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '$done dari ${nodes.length} selesai',
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                Text('${(done * 100 / nodes.length).round()}%'),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: done / nodes.length,
                minHeight: 8,
                color: AppColors.statusDone,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                _StatusChip(
                  color: AppColors.statusTodo,
                  label: 'Belum $todo',
                ),
                _StatusChip(
                  color: AppColors.statusInProgress,
                  label: 'Jalan $inProgress',
                ),
                _StatusChip(
                  color: AppColors.statusDone,
                  label: 'Selesai $done',
                ),
              ],
            ),
            if (active.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Sedang dikerjakan', style: theme.textTheme.labelMedium),
              const SizedBox(height: 4),
              for (final node in active.take(3))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    '• ${node.title}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              if (active.length > 3)
                Text(
                  '+${math.max(0, active.length - 3)} lainnya',
                  style: theme.textTheme.bodySmall,
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final Color color;
  final String label;

  const _StatusChip({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Chip(
      visualDensity: VisualDensity.compact,
      avatar: CircleAvatar(backgroundColor: color, radius: 5),
      label: Text(label),
    );
  }
}

class _RecentLogs extends ConsumerWidget {
  const _RecentLogs();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(completedLogsProvider).valueOrNull ?? [];

    if (logs.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('Belum ada aktivitas tercatat.'),
        ),
      );
    }

    final timeFormat = DateFormat('d MMM, HH:mm', 'id_ID');
    return Card(
      child: Column(
        children: [
          for (final log in logs.take(3))
            ListTile(
              dense: true,
              title: Text(log.title, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(timeFormat.format(log.startedAt)),
              trailing: Text(
                DurationFormatter.compact(
                  (log.endedAt ?? log.startedAt).difference(log.startedAt),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
