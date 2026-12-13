import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/utils/date_grouping.dart';
import '../../providers/activity_log_providers.dart';
import '../../widgets/activity_log_card.dart';
import '../../widgets/running_timer_card.dart';
import '../../widgets/start_session_card.dart';

/// Layar log aktivitas: timer mulai/selesai di bagian atas, riwayat
/// aktivitas yang sudah selesai (dikelompokkan per hari) di bawahnya.
///
/// Lihat docs/data-model.md bagian "Aturan UI/UX Log Aktivitas" untuk
/// aturan lengkap yang diimplementasikan di sini.
class ActivityLogScreen extends ConsumerWidget {
  const ActivityLogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeSessionAsync = ref.watch(activeSessionProvider);
    final completedLogsAsync = ref.watch(completedLogsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Log Aktivitas')),
      body: RefreshIndicator(
        onRefresh: () async {
          // Stream provider akan otomatis up-to-date; ini hanya memberi
          // feedback gestur "tarik untuk refresh" yang familiar ke pengguna.
          ref.invalidate(completedLogsProvider);
        },
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            // Bagian timer: hanya SATU dari dua kartu ini yang tampil,
            // tidak pernah dua-duanya -- lihat docs/decisions.md.
            activeSessionAsync.when(
              data: (session) => session != null
                  ? RunningTimerCard(session: session)
                  : const StartSessionCard(),
              loading: () => const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, _) => Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Gagal memuat sesi aktif: $error'),
              ),
            ),

            const SizedBox(height: 8),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Riwayat',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: 8),

            completedLogsAsync.when(
              data: (logs) => _HistoryList(logs: logs),
              loading: () => const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, _) => Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Gagal memuat riwayat: $error'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryList extends StatelessWidget {
  final List<ActivityLog> logs;

  const _HistoryList({required this.logs});

  @override
  Widget build(BuildContext context) {
    if (logs.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(
          child: Text(
            'Belum ada riwayat. Mulai aktivitas pertamamu di atas!',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final grouped = DateGrouping.groupByDay<ActivityLog>(
      logs,
      (log) => log.startedAt,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: grouped.entries.map((entry) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Text(
                entry.key,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: Theme.of(context).colorScheme.secondary,
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ),
            ...entry.value.map((log) => ActivityLogCard(log: log)),
          ],
        );
      }).toList(),
    );
  }
}
