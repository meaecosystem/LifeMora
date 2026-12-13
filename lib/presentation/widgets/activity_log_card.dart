import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/database/app_database.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/duration_formatter.dart';

/// Satu kartu riwayat untuk sebuah activity log yang sudah selesai.
///
/// Menampilkan judul, durasi, rentang jam, dan indikator visual jika log
/// ini terhubung ke sebuah node roadmap atau slot jadwal -- supaya riwayat
/// terasa "rapi dan informatif", bukan sekadar daftar teks biasa.
class ActivityLogCard extends StatelessWidget {
  final ActivityLog log;

  const ActivityLogCard({super.key, required this.log});

  @override
  Widget build(BuildContext context) {
    final endedAt = log.endedAt;
    final duration = endedAt != null
        ? endedAt.difference(log.startedAt)
        : Duration.zero;
    final timeFormat = DateFormat.Hm('id_ID');

    final isLinked =
        log.linkedRoadmapNodeId != null || log.linkedScheduleSlotId != null;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        log.title,
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isLinked)
                      const Padding(
                        padding: EdgeInsets.only(left: 8),
                        child: Icon(
                          Icons.link,
                          size: 16,
                          color: AppColors.primary,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  endedAt != null
                      ? '${timeFormat.format(log.startedAt)} - ${timeFormat.format(endedAt)}'
                      : timeFormat.format(log.startedAt),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            DurationFormatter.compact(duration),
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.bold,
                ),
          ),
        ],
      ),
    );
  }
}
